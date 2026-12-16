-- Paneles para que la gente vuelva (los datos y premios los decide RetentionService):
--   * Diario: premio de cada día con racha y las tres misiones del día.
--   * Top: clasificación del servidor, de la semana y de siempre.
--   * Códigos: canjear códigos y premio por unirse al grupo.
--   * Aviso arriba cuando hay un evento o un jefe (EventService, apagado de momento).
-- Los botones van en fila arriba a la izquierda, debajo de los de Roblox.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)
local SoundController = require(script.Parent.SoundController)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GOLD, GREEN, SOFT = RGB(255, 214, 90), RGB(120, 255, 140), RGB(206, 200, 226)

local RetentionController = {}
local gui
local panels = {}
local state = nil
local boards = nil
local daily = {}  -- piezas del panel Diario
local top = { tab = "server", rows = {} }
local codes = {}
local badge
local banner = {}

local function request(action, arg)
	local remote = remotes:WaitForChild("Retention")
	local ok, success, extra = pcall(remote.InvokeServer, remote, action, arg)
	if ok and success and action ~= "Boards" then
		SoundController.play("buy")
	end
	return ok and success, extra
end

local function clock(seconds)
	seconds = math.max(math.floor(seconds), 0)
	return string.format("%dh %02dm", seconds // 3600, seconds % 3600 // 60)
end

------------------------------------------------------------------ PANEL BASE
local function showOnly(key)
	for name, frame in panels do
		frame.Visible = name == key and not frame.Visible
	end
end

local function makePanel(key, title, color)
	local frame = Ui.frame(gui, {
		Name = key, Size = UDim2.fromOffset(500, 440), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(frame)
	local header = Ui.make("Frame", frame, { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = color, BorderSizePixel = 0 })
	Ui.text(header, { Size = UDim2.new(1, -70, 1, -14), Position = UDim2.fromOffset(14, 7), Text = title })
	local _, close = Ui.button(header, { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -40, 0, 6), BackgroundColor3 = COLORS.red }, nil, function()
		frame.Visible = false
	end)
	close.Text = "X"
	panels[key] = frame
	return frame
end

local function scroller(parent, y)
	local list = Ui.make("ScrollingFrame", parent, {
		Size = UDim2.new(1, -16, 1, -(y + 8)), Position = UDim2.fromOffset(8, y), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	Ui.make("UIListLayout", list, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	Ui.make("UIPadding", list, { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 6) })
	return list
end

local function setButton(button, label, text, color)
	label.Text = text
	button.BackgroundColor3 = color
	button.AutoButtonColor = color ~= COLORS.grey
end

------------------------------------------------------------------ DIARIO
local function buildDaily()
	local frame = makePanel("Daily", "Diario", COLORS.orange)
	local list = scroller(frame, 54)

	daily.streak = Ui.text(list, { Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 1, TextColor3 = GOLD })
	local strip = Ui.make("Frame", list, { Size = UDim2.new(1, 0, 0, 92), BackgroundTransparency = 1, LayoutOrder = 2 })
	Ui.make("UIListLayout", strip, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder })
	daily.days = {}
	for i = 1, 7 do
		local tile = Ui.frame(strip, { Size = UDim2.new(1 / 7, -5, 1, -4), BackgroundColor3 = COLORS.row, LayoutOrder = i })
		local day = Ui.text(tile, { Size = UDim2.new(1, -6, 0, 18), Position = UDim2.fromOffset(3, 3), Text = "Día " .. i, TextXAlignment = Enum.TextXAlignment.Center })
		local reward = Ui.text(tile, {
			Size = UDim2.new(1, -6, 1, -26), Position = UDim2.fromOffset(3, 22), TextWrapped = true, TextColor3 = SOFT,
			TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top,
		})
		Ui.make("UITextSizeConstraint", reward, { MaxTextSize = 13 })
		daily.days[i] = { tile = tile, day = day, reward = reward }
	end
	daily.claim, daily.claimLabel = Ui.button(list, { Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = COLORS.green, LayoutOrder = 3 }, nil, function()
		if state and state.daily.canClaim then
			request("ClaimDaily")
		end
	end)

	Ui.text(list, { Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 4, Text = "Misiones del día", TextColor3 = GOLD })
	daily.quests = {}
	for i = 1, 3 do
		local row = Ui.frame(list, { Size = UDim2.new(1, 0, 0, 70), BackgroundColor3 = COLORS.row, LayoutOrder = 4 + i })
		local q = { frame = row }
		q.text = Ui.text(row, { Size = UDim2.new(1, -120, 0, 20), Position = UDim2.fromOffset(8, 5) })
		local back = Ui.make("Frame", row, { Size = UDim2.new(1, -200, 0, 10), Position = UDim2.fromOffset(8, 31), BackgroundColor3 = COLORS.panel, BorderSizePixel = 0 })
		q.bar = Ui.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
		q.count = Ui.text(row, { Size = UDim2.new(0, 76, 0, 16), Position = UDim2.new(1, -188, 0, 28), TextXAlignment = Enum.TextXAlignment.Right })
		q.reward = Ui.text(row, { Size = UDim2.new(1, -120, 0, 15), Position = UDim2.fromOffset(8, 48), TextColor3 = GOLD, TextStrokeTransparency = 1 })
		q.button, q.label = Ui.button(row, { Size = UDim2.new(0, 100, 1, -14), Position = UDim2.new(1, -108, 0, 7), BackgroundColor3 = COLORS.grey }, nil, function()
			request("ClaimQuest", i)
		end)
		daily.quests[i] = q
	end
	local bonus = Ui.frame(list, { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = RGB(128, 96, 36), LayoutOrder = 9 })
	daily.bonusText = Ui.text(bonus, { Size = UDim2.new(1, -120, 0, 20), Position = UDim2.fromOffset(8, 6), Text = "Haz las tres" })
	daily.bonusReward = Ui.text(bonus, { Size = UDim2.new(1, -120, 0, 15), Position = UDim2.fromOffset(8, 32), TextColor3 = GOLD, TextStrokeTransparency = 1 })
	daily.bonusButton, daily.bonusLabel = Ui.button(bonus, { Size = UDim2.new(0, 100, 1, -14), Position = UDim2.new(1, -108, 0, 7), BackgroundColor3 = COLORS.grey }, nil, function()
		request("ClaimBonus")
	end)
	daily.timer = Ui.text(list, { Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 10, TextColor3 = SOFT, TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Center })
end

local function renderDaily()
	if not state then
		return
	end
	local d = state.daily
	if d.broken then
		daily.streak.Text = "Perdiste la racha: empieza otra hoy"
	else
		daily.streak.Text = string.format("Racha: %d %s seguidos", d.streak, d.streak == 1 and "día" or "días")
	end
	for i, item in daily.days do
		local info = d.days[i]
		item.reward.Text = info and info.text or ""
		local done = i < d.today or (i == d.today and not d.canClaim)
		local isToday = i == d.today and d.canClaim
		item.tile.BackgroundColor3 = done and RGB(52, 120, 70) or isToday and COLORS.orange or (info and info.crate) and RGB(128, 96, 36) or COLORS.row
		item.day.Text = done and "Hecho" or "Día " .. i
	end
	if d.canClaim then
		setButton(daily.claim, daily.claimLabel, "¡Cobrar día " .. d.today .. "!", COLORS.green)
	else
		setButton(daily.claim, daily.claimLabel, "Vuelve mañana", COLORS.grey)
	end
	local allClaimed = true
	for i, q in daily.quests do
		local quest = state.quests[i]
		q.frame.Visible = quest ~= nil
		if quest then
			q.text.Text = quest.text
			q.bar.Size = UDim2.fromScale(math.clamp(quest.progress / quest.goal, 0, 1), 1)
			q.count.Text = NumberFormat(quest.progress) .. " / " .. NumberFormat(quest.goal)
			q.reward.Text = "Premio: " .. quest.reward
			if quest.claimed then
				setButton(q.button, q.label, "Hecha", COLORS.grey)
			elseif quest.progress >= quest.goal then
				setButton(q.button, q.label, "Cobrar", COLORS.green)
			else
				setButton(q.button, q.label, "En curso", COLORS.grey)
			end
			allClaimed = allClaimed and quest.claimed
		end
	end
	daily.bonusReward.Text = "Premio extra: " .. state.bonus.reward
	if state.bonus.claimed then
		setButton(daily.bonusButton, daily.bonusLabel, "Hecho", COLORS.grey)
	elseif state.bonus.ready then
		setButton(daily.bonusButton, daily.bonusLabel, "Cobrar", COLORS.green)
	else
		setButton(daily.bonusButton, daily.bonusLabel, allClaimed and "Cobrar" or "Faltan", COLORS.grey)
	end
	-- Aviso en el botón si hay algo que cobrar.
	local pending = d.canClaim or state.bonus.ready
	for _, quest in state.quests do
		pending = pending or (not quest.claimed and quest.progress >= quest.goal)
	end
	badge.Visible = pending
end

------------------------------------------------------------------ TOP
local TABS = { { "server", "Servidor" }, { "week", "Semana" }, { "ever", "Siempre" } }

local function renderTop()
	if not boards then
		return
	end
	local entries = boards[top.tab] or {}
	for i, row in top.rows do
		local entry = entries[i]
		row.frame.Visible = entry ~= nil or i <= 3
		if entry then
			local value = top.tab == "server" and entry.week or entry.value
			row.name.Text = string.format("%d.  %s", i, entry.name)
			row.value.Text = NumberFormat(value)
			row.frame.BackgroundColor3 = i == 1 and RGB(150, 112, 30) or i == 2 and RGB(110, 110, 130) or i == 3 and RGB(120, 76, 46) or COLORS.row
		else
			row.name.Text = i .. ".  ---"
			row.value.Text = ""
			row.frame.BackgroundColor3 = COLORS.row
		end
	end
	for key, tab in top.tabs do
		tab.BackgroundColor3 = key == top.tab and COLORS.blue or COLORS.grey
	end
	local notes = {
		server = "Monedas ganadas esta semana por los que están aquí",
		week = "Monedas ganadas esta semana en todos los servidores (empieza el lunes)",
		ever = "Monedas ganadas desde siempre en todos los servidores",
	}
	top.note.Text = notes[top.tab]
	top.mine.Text = state and ("Tú esta semana: " .. NumberFormat(state.weekly) .. " monedas") or ""
end

local function buildTop()
	local frame = makePanel("Top", "Mejores taladradores", COLORS.gold)
	top.tabs = {}
	for i, tab in TABS do
		local button, label = Ui.button(frame, { Size = UDim2.new(1 / 3, -12, 0, 36), Position = UDim2.new((i - 1) / 3, 8, 0, 54), BackgroundColor3 = COLORS.grey }, nil, function()
			top.tab = tab[1]
			renderTop()
		end)
		label.Text = tab[2]
		top.tabs[tab[1]] = button
	end
	top.note = Ui.text(frame, { Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(10, 96), TextColor3 = SOFT, TextStrokeTransparency = 1 })
	top.mine = Ui.text(frame, { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.new(0, 10, 1, -28), TextColor3 = GOLD })
	local list = scroller(frame, 118)
	list.Size = UDim2.new(1, -16, 1, -152)
	for i = 1, 10 do
		local row = Ui.frame(list, { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = COLORS.row, LayoutOrder = i })
		top.rows[i] = {
			frame = row,
			name = Ui.text(row, { Size = UDim2.new(0.65, -10, 1, -8), Position = UDim2.fromOffset(8, 4) }),
			value = Ui.text(row, { Size = UDim2.new(0.35, -10, 1, -8), Position = UDim2.new(0.65, 0, 0, 4), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GOLD }),
		}
	end
end

------------------------------------------------------------------ CÓDIGOS Y GRUPO
local function buildCodes()
	local frame = makePanel("Codes", "Códigos", COLORS.blue)
	frame.Size = UDim2.fromOffset(460, 300)
	Ui.text(frame, { Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 56), Text = "Escribe un código de TronkStudios:", TextColor3 = SOFT })
	local box = Ui.make("TextBox", frame, {
		Size = UDim2.new(1, -150, 0, 44), Position = UDim2.fromOffset(12, 82), BackgroundColor3 = COLORS.row, BorderSizePixel = 0,
		Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), PlaceholderText = "CÓDIGO", Text = "", ClearTextOnFocus = false,
	})
	Ui.make("UIStroke", box, { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	Ui.make("UIPadding", box, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) })
	local _, redeem = Ui.button(frame, { Size = UDim2.fromOffset(120, 44), Position = UDim2.new(1, -132, 0, 82), BackgroundColor3 = COLORS.green }, nil, function()
		if box.Text ~= "" and request("Redeem", box.Text) then
			box.Text = ""
		end
	end)
	redeem.Text = "Canjear"

	local group = Ui.frame(frame, { Size = UDim2.new(1, -24, 0, 130), Position = UDim2.fromOffset(12, 146), BackgroundColor3 = RGB(128, 96, 36) })
	codes.groupTitle = Ui.text(group, { Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 6), TextColor3 = GOLD })
	codes.groupText = Ui.text(group, { Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 30), TextWrapped = true, TextStrokeTransparency = 1, TextYAlignment = Enum.TextYAlignment.Top })
	codes.groupButton, codes.groupLabel = Ui.button(group, { Size = UDim2.new(1, -16, 0, 40), Position = UDim2.new(0, 8, 1, -48), BackgroundColor3 = COLORS.green }, nil, function()
		request("ClaimGroup")
	end)
end

local function renderCodes()
	if not state then
		return
	end
	local g = state.group
	codes.groupTitle.Text = "Únete al grupo " .. g.name
	codes.groupText.Text = string.format("Premio: %s. Y mientras sigas en el grupo, +%d %% de monedas.", g.reward, g.bonus)
	if g.claimed then
		setButton(codes.groupButton, codes.groupLabel, "Ya cobrado (+" .. g.bonus .. " % activo si sigues dentro)", COLORS.grey)
	else
		setButton(codes.groupButton, codes.groupLabel, "Ya me he unido: cobrar", COLORS.green)
	end
end

------------------------------------------------------------------ AVISO DE EVENTO
local function buildBanner()
	local frame = Ui.frame(gui, {
		Size = UDim2.fromOffset(440, 56), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 100),
		BackgroundColor3 = COLORS.ink, BackgroundTransparency = 0.1, Visible = false,
	})
	Ui.scaled(frame)
	banner.frame = frame
	banner.stroke = frame:FindFirstChildOfClass("UIStroke")
	banner.title = Ui.text(frame, { Size = UDim2.new(1, -110, 0, 24), Position = UDim2.fromOffset(10, 4) })
	banner.text = Ui.text(frame, { Size = UDim2.new(1, -110, 0, 18), Position = UDim2.fromOffset(10, 32), TextColor3 = SOFT, TextStrokeTransparency = 1 })
	banner.time = Ui.text(frame, { Size = UDim2.new(0, 90, 1, -16), Position = UDim2.new(1, -98, 0, 8), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GOLD })
end

local function onEvent(info)
	banner.info = info
	if not info or info.phase == "none" then
		banner.frame.Visible = false
		return
	end
	banner.frame.Visible = true
	banner.stroke.Color = info.color or GOLD
	banner.title.TextColor3 = info.color or GOLD
	banner.title.Text = (info.phase == "warning" and "Pronto: " or "") .. info.name
	banner.text.Text = info.text or ""
	banner.frame.Position = UDim2.new(0.5, 0, 0, 80)
	TweenService:Create(banner.frame, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 100) }):Play()
end

------------------------------------------------------------------ ARRANQUE
local function cornerButtons()
	local defs = {
		{ "Daily", "Diario", "gift", COLORS.orange },
		{ "Top", "Top", "trophy", COLORS.gold },
		{ "Trade", "Comerciar", "trade", COLORS.green },
		{ "Codes", "Códigos", "ticket", COLORS.blue },
	}
	local row = Ui.make("Frame", gui, { Size = UDim2.fromOffset(#defs * 78 - 8, 64), Position = UDim2.fromOffset(14, 62), BackgroundTransparency = 1 })
	Ui.scaled(row)
	Ui.make("UIListLayout", row, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	local buttons = {}
	for i, def in defs do
		local button, label = Ui.button(row, { Size = UDim2.fromOffset(70, 64), BackgroundColor3 = def[4], LayoutOrder = i }, def[3], function()
			SoundController.play("click")
			if def[1] == "Trade" then
				for _, frame in panels do
					frame.Visible = false
				end
				RetentionController.openTrade()
				return
			end
			showOnly(def[1])
			if def[1] == "Top" and panels.Top.Visible then
				task.spawn(function()
					local ok, result = request("Boards")
					if ok and result then
						boards = result
						renderTop()
					end
				end)
			end
		end)
		label.Text = def[2]
		buttons[def[1]] = button
	end
	badge = Ui.frame(buttons.Daily, { Size = UDim2.fromOffset(20, 20), Position = UDim2.new(1, -12, 0, -8), BackgroundColor3 = COLORS.red, Visible = false, ZIndex = 3 })
	Ui.text(badge, { Size = UDim2.fromScale(1, 1), Text = "!", TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
end

-- TradeController se engancha aquí para abrir su panel desde el botón.
RetentionController.openTrade = function() end

function RetentionController.start()
	gui = Ui.make("ScreenGui", nil, { Name = "DrillverseDiario", ResetOnSpawn = false, DisplayOrder = 7, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	buildDaily()
	buildTop()
	buildCodes()
	buildBanner()
	cornerButtons()
	gui.Parent = player:WaitForChild("PlayerGui")

	local first = true
	remotes:WaitForChild("RetentionState").OnClientEvent:Connect(function(newState)
		state = newState
		renderDaily()
		renderCodes()
		renderTop()
		-- Al entrar, si hay premio diario, se abre solo (cuando acabe la intro).
		if first then
			first = false
			if state.daily.canClaim then
				task.delay(8, function()
					if not panels.Daily.Visible then
						showOnly("Daily")
					end
				end)
			end
		end
	end)
	remotes:WaitForChild("RetentionBoards").OnClientEvent:Connect(function(newBoards)
		boards = newBoards
		renderTop()
	end)
	remotes:WaitForChild("EventState").OnClientEvent:Connect(onEvent)

	-- Relojes: cuánto queda para el día siguiente y para el final del evento.
	task.spawn(function()
		while true do
			if state then
				local left = state.daily.nextIn
				state.daily.nextIn = math.max(left - 1, 0)
				daily.timer.Text = "Nuevo premio y misiones en " .. clock(left)
			end
			local info = banner.info
			if info and info.at and banner.frame.Visible then
				local left = math.max(math.floor(info.at - workspace:GetServerTimeNow()), 0)
				banner.time.Text = string.format("%d:%02d", left // 60, left % 60)
			elseif banner.frame.Visible then
				banner.time.Text = ""
			end
			task.wait(1)
		end
	end)
end

return RetentionController
