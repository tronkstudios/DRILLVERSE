-- Al entrar en una zona enseña un momento su nombre, su mecánica y la meta que tienes más cerca, y pinta los
-- tablones de encargos del mapa (etiqueta "MissionBoard") con el encargo exacto, su
-- nivel, tu progreso y el premio. Los encargos se repiten: cada nivel pide más y paga más.
-- Al abrir una parcela lo celebra una vez: luz por los faroles hasta su arco, su motivo, el cartel y su música.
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
local Motion = require(script.Parent.Motion)
local SoundController = require(script.Parent.SoundController)
local MusicController = require(script.Parent.MusicController)
local IntroController = require(script.Parent.IntroController)

local RGB = Color3.fromRGB
local GOLD, GREEN, WHITE = RGB(255, 214, 90), RGB(120, 255, 140), Color3.new(1, 1, 1)
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local ZoneController = {}
local panel, title, hint
local meta -- la meta de la tarjeta: texto, barra, cuenta y premio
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
		text = string.format("Pica %d rocas", goal)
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

------------------------------------------------------------------ TARJETA DE LLEGADA (COLUMNA DERECHA)
-- Va en la columna derecha del HUD (HudLayout), debajo de la tarjeta del objetivo. Sale al entrar en una
-- parcela y se quita sola: fija, con las tres metas, tapaba las etiquetas de las rocas de la derecha
-- (josemi, 25-12) y daba otras tres órdenes a la vez. Las metas se cobran solas y avisan al cumplirse;
-- lo que toca hacer lo dice la tarjeta del objetivo, y nadie más.
-- Con el dedo no se pone: la columna llegaría al botón de saltar. Se va antes de tiempo si queda encima de
-- la etiqueta de una roca y, como el resto de lo secundario, al taladrar o con una ventana o el menú abiertos.
-- Con la guía de Bujía no sale: una sola orden a la vez hasta tener el primer robot (su paso 4).
local SHOW_TIME = 6
local GUIDE_STEP = 4
local hideAt = 0
local function guiding(): boolean
	local bujia = quest and quest.npcs and quest.npcs.Bujia
	return player:GetAttribute("GuiaNino") == true
		or player:GetAttribute("GuiaBujia") == "nueva" and (bujia == nil or (bujia.step or 1) <= GUIDE_STEP)
end
local function panelShown(field): boolean
	return field ~= nil and os.clock() < hideAt and not guiding() and not HudLayout.profile().touch
		and not HudLayout.windowOpen() and not HudLayout.folded and not HudLayout.menuOpen()
end

-- ¿Está encima de la etiqueta de alguna roca (RockLabels)? Solo se mira mientras la tarjeta se ve.
local function coversLabel(): boolean
	local camera = workspace.CurrentCamera
	local from = panel.AbsolutePosition
	local to = from + panel.AbsoluteSize
	for _, rock in CollectionService:GetTagged("Rock") do
		local label = rock:FindFirstChild("Health")
		if label and label.Enabled and (rock.Position - camera.CFrame.Position).Magnitude <= label.MaxDistance then
			local at, seen = camera:WorldToScreenPoint(rock.Position + camera.CFrame.UpVector * label.StudsOffset.Y)
			local w, h = label.Size.X.Offset / 2, label.Size.Y.Offset / 2
			if seen and at.X + w > from.X and at.X - w < to.X and at.Y + h > from.Y and at.Y - h < to.Y then
				return true
			end
		end
	end
	return false
end

-- La meta que tienes más cerca de las tres; empatadas (recién llegado), la primera.
local function nearest(field)
	local best
	for i in field.missions do
		local info = describe(field, i)
		if not best or info.progress / info.goal > best.progress / best.goal then
			best = info
		end
	end
	return best
end

-- ¿Cabe la meta antes del botón de saltar o de la habilidad (en ventanas bajas de PC el «Golpe Sísmico»
-- queda justo debajo)? Si no, solo el nombre y el truco de la parcela; y si tampoco caben, no se pone.
local LINE, HEAD = 38, 56
local function fitLines()
	if not panel.Visible or not panel.Parent then
		return
	end
	local scale = panel.Parent:FindFirstChildOfClass("UIScale")
	local s = if scale then scale.Scale else 1
	local room = (HudLayout.columnLimit() - HudLayout.toastSpace() - panel.AbsolutePosition.Y) / s
	if room < HEAD then
		panel.Visible = false
		return
	end
	local fits = room >= HEAD + LINE
	local height = if fits then HEAD + LINE else HEAD
	if panel.Size.Y.Offset ~= height or panel.Size.X.Offset ~= HudLayout.cardWidth() then
		panel.Size = UDim2.fromOffset(HudLayout.cardWidth(), height)
	end
	if meta.text.Visible ~= fits then
		meta.text.Visible, meta.back.Visible, meta.count.Visible, meta.reward.Visible = fits, fits, fits, fits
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
	local info = nearest(field)
	meta.text.Text = info.text -- sin su nivel: en pantalla «nivel» es solo la profundidad de la mina
	meta.bar.Size = UDim2.fromScale(open and info.progress / info.goal or 0, 1)
	meta.count.Text = string.format("%d / %d", info.progress, info.goal)
	meta.reward.Text = "Premio: " .. info.reward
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

------------------------------------------------------------------ PARCELA NUEVA
-- Lo confirma el servidor: el aviso «¡Zona abierta: X!» (llega antes) o el número de zonas abiertas del estado.
-- El primer estado solo es el punto de partida, así que al entrar no se celebra nada. Renacer baja el número y
-- volver a abrirla sí cuenta. Si un taladro abre varias de golpe, un cartel con la última. No para los controles,
-- no mueve la cámara y no captura toques.
local ARTICLE = { Bosque = "el ", ["Volcán"] = "el ", Desierto = "el ", Islas = "las " } -- las demás, «la»
local CARD_WIDTH, CARD_HEIGHT, CARD_TIME = 340, 84, 3.6
local opened: number? = nil -- última parcela abierta que se conoce
local pendingFrom: number? = nil -- hay una celebración a punto de salir; última que ya estaba abierta
local cardGui, cardHolder, shownCard

function ZoneController.openedText(field): string
	return "¡Has desbloqueado " .. (ARTICLE[string.match(field.name, "^%S+")] or "la ") .. field.name .. "!"
end

-- Centro del arco de una parcela, a ras de suelo (el mismo punto que MapBuilder).
local function gateOf(field): Vector3
	return field.center + Vector3.new(if field.entry == "E" then Zonas.HALF - 2 else 2 - Zonas.HALF, 0, 0)
end

-- Luz por los faroles (LanternController, del integrador). Si aún no está, el resto sale igual.
local function pulseLanterns(field)
	local module = script.Parent:FindFirstChild("LanternController")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not module or not root then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			require(module).pulse(root.Position, gateOf(field))
		end)
		if not ok then
			warn("[Parcela nueva] faroles:", err)
		end
	end)
end

-- Bajo la banda de recursos y sin llegar a la columna derecha; en vertical, algo por encima del centro.
local function placeCard()
	local size, s = cardGui.AbsoluteSize, HudLayout.scale()
	local left, right = 14, size.X - 14
	local y = 8 + 90 * s
	if HudLayout.stacked then
		y = size.Y * 0.36
	else
		right -= HudLayout.cardWidth() * s + 8
	end
	local fit = math.min(s, (right - left) / CARD_WIDTH)
	local half = CARD_WIDTH * fit / 2
	cardHolder.UIScale.Scale = fit
	cardHolder.Position = UDim2.fromOffset(math.clamp(size.X / 2, left + half, math.max(left + half, right - half)), y)
end

local function showCard(field, more: number)
	if not cardGui then
		cardGui = Ui.make("ScreenGui", nil, {
			Name = "ParcelaNueva", ResetOnSpawn = false, DisplayOrder = 12, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		})
		cardHolder = Ui.make("Frame", cardGui, { Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1 })
		Ui.make("UIScale", cardHolder)
		cardGui.Parent = player:WaitForChild("PlayerGui")
		cardGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeCard)
		HudLayout.Changed:Connect(placeCard)
	end
	if shownCard then
		shownCard:Destroy()
	end
	placeCard()
	local mine = Ui.frame(cardHolder, { Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Ui.COLORS.panel, Visible = false })
	shownCard = mine
	local emblem = Ui.frame(mine, { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = Ui.COLORS.row })
	local icon = { Size = UDim2.fromOffset(54, 54), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }
	local lock = Ui.icon(emblem, "zoneLocked", icon)
	local drawing = Ui.icon(emblem, string.format("zone%02d", field.id), icon)
	drawing.Visible = false
	Ui.text(mine, {
		Size = UDim2.new(1, -94, 0, if more > 0 then 44 else 64), Position = UDim2.fromOffset(84, 10), TextWrapped = true,
		TextColor3 = GOLD, Text = ZoneController.openedText(field),
	})
	if more > 0 then
		Ui.text(mine, { Size = UDim2.new(1, -94, 0, 18), Position = UDim2.fromOffset(84, 56), Text = if more == 1 then "y otra parcela más" else string.format("y %d parcelas más", more) })
	end
	Motion.enter(mine)
	-- Con la última nota del motivo, el candado deja paso al emblema.
	task.delay(SoundController.ZONE_LANDS, function()
		if shownCard == mine then
			lock.Visible, drawing.Visible = false, true
			emblem.BackgroundColor3 = field.accent
			Motion.pop(emblem, 0.25)
		end
	end)
	task.delay(CARD_TIME, function()
		if shownCard == mine then
			Motion.exit(mine, function()
				if shownCard == mine then
					shownCard = nil
				end
				mine:Destroy()
			end)
		end
	end)
end

local function celebrate(before: number)
	local field = Fields[opened :: number]
	pulseLanterns(field)
	SoundController.zoneUnlocked(field.id) -- si el aviso ya lo ha pedido, no se repite
	MusicController.welcome(field.theme)
	showCard(field, field.id - before - 1)
end

local function openedNow(id: number)
	local before = opened or id - 1
	if id <= before then
		return
	end
	opened = id
	if not pendingFrom then
		pendingFrom = before
		task.delay(0.06, function() -- junta las que se abren de golpe
			while IntroController.isRunning() do
				task.wait(0.25) -- con los logos o el menú delante no se vería: sale una sola al quitarse
			end
			local from = pendingFrom :: number
			pendingFrom = nil
			celebrate(from)
		end)
	end
end

-- Zonas abiertas según el estado del juego o el de misiones.
local function track(zones)
	if type(zones) ~= "number" or not Fields[zones] then
		return
	end
	if opened == nil or zones < opened then
		opened = zones
	else
		openedNow(zones)
	end
end

local function onNotify(text)
	local name = type(text) == "string" and string.match(text, "^¡Zona abierta: (.+)!$")
	for id, field in Fields do
		if field.name == name then
			openedNow(id)
		end
	end
end

function ZoneController.render(newState)
	gameState = newState
	track(newState.zones)
	refreshAll()
end

function ZoneController.start()
	panel = Ui.frame(nil, {
		Name = "Zona", Size = UDim2.fromOffset(HudLayout.cardWidth(), HEAD + LINE),
		BackgroundColor3 = Ui.COLORS.panel, BackgroundTransparency = 0.12, Visible = false,
	})
	HudLayout.adopt(panel, HudLayout.rightColumn(), 3)
	HudLayout.Changed:Connect(refreshPanel)
	for _, name in { "GuiaBujia", "GuiaNino" } do
		player:GetAttributeChangedSignal(name):Connect(refreshPanel)
	end
	panel:GetPropertyChangedSignal("AbsolutePosition"):Connect(fitLines)
	title = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 4), TextColor3 = GOLD })
	hint = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 27), TextWrapped = true, TextStrokeTransparency = 1 })
	meta = {}
	meta.text = Ui.text(panel, { Size = UDim2.new(1, -90, 0, 16), Position = UDim2.fromOffset(10, HEAD) })
	meta.back = Ui.make("Frame", panel, { Size = UDim2.new(1, -20, 0, 5), Position = UDim2.fromOffset(10, HEAD + 17), BackgroundColor3 = Ui.COLORS.row, BorderSizePixel = 0 })
	meta.bar = Ui.make("Frame", meta.back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
	meta.count = Ui.text(panel, { Name = "Cuenta", Size = UDim2.new(0, 70, 0, 15), Position = UDim2.new(1, -80, 0, HEAD), TextXAlignment = Enum.TextXAlignment.Right })
	meta.reward = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 12), Position = UDim2.fromOffset(10, HEAD + 23), TextColor3 = GOLD, TextStrokeTransparency = 1 })
	CollectionService:GetInstanceAddedSignal("MissionBoard"):Connect(refreshBoard)
	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(state)
		quest = state
		track(state.zones)
		refreshAll()
	end)
	remotes:WaitForChild("Notify").OnClientEvent:Connect(onNotify)

	task.spawn(function()
		while true do
			task.wait(0.4)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local zone = root and Zonas.at(root.Position)
			if zone ~= current then
				current = zone
				ZonaAmbiente.set(zone)
				hideAt = os.clock() + SHOW_TIME
				refreshPanel()
			elseif panel.Visible and (os.clock() >= hideAt or coversLabel()) then
				hideAt = 0
				refreshPanel()
			else
				fitLines() -- el botón de la habilidad puede aparecer después
			end
		end
	end)
end

return ZoneController
