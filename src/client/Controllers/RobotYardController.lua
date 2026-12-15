-- Menú del TALLER DE ROBOTS del mundo abierto (ver world/services/RobotYardService).
-- Mismo estilo que las otras tiendas (UiKit): ventana con dos pestañas.
--   · COMPRAR: una tarjeta por talla (XS a XXL) con el robot en 3D; a la derecha su ficha con
--     el tiempo de obra, lo que gana y si trabaja en tierra o en el espacio.
--   · MIS ROBOTS: la obra en curso con su barra y tus robots con lo que están haciendo.
-- Se abre desde el mostrador del taller (remoto RobotYard.Open).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobotSizes = require(Shared.Config.RobotSizes)
local BigRobotModels = require(Shared.BigRobotModels)
local NumberFormat = require(Shared.NumberFormat)
local UiKit = require(script.Parent.UiKit)

local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)
local CARD = Vector2.new(142, 196)

local RobotYardController = {}

local STATES = {
	idle = "Esperando", walk = "Va a una veta", drill = "Picando",
	launch = "Despegando", cruise = "Volando por el espacio",
}

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h, m, s = seconds // 3600, seconds % 3600 // 60, seconds % 60
	if h > 0 then
		return string.format("%d h %02d min", h, m)
	end
	if m > 0 then
		return string.format("%d min %02d s", m, s)
	end
	return string.format("%d s", s)
end

local function view(parent: Instance, id: string, props)
	return UiKit.viewport(parent, BigRobotModels.build(id), props, math.pi)
end

function RobotYardController.start()
	local folder = ReplicatedStorage:WaitForChild("RobotYard", 60)
	if not folder then
		return -- este place no tiene taller
	end
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "TallerDeRobots"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local state: any = nil
	local offset = 0 -- reloj del servidor - reloj del cliente
	local coins = 0
	local window = UiKit.window(gui, "BigRobots", "TALLER DE ROBOTS", "robot", COLORS.orange, Vector2.new(880, 520), { "COMPRAR", "MIS ROBOTS" })

	-- Cabecera: monedas y obra en curso.
	local coinBox = UiKit.box(window.header, { Size = UDim2.fromOffset(150, 34), Position = UDim2.new(1, -206, 0, 10) }, COLORS.well, 17, true)
	local coinText = UiKit.label(coinBox, { Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4) })
	local setHeaderBar, headerBar = UiKit.bar(window.header, { Size = UDim2.fromOffset(250, 30), Position = UDim2.new(1, -470, 0, 12) }, COLORS.gold)

	------------------------------------------------------------------ COMPRAR
	local buyPage = window.pages[1]
	local grid = UiKit.grid(buyPage, { Size = UDim2.new(1, -274, 1, 0) }, CARD)
	local detail = UiKit.box(buyPage, { Size = UDim2.new(0, 262, 1, 0), Position = UDim2.new(1, -262, 0, 0) }, COLORS.row, 14)
	local stage = UiKit.box(detail, { Size = UDim2.new(1, -24, 0, 130), Position = UDim2.fromOffset(12, 12) }, COLORS.well, 12)
	local dName = UiKit.label(detail, { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 148), TextXAlignment = Enum.TextXAlignment.Left })
	local dSize = UiKit.tag(detail, { Position = UDim2.fromOffset(12, 178) }, "", COLORS.grey, true)
	local dZone = UiKit.tag(detail, { Position = UDim2.fromOffset(70, 178) }, "", COLORS.blue)
	local dText = UiKit.label(detail, { Size = UDim2.new(1, -24, 0, 40), Position = UDim2.fromOffset(12, 204), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, true)
	local dBuild = UiKit.stat(detail, { Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 248) }, "clock", "Obra")
	local dIncome = UiKit.stat(detail, { Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 282) }, "coin", "Gana")
	local dStatus = UiKit.label(detail, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.new(0, 12, 1, -86), TextColor3 = COLORS.soft }, true)
	local selected = RobotSizes.list[1].id
	local shownId: string? = nil
	local shownView: ViewportFrame? = nil
	local spin: ((number) -> ())? = nil
	local render: () -> ()

	local buyButton = UiKit.button(detail, { Size = UDim2.new(1, -24, 0, 46), Position = UDim2.new(0, 12, 1, -58) }, "COMPRAR", COLORS.green, "coin", function()
		local ok, message = folder.Request:InvokeServer("Buy", selected)
		dStatus.Text = message or ""
		dStatus.TextColor3 = if ok then COLORS.green else COLORS.cantAfford
		if ok then
			window.setTab(2)
		end
	end)

	local cards = {}
	for i, def in RobotSizes.list do
		local size = def.sizeDef
		local cell = UiKit.new("Frame", { BackgroundTransparency = 1, LayoutOrder = i }, grid)
		local card = UiKit.card(cell, { Size = UDim2.new(1, 0, 0, 156) }, function()
			selected = def.id
			dStatus.Text = ""
			render()
		end)
		card.setRarity(size.color)
		card.name.Text = def.name
		card.badge.Text = "TALLA " .. def.size
		card.badge.BackgroundColor3 = size.color
		card.badge.TextColor3 = COLORS.ink
		card.badge.Visible = true
		card.corner.Text = if size.space then "ESPACIO" else "TIERRA"
		card.corner.Visible = true
		local price = UiKit.button(cell, { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 162) }, NumberFormat(size.price), COLORS.green, "coin", function()
			selected = def.id
			render()
		end)
		cards[def.id] = { def = def, card = card, price = price, view = nil }
	end

	------------------------------------------------------------------ MIS ROBOTS
	local minePage = window.pages[2]
	local buildBox = UiKit.box(minePage, { Size = UDim2.new(1, 0, 0, 96) }, COLORS.row, 14)
	local buildStage = UiKit.box(buildBox, { Size = UDim2.fromOffset(80, 80), Position = UDim2.fromOffset(8, 8) }, COLORS.well, 12)
	local buildTitle = UiKit.label(buildBox, { Size = UDim2.new(1, -110, 0, 28), Position = UDim2.fromOffset(100, 10), TextXAlignment = Enum.TextXAlignment.Left })
	local setBuildBar = UiKit.bar(buildBox, { Size = UDim2.new(1, -112, 0, 34), Position = UDim2.fromOffset(100, 48) }, COLORS.gold)
	local buildShown: string? = nil
	local buildView: ViewportFrame? = nil
	local list = UiKit.grid(minePage, { Size = UDim2.new(1, 0, 1, -106), Position = UDim2.fromOffset(0, 106) }, Vector2.new(200, 150))
	local robotCards = {}

	local function renderMine()
		if not state then
			return
		end
		local build = state.build
		if build then
			local def = RobotSizes.byId[build.id]
			if buildShown ~= build.id then
				buildShown = build.id
				if buildView then
					buildView:Destroy()
				end
				buildView = view(buildStage, build.id, { Size = UDim2.fromScale(1, 1) })
			end
			buildTitle.Text = "En obra en tu parcela " .. tostring(state.parcel or "?") .. ": " .. (def and def.name or build.id) .. " (" .. (def and def.size or "?") .. ")"
		else
			buildShown = nil
			if buildView then
				buildView:Destroy()
				buildView = nil
			end
			buildTitle.Text = if state.parcel then "Tu parcela " .. state.parcel .. " está libre: compra un robot" else "No hay parcela libre en este servidor"
			setBuildBar(0, "")
		end
		-- Tarjetas de mis robots (se rehacen si cambia la lista).
		local seen = {}
		for i, robot in state.robots do
			seen[robot.uid] = true
			local item = robotCards[robot.uid]
			local def = RobotSizes.byId[robot.id]
			if not item and def then
				local frame = UiKit.box(list, { LayoutOrder = i }, UiKit.tint(def.sizeDef.color, 0.6), 12)
				local stageR = UiKit.box(frame, { Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(8, 8) }, COLORS.well, 10)
				view(stageR, robot.id, { Size = UDim2.fromScale(1, 1) })
				UiKit.label(frame, { Size = UDim2.new(1, -104, 0, 24), Position = UDim2.fromOffset(98, 10), Text = def.name, TextXAlignment = Enum.TextXAlignment.Left })
				UiKit.tag(frame, { Position = UDim2.fromOffset(98, 40) }, def.size, def.sizeDef.color, true)
				local job = UiKit.label(frame, { Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 98), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left }, true)
				local earned = UiKit.label(frame, { Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 122), TextXAlignment = Enum.TextXAlignment.Left }, true)
				item = { frame = frame, job = job, earned = earned, def = def }
				robotCards[robot.uid] = item
			end
			if item then
				local job = STATES[robot.state] or robot.state
				if item.def.sizeDef.space and robot.state == "drill" then
					job = "Taladrando un planeta"
				end
				item.job.Text = job
				item.earned.Text = "+" .. NumberFormat(robot.earned) .. " monedas hoy"
			end
		end
		for uid, item in robotCards do
			if not seen[uid] then
				item.frame:Destroy()
				robotCards[uid] = nil
			end
		end
	end

	render = function()
		coinText.Text = NumberFormat(coins)
		if not state then
			return
		end
		local building = state.build ~= nil
		local full = #state.robots >= state.max
		for id, item in cards do
			local size = item.def.sizeDef
			if not item.view then
				item.view = view(item.card.holder, id, { Size = UDim2.fromScale(1, 1) })
			end
			item.card.setSelected(selected == id)
			local count = 0
			for _, r in state.robots do
				if r.id == id then
					count += 1
				end
			end
			item.card.count.Text = "x" .. count
			item.card.count.Visible = count > 0
			local can = coins >= size.price
			item.price.setColor(if can then COLORS.green else COLORS.grey)
			item.price.setTextColor(if can then WHITE else COLORS.cantAfford)
		end
		local def = RobotSizes.byId[selected]
		local size = def.sizeDef
		if shownId ~= def.id then
			shownId = def.id
			if shownView then
				shownView:Destroy()
			end
			shownView, spin = view(stage, def.id, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		end
		stage.BackgroundColor3 = UiKit.tint(size.color, 0.6)
		dName.Text = def.name
		dSize.Text = "TALLA " .. def.size
		dSize.BackgroundColor3 = size.color
		dZone.Text = if size.space then "VA AL ESPACIO" else "FARMEA EN TIERRA"
		dZone.BackgroundColor3 = if size.space then COLORS.purple else COLORS.green
		dZone.Position = UDim2.fromOffset(12 + dSize.TextBounds.X + 24, 178)
		dText.Text = def.text
		dBuild.Text = clock(size.build)
		dIncome.Text = NumberFormat(size.income) .. " /s"
		if building then
			buyButton.setText("PARCELA EN OBRA")
			buyButton.setColor(COLORS.grey)
		elseif full then
			buyButton.setText("TIENES " .. state.max)
			buyButton.setColor(COLORS.grey)
		elseif coins < size.price then
			buyButton.setText(NumberFormat(size.price))
			buyButton.setColor(COLORS.grey)
		else
			buyButton.setText(NumberFormat(size.price))
			buyButton.setColor(COLORS.green)
		end
		renderMine()
	end

	-- Barras de obra: van con el reloj, sin esperar al servidor.
	local angle = 0
	RunService.RenderStepped:Connect(function(dt)
		if spin and window.frame.Visible then
			angle += dt * 0.9
			spin(angle)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local build = state and state.build
			if build then
				local now = os.time() + offset
				local p = math.clamp((now - build.start) / math.max(build.finish - build.start, 1), 0, 1)
				local text = math.floor(p * 100) .. " %  ·  " .. clock(build.finish - now)
				setBuildBar(p, text)
				setHeaderBar(p, "Obra: " .. text)
				headerBar.Visible = true
			else
				headerBar.Visible = false
			end
		end
	end)

	folder.State.OnClientEvent:Connect(function(newState)
		state = newState
		offset = newState.now - os.time()
		coins = newState.coins or coins
		render()
	end)
	folder.Open.OnClientEvent:Connect(function()
		window.open(1)
		render()
	end)
	-- Monedas al día con el estado general del juego.
	local remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	if remotes then
		remotes:WaitForChild("State").OnClientEvent:Connect(function(gameState)
			if type(gameState) == "table" and gameState.coins then
				coins = gameState.coins
				if window.frame.Visible then
					render()
				end
			end
		end)
	end
	-- Con la ventana abierta, pide el estado cada pocos segundos (lo que hace cada robot).
	task.spawn(function()
		while true do
			task.wait(3)
			if window.frame.Visible then
				task.spawn(function()
					folder.Request:InvokeServer("State")
				end)
			end
		end
	end)
	folder.Request:InvokeServer("State")
end

return RobotYardController
