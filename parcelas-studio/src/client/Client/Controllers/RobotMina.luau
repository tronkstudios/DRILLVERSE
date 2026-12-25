-- Pestaña MI MINA de la ventana ROBOTS (josemi, 25-12: «que pueda enviarlos y recogerlos en minas privadas»,
-- «ganancias en monedas por minuto y próximos pasos», «poder elegir entre seguirle y trabajar en privado»):
--   · cuánto gana la mina por minuto, cuántos caben, lo que llevan encima, RECOGER TODO e IR A MI MINA;
--   · qué conviene hacer ahora, con un solo botón (RobotGuia.mina);
--   · para qué ahorran: la parcela siguiente y el siguiente meca, lo que falta y lo que tardan ellos solos;
--   · una fila por robot con la elección a la vista: ENVIAR a la mina (o RECOGER) y CONMIGO.
-- Si cabe, lo primero va fijo a la izquierda; si no, todo en la misma lista.
-- Solo pinta y pide: quién cabe, cuánto suma y cuánto se cobra lo dice el servidor (MinerService).
--
--   local mina = RobotMina.new(kit) -- kit = piezas y acciones de RobotShop (ver new)
--   mina.place(ancho, alto)  mina.render()
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Miners = require(Shared.Config.Miners)
local Models = require(Shared.Models)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local RobotGuia = require(Shared.RobotGuia)
local Theme = require(script.Parent.Theme)
local UiKit = require(script.Parent.UiKit)
local SoundController = require(script.Parent.SoundController)

local player = Players.LocalPlayer
local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 214, 92)
local SKY = Color3.fromRGB(130, 200, 255)
local LEFT = Enum.TextXAlignment.Left
local CENTER = Vector2.new(0.5, 0.5)

local SPLIT_WIDTH, SPLIT_TALL = 640, 258 -- desde ahí, el resumen fijo a la izquierda
local ONE_LINE = 500 -- ancho de fila con los botones al lado del texto
local TWO_GOALS = 520 -- ancho con las dos metas, una junto a otra
local MEDIUM = 420 -- por debajo, móvil de pie
local ANSWER_SECONDS = 3 -- lo que se espera la respuesta antes de dejar pedir otra vez
local EDGE = 4 -- margen de la lista: que no corte los bordes de las tarjetas

local LOOKS = { -- el botón de la tarjeta, según lo que convenga
	enviar = { "ENVIAR", COLORS.green, "mine" }, mejores = { "LOS MEJORES", COLORS.green, "mine" },
	robot = { "COMPRAR", COLORS.blue, "shop" }, cerrada = { "A PICAR", COLORS.blue, "drill" },
}

local RobotMina = {}

-- tall = el alto que va a tener: UiKit saca de él el tamaño máximo de la letra.
local function label(parent: Instance, name: string, tall: number, color: Color3?, plain: boolean?): TextLabel
	return UiKit.label(parent, { Name = name, Size = UDim2.fromOffset(100, tall), TextColor3 = color or WHITE, TextXAlignment = LEFT }, plain)
end

-- kit.view = lista de RobotShop; kit.row, kit.addButton, kit.show, kit.at, kit.perMinute, kit.mark = sus piezas;
-- kit.robo(), kit.game() = lo último que mandó el servidor; kit.ask(acción, arg, falla, visto, hecho);
-- kit.ventaja(), kit.ventajaTexto() = lo que le queda a «Robots a tope», o nil;
-- kit.conmigo(id, botón); kit.ir(destino) cierra y viaja; kit.tienda() enseña COMPRAR.
function RobotMina.new(kit: any)
	local view, at, perMinute = kit.view, kit.at, kit.perMinute
	local page, list = view.page, view.list
	local layout = { split = false, width = 300, wide = 300, tall = 300 }
	local busy: { [string]: number } = {}
	local render: () -> () = function() end

	-- Pide y, hasta que contesta, los toques de más no piden otra vez.
	local function order(action: string, id: string?, button, sound: string)
		local key = action .. (id or "")
		if (busy[key] or 0) > os.clock() then
			return
		end
		busy[key] = os.clock() + ANSWER_SECONDS
		kit.ask(action, { id = id }, nil, nil, function(ok: boolean)
			busy[key] = nil
			if not ok then
				button.shake()
			elseif SoundController.ayudante then
				local def = id and Miners.byId[id]
				SoundController.ayudante(sound, def and def.role, nil, true)
			end
			render()
		end)
	end

	------------------------------------------------------------------ CUÁNTO GANA Y LO QUE LLEVAN
	local sum: any = { box = UiKit.box(page, { Name = "Resumen" }, COLORS.well, 14, true) }
	sum.icon = Icons.new(sum.box, "coin", { Size = UDim2.fromOffset(44, 44), ZIndex = 3 })
	sum.amount = label(sum.box, "Cantidad", 40, GOLD)
	sum.caption = label(sum.box, "Unidad", 20)
	sum.seats = label(sum.box, "Caben", 22)
	sum.extra = label(sum.box, "Ventaja", 18, COLORS.soft, true)
	sum.load = label(sum.box, "Llevan", 22, GOLD)
	sum.collect = UiKit.button(sum.box, { Name = "RecogerTodo", Size = UDim2.fromOffset(200, 52) }, "RECOGER TODO", COLORS.gold, "coin", function()
		local packet = kit.robo()
		if packet and packet.mina and packet.mina.usados > 0 then
			order("Recoger", nil, sum.collect, "recoge")
		else
			sum.collect.shake()
		end
	end)
	sum.go = UiKit.button(sum.box, { Name = "IrMina", Size = UDim2.fromOffset(200, 48) }, "IR A MI MINA", COLORS.blue, "route", function()
		local packet = kit.robo()
		if packet and packet.mina and packet.mina.libre then
			kit.ir("Privada")
		else
			sum.go.shake()
		end
	end)

	-- Lo que llevan sube solo mientras pican: el servidor lo pone en un atributo tuyo.
	local function paintLoad()
		local packet = kit.robo()
		local mina = packet and packet.mina
		if not mina then
			return
		end
		local coins = player:GetAttribute("MinaBotin")
		coins = if type(coins) == "number" then coins else mina.botin or 0
		sum.load.Text = if mina.usados == 0 then "Aún no hay nadie dentro"
			elseif coins >= 1 then "Llevan encima " .. NumberFormat(coins) .. (if coins == 1 then " moneda" else " monedas")
			else "Están empezando a picar"
		sum.load.TextColor3 = if mina.usados > 0 and coins >= 1 then GOLD else COLORS.soft
	end

	-- A la izquierda y a lo alto, o el primero de la lista. Devuelve su alto.
	local function placeSum(open: boolean): number
		sum.collect.frame.Visible, sum.go.frame.Visible, sum.load.Visible = open, open, open
		sum.caption.Visible, sum.extra.Visible = layout.split, layout.split
		if layout.split then
			local w, tall = layout.left, layout.tall
			local gap = math.clamp(math.floor((tall - SPLIT_TALL) / 5), 0, 9)
			at(sum.box, 0, 0, w, tall)
			at(sum.icon, 9, 9 + gap, 44, 44)
			at(sum.amount, 60, 6 + gap, w - 68, 36)
			at(sum.caption, 60, 41 + gap, w - 68, 19)
			at(sum.seats, 12, 64 + gap * 2, w - 24, 22)
			at(sum.extra, 12, 86 + gap * 2, w - 24, 18)
			at(sum.load, 12, 110 + gap * 3, w - 24, 22)
			at(sum.collect.frame, 10, 138 + gap * 4, w - 20, 52)
			at(sum.go.frame, 10, 200 + gap * 4, w - 20, 48)
			return tall
		end
		local w = layout.width
		local half = math.floor((w - 24) * 0.54)
		local tall = if open then 138 else 58
		at(sum.box, EDGE, EDGE, w, tall)
		at(sum.icon, 8, 8, 40, 40)
		at(sum.amount, 54, 7, w - 62, 26)
		at(sum.seats, 54, 32, w - 62, 18)
		at(sum.load, 12, 56, w - 24, 21)
		at(sum.collect.frame, 8, 82, half, 48)
		at(sum.go.frame, 16 + half, 82, w - 24 - half, 48)
		return tall
	end
	local function paintSum(mina)
		local open = mina.abierta
		local prize = open and kit.ventajaTexto() -- «¡x2 durante 6 min!»
		local more = string.format("ganan un %d %% más", math.floor((mina.bonus - 1) * 100 + 0.5))
		local seats = string.format("Robots %d de %d", mina.usados, mina.sitios)
		if layout.split then
			sum.amount.Text = if open then NumberFormat(mina.porMinuto) else "Cerrada"
			sum.caption.Text = if open then (if mina.porMinuto == 1 then "moneda por minuto" else "monedas por minuto") else "por ahora"
			sum.seats.Text = if open then seats else "Se abre con la parcela 2"
			sum.extra.Text = prize or (if open and not mina.libre then "Se ven en tu parcela" else "Aquí " .. more)
			sum.extra.TextColor3 = if prize then GOLD else COLORS.soft
		else
			sum.amount.Text = if open then perMinute(mina.porMinuto) else "Tu mina privada"
			sum.seats.Text = if not open then "Se abre con la parcela 2" elseif layout.width < 300 then seats .. (if prize then " · x2" else "") else seats .. " · " .. (prize or more)
		end
		local narrow = not layout.split and layout.width < MEDIUM
		sum.collect.setText(if narrow then "RECOGER" else "RECOGER TODO")
		sum.collect.setColor(if mina.usados > 0 then COLORS.gold else COLORS.grey)
		sum.go.setText(if not mina.libre then "OCUPADAS" elseif narrow then "IR ALLÍ" else "IR A MI MINA")
		sum.go.setColor(if mina.libre then COLORS.blue else COLORS.grey)
		paintLoad()
	end

	------------------------------------------------------------------ QUÉ CONVIENE HACER
	local step: any = { box = UiKit.box(list, { Name = "PasoMina" }, UiKit.tint(COLORS.gold, 0.28), 14), buttons = {}, icons = {} }
	step.stroke = step.box:FindFirstChildOfClass("UIStroke")
	step.stage = UiKit.box(step.box, { Name = "Foto" }, COLORS.well, 12, true)
	for que, icon in { cerrada = "zone", mejores = "robot", robot = "robot", lleno = "star" } do
		step.icons[que] = Icons.new(step.stage, icon, { Size = UDim2.fromScale(0.84, 0.84), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = CENTER, Visible = false })
	end
	step.title = label(step.box, "Rotulo", 18, GOLD)
	step.main = label(step.box, "Que", 27)
	step.sub = label(step.box, "Suma", 18, COLORS.soft, true)
	local plan: any = nil
	for que, look in LOOKS do
		local button
		button = UiKit.button(step.box, { Name = "Hacer_" .. que, Size = UDim2.fromOffset(142, 48), Visible = false }, look[1], look[2], look[3], function()
			if que == "enviar" and plan then
				order("Enviar", plan.id, button, "sale")
			elseif que == "mejores" then
				order("Mejores", nil, button, "sale")
			elseif que == "robot" then
				kit.tienda()
			else
				kit.ir("Mine")
			end
		end)
		step.buttons[que] = button
	end

	local function placeStep(y: number, w: number, free: boolean): number
		if w >= MEDIUM then
			local text = w - 74 - (if free then 10 else 158)
			at(step.box, EDGE, y, w, 74)
			at(step.stage, 8, 9, 56, 56)
			at(step.title, 74, 6, text, 17)
			at(step.main, 74, 23, text, 23)
			at(step.sub, 74, 47, text, 18)
			for _, b in step.buttons do
				at(b.frame, w - 150, 13, 142, 48)
			end
			return 74
		end
		at(step.box, EDGE, y, w, if free then 80 else 134)
		at(step.stage, 8, 8, 64, 64)
		at(step.title, 80, 7, w - 88, 17)
		at(step.main, 80, 25, w - 88, 24)
		at(step.sub, 80, 50, w - 88, 18)
		for _, b in step.buttons do
			at(b.frame, 8, 80, w - 16, 46)
		end
		return if free then 80 else 134
	end
	local function paintStep(packet)
		plan = RobotGuia.mina(packet)
		local def = plan.id and Miners.byId[plan.id]
		local title, main, sub = "TU SIGUIENTE PASO", "", if plan.gain then "+" .. perMinute(plan.gain) else ""
		if plan.que == "enviar" then
			-- Uno de los que te acompañan solo se ofrece: ir contigo también vale, y eso lo eliges tú.
			title = if plan.contigo then "TÚ ELIGES" else title
			main = if plan.contigo then "¿" .. def.name .. " a tu mina?" else "Envía a " .. def.name
		elseif plan.que == "mejores" then
			main = "Pon a los que más ganan"
		elseif plan.que == "robot" then
			main = if packet.used == 0 then "Consigue tu primer robot" else "Aquí cabe otro robot"
			sub = "Compra uno y envíalo"
		elseif plan.que == "cerrada" then
			main, sub = "Abre la parcela " .. plan.zona, "Y tendrás tu propia mina"
		elseif plan.zona then
			title, main = "¡MUY BIEN!", "¡Tu mina va a tope!"
			sub = (if layout.width >= MEDIUM then "Cabrá otro al abrir " else "Abre ") .. (Fields[plan.zona] and Fields[plan.zona].name or "otra parcela")
		else
			title, main, sub = "¡MUY BIEN!", "¡Tu mina va a tope!", "Ya caben todos los que puede haber"
		end
		step.title.Text, step.main.Text, step.sub.Text = title, main, sub
		for que, b in step.buttons do
			b.frame.Visible = que == plan.que
		end
		-- Para la guía: qué hace ahora el botón de la tarjeta y qué pone (nil si no hay botón).
		step.box:SetAttribute("Accion", plan.que)
		step.box:SetAttribute("Boton", LOOKS[plan.que] and LOOKS[plan.que][1])
		for que, icon in step.icons do
			icon.Visible = que == plan.que
		end
		step.stroke.Color = if step.buttons[plan.que] then GOLD else COLORS.ink
		step.stage.BackgroundColor3 = if def then UiKit.tint(Miners.RARITY[def.rarity].color, 0.6) else COLORS.well
		if step.shown ~= plan.id then
			step.shown = plan.id
			if step.view then
				step.view:Destroy()
				step.view = nil
			end
			if plan.id then
				step.view = UiKit.viewport(step.stage, Models.miner(plan.id), { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, math.pi)
			end
		end
	end

	------------------------------------------------------------------ PARA QUÉ AHORRAN
	local function newGoal(name: string, icon: string, title: string)
		local goal: any = { box = UiKit.box(list, { Name = name }, COLORS.row, 14) }
		goal.icon = Icons.new(goal.box, icon, { Size = UDim2.fromOffset(44, 44) })
		goal.title = label(goal.box, "Meta", 16, COLORS.soft)
		goal.title.Text = title
		goal.name = label(goal.box, "Cual", 22)
		goal.bar, goal.set = Theme.bar(goal.box, { Name = "Ahorro", Size = UDim2.fromOffset(100, 9) }, COLORS.gold)
		goal.line = label(goal.box, "Falta", 19, GOLD)
		goal.more = label(goal.box, "Tambien", 17, COLORS.soft, true)
		return goal
	end
	local land, mecha = newGoal("MetaParcela", "map", "SIGUIENTE PARCELA"), newGoal("MetaMeca", "squad", "TU PRÓXIMO MECA")
	local function placeGoal(goal, x: number, y: number, w: number)
		at(goal.box, x, y, w, 100)
		at(goal.icon, 8, 10, 44, 44)
		at(goal.title, 60, 7, w - 68, 15)
		at(goal.name, 60, 22, w - 68, 21)
		at(goal.bar, 60, 47, w - 68, 9)
		at(goal.line, 60, 59, w - 68, 19)
		at(goal.more, 60, 78, w - 68, 17)
	end
	-- «Faltan 900: unos 12 min», con lo que ganan todos tus robots.
	local function missing(coins: number, minutes: number?): string
		local time = RobotGuia.tiempo(minutes)
		return "Faltan " .. NumberFormat(math.ceil(coins)) .. (if time then ": " .. time else " monedas")
	end
	local function paintGoals(packet, state): (boolean, boolean)
		if not state then
			land.box.Visible, mecha.box.Visible = false, false
			return false, false
		end
		local perMin, prize = packet.normal or packet.total or 0, kit.ventaja() -- el x2 cuenta solo lo que le queda
		local zone = RobotGuia.terreno(state, perMin, prize)
		if zone then
			land.name.Text = zone.nombre
			land.set(zone.parte)
			land.line.Text = if zone.falta > 0 then missing(zone.falta, zone.minutos)
				elseif zone.taladro then "¡Compra ya el taladro!"
				elseif zone.capas > 0 then "Tu taladro ya vale" else "¡Ya puedes abrirla!"
			land.more.Text = if zone.capas == 1 then "Y 1 capa por picar" elseif zone.capas > 0 then "Y " .. zone.capas .. " capas por picar"
				elseif zone.falta > 0 then "¡Las capas ya están!" else "¡Te espera!"
		else
			land.name.Text, land.line.Text, land.more.Text = "¡Todas abiertas!", "Ya no falta ninguna", "Eres todo un minero"
			land.set(1)
		end
		land.box.Visible = true
		local level = player:GetAttribute("MecaNivel")
		mecha.box.Visible = type(level) == "number" -- los mecas están en el juego
		if type(level) == "number" then
			local meca = RobotGuia.meca(state.coins or 0, level, perMin, prize)
			if meca then
				mecha.name.Text = meca.nombre
				mecha.set(meca.parte)
				mecha.line.Text = if meca.falta > 0 then missing(meca.falta, meca.minutos) else "¡Ya te llega!"
				mecha.more.Text = if meca.falta <= 0 then "Cómpralo en MECAS" elseif perMin > 0 then "Tus robots ahorran por ti" else "Con robots se ahorra solo"
			else
				mecha.name.Text, mecha.line.Text, mecha.more.Text = "¡Los tienes todos!", "Ya no falta ninguno", "¡Menudo hangar!"
				mecha.set(1)
			end
		end
		return true, mecha.box.Visible
	end

	------------------------------------------------------------------ UNA FILA POR ROBOT
	local function rowOf(id: string)
		local row = view.rows[id]
		if row then
			return row
		end
		row = kit.row(view, id)
		kit.addButton(row, "Enviar", "ENVIAR", COLORS.green, "mine", function(b)
			if row.why then
				b.shake() -- no cabe: el paso de arriba dice qué hacer
			else
				order("Enviar", id, b, "sale")
			end
		end)
		kit.addButton(row, "Otro", "ENVIAR OTRO", COLORS.green, nil, function(b)
			order("Enviar", id, b, "sale")
		end)
		kit.addButton(row, "Recoger", "RECOGER", COLORS.gold, "coin", function(b)
			order("Recoger", id, b, "recoge")
		end)
		kit.addButton(row, "Conmigo", "CONMIGO", COLORS.blue, "follow", function(b)
			kit.conmigo(id, b)
		end)
		return row
	end
	-- row.main y row.side: qué botones enseña. Uno solo ocupa el sitio de los dos.
	local function placeRow(row, w: number): number
		local main = row.buttons[row.main].frame
		local side = row.side and row.buttons[row.side].frame
		if w >= ONE_LINE then
			local big, small = if w >= 540 then 130 else 120, if w >= 540 then 120 else 106
			local text = w - 60 - big - small - 22
			at(row.stage, 6, 11, 46, 46)
			at(row.name, 60, 6, text, 24)
			at(row.line, 60, 29, text, 19)
			at(row.more, 60, 47, text, 17)
			at(main, w - big - small - 14, 10, if side then big else big + small + 6, 48)
			if side then
				at(side, w - small - 8, 10, small, 48)
			end
			return 68
		end
		at(row.stage, 6, 8, 56, 56)
		at(row.name, 69, 7, w - 75, 24)
		at(row.line, 69, 31, w - 75, 19)
		at(row.more, 69, 50, w - 75, 17)
		local small = math.floor((w - 24) * 0.46)
		at(main, 8, 72, if side then w - 24 - small else w - 16, 46)
		if side then
			at(side, w - 8 - small, 72, small, 46)
		end
		return 126
	end
	local function paintRow(e, mina, teamFull: boolean)
		local id, info, def = e.id, e.info, e.def
		local row = rowOf(id)
		local inside, with = info.mina or 0, info.followers
		local all = info.count + info.stored
		local outside = all - inside
		local seat = mina.sitios > mina.usados
		row.stage.BackgroundColor3 = UiKit.tint(Miners.RARITY[def.rarity].color, 0.6)
		row.name.Text = def.name .. (if all > 1 then " x" .. all else "") .. " · Nv. " .. info.level
		-- Dónde está, con el color de cada sitio.
		if inside > 0 then
			row.line.Text, row.line.TextColor3 = if all > 1 then "En tu mina, " .. inside .. " de " .. all else "En tu mina", GOLD
		elseif with > 0 then
			row.line.Text, row.line.TextColor3 = if all > 1 then "Contigo, " .. with .. " de " .. all else "Va contigo", SKY
		elseif info.count > 0 then
			row.line.Text, row.line.TextColor3 = "En la parcela", WHITE
		else
			row.line.Text, row.line.TextColor3 = "Parado en el almacén", COLORS.cantAfford
		end
		local gain = info.mineGain or 0
		row.more.Text = if inside == 0 and seat and gain >= 1 then "En tu mina, +" .. NumberFormat(gain) .. " por minuto"
			elseif info.perMinute >= 1 then (if layout.width < 300 then "" elseif info.count > 1 then "Ganan " else "Gana ") .. perMinute(info.perMinute)
			elseif with > 0 then "Pica a tu lado"
			else "Ahora no gana nada"
		-- Qué se puede hacer con él.
		row.why = if not mina.abierta then "CERRADA" elseif not seat then "LLENA" elseif info.count == 0 and teamFull then "SIN SITIO" else nil
		row.main = if inside > 0 then "Recoger" else "Enviar"
		row.side = if inside > 0 and outside > 0 and seat and not (info.count == inside and teamFull) then "Otro"
			elseif with > 0 and with >= info.count then nil
			else "Conmigo"
		row.buttons.Enviar.setText(row.why or "ENVIAR")
		row.buttons.Enviar.setColor(if row.why then COLORS.grey else COLORS.green)
		kit.show(row, { [row.main] = true, [row.side or row.main] = true })
		return row
	end

	------------------------------------------------------------------ TODO JUNTO
	render = function()
		local packet = kit.robo()
		local mina = packet and packet.mina
		if not mina then
			return
		end
		-- Lo que señala la guía. Se queda con lo primero que encuentra y sabe que estás aquí porque lo ve: por eso va en la
		-- tarjeta entera, que está siempre a la vista, y no en ENVIAR, que a veces es LOS MEJORES o ya no hace falta.
		step.box:SetAttribute("Tutorial", "minaEnviar")
		sum.collect.frame:SetAttribute("Tutorial", "minaRecoger")
		paintSum(mina)
		local tall = placeSum(mina.abierta)
		local w, y = layout.width, EDGE + (if layout.split then 0 else tall + 8)
		paintStep(packet)
		y += placeStep(y, w, step.buttons[plan.que] == nil) + 8
		local hasLand, hasMecha = paintGoals(packet, kit.game())
		if hasLand then
			local two = hasMecha and w >= TWO_GOALS
			local cell = if two then math.floor((w - 8) / 2) else w
			placeGoal(land, EDGE, y, cell)
			if hasMecha then
				placeGoal(mecha, EDGE + (if two then w - cell else 0), if two then y else y + 108, cell)
			end
			y += if hasMecha and not two then 216 else 108
		end
		local rows = {}
		for id, info in packet.robots do
			if info.count + info.stored > 0 and Miners.byId[id] then
				table.insert(rows, { id = id, info = info, def = Miners.byId[id] })
			end
		end
		table.sort(rows, function(a, b) -- los de dentro, delante; luego, los que más ganan
			local x, z = (a.info.mina or 0) > 0, (b.info.mina or 0) > 0
			if x ~= z then
				return x
			elseif (a.info.each or 0) ~= (b.info.each or 0) then
				return (a.info.each or 0) > (b.info.each or 0)
			end
			return a.id < b.id
		end)
		local used = {}
		for _, e in rows do
			local row = paintRow(e, mina, packet.used >= packet.slots)
			used[e.id] = true
			local high = placeRow(row, w)
			at(row.frame, EDGE, y, w, high)
			y += high + 8
		end
		for id, row in view.rows do
			row.frame.Visible = used[id] == true
		end
		list.CanvasSize = UDim2.fromOffset(0, y)
		kit.mark(view, used)
	end

	player:GetAttributeChangedSignal("MinaBotin"):Connect(function()
		if kit.visible() then
			paintLoad()
		end
	end)

	return {
		-- Reparte el sitio: ancho y alto que le quedan a la pestaña.
		place = function(w: number, tall: number)
			layout.split = w >= SPLIT_WIDTH and tall >= SPLIT_TALL
			layout.tall = tall
			layout.left = if layout.split then math.floor(math.clamp(w * 0.31, 216, 264)) else 0
			local from = if layout.split then layout.left + 4 else 0
			sum.box.Parent = if layout.split then page else list
			list.Position = UDim2.fromOffset(from, 0)
			list.Size = UDim2.new(1, -from, 1, 0)
			layout.width = w - from - 8 - EDGE * 2 -- menos la barra de la lista
		end,
		render = function()
			render()
		end,
	}
end

return RobotMina
