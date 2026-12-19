-- Tienda de Robux (ola 1). Tres tarjetas, todas para siempre y sin azar:
--   Broca Neón (aspecto) · hueco de robot (hasta 4) · pack de inicio (Tractorón + Broca Pionera).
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
local Models = require(Shared.Models)
local Icons = require(Shared.Icons)
local UiKit = require(script.Parent.UiKit)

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

	for i, item in Products.CATALOG do
		local text = CARDS[item.name]
		local box = UiKit.box(page, { Size = UDim2.new(1 / 3, -8, 1, -34), Position = UDim2.new((i - 1) / 3, (i - 1) * 4, 0, 0) }, COLORS.row, 14)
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

	UiKit.label(items.MineSlot.stage, { Size = UDim2.new(0.5, 0, 0.5, 0), Position = UDim2.fromScale(0.46, 0.25), Text = "+1" })
	Icons.new(items.MineSlot.stage, "robot", { Size = UDim2.fromOffset(86, 86), Position = UDim2.fromScale(0.32, 0.54), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2 })
	local _, spinRobot = UiKit.viewport(items.Starter.stage, Models.miner(Products.STARTER.robot), { Size = UDim2.fromScale(0.5, 1), ZIndex = 2 }, math.pi)
	spins.robot = spinRobot

	-- Vista previa fiel: el taladro que llevas ahora con cada aspecto.
	local function previews()
		if shownDrill == state.drill then
			return
		end
		shownDrill = state.drill
		for name, area in { SkinNeon = { 0, 1 }, Starter = { 0.5, 0.5 } } do
			local entry = items[name]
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
