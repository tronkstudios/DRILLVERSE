-- Al entrar en una zona enseña su nombre, su mecánica y tus encargos, y pinta los
-- tablones de encargos del mapa (etiqueta "MissionBoard") con el encargo exacto, su
-- nivel, tu progreso y el premio. Los encargos se repiten: cada nivel pide más y paga más.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Quests = require(Shared.Config.Quests)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)
local Zonas = require(Shared.Zonas)
local Ui = require(script.Parent.Ui)
local HudLayout = require(script.Parent.HudLayout)
local ZonaAmbiente = require(script.Parent.ZonaAmbiente)

local RGB = Color3.fromRGB
local GOLD, GREEN, WHITE = RGB(255, 214, 90), RGB(120, 255, 140), Color3.new(1, 1, 1)
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local ZoneController = {}
local panel, title, hint
local lines = {}
local gameState = nil -- estado del juego (monedas, multiplicador...)
local quest = nil  -- estado de misiones (niveles de los tablones)
local current = nil

------------------------------------------------------------------ DATOS DE UN ENCARGO
-- Devuelve el texto exacto, el nivel que toca, el progreso, la meta y el premio.
local function describe(field, index)
	local mission = field.missions[index]
	local key = tostring(field.id)
	local levels = quest and quest.boardLevels[key]
	local progressList = quest and quest.missions[key]
	local level = (levels and levels[index] or 0) + 1
	local goal = Formulas.boardGoal(field.id, index, level, gameState)
	local text
	if mission.kind == "break" then
		text = string.format("Rompe %d rocas", goal)
	elseif mission.kind == "ore" then
		text = string.format("Consigue %d de %s", goal, mission.ore)
	else
		text = string.format("%s: %d", mission.text, goal)
	end
	local coins, tuercas = Formulas.boardReward(field.id, level)
	coins = math.floor(coins * (gameState and gameState.multiplier or 1))
	local reward = string.format("%s monedas + %d tuercas", NumberFormat(coins), tuercas)
	if level % Quests.BOARD.CRATE_EVERY == 0 then
		reward ..= " + " .. Quests.CRATES[Quests.REGION_CRATE[field.region]].name
	end
	return {
		text = text, level = level, goal = goal, reward = reward,
		progress = math.min(progressList and progressList[index] or 0, goal),
	}
end

------------------------------------------------------------------ PANEL DE LA COLUMNA DERECHA
-- Va en la columna derecha del HUD (HudLayout), debajo de la tarjeta del objetivo: antes estaba
-- suelto arriba a la derecha y en la Pradera quedaba debajo de la tarjeta y de los copos.
-- En PC se ve siempre dentro de una zona (también en una ventana baja, como la de Play de Studio).
-- Con el dedo no se pone: en móvil la tarjeta ya enseña el encargo que toca (y al tocarla salen
-- todos) y la columna llegaría al botón de saltar. Se aparta con una ventana abierta, al
-- taladrar y con el menú, como el resto de lo secundario.
-- Con la guía de Bujía en marcha sale solo desde su paso 4 (cumplir los 3 encargos): antes, una sola
-- orden a la vez en pantalla (la tarjeta). El tablón del mapa sigue ahí para quien quiera mirarlo.
local GUIDE_STEP = 4
local function guiding(): boolean
	local bujia = quest and quest.npcs and quest.npcs.Bujia
	return player:GetAttribute("GuiaBujia") == "nueva" and (bujia == nil or (bujia.step or 1) < GUIDE_STEP)
end
local function panelShown(field): boolean
	return field ~= nil and not guiding() and not HudLayout.profile().touch and not HudLayout.windowOpen() and not HudLayout.folded and not HudLayout.menuOpen()
end

-- Cuántas líneas de encargo caben antes del botón de saltar o de la habilidad (en ventanas
-- bajas de PC el «Golpe Sísmico» queda justo debajo): 3, 2, 1 o solo el nombre de la zona.
-- Así la lista nunca se monta encima de nada y tampoco desaparece.
local LINE, HEAD = 38, 56
local function fitLines()
	if not panel.Visible or not panel.Parent then
		return
	end
	local scale = panel.Parent:FindFirstChildOfClass("UIScale")
	local s = if scale then scale.Scale else 1
	local room = (HudLayout.columnLimit() - HudLayout.toastSpace() - panel.AbsolutePosition.Y) / s
	local count = math.clamp(math.floor((room - HEAD) / LINE), 0, #lines)
	local height = HEAD + count * LINE
	if panel.Size.Y.Offset ~= height or panel.Size.X.Offset ~= HudLayout.cardWidth() then
		panel.Size = UDim2.fromOffset(HudLayout.cardWidth(), height)
	end
	for i, line in lines do
		local show = i <= count
		if line.text.Visible ~= show then
			line.text.Visible, line.back.Visible, line.count.Visible, line.reward.Visible = show, show, show, show
		end
	end
end

local function refreshPanel()
	local field = current and Fields[current]
	panel.Visible = panelShown(field)
	fitLines()
	if not field then
		return
	end
	title.Text = field.name
	hint.Text = field.hint
	local open = (gameState and gameState.zones or 1) >= field.id
	for i, line in lines do
		local info = describe(field, i)
		line.text.Text = string.format("%s  (nivel %d)", info.text, info.level)
		line.bar.Size = UDim2.fromScale(open and info.progress / info.goal or 0, 1)
		line.count.Text = string.format("%d / %d", info.progress, info.goal)
		line.reward.Text = "Premio: " .. info.reward
	end
end

------------------------------------------------------------------ TABLONES DEL MAPA
-- Tarjeta de un encargo dentro del tablón.
local function card(gui, index)
	local frame = Ui.make("Frame", gui, {
		Name = "Card" .. index, Size = UDim2.new(1, -24, 0.27, -8), Position = UDim2.new(0, 12, 0.12 + (index - 1) * 0.27, 4),
		BackgroundColor3 = RGB(36, 32, 52), BorderSizePixel = 0,
	})
	Ui.make("UICorner", frame, { CornerRadius = UDim.new(0, 12) })
	Ui.make("UIStroke", frame, { Thickness = 3, Color = RGB(255, 206, 50) })
	local c = { frame = frame }
	c.badge = Ui.make("TextLabel", frame, {
		Size = UDim2.new(0.2, 0, 0.36, 0), Position = UDim2.new(0.79, 0, 0.06, 0), BackgroundColor3 = RGB(255, 206, 50),
		Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = RGB(40, 30, 20),
	})
	Ui.make("UICorner", c.badge, { CornerRadius = UDim.new(0.3, 0) })
	c.text = Ui.text(frame, { Size = UDim2.new(0.76, 0, 0.36, 0), Position = UDim2.new(0.02, 0, 0.06, 0), TextColor3 = WHITE })
	local back = Ui.make("Frame", frame, {
		Size = UDim2.new(0.62, 0, 0.22, 0), Position = UDim2.new(0.02, 0, 0.47, 0), BackgroundColor3 = RGB(70, 64, 92), BorderSizePixel = 0,
	})
	Ui.make("UICorner", back, { CornerRadius = UDim.new(0.5, 0) })
	c.bar = Ui.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
	Ui.make("UICorner", c.bar, { CornerRadius = UDim.new(0.5, 0) })
	c.count = Ui.text(frame, { Size = UDim2.new(0.33, 0, 0.26, 0), Position = UDim2.new(0.66, 0, 0.45, 0), TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Right })
	c.reward = Ui.text(frame, { Size = UDim2.new(0.96, 0, 0.24, 0), Position = UDim2.new(0.02, 0, 0.73, 0), TextColor3 = GOLD })
	return c
end

local boards = {} -- [cara del tablón] = { gui, cards, header, footer }

-- El texto que trae el mapa se cambia por las tarjetas. Con el mapa cargando por trozos, la lista
-- puede llegar después que el tablón: por eso también se apaga al llegar.
local function hideList(child)
	if child.Name == "List" and child:IsA("SurfaceGui") then
		child.Enabled = false
	end
end

local function buildBoard(face)
	for _, child in face:GetChildren() do
		hideList(child)
	end
	face.ChildAdded:Connect(hideList)
	local gui = Ui.make("SurfaceGui", face, {
		Name = "Encargos", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40, LightInfluence = 0, ResetOnSpawn = false,
	})
	local b = { gui = gui, cards = {} }
	b.header = Ui.text(gui, { Size = UDim2.new(1, -24, 0.1, 0), Position = UDim2.new(0, 12, 0.015, 0), TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Center })
	for i = 1, 3 do
		b.cards[i] = card(gui, i)
	end
	b.footer = Ui.text(gui, { Size = UDim2.new(1, -24, 0.07, 0), Position = UDim2.new(0, 12, 0.925, 0), TextColor3 = RGB(200, 196, 220), TextXAlignment = Enum.TextXAlignment.Center })
	boards[face] = b
	return b
end

local function refreshBoard(face)
	local field = Fields[face:GetAttribute("Missions")]
	if not field then
		return
	end
	local b = boards[face] or buildBoard(face)
	local open = (gameState and gameState.zones or 1) >= field.id
	b.header.Text = open and "Encargos de " .. field.name or "Encargos (zona cerrada)"
	local unlocking = true
	for i, c in b.cards do
		local info = describe(field, i)
		c.text.Text = info.text
		c.badge.Text = "Nv " .. info.level
		c.bar.Size = UDim2.fromScale(open and info.progress / info.goal or 0, 1)
		c.count.Text = string.format("%d / %d", open and info.progress or 0, info.goal)
		c.reward.Text = "Premio: " .. info.reward
		unlocking = unlocking and info.level == 1
	end
	local nextField = Fields[field.id + 1]
	if unlocking and nextField then
		b.footer.Text = "Haz el nivel 1 de los tres para abrir " .. nextField.name
	else
		b.footer.Text = "Se repiten: cada nivel pide más y paga más"
	end
end

local function refreshAll()
	refreshPanel()
	for _, face in CollectionService:GetTagged("MissionBoard") do
		task.spawn(refreshBoard, face)
	end
end

function ZoneController.render(newState)
	gameState = newState
	refreshAll()
end

function ZoneController.start()
	panel = Ui.frame(nil, {
		Name = "Zona", Size = UDim2.fromOffset(HudLayout.cardWidth(), 170),
		BackgroundColor3 = Ui.COLORS.panel, BackgroundTransparency = 0.12, Visible = false,
	})
	HudLayout.adopt(panel, HudLayout.rightColumn(), 3)
	HudLayout.Changed:Connect(refreshPanel)
	player:GetAttributeChangedSignal("GuiaBujia"):Connect(refreshPanel)
	panel:GetPropertyChangedSignal("AbsolutePosition"):Connect(fitLines)
	title = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 4), TextColor3 = GOLD })
	hint = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 27), TextWrapped = true, TextStrokeTransparency = 1 })
	for i = 1, 3 do
		local y = 56 + (i - 1) * 38
		local line = {}
		line.text = Ui.text(panel, { Size = UDim2.new(1, -90, 0, 16), Position = UDim2.fromOffset(10, y) })
		local back = Ui.make("Frame", panel, { Size = UDim2.new(1, -20, 0, 5), Position = UDim2.fromOffset(10, y + 17), BackgroundColor3 = Ui.COLORS.row, BorderSizePixel = 0 })
		line.back = back
		line.bar = Ui.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
		line.count = Ui.text(panel, { Size = UDim2.new(0, 70, 0, 15), Position = UDim2.new(1, -80, 0, y), TextXAlignment = Enum.TextXAlignment.Right })
		line.reward = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 12), Position = UDim2.fromOffset(10, y + 23), TextColor3 = GOLD, TextStrokeTransparency = 1 })
		lines[i] = line
	end
	CollectionService:GetInstanceAddedSignal("MissionBoard"):Connect(refreshBoard)
	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(state)
		quest = state
		refreshAll()
	end)

	task.spawn(function()
		while true do
			task.wait(0.4)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local zone = root and Zonas.at(root.Position)
			if zone ~= current then
				current = zone
				ZonaAmbiente.set(zone)
				refreshPanel()
			else
				fitLines() -- el botón de la habilidad puede aparecer después
			end
		end
	end)
end

return ZoneController
