-- Tutorial de Bujía en pantalla. El servidor dice en qué paso está la partida
-- (TutorialService); aquí se decide qué dice Bujía, qué se ilumina y cuándo ayudar.
--   BujiaDialogue   la caja con su retrato y el texto
--   Spotlight       el foco sobre el HUD y los carteles de los momentos grandes
--   GuideController la tarjeta de objetivo, la flecha y el rastro en el mundo (la única
--                   instrucción fija; Bujía comenta, no manda una segunda cosa)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tutorial = require(Shared.Config.Tutorial)
local Drills = require(Shared.Config.Drills)
local IconosTexto = require(Shared.IconosTexto)
local NumberFormat = require(Shared.NumberFormat)
local BujiaDialogue = require(script.Parent.BujiaDialogue)
local GuideController = require(script.Parent.GuideController)
local IntroController = require(script.Parent.IntroController)
local SoundController = require(script.Parent.SoundController)
local Spotlight = require(script.Parent.Spotlight)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local LINES, CALLOUTS = Tutorial.LINES, Tutorial.CALLOUTS

local TutorialController = {}
local remote, state = nil, nil -- state = { status, step, replay, begun, resumed, tips, tracked }
local game_, quest = nil, nil -- últimos State y QuestState
local said = {} -- frases que solo se dicen una vez por sesión
local started = false

local function ask(action, arg)
	task.spawn(function()
		pcall(remote.InvokeServer, remote, action, arg)
	end)
end

local function running()
	return started and state ~= nil and (state.status == "active" or state.replay)
end

local function sayOnce(key, options)
	if not said[key] then
		said[key] = true
		BujiaDialogue.say(LINES[key], options)
	end
end

-- Hace algo cuando la pantalla queda libre (sin cajas ni ventanas), o a los "limit" segundos.
local function whenFree(limit, callback)
	local step = state and state.step
	task.spawn(function()
		task.wait(0.3)
		local deadline = os.clock() + limit
		while BujiaDialogue.busy() and os.clock() < deadline do
			task.wait(0.2)
		end
		callback(step)
	end)
end

------------------------------------------------------------------ EL HUD SE VA DESCUBRIENDO
-- Cada botón aparece cuando empieza a servir. Al acabar, saltar o si algo falla, sale todo.
-- viajeVender y viajeMinas son los botones de viaje del HUD (atributo Tutorial): VENDER sale al
-- tocar vender y MINAS al estrenar el taladro, para no sacar al jugador de la cantera antes.
local REVEAL = { inventory = 2, robots = 3, viajeVender = 3, drills = 4, viajeMinas = 5, quests = 6, shopRobots = 6, mine = 6 }
local ORDER = { rock = 1, bag = 2, sell = 3, drill = 4, power = 5, done = 6 }
local hidden = {}

local function revealHud(level)
	for key, needed in REVEAL do
		if level >= needed then
			local target = hidden[key]
			hidden[key] = nil
			if target and target.Parent then
				target.Visible = true
				if not Ui.reducedMotion() then
					local scale = target:FindFirstChild("Aparecer") or Ui.make("UIScale", nil, { Name = "Aparecer" })
					-- Un objeto solo admite un UIScale: si ya tiene otro (pulsar), se usa ese.
					local own = target:FindFirstChildOfClass("UIScale")
					if own then
						scale = own
					else
						scale.Parent = target
					end
					scale.Scale = 0.2
					TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
			end
		elseif not hidden[key] then
			-- Solo a cuentas nuevas: a quien ya jugaba no se le quita ningún botón.
			local target = state and state.tracked and Spotlight.find(key)
			if target and target.Visible then
				hidden[key] = target
				target.Visible = false
			end
		end
	end
end

------------------------------------------------------------------ PASOS
-- Objetivo propio para la tarjeta cuando la cadena de misiones no lo cubre.
local function override()
	if not running() then
		return nil
	end
	local step = state.step
	if step == "power" then
		return "estreno", "Estrena tu taladro", "Rompe una roca y compara", nil, GuideController.nearestRock()
	elseif state.replay then
		if step == "rock" or step == "bag" then
			return "rep" .. step, if step == "rock" then "Rompe una roca" else "Rompe dos más", BujiaDialogue.format("[[PICAR]]", true), nil, GuideController.nearestRock()
		elseif step == "sell" then
			if game_ and game_.backpackCount == 0 then
				return "repllena", "Llena la mochila", "Rompe una roca y luego véndela", nil, GuideController.nearestRock()
			end
			-- Sin flecha al puesto: el botón VENDER del HUD lleva (encargo de Josemi, 19-12).
			return "repvende", "¡Toca VENDER!", "El botón VENDER te lleva al puesto", nil, nil
		elseif step == "shop" then
			return "reptienda", "Visita la tienda", "Taladros, en la plaza", nil, GuideController.nearestShop("Drills")
		end
	end
	return nil
end

local function celebrateDrill(from)
	local now, before = Drills[game_ and game_.drill or 2], Drills[from or 1]
	Spotlight.celebrate("¡" .. now.name:upper() .. "!", "Potencia " .. NumberFormat(before.power) .. "  ▶  " .. NumberFormat(now.power), IconosTexto.elige({ string.format("drill%02d", game_ and game_.drill or 2), "drill" }))
end

-- La tienda se abre en «Comprar» mientras toca el primer taladro (lo lee DrillShop).
local function shopTab(tab)
	local gui = player.PlayerGui:FindFirstChild("DrillverseHUD")
	local shop = gui and gui:FindFirstChild("DrillShop")
	if shop then
		shop:SetAttribute("AbrirEn", tab)
	end
end

local function enter(step, previous)
	Spotlight.clear()
	shopTab(if step == "drill" and not state.replay then "Buy" else nil)
	revealHud(if state.replay then 6 else ORDER[step] or 6)
	if state.replay then
		if step == "rock" then
			BujiaDialogue.say(LINES.replay)
		elseif step == "bag" then
			BujiaDialogue.say(LINES.firstRock)
			Spotlight.show("bag", CALLOUTS.bag, { seconds = 6, dim = true })
		elseif step == "sell" then
			BujiaDialogue.say(LINES.sell)
		elseif step == "shop" then
			BujiaDialogue.say(LINES.shop)
			Spotlight.show("coins", CALLOUTS.coins, { seconds = 5 })
		end
		return
	end
	if previous == nil then -- al entrar: bienvenida, o seguir donde estaba
		if step == "rock" and not state.resumed then
			BujiaDialogue.say(LINES.welcome)
		else
			BujiaDialogue.say(LINES.resume)
			if LINES[step] and step ~= "power" then
				BujiaDialogue.say(LINES[step], { append = true })
			end
		end
		return
	end
	if step == "bag" then
		BujiaDialogue.say(LINES.firstRock)
		Spotlight.show("bag", CALLOUTS.bag, { seconds = 6, dim = true })
	elseif step == "sell" then -- acaba de salir el Minibot en su caja
		BujiaDialogue.say(LINES.robot)
		if game_ and game_.backpackCount > 0 then
			BujiaDialogue.say(LINES.sell, { append = true })
		end
		whenFree(8, function(at)
			if state.step == at then
				Spotlight.show("robots", CALLOUTS.robots, { seconds = 6, dim = true })
			end
		end)
	elseif step == "drill" then
		BujiaDialogue.say(LINES.sold)
		BujiaDialogue.say(LINES.drill, { append = true })
		whenFree(4, function(at)
			if state.step == at then
				Spotlight.show("coins", CALLOUTS.coins, { seconds = 5, dim = true })
			end
		end)
	elseif step == "power" then
		BujiaDialogue.say(LINES.power)
		whenFree(12, function()
			celebrateDrill(1)
		end)
	end
end

local function finish(ended)
	Spotlight.clear()
	shopTab(nil)
	GuideController.boost(false)
	revealHud(6)
	BujiaDialogue.allowSkip(false)
	if ended == "done" then
		BujiaDialogue.say(LINES.compare)
		BujiaDialogue.say(LINES.finish, { append = true })
		whenFree(6, function()
			Spotlight.show("quests", nil, { seconds = 6 })
		end)
	elseif ended == "replay" then
		BujiaDialogue.say(LINES.finishReplay)
	else
		BujiaDialogue.say(LINES.skip)
	end
end

local idleSince, hintsGiven, best, mark = os.clock(), 0, math.huge, ""
local function resetIdle()
	idleSince, hintsGiven, best = os.clock(), 0, math.huge
	GuideController.boost(false)
end

local settingsRow
local function apply(new)
	local old = state
	state = new
	if settingsRow then
		settingsRow()
	end
	if not started then
		return
	end
	local was = old ~= nil and (old.status == "active" or old.replay)
	local is = new.status == "active" or new.replay
	if is then
		BujiaDialogue.allowSkip(true)
		if not was or old.step ~= new.step or old.replay ~= new.replay then
			resetIdle()
			enter(new.step, if was and old.replay == new.replay then old.step else nil)
		end
	elseif was then
		finish(new.ended)
	end
end

------------------------------------------------------------------ DENTRO DE LA TIENDA
-- Foco en la pestaña, en el taladro que toca y en la salida, según lo que se esté viendo.
local function shopFocus()
	local gui = player.PlayerGui:FindFirstChild("DrillverseHUD")
	local shop = gui and gui:FindFirstChild("DrillShop")
	if not shop or not shop.Visible then
		return false
	end
	if state.replay then
		if state.step == "shop" then
			ask("shop")
		end
		return true
	end
	if state.step == "drill" then
		local buy = Spotlight.find("buy")
		local page = buy and buy:FindFirstAncestorWhichIsA("ScrollingFrame")
		local onBuyPage = page and page.Parent and page.Parent:IsA("GuiObject") and page.Parent.Visible
		if not onBuyPage then
			Spotlight.show("tabBuy", CALLOUTS.tabBuy, { seconds = 1 })
		elseif game_ and game_.nextDrillPrice and game_.coins >= game_.nextDrillPrice then
			Spotlight.show("buy", CALLOUTS.buy, { seconds = 1 })
		end
	elseif state.step == "power" then
		Spotlight.show("close", CALLOUTS.close, { seconds = 1 })
	end
	return true
end

------------------------------------------------------------------ REACCIONES Y AYUDA
local function equipped()
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("DrillId") ~= nil
end

-- La pista tiene que decir lo mismo que las flechas.
local function hintKey()
	local step = state.step
	if step == "sell" and game_ and game_.backpackCount == 0 then
		return "fill"
	elseif step == "drill" and game_ and game_.nextDrillPrice and game_.coins < game_.nextDrillPrice then
		return "saving"
	elseif step == "bag" and state.replay then
		return "fill"
	end
	return step
end

local unarmedSince = nil
local function tick()
	if not running() then
		return
	end
	local now = os.clock()
	if shopFocus() then
		idleSince = now
		return
	end
	if BujiaDialogue.busy() then
		idleSince = now
		return
	end
	-- Sin taladro en la mano no se puede picar.
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and not equipped() and (state.step == "rock" or state.step == "bag" or state.step == "power") then
		unarmedSince = unarmedSince or now
		if now - unarmedSince > 2.5 then
			unarmedSince = now + 12
			BujiaDialogue.say(LINES.noDrill)
		end
	else
		unarmedSince = nil
	end
	if game_ and state.step == "bag" and not state.replay then
		if quest and (quest.progress or 0) == 3 then
			sayOnce("almost")
		end
	end
	if game_ and (state.step == "bag" or state.step == "drill") and game_.backpackCount >= game_.backpackCapacity then
		sayOnce("bagFull")
	end
	if state.step == "drill" and not state.replay and game_ and game_.nextDrillPrice and game_.coins < game_.nextDrillPrice and not BujiaDialogue.talking() then
		sayOnce("saving")
	end
	-- ¿Avanza? Solo cuenta lo suyo (misión, mochila o acercarse), no lo que piquen otros al lado.
	local distance = GuideController.distance()
	local sign = string.format("%s|%s|%s", state.step, quest and quest.progress or 0, game_ and game_.backpackCount or 0)
	if sign ~= mark or (distance and distance < best - 6) then
		mark = sign
		best = math.min(distance or math.huge, best)
		if hintsGiven > 0 then
			GuideController.boost(false)
		end
		idleSince, hintsGiven = now, 0
		return
	end
	local wait = Tutorial.HINT_AFTER[hintsGiven + 1]
	if wait and now - idleSince > wait and not BujiaDialogue.talking() then
		hintsGiven += 1
		local hints = Tutorial.HINTS[hintKey()]
		if hints and hints[hintsGiven] then
			BujiaDialogue.say({ { hints[hintsGiven], "pensar" } })
		end
		GuideController.boost(true) -- flecha y rastro más grandes hasta que vuelva a avanzar
		if hintsGiven == 2 then
			ask("stuck")
		end
	end
end

-- Consejos sueltos tras el tutorial, una vez en la vida de la partida.
local function tips(new)
	if not started or not state or state.status ~= "done" or state.replay or BujiaDialogue.talking() or BujiaDialogue.busy() then
		return
	end
	local given = state.tips or {}
	if new.zones >= 2 and not given.zone2 then
		given.zone2 = true
		ask("tip", "zone2")
		BujiaDialogue.say(LINES.tipZone2)
		return
	end
	local power = new.upgradeCosts and new.upgradeCosts.Power
	if not given.upgrade and power and new.coins >= power and new.drill >= 2 then
		given.upgrade = true
		ask("tip", "upgrade")
		BujiaDialogue.say(LINES.tipUpgrade)
		Spotlight.show("drills", CALLOUTS.drills, { seconds = 6 })
	end
	state.tips = given
end

------------------------------------------------------------------ AJUSTES
-- Fila «Ver el tutorial» en el menú del engranaje (ComfortButton), sin tocar su código.
local function addSettings()
	local gui = player.PlayerGui:WaitForChild("Comodidad", 30)
	local card = gui and gui:WaitForChild("Opciones", 10)
	if not card then
		return
	end
	local y = card.Size.Y.Offset
	card.Size += UDim2.fromOffset(0, 48)
	local button = Ui.make("TextButton", card, {
		Name = "Tutorial", Size = UDim2.new(1, -16, 0, 44), Position = UDim2.fromOffset(8, y - 4), BackgroundColor3 = Color3.fromRGB(255, 140, 40),
		Font = Enum.Font.FredokaOne, TextSize = 18, TextColor3 = Color3.fromRGB(10, 16, 26), AutoButtonColor = true,
	})
	Ui.make("UICorner", button, { CornerRadius = UDim.new(0, 10) })
	settingsRow = function()
		local on = state and (state.status == "active" or state.replay)
		button.Text = if on then "Saltar el tutorial" else "Ver el tutorial"
	end
	settingsRow()
	button.Activated:Connect(function()
		if not state then
			return
		end
		SoundController.play("click")
		card.Visible = false
		ask(if state.status == "active" or state.replay then "skip" else "replay")
	end)
end

------------------------------------------------------------------ ARRANQUE
function TutorialController.start()
	task.spawn(function()
		remote = ReplicatedStorage:WaitForChild("TutorialPeticion", 30)
		local pushed = ReplicatedStorage:WaitForChild("TutorialEstado", 30)
		if not remote or not pushed then
			return -- tutorial apagado en el servidor
		end
		Spotlight.start()
		BujiaDialogue.start()
		BujiaDialogue.onSkip = function()
			ask("skip")
		end
		GuideController.override = override
		pushed.OnClientEvent:Connect(apply)
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		remotes:WaitForChild("State").OnClientEvent:Connect(function(new)
			game_ = new
			tips(new)
		end)
		remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(new)
			quest = new.npcs and new.npcs.Bujia
		end)
		task.spawn(addSettings)
		local ok, first = pcall(remote.InvokeServer, remote, "get")
		if not ok or not first then
			return
		end
		state = state or first
		if state.status == "active" then
			revealHud(ORDER[state.step] or 6) -- antes de que se abra el negro de la intro
		end
		while IntroController.isRunning() or not player.Character do
			task.wait(0.1)
		end
		started = true
		local now = state
		state = nil
		apply(now)
		if now.status == "active" then
			ask("begin", BujiaDialogue.device())
		end
		-- Primera vez que abre la mochila o el inventario: solo para medir.
		local hud = player.PlayerGui:WaitForChild("DrillverseHUD", 30)
		local told = false
		local elapsed = 0
		RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed < 0.25 then
				return
			end
			elapsed = 0
			if not told and now.tracked and player:GetAttribute("VentanaCentro") and hud then
				local inventory = hud:FindFirstChild("Inventory") or hud:FindFirstChild("Inventario")
				if inventory and inventory.Visible then
					told = true
					ask("inventory")
				end
			end
			local fine, err = pcall(tick)
			if not fine then -- ante un fallo, el juego sigue entero y sin nada escondido
				warn("[Tutorial]", err)
				revealHud(6)
			end
		end)
	end)
end

return TutorialController
