-- Misiones en pantalla:
--   * Botón "Misiones" con la lista de lo que te pide cada personaje, tu progreso y el premio.
--   * Marca sobre cada personaje: "!" misión nueva, "?" premio listo, "..." en curso.
--   * Diálogo al hablar con un personaje.
--   * Apertura de cajas de robot con el robot que sale y su rareza.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local Miners = require(Shared.Config.Miners)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GOLD, GREEN = RGB(255, 214, 90), RGB(120, 255, 140)

local QuestController = {}
local state = nil
local panel, list, tuercasLabel, dialog, dialogName, dialogText, crateGui
local rows = {}
local dialogToken = 0

------------------------------------------------------------------ TEXTO DE UN PREMIO
local function rewardText(reward)
	if not reward then
		return ""
	end
	local parts = {}
	if reward.coins then
		table.insert(parts, "monedas")
	end
	if reward.tuercas then
		table.insert(parts, reward.tuercas .. " tuercas")
	end
	for _, key in { "robot", "robot2" } do
		local def = reward[key] and Miners.byId[reward[key]]
		if def then
			table.insert(parts, def.name .. " (" .. Miners.RARITY[def.rarity].name:lower() .. ")")
		end
	end
	if reward.crate then
		table.insert(parts, Quests.CRATES[reward.crate].name)
	end
	if reward.slot then
		table.insert(parts, "+1 hueco")
	end
	return table.concat(parts, ", ")
end

------------------------------------------------------------------ MARCAS SOBRE LOS PERSONAJES
local MARKS = {
	new = { "!", RGB(255, 220, 40) },
	ready = { "?", RGB(120, 255, 140) },
	active = { "...", RGB(220, 220, 235) },
}

local function paintNpc(model)
	local id = model:GetAttribute("NpcId")
	local mark = model:FindFirstChild("Mark", true)
	if not mark or not state then
		return
	end
	local info = state.npcs[id]
	local look = info and MARKS[info.status]
	mark.Visible = look ~= nil
	if look then
		mark.Text, mark.TextColor3 = look[1], look[2]
	end
end

local function paintAll()
	for _, model in CollectionService:GetTagged("QuestNpc") do
		paintNpc(model)
	end
end

------------------------------------------------------------------ LISTA DE MISIONES
local function newRow(index)
	local row = { frame = Ui.frame(list, { Size = UDim2.new(1, -14, 0, 76), BackgroundColor3 = COLORS.row, LayoutOrder = index }) }
	row.name = Ui.text(row.frame, { Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 4), TextColor3 = GOLD })
	row.text = Ui.text(row.frame, { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 25), TextWrapped = true })
	local back = Ui.make("Frame", row.frame, { Size = UDim2.new(1, -96, 0, 9), Position = UDim2.fromOffset(8, 47), BackgroundColor3 = COLORS.panel, BorderSizePixel = 0 })
	row.bar = Ui.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
	row.count = Ui.text(row.frame, { Size = UDim2.new(0, 80, 0, 15), Position = UDim2.new(1, -86, 0, 44), TextXAlignment = Enum.TextXAlignment.Right })
	row.reward = Ui.text(row.frame, { Size = UDim2.new(1, -16, 0, 14), Position = UDim2.fromOffset(8, 59), TextColor3 = GOLD, TextStrokeTransparency = 1 })
	rows[index] = row
	return row
end

local ORDER = { ready = 1, new = 2, active = 3 }

local function refreshList()
	if not state then
		return
	end
	tuercasLabel.Text = string.format("Tuercas: %s   ·   Robots %d / %d", NumberFormat(state.tuercas), state.used, state.slots)
	local items = {}
	for _, npc in Quests.NPCS do
		local info = state.npcs[npc.id]
		-- De las zonas cerradas no se enseña nada: aún no puedes llegar.
		local far = type(npc.place) == "number" and npc.place > state.zones
		if info and ORDER[info.status] and not (far and info.status == "new") then
			table.insert(items, { npc = npc, info = info })
		end
	end
	table.sort(items, function(a, b)
		if ORDER[a.info.status] ~= ORDER[b.info.status] then
			return ORDER[a.info.status] < ORDER[b.info.status]
		end
		return table.find(Quests.NPCS, a.npc) < table.find(Quests.NPCS, b.npc)
	end)
	for i, item in items do
		local row = rows[i] or newRow(i)
		local info, npc = item.info, item.npc
		row.frame.LayoutOrder = i
		row.frame.Visible = true
		if info.status == "new" then
			row.name.Text = npc.name .. "  ·  ¡tiene algo para ti!"
			row.text.Text = "Ve a hablar con " .. npc.name
			row.bar.Size = UDim2.fromScale(0, 1)
			row.count.Text = ""
			row.reward.Text = ""
		else
			local step = info.total and string.format("  ·  %d de %d", info.step, info.total) or ""
			row.name.Text = npc.name .. step .. (info.status == "ready" and "  ·  ¡ve a cobrar!" or "")
			row.text.Text = info.text or ""
			local goal = info.goal or 1
			row.bar.Size = UDim2.fromScale(math.clamp((info.progress or 0) / goal, 0, 1), 1)
			row.count.Text = string.format("%s / %s", NumberFormat(info.progress or 0), NumberFormat(goal))
			row.reward.Text = info.reward and "Premio: " .. rewardText(info.reward) or (npc.repeatable and "Premio: tuercas y monedas" or "")
		end
	end
	for i = #items + 1, #rows do
		rows[i].frame.Visible = false
	end
end

------------------------------------------------------------------ DIÁLOGO
local function showDialog(npcId, lines)
	local npc = Quests.byId[npcId]
	dialogName.Text = npc and npc.name or ""
	dialogName.TextColor3 = npc and npc.color or GOLD
	dialogText.Text = table.concat(lines, "\n")
	dialog.Visible = true
	panel.Visible = false
	dialogToken += 1
	local token = dialogToken
	task.delay(9, function()
		if dialogToken == token then
			dialog.Visible = false
		end
	end)
end

------------------------------------------------------------------ CAJAS
local queue, opening = {}, false

local function openNext()
	if opening or #queue == 0 then
		return
	end
	opening = true
	local crateId, robotId = table.unpack(table.remove(queue, 1))
	local crate, def = Quests.CRATES[crateId] or { name = "¡Nuevo robot!", color = GOLD }, Miners.byId[robotId]
	local rarity = Miners.RARITY[def.rarity]
	local frame = Ui.frame(crateGui, {
		Size = UDim2.fromOffset(340, 360), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48),
		BackgroundColor3 = COLORS.panel,
	})
	Ui.scaled(frame)
	local head = Ui.text(frame, { Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 8), Text = crate.name, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD })
	local view = Ui.make("ViewportFrame", frame, {
		Size = UDim2.fromOffset(260, 220), Position = UDim2.fromOffset(40, 48), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0,
		Ambient = RGB(200, 200, 210), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, -1),
	})
	local camera = Ui.make("Camera", view, {})
	view.CurrentCamera = camera
	-- La caja tiembla un momento y luego aparece el robot.
	local box = Ui.make("Frame", view, { Size = UDim2.fromOffset(110, 110), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = crate.color, BorderSizePixel = 0, Rotation = 0 })
	Ui.make("UIStroke", box, { Thickness = 5, Color = COLORS.ink })
	Ui.make("Frame", box, { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromScale(0, 0.4), BackgroundColor3 = GOLD, BorderSizePixel = 0 })
	local name = Ui.text(frame, { Size = UDim2.new(1, -20, 0, 32), Position = UDim2.fromOffset(10, 274), Text = "", TextXAlignment = Enum.TextXAlignment.Center })
	local tag = Ui.text(frame, { Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 308), Text = "", TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = rarity.color })
	for i = 1, 10 do
		box.Rotation = (i % 2 == 0 and 1 or -1) * (4 + i)
		task.wait(0.07 + i * 0.01)
	end
	box:Destroy()
	local model = Models.miner(robotId)
	model:PivotTo(CFrame.new())
	model.Parent = view
	local _, size = model:GetBoundingBox()
	local distance = size.Magnitude * 0.85 + 1
	camera.CFrame = CFrame.lookAt(Vector3.new(distance * 0.5, distance * 0.35, -distance), Vector3.zero)
	name.Text = def.name
	tag.Text = rarity.name .. " · " .. Miners.ROLES[def.role].name
	head.TextColor3 = rarity.color
	local spin = 0
	local started = os.clock()
	while os.clock() - started < 3.2 do
		spin += task.wait() * 1.6
		model:PivotTo(CFrame.Angles(0, spin, 0))
	end
	TweenService:Create(frame, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	task.wait(0.2)
	frame:Destroy()
	opening = false
	openNext()
end

------------------------------------------------------------------ ARRANQUE
function QuestController.start()
	local gui = Ui.make("ScreenGui", nil, { Name = "DrillverseMisiones", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	-- Botón debajo de "Mis robots", a la derecha.
	local corner = Ui.make("Frame", gui, { Size = UDim2.fromOffset(92, 76), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 88), BackgroundTransparency = 1 })
	Ui.scaled(corner)
	local _, label = Ui.button(corner, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.green }, "star", function()
		panel.Visible = not panel.Visible
		dialog.Visible = false
		player:SetAttribute("OpenPanel", panel.Visible and "Misiones" or nil)
	end)
	label.Text = "Misiones"

	panel = Ui.frame(gui, {
		Size = UDim2.fromOffset(440, 420), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -122, 0.54, 0),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(panel)
	local header = Ui.make("Frame", panel, { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = COLORS.green, BorderSizePixel = 0 })
	Ui.text(header, { Size = UDim2.new(1, -70, 1, -14), Position = UDim2.fromOffset(14, 7), Text = "Misiones" })
	local _, close = Ui.button(header, { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -40, 0, 6), BackgroundColor3 = COLORS.red }, nil, function()
		panel.Visible = false
	end)
	close.Text = "X"
	tuercasLabel = Ui.text(panel, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 54) })
	list = Ui.make("ScrollingFrame", panel, {
		Size = UDim2.new(1, -16, 1, -92), Position = UDim2.fromOffset(10, 84), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	Ui.make("UIListLayout", list, { Padding = UDim.new(0, 9), SortOrder = Enum.SortOrder.LayoutOrder })
	Ui.make("UIPadding", list, { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 5) })

	-- Solo un panel de la derecha abierto a la vez.
	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if player:GetAttribute("OpenPanel") == "Robots" then
			panel.Visible = false
			dialog.Visible = false
		end
	end)

	-- Diálogo abajo, en el centro.
	dialog = Ui.frame(gui, {
		Size = UDim2.fromOffset(560, 130), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(dialog)
	dialogName = Ui.text(dialog, { Size = UDim2.new(1, -60, 0, 28), Position = UDim2.fromOffset(14, 8) })
	dialogText = Ui.text(dialog, { Size = UDim2.new(1, -28, 1, -46), Position = UDim2.fromOffset(14, 38), TextScaled = false, TextSize = 20, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 1 })
	local _, closeDialog = Ui.button(dialog, { Size = UDim2.fromOffset(32, 32), Position = UDim2.new(1, -40, 0, 8), BackgroundColor3 = COLORS.red }, nil, function()
		dialog.Visible = false
	end)
	closeDialog.Text = "X"

	crateGui = Ui.make("ScreenGui", nil, { Name = "DrillverseCajas", ResetOnSpawn = false, DisplayOrder = 10 })
	crateGui.Parent = player:WaitForChild("PlayerGui")
	gui.Parent = player:WaitForChild("PlayerGui")

	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(newState)
		state = newState
		refreshList()
		paintAll()
	end)
	remotes:WaitForChild("QuestDialog").OnClientEvent:Connect(showDialog)
	remotes:WaitForChild("CrateOpened").OnClientEvent:Connect(function(crateId, robotId)
		table.insert(queue, { crateId, robotId })
		task.spawn(openNext)
	end)
	-- Los robots que da un personaje se enseñan igual que los de las cajas.
	remotes:WaitForChild("RobotGot").OnClientEvent:Connect(function(robotId, from)
		if from == "quest" or from == "mythic" then
			table.insert(queue, { from, robotId })
			task.spawn(openNext)
		end
	end)
	CollectionService:GetInstanceAddedSignal("QuestNpc"):Connect(paintNpc)
end

return QuestController
