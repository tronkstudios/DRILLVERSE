-- Panel "Mis robots": uno por fila, con un botón para que te acompañe o vuelva a la mina.
-- Es independiente de HudController: tiene su propia pantalla y su propio botón.
-- Se abre con su botón y también en la tienda de robots y en el puesto de tu mina.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Miners = require(Shared.Config.Miners)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = Ui.COLORS

local SquadController = {}
local panel, list, summary
local rows = {} -- [n] = { frame, name, detail, button, label, id, follow }

local function newRow(index)
	local row = { frame = Ui.frame(list, { Size = UDim2.new(1, -14, 0, 54), BackgroundColor3 = COLORS.row, LayoutOrder = index }) }
	Icons.new(row.frame, "robot", { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) })
	row.name = Ui.text(row.frame, { Size = UDim2.new(1, -206, 0, 23), Position = UDim2.fromOffset(50, 6) })
	row.detail = Ui.text(row.frame, { Size = UDim2.new(1, -206, 0, 17), Position = UDim2.fromOffset(50, 31), TextStrokeTransparency = 1 })
	row.button, row.label = Ui.button(row.frame, { Size = UDim2.new(0, 142, 1, -12), Position = UDim2.new(1, -148, 0, 6) }, nil, function()
		task.spawn(function()
			remotes.Request:InvokeServer("SetFollower", { id = row.id, follow = not row.follow })
		end)
	end)
	rows[index] = row
	return row
end

function SquadController.render(state)
	local n = 0
	for _, def in Miners.list do
		local info = state.miners[def.id]
		for i = 1, info.count do
			n += 1
			local row = rows[n] or newRow(n)
			row.id, row.follow = def.id, i <= info.followers
			row.name.Text = info.count > 1 and def.name .. " " .. i or def.name
			row.detail.Text = string.format("Potencia %s, nivel %d", NumberFormat(info.power), info.level)
			row.label.Text = row.follow and "Te acompaña" or "En la mina"
			row.button.BackgroundColor3 = row.follow and COLORS.green or COLORS.blue
			row.frame.Visible = true
		end
	end
	for i = n + 1, #rows do
		rows[i].frame.Visible = false
	end
	summary.Text = n == 0 and "Aún no tienes robots: cómpralos en su tienda"
		or string.format("Te acompañan %d de %d. El resto pica en tu mina.", state.escortCount, state.maxEscorts)
end

function SquadController.start()
	local gui = Ui.make("ScreenGui", nil, { Name = "DrillverseRobots", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local corner = Ui.make("Frame", gui, { Size = UDim2.fromOffset(92, 76), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), BackgroundTransparency = 1 })
	Ui.scaled(corner)
	local _, title = Ui.button(corner, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.orange }, "robot", function()
		panel.Visible = not panel.Visible
	end)
	title.Text = "Mis robots"

	panel = Ui.frame(gui, {
		Size = UDim2.fromOffset(430, 370), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -122, 0.54, 0),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(panel)
	local header = Ui.make("Frame", panel, { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = COLORS.orange, BorderSizePixel = 0 })
	Ui.text(header, { Size = UDim2.new(1, -70, 1, -14), Position = UDim2.fromOffset(14, 7), Text = "Mis robots" })
	local _, close = Ui.button(header, { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -40, 0, 6), BackgroundColor3 = COLORS.red }, nil, function()
		panel.Visible = false
	end)
	close.Text = "X"
	summary = Ui.text(panel, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 54) })
	list = Ui.make("ScrollingFrame", panel, {
		Size = UDim2.new(1, -16, 1, -92), Position = UDim2.fromOffset(10, 84), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	Ui.make("UIListLayout", list, { Padding = UDim.new(0, 9), SortOrder = Enum.SortOrder.LayoutOrder })
	Ui.make("UIPadding", list, { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 5) })
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- En la tienda de robots y en el puesto de la mina, se abre junto al panel de compra.
	remotes.OpenShop.OnClientEvent:Connect(function(key)
		local wide = workspace.CurrentCamera.ViewportSize.X > 1150 -- en móvil taparía la tienda
		panel.Visible = wide and (key == "Miners" or key == "Mine")
	end)
end

return SquadController
