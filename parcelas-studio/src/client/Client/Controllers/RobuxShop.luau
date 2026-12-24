-- Tienda de Robux: MAQUETA del primer acabado, la Broca Neón (para siempre, solo aspecto). Los demás
-- productos están retenidos en Config/Products.HELD; sus tarjetas siguen aquí por si vuelven.
-- A la derecha, el banco de pruebas: el taladro que llevas pica una roca de demostración, con el
-- aspecto o sin él, de día o de noche. Es un dibujo de esta ventana: no compra, no equipa ni guarda.
-- Nunca se abre sola: solo con su botón. El precio es el que da Roblox a cada jugador. Si un
-- producto no tiene ID no se puede comprar; en Studio sale como "PRÓXIMAMENTE".
--
--   local shop = RobuxShop.create(gui, { request = request })
--   shop.render(state)   shop.open()   shop.frame
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Products = require(Shared.Config.Products)
local Skins = require(Shared.Config.Skins)
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local Icons = require(Shared.Icons)
local UiKit = require(script.Parent.UiKit)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local COLORS = UiKit.COLORS
local SPIN_SPEED = 0.7

local RobuxShop = {}

-- Textos de cada tarjeta. skin = aspecto que se puede poner y quitar una vez comprado.
local CARDS = {
	SkinNeon = { title = "Broca Neón", text = "Tu broca brilla en azul. Se queda aunque cambies de taladro. Solo cambia el aspecto.", tag = "ASPECTO", color = Color3.fromRGB(52, 190, 255), skin = "Neon" },
	MineSlot = { title = "+1 hueco de robot", text = "Un robot más trabajando en tu mina, para siempre.", tag = "COMODIDAD", color = COLORS.green },
	Starter = { title = "Pack de inicio", text = "Robot épico Tractorón y Broca Pionera dorada. Contenido fijo, una vez por cuenta.", tag = "PACK", color = COLORS.gold, skin = "Pionera" },
}

local prices: { [string]: string } = {}
local function livePrice(item, done: () -> ())
	if prices[item.name] then
		return
	end
	prices[item.name] = "COMPRAR" -- hasta saber el precio; la ventana de Roblox siempre lo enseña
	task.spawn(function()
		local infoType = if item.kind == "pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
		local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, Products.idOf(item.name), infoType)
		if ok and info.PriceInRobux then
			prices[item.name] = info.PriceInRobux .. " R$"
			done()
		else
			prices[item.name] = nil -- se vuelve a probar la próxima vez
		end
	end)
end

local function prompt(item)
	local id = Products.idOf(item.name)
	if id == 0 then
		return
	end
	if item.kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(player, id)
	else
		MarketplaceService:PromptProductPurchase(player, id)
	end
end

-- Banco de pruebas. Devuelve show(taladro) y step(dt).
local function bench(parent: Instance, skin)
	local on, night, clock = true, false, 0
	local view, plain, painted, bit, camera = nil, {}, {}, nil, nil
	local parts, origin = {}, {}
	local function look()
		if view then
			view.BackgroundColor3 = if night then Color3.fromRGB(14, 18, 38) else Color3.fromRGB(150, 205, 245)
			view.Ambient = if night then Color3.fromRGB(58, 62, 96) else Color3.fromRGB(175, 175, 195)
			view.LightColor = if night then Color3.fromRGB(96, 110, 170) else Color3.fromRGB(255, 250, 240)
		end
		for i, part in parts do
			local from = if on then painted[i] else plain[i]
			part.Color, part.Material, part.Reflectance = from[1], from[2], from[3]
		end
	end
	local function stepBench(dt: number)
		if not view or Ui.reducedMotion() then
			return
		end
		clock += dt
		local push = math.max(math.sin(clock * 9), 0) * 0.18
		for i, part in parts do
			local cf = origin[i]
			if bit and (plain[i][1] ~= painted[i][1] or plain[i][2] ~= painted[i][2]) then -- solo gira la broca
				cf = bit * CFrame.Angles(0, 0, clock * 14) * bit:ToObjectSpace(cf)
			end
			part.CFrame = cf + Vector3.new(0, 0, -push)
		end
	end
	local function show(drill: number)
		if view then
			view:Destroy()
		end
		parts, origin, plain, painted, bit = {}, {}, {}, {}, nil
		view = UiKit.new("ViewportFrame", { Size = UDim2.new(1, -20, 1, -118), Position = UDim2.fromOffset(10, 38), BorderSizePixel = 0 }, parent)
		UiKit.new("UICorner", { CornerRadius = UDim.new(0, 12) }, view)
		local model = Models.drillDisplay(nil, drill, CFrame.new(), 1)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				table.insert(parts, d)
				table.insert(origin, d.CFrame)
				table.insert(plain, { d.Color, d.Material, d.Reflectance })
				if d.Name == "Bit" then
					bit = d.CFrame
				end
			end
		end
		Models.applySkin(model, skin)
		local front = 0
		for i, d in parts do
			table.insert(painted, { d.Color, d.Material, d.Reflectance })
			front = math.min(front, d.Position.Z - d.Size.Magnitude / 4)
		end
		model.Parent = view
		local rock = Models.rock(Fields[1].rocks[1], 1, Vector3.new(0, -2, front - 1.6), 0.9)
		rock.Parent = view
		camera = UiKit.new("Camera", { FieldOfView = 34 }, view)
		view.CurrentCamera = camera
		local center = Vector3.new(0, 0, front / 2)
		camera.CFrame = CFrame.lookAt(center + Vector3.new(12, 5, 3).Unit * (12 - front), center)
		look()
	end
	UiKit.label(parent, { Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 8), Text = "Pruébalo: solo apariencia" })
	local try, light
	try = UiKit.button(parent, { Size = UDim2.new(0.5, -15, 0, 50), Position = UDim2.new(0, 10, 1, -60) }, "Quitar prueba", COLORS.blue, nil, function()
		on = not on
		try.setText(if on then "Quitar prueba" else "Probar aspecto")
		look()
	end)
	light = UiKit.button(parent, { Size = UDim2.new(0.5, -15, 0, 50), Position = UDim2.new(0.5, 5, 1, -60) }, "Ver de noche", COLORS.purple, nil, function()
		night = not night
		light.setText(if night then "Ver de día" else "Ver de noche")
		look()
	end)
	return show, stepBench
end

function RobuxShop.create(gui: Instance, callbacks: { request: (string, any?) -> () })
	local window = UiKit.window(gui, "RobuxShop", "TIENDA", "gem", COLORS.robux, Vector2.new(820, 470), { "PARA SIEMPRE" })
	local page = window.pages[1]
	local state: any = nil
	local items = {}
	local spins = {}
	local shownDrill: number? = nil
	local render: () -> ()

	local function owned(item): boolean
		return item.kind == "pass" and state ~= nil and state.passes[item.name] == true
	end
	local function maxed(item): boolean
		return item.max ~= nil and state ~= nil and (state.bought[item.name] or 0) >= item.max
	end

	local columns = #Products.CATALOG + 1 -- la última es el banco de pruebas
	local benchBox = UiKit.box(page, { Size = UDim2.new(1 / columns, -8, 1, -34), Position = UDim2.new((columns - 1) / columns, (columns - 1) * 4, 0, 0) }, COLORS.row, 14)
	local benchShow, benchStep = bench(benchBox, Skins.byId.Neon)
	for i, item in Products.CATALOG do
		local text = CARDS[item.name]
		local box = UiKit.box(page, { Size = UDim2.new(1 / columns, -8, 1, -34), Position = UDim2.new((i - 1) / columns, (i - 1) * 4, 0, 0) }, COLORS.row, 14)
		local stage = UiKit.box(box, { Size = UDim2.new(1, -20, 0, 124), Position = UDim2.fromOffset(10, 10) }, UiKit.tint(text.color, 0.45), 12)
		UiKit.tag(box, { Position = UDim2.fromOffset(16, 16), ZIndex = 4 }, text.tag, text.color, true)
		UiKit.label(box, { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 140), Text = text.title })
		local description = UiKit.label(box, { Size = UDim2.new(1, -24, 0, 62), Position = UDim2.fromOffset(12, 168), Text = text.text, TextColor3 = COLORS.soft, TextWrapped = true }, true)
		UiKit.new("UITextSizeConstraint", { MaxTextSize = 16 }, description)
		local note = UiKit.label(box, { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.new(0, 12, 1, -82), TextColor3 = COLORS.soft }, true)
		-- Botón de 50 de alto (antes 44): se acierta mejor con el dedo cuando la ventana se encoge.
		local button = UiKit.button(box, { Size = UDim2.new(1, -24, 0, 50), Position = UDim2.new(0, 12, 1, -60) }, "", COLORS.robux, nil, function()
			if owned(item) then
				if text.skin then
					callbacks.request("SetSkin", if state.skin == text.skin then "" else text.skin)
				end
			elseif not maxed(item) then
				prompt(item)
			end
		end)
		items[item.name] = { item = item, text = text, stage = stage, note = note, button = button }
	end
	UiKit.label(page, { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 1, -22), Text = "Todo es opcional y sin azar. Roblox te enseña el precio final antes de confirmar.", TextColor3 = COLORS.soft }, true)

	if items.MineSlot then
		UiKit.label(items.MineSlot.stage, { Size = UDim2.new(0.5, 0, 0.5, 0), Position = UDim2.fromScale(0.46, 0.25), Text = "+1" })
		Icons.new(items.MineSlot.stage, "robot", { Size = UDim2.fromOffset(86, 86), Position = UDim2.fromScale(0.32, 0.54), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2 })
	end
	if items.Starter then
		local _, spinRobot = UiKit.viewport(items.Starter.stage, Models.miner(Products.STARTER.robot), { Size = UDim2.fromScale(0.5, 1), ZIndex = 2 }, math.pi)
		spins.robot = spinRobot
	end

	-- Vista previa fiel: el taladro que llevas ahora con cada aspecto.
	local function previews()
		if shownDrill == state.drill then
			return
		end
		shownDrill = state.drill
		benchShow(state.drill)
		for name, area in { SkinNeon = { 0, 1 }, Starter = { 0.5, 0.5 } } do
			local entry = items[name]
			if not entry then
				continue
			end
			if entry.view then
				entry.view:Destroy()
			end
			local model = Models.drillDisplay(nil, state.drill, CFrame.new(), 1)
			Models.applySkin(model, Skins.byId[entry.text.skin])
			entry.view, spins[name] = UiKit.viewport(entry.stage, model, { Size = UDim2.fromScale(area[2], 1), Position = UDim2.fromScale(area[1], 0), ZIndex = 2 }, math.pi * 0.75)
		end
	end

	render = function()
		if not state or not window.frame.Visible then
			return
		end
		previews()
		for name, entry in items do
			local item, text, button = entry.item, entry.text, entry.button
			entry.note.Text = if item.max then string.format("Tienes %d de %d", state.bought[name] or 0, item.max) else ""
			if owned(item) then
				local on = state.skin == text.skin
				entry.note.Text = "Ya es tuyo"
				button.setText(if on then "QUITAR ASPECTO" else "PONER ASPECTO")
				button.setColor(if on then COLORS.grey else COLORS.blue)
			elseif maxed(item) then
				button.setText("MÁXIMO")
				button.setColor(COLORS.grey)
			elseif Products.onSale(name) then
				livePrice(item, render)
				button.setText(prices[name] or "COMPRAR")
				button.setColor(COLORS.robux)
			else
				button.setText("PRÓXIMAMENTE")
				button.setColor(COLORS.grey)
				if RunService:IsStudio() then
					entry.note.Text = string.format("Solo Studio · precio de prueba %d R$", item.testPrice)
				end
			end
		end
	end
	window.onTab = render

	local angle = 0
	RunService.RenderStepped:Connect(function(dt)
		if window.frame.Visible then
			angle += dt * SPIN_SPEED
			benchStep(dt)
			for _, spin in spins do
				spin(angle)
			end
		end
	end)

	return {
		frame = window.frame,
		open = window.open,
		render = function(newState)
			state = newState
			render()
		end,
	}
end

return RobuxShop
