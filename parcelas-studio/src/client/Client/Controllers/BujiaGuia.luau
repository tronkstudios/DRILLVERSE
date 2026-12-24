-- Bujía enseña a jugar al empezar (pensado para niños de 5 años): frases cortísimas, cada una con
-- un dibujo grande, y un aro que late sobre el botón que hay que tocar. Es el kit básico:
--   qué hay → picar → la mochila → vender → una mochila más grande → taladro nuevo → qué es una
--   mina → «¡ahora te toca a ti!».
-- No es una segunda guía: los pasos son la cadena de misiones de Bujía (MissionService) y la
-- tarjeta con flecha sigue siendo GuideController. Aquí Bujía solo explica lo que el servidor ya
-- ha confirmado (State y QuestState), así que al volver a entrar sigue donde iba y no repite lo
-- hecho. El único paso nuevo, «mochila más grande», se deduce de data.upgrades.Backpack (la mejora
-- Mochila de la tienda de TALADROS): GuideController lo enseña en la tarjeta con BujiaGuia.objetivo.
-- Se puede saltar (botón «Saltar» de la caja, dos toques, o la fila del menú de ajustes). Saltada o
-- terminada, se guarda en la partida (GuiaService) y no vuelve.
-- Piezas que reutiliza: BujiaDialogue (caja con su cara y el dibujo) y Spotlight (aro y cartel).
-- Bóveda: «First-Time User Experience and Onboarding» (una frase, un destino y un señalador; dibujos
-- antes que texto; recordatorio una sola vez; saltar con confirmación; quien vuelve sigue donde iba).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tutorial = require(Shared.Config.Tutorial)
local Zonas = require(Shared.Zonas)
local Mapas = require(Shared.Config.Mapas)
local Parcelas = require(Shared.Config.Parcelas)
local BujiaDialogue = require(script.Parent.BujiaDialogue)
local Spotlight = require(script.Parent.Spotlight)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)
local HudLayout = require(script.Parent.HudLayout)

local player = Players.LocalPlayer
local GUIA, ROTULOS = Tutorial.GUIA, Tutorial.GUIA_ROTULOS

local BujiaGuia = {}
BujiaGuia.LAST_STEP = 4 -- paso de la cadena de Bujía con el que acaba (4 = abrir la segunda zona: la mina;
-- en modo parcelas, 4 = hazte un robot: la segunda parcela se abre sola con el taladro y no acaba la guía)

-- ¿Ya no hay nada básico que explicar? En modo parcelas solo cuenta el paso de Bujía.
local function pasada(info, s)
	if (info.step or 0) > BujiaGuia.LAST_STEP then
		return true
	end
	return not Parcelas.ON and s ~= nil and (s.zones or 1) >= 2
end

local state, quest = nil, nil -- últimos State y QuestState
local remote = nil
local status = nil -- "nueva", "saltada", "hecha" (atributo GuiaBujia que pone GuiaService)
local active = false
local said = {} -- momentos ya contados en esta sesión
local before = nil -- foto de lo que había en la vuelta anterior: { step, progress, count, backpack, drill }
local lastMove, reminded = os.clock(), {}
local settingsLabel = nil -- rehace el texto de la fila del menú de ajustes

------------------------------------------------------------------ REGLAS (sin pantalla: se prueban)
-- Paso de la cadena de Bujía que se está haciendo, o nil si la guía ya no tiene nada que decir.
local function bujia(questState)
	local info = questState and questState.npcs and questState.npcs.Bujia
	if not info or (info.status ~= "active" and info.status ~= "ready" and info.status ~= "new") then
		return nil
	end
	return info
end

-- ¿Toca enseñar la mejora Mochila? Después de la primera venta (paso 3 o 4), si aún no la tiene
-- y le llega el dinero. Con la mochila llena, primero se vende (lo dice la tarjeta).
function BujiaGuia.mochilaPendiente(info, s)
	if not info or not s or type(s.upgrades) ~= "table" or type(s.upgradeCosts) ~= "table" then
		return false
	end
	local step = info.step or 0
	if step < 3 or step > BujiaGuia.LAST_STEP or (s.upgrades.Backpack or 0) > 0 then
		return false
	end
	local cost = s.upgradeCosts.Backpack
	return type(cost) == "number" and (s.coins or 0) >= cost and (s.backpackCount or 0) < (s.backpackCapacity or math.huge)
end

-- Gancho de GuideController.objective: el paso de la mochila en la tarjeta, con la flecha a la
-- tienda de taladros. Devuelve lo mismo que objective(), pero el destino como clave de tienda.
-- La clave «paso3m» mantiene el número del paso: la tarjeta no celebra al entrar ni al salir.
function BujiaGuia.objetivo(info, s, how)
	if not active or not BujiaGuia.mochilaPendiente(info, s) then
		return nil
	end
	local text = if how and how.shop then how.shop else "Acércate y pulsa E"
	if player:GetAttribute("OpenPanel") or player:GetAttribute("VentanaCentro") then
		text = "Toca el botón de la Mochila"
	end
	return "paso" .. tostring(info.step) .. "m", "¡Mochila más grande!", text, nil, "Mochila", "Taller"
end

------------------------------------------------------------------ PANTALLA
local function say(key, options)
	local lines = GUIA[key]
	if lines then
		BujiaDialogue.say(lines, options)
	end
end

local function once(key, options)
	if said[key] then
		return false
	end
	said[key] = true
	say(key, options)
	return true
end

local function ring(key, seconds)
	pcall(Spotlight.show, key, ROTULOS[key], { seconds = seconds or 6, dim = false })
end

-- Paseo por la pantalla: un círculo que parpadea sobre la pieza del HUD de la que habla la frase. En
-- pantallas bajas los botones están en la bandeja «Menú» (se abre sola) y la potencia no cabe en la
-- banda de arriba (se señala la meta del taladro siguiente, que es lo que la sube).
local BAND = { coins = true, bag = true, power = true }
local touring, opened = false, false
local function onLine(line)
	local key = line and line[4]
	local small = HudLayout.compact()
	if key then
		touring = true
		local tray = small and not BAND[key]
		if tray or opened then
			opened = tray
			player:SetAttribute("MenuAbierto", tray or nil)
		end
		if key == "power" and small then
			key = "meta"
		end
		Spotlight.clear()
		Spotlight.show(key, line[5], { seconds = 30, dim = true, circle = true })
	elseif touring then
		touring = false
		if opened then
			opened = false
			player:SetAttribute("MenuAbierto", nil)
		end
		Spotlight.clear()
	end
end

local function shop()
	local hud = player.PlayerGui:FindFirstChild("DrillverseHUD")
	return hud and hud:FindFirstChild("DrillShop")
end

-- La tienda de taladros se abre en «MEJORAR» mientras toca la mochila (lo lee DrillShop).
local function shopOpensOn(tab)
	local frame = shop()
	if frame and frame:GetAttribute("AbrirEn") ~= tab then
		frame:SetAttribute("AbrirEn", tab)
	end
end

local function finish(how)
	active = false
	shopOpensOn(nil)
	pcall(Spotlight.clear)
	BujiaDialogue.allowSkip(false)
	player:SetAttribute("BujiaHabla", nil)
	if remote then
		remote:FireServer(how)
	end
	status = how
	if settingsLabel then
		settingsLabel()
	end
end

-- ¿Está en el campamento? Las rocas y las minas están en otro mapa (Config/Mapas).
local function rootNow()
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end
local function atCamp()
	local root = rootNow()
	local map = root and Mapas.at(root.Position)
	return map ~= nil and map.id == "hub"
end

------------------------------------------------------------------ MOMENTOS
-- Se mira cada cuarto de segundo. Cada momento se cuenta una vez y solo cuando ha pasado de
-- verdad (lo confirma el servidor); el orden es el de la cadena.
local function step()
	local info = bujia(quest)
	if not info or not state then
		return
	end
	if pasada(info, state) then
		-- Ya ha abierto la segunda zona (o, en modo parcelas, se ha hecho un robot): la guía ha cumplido.
		if Parcelas.ON and said.robotCompra then
			once("robotHecho", { append = true })
			once("parcelas", { append = true })
			once("fin", { append = true })
		elseif said.mina then
			once("fin", { append = true })
		end
		finish("hecha")
		return
	end
	local now = {
		step = info.step or 0, progress = info.progress or 0, count = state.backpackCount or 0,
		backpack = state.upgrades and state.upgrades.Backpack or 0, drill = state.drill or 1,
	}
	local was = before or now
	before = now
	if now.step ~= was.step or now.progress ~= was.progress or now.count ~= was.count then
		lastMove = os.clock()
	end
	local full = now.count >= (state.backpackCapacity or math.huge)

	-- Recién llegado a la Pradera: qué hay y cómo se pica.
	if now.step == 1 and now.progress == 0 and now.count == 0 and not said.llegada then
		local root = rootNow()
		if root and Zonas.at(root.Position) == 1 and once("llegada", { append = touring }) then
			lastMove = os.clock()
			return
		end
	end
	-- Paso 1: romper 5 rocas.
	if now.step == 1 and (now.progress > 0 or now.count > 0) and once("primeraRoca") then
		ring("bag")
		return
	end
	-- Mochila llena, en cualquier paso: a vender.
	if full and once("llena") then
		ring("viajeVender", 8)
		return
	end
	-- Paso 2: vender (acaba de llegar el Minibot).
	if now.step == 2 and once("robot") then
		if now.count > 0 then
			ring("viajeVender", 8)
		end
		return
	end
	-- Paso 3: primera venta hecha.
	if now.step >= 3 and was.step < 3 and once("monedas") then
		return
	end
	-- Mochila más grande (la mejora Mochila de la tienda de TALADROS).
	if BujiaGuia.mochilaPendiente(info, state) then
		shopOpensOn("Upgrade")
		local frame = shop()
		if frame and frame.Visible then
			ring("mochila", 2)
			once("mochilaTienda")
		elseif once("mochila") or not Spotlight.current() then
			ring("drills", 6)
		end
		return
	end
	shopOpensOn(nil)
	if now.backpack > was.backpack and said.mochila and once("mochilaHecha") then
		local capacity = state.backpackCapacity or 0
		pcall(Spotlight.celebrate, "¡MOCHILA MÁS GRANDE!", "Caben " .. tostring(capacity) .. " piedras", "bag")
		return
	end
	-- Paso 3: comprar el taladro.
	if now.step == 3 and once("taladro", { append = true }) then
		return
	end
	-- Modo parcelas: el gachapón se explica la primera vez que vuelve al campamento (a por el taladro).
	if Parcelas.ON and now.step >= 3 and atCamp() and said.taladro and once("gachapon", { append = true }) then
		return
	end
	-- Paso 4: el taladro nuevo y la mina.
	if now.step >= 4 and was.step == 3 and once("taladroHecho") then
		return
	end
	if Parcelas.ON and now.step == 4 then
		-- Las botas (mejora de TALADROS) y después el robot. Todo con dibujo y con aro en el botón.
		if once("botas", { append = true }) then
			ring("drills", 6)
			return
		end
		local frame = shop()
		if frame and frame.Visible and not said.botasAro then
			said.botasAro = true
			ring("botas", 4)
			return
		end
		if once("robotCompra", { append = true }) then
			ring("shopRobots", 8)
			return
		end
	elseif now.step == 4 then
		if atCamp() then
			once("volver", { append = true })
		elseif once("mina", { append = true }) then
			return
		end
		local root = rootNow()
		if root and said.mina and not said.dentro then
			local zone = Zonas.at(root.Position)
			if zone and Zonas.inMine(zone, root.Position) and once("dentro") then
				once("fin", { append = true })
				finish("hecha")
				return
			end
		end
	end
	-- Recordatorio si se atasca: una vez por paso, la orden de ese paso.
	if os.clock() - lastMove > Tutorial.GUIA_RECORDAR and not BujiaDialogue.talking() and not reminded[now.step] then
		reminded[now.step] = true
		lastMove = os.clock()
		if now.step == 1 and not full then
			say(if atCamp() then "viajar" else "picar")
		elseif full or (now.step == 2 and now.count > 0) then
			say("vender")
			ring("viajeVender", 6)
		elseif Parcelas.ON and now.step == 4 then
			say("robotCompra")
			ring("shopRobots", 6)
		end
	end
end

------------------------------------------------------------------ AJUSTES
-- Fila «Guía de Bujía» en el menú del engranaje (ComfortButton), sin tocar su código. Si el menú
-- no existe, no pasa nada.
local function addSettings()
	local gui = player.PlayerGui:WaitForChild("Comodidad", 30)
	local card = gui and gui:WaitForChild("Opciones", 10)
	if not card or card:FindFirstChild("GuiaBujia") then
		return
	end
	local y = card.Size.Y.Offset
	card.Size += UDim2.fromOffset(0, 48)
	local button = Ui.make("TextButton", card, {
		Name = "GuiaBujia", Size = UDim2.new(1, -16, 0, 44), Position = UDim2.fromOffset(8, y - 4), BackgroundColor3 = Color3.fromRGB(255, 140, 40),
		Font = Enum.Font.FredokaOne, TextSize = 18, TextColor3 = Color3.fromRGB(10, 16, 26), AutoButtonColor = true,
	})
	Ui.make("UICorner", button, { CornerRadius = UDim.new(0, 10) })
	local function label()
		button.Text = if active then "Saltar la guía de Bujía" else "Ver la guía de Bujía"
	end
	label()
	settingsLabel = label
	button.Activated:Connect(function()
		SoundController.play("click")
		card.Visible = false
		if active then
			BujiaGuia.skip()
		else
			BujiaGuia.restart()
		end
		label()
	end)
end

------------------------------------------------------------------ ARRANQUE
function BujiaGuia.skip()
	if not active then
		return
	end
	BujiaDialogue.say(GUIA.saltar)
	finish("saltada")
end

-- Volver a verla desde los ajustes: empieza por el paso en que está la partida.
function BujiaGuia.restart()
	if active then
		return
	end
	if remote then
		remote:FireServer("volver")
	end
	status = "nueva"
	said, reminded, before = {}, {}, nil
	BujiaGuia.begin()
end

function BujiaGuia.begin()
	local info = bujia(quest)
	if not info or pasada(info, state) then
		return false -- partida que ya va avanzada: no se le explica lo básico
	end
	active = true
	lastMove = os.clock()
	BujiaDialogue.allowSkip(true)
	if settingsLabel then
		settingsLabel()
	end
	local fresh = (info.step or 0) <= 1 and (info.progress or 0) == 0 and (not state or (state.backpackCount or 0) == 0)
	if fresh then
		once("hola")
	else
		-- Vuelve a mitad: saludo corto. Lo ya hecho no se repite (se marca como contado).
		say("otraVez")
		said.hola, said.llegada, said.primeraRoca = true, true, true
		if (info.step or 0) >= 3 then
			said.robot, said.monedas = true, true
		end
		if (info.step or 0) >= 4 then
			said.taladro, said.taladroHecho = true, true
		end
	end
	return true
end

function BujiaGuia.isActive()
	return active
end

function BujiaGuia.start()
	task.spawn(function()
		-- Primero se escucha (el estado completo llega una sola vez, al acabar el arranque del cliente).
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		remotes:WaitForChild("State").OnClientEvent:Connect(function(new)
			state = new
		end)
		remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(new)
			quest = new
		end)
		remote = ReplicatedStorage:WaitForChild("GuiaBujia", 30)
		-- Sin el servidor de la guía no se sabe si ya la saltó: no se enseña (nunca molesta dos veces).
		if not remote then
			return
		end
		Spotlight.start()
		BujiaDialogue.start()
		local okGuide, Guide = pcall(require, script.Parent:FindFirstChild("GuideController"))
		if okGuide and type(Guide) == "table" then
			Guide.extra = BujiaGuia.objetivo -- la tarjeta enseña el paso de la mochila
		end
		BujiaDialogue.onSkip = BujiaGuia.skip
		BujiaDialogue.onLine = onLine
		task.spawn(function()
			local ok, err = pcall(addSettings)
			if not ok then
				warn("[BujiaGuia] ajustes:", err)
			end
		end)
		-- Espera a la partida (atributo del servidor), al estado y a que acabe la intro o el menú.
		local deadline = os.clock() + 60
		while os.clock() < deadline and (player:GetAttribute("GuiaBujia") == nil or not state or not quest) do
			task.wait(0.25)
		end
		local okIntro, Intro = pcall(require, script.Parent:FindFirstChild("IntroController"))
		while okIntro and type(Intro) == "table" and Intro.isRunning and Intro.isRunning() do
			task.wait(0.25)
		end
		while not player.Character do
			task.wait(0.25)
		end
		task.wait(1) -- que se vea el mundo antes de hablar
		status = player:GetAttribute("GuiaBujia")
		if status == "nueva" then
			BujiaGuia.begin()
		end
		local elapsed = 0
		RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed < 0.25 then
				return
			end
			elapsed = 0
			if not active then
				return
			end
			local talking = BujiaDialogue.talking()
			if (player:GetAttribute("BujiaHabla") == true) ~= talking then
				player:SetAttribute("BujiaHabla", talking or nil) -- GuideController calla su bocadillo
			end
			local ok, err = pcall(step)
			if not ok then -- un fallo de la guía nunca para el juego: se apaga y ya
				warn("[BujiaGuia]", err)
				active = false
				pcall(Spotlight.clear)
				player:SetAttribute("BujiaHabla", nil)
			end
		end)
	end)
end

return BujiaGuia
