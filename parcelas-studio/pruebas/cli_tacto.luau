-- Tacto: del primer golpe a la rotura, con el controlador, la animación, el desgaste y los eventos de verdad. Solo son
-- de mentira Effects, el sonido y los números, que apuntan lo que se les pide. El servidor contesta con retraso.
local V = Vector3.new
local WHITE = Color3.new(1, 1, 1)
local function world(opts)
	opts = opts or {}
	local W = H.client(opts)
	local log, nothing = {}, function() end
	W.log, W.frame = log, 0
	local function note(kind, data) table.insert(log, { kind = kind, frame = W.frame, at = os.clock(), data = data }) end
	W.STUBS["client/Controllers/Effects"] = {
		start = nothing, ignite = nothing,
		setTarget = function(look) note("contorno", look) end,
		impact = function(...) note("chispas", select(8, ...)) end,
		stage = function(_, _, _, _, stage) note("trozos", stage) end,
		rockBreak = function(_, _, _, _, collector, gems, id, onArrive, info)
			note("estallido", info)
			if collector and gems and id and onArrive then onArrive(1, V(0, 3, 0)) end
		end,
	}
	W.STUBS["client/Controllers/SoundController"] = {
		play = nothing, setDrilling = nothing,
		hit = function(_, _, info) note("sonido", info) end,
		stage = function(_, stage) note("sonido etapa", stage) end,
		rockBroken = function(_, _, info) note("sonido rotura", info) end,
		collect = function(_, _, _, info) note("sonido gema", info) end,
	}
	W.STUBS["client/Controllers/AvisoCentral"] = { mochila = function() return true end }
	W.STUBS["client/Controllers/FloatingNumbers"] = {
		start = nothing, finish = nothing, rhythm = nothing,
		myHit = function() note("numero") end, gain = function() note("ganancia") end,
	}
	W.STUBS["client/Controllers/ComfortButton"] = { start = nothing }
	W.STUBS["client/Controllers/Objetivo"] = { pointer = function() return nil end }
	W.part({ name = "Suelo", size = V(200, 1, 200), at = V(0, -0.5, 0) })
	local tool = Instance.new("Tool")
	tool:SetAttribute("DrillId", 1)
	tool.Grip = CFrame.new()
	local handle = W.part({ name = "Handle", size = V(1, 1, 1), at = V(0, 3, 0), collide = false, parent = tool })
	handle.CanQuery = false
	local bit = W.part({ name = "Bit", size = V(0.6, 0.6, 2), at = V(0, 3, -2), collide = false, parent = tool })
	bit.CanQuery = false
	local weld = Instance.new("Weld", handle)
	weld.Name, weld.Part1, weld.C0 = "Joint", bit, CFrame.new(0, 0, -2)
	tool.Parent = W.player.Character
	W.E = W.require("shared/PicarEventos")
	for _, name in W.E.NOMBRES do
		W.E.conectar(name, function(info) note(name, info) end)
	end
	W.controller = W.require("client/Controllers/DrillController")
	W.controller.setHitsPerSecond(opts.hps or 4)
	W.controller.start()
	W.service("RunService").RenderStepped:Connect(function() W.frame += 1 end)
	-- Servidor: resta la vida con retraso y avisa de la rotura (con el tercer valor o, si es el de antes, sin él).
	local lag, power = opts.lag or 0.13, opts.power or 1
	W.fromServer("State", { backpackCount = opts.full and 10 or 0, backpackCapacity = 10, power = power })
	W.serve = true
	local remote = W.service("ReplicatedStorage").Remotes.Drill
	function remote:FireServer(rock, weak)
		note("peticion", rock)
		if not W.serve then return end
		task.delay(lag, function()
			if not rock:HasTag("Rock") then return end
			local hp = rock:GetAttribute("HP") - power * (if weak then 3 else 1)
			rock:SetAttribute("HP", math.max(hp, 0))
			if hp <= 1e-6 then W.broken(rock, 7) end
		end)
	end
	function W.broken(rock, who, value)
		local info = value or { mineral = rock:GetAttribute("RockId"), rareza = 1, nivel = rock:GetAttribute("Fila") or 1, de = who, privada = false, misteriosa = false }
		rock:RemoveTag("Rock")
		W.fromServer("RockBroken", rock.Position, WHITE, if opts.old then nil else info)
		rock:Destroy()
	end
	function W.of(kind)
		local list = {}
		for _, item in log do if item.kind == kind then table.insert(list, item) end end
		return list
	end
	function W.hold(at, time)
		local x, y = W.screen(at)
		local object = W.press("raton", x, y)
		H.run(time)
		return object
	end
	return W
end

H.case("primer golpe: sale enseguida, con la broca lanzada y en su orden", function()
	local W = world()
	W.stone(V(0, 0, -5), { max = 40 })
	H.run(0.5)
	local from = os.clock()
	W.hold(V(0, 2, -3), 0.1)
	local first = W.of("impacto")[1]
	H.truthy(first, "hay impacto")
	H.truthy(first.at - from <= 0.07, "tarda " .. (first.at - from) .. " s")
	H.eq(first.data.primero, true, "primero")
	H.eq(first.data.golpe, 1, "golpe")
	H.eq(first.data.mio, true, "mío")
	H.truthy(W.E.motor.giro > 0.3, "la broca ya gira: " .. W.E.motor.giro)
	local order = {}
	for _, item in W.log do
		if item.frame == first.frame then table.insert(order, item.kind) end
	end
	H.eq(table.concat(order, " "), "peticion numero chispas sonido impacto", "orden en el fotograma")
	H.run(1)
	H.eq(#W.of("impacto"), #W.of("peticion"), "un impacto por petición")
	H.eq(#W.of("sonido"), #W.of("impacto"), "un sonido por impacto")
	H.eq(W.of("impacto")[2].data.primero, false, "el segundo ya no es el primero")
end)

H.case("el contorno se enciende antes del primer golpe y nunca cambia de roca en el fotograma del impacto", function()
	local W = world()
	local a, b = W.stone(V(0, 0, -5), { max = 3 }), W.stone(V(5, 0, -4), { max = 40 })
	local x, y = W.screen(V(0, 2, -3))
	W.release(W.press("raton", 5, 5)) -- el ratón está en el PC; ahora se pone encima sin pulsar
	W.drag({ UserInputType = Enum.UserInputType.MouseButton1 }, x, y)
	H.run(0.6)
	H.truthy(#W.of("contorno") > 0, "encendido sin pulsar")
	local mouse = W.press("raton", x, y)
	H.run(1.2)
	W.release(mouse)
	W.hold(V(5, 2, -3), 1)
	local seen = {}
	for _, item in W.of("impacto") do seen[item.frame] = true end
	local last
	for _, item in W.of("contorno") do
		if item.data ~= last then H.truthy(not seen[item.frame], "cambio de roca en el fotograma " .. item.frame) end
		last = item.data
	end
	H.truthy(#W.of("rotura") == 1 and a.Parent == nil and b.Parent ~= nil, "se rompió la primera")
end)

H.case("cada etapa una vez, en el golpe y no cuando contesta el servidor", function()
	local W = world({ lag = 0.2 })
	W.stone(V(0, 0, -5), { max = 12 })
	H.run(0.5)
	W.hold(V(0, 2, -3), 4.5)
	local stages, frames = {}, {}
	for _, item in W.of("impacto") do frames[item.frame] = true end
	for _, item in W.of("fractura") do
		table.insert(stages, item.data.etapa)
		H.truthy(frames[item.frame], "etapa " .. item.data.etapa .. " fuera de un golpe")
	end
	H.eq(table.concat(stages, " "), "1 2 3", "etapas")
	H.eq(#W.of("trozos"), 3, "trozos")
	H.eq(#W.of("sonido etapa"), 3, "sonidos de etapa")
	H.eq(#W.of("rotura"), 1, "rotura")
end)

H.case("si el servidor no acepta los golpes, la roca vuelve a su sitio sin ruido", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5), { max = 3 })
	H.run(0.5)
	W.serve = false
	local mouse = W.hold(V(0, 2, -3), 0.3)
	W.release(mouse)
	local wear = W.require("client/Controllers/RockWearController")
	local count = #W.of("fractura")
	H.truthy(count > 0 and wear.stage(rock) > 0, "etapa adelantada")
	H.run(1.5)
	H.eq(wear.stage(rock), 0, "vuelve entera")
	H.eq(#W.of("fractura"), count, "sin más avisos")
	W.serve = true
	W.hold(V(0, 2, -3), 2)
	H.eq(#W.of("rotura"), 1, "se puede romper después")
end)

H.case("último golpe: se sabe al darlo, y la rotura trae la ficha", function()
	for _, old in { false, true } do
		local W = world({ old = old })
		W.stone(V(0, 0, -5), { id = "Rubí", field = 5, max = 3, attrs = { Fila = 4 } })
		H.run(0.5)
		W.hold(V(0, 2, -3), 2)
		local hits, broken = W.of("impacto"), W.of("rotura")
		H.eq(hits[#hits].data.ultimo, true, "último")
		H.eq(#hits, 3, "golpes")
		H.eq(#broken, 1, "roturas")
		local info = broken[1].data
		H.eq(info.mio, true, "mía") H.eq(info.fuente, "mano", "fuente") H.eq(info.mineral, "Rubí", "mineral")
		H.eq(info.nivel, 4, "nivel") H.eq(info.estilo, "estallido", "estilo") H.eq(info.racha, 1, "racha")
		H.truthy(info.rareza >= 1 and info.grado >= info.rareza, "rareza y grado")
		H.eq(info.material, "crystal", "material")
		H.eq(#W.of("recogida"), 1, "gema")
		H.eq(#W.of("sonido rotura"), 1, "sonido")
	end
end)

H.case("la rotura es tuya aunque ya estés picando la de al lado; la de otro, no", function()
	local W = world({ lag = 0.5 })
	local small = V(2, 3, 2) -- dentro del cono de delante: el personaje de prueba no tiene brazos y no se gira
	local a, b = W.stone(V(-1.2, 0, -4), { max = 1, size = small }), W.stone(V(1.4, 0, -4), { max = 40, size = small })
	local c = W.stone(V(10, 0, -8), { max = 5 })
	H.run(0.5)
	local mouse = W.hold(V(-1.2, 1.5, -3), 0.1)
	W.release(mouse)
	W.hold(V(1.4, 1.5, -3), 1)
	W.broken(c, 99)
	local list = W.of("rotura")
	H.eq(#list, 2, "roturas")
	H.eq(list[1].data.mio, true, "la primera es tuya")
	H.eq(list[1].data.mineral, "Piedra", "mineral")
	H.eq(list[2].data.mio, false, "la otra no")
	H.truthy(a.Parent == nil and b.Parent ~= nil, "la segunda sigue")
end)

H.case("roturas ajenas amontonadas: con tope, y las tuyas siempre", function()
	local W = world()
	for i = 1, 10 do W.broken(W.stone(V(i * 2, 0, -12)), 99) end
	H.eq(#W.of("rotura"), 1, "diez a la vez avisan una")
	for i = 1, 4 do
		H.run(0.2)
		W.broken(W.stone(V(i * 2, 0, -12)), 99)
	end
	H.eq(#W.of("rotura"), 5, "separadas avisan todas")
	W.broken(W.stone(V(0, 0, -400)), 99)
	H.eq(#W.of("rotura"), 5, "la que está lejísimos no")
end)

H.case("mochila llena: solo se pican el Bloque de la Suerte y la Megaveta", function()
	for _, o in { { nil, 0 }, { "Lucky", 1 }, { "Megaveta", 1 } } do
		local W = world({ full = true })
		W.stone(V(0, 0, -5), { max = 100, attrs = if o[1] then { [o[1]] = true } else {} })
		H.run(0.5)
		W.hold(V(0, 2, -3), 1)
		H.eq(math.min(#W.of("impacto"), 1), o[2], tostring(o[1]))
	end
end)

-- Codex, 25-12 05:47: a 24 de 25, al romper la Megaveta volaban gemas que nadie se llevaba.
H.case("gemas hacia ti solo si la roca las da: ni Megaveta, ni geoda gigante, ni Bloque de la Suerte", function()
	for _, o in { { "nada", 1 }, { "Pearl", 1 }, { "Megaveta", 0 }, { "Giant", 0 }, { "Lucky", 0 } } do
		for _, old in { false, true } do
			local W = world({ old = old })
			W.stone(V(0, 0, -5), { id = if o[1] == "nada" then "Cobre" else o[1], max = 3, attrs = { [o[1]] = true } })
			H.run(0.5)
			W.hold(V(0, 2, -3), 2.5)
			local where = o[1] .. (if old then " (servidor de antes)" else "")
			H.eq(#W.of("estallido"), 1, where .. ": se rompe")
			H.eq(W.of("estallido")[1].data.gemas, o[2] == 1, where .. ": gemas")
			H.eq(#W.of("sonido gema"), o[2], where .. ": gemas que llegan")
			H.eq(#W.of("ganancia"), o[2], where .. ": «+N»")
			H.eq(#W.of("recogida"), o[2], where .. ": evento de recogida")
		end
	end
end)

H.case("Megaveta y hielo: no se adelanta nada", function()
	local W = world()
	local big = W.stone(V(0, 0, -5), { max = 3, attrs = { Megaveta = true } })
	H.run(0.5)
	W.serve = false
	local mouse = W.hold(V(0, 2, -3), 1.5)
	W.release(mouse)
	for _, item in W.of("impacto") do
		H.eq(item.data.mordisco, 0, "mordisco") H.eq(item.data.ultimo, false, "último") H.eq(item.data.especial, "megaveta", "especial")
		H.eq(item.data.vida, 1, "vida")
	end
	H.eq(#W.of("fractura"), 0, "etapas")
	big:Destroy()
	table.clear(W.log)
	W.stone(V(0, 0, -5), { id = "Cobre", max = 3, attrs = { Ice = 5 } })
	H.run(0.3)
	W.hold(V(0, 2, -3), 1)
	H.truthy(#W.of("impacto") > 1, "se pica")
	for _, item in W.of("impacto") do
		H.eq(item.data.material, "ice", "material") H.eq(item.data.helada, true, "helada") H.eq(item.data.ultimo, false, "último")
	end
end)

H.case("perla y geoda gigante: su rareza y su nombre", function()
	local W = world()
	local pearl = W.stone(V(0, 0, -5), { id = "Perla", max = 5, attrs = { Pearl = true } })
	local info = W.E.ficha(pearl)
	H.eq(info.especial, "perla", "especial") H.eq(info.rareza, 3, "rareza")
	local giant = W.stone(V(9, 0, -5), { id = "Geoda gigante", max = 5, attrs = { Giant = true } })
	info = W.E.ficha(giant)
	H.eq(info.especial, "gigante", "especial") H.eq(info.rareza, 5, "rareza") H.eq(info.grado, 5, "grado")
	H.run(0.5)
	W.hold(V(0, 2, -3), 2)
	local broken = W.of("rotura")
	H.eq(#broken, 1, "se rompe") H.eq(broken[1].data.mineral, "Perla", "mineral") H.eq(broken[1].data.rareza, 3, "rareza de la rotura")
end)

H.case("golpe del meca: chispas, sonido y número una vez, y la rotura sale con su fuente", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5), { max = 4 })
	H.run(0.5)
	for i = 1, 4 do
		W.E.golpe(rock, V(0, 2, -3), V(0, 0, 1), { fuente = "meca", mio = true, potencia = 1 })
		rock:SetAttribute("HP", 4 - i)
		H.run(0.2)
	end
	for _, kind in { "chispas", "sonido", "numero", "impacto" } do H.eq(#W.of(kind), 4, kind) end
	H.eq(W.of("impacto")[4].data.ultimo, true, "último")
	H.eq(#W.of("fractura"), 3, "etapas")
	W.broken(rock, 7)
	H.eq(W.of("rotura")[1].data.fuente, "meca", "fuente") H.eq(W.of("rotura")[1].data.mio, true, "mía")
end)

H.case("un oyente que falla o espera no corta el golpe; quien atiende un evento sustituye al de siempre", function()
	local W = world()
	W.stone(V(0, 0, -5), { max = 40 })
	W.E.conectar("impacto", function() error("roto") end)
	W.E.conectar("impacto", function() task.wait(1) end)
	local seen = 0
	local off = W.E.conectar("impacto", function() seen += 1 end)
	H.run(0.5)
	local mouse = W.hold(V(0, 2, -3), 1)
	H.truthy(seen > 2, "sigue llegando")
	W.release(mouse)
	off()
	local before, sounds = seen, #W.of("sonido")
	W.E.atender("sonido", { "impacto" })
	local sparks = #W.of("chispas")
	W.hold(V(0, 2, -3), 1)
	H.eq(seen, before, "desconectado")
	H.eq(#W.of("sonido"), sounds, "el sonido de siempre calla")
	H.truthy(#W.of("chispas") > sparks, "los efectos siguen")
end)

H.case("un oyente que se desconecta dentro del evento no se salta al siguiente", function()
	local W = world()
	local got, off = {}, nil
	off = W.E.conectar("hallazgo", function() table.insert(got, "a") off() end)
	W.E.conectar("hallazgo", function() table.insert(got, "b") end)
	W.E.emitir("hallazgo", {})
	W.E.emitir("hallazgo", {})
	H.eq(table.concat(got, ""), "abb", "llamadas")
end)

H.finish("Tacto")
