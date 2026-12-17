-- Panel "Mis robots": uno por fila con su rareza, su función y su nivel.
--   * Te acompaña / En la mina.
--   * Subir de nivel con tuercas (suben todos los de ese tipo).
--   * Almacén: los que no caben en la mina. Se pueden sacar o desguazar (dan tuercas).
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
local RGB = Color3.fromRGB

local SquadController = {}
local panel, list, summary
local rows = {}
local gameState, questState = nil, nil

local function call(remote, ...)
	local args = table.pack(...)
	task.spawn(function()
		remote:InvokeServer(table.unpack(args, 1, args.n))
	end)
end

local function newRow(index)
	local row = { frame = Ui.frame(list, { Size = UDim2.new(1, -14, 0, 64), BackgroundColor3 = COLORS.row, LayoutOrder = index }) }
	row.stripe = Ui.make("Frame", row.frame, { Size = UDim2.new(0, 6, 1, 0), BorderSizePixel = 0 })
	Icons.new(row.frame, "robot", { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0, 12, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) })
	row.name = Ui.text(row.frame, { Size = UDim2.new(1, -250, 0, 22), Position = UDim2.fromOffset(52, 5) })
	row.detail = Ui.text(row.frame, { Size = UDim2.new(1, -250, 0, 15), Position = UDim2.fromOffset(52, 28), TextStrokeTransparency = 1 })
	row.role = Ui.text(row.frame, { Size = UDim2.new(1, -250, 0, 14), Position = UDim2.fromOffset(52, 45), TextStrokeTransparency = 1, TextColor3 = RGB(210, 206, 226) })
	row.main, row.mainLabel = Ui.button(row.frame, { Size = UDim2.new(0, 96, 1, -12), Position = UDim2.new(1, -196, 0, 6) }, nil, function()
		if row.stored then
			call(remotes.Robots, "Deploy", row.id)
		else
			call(remotes.Request, "SetFollower", { id = row.id, follow = not row.follow })
		end
	end)
	row.side, row.sideLabel = Ui.button(row.frame, { Size = UDim2.new(0, 90, 1, -12), Position = UDim2.new(1, -96, 0, 6) }, nil, function()
		if row.stored then
			call(remotes.Robots, "Scrap", row.id)
		else
			call(remotes.Robots, "Upgrade", row.id)
		end
	end)
	rows[index] = row
	return row
end

local function roleText(def)
	local role = Miners.ROLES[def.role]
	local text = role.text
	if role.bonus then
		text = string.format(text, role.bonus[def.rarity])
	end
	return role.name .. ": " .. text
end

local function render()
	if not questState then
		return
	end
	-- Primero los de la mina (los que acompañan arriba), luego el almacén.
	local entries = {}
	for id, info in questState.robots do
		local def = Miners.byId[id]
		if def then
			for i = 1, info.active do
				table.insert(entries, { def = def, info = info, follow = i <= info.followers, n = i, total = info.active })
			end
			for i = 1, info.stored do
				table.insert(entries, { def = def, info = info, stored = true, n = i, total = info.stored })
			end
		end
	end
	table.sort(entries, function(a, b)
		local ka = (a.stored and 2 or a.follow and 0 or 1)
		local kb = (b.stored and 2 or b.follow and 0 or 1)
		if ka ~= kb then
			return ka < kb
		end
		local ra, rb = Miners.RARITY[a.def.rarity].order, Miners.RARITY[b.def.rarity].order
		if ra ~= rb then
			return ra > rb
		end
		if a.def.order ~= b.def.order then
			return a.def.order < b.def.order
		end
		return a.def.id < b.def.id
	end)
	for i, entry in entries do
		local row = rows[i] or newRow(i)
		local def, info = entry.def, entry.info
		local rarity = Miners.RARITY[def.rarity]
		row.id, row.follow, row.stored = def.id, entry.follow, entry.stored
		row.frame.LayoutOrder = i
		row.stripe.BackgroundColor3 = rarity.color
		row.name.Text = entry.total > 1 and def.name .. " " .. entry.n or def.name
		row.name.TextColor3 = rarity.color
		row.detail.Text = string.format("%s · potencia %s · nivel %d", rarity.name, NumberFormat(info.power, true), info.level)
		row.role.Text = roleText(def)
		if entry.stored then
			row.mainLabel.Text = "Sacar"
			row.main.BackgroundColor3 = COLORS.blue
			local mutation = def.mutation and Miners.MUTATIONS[def.mutation]
			row.sideLabel.Text = "Desguazar +" .. rarity.scrap * (mutation and mutation.scrap or 1)
			row.side.BackgroundColor3 = COLORS.red
		else
			row.mainLabel.Text = entry.follow and "Te acompaña" or "En la mina"
			row.main.BackgroundColor3 = entry.follow and COLORS.green or COLORS.blue
			local cost = info.upgradeCost
			row.sideLabel.Text = cost and ("Subir\n" .. cost .. " tuercas") or "Máximo"
			row.side.BackgroundColor3 = cost and questState.tuercas >= cost and COLORS.orange or COLORS.grey
		end
		row.frame.Visible = true
	end
	for i = #entries + 1, #rows do
		rows[i].frame.Visible = false
	end
	if #entries == 0 then
		summary.Text = "Aún no tienes robots: habla con la Jefa Bujía en la plaza"
	else
		summary.Text = string.format("Tuercas %s · En la mina %d / %d · Te acompañan %d de %d",
			NumberFormat(questState.tuercas), questState.used, questState.slots,
			gameState and gameState.escortCount or 0, gameState and gameState.maxEscorts or 0)
	end
end

-- Lo llama HudController con el estado del juego.
function SquadController.render(state)
	gameState = state
	render()
end

-- Los menús nuevos (HudController) se enganchan aquí: onQuest recibe cada estado de misiones
-- y onOpen sustituye al panel viejo de "Mis robots".
SquadController.onQuest = nil
SquadController.onOpen = nil
function SquadController.quest()
	return questState
end

function SquadController.start()
	local gui = Ui.make("ScreenGui", nil, { Name = "DrillverseRobots", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local corner = Ui.make("Frame", gui, { Size = UDim2.fromOffset(92, 76), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), BackgroundTransparency = 1 })
	Ui.scaled(corner)
	local _, title = Ui.button(corner, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.orange }, "robot", function()
		if SquadController.onOpen then
			SquadController.onOpen() -- el inventario nuevo, en la pestaña de robots
			return
		end
		panel.Visible = not panel.Visible
		Players.LocalPlayer:SetAttribute("OpenPanel", panel.Visible and "Robots" or nil)
	end)
	title.Text = "Mis robots"

	panel = Ui.frame(gui, {
		Size = UDim2.fromOffset(520, 420), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -122, 0.54, 0),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	panel:AddTag("PanelGrande")
	panel:SetAttribute("Lateral", true)
	panel:SetAttribute("AnimarEntrada", true)
	local function placeColumn()
		corner.Position = UDim2.new(1, -14, 0.5, if workspace.CurrentCamera.ViewportSize.Y < 500 then -50 else 0)
	end
	placeColumn()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeColumn)
	Players.LocalPlayer:GetAttributeChangedSignal("VentanaCentro"):Connect(function()
		corner.Visible = not Players.LocalPlayer:GetAttribute("VentanaCentro")
	end)
	Ui.scaled(panel)
	Ui.canvas(panel)
	local header = Ui.make("Frame", panel, { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = COLORS.orange, BorderSizePixel = 0 })
	Ui.header(header)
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
	Players.LocalPlayer:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if Players.LocalPlayer:GetAttribute("OpenPanel") == "Misiones" then
			panel.Visible = false
		end
	end)

	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(state)
		questState = state
		render()
		if SquadController.onQuest then
			SquadController.onQuest(state)
		end
	end)
	-- En la tienda de robots y en el puesto de la mina, se abre junto al panel de compra.
	remotes.OpenShop.OnClientEvent:Connect(function(key)
		local wide = workspace.CurrentCamera.ViewportSize.X > 1150 -- en móvil taparía la tienda
		panel.Visible = wide and SquadController.onOpen == nil and (key == "Miners" or key == "Mine")
	end)
end

return SquadController
