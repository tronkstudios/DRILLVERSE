-- Tienda de robots con el estilo nuevo (UiKit). Dos pestañas:
--   · COMPRAR: una tarjeta por robot a la venta, con el robot en 3D, su rareza, cuántos tienes
--     y el precio. Los de zonas que aún no has abierto salen con candado.
--   · MIS ROBOTS: todos tus robots (los que te siguen, los de la mina y los del almacén), con
--     su nivel. Al tocar uno, a la derecha salen sus datos y los botones: que te siga o se
--     quede en la mina, mejorar con tuercas, y sacar o desguazar los del almacén.
-- Sustituye al panel "Robots mineros" de HudController y al panel "Mis robots" de SquadController.
--
--   local shop = RobotShop.create(gui, { request = request, buyProduct = buyProduct })
--   shop.render(state)            -- con cada estado del juego (remote State)
--   shop.renderQuest(questState)  -- con cada estado de misiones (remote QuestState)
--   shop.open(1 o 2)              -- abre la ventana en esa pestaña
--
-- Rendimiento: cerrada, la tienda solo guarda el estado (ni cabecera ni giro por fotograma) y se
-- repinta al abrir. Abierta, cada tarjeta y cada ficha recuerdan una firma de lo que muestran y
-- solo se reescriben si cambia. Las tarjetas de MIS ROBOTS van por robot y situación, no por
-- posición: si entra uno delante, los demás no rehacen su robot 3D.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Miners = require(Shared.Config.Miners)
local Products = require(Shared.Config.Products)
local Models = require(Shared.Models)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local UiKit = require(script.Parent.UiKit)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)

local RobotShop = {}

local CARD = Vector2.new(142, 196) -- tarjeta (156 de alto) y su botón de precio debajo
local SPIN_SPEED = 0.9 -- rad/s del robot de la ficha de detalle

local function roleText(def): string
	local role = Miners.ROLES[def.role]
	local text = role.text
	if role.bonus then
		text = string.format(text, role.bonus[def.rarity])
	end
	return text
end

-- Robot en 3D dentro de un marco, mirando a la cámara.
local function robotView(parent: Instance, minerId: string, props: { [string]: any })
	return UiKit.viewport(parent, Models.miner(minerId), props, math.pi)
end

function RobotShop.create(gui: Instance, callbacks: { request: (string, any?) -> (), buyProduct: (string) -> () })
	local window = UiKit.window(gui, "Miners", "TIENDA DE ROBOTS", "robot", COLORS.blue, Vector2.new(880, 520), { "COMPRAR", "MIS ROBOTS" })
	local state: any = nil
	local quest: any = nil

	-- Firma de lo último pintado en cada parte: si no cambia, no se escribe nada.
	local painted: { [string]: string } = {}
	local function changed(slot: string, signature: string): boolean
		if painted[slot] == signature then
			return false
		end
		painted[slot] = signature
		return true
	end

	-- Monedas, tuercas y huecos en la cabecera.
	local slots = UiKit.label(window.header, { Size = UDim2.fromOffset(150, 26), Position = UDim2.new(1, -470, 0, 14), TextXAlignment = Enum.TextXAlignment.Right })
	local function pill(x: number, icon: string): TextLabel
		local box = UiKit.box(window.header, { Size = UDim2.fromOffset(118, 34), Position = UDim2.new(1, x, 0, 10) }, COLORS.well, 17, true)
		Icons.new(box, icon, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(-10, -3), ZIndex = 3 })
		return UiKit.label(box, { Size = UDim2.new(1, -40, 1, -8), Position = UDim2.fromOffset(34, 4), TextXAlignment = Enum.TextXAlignment.Left })
	end
	local coins = pill(-306, "coin")
	local nuts = pill(-178, "nut")

	------------------------------------------------------------------ FICHA DE DETALLE
	-- Cada pestaña tiene la suya, con la misma forma.
	local function detail(page: Frame)
		local box = UiKit.box(page, { Size = UDim2.new(0, 262, 1, 0), Position = UDim2.new(1, -262, 0, 0) }, COLORS.row, 14)
		local stage = UiKit.box(box, { Size = UDim2.new(1, -24, 0, 136), Position = UDim2.fromOffset(12, 12) }, COLORS.well, 12)
		local d = {
			box = box, stage = stage, view = nil :: ViewportFrame?, spin = nil :: ((number) -> ())?, shown = nil :: string?,
			name = UiKit.label(box, { Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(12, 154), TextXAlignment = Enum.TextXAlignment.Left }),
			rarity = UiKit.tag(box, { Position = UDim2.fromOffset(12, 186) }, "", COLORS.grey, true),
			role = UiKit.tag(box, { Position = UDim2.fromOffset(112, 186) }, "", WHITE, true),
			text = UiKit.label(box, { Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 212), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, true),
			stat1 = UiKit.stat(box, { Size = UDim2.new(1, -24, 0, 32), Position = UDim2.fromOffset(12, 250) }, "power", "Potencia"),
			stat2 = nil :: TextLabel?,
		}
		box.Visible = false
		return d
	end
	local function showRobot(d, def)
		local rarity = Miners.RARITY[def.rarity]
		d.box.Visible = true
		d.name.Text = def.name
		d.rarity.Text = string.upper(rarity.name)
		d.rarity.BackgroundColor3 = rarity.color
		d.role.Text = string.upper(Miners.ROLES[def.role].name)
		d.role.Position = UDim2.fromOffset(12 + d.rarity.TextBounds.X + 16 + 8, 186)
		d.text.Text = roleText(def)
		d.stage.BackgroundColor3 = UiKit.tint(rarity.color, 0.6)
		if d.shown ~= def.id then
			d.shown = def.id
			if d.view then
				d.view:Destroy()
			end
			d.view, d.spin = robotView(d.stage, def.id, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		end
	end

	------------------------------------------------------------------ PESTAÑA COMPRAR
	local buyPage = window.pages[1]
	local buyGrid = UiKit.grid(buyPage, { Size = UDim2.new(1, -274, 1, 0) }, CARD)
	local buyDetail = detail(buyPage)
	buyDetail.stat2 = UiKit.stat(buyDetail.box, { Size = UDim2.new(1, -24, 0, 32), Position = UDim2.fromOffset(12, 286) }, "clock", "Golpea cada")
	local selectedBuy: string? = nil
	local buyCards: { [string]: any } = {}
	local renderBuy: () -> ()

	local function buy(def)
		if def.currency == "robux" then
			callbacks.buyProduct(def.id)
		else
			callbacks.request("BuyMiner", def.id)
		end
	end
	local buyButton = UiKit.button(buyDetail.box, { Size = UDim2.new(1, -24, 0, 46), Position = UDim2.new(0, 12, 1, -58) }, "COMPRAR", COLORS.green, "coin", function()
		local def = selectedBuy and Miners.byId[selectedBuy]
		if def then
			buy(def)
		end
	end)

	for i, def in Miners.list do
		-- Los de Robux solo salen si están a la venta (ID puesto en Config/Products).
		if def.currency ~= "quest" and (def.currency ~= "robux" or Products.onSale(def.id)) then
			local cell = UiKit.new("Frame", { BackgroundTransparency = 1, LayoutOrder = if def.currency == "robux" then 0 else i }, buyGrid)
			local card = UiKit.card(cell, { Size = UDim2.new(1, 0, 0, 156) }, function()
				selectedBuy = def.id
				renderBuy()
			end)
			local rarity = Miners.RARITY[def.rarity]
			card.setRarity(if def.currency == "robux" then COLORS.gold else rarity.color)
			card.name.Text = def.name
			card.badge.Text = if def.currency == "robux" then "ESPECIAL" else rarity.name
			card.badge.BackgroundColor3 = if def.currency == "robux" then COLORS.gold else rarity.color
			card.badge.TextColor3 = COLORS.ink
			card.badge.Visible = true
			local price = UiKit.button(cell, { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 162) }, "", COLORS.green, if def.currency == "robux" then "gem" else "coin", function()
				selectedBuy = def.id
				renderBuy()
				buy(def)
			end)
			buyCards[def.id] = { def = def, cell = cell, card = card, price = price, view = nil }
		end
	end

	renderBuy = function()
		if not state then
			return
		end
		local free = state.minerCount < state.minerSlots
		-- Primero se decide cuál va elegido, para pintar cada tarjeta una sola vez.
		if not selectedBuy then
			for _, def in Miners.list do
				if buyCards[def.id] and state.miners[def.id].forSale then
					selectedBuy = def.id
					break
				end
			end
		end
		for id, item in buyCards do
			local def, info = item.def, state.miners[id]
			local robux = def.currency == "robux"
			local locked = not robux and not info.forSale
			-- El modelo 3D se crea la primera vez que hace falta.
			if not item.view then
				item.view = robotView(item.card.holder, id, { Size = UDim2.fromScale(1, 1) })
			end
			local afford = state.coins >= info.price
			local signature = table.concat({ tostring(locked), tostring(selectedBuy == id), info.count, info.price, tostring(afford), tostring(free) }, "|")
			if item.signature ~= signature then
				item.signature = signature
				item.card.setLocked(locked)
				item.card.setSelected(selectedBuy == id)
				item.card.count.Text = "x" .. info.count
				item.card.count.Visible = info.count > 0
				item.card.badge.Visible = not locked
				if robux then
					item.price.setText("Robux")
					item.price.setColor(COLORS.robux)
				elseif locked then
					item.price.setText("Abre la zona " .. def.zone)
					item.price.setColor(COLORS.grey)
					item.price.setTextColor(WHITE)
				else
					item.price.setText(NumberFormat(info.price))
					item.price.setColor(if afford and free then COLORS.green else COLORS.grey)
					item.price.setTextColor(if afford then WHITE else COLORS.cantAfford)
				end
			end
		end
		local def = selectedBuy and Miners.byId[selectedBuy]
		local info = def and state.miners[def.id]
		if def and changed("buyDetail", table.concat({ def.id, info.power, info.price, tostring(info.forSale), tostring(free), tostring(state.coins >= info.price) }, "|")) then
			showRobot(buyDetail, def)
			buyDetail.stat1.Text = NumberFormat(info.power, true)
			if buyDetail.stat2 then
				buyDetail.stat2.Text = string.format("%.1f s", def.interval)
			end
			if def.currency == "robux" then
				buyButton.setText("COMPRAR")
				buyButton.setColor(COLORS.robux)
			elseif not info.forSale then
				buyButton.setText("ZONA " .. def.zone)
				buyButton.setColor(COLORS.grey)
			elseif not free then
				buyButton.setText("SIN HUECOS")
				buyButton.setColor(COLORS.grey)
			else
				buyButton.setText(NumberFormat(info.price))
				buyButton.setColor(if state.coins >= info.price then COLORS.green else COLORS.grey)
			end
		end
	end

	------------------------------------------------------------------ PESTAÑA MIS ROBOTS
	local ownPage = window.pages[2]
	local ownGrid = UiKit.grid(ownPage, { Size = UDim2.new(1, -274, 1, 0) }, Vector2.new(142, 156))
	local ownDetail = detail(ownPage)
	ownDetail.stat2 = UiKit.stat(ownDetail.box, { Size = UDim2.new(1, -24, 0, 32), Position = UDim2.fromOffset(12, 286) }, "up", "Nivel")
	local empty = UiKit.label(ownPage, { Size = UDim2.new(1, -40, 0, 60), Position = UDim2.fromOffset(20, 120), Text = "Aún no tienes robots. Cómpralos en la pestaña COMPRAR o gánalos en las misiones.", TextWrapped = true, TextColor3 = COLORS.soft, Visible = false }, true)
	local ownCards: { [string]: any } = {} -- una por robot y situación ("Minibot/follow"), reutilizada
	local selectedOwn: { id: string, kind: string }? = nil
	local renderOwn: () -> ()

	local function robots(action: string, id: string)
		task.spawn(function()
			remotes.Robots:InvokeServer(action, id)
		end)
	end
	local mainButton = UiKit.button(ownDetail.box, { Size = UDim2.new(1, -24, 0, 40), Position = UDim2.new(0, 12, 1, -98) }, "", COLORS.green, nil, function()
		local sel = selectedOwn
		if not sel then
			return
		end
		if sel.kind == "stored" then
			robots("Deploy", sel.id)
		else
			callbacks.request("SetFollower", { id = sel.id, follow = sel.kind ~= "follow" })
		end
	end)
	local sideButton = UiKit.button(ownDetail.box, { Size = UDim2.new(1, -24, 0, 40), Position = UDim2.new(0, 12, 1, -52) }, "", COLORS.orange, "nut", function()
		local sel = selectedOwn
		if sel then
			robots(if sel.kind == "stored" then "Scrap" else "Upgrade", sel.id)
		end
	end)

	local KIND_ORDER = { follow = 0, mine = 1, stored = 2 }
	local KIND_BADGE = { follow = { "TE SIGUE", COLORS.green }, mine = { "EN LA MINA", COLORS.blue }, stored = { "ALMACÉN", COLORS.grey } }

	renderOwn = function()
		if not quest then
			return
		end
		-- Un grupo por robot y situación: los que te siguen, los de la mina y los del almacén.
		local groups = {}
		for _, def in Miners.list do
			local info = quest.robots[def.id]
			if info then
				local counts = { follow = info.followers, mine = info.active - info.followers, stored = info.stored }
				for kind, count in counts do
					if count > 0 then
						table.insert(groups, { def = def, info = info, kind = kind, count = count })
					end
				end
			end
		end
		table.sort(groups, function(a, b)
			if a.kind ~= b.kind then
				return KIND_ORDER[a.kind] < KIND_ORDER[b.kind]
			end
			local ra, rb = Miners.RARITY[a.def.rarity].order, Miners.RARITY[b.def.rarity].order
			if ra ~= rb then
				return ra > rb
			end
			return a.def.order < b.def.order
		end)
		-- Primero se decide cuál va elegido, para pintar cada tarjeta una sola vez.
		local found = false
		for _, group in groups do
			found = found or (selectedOwn ~= nil and selectedOwn.id == group.def.id and selectedOwn.kind == group.kind)
		end
		if not found then
			selectedOwn = if groups[1] then { id = groups[1].def.id, kind = groups[1].kind } else nil
		end
		local used: { [string]: boolean } = {}
		for i, group in groups do
			local def, rarity = group.def, Miners.RARITY[group.def.rarity]
			local key = def.id .. "/" .. group.kind
			local item = ownCards[key]
			if not item then
				-- El robot 3D se crea una vez por tarjeta y no se rehace al cambiar el orden.
				item = {}
				item.card = UiKit.card(ownGrid, { LayoutOrder = i }, function()
					selectedOwn = { id = def.id, kind = group.kind }
					renderOwn()
				end)
				item.view = robotView(item.card.holder, def.id, { Size = UDim2.fromScale(1, 1) })
				ownCards[key] = item
			end
			used[key] = true
			-- Si solo cambia de puesto, basta con mover la tarjeta.
			if item.order ~= i then
				item.order = i
				item.card.frame.LayoutOrder = i
			end
			if not item.visible then
				item.visible = true
				item.card.frame.Visible = true
			end
			local selected = selectedOwn ~= nil and selectedOwn.id == def.id and selectedOwn.kind == group.kind
			local signature = string.format("%s|%d|%d", tostring(selected), group.info.level, group.count)
			if item.signature ~= signature then
				item.signature = signature
				item.card.setRarity(rarity.color)
				item.card.setSelected(selected)
				item.card.name.Text = string.format("%s  Nv. %d", def.name, group.info.level)
				item.card.badge.Text = KIND_BADGE[group.kind][1]
				item.card.badge.BackgroundColor3 = KIND_BADGE[group.kind][2]
				item.card.badge.Visible = true
				item.card.count.Text = "x" .. group.count
				item.card.count.Visible = group.count > 1
			end
		end
		for key, item in ownCards do
			if not used[key] and item.visible then
				item.visible = false
				item.card.frame.Visible = false
			end
		end
		if changed("ownEmpty", tostring(#groups == 0)) then
			empty.Visible = #groups == 0
		end
		local sel = selectedOwn
		local info = sel and quest.robots[sel.id]
		local signature = if sel and info
			then table.concat({ sel.id, sel.kind, info.level, info.power, tostring(info.upgradeCost), tostring(info.upgradeCost ~= nil and quest.tuercas >= info.upgradeCost) }, "|")
			else "-"
		if not changed("ownDetail", signature) then
			return
		end
		ownDetail.box.Visible = sel ~= nil
		if sel then
			local def = Miners.byId[sel.id]
			local rarity = Miners.RARITY[def.rarity]
			showRobot(ownDetail, def)
			ownDetail.stat1.Text = NumberFormat(info.power, true)
			if ownDetail.stat2 then
				ownDetail.stat2.Text = string.format("%d / %d", info.level, Miners.MAX_LEVEL)
			end
			if sel.kind == "stored" then
				mainButton.setText("SACAR A LA MINA")
				mainButton.setColor(COLORS.blue)
				sideButton.setText("DESGUAZAR  +" .. rarity.scrap)
				sideButton.setColor(COLORS.red)
			else
				mainButton.setText(if sel.kind == "follow" then "DEJAR EN LA MINA" else "QUE ME SIGA")
				mainButton.setColor(if sel.kind == "follow" then COLORS.red else COLORS.green)
				local cost = info.upgradeCost
				sideButton.setText(if cost then "MEJORAR  " .. NumberFormat(cost) else "NIVEL MÁXIMO")
				sideButton.setColor(if cost and quest.tuercas >= cost then COLORS.orange else COLORS.grey)
			end
		end
	end

	------------------------------------------------------------------ COMÚN
	-- Solo con la ventana abierta; al abrirla se pinta con lo último (ver onTab).
	local function renderHeader()
		if not window.frame.Visible then
			return
		end
		if state and changed("header", string.format("%s|%d|%d", tostring(state.coins), state.minerCount, state.minerSlots)) then
			coins.Text = NumberFormat(state.coins)
			slots.Text = string.format("Huecos %d / %d", state.minerCount, state.minerSlots)
		end
		if quest and changed("nuts", tostring(quest.tuercas)) then
			nuts.Text = NumberFormat(quest.tuercas)
		end
	end

	-- La ventana llama a onTab al abrirse y al cambiar de pestaña: ahí se repinta lo que se ve.
	window.onTab = function(index: number)
		renderHeader()
		if index == 1 then
			renderBuy()
		else
			renderOwn()
		end
	end

	-- El robot de la ficha gira despacio mientras la ventana está abierta. Solo se escucha
	-- PreRender (sustituto de RenderStepped, ver documentación de RunService) con la ventana a la
	-- vista: cerrada no cuesta nada por fotograma.
	local angle = 0
	local spinning: RBXScriptConnection? = nil
	local function step(dt: number)
		angle += dt * SPIN_SPEED
		local d = if window.tab == 1 then buyDetail else ownDetail
		if d.spin then
			d.spin(angle)
		end
	end
	local function syncSpin()
		if window.frame.Visible and not spinning then
			spinning = RunService.PreRender:Connect(step)
		elseif not window.frame.Visible and spinning then
			spinning:Disconnect()
			spinning = nil
		end
	end
	window.frame:GetPropertyChangedSignal("Visible"):Connect(syncSpin)
	syncSpin()

	return {
		frame = window.frame,
		open = window.open,
		render = function(newState)
			state = newState
			renderHeader()
			if window.frame.Visible and window.tab == 1 then
				renderBuy()
			end
		end,
		renderQuest = function(newQuest)
			quest = newQuest
			renderHeader()
			if window.frame.Visible and window.tab == 2 then
				renderOwn()
			end
		end,
	}
end

return RobotShop
