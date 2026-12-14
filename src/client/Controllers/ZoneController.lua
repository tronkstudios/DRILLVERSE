-- Al entrar en una zona enseña su nombre, su mecánica y tus encargos, y escribe tu
-- progreso en los tablones de encargos del mapa (etiqueta "MissionBoard").
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Ui = require(script.Parent.Ui)

local HALF = 70 -- media anchura de una zona
local player = Players.LocalPlayer

local ZoneController = {}
local panel, title, hint
local lines = {}
local state = nil
local current = nil

local function describe(mission)
	return mission.text or (mission.kind == "break" and "Rompe rocas de la zona") or "Consigue " .. mission.ore
end

local function progress(fieldId, index)
	local list = state and state.missions[tostring(fieldId)]
	return list and list[index] or 0
end

local function missionText(field, index)
	local mission = field.missions[index]
	return string.format("%s  %d/%d", describe(mission), progress(field.id, index), mission.goal)
end

local function refreshPanel()
	local field = current and Fields[current]
	panel.Visible = field ~= nil
	if not field then
		return
	end
	title.Text = field.name
	hint.Text = field.hint
	for i, line in lines do
		local done = progress(field.id, i) >= field.missions[i].goal
		line.Text = missionText(field, i)
		line.TextColor3 = done and Color3.fromRGB(120, 255, 140) or Color3.new(1, 1, 1)
	end
end

local function refreshBoard(board)
	local field = Fields[board:GetAttribute("Missions")]
	local gui = board:WaitForChild("List", 5)
	if not gui then
		return
	end
	for i in field.missions do
		local label = gui:WaitForChild("R" .. i, 5)
		if label then
			label.Text = missionText(field, i)
		end
	end
end

function ZoneController.render(newState)
	state = newState
	refreshPanel()
	for _, board in CollectionService:GetTagged("MissionBoard") do
		task.spawn(refreshBoard, board)
	end
end

local function zoneAt(position)
	for id, field in Fields do
		local offset = position - field.center
		if math.abs(offset.X) < HALF and math.abs(offset.Z) < HALF and math.abs(offset.Y) < 60 then
			return id
		end
	end
	return nil
end

function ZoneController.start()
	local gui = Ui.make("ScreenGui", nil, { Name = "DrillverseZona", ResetOnSpawn = false })
	-- El hueco de arriba (84) es el de la barra de monedas y mochila: nunca se pisan.
	local corner = Ui.make("Frame", gui, { Size = UDim2.fromOffset(300, 240), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), BackgroundTransparency = 1 })
	Ui.scaled(corner)
	panel = Ui.frame(corner, {
		Size = UDim2.fromOffset(300, 150), Position = UDim2.fromOffset(0, 62),
		BackgroundColor3 = Ui.COLORS.panel, BackgroundTransparency = 0.12, Visible = false,
	})
	title = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 6), TextColor3 = Color3.fromRGB(255, 214, 90) })
	hint = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 32), Position = UDim2.fromOffset(10, 34), TextWrapped = true, TextStrokeTransparency = 1 })
	for i = 1, 3 do
		lines[i] = Ui.text(panel, { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 46 + i * 24) })
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	CollectionService:GetInstanceAddedSignal("MissionBoard"):Connect(refreshBoard)

	task.spawn(function()
		while true do
			task.wait(0.4)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local zone = root and zoneAt(root.Position)
			if zone ~= current then
				current = zone
				refreshPanel()
			end
		end
	end)
end

return ZoneController
