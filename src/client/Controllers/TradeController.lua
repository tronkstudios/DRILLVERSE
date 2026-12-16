-- Comercio entre jugadores (lo decide TradeService). Tres pantallas:
--   * Lista de jugadores del servidor con «Invitar».
--   * Invitación recibida: Aceptar o Rechazar.
--   * Comercio abierto: a la izquierda lo que das (robots con - y +, monedas y tuercas),
--     a la derecha lo que te da el otro; «Listo» de los dos y cuenta atrás.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Miners = require(Shared.Config.Miners)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)
local SoundController = require(script.Parent.SoundController)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GOLD, SOFT = RGB(255, 214, 90), RGB(206, 200, 226)

local TradeController = {}
local gui, picker, pickerList, invitePopup, trade
local state = nil
local draft = { robots = {}, coins = 0, tuercas = 0 }
local pickerRows = {}
local invite = nil

local function request(action, arg)
	local remote = remotes:WaitForChild("Trade")
	local ok, success = pcall(remote.InvokeServer, remote, action, arg)
	return ok and success
end

local function header(frame, title, color, onClose)
	local bar = Ui.make("Frame", frame, { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = color, BorderSizePixel = 0 })
	local label = Ui.text(bar, { Size = UDim2.new(1, -70, 1, -14), Position = UDim2.fromOffset(14, 7), Text = title })
	local _, close = Ui.button(bar, { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -40, 0, 6), BackgroundColor3 = COLORS.red }, nil, onClose)
	close.Text = "X"
	return label
end

local function scroller(parent, size, position)
	local list = Ui.make("ScrollingFrame", parent, {
		Size = size, Position = position, BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	Ui.make("UIListLayout", list, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	Ui.make("UIPadding", list, { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 4) })
	return list
end

local function clear(list)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function rarityColor(rarity)
	local info = Miners.RARITY[rarity]
	return info and info.color or Color3.new(1, 1, 1)
end

------------------------------------------------------------------ ELEGIR JUGADOR
local function refreshPicker()
	for _, row in pickerRows do
		row:Destroy()
	end
	table.clear(pickerRows)
	local others = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			others += 1
			local row = Ui.frame(pickerList, { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = COLORS.row, LayoutOrder = others })
			Ui.text(row, { Size = UDim2.new(1, -140, 1, -14), Position = UDim2.fromOffset(10, 7), Text = other.DisplayName })
			local _, label = Ui.button(row, { Size = UDim2.fromOffset(110, 34), Position = UDim2.new(1, -116, 0, 6), BackgroundColor3 = COLORS.green }, nil, function()
				SoundController.play("click")
				request("Invite", other.UserId)
			end)
			label.Text = "Invitar"
			table.insert(pickerRows, row)
		end
	end
	if others == 0 then
		local row = Ui.text(pickerList, { Size = UDim2.new(1, 0, 0, 40), Text = "No hay nadie más en el servidor", TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Center })
		table.insert(pickerRows, row)
	end
end

local function buildPicker()
	picker = Ui.frame(gui, {
		Size = UDim2.fromOffset(420, 380), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(picker)
	header(picker, "Comerciar", COLORS.green, function()
		picker.Visible = false
	end)
	Ui.text(picker, {
		Size = UDim2.new(1, -24, 0, 36), Position = UDim2.fromOffset(12, 52), TextWrapped = true, TextColor3 = SOFT, TextStrokeTransparency = 1,
		Text = "Cambia robots, monedas y tuercas con alguien de este servidor. Los taladros no se cambian.",
	})
	pickerList = scroller(picker, UDim2.new(1, -16, 1, -100), UDim2.fromOffset(8, 94))
end

------------------------------------------------------------------ INVITACIÓN
local function buildInvite()
	invitePopup = Ui.frame(gui, {
		Size = UDim2.fromOffset(380, 120), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 170),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(invitePopup)
	local text = Ui.text(invitePopup, { Name = "Message", Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(10, 8), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center })
	local function answer(accept)
		invitePopup.Visible = false
		if invite then
			request("Answer", { from = invite.from, accept = accept })
			invite = nil
		end
	end
	local _, yes = Ui.button(invitePopup, { Size = UDim2.new(0.5, -15, 0, 44), Position = UDim2.new(0, 10, 1, -54), BackgroundColor3 = COLORS.green }, nil, function()
		answer(true)
	end)
	yes.Text = "Aceptar"
	local _, no = Ui.button(invitePopup, { Size = UDim2.new(0.5, -15, 0, 44), Position = UDim2.new(0.5, 5, 1, -54), BackgroundColor3 = COLORS.red }, nil, function()
		answer(false)
	end)
	no.Text = "Rechazar"
	remotes:WaitForChild("TradeInvite").OnClientEvent:Connect(function(fromId, fromName, seconds)
		invite = { from = fromId }
		text.Text = fromName .. " quiere comerciar contigo"
		invitePopup.Visible = true
		SoundController.play("click")
		local token = invite
		task.delay(seconds, function()
			if invite == token then
				invite = nil
				invitePopup.Visible = false
			end
		end)
	end)
end

------------------------------------------------------------------ COMERCIO ABIERTO
local function sendDraft()
	task.spawn(request, "Offer", draft)
end

local function numberBox(parent, position, icon, key)
	local holder = Ui.frame(parent, { Size = UDim2.new(0.5, -18, 0, 38), Position = position, BackgroundColor3 = COLORS.row })
	Icons.new(holder, icon, { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(0, 6, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) })
	local box = Ui.make("TextBox", holder, {
		Size = UDim2.new(1, -44, 1, -10), Position = UDim2.fromOffset(38, 5), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne,
		TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "0", ClearTextOnFocus = true, TextXAlignment = Enum.TextXAlignment.Left,
	})
	box.FocusLost:Connect(function()
		local value = tonumber((box.Text:gsub("[^%d]", ""))) or 0
		local max = state and state.inventory and state.inventory[key] or 0
		value = math.clamp(math.floor(value), 0, max)
		box.Text = tostring(value)
		if draft[key] ~= value then
			draft[key] = value
			sendDraft()
		end
	end)
	return box
end

local function buildTrade()
	trade = {}
	local frame = Ui.frame(gui, {
		Size = UDim2.fromOffset(640, 460), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(frame)
	trade.frame = frame
	trade.title = header(frame, "Comercio", COLORS.green, function()
		request("Cancel")
	end)
	-- Columna izquierda: lo que das.
	Ui.text(frame, { Size = UDim2.new(0.5, -16, 0, 22), Position = UDim2.fromOffset(12, 54), Text = "Tú das", TextColor3 = GOLD })
	trade.myList = scroller(frame, UDim2.new(0.5, -16, 1, -214), UDim2.fromOffset(8, 80))
	trade.coins = numberBox(frame, UDim2.new(0, 10, 1, -128), "coin", "coins")
	trade.tuercas = numberBox(frame, UDim2.new(0, 10, 1, -84), "up", "tuercas")
	-- Columna derecha: lo que recibes.
	trade.theirTitle = Ui.text(frame, { Size = UDim2.new(0.5, -16, 0, 22), Position = UDim2.new(0.5, 6, 0, 54), Text = "Recibes", TextColor3 = GOLD })
	trade.theirList = scroller(frame, UDim2.new(0.5, -16, 1, -170), UDim2.new(0.5, 4, 0, 80))
	trade.theirReady = Ui.text(frame, { Size = UDim2.new(0.5, -16, 0, 22), Position = UDim2.new(0.5, 6, 1, -84), TextXAlignment = Enum.TextXAlignment.Center })
	-- Abajo: Listo y cuenta atrás.
	trade.ready, trade.readyLabel = Ui.button(frame, { Size = UDim2.new(0.5, -18, 0, 36), Position = UDim2.new(0.5, 6, 1, -46), BackgroundColor3 = COLORS.green }, nil, function()
		SoundController.play("click")
		request("Ready", not (state and state.myReady))
	end)
	trade.status = Ui.text(frame, { Size = UDim2.new(0.5, -18, 0, 30), Position = UDim2.new(0, 12, 1, -40), TextColor3 = SOFT, TextStrokeTransparency = 1 })
end

local function myRow(list, order, item, offered)
	local def = Miners.byId[item.id]
	local row = Ui.frame(list, { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = COLORS.row, LayoutOrder = order })
	Ui.text(row, { Size = UDim2.new(1, -112, 0, 20), Position = UDim2.fromOffset(8, 3), Text = def and def.name or item.id, TextColor3 = rarityColor(def and def.rarity) })
	Ui.text(row, { Size = UDim2.new(1, -112, 0, 14), Position = UDim2.fromOffset(8, 23), Text = string.format("Tienes %d · das %d", item.count, offered), TextColor3 = SOFT, TextStrokeTransparency = 1 })
	local _, minus = Ui.button(row, { Size = UDim2.fromOffset(42, 32), Position = UDim2.new(1, -96, 0, 4), BackgroundColor3 = offered > 0 and COLORS.red or COLORS.grey }, nil, function()
		if offered > 0 then
			draft.robots[item.id] = offered - 1 > 0 and offered - 1 or nil
			sendDraft()
		end
	end)
	minus.Text = "-"
	local _, plus = Ui.button(row, { Size = UDim2.fromOffset(42, 32), Position = UDim2.new(1, -48, 0, 4), BackgroundColor3 = offered < item.count and COLORS.green or COLORS.grey }, nil, function()
		if offered < item.count then
			draft.robots[item.id] = offered + 1
			sendDraft()
		end
	end)
	plus.Text = "+"
end

local function theirRow(list, order, text, color)
	local row = Ui.frame(list, { Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = COLORS.row, LayoutOrder = order })
	Ui.text(row, { Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5), Text = text, TextColor3 = color or Color3.new(1, 1, 1) })
end

local function renderTrade()
	if not state or not state.open then
		trade.frame.Visible = false
		return
	end
	picker.Visible = false
	trade.frame.Visible = true
	trade.title.Text = "Comercio con " .. state.partner
	trade.theirTitle.Text = "Recibes de " .. state.partner
	-- La oferta buena es la del servidor.
	draft = { robots = {}, coins = state.mine.coins, tuercas = state.mine.tuercas }
	for _, robot in state.mine.robots do
		draft.robots[robot.id] = robot.count
	end
	clear(trade.myList)
	local inventory = state.inventory or { robots = {} }
	if #inventory.robots == 0 then
		theirRow(trade.myList, 1, "No tienes robots que se puedan cambiar", SOFT)
	end
	for i, item in inventory.robots do
		myRow(trade.myList, i, item, draft.robots[item.id] or 0)
	end
	if not trade.coins:IsFocused() then
		trade.coins.Text = tostring(draft.coins)
	end
	if not trade.tuercas:IsFocused() then
		trade.tuercas.Text = tostring(draft.tuercas)
	end
	clear(trade.theirList)
	local order = 0
	for _, robot in state.theirs.robots do
		order += 1
		theirRow(trade.theirList, order, string.format("%s x%d", robot.name, robot.count), rarityColor(robot.rarity))
	end
	if state.theirs.coins > 0 then
		order += 1
		theirRow(trade.theirList, order, NumberFormat(state.theirs.coins) .. " monedas", GOLD)
	end
	if state.theirs.tuercas > 0 then
		order += 1
		theirRow(trade.theirList, order, state.theirs.tuercas .. " tuercas", SOFT)
	end
	if order == 0 then
		theirRow(trade.theirList, 1, "Aún no ofrece nada", SOFT)
	end
	trade.theirReady.Text = state.theirReady and "¡" .. state.partner .. " está listo!" or state.partner .. " aún no está listo"
	trade.theirReady.TextColor3 = state.theirReady and RGB(120, 255, 140) or SOFT
	trade.readyLabel.Text = state.myReady and "Quitar listo" or "Listo"
	trade.ready.BackgroundColor3 = state.myReady and COLORS.orange or COLORS.green
	if state.countdown then
		trade.status.Text = "Se cambia en " .. state.countdown .. "..."
		trade.status.TextColor3 = GOLD
	else
		trade.status.Text = "Si cambia algo, los dos tenéis que volver a pulsar Listo"
		trade.status.TextColor3 = SOFT
	end
end

function TradeController.open()
	if state and state.open then
		trade.frame.Visible = true
		return
	end
	picker.Visible = not picker.Visible
	if picker.Visible then
		refreshPicker()
	end
end

function TradeController.start(retention)
	gui = Ui.make("ScreenGui", nil, { Name = "DrillverseComercio", ResetOnSpawn = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	buildPicker()
	buildInvite()
	buildTrade()
	gui.Parent = player:WaitForChild("PlayerGui")
	retention.openTrade = TradeController.open
	Players.PlayerAdded:Connect(function()
		if picker.Visible then
			refreshPicker()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if picker.Visible then
				refreshPicker()
			end
		end)
	end)
	remotes:WaitForChild("TradeState").OnClientEvent:Connect(function(newState)
		state = newState
		renderTrade()
	end)
end

return TradeController
