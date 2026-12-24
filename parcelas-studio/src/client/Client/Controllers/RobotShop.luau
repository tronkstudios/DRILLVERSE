-- Tienda de robots para peques (19-12-2026). Dos pestañas:
--   · ROBOTS: una tarjeta por robot con un solo botón debajo. Si no lo tienes, el botón lo
--     compra (monedas). Si ya lo tienes, lo mejora (también con monedas). A la derecha, la ficha
--     del robot elegido: dónde trabaja ([<] Contigo / una mina [>]), COMPRAR y MEJORAR.
--   · MINAS: cuántos robots trabajan (y el botón de un sitio más) y, por cada mina abierta,
--     cuántos robots hay en ella y cuántas monedas por minuto venden.
-- Antes había COMPRAR / MIS ROBOTS, solo un robot de cada zona se compraba con monedas, los
-- otros salían con candado y «Abre la zona N» aunque la zona estuviera abierta, y mejorar
-- costaba tuercas. Ahora el servidor (MinerService) dice qué se ve y cuánto cuesta.
--
--   local shop = RobotShop.create(gui, { request = request, buyProduct = buyProduct })
--   shop.render(state)          -- con cada estado del juego (solo usa las monedas)
--   shop.renderRobots(packet)   -- estado de los robots (la tienda ya escucha Remotes.RobotState)
--   shop.renderQuest(quest)     -- se acepta y no hace nada (antes: tuercas)
--   shop.open(1 o 2)            -- abre la ventana en esa pestaña
--
-- Remotos: Remotes.RobotWork (RemoteFunction: "State", "Upgrade" id, "Work" { id, where }) y
-- Remotes.RobotState (RemoteEvent). Comprar va por Request "BuyMiner" y un sitio más por
-- Request "UpgradeMine" "Slots". El cliente solo pide y dibuja: el servidor lo comprueba todo.
--
-- Rendimiento: cerrada, la tienda solo guarda el estado y se repinta al abrir. El robot 3D de
-- cada tarjeta se crea una vez; la ficha solo rehace su robot al cambiar de robot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Miners = require(Shared.Config.Miners)
local Models = require(Shared.Models)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)
local Filigrana = require(script.Parent.Filigrana)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)

local RobotShop = {}

-- Ventana de 880 x 430 (UiKit la ajusta a la pantalla): 4 columnas de tarjetas y la ficha.
local SIZE = Vector2.new(880, 430)
local CARD = Vector2.new(132, 182) -- tarjeta (132 de alto) y su botón (44) debajo
local CARD_HEIGHT = 132
local BUTTON_HEIGHT = 44 -- el botón más pequeño de la versión grande
local SPIN_SPEED = 0.9 -- rad/s del robot de la ficha
local WITH_ME = "conmigo" -- igual que en MinerService
local STORED = "almacen" -- solo para dibujar: todos guardados en el almacén
local NARROW = 440 -- por debajo de este ancho (px reales), la compacta va en columna

local function roleText(def): string
	local role = Miners.ROLES[def.role]
	local text = role.text
	if role.bonus then
		text = string.format(text, role.bonus[def.rarity])
	end
	return text
end

local function robotView(parent: Instance, minerId: string, props: { [string]: any })
	return UiKit.viewport(parent, Models.miner(minerId), props, math.pi)
end

local function faltan(n: number): string
	return "Faltan " .. NumberFormat(n)
end

-- Lo que suma una compra, tal como lo manda el servidor (monedas por minuto), y si casi no ayuda.
local function gainText(gain: number?, weak: boolean?): string
	if not gain then
		return ""
	end
	local n = math.floor(gain)
	if weak then
		return "Casi no suma" .. (if n >= 1 then ": +" .. NumberFormat(n) .. "/min" else "")
	end
	return if n >= 1 then "≈ +" .. NumberFormat(n) .. " monedas/min" else ""
end
local function paintGain(label: TextLabel, text: string, weak: boolean?)
	label.Text = text
	label.TextColor3 = if weak then COLORS.cantAfford else COLORS.soft
	label.Visible = text ~= ""
end

local function at(object: GuiObject, x: number, y: number, w: number, h: number)
	object.AnchorPoint = Vector2.zero
	object.Position = UDim2.fromOffset(x, y)
	object.Size = UDim2.fromOffset(w, h)
end

function RobotShop.create(gui: Instance, callbacks: { request: (string, any?) -> (), buyProduct: (string) -> () })
	local window = UiKit.window(gui, "Miners", "ROBOTS", "robot", COLORS.blue, SIZE, { "ROBOTS", "MINAS" })
	window.ownCompact = true -- trae su versión compacta para móvil (abajo)
	local state: any = nil -- estado del juego (monedas)
	local robo: any = nil -- estado de los robots (MinerService.state)
	local selected: string? = nil
	local pending: { [string]: any } = {} -- dónde se pidió que trabaje, hasta el siguiente estado
	local compactMode = false
	local renderAll: () -> () = function() end -- la de verdad, al final (antes no hay nada que pintar)

	local function coins(): number
		return if state then state.coins or 0 else 0
	end

	------------------------------------------------------------------ REMOTOS
	local workRemote: RemoteFunction? = nil
	local function ask(action: string, arg: any?)
		local remote = workRemote
		if not remote then
			return
		end
		task.spawn(function()
			local ok, result = pcall(function()
				return remote:InvokeServer(action, arg)
			end)
			if ok and action == "State" and type(result) == "table" and not robo then
				robo = result
				renderAll()
			end
		end)
	end
	local function setRobots(packet)
		if type(packet) == "table" and type(packet.robots) == "table" and type(packet.places) == "table" then
			robo = packet
			pending = {}
			renderAll()
		end
	end
	local function hook(child: Instance)
		if child.Name == "RobotWork" and child:IsA("RemoteFunction") and not workRemote then
			workRemote = child
			ask("State") -- por si el primer RobotState llegó antes que la tienda
		elseif child.Name == "RobotState" and child:IsA("RemoteEvent") then
			child.OnClientEvent:Connect(setRobots)
		end
	end
	for _, child in remotes:GetChildren() do
		hook(child)
	end
	remotes.ChildAdded:Connect(hook)

	------------------------------------------------------------------ QUÉ SE ENSEÑA
	-- Robots del estado en el orden de la lista (por zona y rareza); los de Robux al final.
	local function entries()
		local out = {}
		for id, info in (if robo then robo.robots else {}) do
			local def = Miners.byId[id]
			if def then
				table.insert(out, { def = def, info = info })
			end
		end
		table.sort(out, function(a, b)
			local ra, rb = a.def.currency == "robux", b.def.currency == "robux"
			if ra ~= rb then
				return rb
			end
			if a.def.order ~= b.def.order then
				return (a.def.order or 0) < (b.def.order or 0)
			end
			return a.def.id < b.def.id
		end)
		return out
	end
	local function pickDefault(list)
		for _, e in list do
			if e.def.id == selected then
				return
			end
		end
		selected = if list[1] then list[1].def.id else nil
	end
	local function owned(info): boolean
		return info.count + info.stored > 0
	end
	local function full(): boolean
		return robo.used >= robo.slots
	end
	-- Dónde está ahora: "conmigo", una mina (zona o "privada") o "almacen".
	local function placeNow(id: string, info): any
		if pending[id] ~= nil then
			return pending[id]
		elseif info.count == 0 then
			return STORED
		elseif info.followers >= info.count then
			return WITH_ME
		end
		return info.place
	end
	local function placeLabel(place: any): string
		if place == WITH_ME then
			return "Contigo"
		elseif place == STORED then
			return "En el almacén"
		end
		for _, p in robo.places do
			if p.id == place then
				return p.name
			end
		end
		return "Mina"
	end
	-- Lo que impide comprarlo ahora (o nil). Las mismas reglas que el servidor.
	local function blocker(def, info): string?
		if def.currency == "robux" or not info.price then
			return nil
		elseif not info.forSale then
			return "Se compra al abrir la zona " .. def.zone
		elseif full() then
			return "No caben más robots: compra un sitio"
		elseif coins() < info.price then
			local n = info.price - coins()
			return "Te faltan " .. NumberFormat(n) .. (if n == 1 then " moneda" else " monedas")
		end
		return nil
	end

	------------------------------------------------------------------ ACCIONES
	local function shake(a: UiKit.Button?, b: UiKit.Button?)
		if a then
			a.shake()
		end
		if b and b ~= a then
			b.shake()
		end
	end
	-- Comprar: con Robux abre la compra de Roblox; sin sitio, compra un sitio; si no llega, tiembla.
	local function buy(id: string, pressed: UiKit.Button?, other: UiKit.Button?)
		local def, info = Miners.byId[id], robo and robo.robots[id]
		if not def or not info then
			return
		end
		if def.currency == "robux" then
			callbacks.buyProduct(def.id)
		elseif info.price and info.forSale and full() then
			if robo.slotCost and coins() >= robo.slotCost then
				callbacks.request("UpgradeMine", "Slots")
			else
				shake(pressed, other)
			end
		elseif not info.price or blocker(def, info) then
			shake(pressed, other)
		else
			callbacks.request("BuyMiner", def.id)
		end
	end
	local function upgrade(id: string, pressed: UiKit.Button?, other: UiKit.Button?)
		local info = robo and robo.robots[id]
		if not info or not info.upgrade or coins() < info.upgrade then
			shake(pressed, other)
			return
		end
		ask("Upgrade", id)
	end
	-- Flechas de «dónde trabaja»: Contigo y cada mina abierta, en vuelta.
	local function move(id: string, step: number)
		local info = robo and robo.robots[id]
		if not info or not owned(info) then
			return
		end
		local cycle = { WITH_ME }
		for _, p in robo.places do
			table.insert(cycle, p.id)
		end
		local now = placeNow(id, info)
		local index = 0
		for i, place in cycle do
			if place == now then
				index = i
			end
		end
		if index == 0 then
			-- Desde el almacén, [>] lo lleva contigo y [<] a la última mina.
			index = if step > 0 then 0 else 1
		end
		local where = cycle[(index - 1 + step) % #cycle + 1]
		pending[id] = where
		ask("Work", { id = id, where = where })
		renderAll()
	end

	------------------------------------------------------------------ CABECERA
	-- Robots trabajando y monedas, entre el título y la X.
	local function combatWorkshop()
		window.close()
		require(script.Parent.BrainbotController).open()
	end
	local heading=window.header:FindFirstChildWhichIsA("TextLabel")
	if heading then heading.Size=UDim2.fromOffset(220,38) end
	UiKit.button(window.header,{Name="Combate",Size=UDim2.fromOffset(185,46),Position=UDim2.fromOffset(321,4)},"ESPECIALES",COLORS.purple,"bbWorkshop",combatWorkshop)
	local slotsLabel = UiKit.label(window.header, { Size = UDim2.fromOffset(150, 26), Position = UDim2.new(1, -350, 0, 14), TextXAlignment = Enum.TextXAlignment.Right })
	local coinBox = UiKit.box(window.header, { Name = "Monedas", Size = UDim2.fromOffset(124, 36), Position = UDim2.new(1, -180, 0, 9) }, COLORS.well, 17, true)
	local coinIcon = Icons.new(coinBox, "coin", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(-10, -3), ZIndex = 3 })
	local coinText = UiKit.label(coinBox, { Size = UDim2.new(1, -40, 1, -8), Position = UDim2.fromOffset(34, 4), TextXAlignment = Enum.TextXAlignment.Left })
	Filigrana.dial(coinBox, coinIcon, coinText, "r5", 0.26) -- como los diales de la cabina

	------------------------------------------------------------------ FICHA (GRANDE Y COMPACTA)
	local function fichaParts(box: GuiObject)
		local f: any = { box = box }
		f.stage = UiKit.box(box, { Size = UDim2.fromOffset(72, 72) }, COLORS.well, 12)
		f.name = UiKit.label(box, { Size = UDim2.fromOffset(100, 24), TextXAlignment = Enum.TextXAlignment.Left })
		f.kind = UiKit.label(box, { Size = UDim2.fromOffset(100, 18), TextXAlignment = Enum.TextXAlignment.Left }, true)
		f.hint = UiKit.label(box, { Size = UDim2.fromOffset(100, 36), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, true)
		-- Fila «dónde trabaja»: [<] Contigo [>]
		f.where = UiKit.new("Frame", { Name = "Donde", BackgroundTransparency = 1, Size = UDim2.fromOffset(100, 44) }, box)
		f.prev = UiKit.button(f.where, { Name = "Anterior", Size = UDim2.new(0, 44, 1, 0) }, "<", COLORS.blue, nil, function()
			if selected then
				move(selected, -1)
			end
		end)
		f.next = UiKit.button(f.where, { Name = "Siguiente", Size = UDim2.new(0, 44, 1, 0), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0) }, ">", COLORS.blue, nil, function()
			if selected then
				move(selected, 1)
			end
		end)
		local placeBox = UiKit.box(f.where, { Name = "Sitio", Size = UDim2.new(1, -100, 1, 0), Position = UDim2.fromOffset(50, 0) }, COLORS.well, 12, true)
		f.icons = {}
		for _, icon in { "follow", "bag", "mine" } do
			f.icons[icon] = Icons.new(placeBox, icon, { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0, 4, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Visible = false })
		end
		f.place = UiKit.label(placeBox, { Size = UDim2.new(1, -42, 1, -12), Position = UDim2.fromOffset(36, 6), TextWrapped = true })
		-- Encima de cada botón, cuánto suma esa compra (o el aviso de que casi no ayuda).
		f.buyGain = UiKit.label(box, { Name = "SumaComprar", Size = UDim2.fromOffset(100, 16) }, true)
		f.upGain = UiKit.label(box, { Name = "SumaMejorar", Size = UDim2.fromOffset(100, 16) }, true)
		f.buy = UiKit.button(box, { Name = "Comprar", Size = UDim2.fromOffset(100, 48) }, "COMPRAR", COLORS.green, "coin", function()
			if selected then
				buy(selected, f.buy)
			end
		end)
		f.up = UiKit.button(box, { Name = "Mejorar", Size = UDim2.fromOffset(100, 48) }, "MEJORAR", COLORS.orange, "up", function()
			if selected then
				upgrade(selected, f.up)
			end
		end)
		return f
	end

	-- Coloca la ficha y devuelve su alto. En columna (ficha grande y móvil en vertical): robot,
	-- nombre y rareza; debajo el texto, las flechas, COMPRAR y MEJORAR. A lo ancho (móvil en
	-- horizontal): robot y textos a la izquierda, flechas debajo y los botones a la derecha.
	local function placeFicha(f, width: number, column: boolean): number
		at(f.stage, 8, 8, 72, 72)
		local height
		if column then
			local text = width - 96
			at(f.name, 88, 10, text, 24)
			at(f.kind, 88, 40, text, 18)
			at(f.hint, 8, 84, width - 16, 32)
			at(f.where, 8, 120, width - 16, 44)
			at(f.buyGain, 8, 168, width - 16, 16)
			at(f.buy.frame, 8, 186, width - 16, 44)
			at(f.upGain, 8, 234, width - 16, 16)
			at(f.up.frame, 8, 252, width - 16, 44)
			height = 304
		else
			local right = 176
			local text = width - 96 - right - 8
			at(f.name, 88, 8, text, 24)
			at(f.kind, 88, 34, text, 18)
			at(f.hint, 88, 54, text, 32)
			at(f.where, 8, 92, width - right - 24, 48)
			at(f.buyGain, width - 8 - right, 6, right, 16)
			at(f.buy.frame, width - 8 - right, 24, right, 46)
			at(f.upGain, width - 8 - right, 76, right, 16)
			at(f.up.frame, width - 8 - right, 94, right, 46)
			height = 148
		end
		f.buyAt, f.upAt = f.buy.frame.Position, f.up.frame.Position
		f.buyGainAt, f.upGainAt = f.buyGain.Position, f.upGain.Position
		return height
	end

	-- Pinta la ficha del robot elegido.
	local function paintFicha(f)
		local id = selected
		local info = id and robo and robo.robots[id]
		f.box.Visible = info ~= nil
		if not id or not info then
			return
		end
		local def = Miners.byId[id]
		local rarity = Miners.RARITY[def.rarity]
		local mine = owned(info)
		f.name.Text = def.name .. (if mine then "  Nv. " .. info.level else "")
		f.kind.Text = UiKit.upper(rarity.name) .. "  ·  " .. UiKit.upper(Miners.ROLES[def.role].name)
		f.kind.TextColor3 = rarity.color:Lerp(WHITE, 0.35)
		f.stage.BackgroundColor3 = UiKit.tint(rarity.color, 0.6)
		if f.shown ~= id then
			f.shown = id
			if f.view then
				f.view:Destroy()
			end
			f.view, f.spin = robotView(f.stage, id, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
		end
		local why = blocker(def, info)
		f.hint.Text = why or (if def.currency == "robux" and not mine then "Se paga con Robux" else roleText(def))
		f.hint.TextColor3 = if why then COLORS.cantAfford else COLORS.soft

		-- Dónde trabaja (solo si lo tienes).
		f.where.Visible = mine
		if mine then
			local place = placeNow(id, info)
			f.place.Text = placeLabel(place)
			local icon = if place == WITH_ME then "follow" elseif place == STORED then "bag" else "mine"
			for name, object in f.icons do
				object.Visible = name == icon
			end
		end

		-- Comprar (uno más) o el sitio que falta para él.
		local canBuy = (def.currency == "robux" and not mine) or (info.price ~= false and info.price ~= nil)
		f.buy.frame.Visible = canBuy
		if def.currency == "robux" then
			f.buy.setText("COMPRAR")
			f.buy.setColor(COLORS.robux)
		elseif info.price then
			if not info.forSale then
				f.buy.setText("ZONA " .. def.zone)
				f.buy.setColor(COLORS.grey)
			elseif full() then
				if robo.slotCost and coins() >= robo.slotCost then
					f.buy.setText("+1 SITIO " .. NumberFormat(robo.slotCost))
					f.buy.setColor(COLORS.blue)
				else
					f.buy.setText(if robo.slotCost then faltan(robo.slotCost - coins()) else "SIN SITIO")
					f.buy.setColor(COLORS.grey)
				end
			elseif coins() < info.price then
				f.buy.setText(faltan(info.price - coins()))
				f.buy.setColor(COLORS.grey)
			else
				f.buy.setText((if mine then "OTRO " else "COMPRAR ") .. NumberFormat(info.price))
				f.buy.setColor(COLORS.green)
			end
		end

		-- Mejorar (si lo tienes).
		f.up.frame.Visible = mine
		if mine then
			if not info.upgrade then
				f.up.setText("NIVEL MÁXIMO")
				f.up.setColor(COLORS.grey)
			elseif coins() < info.upgrade then
				f.up.setText(faltan(info.upgrade - coins()))
				f.up.setColor(COLORS.grey)
			else
				f.up.setText("MEJORAR " .. NumberFormat(info.upgrade))
				f.up.setColor(COLORS.orange)
			end
		end
		-- Si solo está COMPRAR, va donde MEJORAR (abajo del todo), como en las tarjetas.
		f.buy.frame.Position = if mine then f.buyAt else f.upAt
		f.buyGain.Position = if mine then f.buyGainAt else f.upGainAt
		paintGain(f.buyGain, if canBuy then gainText(info.buyGain, info.buyWeak) else "", info.buyWeak)
		local beside = mine and info.upgrade and info.followers > 0 and info.followers >= info.count
		paintGain(f.upGain, if beside then "Más fuerza a tu lado" elseif mine then gainText(info.upGain, info.upWeak) else "", info.upWeak)
	end

	-- Botón de una tarjeta o fila: texto, color, icono ("coin", "up" o nil) y qué hace.
	local function cardAction(def, info): (string, Color3, string?, string)
		if def.currency == "robux" and not owned(info) then
			return "Robux", COLORS.robux, nil, "buy"
		elseif owned(info) then
			if not info.upgrade then
				return "MÁX", COLORS.grey, nil, "none"
			elseif coins() < info.upgrade then
				return faltan(info.upgrade - coins()), COLORS.grey, "up", "up"
			end
			return NumberFormat(info.upgrade), COLORS.orange, "up", "up"
		elseif not info.price or not info.forSale then
			return if info.price then "Zona " .. def.zone else "—", COLORS.grey, nil, "none"
		elseif coins() < info.price then
			return faltan(info.price - coins()), COLORS.grey, "coin", "buy"
		end
		return NumberFormat(info.price), if full() then COLORS.blue else COLORS.green, "coin", "buy"
	end

	------------------------------------------------------------------ PESTAÑA ROBOTS (GRANDE)
	local robotsPage = window.pages[1]
	local grid = UiKit.grid(robotsPage, { Size = UDim2.new(1, -274, 1, 0) }, CARD)
	local fichaBox = UiKit.box(robotsPage, { Name = "Ficha", Size = UDim2.new(0, 262, 1, 0), Position = UDim2.new(1, -262, 0, 0) }, COLORS.row, 14)
	local ficha = fichaParts(fichaBox)
	placeFicha(ficha, 262, true)
	local empty = UiKit.label(robotsPage, { Size = UDim2.new(1, -300, 0, 60), Position = UDim2.fromOffset(10, 110), Text = "Abre una zona para ver sus robots", TextWrapped = true, TextColor3 = COLORS.soft, Visible = false }, true)

	local cells: { [string]: any } = {}
	local function cellFor(id: string)
		local cell = cells[id]
		if cell then
			return cell
		end
		cell = { id = id }
		cell.frame = UiKit.new("Frame", { Name = id, BackgroundTransparency = 1 }, grid)
		cell.card = UiKit.card(cell.frame, { Size = UDim2.new(1, 0, 0, CARD_HEIGHT) }, function()
			selected = id
			renderAll()
		end)
		cell.view = robotView(cell.card.holder, id, { Size = UDim2.fromScale(1, 1) })
		local function press(button)
			local seen = selected == id -- ya tenía delante su ficha, con el aviso
			selected = id
			local info = robo and robo.robots[id]
			if info then
				local _, _, _, kind = cardAction(Miners.byId[id], info)
				if not seen and ((kind == "buy" and info.buyWeak) or (kind == "up" and info.upWeak)) then
					shake(button) -- casi no suma: primero se ve la ficha; con otro toque se compra
				elseif kind == "buy" then
					buy(id, button, ficha.buy)
				elseif kind == "up" then
					upgrade(id, button, ficha.up)
				else
					shake(button)
				end
			end
			renderAll()
		end
		local function props()
			return { Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT), Position = UDim2.fromOffset(0, CARD_HEIGHT + 6) }
		end
		cell.coin = UiKit.button(cell.frame, props(), "", COLORS.green, "coin", function()
			press(cell.coin)
		end)
		cell.up = UiKit.button(cell.frame, props(), "", COLORS.orange, "up", function()
			press(cell.up)
		end)
		cell.plain = UiKit.button(cell.frame, props(), "", COLORS.grey, nil, function()
			press(cell.plain)
		end)
		cells[id] = cell
		return cell
	end

	local function renderRobotsTab()
		if not robo then
			return
		end
		local list = entries()
		pickDefault(list)
		local used: { [string]: boolean } = {}
		for i, e in list do
			local def, info = e.def, e.info
			local cell = cellFor(def.id)
			used[def.id] = true
			cell.frame.Visible = true
			cell.frame.LayoutOrder = i
			local rarity = Miners.RARITY[def.rarity]
			local locked = not owned(info) and info.price and not info.forSale
			cell.card.setRarity(if def.currency == "robux" then COLORS.gold else rarity.color)
			cell.card.setSelected(selected == def.id)
			cell.card.setLocked(locked == true)
			cell.card.name.Text = def.name
			cell.card.badge.Text = if def.currency == "robux" then "ESPECIAL" else rarity.name
			cell.card.badge.BackgroundColor3 = if def.currency == "robux" then COLORS.gold else rarity.color
			cell.card.badge.TextColor3 = WHITE -- en oscuro, con su borde oscuro, era una mancha
			cell.card.badge.Visible = not locked
			cell.card.count.Text = "x" .. (info.count + info.stored)
			cell.card.count.Visible = owned(info)
			cell.card.corner.Text = "Nv. " .. info.level
			cell.card.corner.Visible = owned(info)
			local text, color, icon = cardAction(def, info)
			local button = if icon == "coin" then cell.coin elseif icon == "up" then cell.up else cell.plain
			for _, b in { cell.coin, cell.up, cell.plain } do
				b.frame.Visible = b == button
			end
			button.setText(text)
			button.setColor(color)
			button.setTextColor(if color == COLORS.grey and icon then COLORS.cantAfford else WHITE)
		end
		for id, cell in cells do
			if not used[id] then
				cell.frame.Visible = false
			end
		end
		empty.Visible = #list == 0
		paintFicha(ficha)
	end

	------------------------------------------------------------------ PESTAÑA MINAS
	-- La misma vista sirve para la ventana grande y para la compacta (narrow: móvil en vertical).
	local function minesView(parent: GuiObject)
		local v: any = { rows = {}, narrow = false }
		v.list = UiKit.grid(parent, { Size = UDim2.fromScale(1, 1) }, Vector2.zero)
		v.list:FindFirstChildOfClass("UIGridLayout"):Destroy()
		v.list:FindFirstChildOfClass("UIPadding"):Destroy()
		UiKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, v.list)
		UiKit.new("UIPadding", { PaddingBottom = UDim.new(0, 8) }, v.list)
		-- Arriba: robots trabajando, botón de un sitio más, los que te acompañan y sus entregas.
		v.info = UiKit.box(v.list, { Name = "Sitios", Size = UDim2.new(1, -12, 0, 108), LayoutOrder = 1 }, COLORS.row, 14)
		v.used = UiKit.label(v.info, { Size = UDim2.new(1, -208, 0, 28), Position = UDim2.fromOffset(12, 10), TextXAlignment = Enum.TextXAlignment.Left })
		v.escorts = UiKit.label(v.info, { Size = UDim2.new(1, -208, 0, 20), Position = UDim2.fromOffset(12, 44), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left }, true)
		v.delivery = UiKit.label(v.info, { Size = UDim2.new(1, -208, 0, 32), Position = UDim2.fromOffset(12, 68), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, true)
		v.slot = UiKit.button(v.info, { Name = "Sitio", Size = UDim2.fromOffset(176, 56), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0) }, "+1 SITIO", COLORS.blue, "robot", function()
			if robo and robo.slotCost and coins() >= robo.slotCost then
				callbacks.request("UpgradeMine", "Slots")
			else
				v.slot.shake()
			end
		end)
		v.gain = UiKit.label(v.info, { Name = "SumaSitio", Size = UDim2.fromOffset(176, 16), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8) }, true)
		local function placeRow(r)
			if v.narrow then
				-- Nombre arriba a todo lo ancho; debajo, robots y monedas por minuto.
				r.frame.Size = UDim2.new(1, -12, 0, 76)
				r.name.Size = UDim2.new(1, -64, 0, 24)
				r.sub.Position = UDim2.fromOffset(56, 44)
				r.sub.Size = UDim2.new(1, -184, 0, 18)
				r.tag.Position = UDim2.new(1, -8, 1, -8)
				r.tag.AnchorPoint = Vector2.new(1, 1)
				r.tag.Size = UDim2.fromOffset(116, 36)
			else
				r.frame.Size = UDim2.new(1, -12, 0, 56)
				r.name.Size = UDim2.new(1, -204, 0, 24)
				r.sub.Position = UDim2.fromOffset(56, 32)
				r.sub.Size = UDim2.new(1, -204, 0, 18)
				r.tag.Position = UDim2.new(1, -8, 0.5, 0)
				r.tag.AnchorPoint = Vector2.new(1, 0.5)
				r.tag.Size = UDim2.fromOffset(132, 40)
			end
		end
		function v.row(key: string)
			local r = v.rows[key]
			if r then
				return r
			end
			local box = UiKit.box(v.list, { Name = "Mina", Size = UDim2.new(1, -12, 0, 56) }, COLORS.row, 12)
			r = { frame = box }
			Icons.new(box, "mine", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(8, 8) })
			r.name = UiKit.label(box, { Size = UDim2.new(1, -204, 0, 24), Position = UDim2.fromOffset(56, 6), TextXAlignment = Enum.TextXAlignment.Left })
			r.sub = UiKit.label(box, { Size = UDim2.new(1, -204, 0, 18), Position = UDim2.fromOffset(56, 32), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left }, true)
			r.tag = UiKit.box(box, { Size = UDim2.fromOffset(132, 40) }, COLORS.grey, 10, true)
			Filigrana.accion(r.tag, 0.36)
			r.tagText = UiKit.label(r.tag, { Size = UDim2.new(1, -28, 1, -14), Position = UDim2.fromOffset(14, 7), ZIndex = 2 })
			placeRow(r)
			v.rows[key] = r
			return r
		end
		function v.layout(narrow: boolean)
			v.narrow = narrow
			v.info.Size = UDim2.new(1, -12, 0, if narrow then 168 else 108)
			for _, l in { v.used, v.escorts, v.delivery } do
				l.Size = UDim2.new(1, if narrow then -24 else -208, 0, l.Size.Y.Offset)
			end
			if narrow then
				at(v.gain, 12, 100, 0, 16)
				v.gain.Size = UDim2.new(1, -24, 0, 16)
				at(v.slot.frame, 12, 116, 0, 46)
				v.slot.frame.Size = UDim2.new(1, -24, 0, 46)
			else
				v.gain.AnchorPoint = Vector2.new(1, 0)
				v.gain.Position = UDim2.new(1, -12, 0, 8)
				v.gain.Size = UDim2.fromOffset(176, 16)
				v.slot.frame.AnchorPoint = Vector2.new(1, 0.5)
				v.slot.frame.Position = UDim2.new(1, -12, 0.5, 0)
				v.slot.frame.Size = UDim2.fromOffset(176, 56)
			end
			for _, r in v.rows do
				placeRow(r)
			end
		end
		function v.render()
			if not robo then
				return
			end
			v.used.Text = string.format("Robots trabajando: %d de %d", robo.used, robo.slots)
			v.escorts.Text = string.format("Te acompañan %d de %d", robo.escorts, robo.maxEscorts)
			local packs = robo.loads or {}
			local n = packs.delivering or 0
			local first = if n > 0 then (if n == 1 then "1 en ruta" else n.." en ruta") else "Venta automática"
			local second = if (packs.units or 0) > 0 then NumberFormat(packs.units).." en mochilas"
				elseif (packs.sold or 0) > 0 then "+"..NumberFormat(packs.sold).." vendidos" else "Cada robot lleva su mochila"
			v.delivery.Text = first .. "  ·  " .. second
			v.delivery.TextColor3 = if n > 0 then COLORS.green else COLORS.soft
			if not robo.slotCost then
				v.slot.setText("NO HAY MÁS")
				v.slot.setColor(COLORS.grey)
			elseif coins() < robo.slotCost then
				v.slot.setText(faltan(robo.slotCost - coins()))
				v.slot.setColor(COLORS.grey)
			else
				v.slot.setText("+1 SITIO " .. NumberFormat(robo.slotCost))
				v.slot.setColor(COLORS.blue)
			end
			-- Con todos los sitios ocupados, lo que sumaría llenar uno más.
			local gain = if robo.slotGain then math.floor(robo.slotGain) else 0
			paintGain(v.gain, if robo.slotWeak then "Otro robot casi no suma" elseif gain >= 1 then "Con otro robot: +" .. NumberFormat(gain) .. "/min" else "", robo.slotWeak)
			local used = {}
			for i, p in robo.places do
				local key = tostring(p.id)
				used[key] = true
				local r = v.row(key)
				r.frame.Visible = true
				r.frame.LayoutOrder = 10 + i
				r.name.Text = p.name
				r.sub.Text = if p.robots == 1 then "1 robot" elseif p.robots == 0 then "Sin robots" else p.robots .. " robots"
				r.tagText.Text = "+" .. NumberFormat(p.perMinute) .. " /min"
				r.tag.BackgroundColor3 = if p.perMinute > 0 then COLORS.green else COLORS.grey
			end
			for key, r in v.rows do
				if not used[key] then
					r.frame.Visible = false
				end
			end
		end
		return v
	end
	local bigMines = minesView(window.pages[2])

	------------------------------------------------------------------ VERSIÓN COMPACTA (MÓVIL)
	-- Como la de DrillShop: si la ventana grande, encogida para caber, deja los botones por debajo
	-- de 44 px reales, se pone esta a pantalla completa y tamaño real. ROBOTS es una lista: arriba
	-- la ficha del robot elegido con sus botones y debajo una fila por robot.
	local cp: any = { rows = {} }
	do
		local root = UiKit.new("Frame", { Name = "Compacta", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, window.frame)
		UiKit.new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, root)
		cp.root = root
		cp.close = UiKit.button(root, { Name = "CerrarCompacta", Size = UDim2.fromOffset(48, 48), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0) }, "X", COLORS.red, nil, function()
			window.close()
		end)
		cp.coinsBox = UiKit.box(root, { Size = UDim2.fromOffset(120, 40) }, COLORS.well, 20, true)
		local coin = Icons.new(cp.coinsBox, "coin", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(6, 6) })
		cp.coins = UiKit.label(cp.coinsBox, { Size = UDim2.new(1, -44, 0, 26), Position = UDim2.fromOffset(38, 7), TextXAlignment = Enum.TextXAlignment.Left })
		Filigrana.dial(cp.coinsBox, coin, cp.coins, "r5", 0.28)
		cp.combat=UiKit.button(root,{Name="Combate",Size=UDim2.fromOffset(130,48)},"ESPECIALES",COLORS.purple,nil,combatWorkshop)
		cp.tabs, cp.pages = {}, {}
		function cp.showPages(index: number)
			for i, page in cp.pages do
				page.Visible = i == index
				cp.tabs[i].setColor(if i == index then COLORS.blue else COLORS.row)
				cp.tabs[i].setTextColor(if i == index then WHITE else COLORS.soft)
			end
		end
		for i, text in { "ROBOTS", "MINAS" } do
			cp.tabs[i] = UiKit.button(root, { Size = UDim2.fromOffset(130, 48) }, text, COLORS.row, nil, function()
				window.setTab(i)
			end)
			cp.pages[i] = UiKit.new("Frame", { Name = "Pagina" .. i, BackgroundTransparency = 1, Visible = false }, root)
		end
		cp.list = UiKit.grid(cp.pages[1], { Size = UDim2.fromScale(1, 1), ScrollBarThickness = 6 }, Vector2.zero)
		cp.list:FindFirstChildOfClass("UIGridLayout"):Destroy()
		cp.list:FindFirstChildOfClass("UIPadding"):Destroy()
		UiKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, cp.list)
		UiKit.new("UIPadding", { PaddingBottom = UDim.new(0, 8) }, cp.list)
		cp.fichaBox = UiKit.box(cp.list, { Name = "Ficha", Size = UDim2.new(1, 0, 0, 298), LayoutOrder = 1 }, COLORS.row, 14)
		cp.ficha = fichaParts(cp.fichaBox)
		cp.mines = minesView(cp.pages[2])

		-- Fila tocable (56 de alto): nombre, nivel o rareza, y precio o mejora a la derecha.
		function cp.row(id: string)
			local r = cp.rows[id]
			if r then
				return r
			end
			local button = UiKit.new("TextButton", { Name = "Fila", Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = COLORS.row, BorderSizePixel = 0 }, cp.list)
			UiKit.new("UICorner", { CornerRadius = UDim.new(0, 12) }, button)
			local stroke = UiKit.new("UIStroke", { Thickness = 2.5, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
			r = {
				frame = button, stroke = stroke,
				name = UiKit.label(button, { Size = UDim2.new(1, -142, 0, 24), Position = UDim2.fromOffset(10, 5), TextXAlignment = Enum.TextXAlignment.Left }),
				sub = UiKit.label(button, { Size = UDim2.new(1, -142, 0, 18), Position = UDim2.fromOffset(10, 31), TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left }, true),
				tag = UiKit.box(button, { Size = UDim2.fromOffset(120, 40), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0) }, COLORS.grey, 10, true),
			}
			Filigrana.accion(r.tag, 0.36)
			r.tagText = UiKit.label(r.tag, { Size = UDim2.new(1, -20, 1, -12), Position = UDim2.fromOffset(10, 6), ZIndex = 2 })
			button.Activated:Connect(function()
				selected = id
				renderAll()
				if not cp.split then cp.list.CanvasPosition = Vector2.zero end
			end)
			cp.rows[id] = r
			return r
		end

		-- Coloca todo según el espacio libre (píxeles reales).
		function cp.arrange(space: Vector2)
			local inner = space.X - 12 - 16
			local top
			if inner >= NARROW then
				-- [ROBOTS][MINAS][monedas] ...... [X]
				local tab = math.min(155,math.floor((inner-48-120-32)/3))
				cp.tabs[1].frame.Position = UDim2.fromOffset(0, 0)
				cp.tabs[2].frame.Position = UDim2.fromOffset(tab + 8, 0)
				cp.combat.frame.Position=UDim2.fromOffset(tab*2+16,0)
				cp.combat.frame.Size=UDim2.fromOffset(tab,48)
				cp.coinsBox.Position = UDim2.fromOffset(tab * 3 + 26, 4)
				for i = 1, 2 do
					cp.tabs[i].frame.Size = UDim2.fromOffset(tab, 48)
				end
				UiKit.even({ cp.tabs[1], cp.tabs[2], cp.combat }, 24)
				top = 56
			else
				-- [monedas] ......... [X]
				-- [ROBOTS][MINAS][ESPECIALES], cada uno según su texto y todos con la misma letra
				cp.coinsBox.Position = UDim2.fromOffset(0, 4)
				local row = { cp.tabs[1], cp.tabs[2], cp.combat }
				local x = 0
				for i, width in UiKit.even(row, 20, inner, 8) do
					row[i].frame.Position = UDim2.fromOffset(x, 56)
					row[i].frame.Size = UDim2.fromOffset(width, 48)
					x += width + 8
				end
				top = 112
			end
			for _, page in cp.pages do
				page.Position = UDim2.fromOffset(0, top)
				page.Size = UDim2.new(1, 0, 1, -top)
			end
			local content = inner - 6 -- menos la barra de la lista
			-- En apaisado el catálogo y la ficha quedan visibles a la vez. La columna conserva la selección al girar.
			local availableY=space.Y-28-top
			cp.split=inner>=546 and availableY>=149
			if cp.split then
				local side=math.clamp(math.floor(inner*.34),184,286)
				local w=inner-side-10
				cp.list.Size=UDim2.new(0,side,1,0)
				cp.list.Position=UDim2.fromOffset(0,0)
				cp.fichaBox.Parent=cp.pages[1]
				cp.fichaBox.Size=UDim2.new(0,w,1,0)
				cp.fichaBox.Position=UDim2.fromOffset(side+10,0)
				local f=cp.ficha
				local function pos(obj,x,y,a,b) obj.Size=UDim2.fromOffset(a,b) obj.Position=UDim2.fromOffset(x,y) end
				local wide=math.clamp(math.floor(w*.40),137,174)
				local left=w-wide-20
				local h=math.min(availableY-5,240)
				local pic=math.clamp(math.floor(math.min(left*.37,h*.39)),55,90)
				pos(f.stage,8,7,pic,pic)
				pos(f.name,14+pic,9,left-pic-8,25)
				pos(f.kind,14+pic,37,left-pic-8,24)
				pos(f.hint,8,pic+11,left,math.clamp(h-pic-60,25,48))
				pos(f.where,8,h-43,left,44)
				pos(f.buyGain,w-wide-8,6,wide,17)
				pos(f.buy.frame,w-wide-8,25,wide,46)
				pos(f.upGain,w-wide-8,h-64,wide,17)
				pos(f.up.frame,w-wide-8,h-45,wide,46)
				f.buyAt,f.upAt=f.buy.frame.Position,f.up.frame.Position
				f.buyGainAt,f.upGainAt=f.buyGain.Position,f.upGain.Position
			else
				cp.list.Size=UDim2.fromScale(1,1)
				cp.fichaBox.Parent=cp.list
				cp.fichaBox.Position=UDim2.fromOffset(0,0)
				cp.fichaBox.Size = UDim2.new(1, 0, 0, placeFicha(cp.ficha, content, content < NARROW))
			end
			for _,r in cp.rows do
				local tag=if cp.split then 87 else 120
				r.tag.Size=UDim2.fromOffset(tag,40)
				r.name.Size=UDim2.new(1,-tag-25,0,24)
				r.sub.Size=UDim2.new(1,-tag-25,0,18)
			end
			cp.mines.layout(content < NARROW)
		end
	end

	local function renderCompactRobots()
		if not robo then
			return
		end
		local list = entries()
		pickDefault(list)
		local used = {}
		for i, e in list do
			local def, info = e.def, e.info
			used[def.id] = true
			local r = cp.row(def.id)
			local tag=if cp.split then 87 else 120
			r.tag.Size=UDim2.fromOffset(tag,40)
			r.name.Size=UDim2.new(1,-tag-25,0,24)
			r.sub.Size=UDim2.new(1,-tag-25,0,18)
			r.frame.Visible = true
			r.frame.LayoutOrder = 10 + i
			local rarity = Miners.RARITY[def.rarity]
			r.name.Text = def.name .. (if owned(info) then "  x" .. (info.count + info.stored) else "")
			r.name.TextColor3 = rarity.color:Lerp(WHITE, 0.35)
			r.sub.Text = if owned(info) then "Nv. " .. info.level else rarity.name
			local text, color = cardAction(def, info)
			r.tagText.Text = text
			r.tag.BackgroundColor3 = color
			r.stroke.Color = if selected == def.id then WHITE else COLORS.ink
			r.stroke.Thickness = if selected == def.id then 4 else 2.5
		end
		for id, r in cp.rows do
			if not used[id] then
				r.frame.Visible = false
			end
		end
		paintFicha(cp.ficha)
	end

	-- Elige versión para el espacio real de pantalla.
	local function applyLayout()
		local wantCompact = window.needsCompact(BUTTON_HEIGHT)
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
	-- Solo con la ventana abierta; al abrirla se pinta con lo último (onTab).
	renderAll = function()
		if not window.frame.Visible then
			return
		end
		if state then
			coinText.Text = NumberFormat(coins())
			cp.coins.Text = NumberFormat(coins())
		end
		if robo then
			slotsLabel.Text = string.format("Robots %d / %d", robo.used, robo.slots)
		end
		if window.tab == 1 then
			if compactMode then
				renderCompactRobots()
			else
				renderRobotsTab()
			end
		elseif compactMode then
			cp.mines.render()
		else
			bigMines.render()
		end
	end
	window.onTab = function(index: number)
		if compactMode then
			cp.showPages(index)
		end
		renderAll()
	end

	-- El robot de la ficha gira despacio mientras la ventana está abierta (PreRender solo entonces).
	local angle = 0
	local spinning: RBXScriptConnection? = nil
	local function step(dt: number)
		angle += dt * SPIN_SPEED
		local f = if compactMode then cp.ficha else ficha
		if f.spin then
			f.spin(angle)
		end
	end
	window.frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.frame.Visible and not spinning then
			spinning = RunService.PreRender:Connect(step)
		elseif not window.frame.Visible and spinning then
			spinning:Disconnect()
			spinning = nil
		end
		if window.frame.Visible then
			applyLayout()
			if not robo then
				ask("State")
			end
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
			renderAll()
		end,
		renderRobots = setRobots,
		renderQuest = function() end, -- antes: tuercas para mejorar; ahora se mejora con monedas
	}
end

return RobotShop
