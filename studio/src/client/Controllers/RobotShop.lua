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
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)

local RobotShop = {}

-- Medidas pensadas para móvil en horizontal (19-12-2026): la ventana mide 880 x 430 y UiKit la
-- ajusta para que quepa entera; caben 4 columnas de tarjetas y la ficha de la derecha no se
-- solapa (antes los botones de MIS ROBOTS pisaban la fila «Nivel»).
local SIZE = Vector2.new(880, 430)
local CARD = Vector2.new(132, 182) -- tarjeta (132 de alto) y su botón de precio (44) debajo
local CARD_HEIGHT = 132
local PRICE_HEIGHT = 44 -- el botón más pequeño de la versión grande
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
	local window = UiKit.window(gui, "Miners", "TIENDA DE ROBOTS", "robot", COLORS.blue, SIZE, { "COMPRAR", "MIS ROBOTS" })
	window.ownCompact = true -- trae su versión compacta (abajo): sin el desplazamiento genérico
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
	-- Huecos entre el título (acaba en 436) y la píldora de monedas (empieza en 574).
	local slots = UiKit.label(window.header, { Size = UDim2.fromOffset(124, 26), Position = UDim2.new(1, -432, 0, 14), TextXAlignment = Enum.TextXAlignment.Right })
	local function pill(x: number, icon: string): TextLabel
		local box = UiKit.box(window.header, { Size = UDim2.fromOffset(118, 34), Position = UDim2.new(1, x, 0, 10) }, COLORS.well, 17, true)
		Icons.new(box, icon, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(-10, -3), ZIndex = 3 })
		return UiKit.label(box, { Size = UDim2.new(1, -40, 1, -8), Position = UDim2.fromOffset(34, 4), TextXAlignment = Enum.TextXAlignment.Left })
	end
	local coins = pill(-306, "coin")
	local nuts = pill(-178, "nut")

	------------------------------------------------------------------ FICHA DE DETALLE
	-- Cada pestaña tiene la suya, con la misma forma. Alto útil: 306 (430 - cabecera y pestañas).
	--   escenario 10-84 · nombre 88-112 · etiquetas 116-138 · texto 141-171 · datos 174-204
	--   y debajo los botones, pegados al borde inferior.
	local function detail(page: Frame, icon1: string, icon2: string)
		local box = UiKit.box(page, { Size = UDim2.new(0, 262, 1, 0), Position = UDim2.new(1, -262, 0, 0) }, COLORS.row, 14)
		local stage = UiKit.box(box, { Size = UDim2.new(1, -24, 0, 74), Position = UDim2.fromOffset(12, 10) }, COLORS.well, 12)
		local d = {
			box = box, stage = stage, view = nil :: ViewportFrame?, spin = nil :: ((number) -> ())?, shown = nil :: string?,
			name = UiKit.label(box, { Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 88), TextXAlignment = Enum.TextXAlignment.Left }),
			rarity = UiKit.tag(box, { Position = UDim2.fromOffset(12, 116) }, "", COLORS.grey, true),
			role = UiKit.tag(box, { Position = UDim2.fromOffset(112, 116) }, "", WHITE, true),
			text = UiKit.label(box, { Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 141), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, true),
			stat1 = UiKit.value(box, { Size = UDim2.new(0.5, -16, 0, 30), Position = UDim2.fromOffset(12, 174) }, icon1),
			stat2 = UiKit.value(box, { Size = UDim2.new(0.5, -16, 0, 30), Position = UDim2.new(0.5, 4, 0, 174) }, icon2),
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
		d.role.Position = UDim2.fromOffset(12 + d.rarity.TextBounds.X + 16 + 8, 116)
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
	local buyDetail = detail(buyPage, "power", "clock")
	-- Qué pasa si lo compras ahora (o qué falta), dicho con palabras encima del botón.
	local buyHint = UiKit.label(buyDetail.box, { Size = UDim2.new(1, -24, 0, 20), Position = UDim2.new(0, 12, 1, -84), TextColor3 = COLORS.soft }, true)
	local selectedBuy: string? = nil
	local buyCards: { [string]: any } = {}
	local renderBuy: () -> ()

	-- Lo que impide comprarlo ahora, o nil si se puede. El servidor vuelve a comprobarlo todo.
	local function blocker(def): string?
		if def.currency == "robux" or not state then
			return nil
		end
		local info = state.miners[def.id]
		if not info.forSale then
			return "Abre la zona " .. def.zone .. " para comprarlo"
		elseif state.minerCount >= state.minerSlots then
			return "No te quedan huecos para robots"
		elseif state.coins < info.price then
			local n = info.price - state.coins
			return "Te faltan " .. NumberFormat(n) .. (if n == 1 then " moneda" else " monedas")
		end
		return nil
	end
	local buyButton: UiKit.Button
	local function buy(def, pressed: UiKit.Button?)
		if def.currency == "robux" then
			callbacks.buyProduct(def.id)
		elseif blocker(def) then
			-- No llega: tiembla el botón que se tocó y el de la ficha, que dice por qué.
			if pressed then
				pressed.shake()
			end
			if pressed ~= buyButton then
				buyButton.shake()
			end
		else
			callbacks.request("BuyMiner", def.id)
		end
	end
	buyButton = UiKit.button(buyDetail.box, { Size = UDim2.new(1, -24, 0, 52), Position = UDim2.new(0, 12, 1, -60) }, "COMPRAR", COLORS.green, "coin", function()
		local def = selectedBuy and Miners.byId[selectedBuy]
		if def then
			buy(def, buyButton)
		end
	end)

	for i, def in Miners.list do
		-- Los de Robux solo salen si están a la venta (ID puesto en Config/Products).
		if def.currency ~= "quest" and (def.currency ~= "robux" or Products.onSale(def.id)) then
			local cell = UiKit.new("Frame", { BackgroundTransparency = 1, LayoutOrder = if def.currency == "robux" then 0 else i }, buyGrid)
			local card = UiKit.card(cell, { Size = UDim2.new(1, 0, 0, CARD_HEIGHT) }, function()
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
			local price: UiKit.Button
			price = UiKit.button(cell, { Size = UDim2.new(1, 0, 0, PRICE_HEIGHT), Position = UDim2.fromOffset(0, CARD_HEIGHT + 6) }, "", COLORS.green, if def.currency == "robux" then "gem" else "coin", function()
				selectedBuy = def.id
				renderBuy()
				buy(def, price)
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
			local signature = table.concat({ tostring(locked), tostring(selectedBuy == id), info.count, info.price, tostring(afford), tostring(free), if afford then "" else tostring(state.coins) }, "|")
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
					-- Verde = lo puedes comprar ya. Gris = te falta algo (la ficha dice qué).
					item.price.setText(if afford then NumberFormat(info.price) else "Faltan " .. NumberFormat(info.price - state.coins))
					item.price.setColor(if afford and free then COLORS.green else COLORS.grey)
					item.price.setTextColor(if afford then WHITE else COLORS.cantAfford)
				end
			end
		end
		local def = selectedBuy and Miners.byId[selectedBuy]
		local info = def and state.miners[def.id]
		local short = def and def.currency ~= "robux" and state.coins < info.price
		if def and changed("buyDetail", table.concat({ def.id, info.power, info.price, tostring(info.forSale), tostring(free), tostring(state.coins >= info.price), if short then tostring(state.coins) else "" }, "|")) then
			showRobot(buyDetail, def)
			buyDetail.stat1.Text = NumberFormat(info.power, true)
			buyDetail.stat2.Text = string.format("cada %.1f s", def.interval)
			local why = blocker(def)
			buyHint.Text = why or (if def.currency == "robux" then "Se paga con Robux" else "¡Puedes comprarlo!")
			buyHint.TextColor3 = if why then COLORS.cantAfford else COLORS.green
			if def.currency == "robux" then
				buyButton.setText("COMPRAR")
				buyButton.setColor(COLORS.robux)
			elseif not info.forSale then
				buyButton.setText("ZONA " .. def.zone)
				buyButton.setColor(COLORS.grey)
			elseif not free then
				buyButton.setText("SIN HUECOS")
				buyButton.setColor(COLORS.grey)
			elseif state.coins < info.price then
				buyButton.setText("Faltan " .. NumberFormat(info.price - state.coins))
				buyButton.setColor(COLORS.grey)
			else
				buyButton.setText("COMPRAR " .. NumberFormat(info.price))
				buyButton.setColor(COLORS.green)
			end
		end
	end

	------------------------------------------------------------------ PESTAÑA MIS ROBOTS
	local ownPage = window.pages[2]
	local ownGrid = UiKit.grid(ownPage, { Size = UDim2.new(1, -274, 1, 0) }, Vector2.new(CARD.X, 150))
	local ownDetail = detail(ownPage, "power", "up")
	local empty = UiKit.label(ownPage, { Size = UDim2.new(1, -40, 0, 60), Position = UDim2.fromOffset(20, 120), Text = "Aún no tienes robots. Cómpralos en la pestaña COMPRAR o gánalos en las misiones.", TextWrapped = true, TextColor3 = COLORS.soft, Visible = false }, true)
	local ownCards: { [string]: any } = {} -- una por robot y situación ("Minibot/follow"), reutilizada
	local selectedOwn: { id: string, kind: string }? = nil
	local renderOwn: (boolean?) -> ()

	local function robots(action: string, id: string)
		task.spawn(function()
			remotes.Robots:InvokeServer(action, id)
		end)
	end
	-- Acciones de la ficha (las usan la versión grande y la compacta).
	local function mainAction()
		local sel = selectedOwn
		if not sel then
			return
		end
		if sel.kind == "stored" then
			robots("Deploy", sel.id)
		else
			callbacks.request("SetFollower", { id = sel.id, follow = sel.kind ~= "follow" })
		end
	end
	local function sideAction(pressed: UiKit.Button)
		local sel = selectedOwn
		if not sel then
			return
		end
		if sel.kind ~= "stored" then
			-- Mejorar: si no hay tuercas o ya está al máximo, tiembla en vez de pedirlo.
			local info = quest and quest.robots[sel.id]
			if not info or not info.upgradeCost or quest.tuercas < info.upgradeCost then
				pressed.shake()
				return
			end
		end
		robots(if sel.kind == "stored" then "Scrap" else "Upgrade", sel.id)
	end
	local mainButton = UiKit.button(ownDetail.box, { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.new(0, 12, 1, -98) }, "", COLORS.green, nil, mainAction)
	local sideButton: UiKit.Button
	sideButton = UiKit.button(ownDetail.box, { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.new(0, 12, 1, -50) }, "", COLORS.orange, "nut", function()
		sideAction(sideButton)
	end)

	local KIND_ORDER = { follow = 0, mine = 1, stored = 2 }
	local KIND_BADGE = { follow = { "TE SIGUE", COLORS.green }, mine = { "EN LA MINA", COLORS.blue }, stored = { "ALMACÉN", COLORS.grey } }

	-- Un grupo por robot y situación: los que te siguen, los de la mina y los del almacén.
	local function ownGroups()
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
		return groups
	end

	-- skipGrid: solo elegido y ficha (la compacta no usa la cuadrícula con robots 3D).
	renderOwn = function(skipGrid: boolean?)
		if not quest then
			return
		end
		local groups = ownGroups()
		-- Primero se decide cuál va elegido, para pintar cada tarjeta una sola vez.
		local found = false
		for _, group in groups do
			found = found or (selectedOwn ~= nil and selectedOwn.id == group.def.id and selectedOwn.kind == group.kind)
		end
		if not found then
			selectedOwn = if groups[1] then { id = groups[1].def.id, kind = groups[1].kind } else nil
		end
		local used: { [string]: boolean } = {}
		for i, group in (if skipGrid then {} else groups) do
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
		for key, item in (if skipGrid then {} else ownCards) do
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
			then table.concat({ sel.id, sel.kind, info.level, info.power, tostring(info.upgradeCost), tostring(quest.tuercas) }, "|")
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
			-- MAX_LEVEL puede ser math.huge (sin tope): entonces solo el nivel («%d» de huge da basura).
			ownDetail.stat2.Text = if Miners.MAX_LEVEL == math.huge
				then string.format("Nv. %d", info.level)
				else string.format("Nv. %d / %d", info.level, Miners.MAX_LEVEL)
			if sel.kind == "stored" then
				mainButton.setText("SACAR A LA MINA")
				mainButton.setColor(COLORS.blue)
				sideButton.setText("DESGUAZAR  +" .. rarity.scrap)
				sideButton.setColor(COLORS.red)
			else
				mainButton.setText(if sel.kind == "follow" then "DEJAR EN LA MINA" else "QUE ME SIGA")
				mainButton.setColor(if sel.kind == "follow" then COLORS.red else COLORS.green)
				local cost = info.upgradeCost
				if not cost then
					sideButton.setText("NIVEL MÁXIMO")
				elseif quest.tuercas >= cost then
					sideButton.setText("MEJORAR  " .. NumberFormat(cost))
				else
					sideButton.setText("Faltan " .. NumberFormat(cost - quest.tuercas) .. " tuercas")
				end
				sideButton.setColor(if cost and quest.tuercas >= cost then COLORS.orange else COLORS.grey)
			end
		end
	end

	------------------------------------------------------------------ VERSIÓN COMPACTA (MÓVIL)
	-- Como la de DrillShop: si la ventana grande, encogida para caber, deja los botones por debajo
	-- de 44 px reales, se pone esta a pantalla completa y tamaño real. Cada pestaña es una lista:
	-- arriba la ficha del robot elegido con su botón (siempre a la vista) y debajo una fila por
	-- robot, que se toca para elegirlo. Sin modelos 3D en las filas, solo en la ficha.
	local compactMode = false
	local cp: any = {}
	do
		local root = UiKit.new("Frame", { Name = "Compacta", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, window.frame)
		UiKit.new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, root)
		cp.root = root
		cp.close = UiKit.button(root, { Name = "CerrarCompacta", Size = UDim2.fromOffset(48, 48), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0) }, "X", COLORS.red, nil, function()
			window.close()
		end)
		local function smallPill(icon: string, width: number)
			local box = UiKit.box(root, { Size = UDim2.fromOffset(width, 40) }, COLORS.well, 20, true)
			Icons.new(box, icon, { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(6, 6) })
			local text = UiKit.label(box, { Size = UDim2.new(1, -44, 0, 26), Position = UDim2.fromOffset(38, 7), TextXAlignment = Enum.TextXAlignment.Left })
			return box, text
		end
		cp.coinsBox, cp.coins = smallPill("coin", 112)
		cp.nutsBox, cp.nuts = smallPill("nut", 96)
		cp.tabs = {}
		cp.pages = {}
		cp.lists = {}
		-- La pestaña la sigue llevando la ventana (window.setTab llama a onTab, que llama a esto).
		function cp.showPages(index: number)
			for i, page in cp.pages do
				page.Visible = i == index
				cp.tabs[i].setColor(if i == index then COLORS.blue else COLORS.row)
				cp.tabs[i].setTextColor(if i == index then WHITE else COLORS.soft)
			end
		end
		for i, text in { "COMPRAR", "MIS ROBOTS" } do
			cp.tabs[i] = UiKit.button(root, { Size = UDim2.fromOffset(130, 48) }, text, COLORS.row, nil, function()
				window.setTab(i)
			end)
			local page = UiKit.new("Frame", { Name = "Pagina" .. i, BackgroundTransparency = 1, Visible = false }, root)
			local scroll = UiKit.grid(page, { Size = UDim2.fromScale(1, 1), ScrollBarThickness = 6 }, Vector2.new(0, 0))
			scroll:FindFirstChildOfClass("UIGridLayout"):Destroy()
			scroll:FindFirstChildOfClass("UIPadding"):Destroy()
			UiKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
			UiKit.new("UIPadding", { PaddingBottom = UDim.new(0, 8) }, scroll)
			cp.pages[i] = page
			cp.lists[i] = scroll
		end

		-- Ficha del robot elegido: escenario, nombre, rareza y función, datos, aviso y botones.
		local function card(list: ScrollingFrame, withHint: boolean)
			local c = { box = UiKit.box(list, { Size = UDim2.new(1, 0, 0, 200), LayoutOrder = 1 }, COLORS.row, 14) }
			c.box.Name = "Ficha"
			c.stage = UiKit.box(c.box, { Size = UDim2.fromOffset(72, 72), Position = UDim2.fromOffset(8, 8) }, COLORS.well, 12)
			c.name = UiKit.label(c.box, { Size = UDim2.new(1, -96, 0, 26), Position = UDim2.fromOffset(88, 8), TextXAlignment = Enum.TextXAlignment.Left })
			c.kind = UiKit.label(c.box, { Size = UDim2.new(1, -96, 0, 18), Position = UDim2.fromOffset(88, 36), TextXAlignment = Enum.TextXAlignment.Left }, true)
			c.stats = UiKit.label(c.box, { Size = UDim2.new(1, -96, 0, 18), Position = UDim2.fromOffset(88, 56), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left }, true)
			if withHint then
				c.hint = UiKit.label(c.box, { Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 86) }, true)
			end
			return c
		end
		cp.buyCard = card(cp.lists[1], true)
		cp.buyButton = UiKit.button(cp.buyCard.box, { Name = "Comprar", Size = UDim2.new(1, -16, 0, 56), Position = UDim2.fromOffset(8, 112) }, "COMPRAR", COLORS.green, "coin", function()
			local def = selectedBuy and Miners.byId[selectedBuy]
			if def then
				buy(def, cp.buyButton)
			end
		end)
		cp.slots = UiKit.label(cp.lists[1], { Size = UDim2.new(1, -8, 0, 22), LayoutOrder = 2, TextColor3 = COLORS.soft }, true)
		cp.ownCard = card(cp.lists[2], false)
		cp.mainButton = UiKit.button(cp.ownCard.box, { Size = UDim2.new(1, -16, 0, 50), Position = UDim2.fromOffset(8, 88) }, "", COLORS.green, nil, mainAction)
		cp.sideButton = UiKit.button(cp.ownCard.box, { Size = UDim2.new(1, -16, 0, 50), Position = UDim2.fromOffset(8, 146) }, "", COLORS.orange, "nut", function()
			sideAction(cp.sideButton)
		end)
		cp.empty = UiKit.label(cp.lists[2], { Size = UDim2.new(1, -8, 0, 60), LayoutOrder = 2, Text = "Aún no tienes robots. Cómpralos en COMPRAR o gánalos en las misiones.", TextWrapped = true, TextColor3 = COLORS.soft, Visible = false }, true)

		-- Fila tocable de la lista (56 de alto): nombre, línea pequeña y etiqueta a la derecha.
		cp.rows = { {}, {} }
		function cp.row(tab: number, key: string, onPick: () -> ())
			local r = cp.rows[tab][key]
			if r then
				return r
			end
			local button = UiKit.new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = COLORS.row, BorderSizePixel = 0 }, cp.lists[tab])
			UiKit.new("UICorner", { CornerRadius = UDim.new(0, 12) }, button)
			local stroke = UiKit.new("UIStroke", { Thickness = 2.5, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
			r = {
				frame = button, stroke = stroke,
				name = UiKit.label(button, { Size = UDim2.new(1, -132, 0, 24), Position = UDim2.fromOffset(10, 5), TextXAlignment = Enum.TextXAlignment.Left }),
				sub = UiKit.label(button, { Size = UDim2.new(1, -132, 0, 18), Position = UDim2.fromOffset(10, 31), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left }, true),
				tag = UiKit.box(button, { Size = UDim2.fromOffset(110, 40), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0) }, COLORS.grey, 10, true),
			}
			r.tagText = UiKit.label(r.tag, { Size = UDim2.new(1, -10, 1, -12), Position = UDim2.fromOffset(5, 6) })
			button.Activated:Connect(function()
				onPick()
				cp.lists[tab].CanvasPosition = Vector2.zero -- la ficha, con su botón, queda a la vista
			end)
			cp.rows[tab][key] = r
			return r
		end

		-- Coloca todo según el espacio libre (píxeles reales).
		function cp.arrange(space: Vector2)
			local inner = space.X - 12 - 16
			local content = inner - 6
			local top
			if inner >= 480 then
				-- [COMPRAR][MIS ROBOTS][monedas][tuercas] ...... [X]
				local tab = math.min(160, math.floor((inner - 48 - 8 - 112 - 8 - 96 - 8 - 8) / 2))
				cp.tabs[1].frame.Position = UDim2.fromOffset(0, 0)
				cp.tabs[2].frame.Position = UDim2.fromOffset(tab + 8, 0)
				cp.coinsBox.Position = UDim2.fromOffset(tab * 2 + 16, 4)
				cp.nutsBox.Position = UDim2.fromOffset(tab * 2 + 16 + 112 + 8, 4)
				for i = 1, 2 do
					cp.tabs[i].frame.Size = UDim2.fromOffset(tab, 48)
				end
				top = 56
			else
				-- [monedas][tuercas] ......... [X]
				-- [  COMPRAR  ][ MIS ROBOTS ]
				local tab = math.floor((inner - 8) / 2)
				cp.coinsBox.Position = UDim2.fromOffset(0, 4)
				cp.nutsBox.Position = UDim2.fromOffset(120, 4)
				cp.tabs[1].frame.Position = UDim2.fromOffset(0, 56)
				cp.tabs[2].frame.Position = UDim2.fromOffset(tab + 8, 56)
				for i = 1, 2 do
					cp.tabs[i].frame.Size = UDim2.fromOffset(tab, 48)
				end
				top = 112
			end
			for _, page in cp.pages do
				page.Position = UDim2.fromOffset(0, top)
				page.Size = UDim2.new(1, 0, 1, -top)
			end
			local wide = content >= 420
			for _, c in { cp.buyCard, cp.ownCard } do
				local right = if wide then 176 + 8 else 8
				c.stage.Size = if wide then UDim2.fromOffset(88, 88) else UDim2.fromOffset(72, 72)
				c.stage.Position = if wide then UDim2.fromOffset(8, 18) else UDim2.fromOffset(8, 8)
				local x = if wide then 104 else 88
				c.name.Position = UDim2.fromOffset(x, 8)
				c.kind.Position = UDim2.fromOffset(x, 36)
				c.stats.Position = UDim2.fromOffset(x, 56)
				for _, l in { c.name, c.kind, c.stats } do
					l.Size = UDim2.new(1, -(x + right), 0, l.Size.Y.Offset)
				end
				if c.hint then
					c.hint.Position = if wide then UDim2.fromOffset(x, 80) else UDim2.fromOffset(8, 86)
					c.hint.Size = if wide then UDim2.new(1, -(x + right), 0, 20) else UDim2.new(1, -16, 0, 20)
					c.hint.TextXAlignment = if wide then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
				end
			end
			if wide then
				cp.buyCard.box.Size = UDim2.new(1, 0, 0, 124)
				cp.buyButton.frame.AnchorPoint = Vector2.new(1, 0.5)
				cp.buyButton.frame.Position = UDim2.new(1, -8, 0.5, 0)
				cp.buyButton.frame.Size = UDim2.fromOffset(176, 60)
				cp.ownCard.box.Size = UDim2.new(1, 0, 0, 124)
				cp.mainButton.frame.AnchorPoint = Vector2.new(1, 0)
				cp.mainButton.frame.Position = UDim2.new(1, -8, 0, 8)
				cp.mainButton.frame.Size = UDim2.fromOffset(176, 50)
				cp.sideButton.frame.AnchorPoint = Vector2.new(1, 0)
				cp.sideButton.frame.Position = UDim2.new(1, -8, 0, 66)
				cp.sideButton.frame.Size = UDim2.fromOffset(176, 50)
			else
				cp.buyCard.box.Size = UDim2.new(1, 0, 0, 176)
				cp.buyButton.frame.AnchorPoint = Vector2.new(0, 0)
				cp.buyButton.frame.Position = UDim2.fromOffset(8, 112)
				cp.buyButton.frame.Size = UDim2.new(1, -16, 0, 56)
				cp.ownCard.box.Size = UDim2.new(1, 0, 0, 204)
				cp.mainButton.frame.AnchorPoint = Vector2.new(0, 0)
				cp.mainButton.frame.Position = UDim2.fromOffset(8, 88)
				cp.mainButton.frame.Size = UDim2.new(1, -16, 0, 50)
				cp.sideButton.frame.AnchorPoint = Vector2.new(0, 0)
				cp.sideButton.frame.Position = UDim2.fromOffset(8, 146)
				cp.sideButton.frame.Size = UDim2.new(1, -16, 0, 50)
			end
		end
	end

	-- Ficha compacta: escenario 3D (solo se rehace si cambia el robot) y textos.
	local function compactCard(c, def)
		local rarity = Miners.RARITY[def.rarity]
		c.name.Text = def.name
		c.kind.Text = string.upper(rarity.name) .. "  ·  " .. string.upper(Miners.ROLES[def.role].name)
		c.kind.TextColor3 = rarity.color:Lerp(WHITE, 0.35)
		c.stage.BackgroundColor3 = UiKit.tint(rarity.color, 0.6)
		if c.shown ~= def.id then
			c.shown = def.id
			if c.view then
				c.view:Destroy()
			end
			c.view, c.spin = robotView(c.stage, def.id, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		end
	end

	local function renderCompactBuy()
		if not state then
			return
		end
		local free = state.minerCount < state.minerSlots
		if not selectedBuy then
			for _, def in Miners.list do
				if buyCards[def.id] and state.miners[def.id].forSale then
					selectedBuy = def.id
					break
				end
			end
		end
		cp.slots.Text = string.format("Huecos para robots: %d de %d", state.minerCount, state.minerSlots)
		local order = 10
		for _, def in Miners.list do
			if buyCards[def.id] then
				order += 1
				local info = state.miners[def.id]
				local id = def.id
				local r = cp.row(1, id, function()
					selectedBuy = id
					renderCompactBuy()
				end)
				r.frame.LayoutOrder = order
				local rarity = Miners.RARITY[def.rarity]
				-- El nombre va del color de su rareza; la ficha la dice con palabras.
				r.name.Text = def.name .. (if info.count > 0 then "  x" .. info.count else "")
				r.name.TextColor3 = rarity.color:Lerp(WHITE, 0.35)
				r.sub.Text = "Potencia " .. NumberFormat(info.power, true)
				r.stroke.Color = if selectedBuy == id then WHITE else COLORS.ink
				r.stroke.Thickness = if selectedBuy == id then 4 else 2.5
				if def.currency == "robux" then
					r.tagText.Text, r.tag.BackgroundColor3 = "Robux", COLORS.robux
				elseif not info.forSale then
					r.tagText.Text, r.tag.BackgroundColor3 = "Zona " .. def.zone, COLORS.grey
				elseif state.coins < info.price then
					r.tagText.Text, r.tag.BackgroundColor3 = "Faltan " .. NumberFormat(info.price - state.coins), COLORS.grey
				else
					r.tagText.Text, r.tag.BackgroundColor3 = NumberFormat(info.price), if free then COLORS.green else COLORS.grey
				end
			end
		end
		local def = selectedBuy and Miners.byId[selectedBuy]
		cp.buyCard.box.Visible = def ~= nil
		if not def then
			return
		end
		local info = state.miners[def.id]
		compactCard(cp.buyCard, def)
		cp.buyCard.stats.Text = "Potencia " .. NumberFormat(info.power, true) .. string.format("  ·  cada %.1f s", def.interval)
		local why = blocker(def)
		cp.buyCard.hint.Text = why or (if def.currency == "robux" then "Se paga con Robux" else "¡Puedes comprarlo!")
		cp.buyCard.hint.TextColor3 = if why then COLORS.cantAfford else COLORS.green
		if def.currency == "robux" then
			cp.buyButton.setText("COMPRAR")
			cp.buyButton.setColor(COLORS.robux)
		elseif not info.forSale then
			cp.buyButton.setText("ZONA " .. def.zone)
			cp.buyButton.setColor(COLORS.grey)
		elseif not free then
			cp.buyButton.setText("SIN HUECOS")
			cp.buyButton.setColor(COLORS.grey)
		elseif state.coins < info.price then
			cp.buyButton.setText("Faltan " .. NumberFormat(info.price - state.coins))
			cp.buyButton.setColor(COLORS.grey)
		else
			cp.buyButton.setText("COMPRAR " .. NumberFormat(info.price))
			cp.buyButton.setColor(COLORS.green)
		end
	end

	local function renderCompactOwn()
		if not quest then
			return
		end
		-- renderOwn (versión grande) decide el elegido y pone los textos de sus botones; aquí se
		-- copian para no repetir la lógica de seguir, sacar, mejorar y desguazar.
		local groups = ownGroups()
		local used = {}
		for i, group in groups do
			local def = group.def
			local key = def.id .. "/" .. group.kind
			used[key] = true
			local r = cp.row(2, key, function()
				selectedOwn = { id = def.id, kind = group.kind }
				renderOwn(true)
				renderCompactOwn()
			end)
			r.frame.Visible = true
			r.frame.LayoutOrder = 10 + i
			local selected = selectedOwn ~= nil and selectedOwn.id == def.id and selectedOwn.kind == group.kind
			r.name.Text = string.format("%s  Nv. %d", def.name, group.info.level)
			r.name.TextColor3 = Miners.RARITY[def.rarity].color:Lerp(WHITE, 0.35)
			r.sub.Text = "Potencia " .. NumberFormat(group.info.power, true)
			r.tagText.Text = KIND_BADGE[group.kind][1] .. (if group.count > 1 then " x" .. group.count else "")
			r.tag.BackgroundColor3 = KIND_BADGE[group.kind][2]
			r.stroke.Color = if selected then WHITE else COLORS.ink
			r.stroke.Thickness = if selected then 4 else 2.5
		end
		for key, r in cp.rows[2] do
			if not used[key] then
				r.frame.Visible = false
			end
		end
		cp.empty.Visible = #groups == 0
		local sel = selectedOwn
		local info = sel and quest.robots[sel.id]
		cp.ownCard.box.Visible = sel ~= nil and info ~= nil
		if sel and info then
			compactCard(cp.ownCard, Miners.byId[sel.id])
			cp.ownCard.name.Text = string.format("%s  Nv. %d", Miners.byId[sel.id].name, info.level)
			cp.ownCard.stats.Text = KIND_BADGE[sel.kind][1] .. "  ·  Potencia " .. NumberFormat(info.power, true)
			cp.mainButton.setText(mainButton.label.Text)
			cp.mainButton.setColor(mainButton.frame.BackgroundColor3)
			cp.sideButton.setText(sideButton.label.Text)
			cp.sideButton.setColor(sideButton.frame.BackgroundColor3)
		end
	end

	-- Elige versión para el espacio real de pantalla. El botón más pequeño de la grande es el
	-- de precio de las tarjetas (44 de diseño).
	local function applyLayout()
		local wantCompact = window.needsCompact(PRICE_HEIGHT)
		if wantCompact ~= compactMode or wantCompact then
			compactMode = wantCompact
			window.setFill(wantCompact)
			cp.root.Visible = wantCompact
			if wantCompact then
				cp.arrange(Ui.available(gui))
			end
			window.setTab(window.tab)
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
			cp.coins.Text = NumberFormat(state.coins)
			slots.Text = string.format("Huecos %d / %d", state.minerCount, state.minerSlots)
		end
		if quest and changed("nuts", tostring(quest.tuercas)) then
			nuts.Text = NumberFormat(quest.tuercas)
			cp.nuts.Text = NumberFormat(quest.tuercas)
		end
	end

	-- La ventana llama a onTab al abrirse y al cambiar de pestaña: ahí se repinta lo que se ve.
	window.onTab = function(index: number)
		if compactMode then
			cp.showPages(index)
		end
		renderHeader()
		if index == 1 then
			if compactMode then
				renderCompactBuy()
			else
				renderBuy()
			end
		else
			-- renderOwn también decide el elegido y los textos que copia la compacta.
			renderOwn(compactMode)
			if compactMode then
				renderCompactOwn()
			end
		end
	end

	-- El robot de la ficha gira despacio mientras la ventana está abierta. Solo se escucha
	-- PreRender (sustituto de RenderStepped, ver documentación de RunService) con la ventana a la
	-- vista: cerrada no cuesta nada por fotograma.
	local angle = 0
	local spinning: RBXScriptConnection? = nil
	local function step(dt: number)
		angle += dt * SPIN_SPEED
		local d = if compactMode then (if window.tab == 1 then cp.buyCard else cp.ownCard) elseif window.tab == 1 then buyDetail else ownDetail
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
	-- Versión según la pantalla: al abrir y al girar el móvil con la ventana abierta.
	window.frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.frame.Visible then
			applyLayout()
		end
	end)
	Ui.onResize(gui, function()
		if window.frame.Visible then
			applyLayout()
		end
	end)

	return {
		frame = window.frame,
		open = window.open,
		render = function(newState)
			state = newState
			renderHeader()
			if window.frame.Visible and window.tab == 1 then
				if compactMode then
					renderCompactBuy()
				else
					renderBuy()
				end
			end
		end,
		renderQuest = function(newQuest)
			quest = newQuest
			renderHeader()
			if window.frame.Visible and window.tab == 2 then
				renderOwn(compactMode)
				if compactMode then
					renderCompactOwn()
				end
			end
		end,
	}
end

return RobotShop
