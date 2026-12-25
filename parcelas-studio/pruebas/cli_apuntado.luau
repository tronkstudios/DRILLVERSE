-- Apuntado: con ratón y dedo se pica solo lo señalado; robots, puestos y ventanas tienen prioridad; el mando pica la
-- roca que ya lleva el contorno. Caso de partida: Codex, 25-12, un clic en la cabeza del Minibot picó la piedra de detrás.
local V = Vector3.new
local function world(opts)
	local W = H.client(opts)
	local hits, targets = {}, {}
	local nothing = function() end
	W.hits, W.targets = hits, targets
	W.STUBS["client/Controllers/DrillAnimator"] = {
		start = nothing, setDrilling = function(on) W.drilling = on end, aim = nothing, reach = function() return 5 end,
		hit = function(rock) table.insert(hits, rock) end, rockBroken = nothing, install = nothing, golpeAjeno = nothing,
		-- marcar solo guarda cuál toca; el contorno cambia cuando cambia la roca (DrillAnimator.update)
		marcar = function(r) if W.marked ~= r then W.marked = r; table.insert(targets, r or false) end end,
	}
	W.STUBS["client/Controllers/Effects"] = { setTarget = function(r) table.insert(targets, r or false) end }
	W.STUBS["client/Controllers/SoundController"] = { hit = nothing, setDrilling = nothing, play = nothing, rockBroken = nothing }
	W.said, W.asked = {}, 0
	W.STUBS["client/Controllers/AvisoCentral"] = { mochila = function() W.asked += 1; return W.center ~= false end }
	W.STUBS["client/Controllers/Toasts"] = { show = function(text) table.insert(W.said, text) end }
	W.STUBS["client/Controllers/FloatingNumbers"] = { start = nothing, myHit = nothing, finish = nothing, gain = nothing, rhythm = nothing }
	W.STUBS["client/Controllers/ComfortButton"] = { start = nothing }
	W.STUBS["client/Controllers/Objetivo"] = { pointer = function() return nil end }
	W.STUBS["client/Controllers/RockWearController"] = {
		topY = function(rock) return rock.Position.Y + rock.Size.Y / 2 end, visual = function(rock) return rock end, romper = function() return false end, preparar = nothing,
	}
	W.STUBS["client/Controllers/RockWearDespiece"] = { estilo = function() return "derrumbe" end, start = nothing }
	W.part({ name = "Suelo", size = V(200, 1, 200), at = V(0, -0.5, 0) })
	local tool = Instance.new("Tool", W.player.Character)
	tool:SetAttribute("DrillId", 1)
	W.controller = W.require("client/Controllers/DrillController")
	W.controller.setHitsPerSecond(4)
	W.controller.start()
	-- El servidor contesta a cada golpe quitando un poco de vida (W.mute: como si lo rechazara).
	local remote = W.service("ReplicatedStorage").Remotes.Drill
	local send = remote.FireServer
	function remote:FireServer(rock, weak)
		send(self, rock, weak)
		if not W.mute then rock:SetAttribute("HP", rock:GetAttribute("HP") - 1e-3) end
	end
	function W.click(kind, at, hold)
		local x, y = W.screen(at)
		local object = W.press(kind, x, y)
		H.run(hold or 1.5)
		return object, x, y
	end
	function W.chosen()
		local value = W.player:FindFirstChild("RocaElegida")
		return value and value.Value
	end
	return W
end
local function robot(W, at, parts)
	local miners = W.workspace:FindFirstChild("Miners") or Instance.new("Folder", W.workspace)
	miners.Name = "Miners"
	local model = Instance.new("Model", miners)
	model.Name = "Minibot"
	for _, o in parts or { { V(0, 1.5, 0), V(2, 3, 1.5) }, { V(0, 3.8, 0), V(2, 1.6, 1.6) } } do
		W.part({ name = "Cuerpo", size = o[2], at = at + o[1], collide = false, parent = model })
	end
	return model
end

H.case("ratón sobre una roca: se pica esa", function()
	local W = world()
	local rock, other = W.stone(V(0, 0, -5)), W.stone(V(5, 0, -4))
	W.click("raton", V(0, 2, -4))
	H.truthy(#W.hits > 0, "hay golpes")
	for _, hit in W.hits do H.eq(hit, rock, "roca picada") end
	H.eq(W.chosen(), rock, "roca publicada")
end)

H.case("ratón y dedo en el suelo: no se pica nada, aunque haya una roca delante", function()
	for _, kind in { "raton", "dedo" } do
		local W = world()
		W.stone(V(0, 0, -5))
		local object = W.click(kind, V(4.5, 0, -1))
		H.eq(#W.hits, 0, kind .. ": golpes")
		H.eq(#W.fired, 0, kind .. ": peticiones al servidor")
		H.eq(W.chosen(), nil, kind .. ": roca publicada")
		W.release(object)
	end
end)

H.case("clic en la cabeza del robot con la roca detrás: ni pica ni gira la broca", function()
	-- Sin el módulo del lote de robots: cualquier robot se queda la pulsación.
	local real = SOURCES["client/Controllers/RobotToque"]
	SOURCES["client/Controllers/RobotToque"] = nil
	for _, kind in { "raton", "dedo" } do
		local W = world()
		W.stone(V(0, 0, -6))
		robot(W, V(0, 0, -2.5))
		W.click(kind, V(0, 3.8, -2.5))
		H.eq(#W.hits, 0, kind .. ": golpes")
		H.eq(W.drilling, false, kind .. ": broca")
	end
	SOURCES["client/Controllers/RobotToque"] = real
end)

H.case("con el RobotToque de verdad: tocar la cara de TU robot abre su ventana y no pica; el de otro no tapa la roca", function()
	if not SOURCES["client/Controllers/RobotToque"] then return end
	function I:GetBoundingBox() return CFrame.new(self:FindFirstChildWhichIsA("BasePart").Position + V(0, 1, 0)), V(2, 5, 1.6) end
	for _, kind in { "raton", "dedo" } do
		for _, mio in { true, false } do
			local W = world()
			local rock = W.stone(V(0, 0, -6))
			local model = robot(W, V(0, 0, -2.5))
			model:SetAttribute("OwnerId", if mio then W.player.UserId else 99)
			rawset(model, "PrimaryPart", model:FindFirstChildWhichIsA("BasePart"))
			local opened = 0
			W.require("client/Controllers/RobotToque").start(function(which) if which == model then opened += 1 end end)
			H.run(0.2)
			local object = W.click(kind, V(0, 3.8, -2.5), 0.2)
			W.release(object)
			H.run(0.5)
			H.eq(opened, if mio then 1 else 0, kind .. ": abre la ventana, mío=" .. tostring(mio))
			H.eq(W.drilling == true, false, kind .. ": broca parada al soltar")
			if mio then
				H.eq(#W.hits, 0, kind .. ": golpes")
			else
				H.truthy(W.hits[1] == rock, kind .. ": el robot de otro no tapa la roca")
			end
		end
	end
end)

H.case("RobotToque del lote de robots manda si está", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5))
	local asked = 0
	Instance.new("ModuleScript")
	SOURCES["client/Controllers/RobotToque"] = "return {}"
	W.STUBS["client/Controllers/RobotToque"] = { bajo = function(p) asked += 1; return if asked == 1 then {} else nil end }
	local object = W.click("raton", V(0, 2, -4), 0.5)
	H.eq(#W.hits, 0, "primera pulsación, del robot")
	W.release(object)
	W.click("raton", V(0, 2, -4))
	SOURCES["client/Controllers/RobotToque"] = nil
	H.truthy(#W.hits > 0 and W.hits[1] == rock, "segunda pulsación, de la roca")
end)

H.case("puesto con su botón a la vista, ClickDetector y personaje: la pulsación es suya", function()
	for i = 1, 3 do
		local W = world()
		W.stone(V(0, 0, -8))
		local model = Instance.new("Model", W.workspace)
		local body = W.part({ name = "Geoda", size = V(3, 5, 3), at = V(0, 2.5, -3), parent = model })
		if i == 1 then
			local prompt = Instance.new("ProximityPrompt", body)
			W.prompts.PromptShown:Fire(prompt)
		elseif i == 2 then
			Instance.new("ClickDetector", model)
		else
			Instance.new("Humanoid", model)
		end
		W.click("raton", V(0, 3, -1.5))
		H.eq(#W.hits, 0, "golpes en el caso " .. i)
		H.eq(W.drilling, false, "broca en el caso " .. i)
	end
end)

H.case("ventana opaca encima de la roca: no se pica; una marca de la guía, sí", function()
	local W = world()
	W.stone(V(0, 0, -5))
	local gui = Instance.new("ScreenGui", W.gui)
	local panel = Instance.new("Frame", gui)
	panel.AbsoluteSize, panel.BackgroundTransparency = H.Vector2.new(300, 200), 0
	W.guiAt = { panel }
	W.release((W.click("raton", V(0, 2, -4))))
	H.eq(#W.hits, 0, "con la ventana")
	local mark = Instance.new("BillboardGui", W.gui)
	local finger = Instance.new("Frame", mark)
	finger.AbsoluteSize, finger.BackgroundTransparency = H.Vector2.new(120, 120), 0
	local pills = Instance.new("ScreenGui", W.gui)
	pills.Name = "DrillverseRecompensas"
	local pill = Instance.new("Frame", pills)
	pill.AbsoluteSize, pill.BackgroundTransparency = H.Vector2.new(140, 38), 0.15
	W.guiAt = { finger, pill }
	W.click("raton", V(0, 2, -4))
	H.truthy(#W.hits > 0, "con una marca flotante se pica")
end)

H.case("roca tapada por una pared: no se pica; tapada por hierba o por algo invisible, sí", function()
	local W = world()
	W.stone(V(0, 0, -5))
	local wall = W.part({ name = "Muro", size = V(8, 12, 1), at = V(0, 6, 3) })
	W.release((W.click("raton", V(0, 2, -4))))
	H.eq(#W.hits, 0, "con la pared")
	wall:Destroy()
	W.part({ name = "Hierba", size = V(8, 12, 1), at = V(0, 6, 3), collide = false })
	W.part({ name = "Limite", size = V(8, 12, 1), at = V(0, 6, 5), alpha = 1 })
	W.click("raton", V(0, 2, -4))
	H.truthy(#W.hits > 0, "con adorno y límite invisible")
end)

H.case("el cristal que sobresale de la pieza y el borde con el dedo cuentan como la roca", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5), { size = V(3, 2, 3), height = 5, radius = 2.4 })
	W.STUBS["client/Controllers/RockWearController"].topY = function(r) return r.Position.Y - r.Size.Y / 2 + (r:GetAttribute("Height") or 4) end
	W.release((W.click("raton", V(0.4, 4.2, -5), 0.6)))
	H.truthy(W.hits[1] == rock, "ratón en la punta del cristal")
	table.clear(W.hits)
	local x, y = W.screen(V(2.4, 1.5, -5))
	local object = W.press("raton", x + 12, y)
	H.run(0.6)
	H.eq(#W.hits, 0, "ratón 12 px fuera")
	W.release(object)
	W.press("dedo", x + 12, y)
	H.run(0.6)
	H.truthy(W.hits[1] == rock, "dedo 12 px fuera")
end)

H.case("dedo que empieza en el suelo para girar la cámara: no engancha rocas al pasar por encima", function()
	local W = world()
	W.stone(V(0, 0, -5))
	local object = W.click("dedo", V(4.5, 0, -1), 0.3)
	W.drag(object, W.screen(V(0, 2, -4)))
	H.run(1)
	H.eq(#W.hits, 0, "golpes")
end)

H.case("la roca pulsada se conserva aunque se mueva la cámara o cruce un robot", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5))
	W.stone(V(4, 0, -5))
	W.click("raton", V(0, 2, -4), 0.6)
	W.lookFrom(V(4, 14, 18), V(6, 3, -4))
	robot(W, V(0, 0, -1))
	H.run(0.8)
	H.truthy(#W.hits >= 4, "sigue picando")
	for _, hit in W.hits do H.eq(hit, rock, "roca picada") end
end)

H.case("al romperse la roca con el ratón quieto no se salta a la de al lado", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5))
	W.stone(V(4.6, 0, -5))
	W.click("raton", V(0, 2, -4), 0.6)
	local before = #W.hits
	rock:Destroy()
	H.run(1.5)
	H.eq(#W.hits, before, "golpes después de romperla")
	H.eq(W.chosen(), nil, "roca publicada")
end)

H.case("mando: la roca de delante lleva el contorno antes de pulsar y es la que se pica", function()
	local W = world()
	W.input.PreferredInput = Enum.PreferredInput.Gamepad
	local rock = W.stone(V(0, 0, -5))
	W.stone(V(0, 0, 6))
	H.run(0.5)
	H.eq(W.chosen(), rock, "publicada sin pulsar")
	H.eq(W.targets[#W.targets], rock, "contorno sin pulsar")
	W.press("mando")
	H.run(1)
	H.truthy(#W.hits > 0, "hay golpes")
	for _, hit in W.hits do H.eq(hit, rock, "roca picada") end
end)

H.case("mando entre dos rocas casi igual de cerca: no salta de una a otra", function()
	local W = world()
	W.input.PreferredInput = Enum.PreferredInput.Gamepad
	W.stone(V(-2.6, 0, -4.4))
	W.stone(V(2.6, 0, -4.4))
	H.run(0.5)
	local first = W.chosen()
	H.truthy(first, "hay roca elegida")
	W.press("mando")
	for i = 1, 20 do
		W.root.Position = V(if i % 2 == 0 then 0.25 else -0.25, 3, 0)
		H.run(0.1)
	end
	for _, hit in W.hits do H.eq(hit, first, "roca picada") end
end)

H.case("mando: manda la roca de delante, no la piedra de bienvenida marcada por la guía", function()
	local W = world()
	W.input.PreferredInput = Enum.PreferredInput.Gamepad
	local front = W.stone(V(0, 0, -5))
	local zone = Instance.new("Folder", W.workspace)
	zone.Name = "CanteraBienvenida"
	local welcome = W.stone(V(10, 0, -9), { attrs = { Bienvenida = 1 } })
	welcome.Parent = zone
	H.run(0.5)
	H.eq(W.chosen(), front, "publicada")
	local object = W.press("mando")
	H.run(0.2)
	W.release(object)
	H.run(1.5)
	for _, hit in W.hits do H.eq(hit, front, "roca picada") end
	-- Sin otra al alcance, la de bienvenida se marca antes de pulsar y vale una pulsación corta.
	front:Destroy()
	table.clear(W.hits)
	H.run(0.5)
	H.eq(W.chosen(), welcome, "publicada la de bienvenida")
	H.eq(W.targets[#W.targets], welcome, "con su contorno")
end)

H.case("arrastre de 130 px desde una piedra de bienvenida: mira, no pica al soltar", function()
	local W = world()
	local zone = Instance.new("Folder", W.workspace)
	zone.Name = "CanteraBienvenida"
	W.stone(V(0, 0, -9), { attrs = { Bienvenida = 1 } }).Parent = zone
	local x, y = W.screen(V(0, 2, -7))
	local object = W.press("dedo", x, y)
	for i = 1, 6 do
		W.drag(object, x + i * 22, y)
		H.run(0.034)
	end
	W.release(object)
	H.run(2)
	H.eq(#W.hits, 0, "golpes")
	H.eq(W.player:GetAttribute("PicarUna"), nil, "sin picado automático")
	-- Un toque de verdad sí.
	object = W.press("dedo", x, y)
	H.run(0.1)
	W.drag(object, x + 5, y + 4)
	W.release(object)
	H.eq(W.player:GetAttribute("PicarUna"), true, "un toque corto la pica entera")
end)

H.case("dedo mantenido en una roca: se puede girar la cámara sin dejar de picarla", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5))
	W.stone(V(5, 0, -5))
	local object, x, y = W.click("dedo", V(0, 2, -4), 0.6)
	W.drag(object, W.screen(V(5, 2, -4)))
	H.run(1)
	H.truthy(#W.hits >= 4, "sigue picando")
	for _, hit in W.hits do H.eq(hit, rock, "roca picada") end
end)

H.case("un dedo en el suelo no impide picar con el otro", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5))
	W.click("dedo", V(-6, 0, 2), 0.3)
	W.click("dedo", V(0, 2, -4), 1)
	H.truthy(#W.hits > 0 and W.hits[1] == rock, "pica con el segundo")
end)

H.case("otra planta: desde la orilla no se golpea la roca de 12 studs más abajo; se baja hasta ella", function()
	local W = world()
	W.workspace:FindFirstChild("Suelo"):Destroy()
	local rock = W.stone(V(0, -12, -4))
	W.lookFrom(V(0, 20, 4), V(0, -10, -4))
	local object = W.click("raton", V(0, -8.2, -4))
	H.eq(#W.hits, 0, "golpes desde arriba")
	H.truthy(#W.moves > 0, "va hacia ella")
	W.root.Position = V(0, -9, 0)
	H.run(1)
	H.truthy(#W.hits > 0 and W.hits[1] == rock, "ya abajo, la pica")
	W.release(object)
	table.clear(W.hits)
	W.input.PreferredInput = Enum.PreferredInput.Gamepad
	W.root.Position = V(0, 3, 0)
	H.run(0.5)
	H.eq(W.chosen(), nil, "el mando no la elige desde arriba")
end)

H.case("roca de una planta más alta: ni se pica ni se camina", function()
	local W = world()
	W.stone(V(0, 12, -5))
	W.lookFrom(V(0, 24, 18), V(0, 13, -5))
	W.click("raton", V(0, 14, -4))
	H.eq(#W.hits, 0, "golpes")
	H.eq(#W.moves, 0, "pasos")
end)

H.case("abrir una ventana, viajar o montar suelta la pulsación: no sigue al cerrarla", function()
	for i = 1, 3 do
		local W = world()
		W.stone(V(0, 0, -5))
		local set = function(v)
			if i == 1 then W.player:SetAttribute("OpenPanel", v and "Misiones" or nil)
			elseif i == 2 then W.player:SetAttribute("Viajando", v and "Cueva" or nil)
			else W.player.Character:SetAttribute("Riding", v or nil) end
		end
		local object = W.click("raton", V(0, 2, -4), 0.6)
		set(true)
		H.run(0.3)
		local before = #W.hits
		set(nil)
		H.run(1)
		H.eq(#W.hits, before, "golpes al cerrar, caso " .. i)
		W.release(object)
		W.click("raton", V(0, 2, -4), 0.6)
		H.truthy(#W.hits > before, "con otra pulsación sí, caso " .. i)
	end
end)

H.case("en el meca no se pisan ni Taladrando ni el contorno", function()
	local W = world()
	W.stone(V(0, 0, -5))
	W.release((W.click("raton", V(0, 2, -4), 0.6)))
	H.run(0.3)
	W.player:SetAttribute("ConMecha", true)
	H.run(0.3)
	table.clear(W.targets)
	W.player:SetAttribute("Taladrando", true)
	H.run(1)
	H.eq(W.player:GetAttribute("Taladrando"), true, "atributo del meca")
	H.eq(#W.targets, 0, "contorno")
end)

H.case("geoda: su pieza invisible Body para el clic; el cuerpo de otro jugador no", function()
	local W = world()
	local rock = W.stone(V(0, 0, -5))
	local stand = Instance.new("Model", W.workspace)
	stand:AddTag("GachaMachine")
	W.part({ name = "Body", size = V(4.7, 4, 4.7), at = V(0, 2, 0.5), alpha = 1, collide = false, parent = stand })
	W.release((W.click("raton", V(0, 2, -4))))
	H.eq(#W.hits, 0, "con la geoda delante")
	stand:Destroy()
	local other = Instance.new("Player", W.Players)
	local body = W.giveCharacter(other, V(0, 3, 0.5))
	W.part({ name = "Torso", size = V(4, 5, 1), at = V(0, 3, 0.5), parent = body })
	W.click("raton", V(0, 2, -4))
	H.truthy(#W.hits > 0 and W.hits[1] == rock, "con otro jugador delante")
end)

-- Codex, 25-12 05:43: a 25 de 25, la Megaveta no recibía golpes y el mando se quedaba sin objetivo también con el Bloque.
H.case("mochila llena: Megaveta y Bloque de la Suerte se pican igual que con sitio; las demás no", function()
	for _, kind in { "raton", "dedo", "mando" } do
		for _, attr in { "Megaveta", "Lucky", "nada" } do
			local count = {}
			for _, used in { 24, 25 } do
				local W = world()
				W.fromServer("State", { backpackCount = used, backpackCapacity = 25, power = 1 })
				local rock = W.stone(V(0, 0, -5), { max = 1e6, attrs = { [attr] = true } })
				if kind == "mando" then
					W.release((W.press("mando")))
					H.run(0.5)
					H.eq(W.targets[#W.targets] == rock, used == 24 or attr ~= "nada", attr .. " " .. used .. ": contorno del mando antes de pulsar")
				end
				W.click(kind, V(0, 2, -3), 5)
				count[used] = #W.hits
				if used == 25 and attr == "nada" then
					H.eq(W.player:GetAttribute("PicarEspera"), "mochila", kind .. ": avisa")
				end
			end
			H.truthy(count[24] >= 18, kind .. " " .. attr .. ": golpes con sitio " .. count[24])
			H.eq(count[25], if attr == "nada" then 0 else count[24], kind .. " " .. attr .. ": golpes con la mochila llena")
		end
	end
end)

H.case("mando con la mochila llena y una roca normal más cerca: elige la Megaveta", function()
	local W = world()
	W.fromServer("State", { backpackCount = 25, backpackCapacity = 25, power = 1 })
	W.stone(V(1.5, 0, -3), { size = V(2, 3, 2) })
	local big = W.stone(V(-1, 0, -6), { attrs = { Megaveta = true } })
	W.press("mando")
	H.run(1)
	H.truthy(#W.hits > 0, "hay golpes")
	for _, hit in W.hits do H.eq(hit, big, "roca") end
end)

-- Codex, 25-12 05:47: siete golpes seguidos rechazados por lejos sin que el personaje se acercase. Aquí el personaje anda
-- y cae de verdad, y se cuenta lo que el servidor rechazaría (DrillReach.counts).
local function walker(o)
	local W = world()
	local reach = W.require("shared/DrillReach")
	W.good, W.far = 0, 0
	local remote = W.service("ReplicatedStorage").Remotes.Drill
	local answer = remote.FireServer
	function remote:FireServer(rock, weak)
		if reach.counts(W.root.Position, rock) then W.good += 1 else W.far += 1 end
		answer(self, rock, weak)
	end
	local humanoid = W.player.Character.Humanoid
	function humanoid:Move(v)
		table.insert(W.moves, v)
		local p = W.root.Position + v * 16 / 30
		if not (W.wall and p.Z < W.wall) then W.root.CFrame = CFrame.new(p) * W.root.CFrame.Rotation end
	end
	W.STUBS["client/Controllers/DrillAnimator"].aim = function(p) -- el personaje se gira hacia la roca
		local at = W.root.Position
		if p and (p - at).Magnitude > 0.1 then W.root.CFrame = CFrame.lookAt(at, V(p.X, at.Y, p.Z)) end
	end
	-- Suelo a la altura 0 y, más allá de o.edge, a la altura o.base. o.jump = salta sin parar.
	local clock = 0
	W.service("RunService").RenderStepped:Connect(function()
		clock += 1 / 30
		local p = W.root.Position
		local floor = if o.edge and p.Z < o.edge then o.base else 0
		local hop = if o.jump then math.abs(math.sin(clock * 4)) * 7.2 else 0
		local y = math.max(floor + 3 + hop, p.Y - 40 / 30)
		rawset(humanoid, "FloorMaterial", if y - floor - 3 < 0.3 then Enum.Material.Grass else Enum.Material.Air)
		W.root.CFrame = CFrame.new(V(p.X, y, p.Z)) * W.root.CFrame.Rotation
	end)
	return W
end

H.case("mochila llena y roca lejos: lo dice, sin caminar ni pedir golpes que el servidor va a rechazar", function()
	for _, kind in { "raton", "dedo" } do
		for _, center in { true, false } do
			local W = walker({})
			W.center = center
			W.fromServer("State", { backpackCount = 25, backpackCapacity = 25, power = 1 })
			W.stone(V(0, 0, -25))
			W.click(kind, V(0, 2, -23), 9)
			H.eq(W.far, 0, kind .. ": rechazados")
			H.eq(#W.moves, 0, kind .. ": pasos")
			H.eq(W.player:GetAttribute("PicarEspera"), "mochila", kind .. ": motivo")
			H.truthy(W.asked >= 1, kind .. ": aviso del centro")
			H.eq(#W.said > 0 and string.find(W.said[1], "Mochila llena", 1, true) ~= nil, not center, kind .. ": aviso del carril si el centro no puede")
		end
	end
	local W = walker({})
	W.fromServer("State", { backpackCount = 25, backpackCapacity = 25, power = 1 })
	W.stone(V(0, 0, -6))
	W.click("raton", V(0, 2, -4), 6)
	H.truthy(W.good >= 2 and W.good <= 3 and W.far == 0, "al lado sí se pregunta, cada 2,5 s: " .. W.good)
end)

H.case("roca alta de la capa de abajo: se baja hasta ella y no se manda ni un golpe de más", function()
	for _, height in { 4.5, 7, 9, 12 } do
		for _, base in { -12, -10, -8, -5, -3 } do
			for _, d in { 5, 9, 20 } do
				local W = walker({ edge = -d + 4, base = base })
				W.workspace:FindFirstChild("Suelo"):Destroy()
				W.stone(V(0, base, -d), { size = V(4, 3, 4), height = height, radius = 3, max = 1e6 })
				W.STUBS["client/Controllers/RockWearController"].topY = function(r) return r:GetAttribute("SpawnPos").Y + r:GetAttribute("Height") end
				W.lookFrom(V(0, 22, 8), V(0, base + 2, -d))
				W.click("raton", V(0, base + 1.4, -d + 1.9), 6)
				local where = string.format("alto %g, base %d, a %d", height, base, d)
				H.eq(W.far, 0, where .. ": rechazados")
				H.truthy(W.good > 0, where .. ": acaba picándola")
			end
		end
	end
end)

H.case("saltando no se mandan golpes desde demasiado arriba", function()
	for _, base in { 0, -4, -6 } do
		local W = walker({ jump = true })
		W.workspace:FindFirstChild("Suelo"):Destroy()
		W.stone(V(0, base, -5), { size = V(4, 3, 4), height = 5, radius = 2.4, max = 1e6 })
		W.click("raton", V(0, base + 1.5, -3), 4)
		H.eq(W.far, 0, "rechazados con la base a " .. base)
	end
end)

H.case("algo corta el paso: para, lo dice una vez y, al moverse a mano, lo vuelve a intentar", function()
	for _, kind in { "raton", "dedo" } do
		local W = walker({})
		W.wall = -6
		W.stone(V(0, 0, -25), { max = 1e6 })
		W.click(kind, V(0, 2, -23), 4)
		local steps = #W.moves
		H.run(3)
		H.eq(#W.moves, steps, kind .. ": deja de empujar")
		H.eq(W.good + W.far, 0, kind .. ": golpes")
		H.eq(#W.said, 1, kind .. ": avisos")
		H.truthy(string.find(W.said[1], "^Acércate"), kind .. ": dice qué hacer")
		H.eq(W.player:GetAttribute("PicarEspera"), "lejos", kind .. ": motivo")
		W.wall = nil
		W.root.Position += V(2, 0, 0)
		H.run(4)
		H.truthy(W.good > 0 and W.far == 0, kind .. ": llega y pica")
		H.eq(#W.said, 1, kind .. ": sin repetir el aviso")
	end
end)

H.case("el servidor no cuenta los golpes: a los dos segundos para y lo dice; con otra pulsación, vuelve", function()
	for _, kind in { "raton", "dedo", "mando" } do
		local W = world()
		local rock = W.stone(V(0, 0, -5), { max = 50 })
		H.run(0.5)
		W.mute = true
		local object = W.click(kind, V(0, 2, -3), 6)
		H.truthy(#W.hits >= 6 and #W.hits <= 10, kind .. ": golpes antes de parar " .. #W.hits)
		H.eq(#W.said, 1, kind .. ": avisos")
		W.release(object)
		W.mute = false
		local before = #W.hits
		W.click(kind, V(0, 2, -3), 4)
		H.truthy(#W.hits >= before + 14 and W.hits[#W.hits] == rock, kind .. ": sigue sin cortes")
		H.eq(#W.said, 1, kind .. ": sin más avisos")
	end
end)

H.finish("Apuntado")
