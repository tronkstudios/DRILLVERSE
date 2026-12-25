-- Tienda de robots (josemi, 25-12: «más fácil e intuitiva y que se guíe al jugador»). Tres pestañas:
--   · MIS ROBOTS: arriba, cuánto ganan entre todos («N monedas por minuto») y TU SIGUIENTE PASO, una
--     sola tarjeta con un solo botón (RobotGuia elige lo que antes se paga). Debajo, una fila por
--     robot: lo que gana él, MEJORAR y CONMIGO / A PICAR.
--     Si aún no tienes ninguno, TU PRIMER AYUDANTE: el robot picando, cargando y vendiendo
--     (EscenaAyudante), lo que cuesta, lo que gana, cuánto te falta y un botón que siempre sirve.
--   · COMPRAR: los robots en venta, el que más conviene primero, con lo que sumaría cada uno, y
--     el botón de un sitio más. Con el equipo lleno, el nuevo releva a otro (arriba dice a quién).
--   · MI MINA: tu mina privada (RobotMina): enviar y recoger, lo que ganan y para qué ahorran.
-- Dónde pica cada uno ya no se elige: van solos a tu mejor mina (Work "mejor"). Solo se elige entre CONMIGO y MI MINA.
--
--   local shop = RobotShop.create(gui, { request = request, buyProduct = buyProduct, hint = hint, ir = ir })
--     hint(true | false): hay (o ya no) un paso fácil que dar, para la etiqueta del botón del HUD.
--     ir("Sell" | "Mine" | "Privada"): viaja al puesto, a picar o a tu mina privada (TravelController.go).
--   shop.render(state)          -- con cada estado del juego (solo usa las monedas)
--   shop.renderRobots(packet)   -- estado de los robots (la tienda ya escucha Remotes.RobotState)
--   shop.renderQuest(quest)     -- se acepta y no hace nada (antes: tuercas)
--   shop.open(1, 2 o 3, id?)    -- abre la ventana en esa pestaña, en la fila de ese robot
--     También se abre tocando a un robot tuyo en el mundo (RobotToque).
--   shop.abrirMina()            -- la pestaña MI MINA; también con Remotes.OpenShop "Miners", "mina" (el taller de la mina)
--
-- Remotos: Remotes.RobotWork (RemoteFunction: "State", "Upgrade" id, "Work" { id, where }, "Relevo" id, "Enviar" { id },
-- "Recoger" { id? }, "Mejores")
-- y Remotes.RobotState (RemoteEvent). Comprar va por Request "BuyMiner" y un sitio más por
-- Request "UpgradeMine" "Slots". El cliente solo pide y dibuja: el servidor lo comprueba todo.
-- Lo que cuesta monedas lleva el precio que ponía el botón (Shared.Compra): si ya no es ese, no se cobra.
--
-- La ventana grande y la de móvil usan las MISMAS piezas: solo cambian de sitio (arrange). Cerrada, la
-- tienda solo guarda el estado; el robot 3D de cada fila se crea una vez.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combate = require(Shared.Config.Combate)
local Fields = require(Shared.Config.Fields)
local Miners = require(Shared.Config.Miners)
local Tutorial = require(Shared.Config.Tutorial)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local RobotGuia = require(Shared.RobotGuia)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)
local Filigrana = require(script.Parent.Filigrana)
local EscenaAyudante = require(script.Parent.EscenaAyudante)
local RobotMina = require(script.Parent.RobotMina)
local RobotToque = require(script.Parent.RobotToque)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 214, 92)
local LEFT = Enum.TextXAlignment.Left

local RobotShop = {}

local SIZE = Vector2.new(880, 430) -- la ventana grande; UiKit la ajusta a la pantalla
local PAGE = Vector2.new(852, 306) -- lo que queda para cada pestaña
local BUTTON_HEIGHT = 44 -- el botón más pequeño de la versión grande
local SPIN_SPEED = 0.9 -- rad/s del robot de la tarjeta
local WITH_ME, BEST = "conmigo", "mejor" -- igual que en MinerService
local WIDE, MEDIUM = 700, 420 -- anchos: ventana grande, móvil tumbado y, por debajo, móvil de pie
local SURE_SECONDS = 4 -- una compra que casi no suma pide un segundo toque
local LOOK_SECONDS = 1 -- con precios recién cambiados, el toque que ya iba de camino no compra
local CALM_SECONDS, QUICK_SECONDS = 0.5, 0.25 -- recién comprado (o mejorado, que se hace de seguido), el segundo toque de un doble toque
local ANSWER_SECONDS = 3 -- lo que se espera la respuesta de una compra antes de dejar pedir otra
local EASY = 0.25 -- se avisa en el HUD si el paso es gratis o cuesta como mucho esta parte de tus monedas

local function money(n: number): string
	return NumberFormat(math.floor(n))
end
local function perMinute(n: number): string
	n = math.floor(n)
	return money(n) .. (if n == 1 then " moneda" else " monedas") .. " por minuto"
end
local function faltan(n: number): string
	return "Faltan " .. NumberFormat(n)
end
-- Lo que hace cada uno cuando va contigo, en cuatro palabras.
local CONTIGO = {
	picador = "Pica más que nadie",
	acarreador = "En la mina da un +%d %%",
	buscador = "Te da más suerte",
	mecanico = "+%d %% a tu taladro",
	especialista = "Triple daño en su zona",
	guardian = if Combate.ON then "Doble daño al luchar" else "Pica a tu lado",
}
local TABS = { "MIS ROBOTS", "COMPRAR", "MI MINA" }
local SHORT = { "ROBOTS", "COMPRAR", "MI MINA" } -- en móvil tumbado
local MINE_TAB = 3
local function roleText(def): string
	local bonus = Miners.ROLES[def.role].bonus
	return string.format(CONTIGO[def.role] or "", bonus and bonus[def.rarity] or 0)
end
local function robotView(parent: Instance, minerId: string)
	return UiKit.viewport(parent, Models.miner(minerId), { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, math.pi)
end
local function at(object: GuiObject, x: number, y: number, w: number, h: number)
	object.AnchorPoint = Vector2.zero
	object.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	object.Size = UDim2.fromOffset(math.floor(w), math.floor(h))
end

function RobotShop.create(gui: Instance, callbacks: { request: (string, any?, any?, any?) -> (), buyProduct: (string) -> (), hint: ((boolean) -> ())?, ir: ((string) -> ())? })
	local window = UiKit.window(gui, "Miners", "ROBOTS", "robot", COLORS.blue, SIZE, TABS)
	window.ownCompact = true -- trae su versión para móvil (abajo)
	local state: any = nil -- estado del juego (monedas)
	local robo: any = nil -- estado de los robots (MinerService.state)
	local pending: { [string]: string } = {} -- «conmigo» o «mejor», hasta que contesta el servidor
	local sure: { [string]: number } = {} -- compras que casi no suman, a la espera del segundo toque
	local moved: { [string]: number } = {} -- compras a las que les ha cambiado el precio: se avisa y se vuelve a pedir
	local fresh: { [string]: number } = {} -- precios que acaban de cambiar a la vista: hasta cuándo hay que mirarlos
	local paying: { [string]: any } = {} -- la petición en marcha de cada compra: se espera su respuesta aunque cambie la ficha
	-- La última compra: cuál, cuándo, en qué punto de la pantalla y hasta cuándo no cuenta otro toque ahí.
	local last = { key = "", at = -math.huge, spot = Vector2.zero, calm = 0 }
	local compactMode = false
	local focus: string? = nil -- robot que se acaba de tocar en el mundo: su fila, a la vista y marcada
	local layout = { band = 0, inside = false, width = PAGE.X, tall = PAGE.Y, free = false, done = false }
	local renderAll: () -> () = function() end -- la de verdad, al final
	local openMine: () -> () = function() end -- también

	local function coins(): number
		return if state then state.coins or 0 else 0
	end
	local function full(): boolean
		return robo.used >= robo.slots
	end
	local function owned(info): boolean
		return info.count + info.stored > 0
	end

	-- Etiqueta del botón ROBOTS: solo si el paso no se come el ahorro para el taladro.
	local hinted = nil
	local function hint()
		if not callbacks.hint or not robo or not state then
			return
		end
		local step = RobotGuia.paso(robo, coins())
		local easy = step.que ~= "tope" and step.falta == 0 and (step.cost or 0) + (step.extra or 0) <= coins() * EASY
		if easy ~= hinted then
			hinted = easy
			callbacks.hint(easy)
		end
	end

	------------------------------------------------------------------ REMOTOS
	local function timed(packet) -- el premio x2 trae lo que le queda: se apunta cuándo acaba
		if type(packet.ventaja) == "table" then
			packet.ventaja.hasta = os.clock() + packet.ventaja.segundos
		end
		return packet
	end
	local workRemote: RemoteFunction? = nil
	local function ask(action: string, arg: any?, failed: (() -> ())?, visto: any?, hecho: any?)
		local remote = workRemote
		if not remote then
			return
		end
		task.spawn(function()
			local ok, result, text, info = pcall(function()
				return remote:InvokeServer(action, arg, visto)
			end)
			if hecho then
				hecho(ok and result == true, text, info)
			end
			if action == "State" then
				if ok and type(result) == "table" and not robo then
					robo = timed(result)
					hint()
					renderAll()
				end
			elseif failed and not (ok and result) then
				failed()
			end
		end)
	end
	-- Subir de nivel se hace de seguido.
	local function rest(): number
		return if string.sub(last.key, 1, 7) == "mejorar" then QUICK_SECONDS else CALM_SECONDS
	end
	-- Lo que cuesta cada botón de comprar.
	local function prices(packet): { [string]: number }
		local out = { sitio = packet.slotCost or nil }
		for id, info in packet.robots do
			out["comprar" .. id], out["mejorar" .. id] = info.price or nil, info.upgrade or nil
		end
		return out
	end
	-- Llega otra ficha con la ventana abierta: un precio que ha cambiado hay que verlo antes de pagarlo, y si cambia por lo
	-- que se acaba de comprar, también se mueve lo que hay bajo el dedo (josemi, 25-12: dos toques a 200 ms, 100 y 1.500).
	local function changed(packet)
		local now = os.clock()
		local mine = now - last.at < ANSWER_SECONDS
		local before = prices(robo)
		for key, price in prices(packet) do
			if before[key] and before[key] ~= price and not (mine and key == last.key and rest() == QUICK_SECONDS) then
				fresh[key] = now + LOOK_SECONDS
			end
		end
		if mine then
			last.calm = now + rest()
		end
	end
	-- «Robots a tope» (premio del Bloque de la Suerte): { mult, segundos } con lo que le queda ahora, o nil.
	local function extra(): any
		local prize = robo and robo.ventaja
		local left = prize and (prize.hasta or 0) - os.clock() or 0
		return if left > 0 then { mult = prize.mult, segundos = left } else nil
	end
	local function extraText(): string?
		local prize = extra()
		return prize and string.format("¡x%g durante %d min!", prize.mult, math.ceil(prize.segundos / 60))
	end
	local function setRobots(packet)
		if type(packet) == "table" and type(packet.robots) == "table" and type(packet.places) == "table" then
			if robo and window.frame.Visible then
				changed(packet)
			end
			robo = timed(packet)
			pending = {}
			hint()
			renderAll()
		end
	end
	local function hook(child: Instance)
		if child.Name == "RobotWork" and child:IsA("RemoteFunction") and not workRemote then
			workRemote = child
			ask("State") -- por si el primer RobotState llegó antes que la tienda
		elseif child.Name == "RobotState" and child:IsA("RemoteEvent") then
			child.OnClientEvent:Connect(setRobots)
		elseif child.Name == "OpenShop" and child:IsA("RemoteEvent") then
			-- El taller de tu mina (GameService). El HUD también oye este aviso y abre la primera pestaña: esto va después.
			child.OnClientEvent:Connect(function(key, tab)
				if key == "Miners" and tab == "mina" then
					task.defer(function()
						openMine()
					end)
				end
			end)
		end
	end
	for _, child in remotes:GetChildren() do
		hook(child)
	end
	remotes.ChildAdded:Connect(hook)

	------------------------------------------------------------------ ACCIONES
	-- Comprar con el precio a la vista. Mientras contesta, los toques de más no piden otra vez. Si el precio ha
	-- cambiado (abrir una parcela los sube todos) no se ha cobrado nada: sale el nuevo, se avisa y hace falta otro toque.
	-- ¿El segundo toque de un doble toque? En el mismo botón o en el que la ficha nueva ha puesto en ese punto.
	local function double(key: string, button): boolean
		local from, size, spot = button.frame.AbsolutePosition, button.frame.AbsoluteSize, last.spot
		return last.calm > os.clock() and (key == last.key or (spot.X >= from.X and spot.Y >= from.Y and spot.X <= from.X + size.X and spot.Y <= from.Y + size.Y))
	end
	local function pay(key: string, price: number, button, send: (any, any) -> ())
		local now = os.clock()
		local stale = state ~= nil and state.zones ~= nil and robo.zones ~= state.zones -- los nuevos vienen de camino
		if paying[key] and paying[key].hasta > now then
			return
		elseif stale or (fresh[key] or 0) > now then
			moved[key] = now + SURE_SECONDS
			button.shake()
			return
		elseif double(key, button) then
			button.shake()
			return
		end
		moved[key] = nil
		local from, size = button.frame.AbsolutePosition, button.frame.AbsoluteSize
		local this = { key = key, at = now, spot = Vector2.new(from.X + size.X / 2, from.Y + size.Y / 2), calm = 0, hasta = now + ANSWER_SECONDS }
		last, paying[key] = this, this
		send({ precio = price }, function(ok, _, info)
			local why = type(info) == "table" and info.motivo
			local done = ok or why == "repetida" -- lo compró un intento anterior
			if done and last.key == key then
				last.calm = os.clock() + rest()
			end
			if paying[key] ~= this then
				return -- contesta a un intento viejo: el de ahora sigue en marcha (josemi, 25-12: salían tres órdenes)
			end
			paying[key] = nil
			if not done then
				this.calm, this.at = 0, -math.huge -- no se ha comprado nada: se puede volver a pedir ya
				button.shake()
				if why == "precio" then
					moved[key] = os.clock() + SURE_SECONDS
				end
			end
			renderAll()
		end)
	end
	local function buySlot(button)
		if robo and robo.slotCost and coins() >= robo.slotCost then
			pay("sitio", robo.slotCost, button, function(visto, hecho)
				visto.sitio = robo.slots + 1 -- cuál se compra
				callbacks.request("UpgradeMine", "Slots", visto, hecho)
			end)
		else
			button.shake()
		end
	end
	-- Una compra que casi no suma pide otro toque. Devuelve true si ya se puede seguir.
	local function certain(key: string, weak: boolean?): boolean
		local left = (sure[key] or 0) - os.clock()
		if weak and left > SURE_SECONDS - QUICK_SECONDS then
			return false -- la pregunta acaba de salir: ese toque aún no la contesta
		elseif not weak or left > 0 then
			sure[key] = nil
			return true
		end
		sure[key] = os.clock() + SURE_SECONDS
		task.delay(SURE_SECONDS + 0.1, function()
			renderAll()
		end)
		return false
	end
	local noRoom = function() end -- enseña el botón de un sitio más (lo pone la pestaña COMPRAR)
	-- Con el equipo lleno y sin mejorar a nadie, uno que no tienes solo se compra para la colección.
	local function shelf(info): boolean
		return full() and not info.swap and not owned(info)
	end
	local function buy(id: string, button)
		local def, info = Miners.byId[id], robo and robo.robots[id]
		if not def or not info then
			return
		elseif def.currency == "robux" then
			callbacks.buyProduct(def.id)
			return
		elseif not info.price or not info.forSale or coins() < info.price then
			button.shake()
			return
		elseif full() and not info.swap and owned(info) then -- con él no se gana más: haría falta otro sitio
			button.shake()
			noRoom()
			return
		elseif not certain("comprar" .. id, info.buyWeak or shelf(info)) then
			button.shake()
		else
			pay("comprar" .. id, info.price, button, function(visto, hecho)
				visto.coleccion = if shelf(info) then true else nil -- irá al almacén: ya lo ha visto y ha tocado dos veces
				visto.tengo = info.count + info.stored -- si un intento anterior ya lo compró, no compra otro
				callbacks.request("BuyMiner", id, visto, hecho)
			end)
		end
		renderAll()
	end
	local function upgrade(id: string, button)
		local info = robo and robo.robots[id]
		if not info or not info.upgrade or coins() < info.upgrade or not certain("mejorar" .. id, info.upWeak) then
			button.shake()
		else
			pay("mejorar" .. id, info.upgrade, button, function(visto, hecho)
				ask("Upgrade", id, nil, visto, hecho)
			end)
		end
		renderAll()
	end
	local function send(id: string, where: string, button)
		if pending[id] then
			return
		end
		pending[id] = where
		ask("Work", { id = id, where = where }, function()
			pending[id] = nil
			button.shake()
			renderAll()
		end)
		renderAll()
	end
	local function deploy(id: string, button)
		local info = robo and robo.robots[id]
		if info and full() and not info.swap then
			button.shake()
			noRoom()
			return
		end
		ask("Relevo", id, function()
			button.shake()
		end)
	end
	local function combatWorkshop()
		window.close()
		require(script.Parent.BrainbotController).open()
	end

	------------------------------------------------------------------ CABECERA
	local heading = window.header:FindFirstChildWhichIsA("TextLabel")
	if heading then
		heading.Size = UDim2.fromOffset(220, 38)
	end
	UiKit.button(window.header, { Name = "Combate", Size = UDim2.fromOffset(185, 46), Position = UDim2.new(1, -384, 0, 4) }, "ESPECIALES", COLORS.purple, "bbWorkshop", combatWorkshop)
	local coinBox = UiKit.box(window.header, { Name = "Monedas", Size = UDim2.fromOffset(124, 36), Position = UDim2.new(1, -180, 0, 9) }, COLORS.well, 17, true)
	local coinIcon = Icons.new(coinBox, "coin", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(-10, -3), ZIndex = 3 })
	local coinText = UiKit.label(coinBox, { Size = UDim2.new(1, -40, 1, -8), Position = UDim2.fromOffset(34, 4), TextXAlignment = LEFT })
	Filigrana.dial(coinBox, coinIcon, coinText, "r5", 0.26) -- como los diales de la cabina

	------------------------------------------------------------------ LISTAS
	local function newList(name: string)
		local page = UiKit.new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
		local list = UiKit.new("ScrollingFrame", {
			Name = "Lista", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
			ScrollBarThickness = 6, ScrollBarImageColor3 = COLORS.soft, ScrollingDirection = Enum.ScrollingDirection.Y, ClipsDescendants = true,
		}, page)
		return { page = page, list = list, rows = {}, width = PAGE.X }
	end
	local mine = newList("MisRobots")
	local sale = newList("Comprar")
	local own = newList("MiMina")

	------------------------------------------------------------------ CUÁNTO GANAN
	local band = UiKit.new("Frame", { Name = "Banda", BackgroundTransparency = 1 }, mine.page)
	local total = { box = UiKit.box(band, { Name = "Total" }, COLORS.well, 14, true) }
	total.icon = Icons.new(total.box, "coin", { Size = UDim2.fromOffset(46, 46), ZIndex = 3 })
	total.amount = UiKit.label(total.box, { Name = "Cantidad", Size = UDim2.fromOffset(100, 40), TextColor3 = GOLD, TextXAlignment = LEFT })
	total.caption = UiKit.label(total.box, { Name = "Unidad", Size = UDim2.fromOffset(100, 20), TextXAlignment = LEFT })
	total.crew = UiKit.label(total.box, { Name = "Trabajan", Size = UDim2.fromOffset(100, 18), TextColor3 = COLORS.soft, TextXAlignment = LEFT }, true)

	------------------------------------------------------------------ TU SIGUIENTE PASO
	local guia = { box = UiKit.box(band, { Name = "Paso" }, UiKit.tint(COLORS.gold, 0.28), 14) }
	guia.stroke = guia.box:FindFirstChildOfClass("UIStroke")
	guia.stroke.Color = COLORS.gold
	guia.stage = UiKit.box(guia.box, { Name = "Foto" }, COLORS.well, 12, true)
	guia.star = Icons.new(guia.stage, "star", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
	guia.room = Icons.new(guia.stage, "robot", { Size = UDim2.fromScale(0.86, 0.86), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
	guia.title = UiKit.label(guia.box, { Name = "Rotulo", Size = UDim2.fromOffset(100, 18), TextColor3 = GOLD, TextXAlignment = LEFT, Text = "TU SIGUIENTE PASO" })
	guia.main = UiKit.label(guia.box, { Name = "Que", Size = UDim2.fromOffset(100, 27), TextXAlignment = LEFT })
	guia.sub = UiKit.label(guia.box, { Name = "Suma", Size = UDim2.fromOffset(100, 18), TextColor3 = COLORS.soft, TextXAlignment = LEFT }, true)
	guia.bar, guia.setBar = Theme.bar(guia.box, { Name = "Ahorro", Size = UDim2.fromOffset(100, 8) }, COLORS.gold)
	local plan: any = nil
	local function follow(button)
		if not plan then
			return
		elseif plan.que == "comprar" then
			buy(plan.id, button)
		elseif plan.que == "mejorar" then
			upgrade(plan.id, button)
		elseif plan.que == "sitio" then
			if plan.falta > 0 then
				button.shake() -- llega para el sitio, pero no para quien lo llena: vacío no gana nada
			else
				buySlot(button)
			end
		elseif plan.que == "sacar" then
			deploy(plan.id, button)
		elseif plan.que == "enviar" then
			ask("Enviar", { id = plan.id }, function()
				button.shake()
			end)
		elseif plan.que == "mover" then
			send(plan.id, BEST, button)
		end
	end
	-- Un botón por dibujo: UiKit fija el icono al crearlo.
	guia.buttons = {}
	for name, look in {
		comprar = { "coin", COLORS.green }, mejorar = { "up", COLORS.orange }, sitio = { "robot", COLORS.blue },
		sacar = { "mine", COLORS.green }, mover = { "mine", COLORS.green }, enviar = { "mine", COLORS.green },
	} do
		local button
		button = UiKit.button(guia.box, { Name = "Hacer_" .. name, Size = UDim2.fromOffset(176, 56), Visible = false }, "", look[2], look[1], function()
			follow(button)
		end)
		guia.buttons[name] = { button = button, color = look[2] }
	end
	guia.buttons.sacar.button.frame:SetAttribute("Tutorial", "robotTrabajar")
	guia.buttons.mejorar.button.frame:SetAttribute("Tutorial", "robotMejorar")

	------------------------------------------------------------------ TU PRIMER AYUDANTE
	-- Aún sin robots: en vez de «0 monedas por minuto» y un hueco, el robot haciendo su trabajo y un botón que
	-- siempre sirve. Qué toca (comprar, vender la mochila o ir a picar) y cuánto falta sale de Tutorial.ahorro,
	-- la misma cuenta que la guía, con las monedas de ahora mismo: así las dos dicen siempre lo mismo.
	local first: any = { box = UiKit.box(mine.page, { Name = "Primero", Visible = false }, UiKit.tint(COLORS.gold, 0.28), 14) }
	first.box:FindFirstChildOfClass("UIStroke").Color = COLORS.gold
	first.stage = UiKit.box(first.box, { Name = "Escena", ClipsDescendants = true }, Color3.fromRGB(126, 208, 255), 12, true)
	UiKit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 176, 214)) }, first.stage)
	first.title = UiKit.label(first.box, { Name = "Rotulo", Size = UDim2.fromOffset(100, 22), TextColor3 = GOLD, TextXAlignment = LEFT, Text = "TU PRIMER AYUDANTE" })
	first.name = UiKit.label(first.box, { Name = "Quien", Size = UDim2.fromOffset(100, 32), TextXAlignment = LEFT })
	first.gain = UiKit.label(first.box, { Name = "Ganara", Size = UDim2.fromOffset(100, 22), TextColor3 = GOLD, TextXAlignment = LEFT })
	first.what = UiKit.label(first.box, { Name = "Explica", Size = UDim2.fromOffset(100, 20), TextXAlignment = LEFT, TextWrapped = true }, true)
	first.saved = UiKit.label(first.box, { Name = "Llevas", Size = UDim2.fromOffset(100, 20), TextXAlignment = LEFT })
	first.bar, first.setBar = Theme.bar(first.box, { Name = "Ahorro", Size = UDim2.fromOffset(100, 14) }, COLORS.gold)
	first.bar:FindFirstChild("Fill").ZIndex = 3
	first.bagFill = UiKit.new("Frame", { Name = "Mochila", Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.blue, BorderSizePixel = 0 }, first.bar)
	UiKit.new("UICorner", { CornerRadius = UDim.new(1, 0) }, first.bagFill)
	first.help = UiKit.label(first.box, { Name = "Falta", Size = UDim2.fromOffset(100, 20), TextXAlignment = LEFT }, true)
	first.buttons = {}
	for name, look in { comprar = { "coin", COLORS.green }, vender = { "sell", COLORS.blue }, picar = { "drill", COLORS.blue } } do
		local button
		button = UiKit.button(first.box, { Name = "Hacer_" .. name, Size = UDim2.fromOffset(200, 60), Visible = false }, "", look[2], look[1], function()
			if name == "comprar" then
				buy(first.id, button)
				return
			end
			window.close()
			if callbacks.ir then
				callbacks.ir(if name == "vender" then "Sell" else "Mine")
			end
		end)
		first.buttons[name] = button
	end
	first.buttons.comprar.frame:SetAttribute("Tutorial", "robotComprar")

	-- Escena a la izquierda y datos a la derecha; en móvil de pie, encima y debajo. Las letras grandes si caben;
	-- si no, las pequeñas y fuera lo que menos falta hace.
	local ORDER = { "title", "name", "gain", "what", "saved", "bar", "help", "button" }
	local BIG = { title = 22, name = 32, gain = 23, what = 40, saved = 20, bar = 14, help = 20, button = 60 }
	local SMALL = { title = 17, name = 25, gain = 19, what = 18, saved = 18, bar = 9, help = 18, button = 48 }
	local STACK = 290 -- con menos alto, la escena arriba dejaba el botón fuera (josemi, 25-12: se veían 7 de sus 48 px)
	first.wide, first.sight, first.brief, first.merged = 300, 300, false, false -- hasta el primer reparto
	local function placeFirst()
		local w, h = layout.width, layout.tall - 6
		at(first.box, 0, 0, w, h)
		local x, y, wide, tall = 0, 0, w, h
		if w >= 480 or h < STACK then
			local stage = math.floor(w * (if w < 480 then 0.4 elseif h >= 200 then 0.53 else 0.44))
			at(first.stage, 8, 8, stage - 8, h - 16)
			first.sight = stage - 8
			x, wide = stage + 14, w - stage - 26
		else
			local stage = math.floor(math.clamp(h * 0.42, 110, 250))
			at(first.stage, 8, 8, w - 16, stage)
			first.sight = w - 16
			x, y, wide, tall = 12, stage + 8, w - 24, h - stage - 8
		end
		local out: { [string]: boolean } = {}
		local sizes, used = BIG, 0
		local function measure()
			used = 0
			for _, key in ORDER do
				used += if out[key] then 0 else sizes[key] + 3
			end
			return used <= tall - 14
		end
		if not measure() then
			sizes = SMALL
			-- El botón entra siempre entero: por el camino se cae lo que menos falta hace.
			for _, key in { "", "what", "title", "help", "bar", "gain", "saved", "name" } do
				out[key] = key ~= ""
				if measure() then
					break
				end
			end
		end
		first.brief = sizes == SMALL
		first.wide = wide
		first.merged = out.help == true -- sin sitio para dos líneas: cuánto llevas y cuánto falta, en una
		local gap = math.clamp((tall - 14 - used) / #ORDER, 0, 9)
		y += math.floor((tall - used - gap * (#ORDER - 1)) / 2)
		for _, key in ORDER do
			local tallness = sizes[key]
			if key == "button" then
				for _, b in first.buttons do
					at(b.frame, x, y, wide, tallness)
				end
			else
				first[key].Visible = not out[key]
				if out[key] then
					continue
				end
				at(first[key], x, y, wide, tallness)
			end
			y += tallness + 3 + gap
		end
		if first.scene then
			first.scene.fit(first.sight)
		end
	end

	-- step = el paso de RobotGuia (comprar el primero: id, cost, gain).
	local function renderFirst(step)
		local def = Miners.byId[step.id]
		local price, gain = step.cost, math.max(1, math.floor(step.gain or 0))
		local saving = Tutorial.ahorro(state or {}, price, if state then Tutorial.valorMochila(state, Formulas.SHINY_MULTIPLIER) else 0)
		if first.id ~= step.id then
			first.id = step.id
			if first.scene then
				first.scene.destroy()
			end
			first.scene = EscenaAyudante.new(first.stage, step.id, gain)
			first.scene.fit(first.sight)
		end
		first.scene.sale(gain)
		first.name.Text = def.name
		first.gain.Text = if moved["comprar" .. step.id] then "¡Ha cambiado de precio!" else (if first.wide >= 270 then "Gana unas " else "Unas ") .. perMinute(gain)
		first.what.Text = if first.brief then "Pica, carga y vende solo" else "Pica, carga y vende solo mientras tú juegas."
		local missing = if saving.que == "comprar" then "¡Ya puedes comprarlo!"
			elseif saving.que == "vender" and saving.llega then "Vende tu mochila y te llega"
			elseif saving.que == "vender" then "Mochila llena: vende y sigue"
			elseif saving.con > saving.tengo then "Con tu mochila te faltan " .. NumberFormat(saving.faltan)
			elseif saving.faltan == 1 then "Te falta 1 moneda"
			else "Te faltan " .. NumberFormat(saving.faltan) .. " monedas"
		first.help.Text = missing
		first.saved.Text = if first.merged and saving.que ~= "comprar" then (if first.wide < 250 then "" else NumberFormat(coins()) .. " de " .. NumberFormat(price) .. " · ") .. missing
			else "Tienes " .. NumberFormat(math.min(coins(), price)) .. " de " .. NumberFormat(price)
		first.setBar(saving.tengo)
		first.bagFill.Size = UDim2.fromScale(saving.con, 1)
		for name, b in first.buttons do
			b.frame.Visible = name == saving.que
		end
		first.buttons.comprar.setText("COMPRAR " .. NumberFormat(price))
		first.buttons.vender.setText("VENDER")
		first.buttons.picar.setText("A PICAR")
	end
	local function hideFirst()
		first.box.Visible = false
		if first.scene then -- ya tiene uno de verdad: la escena no vuelve a hacer falta
			first.scene.destroy()
			first.scene, first.id = nil, nil
		end
	end

	local function paintNext()
		plan = RobotGuia.paso(robo, coins())
		local info = plan.id and robo.robots[plan.id]
		local def = plan.id and Miners.byId[plan.id]
		local name = def and def.name or ""
		local gain = plan.gain and "+" .. perMinute(plan.gain) or ""
		local main, sub, text = "", gain, ""
		if plan.que == "comprar" then
			main = if plan.primero then "Compra tu primer robot" else "Compra a " .. name
			text = "COMPRAR " .. NumberFormat(plan.cost)
		elseif plan.que == "mejorar" then
			main, text = "Mejora a " .. name, "MEJORAR " .. NumberFormat(plan.cost)
		elseif plan.que == "sitio" then
			main, text = if def then "Sitio para " .. name else "Haz sitio para otro robot", "+1 SITIO " .. NumberFormat(plan.cost)
			if plan.extra > 0 then
				sub = "+" .. money(plan.gain) .. " al minuto por " .. NumberFormat(plan.cost + plan.extra) -- los dos juntos
			end
		elseif plan.que == "sacar" then
			main, sub, text = name .. " está parado", if (plan.gain or 0) >= 1 then gain else "Ponlo a ganar monedas", "A TRABAJAR"
		elseif plan.que == "mover" then
			main, sub, text = "Mueve a " .. name, "Gana más en tu mejor mina", "LLEVARLO"
		elseif plan.que == "enviar" then
			main, text = name .. ", a tu mina", "ENVIAR"
		elseif plan.zona then
			main = "¡Tus robots van a tope!"
			sub = (if layout.width >= MEDIUM then "Ganarán más al abrir " else "Abre ") .. (Fields[plan.zona] and Fields[plan.zona].name or "otra parcela")
		else
			main, sub = "¡Tus robots van a tope!", "Ya no se puede ganar más"
		end
		if moved[if plan.que == "sitio" then "sitio" else plan.que .. (plan.id or "")] then
			sub = "Ha cambiado de precio. Toca otra vez"
		end
		guia.main.Text, guia.sub.Text = main, sub
		for key, b in guia.buttons do
			b.button.frame.Visible = key == plan.que
			if key == plan.que then
				b.button.setText(if plan.falta > 0 then faltan(plan.falta) else text)
				b.button.setColor(if plan.falta > 0 then COLORS.grey else b.color)
			end
		end
		guia.title.Text = if plan.falta > 0 then "AHORRA PARA ESTO" elseif plan.que == "tope" then "¡MUY BIEN!" else "TU SIGUIENTE PASO"
		guia.bar.Visible = plan.falta > 0
		if plan.falta > 0 then
			guia.setBar(coins() / (plan.cost + (plan.extra or 0)))
		end
		guia.stroke.Thickness = if plan.falta == 0 and plan.que ~= "tope" then 4 else 3
		guia.stroke.Color = if plan.falta == 0 and plan.que ~= "tope" then GOLD else COLORS.ink
		-- Su retrato: el robot del que se habla, o un dibujo.
		guia.star.Visible = plan.que == "tope"
		guia.room.Visible = plan.que == "sitio" and not info
		guia.stage.BackgroundColor3 = if info then UiKit.tint(Miners.RARITY[def.rarity].color, 0.6) else COLORS.well
		if guia.shown ~= plan.id then
			guia.shown = plan.id
			if guia.view then
				guia.view:Destroy()
				guia.view, guia.spin = nil, nil
			end
			if plan.id then
				guia.view, guia.spin = robotView(guia.stage, plan.id)
			end
		end
	end

	-- Banda de arriba según el ancho: en una línea, o el total encima y el paso debajo. Devuelve su alto.
	-- Sin nada que pulsar (layout.free) el texto ocupa el sitio del botón.
	local function placeBand(w: number): number
		total.caption.Visible = w >= WIDE or w < MEDIUM -- en móvil tumbado, cifra y unidad van juntas
		total.crew.TextXAlignment = if w >= WIDE or w < MEDIUM then LEFT else Enum.TextXAlignment.Right
		if w >= WIDE then
			local left = math.floor(math.clamp(w * 0.34, 200, 300) - math.max(0, 800 - w) * 0.4)
			local wide = w - left - 8
			at(total.box, 0, 0, left, 92)
			at(total.icon, 8, 8, 46, 46)
			at(total.amount, 60, 3, left - 68, 40)
			at(total.caption, 60, 42, left - 68, 20)
			at(total.crew, 60, 66, left - 68, 18)
			local button, pic = 186, 72
			local x = pic + 18
			local text = wide - x - (if layout.free then 10 else button + 18)
			at(guia.box, left + 8, 0, wide, 92)
			at(guia.stage, 10, (92 - pic) / 2, pic, pic)
			at(guia.title, x, 8, text, 18)
			at(guia.main, x, 27, text, 27)
			at(guia.sub, x, 55, text, 18)
			at(guia.bar, x, 77, text, 7)
			for _, b in guia.buttons do
				at(b.button.frame, wide - button - 10, 18, button, 56)
			end
			return 92
		elseif w >= MEDIUM then
			local crew = math.max(math.floor(w * 0.36), 186)
			local text = w - 74 - (if layout.free then 10 else 158)
			at(total.box, 0, 0, w, 42)
			at(total.icon, 6, 3, 36, 36)
			at(total.amount, 48, 7, w - crew - 60, 28)
			at(total.crew, w - crew - 8, 12, crew, 18)
			at(guia.box, 0, 48, w, 74)
			at(guia.stage, 8, 9, 56, 56)
			at(guia.title, 74, 6, text, 17)
			at(guia.main, 74, 23, text, 22)
			at(guia.sub, 74, 45, text, 17)
			at(guia.bar, 74, 63, text, 6)
			for _, b in guia.buttons do
				at(b.button.frame, w - 150, 13, 142, 48)
			end
			return 122
		end
		at(total.box, 0, 0, w, 72)
		at(total.icon, 8, 13, 46, 46)
		at(total.amount, 60, 5, w - 68, 28)
		at(total.caption, 60, 32, w - 68, 18)
		at(total.crew, 60, 50, w - 68, 17)
		at(guia.box, 0, 80, w, if layout.free then 80 else 134)
		at(guia.stage, 8, 8, 64, 64)
		at(guia.title, 80, 7, w - 88, 17)
		at(guia.main, 80, 25, w - 88, 24)
		at(guia.sub, 80, 49, w - 88, 17)
		at(guia.bar, 80, 69, w - 88, 7)
		for _, b in guia.buttons do
			at(b.button.frame, 8, 80, w - 16, 46)
		end
		return if layout.free then 160 else 214
	end
	-- El total y el siguiente paso, siempre a la vista; si no dejan sitio a las filas, van con ellas.
	local function fitBand()
		placeFirst()
		local tall = placeBand(layout.width)
		layout.band, layout.inside = tall, layout.tall - tall < 140
		band.Parent = if layout.inside then mine.list else mine.page
		at(band, 0, 0, layout.width, tall)
		mine.list.Position = UDim2.fromOffset(0, if layout.inside then 0 else tall + 8)
		mine.list.Size = UDim2.new(1, 0, 1, if layout.inside then 0 else -tall - 8)
	end

	------------------------------------------------------------------ FILAS
	local function newRow(view, id: string)
		local row: any = { id = id }
		row.frame = UiKit.box(view.list, { Name = "Fila", Size = UDim2.fromOffset(300, 68) }, COLORS.row, 14)
		row.stage = UiKit.box(row.frame, { Name = "Foto", Size = UDim2.fromOffset(56, 56) }, COLORS.well, 12, true)
		robotView(row.stage, id)
		row.name = UiKit.label(row.frame, { Name = "Nombre", Size = UDim2.fromOffset(100, 24), TextXAlignment = LEFT })
		row.line = UiKit.label(row.frame, { Name = "Gana", Size = UDim2.fromOffset(100, 19), TextXAlignment = LEFT }, true)
		row.more = UiKit.label(row.frame, { Name = "Detalle", Size = UDim2.fromOffset(100, 17), TextColor3 = COLORS.soft, TextXAlignment = LEFT }, true)
		row.inMine = UiKit.tag(row.frame, { Name = "EnMina", ZIndex = 4, TextSize = 12, Size = UDim2.fromOffset(0, 18), Position = UDim2.fromOffset(4, 46), Visible = false }, "MINA", COLORS.gold, true)
		row.buttons = {}
		view.rows[id] = row
		return row
	end
	local function addButton(row, key: string, text: string, color: Color3, icon: string?, run: (any) -> ())
		local button
		button = UiKit.button(row.frame, { Name = key, Size = UDim2.fromOffset(120, 48) }, text, color, icon, function()
			run(button)
		end)
		row.buttons[key] = button
		return button
	end
	local function show(row, visible: { [string]: boolean })
		for key, button in row.buttons do
			button.frame.Visible = visible[key] == true
		end
	end
	local function rarityOf(def)
		return Miners.RARITY[def.rarity]
	end
	-- El que acabas de tocar en el mundo: su fila a la vista y con el borde de oro un momento.
	local function mark(view, used: { [string]: boolean })
		local chosen = focus and used[focus] and view.rows[focus]
		focus = nil
		if chosen then
			view.list.CanvasPosition = Vector2.new(0, math.max(0, chosen.frame.Position.Y.Offset - 8))
			local stroke = chosen.frame:FindFirstChildOfClass("UIStroke")
			stroke.Color, stroke.Thickness = GOLD, 5
			task.delay(2.5, function()
				stroke.Color, stroke.Thickness = COLORS.ink, 3
			end)
		end
	end

	-- Fila de un robot tuyo: MEJORAR (o A TRABAJAR) y CONMIGO / A PICAR.
	local function mineRow(id: string)
		local row = mine.rows[id]
		if row then
			return row
		end
		row = newRow(mine, id)
		addButton(row, "Mejorar", "", COLORS.orange, "up", function(b)
			upgrade(id, b)
		end)
		addButton(row, "Trabajar", "A TRABAJAR", COLORS.green, "mine", function(b)
			deploy(id, b)
		end)
		addButton(row, "Conmigo", "CONMIGO", COLORS.blue, "follow", function(b)
			send(id, WITH_ME, b)
		end)
		addButton(row, "Picar", "A PICAR", COLORS.green, "mine", function(b)
			send(id, BEST, b)
		end)
		addButton(row, "Cambiar", "CAMBIAR", COLORS.purple, "bbWorkshop", combatWorkshop)
		return row
	end
	local function placeMine(row, w: number): number
		if w >= 510 then -- con menos, los dos botones al lado dejaban las letras en 8 px
			local side = if w >= WIDE then 150 else 98
			local main = if w >= WIDE then 186 else 134
			local pic = if w >= WIDE then 56 else 46
			local text = w - pic - 14 - side - main - 22
			at(row.stage, 6, (68 - pic) / 2, pic, pic)
			at(row.name, pic + 14, 6, text, 24)
			at(row.line, pic + 14, 29, text, 19)
			at(row.more, pic + 14, 47, text, 17)
			for key, b in row.buttons do
				if key == "Mejorar" or key == "Trabajar" then
					at(b.frame, w - side - main - 14, 10, main, 48)
				else
					at(b.frame, w - side - 8, 10, side, 48)
				end
			end
			return 68
		end
		at(row.stage, 6, 8, 56, 56)
		at(row.name, 69, 7, w - 75, 24)
		at(row.line, 69, 31, w - 75, 19)
		at(row.more, 69, 50, w - 75, 17)
		local side = math.floor((w - 24) * 0.43)
		for key, b in row.buttons do
			if key == "Mejorar" or key == "Trabajar" then
				at(b.frame, 8, 72, w - 24 - side, 46)
			else
				at(b.frame, w - 8 - side, 72, side, 46)
			end
		end
		return 126
	end

	local hello = UiKit.label(mine.list, { Name = "SinRobots", Text = "Los robots pican y venden solos mientras tú juegas.", TextWrapped = true, TextColor3 = COLORS.soft, Size = UDim2.fromOffset(300, 48), Visible = false }, true)

	-- Coloca las filas (y devuelve lo que ocupan) en una o dos columnas.
	local function pour(view, list, x: number, y: number, w: number, place): number
		local columns = if view == sale then math.max(1, math.floor((w + 8) / 308)) else 1
		local cell = math.floor((w - (columns - 1) * 8) / columns)
		local tall = 0
		for i, row in list do
			local column = (i - 1) % columns
			if column == 0 and i > 1 then
				y += tall + 8
			end
			tall = place(row, cell)
			at(row.frame, x + column * (cell + 8), y, cell, tall)
		end
		return y + tall + 8
	end

	local function renderMine()
		if not robo then
			return
		end
		local step = RobotGuia.paso(robo, coins())
		local none = step.primero == true and not robo.helper
		first.box.Visible, band.Visible, mine.list.Visible = none, not none, not none
		if none then
			renderFirst(step)
			return
		end
		hideFirst()
		-- Cuánto ganan entre todos.
		total.amount.Text = if total.caption.Visible then money(robo.total or 0) else perMinute(robo.total or 0)
		total.caption.Text = (if robo.total == 1 then "moneda" else "monedas") .. " por minuto"
		total.crew.Text = extraText() or string.format("Robots %d de %d", robo.used, robo.slots)
			.. (if robo.escorts > 0 then " · " .. robo.escorts .. " contigo" else "")
		total.crew.TextColor3 = if extra() then GOLD else COLORS.soft
		paintNext()
		if layout.free ~= (plan.que == "tope") then
			layout.free = plan.que == "tope"
			fitBand()
		end

		local list = {}
		for id, info in robo.robots do
			if owned(info) and Miners.byId[id] then
				table.insert(list, { id = id, info = info, def = Miners.byId[id] })
			end
		end
		table.sort(list, function(a, b)
			if (a.info.perMinute or 0) ~= (b.info.perMinute or 0) then
				return (a.info.perMinute or 0) > (b.info.perMinute or 0)
			end
			return (a.def.order or 0) < (b.def.order or 0)
		end)
		local rows, used = {}, {}
		for _, e in list do
			local id, info, def = e.id, e.info, e.def
			local row = mineRow(id)
			used[id] = true
			row.stage.BackgroundColor3 = UiKit.tint(rarityOf(def).color, 0.6)
			row.name.Text = def.name .. (if info.count + info.stored > 1 then " x" .. info.count + info.stored else "") .. " · Nv. " .. info.level
			local where = pending[id]
			local with = if where then where == WITH_ME else info.count > 0 and info.followers >= info.count
			local parked = info.count == 0
			local rests = parked and full() and not info.swap -- los que pican ganan más que él: descansa
			if rests then
				row.line.Text, row.line.TextColor3 = "Descansa en el almacén", COLORS.soft
				row.more.Text = "Haz sitio para que trabaje"
			elseif parked then
				row.line.Text, row.line.TextColor3 = "Parado en el almacén", COLORS.cantAfford
				row.more.Text = "Ganaría " .. perMinute(info.workGain or info.each or 0)
			elseif with then
				row.line.Text, row.line.TextColor3 = "Va contigo y pica a tu lado", Color3.fromRGB(130, 200, 255)
				row.more.Text = roleText(def)
			else
				row.line.Text, row.line.TextColor3 = "Gana " .. perMinute(info.perMinute or 0), GOLD
				row.more.Text = if not info.upgrade then "Ya no puede mejorar más"
					elseif moved["mejorar" .. id] then "Precio nuevo. Toca otra vez"
					elseif sure["mejorar" .. id] then "Casi no suma. Toca otra vez"
					elseif (info.upGain or 0) >= 1 then "Al mejorar, +" .. money(info.upGain) .. " más" else "Mejorarlo casi no suma"
			end
			row.more.TextColor3 = if sure["mejorar" .. id] or moved["mejorar" .. id] then COLORS.cantAfford else COLORS.soft
			row.inMine.Visible = (info.mina or 0) > 0
			show(row, { Mejorar = not parked, Trabajar = parked, Conmigo = not parked and not with, Picar = not parked and with })
			row.buttons.Trabajar.setColor(if rests then COLORS.grey else COLORS.green)
			local up = row.buttons.Mejorar
			if not info.upgrade then
				up.setText("MÁXIMO")
				up.setColor(COLORS.grey)
			elseif coins() < info.upgrade then
				up.setText(faltan(info.upgrade - coins()))
				up.setColor(COLORS.grey)
			else
				up.setText(if sure["mejorar" .. id] then "¿SEGURO?" else "MEJORAR " .. NumberFormat(info.upgrade))
				up.setColor(COLORS.orange)
			end
			table.insert(rows, row)
		end
		local helper = robo.helper
		if helper then
			local row = mineRow(helper.id)
			used[helper.id] = true
			row.name.Text = helper.name
			row.stage.BackgroundColor3 = UiKit.tint(COLORS.purple, 0.6)
			row.line.Text, row.line.TextColor3 = "Gana " .. perMinute(helper.perMinute), GOLD
			row.more.Text = "Ayudante especial"
			show(row, { Cambiar = true })
			table.insert(rows, row)
		end
		for id, row in mine.rows do
			row.frame.Visible = used[id] == true
		end
		hello.Visible = #rows == 0
		local top = if layout.inside then layout.band + 8 else 0
		local bottom = pour(mine, rows, 0, top, mine.width, placeMine)
		if #rows == 0 then
			at(hello, 8, top + 8, mine.width - 16, 48)
			bottom = top + 64
		end
		mine.list.CanvasSize = UDim2.fromOffset(0, bottom)
		mark(mine, used)
	end

	------------------------------------------------------------------ COMPRAR
	local strip = { box = UiKit.box(sale.list, { Name = "Sitios" }, COLORS.well, 14, true) }
	strip.icon = Icons.new(strip.box, "robot", { Size = UDim2.fromOffset(40, 40) })
	strip.text = UiKit.label(strip.box, { Name = "Caben", Size = UDim2.fromOffset(100, 24), TextXAlignment = LEFT })
	strip.sub = UiKit.label(strip.box, { Name = "SumaSitio", Size = UDim2.fromOffset(100, 17), TextColor3 = COLORS.soft, TextXAlignment = LEFT }, true)
	strip.button = UiKit.button(strip.box, { Name = "Sitio", Size = UDim2.fromOffset(170, 46) }, "+1 SITIO", COLORS.blue, "robot", function()
		buySlot(strip.button)
	end)
	noRoom = function()
		window.setTab(2)
		sale.list.CanvasPosition = Vector2.zero
		strip.button.shake()
	end

	local function saleRow(id: string)
		local row = sale.rows[id]
		if row then
			return row
		end
		row = newRow(sale, id)
		local def = Miners.byId[id]
		addButton(row, "Comprar", "", COLORS.green, if def.currency == "robux" then nil else "coin", function(b)
			buy(id, b)
		end)
		row.best = UiKit.tag(row.frame, { Name = "Mejor", ZIndex = 4, TextSize = 12, Size = UDim2.fromOffset(0, 18), Position = UDim2.fromOffset(4, 46), Visible = false }, "EL MEJOR", COLORS.gold, true)
		return row
	end
	local function placeSale(row, w: number): number
		local button = math.clamp(math.floor(w * 0.37), 110, 156)
		if w < 340 then -- el nombre, a lo ancho; el botón, debajo
			at(row.stage, 6, 11, 56, 56)
			at(row.name, 70, 6, w - 78, 21)
			at(row.line, 70, 32, w - 70 - button - 12, 19)
			at(row.more, 70, 51, w - 70 - button - 12, 17)
			at(row.buttons.Comprar.frame, w - button - 6, 28, button, 45)
			return 78
		end
		at(row.stage, 6, 7, 56, 56)
		at(row.name, 70, 6, w - 70 - button - 14, 23)
		at(row.line, 70, 29, w - 70 - button - 14, 19)
		at(row.more, 70, 47, w - 70 - button - 14, 17)
		at(row.buttons.Comprar.frame, w - button - 8, 11, button, 48)
		return 70
	end

	local function renderSale()
		if not robo then
			return
		end
		local plan2 = RobotGuia.paso(robo, coins())
		local free = robo.slots - robo.used
		local columns = math.max(1, math.floor((sale.width + 8) / 308)) -- como pour
		local roomy = (sale.width - (columns - 1) * 8) / columns >= 400
		strip.text.Text = if free <= 0 then "Equipo completo" elseif free == 1 then "Cabe 1 robot más" else "Caben " .. free .. (if sale.width >= MEDIUM then " robots más" else " más")
		strip.sub.Text = if free > 0 then "Tienes " .. robo.used .. " de " .. robo.slots
			elseif sale.width >= WIDE then "Un robot mejor releva a otro y hereda su nivel"
			elseif sale.width >= MEDIUM then "Uno mejor releva a otro" else "Releva a otro"
		strip.button.frame.Visible = robo.slotCost ~= false and robo.slotCost ~= nil
		if robo.slotCost then
			local short = robo.slotCost - coins()
			strip.button.setText(if short > 0 then faltan(short) else "+1 SITIO " .. NumberFormat(robo.slotCost))
			strip.button.setColor(if short > 0 then COLORS.grey else COLORS.blue)
		end

		-- En venta, por lo que tardan en pagarse; luego los que casi no suman; al final, los cerrados.
		local list = {}
		for id, info in robo.robots do
			local def = Miners.byId[id]
			if def and (type(info.price) == "number" or (def.currency == "robux" and not owned(info))) then
				local gain = info.buyGain or 0
				local group = if def.currency == "robux" then 4 elseif not info.forSale then 3 elseif info.buyWeak or gain < 1 then 2 else 1
				table.insert(list, { id = id, info = info, def = def, group = group, pay = if gain > 0 then info.price / gain else math.huge })
			end
		end
		table.sort(list, function(a, b)
			if a.group ~= b.group then
				return a.group < b.group
			elseif a.group == 1 and a.pay ~= b.pay then
				return a.pay < b.pay
			elseif a.info.price and b.info.price and a.info.price ~= b.info.price then
				return a.info.price < b.info.price
			end
			return (a.def.order or 0) < (b.def.order or 0)
		end)
		local rows, used = {}, {}
		for i, e in list do
			local id, info, def = e.id, e.info, e.def
			local row = saleRow(id)
			used[id] = true
			row.stage.BackgroundColor3 = UiKit.tint(rarityOf(def).color, 0.6)
			row.name.Text = def.name
			row.name.TextColor3 = rarityOf(def).color:Lerp(WHITE, 0.45)
			local gain = math.floor(info.buyGain or 0)
			local asking = sure["comprar" .. id] or moved["comprar" .. id]
			local forShelf = type(info.price) == "number" and info.forSale and shelf(info) -- no sube lo que ganas: va al almacén
			row.line.Text = if def.currency == "robux" then "Especial" elseif e.group == 3 then rarityOf(def).name
				elseif moved["comprar" .. id] then "Precio nuevo"
				elseif forShelf then (if asking then "Al almacén" elseif roomy then "Para tu colección" else "Colección")
				elseif asking then "Casi no suma"
				elseif gain >= 1 then "+" .. NumberFormat(gain) .. (if gain == 1 then " moneda" else " monedas")
				elseif free <= 0 then "No mejora" else "Casi nada"
			row.line.TextColor3 = if e.group == 1 then GOLD elseif asking then COLORS.cantAfford else COLORS.soft
			row.more.Text = if def.currency == "robux" then "Se paga con Robux" elseif e.group == 3 then "Zona cerrada"
				elseif asking then "Toca otra vez" elseif forShelf then (if roomy then "No ganas más con él" else "no ganas más") elseif gain < 1 and free <= 0 then "tu equipo"
				elseif roomy and info.swap and #Miners.byId[info.swap].name <= 13 then "por minuto, por " .. Miners.byId[info.swap].name else "por minuto"
			row.best.Visible = plan2.que == "comprar" and plan2.id == id
			local b = row.buttons.Comprar
			b.setTextColor(WHITE)
			if def.currency == "robux" then
				b.setText("ROBUX")
				b.setColor(COLORS.robux)
			elseif e.group == 3 then
				b.setText("ZONA " .. def.zone)
				b.setColor(COLORS.grey)
			elseif coins() < info.price then
				b.setText(faltan(info.price - coins()))
				b.setColor(COLORS.grey)
			else
				b.setText(if sure["comprar" .. id] then "¿SEGURO?" else NumberFormat(info.price))
				b.setColor(if forShelf then COLORS.purple elseif free <= 0 and not info.swap then COLORS.grey else COLORS.green)
			end
			rows[i] = row
		end
		for id, row in sale.rows do
			row.frame.Visible = used[id] == true
		end
		local w = sale.width
		local x = if w >= MEDIUM then 56 else 12
		at(strip.box, 0, 0, w, 58)
		at(strip.icon, 8, 9, 40, 40)
		strip.icon.Visible = w >= MEDIUM
		local button = if strip.button.frame.Visible then math.clamp(math.floor(w * 0.48), 138, 190) else 0
		at(strip.text, x, 7, w - x - button - 16, 24)
		at(strip.sub, x, 33, w - x - button - 16, 17)
		at(strip.button.frame, w - button - 8, 6, math.max(button, 44), 46)
		sale.list.CanvasSize = UDim2.fromOffset(0, pour(sale, rows, 0, 66, w, placeSale))
	end

	------------------------------------------------------------------ MI MINA
	local private = RobotMina.new({
		view = own, row = newRow, addButton = addButton, show = show, at = at, perMinute = perMinute, mark = mark, ask = ask,
		robo = function()
			return robo
		end,
		game = function()
			return state
		end,
		ventaja = extra, ventajaTexto = extraText,
		visible = function(): boolean
			return window.frame.Visible and window.tab == MINE_TAB
		end,
		conmigo = function(id: string, button)
			send(id, WITH_ME, button)
		end,
		tienda = function()
			window.setTab(2)
		end,
		ir = function(where: string)
			window.close()
			if callbacks.ir then
				callbacks.ir(where)
			end
		end,
	})

	------------------------------------------------------------------ VERSIÓN DE MÓVIL
	-- Si la ventana grande, encogida para caber, deja los botones por debajo de 44 px reales, se pone
	-- esta: a pantalla completa y tamaño real, con las mismas listas dentro.
	local cp: any = { tabs = {}, pages = {} }
	cp.root = UiKit.new("Frame", { Name = "Compacta", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, window.frame)
	UiKit.new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, cp.root)
	cp.close = UiKit.button(cp.root, { Name = "CerrarCompacta", Size = UDim2.fromOffset(48, 48), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0) }, "X", COLORS.red, nil, function()
		window.close()
	end)
	cp.coinsBox = UiKit.box(cp.root, { Size = UDim2.fromOffset(120, 40) }, COLORS.well, 20, true)
	local coin = Icons.new(cp.coinsBox, "coin", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(6, 6) })
	cp.coins = UiKit.label(cp.coinsBox, { Size = UDim2.new(1, -44, 0, 26), Position = UDim2.fromOffset(38, 7), TextXAlignment = LEFT })
	Filigrana.dial(cp.coinsBox, coin, cp.coins, "r5", 0.28)
	cp.combat = UiKit.button(cp.root, { Name = "Combate", Size = UDim2.fromOffset(130, 48) }, "ESPECIALES", COLORS.purple, nil, combatWorkshop)
	cp.special = UiKit.button(cp.root, { Name = "CombateDibujo", Size = UDim2.fromOffset(48, 48) }, "", COLORS.purple, nil, combatWorkshop) -- lo mismo, sin sitio para el texto
	Icons.new(cp.special.frame, "bbWorkshop", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2 })
	for i, text in TABS do
		cp.tabs[i] = UiKit.button(cp.root, { Size = UDim2.fromOffset(130, 48) }, text, COLORS.row, nil, function()
			window.setTab(i)
		end)
		cp.pages[i] = UiKit.new("Frame", { Name = "Pagina" .. i, BackgroundTransparency = 1, Visible = false }, cp.root)
	end

	-- Reparte la cabecera de móvil. Devuelve el hueco que queda para las listas.
	local function placeCompact(space: Vector2): (number, number)
		local inner = space.X - 12 - 16
		local top
		local purse = if inner >= 560 then 120 else 96
		local oneLine = inner >= 470 or (space.Y < 360 and inner >= 440) -- pantalla baja: una sola fila, que el alto es para la lista
		local roomy = inner >= 660 -- ESPECIALES con su texto
		cp.coinsBox.Size = UDim2.fromOffset(purse, 40)
		cp.combat.frame.Visible, cp.special.frame.Visible = roomy or not oneLine, oneLine and not roomy
		for i, b in cp.tabs do
			b.setText(if oneLine and not roomy then SHORT[i] else TABS[i])
		end
		if oneLine then
			-- [MIS ROBOTS][COMPRAR][MI MINA][ESPECIALES][monedas] ...... [X]
			local row = { cp.tabs[1], cp.tabs[2], cp.tabs[3], if roomy then cp.combat else nil }
			local gap = if inner < 500 then 5 else 8
			local special = if roomy then 0 else 48 + gap
			local tab = math.min(150, math.floor((inner - special - purse - 48 - gap * 2 - 4) / #row) - gap)
			for i, b in row do
				b.frame.Position = UDim2.fromOffset((i - 1) * (tab + gap), 0)
				b.frame.Size = UDim2.fromOffset(tab, 48)
			end
			cp.special.frame.Position = UDim2.fromOffset(3 * (tab + gap), 0)
			cp.coinsBox.Position = UDim2.fromOffset(#row * (tab + gap) + special + gap + 4, 4) -- la moneda sobresale un poco
			UiKit.even(row, 22)
			top = 56
		else
			-- [monedas][ESPECIALES] [X] y debajo las tres, cada una según su texto y todas con la misma letra
			cp.coinsBox.Position = UDim2.fromOffset(0, 4)
			cp.combat.frame.Position = UDim2.fromOffset(purse + 8, 0)
			cp.combat.frame.Size = UDim2.fromOffset(math.min(150, inner - purse - 48 - 16), 48)
			local x = 0
			for i, width in UiKit.even(cp.tabs, 20, inner, 8) do
				cp.tabs[i].frame.Position = UDim2.fromOffset(x, 56)
				cp.tabs[i].frame.Size = UDim2.fromOffset(width, 48)
				x += width + 8
			end
			top = 112
		end
		for _, page in cp.pages do
			page.Position = UDim2.fromOffset(0, top)
			page.Size = UDim2.new(1, 0, 1, -top)
		end
		return inner, space.Y - 28 - top
	end

	-- Las pestañas que señala la guía (atributo Tutorial), solo en la versión que se ve.
	local function markTutorial()
		local big = {}
		for _, d in window.frame:GetChildren() do
			local text = d:IsA("TextButton") and d:FindFirstChildWhichIsA("TextLabel")
			if text then
				big[text.Text] = d
			end
		end
		for i, key in { [2] = "robotPestanaComprar", [MINE_TAB] = "minaPestana" } do
			cp.tabs[i].frame:SetAttribute("Tutorial", if compactMode then key else nil)
			if big[TABS[i]] then
				big[TABS[i]]:SetAttribute("Tutorial", if compactMode then nil else key)
			end
		end
	end

	-- Pone las listas en la ventana que toca y reparte el sitio.
	local function arrange()
		local w, h = PAGE.X, PAGE.Y
		if compactMode then
			w, h = placeCompact(Ui.available(gui))
		end
		local parents = if compactMode then cp.pages else window.pages
		mine.page.Parent, sale.page.Parent, own.page.Parent = parents[1], parents[2], parents[3]
		mine.width, sale.width = w - 8, w - 8 -- menos la barra de la lista
		layout.width, layout.tall = w - 8, h
		fitBand()
		private.place(w, h)
		markTutorial()
	end

	local function applyLayout()
		local wantCompact = window.needsCompact(BUTTON_HEIGHT)
		if wantCompact ~= compactMode or not layout.done then
			compactMode = wantCompact
			cp.root.Visible = wantCompact
		end
		window.setFill(wantCompact) -- siempre: al cambiar el tamaño sin cambiar de versión se quedaba descentrada
		layout.done = true
		arrange()
		window.setTab(window.tab)
	end

	------------------------------------------------------------------ COMÚN
	-- Solo con la ventana abierta; al abrirla se pinta con lo último (onTab).
	renderAll = function()
		if not window.frame.Visible then
			return
		elseif not layout.done then
			-- La primera vez se pinta antes de que llegue el aviso de «ya se ve»: sin repartir no hay medidas y
			-- fallaba (josemi, 25-12: «attempt to compare number <= nil»). applyLayout reparte y vuelve aquí.
			applyLayout()
			return
		end
		for _, list in { sure, moved } do
			for key, limit in list do
				if limit <= os.clock() then
					list[key] = nil
				end
			end
		end
		if state then
			coinText.Text = NumberFormat(coins())
			cp.coins.Text = NumberFormat(coins())
		end
		if window.tab == 1 then
			renderMine()
		elseif window.tab == MINE_TAB then
			private.render()
		else
			renderSale()
		end
	end
	window.onTab = function(index: number)
		if compactMode then
			for i, page in cp.pages do
				page.Visible = i == index
				cp.tabs[i].setColor(if i == index then COLORS.blue else COLORS.row)
				cp.tabs[i].setTextColor(if i == index then WHITE else COLORS.soft)
			end
		end
		renderAll()
	end

	-- El robot del siguiente paso gira despacio mientras la ventana está abierta (PreRender solo entonces).
	local angle = 0
	local spinning: RBXScriptConnection? = nil
	window.frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.frame.Visible and not spinning then
			spinning = RunService.PreRender:Connect(function(dt: number)
				angle += dt * SPIN_SPEED
				if window.tab ~= 1 then
					return
				elseif first.scene and first.box.Visible then
					first.scene.step(dt)
				elseif guia.spin and not Theme.reducedMotion() then
					guia.spin(angle)
				end
			end)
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

	local function open(tab: number?, id: string?)
		focus = id
		window.open(tab)
	end
	-- Tocar a un robot tuyo en el mundo abre su fila.
	RobotToque.start(function(model: Model)
		if not window.frame.Visible then
			open(if model:GetAttribute("Privada") then MINE_TAB else 1, string.match(tostring(model:GetAttribute("Reparto") or ""), "^(.*):%d+$"))
		end
	end)
	openMine = function()
		if window.frame.Visible then
			window.setTab(MINE_TAB)
		else
			open(MINE_TAB)
		end
	end

	return {
		frame = window.frame,
		open = open,
		abrirMina = function()
			openMine()
		end,
		render = function(newState)
			local before = state and state.coins
			state = newState
			if newState.coins ~= before then
				hint()
			end
			renderAll()
		end,
		renderRobots = setRobots,
		renderQuest = function() end, -- antes: tuercas para mejorar; ahora se mejora con monedas
	}
end

return RobotShop
