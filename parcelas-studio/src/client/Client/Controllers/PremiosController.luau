-- Ventana "Premios": calendario de 7 días, 3 misiones diarias y depósito de la mina, más el aviso
-- de la Megaveta. Solo pinta lo que manda el servidor (PremiosService y MegavetaService).
--   * Un único sitio para cobrar todo (bóveda: "one rewards hub, one pop-up gate").
--   * Se abre sola como mucho una vez por entrada, si hay algo listo, nunca durante la intro ni
--     encima de otra ventana, y no existe hasta que se acaba la introducción.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enganche = require(Shared.Config.Enganche)
local Icons = require(Shared.Icons)
local IconosTexto = require(Shared.IconosTexto)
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

-- Hueco para un dibujo que cambia con el texto del premio: solo se rehace si es otro.
local function slot(parent, props)
	local shown, object = nil, nil
	return function(name)
		if name == shown then
			return
		end
		shown = name
		if object then
			object:Destroy()
			object = nil
		end
		if name then
			object = Icons.new(parent, name, props)
		end
	end
end

------------------------------------------------------------------ VENTANA
local function buildDays(page)
	for i = 1, 7 do
		local column, row = (i - 1) % 4, (i - 1) // 4
		local last = i == 7
		local card = UiKit.box(page, {
			Size = UDim2.fromOffset(last and 298 or 144, 92), Position = UDim2.fromOffset(column * 154, row * 100),
		}, COLORS.row, 12, true)
		UiKit.label(card, { Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 5), Text = "Día " .. i })
		local text = UiKit.label(card, { Size = UDim2.new(1, -56, 0, 40), Position = UDim2.fromOffset(50, 28), TextWrapped = true, TextColor3 = COLORS.soft }, true)
		UiKit.new("UITextSizeConstraint", { MaxTextSize = 17 }, text)
		local mark = UiKit.label(card, { Size = UDim2.new(1, -12, 0, 18), Position = UDim2.fromOffset(6, 70) }, true)
		dayCards[i] = { card = card, text = text, mark = mark, stroke = card:FindFirstChildOfClass("UIStroke"), icon = slot(card, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(6, 28) }) }
	end
	oddsLabel = UiKit.label(page, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 200), TextColor3 = COLORS.soft }, true)
	claimButton = UiKit.button(page, { Size = UDim2.fromOffset(300, 50), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 224) }, "", COLORS.green, nil, function()
		if state and state.puede then
			ask("Cobrar")
		end
	end)
	UiKit.label(page, { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 282), Text = "Si faltas un día no pierdes nada: sigues donde estabas.", TextColor3 = COLORS.soft }, true)
end

local function buildMissions(page)
	for i = 1, 3 do
		local card = UiKit.box(page, { Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, (i - 1) * 78) }, COLORS.row, 12, true)
		local text = UiKit.label(card, { Size = UDim2.new(0.6, -50, 0, 26), Position = UDim2.fromOffset(50, 7), TextXAlignment = Enum.TextXAlignment.Left })
		UiKit.new("UITextSizeConstraint", { MaxTextSize = 20 }, text)
		local reward = UiKit.label(card, { Size = UDim2.new(0.4, -42, 0, 20), Position = UDim2.new(0.6, 0, 0, 10), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(255, 214, 90) }, true)
		local set = UiKit.bar(card, { Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 38) }, COLORS.blue)
		missionRows[i] = {
			card = card, text = text, reward = reward, set = set,
			icon = slot(card, { Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(12, 3) }),
			prize = slot(card, { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 7) }),
		}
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

	for i, card in dayCards do
		-- Con todo el ciclo cobrado hoy, la casilla que toca vuelve a ser la 1 pero mañana.
		local taken = i < state.casilla or (state.casilla == 1 and not state.puede)
		local now = i == state.casilla and state.puede
		card.text.Text = state.dias[i]
		card.icon(if taken then "check" else IconosTexto.texto(state.dias[i]) or "gift")
		card.card.BackgroundColor3 = if now then COLORS.green elseif taken then COLORS.well else COLORS.row
		card.stroke.Color = if now then Color3.new(1, 1, 1) else COLORS.ink
		card.mark.Text = if now then "¡HOY!" elseif taken then "Cobrado" elseif i == state.casilla then "Mañana" else ""
	end
	oddsLabel.Text = "Caja del día 7: " .. state.caja
	claimButton.setText(state.puede and "Cobrar el día " .. state.casilla or "Vuelve mañana")
	claimButton.setColor(state.puede and COLORS.green or COLORS.grey)

	for i, row in missionRows do
		local mission = state.misiones[i]
		row.card.Visible = mission ~= nil
		if mission then
			row.text.Text = mission.text
			row.reward.Text = mission.reward
			row.icon(if mission.done then "questReady" else "questProgress")
			row.prize(IconosTexto.texto(mission.reward) or "gift")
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
	window = UiKit.window(gui, "Premios", "Premios", "star", COLORS.orange, Vector2.new(640, 440), { "Premio del día", "Misiones de hoy", "Tu mina" })
	window.frame:AddTag("PanelGrande")
	buildDays(window.pages[1])
	buildMissions(window.pages[2])
	buildMine(window.pages[3])
	for i = 1, 3 do
		tabDots[i] = UiKit.dot(window.frame, { Position = UDim2.fromOffset(14 + i * 204 + (i - 1) * 4 - 16, 56), ZIndex = 5, Visible = false }, "!")
	end

	-- Botón debajo de "Misiones", en la columna de la derecha. Sube si la pantalla es baja.
	corner = UiKit.new("Frame", { Name = "Boton", Size = UDim2.fromOffset(92, 76), AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, Visible = false }, gui)
	Ui.scaled(corner)
	local button, label = Ui.button(corner, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.gold }, "trophy", function()
		SoundController.play("click")
		if window.frame.Visible then
			window.close()
		elseif state then
			window.open(bestTab())
		end
	end)
	label.Text = "Premios"
	require(script.Parent.Cabina).key(button,label,COLORS.gold)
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
