-- Inventario con el estilo nuevo (UiKit). Una sola ventana con tres pestañas grandes a la
-- izquierda, para saltar de una a otra sin cerrar nada:
--   1 · TALADROS: todos los taladros en 3D. El que llevas sale como EQUIPADO, los anteriores
--       como CONSEGUIDO y los que faltan con candado y su precio. El siguiente se compra aquí.
--   2 · ROBOTS: tus robots (los que te siguen, los de la mina y los guardados), ordenados de
--       mejor a peor. Ficha con barra de nivel, potencia y lo que gana al mejorar.
--   3 · MOCHILA: lo que llevas minado, de más valioso a menos, con su icono 3D, rareza,
--       descripción y valor. Abajo, lo que vale la mochila entera.
-- Cada tarjeta brilla con el color de su rareza y lo nuevo lleva un punto rojo hasta que lo tocas.
--
--   local inventory = Inventory.create(gui, { request = request })   -- request(action, arg, visto, hecho) del HUD
--   inventory.render(state)            -- con cada estado del juego (remote State)
--   inventory.renderQuest(questState)  -- con cada estado de misiones (remote QuestState)
--   inventory.open(1, 2 o 3)           -- abre la ventana en esa pestaña
--
-- La mochila necesita que el servidor mande su contenido: state.backpack, tal cual lo guarda
-- GameService ({ ["Oro@22"] = { normal = 1, shiny = 0, value = 22 } }). Sin eso sale vacía.
--
-- Rendimiento: el State llega hasta 5 veces por segundo. Cerrada, la ventana solo guarda el
-- estado y no toca la interfaz (ni siquiera cada fotograma). Abierta, cada parte (tarjeta, ficha,
-- barra...) recuerda una firma de lo que muestra y solo se reescribe si cambia. Ver
-- «Virtualized Lists and Large Inventories» (bóveda): no reconstruir todo en cada cambio.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Miners = require(Shared.Config.Miners)
local Drills = require(Shared.Config.Drills)
local Minerals = require(Shared.Config.Minerals)
local MineralModels = require(Shared.MineralModels)
local Models = require(Shared.Models)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)
local UiKit = require(script.Parent.UiKit)
local LuckPanel = require(script.Parent.LuckPanel)
local CompraTaller = require(script.Parent.CompraTaller)
local Toasts = require(script.Parent.Toasts)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)
local COIN_TEXT = Color3.fromRGB(255, 210, 80)
local GAIN_TEXT = Color3.fromRGB(120, 235, 130)

local Inventory = {}

local SIZE = Vector2.new(880, 540)
local CARD = Vector2.new(136, 150)
local DETAIL_WIDTH = 270
local SPIN_SPEED = 0.9 -- rad/s del objeto de la ficha de detalle
local FULL_WARNING = 0.9 -- a partir de aquí la barra de la mochila avisa en naranja

-- Rareza de los taladros según lo avanzados que son (solo para el color de la tarjeta).
local function drillRarity(id: number)
	local order = { "C", "C", "C", "R", "R", "R", "E", "E", "E", "L", "L", "L", "M", "M" }
	return Miners.RARITY[order[math.clamp(id, 1, #order)]]
end

local function roleText(def): string
	local role = Miners.ROLES[def.role]
	local text = role.text
	if role.bonus then
		text = string.format(text, role.bonus[def.rarity])
	end
	return text
end

function Inventory.create(gui: Instance, callbacks: { request: (string, any?) -> (), ampliar: (() -> ())? })
	local window = UiKit.window(gui, "Inventory", "INVENTARIO", "bag", COLORS.orange, SIZE, {})
	local adapt
	local state: any = nil
	local quest: any = nil
	local tab = 1
	local renders: { () -> () } = {}
	local title = window.header:FindFirstChildWhichIsA("TextLabel") :: TextLabel

	-- Firma de lo último pintado en cada parte: si no cambia, no se escribe nada.
	local painted: { [string]: string } = {}
	local function changed(slot: string, signature: string): boolean
		if painted[slot] == signature then
			return false
		end
		painted[slot] = signature
		return true
	end

	-- Un toque cada vez: hasta que contesta el servidor, los demás no mandan nada. Si no contesta en 3 s se puede
	-- volver a intentar; con el precio visto, el servidor no cobra dos veces lo mismo.
	local askedAt: number? = nil
	local function robots(action: string, id: string, visto: { precio: number }?)
		if askedAt and os.clock() - askedAt < 3 then
			return
		end
		local mine = os.clock()
		askedAt = mine
		task.spawn(function()
			local sent, ok, text = pcall(function()
				return remotes.Robots:InvokeServer(action, id, visto)
			end)
			if askedAt == mine then
				askedAt = nil
			end
			if sent and not ok and type(text) == "string" then
				Toasts.show(text)
			end
		end)
	end

	------------------------------------------------------------------ PIEZAS COMUNES
	-- Cada pestaña: filtros arriba, cuadrícula a la izquierda y ficha a la derecha.
	local function page(bottom: number)
		local frame = UiKit.new("Frame", {
			Size = UDim2.new(1, -28, 1, -78), Position = UDim2.fromOffset(14, 66), BackgroundTransparency = 1, Visible = false,
		}, window.frame)
		-- Filtros de 40 de alto arriba (antes 28) y la cuadrícula debajo.
		local grid = UiKit.grid(frame, { Size = UDim2.new(1, -DETAIL_WIDTH - 12, 1, -46 - bottom), Position = UDim2.fromOffset(0, 46) }, CARD)
		local empty = UiKit.label(frame, {
			Size = UDim2.new(1, -DETAIL_WIDTH - 60, 0, 50), Position = UDim2.fromOffset(24, 120), TextColor3 = COLORS.soft, TextWrapped = true, Visible = false,
		}, true)
		local box = UiKit.box(frame, { Size = UDim2.new(0, DETAIL_WIDTH, 1, 0), Position = UDim2.new(1, -DETAIL_WIDTH, 0, 0) }, COLORS.row, 16)
		local stage = UiKit.box(box, { Size = UDim2.new(1, -24, 0, 140), Position = UDim2.fromOffset(12, 12) }, COLORS.well, 12)
		local glow = UiKit.glow(stage, WHITE, { Size = UDim2.fromScale(1, 1) })
		local detail = {
			box = box, stage = stage, glow = glow, view = nil :: ViewportFrame?, spin = nil :: ((number) -> ())?, shown = nil :: string?,
			name = UiKit.label(box, { Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(12, 158), TextXAlignment = Enum.TextXAlignment.Left }),
			tag1 = UiKit.tag(box, { Position = UDim2.fromOffset(12, 190) }, "", COLORS.grey, true),
			tag2 = UiKit.tag(box, { Position = UDim2.fromOffset(112, 190) }, "", WHITE, true),
			text = UiKit.label(box, {
				Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 216), TextColor3 = COLORS.soft,
				TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
			}, true),
		}
		box.Visible = false
		return { frame = frame, grid = grid, empty = empty, detail = detail, cards = {} :: { [string]: any } }
	end

	-- Rellena la cabecera de una ficha. build() crea el modelo 3D solo cuando cambia el objeto.
	local function show(detail, key: string, name: string, color: Color3, tag1: string, tag2: string, text: string, build: () -> Model, facing: number?)
		detail.box.Visible = true
		detail.name.Text = name
		detail.tag1.Text = UiKit.upper(tag1)
		detail.tag1.BackgroundColor3 = color
		detail.tag2.Text = UiKit.upper(tag2)
		detail.tag2.Visible = tag2 ~= ""
		detail.text.Text = text
		detail.stage.BackgroundColor3 = UiKit.tint(color, 0.75)
		detail.glow:SetAttribute("Color", color)
		if detail.shown ~= key then
			detail.shown = key
			if detail.view then
				detail.view:Destroy()
			end
			detail.view, detail.spin = UiKit.viewport(detail.stage, build(), { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, facing)
		end
		detail.tag2.Position = UDim2.fromOffset(12 + detail.tag1.TextBounds.X + 16 + 8, 190)
	end

	-- Tarjeta de un objeto, reutilizada entre repintados (el modelo 3D se crea una sola vez).
	-- Devuelve también si hay que volver a escribirla: solo cuando su firma cambia. El puesto en
	-- la cuadrícula va aparte: si solo se mueve, se cambia LayoutOrder y nada más.
	local function cardFor(tabPage, key: string, build: () -> Model, facing: number?, onClick: () -> (), order: number, signature: string)
		local item = tabPage.cards[key]
		if not item then
			item = { card = UiKit.card(tabPage.grid, {}, function() onClick() if tabPage.inspect then tabPage.inspect() end end) }
			UiKit.viewport(item.card.holder, build(), { Size = UDim2.fromScale(1, 1) }, facing)
			tabPage.cards[key] = item
		end
		item.used = true
		if item.order ~= order then
			item.order = order
			item.card.frame.LayoutOrder = order
		end
		if not item.visible then
			item.visible = true
			item.card.frame.Visible = true
		end
		local bind = item.signature ~= signature
		item.signature = signature
		return item.card, bind
	end
	local function sweep(tabPage)
		for _, item in tabPage.cards do
			if not item.used and item.visible then
				item.visible = false
				item.card.frame.Visible = false
			end
			item.used = false
		end
	end

	-- Lo nuevo lleva punto rojo hasta que lo tocas. La primera vez que se pinta no cuenta nada como nuevo.
	local function tracker()
		local known: { [string]: boolean }? = nil
		local fresh: { [string]: boolean } = {}
		return {
			update = function(keys: { string })
				if known then
					for _, key in keys do
						if not known[key] then
							fresh[key] = true
						end
					end
				end
				known = {}
				for _, key in keys do
					(known :: any)[key] = true
				end
				for key in fresh do
					if not (known :: any)[key] then
						fresh[key] = nil
					end
				end
			end,
			isNew = function(key: string): boolean
				return fresh[key] == true
			end,
			seen = function(key: string)
				fresh[key] = nil
			end,
			any = function(): boolean
				return next(fresh) ~= nil
			end,
		}
	end

	local selectRail, railDots

	------------------------------------------------------------------ 1 · TALADROS
	local drillPage = page(0)
	local drillSelected: number? = nil
	local drillPower = UiKit.stat(drillPage.detail.box, { Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 256) }, "power", "Potencia")
	local drillPrice = UiKit.stat(drillPage.detail.box, { Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 296) }, "coin", "Precio")
	drillPrice.TextColor3 = COIN_TEXT
	local drillButton
	drillButton = UiKit.button(drillPage.detail.box, { Size = UDim2.new(1, -24, 0, 48), Position = UDim2.new(0, 12, 1, -60) }, "", COLORS.green, nil, function()
		local drill = state and drillSelected == state.drill + 1 and Drills[drillSelected]
		if drill and state.coins < drill.price then
			drillButton.shake()
			Toasts.show("Te faltan " .. NumberFormat(math.ceil(drill.price - state.coins)) .. " monedas")
		elseif drill then
			-- Un toque, un cobro, y la misma espera que en el taller (CompraTaller).
			CompraTaller.pide(callbacks.request, "Drill", drill.id, { precio = drill.price }, drillButton.shake)
		end
	end)
	CompraTaller.alCambiar(function() -- también si la compra se ha pedido desde el taller
		if window.frame.Visible then
			renders[1]()
		end
	end)
	UiKit.label(drillPage.frame, { Name="Orden",
		Size = UDim2.new(1, -DETAIL_WIDTH - 12, 0, 26), Position = UDim2.fromOffset(4, 4), Text = "Tus taladros, del mejor al peor",
		TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left,
	}, true)

	renders[1] = function()
		if not state then
			return
		end
		local owned: number = state.drill
		if not drillSelected then
			drillSelected = owned
		end
		for _, drill in Drills do
			local id = drill.id
			-- Primero los tuyos de mejor a peor; después los que faltan, del más cercano al más lejano.
			local order = if id <= owned then owned - id else id
			local signature = string.format("%s|%s", if id == owned then "E" elseif id < owned then "C" else "L", tostring(id == drillSelected))
			local card, bind = cardFor(drillPage, tostring(id), function()
				return Models.drillDisplay(nil, id, CFrame.new(), 1)
			end, math.rad(-120), function()
				drillSelected = id
				renders[1]()
			end, order, signature)
			if bind then
				card.setRarity(drillRarity(id).color)
				card.setSelected(id == drillSelected)
				card.setLocked(id > owned)
				card.name.Text = drill.name
				card.badge.Visible = id <= owned
				card.badge.Text = if id == owned then "EQUIPADO" else "CONSEGUIDO"
				card.badge.BackgroundColor3 = if id == owned then COLORS.green else COLORS.grey
				card.corner.Visible = id > owned
				card.corner.Text = NumberFormat(drill.price)
			end
		end
		sweep(drillPage)
		local drill = Drills[drillSelected :: number]
		-- La ficha solo depende del taladro elegido, del que llevas, de si llegas al precio y de si se está comprando.
		local waiting = CompraTaller.pidiendo("Drill", drill.id, { precio = drill.price })
		if not changed("drillDetail", string.format("%d|%d|%s|%s", drill.id, owned, tostring(state.coins >= drill.price), tostring(waiting))) then
			return
		end
		local rarity = drillRarity(drill.id)
		local status = if drill.id == owned then "Es el que llevas puesto." elseif drill.id < owned then "Ya lo cambiaste por uno mejor." elseif drill.id == owned + 1 then "Es tu siguiente taladro." else "Antes tienes que conseguir los anteriores."
		show(drillPage.detail, tostring(drill.id), drill.name, rarity.color, rarity.name, "", status, function()
			return Models.drillDisplay(nil, drill.id, CFrame.new(), 1)
		end, math.rad(-120))
		drillPower.Text = NumberFormat(drill.power)
		drillPrice.Text = if drill.price > 0 then NumberFormat(drill.price) else "Gratis"
		if drill.id == owned then
			drillButton.setText("EQUIPADO")
			drillButton.setColor(COLORS.grey)
		elseif drill.id < owned then
			drillButton.setText("CONSEGUIDO")
			drillButton.setColor(COLORS.grey)
		elseif drill.id == owned + 1 and waiting then
			drillButton.setText(CompraTaller.ESPERA)
			drillButton.setColor(COLORS.grey)
		elseif drill.id == owned + 1 then
			drillButton.setText("COMPRAR  " .. NumberFormat(drill.price))
			drillButton.setColor(if state.coins >= drill.price then COLORS.green else COLORS.grey)
			drillButton.setTextColor(if state.coins >= drill.price then WHITE else COLORS.cantAfford)
			return
		else
			drillButton.setText("BLOQUEADO")
			drillButton.setColor(COLORS.grey)
		end
		drillButton.setTextColor(WHITE)
	end

	------------------------------------------------------------------ 2 · ROBOTS
	local robotPage = page(0)
	local robotFilter = 1
	local robotSelected: { id: string, kind: string }? = nil
	local robotNew = tracker()
	local KIND_FILTER = { "follow", "mine", "stored" }
	local KIND_BADGE = { follow = { "TE SIGUE", COLORS.green }, mine = { "EN LA MINA", COLORS.blue }, stored = { "GUARDADO", COLORS.grey } }
	local detail = robotPage.detail
	local levelBox = UiKit.box(detail.box, { Size = UDim2.new(1, -24, 0, 50), Position = UDim2.fromOffset(12, 254) }, COLORS.well, 10, true)
	local levelText = UiKit.label(levelBox, { Size = UDim2.new(0.6, 0, 0, 20), Position = UDim2.fromOffset(10, 4), TextXAlignment = Enum.TextXAlignment.Left })
	UiKit.label(levelBox, {
		Size = UDim2.new(0.4, -10, 0, 16), Position = UDim2.new(0.6, 0, 0, 6), Text = "máx. " .. Miners.MAX_LEVEL,
		TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Right,
	}, true)
	local levelBar = UiKit.bar(levelBox, { Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(10, 28) }, COLORS.green)
	local robotPower = UiKit.stat(detail.box, { Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 310) }, "power", "Potencia")
	local robotGain = UiKit.label(detail.box, {
		Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 346), TextColor3 = GAIN_TEXT, TextXAlignment = Enum.TextXAlignment.Right,
	})
	local bigButton = UiKit.button(detail.box, { Size = UDim2.new(1, -24, 0, 46), Position = UDim2.new(0, 12, 1, -106) }, "", COLORS.orange, "nut", function()
		local sel = robotSelected
		if not sel then
			return
		end
		if sel.kind == "stored" then
			robots("Deploy", sel.id)
			return
		end
		-- El precio que se paga es el que enseña este botón; al máximo o sin tuercas no se pide nada.
		local info = quest and quest.robots[sel.id]
		local cost = info and info.upgradeCost
		if type(cost) ~= "number" then
			return
		end
		if quest.tuercas < cost then
			Toasts.show("Te faltan " .. NumberFormat(cost - quest.tuercas) .. " tuercas")
			return
		end
		robots("Upgrade", sel.id, { precio = cost })
	end)
	local smallButton = UiKit.button(detail.box, { Size = UDim2.new(1, -24, 0, 44), Position = UDim2.new(0, 12, 1, -52) }, "", COLORS.blue, nil, function()
		local sel = robotSelected
		if not sel then
			return
		end
		if sel.kind == "stored" then
			robots("Scrap", sel.id)
		else
			callbacks.request("SetFollower", { id = sel.id, follow = sel.kind ~= "follow" })
		end
	end)
	UiKit.chips(robotPage.frame, { Name="Filtros", Size = UDim2.new(1, -DETAIL_WIDTH - 12, 0, 40), Position = UDim2.fromOffset(4, 0) }, { "Todos", "Te siguen", "En la mina", "Guardados" }, function(index)
		robotFilter = index
		renders[2]()
	end)

	renders[2] = function()
		if not quest then
			return
		end
		local groups, keys = {}, {}
		-- Los que tiene de verdad, no los de la tienda: así salen también los dorados (+G) y los arcoíris (+A).
		for id, info in quest.robots do
			local def = Miners.byId[id]
			if def then
				local counts = { follow = info.followers, mine = info.active - info.followers, stored = info.stored }
				for kind, count in counts do
					if count > 0 then
						local key = def.id .. "/" .. kind
						table.insert(keys, key)
						if robotFilter == 1 or KIND_FILTER[robotFilter - 1] == kind then
							table.insert(groups, { def = def, info = info, kind = kind, count = count, key = key })
						end
					end
				end
			end
		end
		robotNew.update(keys)
		-- De mejor a peor: primero la rareza, luego la potencia.
		table.sort(groups, function(a, b)
			local ra, rb = Miners.RARITY[a.def.rarity].order, Miners.RARITY[b.def.rarity].order
			if ra ~= rb then
				return ra > rb
			end
			if a.info.power ~= b.info.power then
				return a.info.power > b.info.power
			end
			return a.key < b.key
		end)
		local found = false
		for _, group in groups do
			if robotSelected and robotSelected.id == group.def.id and robotSelected.kind == group.kind then
				found = true
			end
		end
		if not found then
			robotSelected = if groups[1] then { id = groups[1].def.id, kind = groups[1].kind } else nil
		end
		for i, group in groups do
			local def, rarity = group.def, Miners.RARITY[group.def.rarity]
			local selected = robotSelected ~= nil and robotSelected.id == def.id and robotSelected.kind == group.kind
			local isNew = robotNew.isNew(group.key)
			local signature = string.format("%s|%d|%d|%s", tostring(selected), group.info.level, group.count, tostring(isNew))
			local card, bind = cardFor(robotPage, group.key, function()
				return Models.miner(def.id)
			end, math.pi, function()
				robotSelected = { id = def.id, kind = group.kind }
				robotNew.seen(group.key)
				renders[2]()
			end, i, signature)
			if bind then
				card.setRarity(rarity.color)
				card.setSelected(selected)
				card.name.Text = def.name
				card.badge.Text = KIND_BADGE[group.kind][1]
				card.badge.BackgroundColor3 = KIND_BADGE[group.kind][2]
				card.badge.Visible = true
				card.corner.Text = "Nv. " .. group.info.level
				card.corner.Visible = true
				card.count.Text = "x" .. group.count
				card.count.Visible = group.count > 1
				card.dot.Visible = isNew
			end
		end
		sweep(robotPage)
		if changed("robotEmpty", string.format("%s|%d", tostring(#groups == 0), robotFilter)) then
			robotPage.empty.Visible = #groups == 0
			robotPage.empty.Text = if robotFilter == 1 then "Todavía no tienes robots. Cómpralos en la tienda de robots." else "No tienes ninguno aquí."
		end
		if changed("robotDot", tostring(robotNew.any())) then
			railDots[2].Visible = robotNew.any()
		end
		local sel = robotSelected
		local def, info = if sel then Miners.byId[sel.id] else nil, if sel then quest.robots[sel.id] else nil
		-- La ficha: robot y situación elegidos, su nivel y potencia, y si llegan las tuercas.
		local signature = if sel and info
			then table.concat({ sel.id, sel.kind, info.level, info.power, tostring(info.upgradeCost), tostring(type(info.upgradeCost) == "number" and quest.tuercas >= info.upgradeCost) }, "|")
			else "-"
		if not changed("robotDetail", signature) then
			return
		end
		detail.box.Visible = sel ~= nil
		if not sel then
			return
		end
		local rarity = Miners.RARITY[def.rarity]
		show(detail, def.id, def.name, rarity.color, rarity.name, Miners.ROLES[def.role].name, roleText(def), function()
			return Models.miner(def.id)
		end, math.pi)
		levelText.Text = "Nivel " .. info.level
		levelBar(info.level / Miners.MAX_LEVEL)
		robotPower.Text = NumberFormat(info.power, true)
		local cost = info.upgradeCost
		robotGain.Text = if cost then "+" .. NumberFormat(info.power * Miners.LEVEL_BONUS / (1 + Miners.LEVEL_BONUS * info.level), true) .. " al mejorar" else ""
		if sel.kind == "stored" then
			bigButton.setText("SACAR A LA MINA")
			bigButton.setColor(COLORS.blue)
			smallButton.setText("DESGUAZAR  +" .. Formulas.minerScrap(def.id) .. " tuercas")
			smallButton.setColor(COLORS.red)
		else
			bigButton.setText(if cost then "MEJORAR  " .. NumberFormat(cost) else "NIVEL MÁXIMO")
			bigButton.setColor(if cost and quest.tuercas >= cost then COLORS.orange else COLORS.grey)
			smallButton.setText(if sel.kind == "follow" then "DEJAR EN LA MINA" else "QUE ME SIGA")
			smallButton.setColor(if sel.kind == "follow" then COLORS.blue else COLORS.green)
		end
	end

	------------------------------------------------------------------ 3 · MOCHILA
	local bagPage = page(52)
	local bagSort = 1
	local bagSelected: string? = nil
	local bagNew = tracker()
	local bagEach = UiKit.stat(bagPage.detail.box, { Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 256) }, "coin", "Cada uno vale")
	local bagHave = UiKit.stat(bagPage.detail.box, { Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 296) }, "bag", "Llevas")
	local bagTotal = UiKit.stat(bagPage.detail.box, { Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 336) }, "coin", "En total valen")
	bagEach.TextColor3 = COIN_TEXT
	bagTotal.TextColor3 = COIN_TEXT
	UiKit.label(bagPage.detail.box, {
		Size = UDim2.new(1, -24, 0, 34), Position = UDim2.new(0, 12, 1, -46), Text = "Se vende en los puestos de VENDER",
		TextColor3 = COLORS.soft, TextWrapped = true,
	}, true)
	-- Barra de capacidad en la cabecera y valor total abajo.
	-- (dentro de la placa: sin pisar sus filos)
	local capacity, capacityBar = UiKit.bar(window.header, { Size = UDim2.fromOffset(280, 28), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, -110, 0.5, 0), Visible = false }, COLORS.green)
	UiKit.new("UIStroke", { Thickness = 2, Color = Color3.fromRGB(74, 118, 190), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, capacityBar)
	local footer = UiKit.box(bagPage.frame, { Size = UDim2.new(1, -DETAIL_WIDTH - 172, 0, 42), Position = UDim2.new(0, 0, 1, -42) }, COLORS.well, 12, true)
	local treasure=UiKit.button(bagPage.frame, { Size = UDim2.fromOffset(150, 44), Position = UDim2.new(1, -DETAIL_WIDTH - 162, 1, -44) }, "COLECCIÓN", COLORS.purple, "gem", function()
		window.close()
		LuckPanel.open()
	end)
	treasure.frame:SetAttribute("Tutorial", "coleccion")
	if LuckPanel.aviso then -- punto rojo de pieza nueva (lote de la colección)
		LuckPanel.aviso(treasure.frame)
	end
	-- Más sitio, donde se busca: al lado de cuánto cabe (InventarioAdaptable la baja al pie en móvil).
	local grow: UiKit.Button
	grow = UiKit.button(window.header, { Name = "Ampliar", Size = UDim2.fromOffset(184, 44), Position = UDim2.new(0.5, 180, 0, 5), Visible = false }, "MÁS SITIO", COLORS.green, "upBag", function()
		local cost = state and state.upgradeCosts and state.upgradeCosts.Backpack
		if cost and state.coins >= cost and callbacks.ampliar then
			window.close()
			callbacks.ampliar()
		else
			grow.shake()
		end
	end)
	UiKit.label(footer, { Name = "Rotulo", Size = UDim2.new(0.5, -14, 1, -16), Position = UDim2.fromOffset(14, 8), Text = "Tu mochila vale", TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left }, true)
	local worth = UiKit.label(footer, { Size = UDim2.new(0.5, -14, 1, -12), Position = UDim2.new(0.5, 0, 0, 6), TextColor3 = COIN_TEXT, TextXAlignment = Enum.TextXAlignment.Right })
	UiKit.chips(bagPage.frame, { Name="Filtros", Size = UDim2.new(1, -DETAIL_WIDTH - 12, 0, 40), Position = UDim2.fromOffset(4, 0) }, { "Más valioso", "Más raro", "Por zona" }, function(index)
		bagSort = index
		renders[3]()
	end)

	renders[3] = function()
		if not state then
			return
		end
		local multiplier = (state.multiplier or 1) * (state.sellBonus or 1) -- lo que paga el puesto (GameService.trySell)
		-- El servidor guarda una entrada por mineral y valor; aquí se juntan por mineral.
		local byId: { [string]: any } = {}
		local list, keys = {}, {}
		for key, entry in state.backpack or {} do
			local id = string.match(key, "^(.-)@") or key
			local def, field, tier = MineralModels.find(id)
			if def then
				local item = byId[id]
				if not item then
					item = { id = id, def = def, field = field, tier = tier, count = 0, total = 0 }
					byId[id] = item
					table.insert(list, item)
					table.insert(keys, id)
				end
				item.count += entry.normal + entry.shiny
				item.total += entry.value * (entry.normal + entry.shiny * Formulas.SHINY_MULTIPLIER) * multiplier
			end
		end
		bagNew.update(keys)
		local total = 0
		for _, item in list do
			item.each = item.total / math.max(item.count, 1)
			total += item.total
		end
		local fieldOrder: { [any]: number } = {}
		for _, item in list do
			fieldOrder[item.field] = fieldOrder[item.field] or (item.field.requiredPower or 0)
		end
		-- Siempre de mejor a peor.
		table.sort(list, function(a, b)
			if bagSort == 2 and a.tier ~= b.tier then
				return a.tier > b.tier
			elseif bagSort == 3 and a.field ~= b.field then
				return fieldOrder[a.field] > fieldOrder[b.field]
			end
			if a.each ~= b.each then
				return a.each > b.each
			end
			return a.id < b.id
		end)
		if not (bagSelected and byId[bagSelected]) then
			bagSelected = if list[1] then list[1].id else nil
		end
		for i, item in list do
			local isNew = bagNew.isNew(item.id)
			local signature = string.format("%s|%d|%s", tostring(item.id == bagSelected), item.count, tostring(isNew))
			local card, bind = cardFor(bagPage, item.id, function()
				return MineralModels.build(item.def)
			end, math.rad(35), function()
				bagSelected = item.id
				bagNew.seen(item.id)
				renders[3]()
			end, i, signature)
			if bind then
				card.setRarity(Minerals.RARITY[item.tier].color)
				card.setSelected(item.id == bagSelected)
				card.name.Text = item.id
				card.corner.Text = "x" .. NumberFormat(item.count)
				card.corner.Visible = true
				card.dot.Visible = isNew
			end
		end
		sweep(bagPage)
		if changed("bagEmpty", tostring(#list == 0)) then
			bagPage.empty.Visible = #list == 0
			bagPage.empty.Text = "Tu mochila está vacía. ¡Sal a picar!"
		end
		if changed("bagDot", tostring(bagNew.any())) then
			railDots[3].Visible = bagNew.any()
		end
		if changed("bagWorth", tostring(total)) then
			worth.Text = NumberFormat(total, true)
		end
		local used, max = state.backpackCount or 0, math.max(state.backpackCapacity or 1, 1)
		if changed("bagCapacity", used .. "/" .. max) then
			capacity(used / max, string.format("%d / %d", used, max), if used >= max then COLORS.red elseif used / max >= FULL_WARNING then COLORS.orange else COLORS.green)
		end
		local cost = state.upgradeCosts and state.upgradeCosts.Backpack
		if changed("bagGrow", tostring(cost) .. "|" .. (if cost then math.max(0, cost - state.coins) else 0)) then
			grow.frame.Visible = cost and true or false
			if cost then
				local able = state.coins >= cost
				grow.setText(if able then "MÁS SITIO " .. NumberFormat(cost, true) else "Faltan " .. NumberFormat(cost - state.coins, true))
				grow.setColor(if able then COLORS.green else COLORS.grey)
			end
		end
		local item = bagSelected and byId[bagSelected]
		if not changed("bagDetail", if item then string.format("%s|%d|%s", item.id, item.count, tostring(item.total)) else "-") then
			return
		end
		bagPage.detail.box.Visible = item ~= nil
		if item then
			local rarity = Minerals.RARITY[item.tier]
			show(bagPage.detail, item.id, item.id, rarity.color, rarity.name, item.field.name, Minerals.DESCRIPTION[item.id] or "", function()
				return MineralModels.build(item.def)
			end, math.rad(35))
			bagEach.Text = NumberFormat(item.each, true)
			bagHave.Text = "x" .. NumberFormat(item.count)
			bagTotal.Text = NumberFormat(item.total, true)
		end
	end

	------------------------------------------------------------------ COMÚN
	local pages = { drillPage, robotPage, bagPage }
	local TITLES = { "TALADROS", "MIS ROBOTS", "MOCHILA" }
	local function setTab(index: number)
		tab = index
		for i, p in pages do
			p.frame.Visible = i == index
		end
		capacityBar.Visible = index == 3
		title.Text = TITLES[index]
		selectRail(index)
		renders[index]()
		if adapt then adapt() end
	end
	selectRail, railDots = UiKit.rail(window.frame, {
		{ "drill", "Taladros", COLORS.blue }, { "robot", "Robots", COLORS.purple }, { "bag", "Mochila", COLORS.orange },
	}, setTab)
	adapt=require(script.Parent.InventarioAdaptable)(gui,window,pages,railDots,footer,treasure.frame,setTab,capacityBar)

	-- El objeto de la ficha gira despacio mientras la ventana está abierta. Solo se escucha
	-- PreRender (sustituto de RenderStepped, ver documentación de RunService) con la ventana a la
	-- vista: cerrada no cuesta nada por fotograma.
	local angle = 0
	local spinning: RBXScriptConnection? = nil
	local function step(dt: number)
		angle += dt * SPIN_SPEED
		local spin = pages[tab].detail.spin
		if spin then
			spin(angle)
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
		open = function(index: number?)
			window.open()
			setTab(index or tab)
		end,
		render = function(newState)
			state = newState
			if window.frame.Visible and tab ~= 2 then
				renders[tab]()
			end
		end,
		renderQuest = function(newQuest)
			quest = newQuest
			if window.frame.Visible and tab == 2 then
				renders[2]()
			end
		end,
	}
end

return Inventory
