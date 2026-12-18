-- Mochila con el GameService real: lo que entra al picar, el tope, el hueco reservado para
-- brillantes, tuercas y vales con la mochila llena, el aviso de llena, el alcance y el ritmo
-- de golpes. Ejecutar: py tests/luau/qa_correr.py mochila
local V = H.Vector3
local START = V.new(-38, 5, 31) -- cantera de bienvenida

local function setup()
	local W = H.server()
	local player, data = W.join({ position = START })
	return W, player, data
end

local function sum(data)
	local n = 0
	for _, bag in data.backpack do
		n += bag.normal + bag.shiny
	end
	return n
end

-- Rompe una roca de 1 PV junto al jugador por el remoto Drill (como el cliente).
local function breakRock(W, player, o)
	local rock = W.rock(player, o)
	W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
	H.run(0.5) -- más que el intervalo mínimo entre golpes
	return rock
end

-- Tiradas fijas: sustituye Drops.roll mientras dura fn.
local function withRolls(W, rolls, fn)
	local Drops = W.require("shared/Config/Drops")
	local real = Drops.roll
	Drops.roll = function()
		local list = {}
		for i, id in rolls do
			list[i] = Drops.byId[id]
		end
		return list
	end
	local ok, err = pcall(fn)
	Drops.roll = real
	if not ok then
		error(err, 0)
	end
end

local function lastDrops(W, player, mark)
	local list = H.sent("Drops", player, mark)
	return list[#list] and list[#list][1]
end

H.case("una roca rota por el remoto Drill llena la mochila y lo cuenta bien", function()
	local W, player, data = setup()
	local mark = H.mark()
	breakRock(W, player)
	H.eq(data.rocksBroken, 1, "rocas rotas")
	local payload = lastDrops(W, player, mark)
	H.truthy(payload, "llega el remoto Drops")
	H.eq(#payload.results, 3, "tres tiradas enseñadas")
	local stored = 0
	for _, r in payload.results do
		if r.kind == "ore" or r.kind == "shiny" then
			stored += r.stored
		end
	end
	H.truthy(stored >= 3, "al menos 3 minerales")
	H.eq(data.backpackCount, stored, "contador = lo guardado")
	H.eq(sum(data), data.backpackCount, "contador = suma de la mochila")
end)

H.case("2.000 rocas sin vender: nunca pasa del tope, el contador cuadra y avisa al llenarse", function()
	local W, player, data = setup()
	local capacity = W.Formulas.backpackCapacity(data)
	local mark = H.mark()
	local fullSeen = false
	for i = 1, 2000 do
		breakRock(W, player)
		H.truthy(data.backpackCount <= capacity, "roca " .. i .. ": la mochila pasa del tope")
		if i % 50 == 0 then
			H.eq(sum(data), data.backpackCount, "roca " .. i .. ": contador")
		end
		if data.backpackCount >= capacity then
			fullSeen = true
		end
	end
	H.eq(data.backpackCount, capacity, "termina llena")
	H.truthy(fullSeen, "se llena")
	local full = 0
	for _, args in H.sent("Notify", player, mark) do
		if tostring(args[1]):find("Mochila llena") then
			full += 1
		end
	end
	H.truthy(full > 0, "aviso de mochila llena")
	local payloads = H.sent("Drops", player, mark)
	H.eq(payloads[#payloads][1].full, true, "Drops.full con la mochila llena")
end)

H.case("con 1 hueco y tiradas mineral, mineral, brillante: entra el brillante", function()
	local W, player, data = setup()
	local capacity = W.Formulas.backpackCapacity(data)
	W.fill(data, capacity - 1, 1)
	withRolls(W, { "ore1", "ore2", "shiny" }, function()
		local mark = H.mark()
		breakRock(W, player)
		local r = lastDrops(W, player, mark).results
		H.eq(r[3].stored, 1, "brillante guardado")
		H.eq(r[1].stored + r[2].stored, 0, "minerales normales fuera")
	end)
	H.eq(data.backpackCount, capacity, "llena")
	local shinies = 0
	for _, bag in data.backpack do
		shinies += bag.shiny
	end
	H.eq(shinies, 1, "un brillante en la mochila")
end)

H.case("con 4 huecos y mineral x4, brillante, mineral x2: 3 normales + 1 brillante", function()
	local W, player, data = setup()
	local capacity = W.Formulas.backpackCapacity(data)
	W.fill(data, capacity - 4, 1)
	withRolls(W, { "ore4", "shiny", "ore2" }, function()
		local mark = H.mark()
		breakRock(W, player)
		local r = lastDrops(W, player, mark).results
		H.eq(r[1].stored, 3, "veta rica recortada")
		H.eq(r[2].stored, 1, "brillante")
		H.eq(r[3].stored, 0, "doble fuera")
		for i, row in r do
			H.truthy(row.stored >= 0 and row.stored <= row.amount, "tirada " .. i .. ": guardado fuera de rango")
		end
	end)
	H.eq(data.backpackCount, capacity, "llena")
end)

H.case("mochila llena: tuercas y vales se cobran igual", function()
	local W, player, data = setup()
	W.fill(data, W.Formulas.backpackCapacity(data), 1)
	local nuts, tickets = data.tuercas, data.tickets
	withRolls(W, { "nuts", "ticket", "ore1" }, function()
		breakRock(W, player)
	end)
	H.truthy(data.tuercas > nuts, "tuercas")
	H.eq(data.tickets, tickets + 1, "vales")
end)

H.case("partida con más minerales que el tope (tope bajado): no guarda negativos", function()
	local W, player, data = setup()
	local capacity = W.Formulas.backpackCapacity(data)
	W.fill(data, capacity + 7, 1)
	local before = data.backpackCount
	withRolls(W, { "ore4", "shiny", "ore2" }, function()
		local mark = H.mark()
		breakRock(W, player)
		for _, row in lastDrops(W, player, mark).results do
			H.truthy(row.stored >= 0, "guardado negativo")
		end
	end)
	H.eq(data.backpackCount, before, "no cambia")
end)

H.case("la mejora Mochila sube el tope en el State", function()
	local W, player, data = setup()
	local base = W.Formulas.backpackCapacity(data)
	data.coins = 100000
	local mark = H.mark()
	H.eq(W.request(player, "Upgrade", "Backpack"), true, "mejora")
	local states = H.sent("State", player, mark)
	H.eq(states[#states][1].backpackCapacity, base + 10, "tope en el State")
end)

H.case("golpes demasiado seguidos o lejos no rompen nada", function()
	local W, player, data = setup()
	local a = W.rock(player)
	local b = W.rock(player)
	W.remotes.Drill.OnServerEvent:Fire(player, a, false)
	W.remotes.Drill.OnServerEvent:Fire(player, b, false) -- mismo instante
	H.run(0)
	H.eq(data.rocksBroken, 1, "solo un golpe por intervalo")
	H.run(1)
	local far = W.rock(player, { position = START + V.new(60, 0, 0) })
	W.remotes.Drill.OnServerEvent:Fire(player, far, false)
	H.run(0)
	H.eq(data.rocksBroken, 1, "roca a 60 studs")
	H.truthy(far:HasTag("Rock"), "la roca lejana sigue entera")
end)

H.case("roca de una zona cerrada: avisa y no da nada", function()
	local W, player, data = setup()
	local mark = H.mark()
	breakRock(W, player, { field = 5 })
	H.eq(data.rocksBroken, 0, "rocas rotas")
	H.eq(data.backpackCount, 0, "mochila")
	local said = H.sent("Notify", player, mark)
	H.truthy(#said >= 1 and tostring(said[1][1]):find("cerrada"), "aviso de zona cerrada")
end)

H.finish("Mochila")
