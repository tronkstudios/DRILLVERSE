-- Las capas de las cuevas (josemi, 25-12: «al agotar TODOS los nodos de la capa se quiebra físicamente el suelo y
-- desciendes seguro a otra con materiales mejores») y lo que aporta cada jugador para abrir la zona siguiente.
local V = H.Vector3
local PASO, CAPAS = 12, 6

local function piece(parent, name, class)
	local p = H.Instance.new(class or "Part")
	p.Name = name
	p.Transparency, p.CanCollide, p.CanQuery = 0, true, true
	p.Parent = parent
	return p
end

-- Map.Cuevas.Cueva_<id>, como la deja mapa/4-cuevas.luau.
local function cueva(root, field)
	local cave = piece(root, "Cueva_" .. field.id, "Model")
	cave:SetAttribute("Suelo1", field.center.Y)
	cave:SetAttribute("Paso", PASO)
	local floors, rubble = {}, {}
	for n = 1, CAPAS do
		local layer = piece(cave, "Capa_" .. n, "Model")
		layer:SetAttribute("Capa", n)
		local floor = piece(layer, "Suelo", "Model")
		floors[n] = { piece(floor, "Losa"), piece(floor, "Losa") }
		floors[n][2].CanCollide = false -- una de adorno: al volver tiene que seguir sin chocar
		local lamp = piece(layer, "LuzCapa")
		lamp:SetAttribute("Capa", n)
		piece(lamp, "PointLight", "PointLight")
		if n < CAPAS then
			local d = piece(cave, "Derrumbe", "Model")
			d:SetAttribute("Nivel", n + 1)
			rubble[n + 1] = piece(d, "Tope")
		end
	end
	local fall = piece(cave, "Lamina")
	fall:SetAttribute("Pozo", true)
	fall:AddTag("Cascada")
	return cave, floors, rubble, fall
end

local function sites(field, n)
	local list = {}
	for i = 1, n do
		table.insert(list, string.format("%.1f,%.1f", field.center.X + (i - 1) % 6 * 14 - 35, field.center.Z + math.floor((i - 1) / 6) * 14 - 28))
	end
	return table.concat(list, ";")
end

local function setup(id)
	local w = H.world({})
	w.STUBS["server/Services/MapBuilder"] = { LAND = { edge = V.new(0, 0, 0) }, HALF = 70 }
	w.STUBS["shared/Models"] = { rock = function(_, _, position)
		local part = piece(nil, "Rock")
		part.Position = position + V.new(0, 2, 0)
		part:SetAttribute("Radius", 3)
		part:SetAttribute("Height", 4)
		return part
	end }
	local map = w.require("server/Services/MapService")
	local M = { w = w, map = map, Niveles = w.require("shared/Config/Niveles"), Minas = w.require("server/Services/MinaNiveles"), Fields = w.require("shared/Config/Fields") }
	local field = M.Fields[id or 1]
	M.field = field
	local world = w.workspace:FindFirstChild("Map") or piece(w.workspace, "Map", "Folder")
	M.cave, M.floors, M.rubble, M.fall = cueva(piece(world, "Cuevas", "Model"), field)
	M.model = piece(world, field.name, "Model")
	M.model:SetAttribute("FieldId", field.id)
	M.folder = piece(M.model, "Rocks", "Folder")
	M.folder:SetAttribute("Sitios", sites(field, 30))
	M.folder:SetAttribute("Orilla", string.format("%.1f,%.1f;%.1f,%.1f", field.center.X + 57, field.center.Z - 16, field.center.X + 61, field.center.Z - 28))
	map.fields[field.id] = M.model
	M.credit = {}
	M.Minas.aporta = function(player, zona, cuanto)
		H.eq(zona, field.id, "zona")
		H.truthy(cuanto > 0, "aporte positivo")
		M.credit[player] = (M.credit[player] or 0) + cuanto
	end
	function M.row()
		local list = {}
		for _, rock in M.folder:GetChildren() do
			if rock:GetAttribute("Fila") and rock:HasTag("Rock") then
				table.insert(list, rock)
			end
		end
		return list
	end
	-- Como GameService.damageRock: quita vida, lo apunta y, si se rompe, avisa al mapa.
	function M.hit(who, rock, part)
		local max, hp = rock:GetAttribute("MaxHP"), rock:GetAttribute("HP")
		local damage = math.min(max * part, hp)
		M.Minas.golpe(who, rock, damage)
		if hp - damage > 1e-3 then
			rock:SetAttribute("HP", hp - damage)
		else
			rock:RemoveTag("Rock")
			map.respawnLater(rock)
		end
	end
	function M.clear(who)
		for _, rock in M.row() do
			M.hit(who, rock, 1)
		end
	end
	function M.settle()
		H.run(M.Niveles.PAUSA + 1)
	end
	return M
end

H.case("al picar la fila entera el suelo cruje, se rompe de verdad y la fila siguiente sale 12 studs más abajo", function()
	local M = setup(1)
	M.Minas.start(M.map)
	local y = M.field.center.Y
	local phases = {}
	M.model:GetAttributeChangedSignal("Fase"):Connect(function() table.insert(phases, M.model:GetAttribute("Fase")) end)
	H.eq(#M.row(), 8, "fila") H.eq(M.model:GetAttribute("SueloY"), y, "suelo 1")
	M.clear()
	H.eq(M.model:GetAttribute("Baja"), 1, "avisa") H.eq(M.model:GetAttribute("Destino"), 2, "destino")
	H.eq(M.floors[1][1].CanCollide, true, "mientras cruje aún aguanta")
	H.run(M.Niveles.PAUSA + 0.1)
	H.eq(M.floors[1][1].CanCollide, false, "ya no hay suelo") H.eq(M.floors[1][1].Transparency, 1, "ni se ve") H.eq(M.floors[1][1].CanQuery, false, "ni lo nota la cámara")
	H.eq(M.floors[2][1].CanCollide, true, "el de abajo aguanta") H.eq(#M.row(), 0, "las rocas esperan a que caigas")
	H.run(0.7)
	H.eq(table.concat(phases, " "), "cruje cae pica", "fases")
	H.eq(#M.row(), 10, "fila 2") H.eq(M.model:GetAttribute("Nivel"), 2, "nivel") H.eq(M.model:GetAttribute("SueloY"), y - PASO, "suelo 2")
	for _, rock in M.row() do H.near(rock:GetAttribute("SpawnPos").Y, y - PASO, 1e-6, "altura") end
	H.eq(M.fall:GetAttribute("Suelo"), y - PASO, "la cascada llega más abajo")
	H.eq(M.rubble[2].CanCollide, false, "la escalera queda libre hasta la 2") H.eq(M.rubble[3].CanCollide, true, "y tapada desde la 3")
end)

H.case("seis capas, el fondo no se rompe y, vacía un rato, la mina vuelve entera a la primera", function()
	local M = setup(3)
	M.Minas.start(M.map)
	local y = M.field.center.Y
	for n = 1, CAPAS do
		H.eq(M.model:GetAttribute("Nivel"), n, "nivel")
		M.clear()
		M.settle()
	end
	H.eq(M.model:GetAttribute("Nivel"), CAPAS, "última") H.eq(M.floors[CAPAS][1].CanCollide, true, "el fondo aguanta") H.eq(#M.row(), 18, "y la fila vuelve entera")
	H.eq(M.Minas.suelo(3), y - PASO * (CAPAS - 1), "suelo")
	local Zonas = M.w.require("shared/Zonas")
	H.eq(Zonas.at(M.field.center + V.new(0, 3 - PASO * (CAPAS - 1), 0)), 3, "en la sexta capa sigues en la zona")
	H.run(M.Niveles.VACIA + 10)
	H.eq(M.model:GetAttribute("Nivel"), 1, "vuelve arriba") H.eq(M.model:GetAttribute("SueloY"), y, "suelo 1")
	for n = 1, CAPAS do
		H.eq(M.floors[n][1].CanCollide, true, "suelo " .. n) H.eq(M.floors[n][1].Transparency, 0, "se ve") H.eq(M.floors[n][2].CanCollide, false, "el adorno sigue sin chocar")
	end
	H.eq(#M.row(), 8, "fila 1")
end)

H.case("mirando detrás de la cascada también estás en la mina: no se cierra a tu espalda", function()
	local M = setup(1)
	M.Minas.start(M.map)
	M.w.newPlayer({ userId = 1, position = M.field.center + V.new(-82, 3, 0) }) -- la 1 entra por el este: el rincón está al oeste
	M.clear()
	M.settle()
	H.run(M.Niveles.VACIA + 30)
	H.eq(M.model:GetAttribute("Nivel"), 2, "nivel")
end)

H.case("esperar fuera de la puerta no es estar en la mina: se cierra igual que con la plaza vacía (josemi, punto 18)", function()
	for _, id in { 1, 2 } do -- una entra por el este y la otra por el oeste
		local M = setup(id)
		M.Minas.start(M.map)
		local out = if M.field.entry == "W" then -1 else 1
		M.w.newPlayer({ userId = 1, position = M.field.center + V.new(out * 76.3, 3, 14) }) -- su sitio: (83,7 / 13,1 / -165,8) en Setas
		M.clear()
		M.settle()
		H.run(M.Niveles.VACIA + 30)
		H.eq(M.model:GetAttribute("Nivel"), 1, "nivel de la " .. id)
	end
end)

H.case("quien se cuela por debajo de la capa vuelve a la orilla, y nadie más se mueve", function()
	for _, id in { 1, 2 } do
		local M = setup(id)
		M.Minas.start(M.map)
		local c = M.field.center
		local side = if M.field.entry == "W" then -1 else 1
		local function join(userId, position)
			local player = M.w.newPlayer({ userId = userId, position = position })
			player.Character.HumanoidRootPart.Anchored = false -- el banco las crea ancladas
			return player
		end
		local under = join(1, c + V.new(-4, 3 - PASO * 5, -58)) -- al pie de la escalera, con la capa entera
		local onTop = join(2, c + V.new(5, 3, 8))
		local step = join(3, c + V.new(13, 2, -65)) -- en el primer peldaño
		local far = join(4, c + V.new(0, -40, 200)) -- otro sitio hondo del mapa
		local function at(player) return player.Character.HumanoidRootPart.Position end
		H.run(5)
		H.near((at(under) - (c + V.new(62 * side, 3, 0))).Magnitude, 0, 1e-3, "a la orilla")
		H.near((at(onTop) - (c + V.new(5, 3, 8))).Magnitude, 0, 1e-3, "el que está en su capa")
		H.near((at(step) - (c + V.new(13, 2, -65))).Magnitude, 0, 1e-3, "el del escalón")
		H.near((at(far) - (c + V.new(0, -40, 200))).Magnitude, 0, 1e-3, "el de fuera")
		M.clear()
		M.settle()
		local low = c + V.new(0, 3 - PASO, 0)
		onTop.Character.HumanoidRootPart.Position = low
		H.run(5)
		H.near((at(onTop) - low).Magnitude, 0, 1e-3, "abierta la segunda, en la segunda se está")
		H.eq(M.model:GetAttribute("Nivel"), 2, "nivel")
	end
end)

H.case("lo suelto baja con el suelo, con la vida que le quedaba; lo de la orilla se queda", function()
	local M = setup(3)
	M.Minas.start(M.map)
	local c = M.field.center
	local function loose(at, attrs)
		local rock, place = M.map.spawnRock(M.field, at, M.folder, { temp = true })
		for k, v in attrs do rock:SetAttribute(k, v) end
		place()
		return rock
	end
	local pearl = loose(c + V.new(20, 0, 5), { HP = 7, Pearl = true })
	local outside = loose(c + V.new(60, 0, 5), {})
	local prism = loose(c + V.new(-20, 0, 5), { Lucky = true, OwnerId = 77, HP = 3 })
	prism.Parent = M.w.workspace -- los Prismas viven fuera de Rocks
	local moved
	M.Minas.mudada = function(old, new) if old == prism then moved = new end end
	M.clear()
	M.settle()
	H.eq(pearl.Parent, nil, "la de arriba ya no está") H.eq(outside.Parent, M.folder, "la de la orilla no se mueve")
	H.truthy(moved and moved.Parent == M.w.workspace, "el Prisma baja y se avisa") H.eq(moved:GetAttribute("OwnerId"), 77, "sigue siendo suyo") H.eq(moved:GetAttribute("HP"), 3, "con su vida")
	H.near(moved:GetAttribute("SpawnPos").Y, c.Y - PASO, 1e-6, "altura") H.near(moved.Position.Y, c.Y - PASO + 2, 1e-6, "pieza")
	local found
	for _, rock in M.folder:GetChildren() do if rock:GetAttribute("Pearl") then found = rock end end
	H.truthy(found and found:HasTag("Rock"), "la perla está abajo") H.eq(found:GetAttribute("HP"), 7, "con su vida")
	for _, rock in M.row() do H.truthy((rock:GetAttribute("SpawnPos") - found:GetAttribute("SpawnPos")).Magnitude > 4.9, "ninguna roca encima") end
end)

H.case("las de la orilla vuelven solas, siguen siendo de la orilla y no cuentan para la capa", function()
	local M = setup(1)
	M.Minas.start(M.map)
	local function rim()
		local list = {}
		for _, rock in M.folder:GetChildren() do if rock:GetAttribute("Orilla") then table.insert(list, rock) end end
		return list
	end
	for _ = 1, 3 do
		H.eq(#rim(), 2, "dos en la orilla")
		H.eq(M.model:GetAttribute("Quedan"), 8, "no cuentan")
		local rock = rim()[1]
		rock:RemoveTag("Rock")
		M.map.respawnLater(rock)
		H.run(6)
	end
end)

H.case("a solas, una fila es una capa justa, también si te vas a vender a medias", function()
	local M = setup(1)
	M.Minas.start(M.map)
	local ana = M.w.newPlayer({ userId = 1, position = M.field.center })
	local rocks = M.row()
	for i = 1, 4 do M.hit(ana, rocks[i], 0.5) end
	local half = M.credit[ana]
	H.truthy(half > 0 and half < 0.7, "se apunta golpe a golpe")
	H.run(20)
	M.clear(ana)
	H.near(M.credit[ana], 1, 1e-9, "una capa, ni más ni menos")
	M.settle()
	M.clear(ana)
	H.near(M.credit[ana], 2, 1e-9, "y otra")
end)

H.case("con ayuda: raíz de los que ayudan, dos como mucho, sin pasar de una capa y sin robo por último golpe", function()
	for _, o in { { parts = { 0.5, 0.5 }, want = { math.sqrt(2) / 2, math.sqrt(2) / 2 } }, { parts = { 0.25, 0.25, 0.25, 0.25 }, want = { 0.5, 0.5, 0.5, 0.5 } },
		{ parts = { 0.9, 0.1 }, want = { 1, math.sqrt(2) * 0.1 } }, { parts = { 0.95, 0.05 }, want = { 0.95, math.sqrt(2) * 0.05 } } } do
		local M = setup(1)
		M.Minas.start(M.map)
		local people = {}
		for i in o.parts do people[i] = M.w.newPlayer({ userId = i, position = M.field.center }) end
		for _, rock in M.row() do
			for i, part in o.parts do M.hit(people[i], rock, part) end -- el último da siempre el golpe final
		end
		for i, want in o.want do H.near(M.credit[people[i]], want, 2e-3, #o.parts .. " jugadores, el " .. i) end
	end
end)

H.case("lo que pican los robots no te quita la capa: sale de la cuenta, hasta media fila", function()
	for _, o in { { robots = 0.4, want = 1 }, { robots = 0.8, want = 0.4 } } do
		local M = setup(1)
		M.Minas.start(M.map)
		local ana = M.w.newPlayer({ userId = 1, position = M.field.center })
		for _, rock in M.row() do
			M.hit(nil, rock, o.robots)
			M.hit(ana, rock, 1 - o.robots)
		end
		H.near(M.credit[ana], o.want, 2e-3, "con robots al " .. o.robots)
	end
end)

H.case("irse o dar el relevo a medias no deja nada para la vida siguiente", function()
	local M = setup(1)
	M.Minas.start(M.map)
	local ana = M.w.newPlayer({ userId = 1, position = M.field.center })
	local rocks = M.row()
	M.hit(ana, rocks[1], 1)
	M.Minas.olvida(ana)
	M.credit[ana] = 0
	for i = 2, #rocks do M.hit(nil, rocks[i], 1) end
	H.eq(M.credit[ana], 0, "nada")
end)

H.case("sale una roca aunque haya gente encima de todos los sitios que quedaban", function()
	local M = setup(1)
	M.Minas.start(M.map)
	for i = 1, 5 do M.w.newPlayer({ userId = i, position = M.field.center + V.new(-35 + i * 14, 3 - PASO, 0) }) end
	M.clear()
	M.settle()
	H.eq(M.model:GetAttribute("Quedan"), #M.row(), "ninguna pendiente") H.eq(#M.row(), M.model:GetAttribute("Total"), "todas a la vista")
end)

------------------------------------------------------------------ ABRIR LA ZONA SIGUIENTE (código real de GameService)
local function game(drill, data0)
	local field, model, folder, Minas
	local w
	local map = {
		sellPoints = {}, shops = {}, chests = {}, plots = {}, water = {}, fields = {},
		updateRockLabel = function() end, rescueCFrame = function() return H.CFrame.new(0, 5, 0) end,
		defOf = function(rock) return field.rocks[1] end,
		fieldAt = function() return field.id end,
		respawnLater = function(rock) if Minas.has(rock) then Minas.broken(rock) end end,
	}
	map.spawnRock = function(f, at, parent)
		local rock = piece(nil, "Rock")
		rock.Position = at
		for k, v in { FieldId = f.id, RockId = f.rocks[1].id, HP = 2, MaxHP = 2, Value = 1, SpawnPos = at, Radius = 3, Height = 4 } do rock:SetAttribute(k, v) end
		return rock, function() rock.Parent = parent rock:AddTag("Rock") end
	end
	w = H.server({ realMissions = true, extraStubs = { ["server/Services/MapService"] = map } })
	Minas = w.require("server/Services/MinaNiveles")
	field = w.Fields[1]
	model = piece(w.workspace, field.name, "Model")
	folder = piece(model, "Rocks", "Folder")
	folder:SetAttribute("Sitios", sites(field, 30))
	map.fields[1] = model
	cueva(piece(piece(w.workspace, "Map", "Folder"), "Cuevas", "Model"), field)
	local player, data = w.join({ userId = 5, position = field.center + V.new(0, 3, 0) })
	data.drill = drill
	for k, v in data0 or {} do data[k] = v end
	Minas.start(map)
	local function layer()
		for _, rock in folder:GetChildren() do
			while rock.Parent and rock:HasTag("Rock") do
				w.moveTo(player, rock.Position + V.new(3, 0, 0))
				data.backpackCount, data.backpack = 0, {}
				w.remotes.Drill.OnServerEvent:Fire(player, rock, false)
				H.run(0.5)
			end
		end
		H.run(2)
	end
	return w, player, data, layer
end

H.case("Setas pide las seis capas de la Pradera además del taladro, y dice cuántas faltan", function()
	local w, player, data, layer = game(3)
	local Regiones = w.require("shared/Config/Regiones")
	H.eq(w.Formulas.fieldUnlocked(data, 2), false, "con el taladro 3 y ninguna capa sigue cerrada")
	H.eq(Regiones.falta(data, 2), "capas") H.eq(Regiones.texto(data, 2), "Pica 6 capas más de Pradera Pedrusca (0 de 6)")
	for n = 1, 5 do
		layer()
		H.eq(data.capas["1"], n, "capas") H.eq(data.zones, 1, "aún cerrada") H.eq(player:GetAttribute("MisCapas"), n, "para la pantalla")
	end
	H.eq(Regiones.texto(data, 2), "Pica 1 capa más de Pradera Pedrusca (5 de 6)")
	layer()
	H.eq(data.zones, 2, "abierta") H.eq(w.Formulas.fieldUnlocked(data, 2), true) H.eq(Regiones.falta(data, 2), nil)
	H.eq(Regiones.capas(data, 1), 6, "la primera cuenta entera") H.eq(Regiones.capas(data, 2), 0, "la segunda, desde cero")
end)

H.case("con las seis capas y sin taladro dice cuál hace falta; al comprarlo, se abre", function()
	local w, player, data, layer = game(1)
	local from = H.mark()
	for _ = 1, 6 do layer() end
	H.eq(data.capas["1"], 6, "capas") H.eq(data.zones, 1, "falta el taladro")
	local Regiones = w.require("shared/Config/Regiones")
	H.eq(Regiones.falta(data, 2), "taladro")
	local said = false
	for _, args in H.sent("Notify", player, from) do said = said or string.find(args[1], "¡Seis capas! Necesitas", 1, true) ~= nil end
	H.truthy(said, "avisa de lo que falta")
	data.coins = 1e6
	for id = 2, 3 do -- el taladro 3 es el que pide Setas
		w.request(player, "Drill", id, { precio = w.require("shared/Config/Drills")[id].price })
		H.eq(data.drill, id, "compra")
		H.eq(data.zones, id - 1, "zonas con el taladro " .. id)
		H.run(1)
	end
end)

H.case("las partidas de antes no pierden zonas, y lo picado en otra mina no cuenta", function()
	local w, player, data, layer = game(3, { zones = 3 })
	data.capas = nil
	local Regiones = w.require("shared/Config/Regiones")
	for id = 1, 3 do H.eq(w.Formulas.fieldUnlocked(data, id), true, "zona " .. id) end
	H.eq(Regiones.capas(data, 2), 6, "la 2, entera") H.eq(Regiones.capas(data, 3), 0, "la 3, desde cero")
	layer()
	H.eq(data.zones, 3, "sin cambios") H.eq(Regiones.capas(data, 3), 0, "la Pradera no suma en la Playa")
end)

H.case("La Estirpe: la vida nueva empieza sin capas", function()
	local w = H.server({})
	local data = { zones = 4, capas = { ["4"] = 3 } }
	local ok, reset = pcall(function() return w.require("server/Services/LegacyService").reset end)
	H.truthy(ok, "carga")
	local player, full = w.join({ userId = 6 })
	full.zones, full.capas = data.zones, data.capas
	reset(full, nil)
	H.eq(full.zones, 1, "zonas") H.eq(next(full.capas), nil, "capas")
end)

H.finish("Capas")
