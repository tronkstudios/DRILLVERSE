-- Pantalla de las máquinas de cápsulas (ver Config/Gacha y GachaService).
--   * Se abre con el ProximityPrompt de una máquina (etiqueta "GachaMachine").
--   * Izquierda: los 15 robotillos de la cápsula, con su rareza y si ya los tienes.
--   * Derecha: el % EXACTO de cada rareza con tu suerte de ahora (se actualiza solo),
--     el % de Dorado y Arcoíris, de dónde sale tu suerte y cuánto falta para las garantías.
--   * Abajo: tirar x1 o x10 con monedas o con vales, y cápsula diaria.
--   * Al tirar salen las tarjetas de lo conseguido; legendarios, míticos y arcoíris se
--     anuncian a todo el servidor con un cartel arriba.
-- Los % están siempre a la vista antes de tirar. Aquí no se vende nada con Robux: las cápsulas
-- se abren solo con monedas y vales ganados jugando.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gacha = require(Shared.Config.Gacha)
local Miners = require(Shared.Config.Miners)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GOLD = RGB(255, 214, 90)

local GachaController = {}
local gachaRemote
local gui, panel, title, grid, oddsRows, mutationLabel, luckLabel, pityLabel, walletLabel, messageLabel
local rollButtons, ticketToggle, dailyButton
local resultLayer, banner
local current = 1 -- cápsula abierta
local info = nil
local useTickets = false
local cards = {}
local dexMode = false -- la rejilla enseña el Robodéx entero en vez de la cápsula

local function percent(value)
	local text
	if value >= 10 then
		text = string.format("%.1f", value)
	elseif value >= 1 then
		text = string.format("%.2f", value)
	else
		text = string.format("%.3f", value)
	end
	text = text:gsub("0+$", ""):gsub("%.$", "")
	return (text:gsub("%.", ",")) .. " %"
end

local function clock(seconds)
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 3600 then
		return string.format("%d h %02d min", seconds // 3600, seconds % 3600 // 60)
	end
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

------------------------------------------------------------------ MINIATURA 3D
local function viewport(parent, robotId, props)
	local view = Ui.make("ViewportFrame", parent, props)
	view.BorderSizePixel = 0
	view.Ambient = RGB(200, 200, 210)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-1, -1, -1)
	local camera = Ui.make("Camera", view, { FieldOfView = 40 })
	view.CurrentCamera = camera
	local model = Models.miner(robotId)
	model:PivotTo(CFrame.new())
	model.Parent = view
	local _, size = model:GetBoundingBox()
	local distance = size.Magnitude * 1.15 + 1.5
	camera.CFrame = CFrame.lookAt(Vector3.new(distance * 0.55, distance * 0.35, -distance), Vector3.zero)
	return view, model
end

------------------------------------------------------------------ PINTAR
local rolling = false -- hay una tirada esperando respuesta del servidor
local function refresh()
	if not info then
		return
	end
	local capsule = Gacha.CAPSULES[current]
	if dexMode then
		local total = #Miners.list * 3
		local nextAt = (info.dex // Gacha.DEX_STEP + 1) * Gacha.DEX_STEP
		title.Text = string.format("Robodéx %d / %d · premio en %d", info.dex, total, nextAt - info.dex)
		title.TextColor3 = GOLD
	else
		title.Text = capsule.name
		title.TextColor3 = capsule.color
	end
	for _, key in Gacha.ORDER do
		local row = oddsRows[key]
		row.value.Text = percent(info.odds[key])
		local changed = math.abs(info.odds[key] - info.baseOdds[key]) > 1e-6
		row.base.Text = changed and ("antes " .. percent(info.baseOdds[key])) or ""
	end
	mutationLabel.Text = string.format("Dorado (x2): %s · Arcoíris (x5): %s", percent(info.mutations.G), percent(info.mutations.A))
	local parts = {}
	for _, part in info.luckParts do
		local text = string.format("%s x%s", part.name, (string.format("%.2f", part.mult):gsub("0+$", ""):gsub("%.$", ""):gsub("%.", ",")))
		table.insert(parts, text)
	end
	local luckText = (string.format("%.2f", info.luck):gsub("0+$", ""):gsub("%.$", ""):gsub("%.", ","))
	luckLabel.Text = "Tu suerte: x" .. luckText .. (#parts > 0 and ("  =  " .. table.concat(parts, " · ")) or "  (sin mejoras)")
		.. "\nLa suerte multiplica épicos, legendarios, míticos y mutaciones."
	pityLabel.Text = string.format("Épico o mejor garantizado en %d tiradas · Legendario garantizado en %d", info.pity.E, info.pity.L)
	walletLabel.Text = string.format("Monedas: %s   ·   Vales: %d   ·   Robodéx: %d", NumberFormat(info.coins), info.tickets, info.dex)
	local price = info.prices[current]
	local unlocked = info.unlocked[current]
	for _, item in rollButtons do
		local count = item.count
		if not unlocked then
			item.label.Text = "Cerrada"
		elseif useTickets then
			item.label.Text = string.format("x%d · %d vales", count, count)
		else
			item.label.Text = string.format("x%d · %s", count, NumberFormat(price * count))
		end
		local can = unlocked and ((useTickets and info.tickets >= count) or (not useTickets and info.coins >= price * count))
		-- Estados del botón: abriendo / cerrada / no te llega (dice cuánto falta) / listo.
		if rolling then
			item.label.Text = "Abriendo…"
		elseif unlocked and not can then
			if useTickets then
				item.label.Text = string.format("x%d · faltan %d vales", count, count - info.tickets)
			else
				item.label.Text = string.format("x%d · faltan %s", count, NumberFormat(price * count - info.coins))
			end
		end
		item.button.BackgroundColor3 = (can and not rolling) and COLORS.green or COLORS.grey
	end
	ticketToggle.label.Text = useTickets and "Pagando con vales" or "Pagando con monedas"
	ticketToggle.button.BackgroundColor3 = useTickets and COLORS.gold or COLORS.blue
	dailyButton.label.Text = info.dailyIn <= 0 and "¡Vale diario gratis!" or ("Vale diario en " .. clock(info.dailyIn))
	dailyButton.button.BackgroundColor3 = info.dailyIn <= 0 and COLORS.green or COLORS.grey
	-- Los que ya tienes
	local owned = info.dexOwned or {}
	for id, card in cards do
		card.owned.Visible = not dexMode and owned[id] == true
		if card.marks then
			local any = false
			for suffix, mark in card.marks do
				local has = owned[id .. suffix] == true
				any = any or has
				mark.TextTransparency = has and 0 or 0.75
			end
			card.view.ImageColor3 = any and Color3.new(1, 1, 1) or Color3.new(0, 0, 0) -- silueta si no lo tienes
			card.name.Text = any and card.realName or "???"
		end
	end
end

local function fetch()
	local ok, result = gachaRemote:InvokeServer("Info")
	if ok and type(result) == "table" then
		info = result
		refresh()
	end
end

local function fillGrid()
	for _, card in cards do
		card.frame:Destroy()
	end
	table.clear(cards)
	local ids = {}
	if dexMode then
		for _, def in Miners.list do
			table.insert(ids, def.id)
		end
		table.sort(ids, function(x, y)
			local dx, dy = Miners.byId[x], Miners.byId[y]
			local rx, ry = Miners.RARITY[dx.rarity].order, Miners.RARITY[dy.rarity].order
			if rx ~= ry then
				return rx > ry
			end
			return dx.order < dy.order
		end)
	else
		for _, key in { "M", "L", "E", "R", "PC", "C" } do
			for _, id in Miners.capsulePool[current][key] or {} do
				table.insert(ids, id)
			end
		end
	end
	for order, id in ids do
		local def = Miners.byId[id]
		local rarity = Miners.RARITY[def.rarity]
		local frame = Ui.frame(grid, { BackgroundColor3 = COLORS.row, LayoutOrder = order })
		Ui.make("Frame", frame, { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = rarity.color, BorderSizePixel = 0 })
		local view = viewport(frame, id, { Size = UDim2.new(1, -8, 1, -44), Position = UDim2.fromOffset(4, 8), BackgroundTransparency = 1 })
		local name = Ui.text(frame, { Size = UDim2.new(1, -6, 0, 16), Position = UDim2.new(0, 3, 1, -36), Text = def.name, TextXAlignment = Enum.TextXAlignment.Center })
		local card = { frame = frame, view = view, name = name, realName = def.name }
		card.owned = Ui.icon(frame, "check", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -25, 0, 7), Visible = false })
		if dexMode then
			-- Tres marcas: normal, dorado y arcoíris.
			card.marks = {}
			for i, item in { { "", Color3.new(1, 1, 1) }, { "+G", Miners.MUTATIONS.G.color }, { "+A", Miners.MUTATIONS.A.color } } do
				card.marks[item[1]] = Ui.text(frame, { Size = UDim2.fromOffset(18, 16), Position = UDim2.new(0.5, -27 + (i - 1) * 18, 1, -18), Text = "★", TextColor3 = item[2], TextXAlignment = Enum.TextXAlignment.Center })
			end
		else
			Ui.text(frame, { Size = UDim2.new(1, -6, 0, 13), Position = UDim2.new(0, 3, 1, -18), Text = rarity.name, TextColor3 = rarity.color, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 1 })
		end
		cards[id] = card
	end
end

------------------------------------------------------------------ RESULTADOS
local function showResults(capsuleId, results)
	resultLayer:ClearAllChildren()
	resultLayer.Visible = true
	local count = #results
	local columns = math.min(count, 5)
	local rows = math.ceil(count / columns)
	local w, h = 150, 190
	local holder = Ui.make("Frame", resultLayer, {
		Size = UDim2.fromOffset(columns * (w + 10), rows * (h + 10)), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46), BackgroundTransparency = 1,
	})
	Ui.scaled(holder)
	local close = Ui.make("TextButton", resultLayer, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 20 })
	local spinning = {}
	local alive = true
	close.Activated:Connect(function()
		alive = false
		resultLayer.Visible = false
		resultLayer:ClearAllChildren()
	end)
	Ui.text(resultLayer, { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 1, -70), Text = "Toca para seguir", TextXAlignment = Enum.TextXAlignment.Center })
	-- Resumen arriba: cuántos han salido y cuál es el mejor, con el color de su rareza.
	local best, news = nil, 0
	for _, result in results do
		local def = Miners.byId[result.id]
		if def and (not best or Miners.RARITY[def.rarity].order > Miners.RARITY[best.rarity].order) then
			best = def
		end
		news += result.new and 1 or 0
	end
	if best then
		local rarity = Miners.RARITY[best.rarity]
		Ui.text(resultLayer, {
			Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 46), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = rarity.color,
			Text = count == 1 and string.format("%s · %s", best.name, rarity.name)
				or string.format("%d robots · mejor: %s (%s)%s", count, best.name, rarity.name, news > 0 and string.format(" · %d nuevos", news) or ""),
		})
	end
	task.spawn(function()
		for i, result in results do
			if not alive then
				return
			end
			local def = Miners.byId[result.id]
			local rarity = Miners.RARITY[def.rarity]
			local mutation = def.mutation and Miners.MUTATIONS[def.mutation]
			local col, row = (i - 1) % columns, (i - 1) // columns
			local card = Ui.frame(holder, { Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(col * (w + 10), row * (h + 10)), BackgroundColor3 = COLORS.panel })
			Ui.make("Frame", card, { Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = rarity.color, BorderSizePixel = 0 })
			local _, model = viewport(card, result.id, { Size = UDim2.new(1, -10, 0, 112), Position = UDim2.fromOffset(5, 12), BackgroundColor3 = rarity.color:Lerp(COLORS.ink, 0.7) })
			table.insert(spinning, model)
			Ui.text(card, { Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 128), Text = def.name, TextXAlignment = Enum.TextXAlignment.Center })
			Ui.text(card, { Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 150), Text = rarity.name, TextColor3 = rarity.color, TextXAlignment = Enum.TextXAlignment.Center })
			if mutation then
				Ui.text(card, { Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 168), Text = "★ " .. mutation.name .. " x" .. mutation.mult, TextColor3 = mutation.color, TextXAlignment = Enum.TextXAlignment.Center })
			elseif result.new then
				Ui.text(card, { Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 168), Text = "¡NUEVO!", TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Center })
			end
			-- Entra con un botecito; las raras tardan un pelín más, para el suspense.
			local scale = Ui.make("UIScale", card, { Scale = 0.2 })
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			task.wait(rarity.order >= 4 and 0.45 or 0.14)
		end
	end)
	task.spawn(function()
		local spin = 0
		while alive and resultLayer.Visible do
			spin += task.wait() * 1.4
			for _, model in spinning do
				if model.Parent then
					model:PivotTo(CFrame.Angles(0, spin, 0))
				end
			end
		end
	end)
end

local function say(text)
	messageLabel.Text = text or ""
	task.delay(3, function()
		if messageLabel.Text == text then
			messageLabel.Text = ""
		end
	end)
end

local function roll(count)
	if rolling or not info then
		return false
	end
	rolling = true
	refresh() -- botones en «Abriendo…» mientras contesta el servidor
	local ok, result = gachaRemote:InvokeServer("Roll", { capsule = current, count = count, tickets = useTickets })
	rolling = false
	if ok and type(result) == "table" then
		info = result
		refresh()
		return true
	end
	refresh() -- no ha salido: los botones vuelven a su estado
	say(type(result) == "string" and result or "No se ha podido tirar")
	return false
end

------------------------------------------------------------------ ABRIR Y CERRAR
function GachaController.open(capsuleId, dex)
	current = capsuleId or current
	dexMode = dex == true
	panel.Visible = true
	fillGrid()
	task.spawn(fetch)
end

function GachaController.close()
	panel.Visible = false
end

------------------------------------------------------------------ ARRANQUE
-- Dibujo a la izquierda de un botón; el texto se aparta lo justo.
local RARITY_ICONS = { "rarity6", "rarity5", "rarity4", "rarity3", "rarity2", "rarity1" }
local function withIcon(label, name: string, size: number)
	Ui.icon(label.Parent, name, { Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 5, 0.5, 0) })
	label.Size, label.Position = UDim2.new(1, -size - 14, 1, -10), UDim2.fromOffset(size + 8, 5)
end

function GachaController.start()
	gachaRemote = remotes:WaitForChild("Gacha")
	gui = Ui.make("ScreenGui", nil, { Name = "DrillverseCapsulas", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 5 })

	panel = Ui.frame(gui, {
		Size = UDim2.fromOffset(880, 520), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	panel:AddTag("PanelGrande") -- ventana centrada: las columnas laterales se apartan (PanelNav)
	panel:SetAttribute("AnimarEntrada", true)
	Ui.scaled(panel)
	Ui.canvas(panel)
	-- Cápsulas = rareza: cabecera morada de caramelo.
	local header = Ui.make("Frame", panel, { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = Color3.fromRGB(125, 70, 215), BorderSizePixel = 0 })
	Ui.header(header)
	title = Ui.text(header, { Size = UDim2.new(1, -430, 1, -12), Position = UDim2.fromOffset(14, 6) })
	local _, dexLabel = Ui.button(header, { Size = UDim2.fromOffset(92, 34), Position = UDim2.new(1, -420, 0, 7), BackgroundColor3 = COLORS.gold }, nil, function()
		GachaController.open(current, not dexMode)
	end)
	dexLabel.Text = "Robodéx"
	withIcon(dexLabel, "regionBook", 24)
	local _, closeLabel = Ui.button(header, { Size = UDim2.fromOffset(36, 36), Position = UDim2.new(1, -42, 0, 6), BackgroundColor3 = COLORS.red }, nil, GachaController.close)
	closeLabel.Text = ""
	Ui.icon(closeLabel.Parent, "close", { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	-- Pestañas de las tres cápsulas
	for i, capsule in Gacha.CAPSULES do
		local _, label = Ui.button(header, { Size = UDim2.fromOffset(84, 34), Position = UDim2.new(1, -52 - (4 - i) * 90, 0, 7), BackgroundColor3 = capsule.color }, nil, function()
			GachaController.open(capsule.id)
		end)
		label.Text = (capsule.name:gsub("Cápsula ", ""))
		withIcon(label, ({ "capsuleSurface", "capsuleUnder", "capsuleHigh" })[i], 24)
	end

	-- Izquierda: robotillos de la cápsula
	grid = Ui.make("ScrollingFrame", panel, {
		Size = UDim2.new(0, 500, 1, -196), Position = UDim2.fromOffset(12, 58), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	})
	Ui.make("UIGridLayout", grid, { CellSize = UDim2.fromOffset(92, 118), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	Ui.make("UIPadding", grid, { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) })

	-- Derecha: probabilidades exactas
	local odds = Ui.frame(panel, { Size = UDim2.new(0, 340, 0, 318), Position = UDim2.fromOffset(526, 58), BackgroundColor3 = COLORS.row })
	Ui.text(odds, { Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 6), Text = "Probabilidades ahora mismo", TextColor3 = GOLD })
	oddsRows = {}
	for i, key in { "M", "L", "E", "R", "PC", "C" } do
		local rarity = Miners.RARITY[key]
		local y = 32 + (i - 1) * 27
		-- Filas de la más rara a la más común: rarity6 a rarity1.
		Ui.icon(odds, RARITY_ICONS[i], { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(6, y - 1) })
		Ui.text(odds, { Size = UDim2.fromOffset(108, 22), Position = UDim2.fromOffset(34, y), Text = rarity.name, TextColor3 = rarity.color })
		oddsRows[key] = {
			value = Ui.text(odds, { Size = UDim2.fromOffset(86, 22), Position = UDim2.fromOffset(144, y), TextXAlignment = Enum.TextXAlignment.Right }),
			base = Ui.text(odds, { Size = UDim2.fromOffset(96, 16), Position = UDim2.fromOffset(238, y + 4), TextColor3 = RGB(190, 185, 210), TextStrokeTransparency = 1 }),
		}
	end
	mutationLabel = Ui.text(odds, { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 198), TextColor3 = RGB(255, 200, 120) })
	luckLabel = Ui.text(odds, { Size = UDim2.new(1, -16, 0, 56), Position = UDim2.fromOffset(8, 220), TextScaled = false, TextSize = 14, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 1 })
	pityLabel = Ui.text(odds, { Size = UDim2.new(1, -16, 0, 34), Position = UDim2.fromOffset(8, 278), TextScaled = false, TextSize = 13, TextWrapped = true, TextColor3 = RGB(160, 230, 255), TextStrokeTransparency = 1 })

	-- Abajo: tirar
	Ui.icon(panel, "coins", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(0, 12, 1, -133) })
	walletLabel = Ui.text(panel, { Size = UDim2.new(1, -50, 0, 20), Position = UDim2.new(0, 38, 1, -132) })
	messageLabel = Ui.text(panel, { Size = UDim2.new(0, 340, 0, 18), Position = UDim2.fromOffset(526, 380), TextColor3 = RGB(255, 140, 140), TextXAlignment = Enum.TextXAlignment.Center })
	rollButtons = {}
	for i, count in Gacha.MULTI do
		local button, label = Ui.button(panel, { Size = UDim2.fromOffset(244, 50), Position = UDim2.new(0, 12 + (i - 1) * 256, 1, -106), BackgroundColor3 = COLORS.green }, nil, function()
			roll(count)
		end)
		withIcon(label, "capsule", 34)
		table.insert(rollButtons, { button = button, label = label, count = count })
	end
	do
		local button, label = Ui.button(panel, { Size = UDim2.fromOffset(340, 50), Position = UDim2.new(0, 526, 1, -106), BackgroundColor3 = COLORS.blue }, nil, function()
			useTickets = not useTickets
			refresh()
		end)
		withIcon(label, "ticket", 34)
		ticketToggle = { button = button, label = label }
		button, label = Ui.button(panel, { Size = UDim2.fromOffset(500, 40), Position = UDim2.new(0, 12, 1, -48), BackgroundColor3 = COLORS.grey }, nil, function()
			local ok, result = gachaRemote:InvokeServer("Daily")
			if ok and type(result) == "table" then
				info = result
				refresh()
			else
				say(type(result) == "string" and result or nil)
			end
		end)
		withIcon(label, "ticketStack", 30)
		dailyButton = { button = button, label = label }
	end

	-- Capa de resultados y cartel de avisos
	resultLayer = Ui.make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.ink, BackgroundTransparency = 0.35, Visible = false, ZIndex = 10 })
	-- Oculto de verdad mientras no hay aviso (escondido solo por posición asomaba por arriba
	-- como una barra negra vacía).
	banner = Ui.frame(gui, { Size = UDim2.fromOffset(560, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), BackgroundColor3 = COLORS.ink, Visible = false })
	Ui.scaled(banner)
	local bannerText = Ui.text(banner, { Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5), TextXAlignment = Enum.TextXAlignment.Center })

	gui.Parent = player:WaitForChild("PlayerGui")

	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who ~= player then
			return
		end
		local model = prompt:FindFirstAncestorWhichIsA("Model")
		while model and not CollectionService:HasTag(model, "GachaMachine") do
			model = model:FindFirstAncestorWhichIsA("Model")
		end
		if model then
			GachaController.open(model:GetAttribute("CapsuleId"))
		end
	end)

	remotes:WaitForChild("GachaResult").OnClientEvent:Connect(showResults)
	remotes:WaitForChild("GachaAnnounce").OnClientEvent:Connect(function(name, robotId)
		local def = Miners.byId[robotId]
		if not def then
			return
		end
		local rarity = Miners.RARITY[def.rarity]
		bannerText.Text = string.format("¡%s ha sacado %s (%s)!", name, def.name, rarity.name)
		bannerText.TextColor3 = def.mutation and Miners.MUTATIONS[def.mutation].color or rarity.color
		banner.Visible = true
		TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
		task.delay(5, function()
			local out = TweenService:Create(banner, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -60) })
			out:Play()
			out.Completed:Once(function()
				banner.Visible = banner.Position.Y.Offset > 0
			end)
		end)
	end)

	-- Los datos se refrescan solos mientras la pantalla está abierta.
	task.spawn(function()
		while true do
			task.wait(5)
			if panel.Visible then
				fetch()
			end
		end
	end)
end

return GachaController
