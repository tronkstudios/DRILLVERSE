-- Ventana "Premios": calendario de adviento de 24 puertas, 3 misiones diarias y depósito de la mina, más el aviso
-- de la Megaveta. Solo pinta lo que manda el servidor (PremiosService y MegavetaService).
--   * Un único sitio para cobrar todo (bóveda: "one rewards hub, one pop-up gate").
--   * Se abre sola como mucho una vez por entrada, si hay algo listo, nunca durante la intro ni
--     encima de otra ventana, y no existe hasta que se acaba la introducción.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enganche = require(Shared.Config.Enganche)
local Icons = require(Shared.Icons)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local IntroController = require(script.Parent.IntroController)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = UiKit.COLORS
local CYAN = Color3.fromRGB(52, 217, 255)
local MEGA_SOON = 120 -- s antes de la Megaveta en que aparece el aviso

local PremiosController = {}
local state, receivedAt = nil, 0
local window, corner, dot
local tabDots, dayCards, missionRows, mine = {}, {}, {}, {}
local claimButton, resetLabel, extraLabel, oddsLabel
local detail, selected, claimedBefore = {}, nil, nil

local function clock(seconds)
	seconds = math.max(math.floor(seconds), 0)
	if seconds >= 3600 then
		return string.format("%d h %02d min", seconds // 3600, seconds % 3600 // 60)
	end
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function ask(action)
	task.spawn(function()
		if remotes.Premios:InvokeServer(action) then
			SoundController.play("buy")
		end
	end)
end

------------------------------------------------------------------ VENTANA
-- Calendario de adviento: 24 puertas numeradas. La de hoy brilla y se abre tocándola; las abiertas
-- enseñan su regalo; tocar cualquier otra enseña al lado lo que hay detrás. Cada sexta es dorada.
-- Si existen los iconos advent_* (Icons), hacen de puerta; si no, se dibuja con marcos.
local GOLD, RED, GREEN = Color3.fromRGB(255, 206, 84), Color3.fromRGB(206, 44, 52), Color3.fromRGB(44, 122, 72)

local function isBig(index)
	return index % Enganche.BIG_EVERY == 0
end

local function opened(index)
	return index < state.casilla or (state.casilla == 1 and not state.puede and state.cobrados > 0)
end

local function claim()
	if state and state.puede then
		ask("Cobrar")
	end
end

-- Panel de la derecha: qué hay detrás de la puerta elegida.
local function showDoor(index)
	selected = index
	local day = state.dias[index]
	detail.title.Text = index == #state.dias and "¡Gran premio!" or "Puerta " .. index
	detail.lines.Text = table.concat(day.lineas, "\n")
	if detail.robot ~= day.robot then
		detail.robot = day.robot
		if detail.view then
			detail.view:Destroy()
			detail.view = nil
		end
		if day.robot then
			local ok, view = pcall(function()
				return (UiKit.viewport(detail.box, Models.miner(day.robot), { Size = UDim2.fromOffset(170, 130), Position = UDim2.fromOffset(19, 40) }, math.pi))
			end)
			detail.view = ok and view or nil
		end
	end
	detail.emoji.Visible = detail.view == nil
	detail.emoji.Text = day.emoji
	detail.status.Text = if opened(index) then "Abierta" elseif index == state.casilla and state.puede then "¡Es la de hoy!" elseif index == state.casilla then "Se abre mañana" else "Faltan " .. (index - state.casilla + (state.puede and 0 or 1)) .. " días"
	for i, door in dayCards do
		door.pick.Transparency = i == index and 0 or 1
	end
end

local function buildDays(page)
	for i = 1, #Enganche.CALENDAR do
		local column, row = (i - 1) % 6, (i - 1) // 6
		local big = isBig(i)
		local holder = UiKit.new("TextButton", {
			Name = "Puerta" .. i, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(80, 82), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(column * 86 + 40, row * 88 + 42), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0,
		}, page)
		UiKit.new("UICorner", { CornerRadius = UDim.new(0, 10) }, holder)
		local pick = UiKit.new("UIStroke", { Thickness = 3, Color = Color3.new(1, 1, 1), Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, holder)
		local scale = UiKit.new("UIScale", nil, holder)
		local gift = UiKit.label(holder, { Size = UDim2.new(1, -20, 1, -30), Position = UDim2.fromOffset(10, 6) }, true)
		local small = UiKit.label(holder, { Size = UDim2.new(1, -12, 0, 16), Position = UDim2.new(0, 6, 1, -20), Text = "Día " .. i, TextColor3 = COLORS.soft }, true)
		local leaf = UiKit.new("Frame", { Name = "Hoja", Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 3 }, holder)
		UiKit.new("UICorner", { CornerRadius = UDim.new(0, 8) }, leaf)
		local rim = UiKit.new("UIStroke", { Thickness = 2.5, Color = GOLD, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, leaf)
		UiKit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 205)) }, leaf)
		if Icons.has("advent_closed") then
			Icons.new(leaf, big and Icons.has("advent_big") and "advent_big" or "advent_closed", { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
		else
			local knob = UiKit.new("Frame", { Size = UDim2.fromOffset(9, 9), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), BackgroundColor3 = big and RED or GOLD, BorderSizePixel = 0, ZIndex = 4 }, leaf)
			UiKit.new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
		end
		UiKit.label(leaf, { Size = UDim2.fromOffset(50, 44), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(37, big and 32 or 38), Text = tostring(i), ZIndex = 5 })
		if big then
			UiKit.label(leaf, { Size = UDim2.fromOffset(60, 18), Position = UDim2.fromOffset(7, 54), Text = i == #Enganche.CALENDAR and "GORDO" or "ROBOT", ZIndex = 5 })
		end
		dayCards[i] = { holder = holder, pick = pick, scale = scale, gift = gift, small = small, leaf = leaf, rim = rim, big = big }
		holder.Activated:Connect(function()
			if not state then
				return
			end
			showDoor(i)
			if state.puede and i == state.casilla then
				claim()
			else
				SoundController.play("click")
			end
		end)
	end

	local box = UiKit.box(page, { Size = UDim2.fromOffset(208, 346), Position = UDim2.fromOffset(524, 0) }, COLORS.row, 14, true)
	detail.box = box
	detail.title = UiKit.label(box, { Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 8), TextColor3 = GOLD })
	detail.emoji = UiKit.label(box, { Size = UDim2.fromOffset(90, 90), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56) }, true)
	detail.lines = UiKit.label(box, { Size = UDim2.new(1, -16, 0, 72), Position = UDim2.fromOffset(8, 174), TextWrapped = true })
	UiKit.new("UITextSizeConstraint", { MaxTextSize = 19 }, detail.lines)
	detail.status = UiKit.label(box, { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 252), TextColor3 = COLORS.soft }, true)
	claimButton = UiKit.button(box, { Size = UDim2.new(1, -16, 0, 56), Position = UDim2.new(0, 8, 1, -64) }, "", COLORS.green, nil, claim)
	oddsLabel = UiKit.label(page, { Size = UDim2.new(1, 0, 0, 15), Position = UDim2.fromOffset(0, 352), TextColor3 = COLORS.soft }, true)

	-- La puerta de hoy late (quieta con "reducir movimiento").
	task.spawn(function()
		while page.Parent do
			for i, door in dayCards do
				local today = state ~= nil and state.puede and i == state.casilla
				if today and page.Visible and window.frame.Visible and not Ui.reducedMotion() then
					TweenService:Create(door.scale, TweenInfo.new(0.45, Enum.EasingStyle.Sine), { Scale = door.scale.Scale > 1.04 and 1 or 1.09 }):Play()
				elseif not today and door.scale.Scale ~= 1 then
					door.scale.Scale = 1
				end
			end
			task.wait(0.5)
		end
	end)
end

-- Se abre la puerta: la hoja gira hacia su bisagra y salta el regalo.
local function openDoor(door)
	if Ui.reducedMotion() or not window.frame.Visible then
		door.leaf.Visible = false
		return
	end
	local size = door.leaf.Size
	local swing = TweenService:Create(door.leaf, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.new(0, 4, size.Y.Scale, size.Y.Offset) })
	swing:Play()
	swing.Completed:Wait()
	door.leaf.Visible = false
	door.leaf.Size = size
	door.scale.Scale = 1.3
	TweenService:Create(door.scale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function buildMissions(page)
	for i = 1, 3 do
		local card = UiKit.box(page, { Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, (i - 1) * 78) }, COLORS.row, 12, true)
		local text = UiKit.label(card, { Size = UDim2.new(0.62, -12, 0, 26), Position = UDim2.fromOffset(12, 7), TextXAlignment = Enum.TextXAlignment.Left })
		UiKit.new("UITextSizeConstraint", { MaxTextSize = 20 }, text)
		local reward = UiKit.label(card, { Size = UDim2.new(0.38, -12, 0, 20), Position = UDim2.new(0.62, 0, 0, 10), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(255, 214, 90) }, true)
		local set = UiKit.bar(card, { Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 38) }, COLORS.blue)
		missionRows[i] = { card = card, text = text, reward = reward, set = set }
	end
	extraLabel = UiKit.label(page, { Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 240) })
	resetLabel = UiKit.label(page, { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 270), TextColor3 = COLORS.soft }, true)
end

local function buildMine(page)
	Icons.new(page, "mine", { Size = UDim2.fromOffset(72, 72), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0) })
	mine.title = UiKit.label(page, { Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 80) })
	mine.set = UiKit.bar(page, { Size = UDim2.new(1, -80, 0, 34), Position = UDim2.fromOffset(40, 120) }, COLORS.gold)
	mine.button = UiKit.button(page, { Size = UDim2.fromOffset(300, 50), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 170) }, "", COLORS.green, nil, function()
		if state and state.deposito > 0 then
			ask("Deposito")
		end
	end)
	local note = UiKit.label(page, {
		Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 236), TextWrapped = true, TextColor3 = COLORS.soft,
		Text = "Los robots que dejas en tu mina siguen trabajando a menor ritmo cuando te vas, hasta 8 horas. Cuentan los de la mina, no los que te acompañan.",
	}, true)
	UiKit.new("UITextSizeConstraint", { MaxTextSize = 17 }, note)
end

local function isPanelOpen()
	if player:GetAttribute("OpenPanel") or player:GetAttribute("VentanaCentro") then
		return true
	end
	for _, panel in CollectionService:GetTagged("PanelGrande") do
		if panel:IsA("GuiObject") and panel.Visible and panel:IsDescendantOf(player.PlayerGui) then
			return true
		end
	end
	return false
end

local function bestTab()
	if state.deposito > 0 then
		return 3
	end
	return state.puede and 1 or 2
end

------------------------------------------------------------------ PINTAR
local function render()
	corner.Visible = state.listo and player:GetAttribute("VentanaCentro") ~= true
	local ready = (state.puede and 1 or 0) + (state.deposito > 0 and 1 or 0)
	dot.Visible = ready > 0
	dot.Text = tostring(ready)
	tabDots[1].Visible = state.puede
	tabDots[3].Visible = state.deposito > 0

	local just = claimedBefore ~= nil and state.cobrados > claimedBefore and (state.cobrados - 1) % #dayCards + 1 or nil
	claimedBefore = state.cobrados
	for i, door in dayCards do
		local open, today = opened(i), i == state.casilla and state.puede
		door.gift.Text = state.dias[i].emoji
		door.leaf.BackgroundColor3 = if door.big then Color3.fromRGB(226, 152, 34) elseif i % 2 == 0 then GREEN else RED
		door.rim.Thickness = today and 5 or 2.5
		door.rim.Color = today and Color3.new(1, 1, 1) or GOLD
		if i == just then
			task.spawn(openDoor, door)
		else
			door.leaf.Visible = not open
		end
	end
	showDoor(just or (selected and selected ~= state.casilla and not state.puede and selected) or state.casilla)
	oddsLabel.Text = "Si faltas un día no pierdes nada. Las cajas: " .. state.caja
	claimButton.setText(state.puede and "¡Abrir la " .. state.casilla .. "!" or "Vuelve mañana")
	claimButton.setColor(state.puede and COLORS.green or COLORS.grey)

	for i, row in missionRows do
		local mission = state.misiones[i]
		row.card.Visible = mission ~= nil
		if mission then
			row.text.Text = mission.text
			row.reward.Text = mission.reward
			row.set(mission.progress / mission.goal, mission.done and "¡Hecha!" or NumberFormat(mission.progress) .. " / " .. NumberFormat(mission.goal), mission.done and COLORS.green or COLORS.blue)
		end
	end
	extraLabel.Text = state.extra and "¡Las tres hechas! Mañana hay más" or "Haz las tres y llévate " .. state.extraTexto

	local full = state.deposito >= state.depositoTope
	mine.title.Text = if state.deposito <= 0 then "Depósito vacío" elseif full then "¡Depósito lleno!" else "Tu mina ha trabajado sin ti"
	mine.set(state.deposito / math.max(state.depositoTope, 1), NumberFormat(state.deposito) .. " / " .. NumberFormat(state.depositoTope))
	mine.button.setText(state.deposito > 0 and "Recoger " .. NumberFormat(math.min(state.deposito, state.depositoTope)) .. " monedas" or "Se llena cuando no juegas")
	mine.button.setColor(state.deposito > 0 and COLORS.green or COLORS.grey)
end

------------------------------------------------------------------ MEGAVETA
local function buildMega(gui)
	local public = ReplicatedStorage:WaitForChild("Megaveta", 20)
	if not public then
		return -- en el mundo abierto no hay
	end
	local pill = UiKit.new("TextButton", {
		Name = "Megaveta", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(184, 56), BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0, Visible = false,
	}, gui)
	UiKit.new("UICorner", { CornerRadius = UDim.new(0, 12) }, pill)
	local border = UiKit.new("UIStroke", { Thickness = 3, Color = CYAN, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, pill)
	Icons.new(pill, "gem", { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) })
	local title = UiKit.label(pill, { Size = UDim2.new(1, -56, 0, 22), Position = UDim2.fromOffset(48, 5), TextXAlignment = Enum.TextXAlignment.Left })
	local set = UiKit.bar(pill, { Size = UDim2.new(1, -56, 0, 22), Position = UDim2.fromOffset(48, 29) }, CYAN)
	UiKit.scaled(pill)
	local function place()
		local view = workspace.CurrentCamera.ViewportSize
		local scale = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
		pill.Position = UDim2.fromOffset(14 + 104 * scale, 62)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	place()

	local action
	pill.Activated:Connect(function()
		if action then
			SoundController.play("click")
			task.spawn(remotes.MegavetaIr.InvokeServer, remotes.MegavetaIr, action)
		end
	end)
	local function refresh()
		local now = workspace:GetServerTimeNow()
		local phase = public:GetAttribute("Estado")
		local left = (public:GetAttribute("Proxima") or now) - now
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local near = root and (root.Position - Enganche.MEGAVETA.POSITION).Magnitude < 60
		action = nil
		local visible = player:GetAttribute("PremiosListo") == true and not isPanelOpen()
		if phase == "activa" then
			local hp, max = public:GetAttribute("HP") or 0, math.max(public:GetAttribute("MaxHP") or 1, 1)
			action = not near and "Ir" or nil
			title.Text = near and "¡Pícala!" or "¡Megaveta! IR"
			set(hp / max, clock((public:GetAttribute("Fin") or now) - now))
		elseif player:GetAttribute("MegavetaVolver") then
			action = "Volver"
			title.Text = "VOLVER"
			set(0, "a donde estabas")
		elseif left <= MEGA_SOON then
			action = phase == "aviso" and not near and "Ir" or nil
			title.Text = action and "Megaveta · IR" or "Megaveta en"
			set(1 - left / MEGA_SOON, clock(left))
		else
			visible = false
		end
		pill.Visible = visible
		border.Color = action and Color3.new(1, 1, 1) or CYAN
	end
	task.spawn(function()
		while gui.Parent do
			refresh()
			task.wait(0.25)
		end
	end)
	public:GetAttributeChangedSignal("Estado"):Connect(function()
		if public:GetAttribute("Estado") == "activa" and player:GetAttribute("PremiosListo") then
			SoundController.play("reward")
		end
	end)
end

------------------------------------------------------------------ ARRANQUE
function PremiosController.start()
	local gui = UiKit.new("ScreenGui", { Name = "DrillversePremios", ResetOnSpawn = false, DisplayOrder = 7, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	window = UiKit.window(gui, "Premios", "Premios", "star", COLORS.orange, Vector2.new(760, 496), { "Calendario", "Misiones de hoy", "Tu mina" })
	window.frame:AddTag("PanelGrande")
	buildDays(window.pages[1])
	buildMissions(window.pages[2])
	buildMine(window.pages[3])
	for i = 1, 3 do
		tabDots[i] = UiKit.dot(window.frame, { Position = UDim2.fromOffset(14 + i * 244 - 26, 56), ZIndex = 5, Visible = false }, "!")
	end

	-- Botón debajo de "Misiones", en la columna de la derecha. Sube si la pantalla es baja.
	corner = UiKit.new("Frame", { Name = "Boton", Size = UDim2.fromOffset(92, 76), AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, Visible = false }, gui)
	Ui.scaled(corner)
	local button, label = Ui.button(corner, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.gold }, "gem", function()
		SoundController.play("click")
		if window.frame.Visible then
			window.close()
		elseif state then
			window.open(bestTab())
		end
	end)
	label.Text = "Premios"
	dot = UiKit.dot(button, { Position = UDim2.new(1, 8, 0, -8), AnchorPoint = Vector2.new(1, 0), Visible = false, ZIndex = 6 }, "1")
	local function place()
		local height = gui.AbsoluteSize.Y
		local scale = math.clamp(math.min(workspace.CurrentCamera.ViewportSize.X / 1000, workspace.CurrentCamera.ViewportSize.Y / 600), 0.5, 1.25)
		corner.Position = UDim2.new(1, -14, 0, math.min(height / 2 + 176, height - 8 - 38 * scale))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	gui.Parent = player:WaitForChild("PlayerGui")
	place()
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(function()
		corner.Visible = state ~= nil and state.listo and player:GetAttribute("VentanaCentro") ~= true
	end)

	local greeted = false
	remotes:WaitForChild("PremiosEstado").OnClientEvent:Connect(function(newState)
		state, receivedAt = newState, os.clock()
		render()
		if greeted then
			return
		end
		greeted = true
		if state.listo and (state.puede or state.deposito > 0) then
			task.spawn(function()
				repeat
					task.wait(0.5)
				until not IntroController.isRunning()
				task.wait(4)
				if not isPanelOpen() and (state.puede or state.deposito > 0) then
					window.open(bestTab())
				end
			end)
		end
	end)
	task.spawn(remotes:WaitForChild("Premios").InvokeServer, remotes.Premios, "Estado")
	task.spawn(buildMega, gui)
	task.spawn(function()
		while gui.Parent do
			if state and window.frame.Visible then
				resetLabel.Text = "Misiones nuevas en " .. clock(state.reinicio - (os.clock() - receivedAt))
			end
			task.wait(1)
		end
	end)
end

return PremiosController
