-- Qué conviene hacer AHORA con tus robots: un solo paso (josemi, 25-12: «más fácil e intuitiva y que se
-- guíe al jugador»). Cuentas puras con el estado que manda MinerService.state; lo pinta RobotShop.
--   RobotGuia.paso(packet, coins) -> { que, id?, cost?, extra?, gain?, falta, primero?, zona?, releva? }
--     que: "comprar"  un robot nuevo; con el equipo lleno, en el sitio de otro (releva) si así gana más el equipo
--          "mejorar"  uno que ya trabaja
--          "sitio"    un sitio más y quien lo llena (id; extra = lo que cuesta ese robot, 0 si ya es tuyo). Vacío no
--                     gana nada: gain es de los dos y falta cuenta los dos precios
--          "sacar"    uno parado en el almacén, si con él gana más el equipo entero (workGain)
--          "enviar"   uno de la parcela a tu mina privada, si queda sitio en ella (los que van contigo no se tocan)
--          "mover"    uno que pica en una mina peor que la mejor
--          "tope"     nada compensa ya: toca abrir la parcela `zona` (nil si ya están todas)
--     falta: monedas que faltan (0 = se puede hacer ya)
-- Gana el que antes se paga solo (precio / monedas por minuto que suma). Si no llegan las monedas pero
-- otro casi tan bueno sí se puede, sale ese: siempre que se pueda, hay algo que pulsar.
--
-- Para la pestaña MI MINA (Controllers/RobotMina):
--   RobotGuia.mina(packet)               -> qué conviene hacer en ella
--   RobotGuia.terreno(state, porMinuto, ventaja?)  -> lo que falta para la parcela siguiente
--   RobotGuia.meca(coins, nivel, porMinuto, ventaja?) -> lo que falta para el siguiente meca
--     porMinuto = packet.normal; ventaja = packet.ventaja { mult, segundos }: el premio cuenta solo lo que le queda
local Miners = require(script.Parent.Config.Miners)
local Fields = require(script.Parent.Config.Fields)
local Drills = require(script.Parent.Config.Drills)
local Regiones = require(script.Parent.Config.Regiones)
local Formulas = require(script.Parent.Formulas)
local MecaCatalogo = require(script.Parent.Mecha.MecaCatalogo)

local RobotGuia = {}
RobotGuia.CASI = 3 -- lo que puede tardar de más en pagarse el que ya se puede comprar

local function step(coins: number, o)
	o.falta = math.max((o.cost or 0) + (o.extra or 0) - coins, 0)
	return o
end

-- El que más suma si va a la mina: primero, de los que están en la parcela o en el almacén; si no, de los que te acompañan.
local function sender(packet, ids: { string }): (string?, number, boolean)
	local pick, gain, with = nil, 0.5, false
	for pass = 1, 2 do
		for _, id in ids do
			local r = packet.robots[id]
			local free = r.count - r.followers - (r.mina or 0) > 0 or r.count == 0
			if (if pass == 1 then free else not free and r.followers > 0) and (r.mineGain or 0) >= gain then
				pick, gain, with = id, r.mineGain, pass == 2
			end
		end
		if pick then
			break
		end
	end
	return pick, gain, with
end

function RobotGuia.paso(packet, coins: number)
	local owned, cheapest, idle, lost = 0, nil, nil, nil
	local options = {}
	local full = packet.used >= packet.slots
	local best = packet.places and packet.places[1] and packet.places[1].id
	local ids = {}
	for id in packet.robots do
		table.insert(ids, id)
	end
	table.sort(ids) -- siempre el mismo paso con el mismo estado
	for _, id in ids do
		local r = packet.robots[id]
		local def = Miners.byId[id]
		if not def then
			continue
		end
		owned += r.count + r.stored
		local sells = type(r.price) == "number" and r.forSale and def.currency == "coins"
		if sells and (not cheapest or r.price < cheapest.cost) then
			cheapest = { que = "comprar", id = id, cost = r.price, gain = r.buyGain }
		end
		if r.stored > 0 and (r.workGain or 0) > 0 and (not idle or r.workGain > packet.robots[idle].workGain) then
			idle = id
		end
		if best and r.count - r.followers - (r.mina or 0) > 0 and r.place ~= best then
			lost = lost or id
		end
		local gain = r.buyGain or 0
		if sells and gain > 0 and not r.buyWeak then
			table.insert(options, { que = "comprar", id = id, cost = r.price, gain = gain, pago = r.price / gain, releva = r.swap })
		end
		if r.upgrade and (r.upGain or 0) > 0 and r.count > r.followers and not r.upWeak then
			table.insert(options, { que = "mejorar", id = id, cost = r.upgrade, gain = r.upGain, pago = r.upgrade / r.upGain })
		end
	end
	if owned == 0 then
		if cheapest then
			cheapest.primero = true
			return step(coins, cheapest)
		end
		return { que = "tope", zona = 1, falta = 0 }
	elseif idle then
		return { que = "sacar", id = idle, gain = packet.robots[idle].workGain, falta = 0, releva = packet.robots[idle].swap }
	elseif lost then
		return { que = "mover", id = lost, falta = 0 }
	end
	local go, more, with = sender(packet, ids)
	if go and not with then
		return { que = "enviar", id = go, gain = more, falta = 0 }
	end
	if full and packet.slotCost and (packet.slotGain or 0) > 0 and not packet.slotWeak then
		local extra = packet.slotPrice or 0
		table.insert(options, { que = "sitio", id = packet.slotRobot, cost = packet.slotCost, extra = extra, gain = packet.slotGain, pago = (packet.slotCost + extra) / packet.slotGain })
	end
	if #options == 0 then
		return { que = "tope", zona = if packet.zones < #Fields then packet.zones + 1 else nil, falta = 0 }
	end
	table.sort(options, function(a, b)
		if a.pago ~= b.pago then
			return a.pago < b.pago
		end
		return a.cost < b.cost
	end)
	for _, o in options do
		if coins >= o.cost + (o.extra or 0) and o.pago <= options[1].pago * RobotGuia.CASI then
			return step(coins, o)
		end
	end
	return step(coins, options[1])
end

------------------------------------------------------------------ MI MINA
-- Qué conviene hacer en tu mina privada: { que, id?, gain?, contigo?, zona? }
--   "cerrada"  se abre con la parcela `zona`
--   "enviar"   hay sitio: con `id` dentro el equipo gana `gain` más (contigo = ahora te acompaña)
--   "mejores"  cambiar a los de dentro por los que más ganan, o llenar varios sitios de una vez
--   "robot"    queda sitio y no hay a quién mandar: hace falta otro robot
--   "lleno"    a tope; cabrá otro más con la parcela `zona` (nil: ya caben todos)
function RobotGuia.mina(packet)
	local mina = packet.mina
	if not mina or not mina.abierta then
		return { que = "cerrada", zona = 2 }
	end
	local ids = {}
	for id in packet.robots do
		if Miners.byId[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local go, gain, with = sender(packet, ids)
	local all = mina.mejores or 0
	if go and (with or all < gain + 0.5) then
		return { que = "enviar", id = go, gain = gain, contigo = with }
	elseif all >= 0.5 then
		return { que = "mejores", gain = all }
	elseif mina.usados < mina.sitios then
		return { que = "robot" }
	end
	return { que = "lleno", zona = mina.siguiente }
end

------------------------------------------------------------------ PARA QUÉ AHORRAN
-- Lo que tardan los robots solos en juntar esas monedas (minutos): 0 si ya están, nil si no ganan nada. Con «Robots a
-- tope» van más deprisa solo mientras les dura (josemi, 25-12).
local function wait(missing: number, perMinute: number, extra: { mult: number, segundos: number }?): number?
	if missing <= 0 then
		return 0
	elseif perMinute <= 0 then
		return nil
	end
	local mult = if extra then extra.mult else 1
	local left = if extra then math.max(extra.segundos, 0) / 60 else 0
	local soon = perMinute * mult * left -- lo que juntan antes de que se acabe
	return if missing <= soon then missing / (perMinute * mult) else left + (missing - soon) / perMinute
end

-- La parcela siguiente: las monedas de los taladros que faltan (eso lo ahorran los robots) y las capas (esas las picas
-- tú). { zona, nombre, taladro?, falta, parte, capas, parteCapas, minutos } o nil si ya están todas abiertas.
function RobotGuia.terreno(state, perMinute: number, extra: any)
	local zone = (tonumber(state.zones) or 1) + 1
	local field = Fields[zone]
	if not field then
		return nil
	end
	local drill, price, name = state.drill or 1, 0, nil
	local mine = { drill = drill, upgrades = state.upgrades or { Power = 0 } }
	while Drills[drill + 1] and Formulas.basePower(mine) < field.requiredPower do
		drill += 1
		mine.drill = drill
		price += Drills[drill].price
		name = Drills[drill].name
	end
	local coins, layers = state.coins or 0, Regiones.capas(state, zone - 1)
	local missing = math.max(price - coins, 0)
	return {
		zona = zone, nombre = field.name, taladro = name, falta = missing, minutos = wait(missing, perMinute, extra),
		parte = if price > 0 then math.clamp(coins / price, 0, 1) else 1,
		capas = math.max(math.ceil(Regiones.CAPAS - layers), 0), parteCapas = layers / Regiones.CAPAS,
	}
end

-- El siguiente meca: { id, nombre, precio, falta, parte, minutos } o nil si ya los tienes todos.
function RobotGuia.meca(coins: number, level: number, perMinute: number, extra: any)
	local plan: any = MecaCatalogo.progreso(coins, level)
	if plan then
		plan.nombre = MecaCatalogo.nombre(plan.id)
		plan.minutos = wait(plan.falta, perMinute, extra)
	end
	return plan
end

-- «unos 28 min», «unas 3 h», «unos 5 días»; nil si no se sabe o es más de dos meses.
function RobotGuia.tiempo(minutes: number?): string?
	if not minutes or minutes ~= minutes or minutes > 60 * 1440 then
		return nil
	elseif minutes <= 1 then
		return "1 min"
	elseif minutes <= 59 then
		return "unos " .. math.ceil(minutes) .. " min"
	elseif minutes < 90 then
		return "1 h"
	elseif minutes < 36 * 60 then
		return "unas " .. math.floor(minutes / 60 + 0.5) .. " h"
	end
	return "unos " .. math.floor(minutes / 1440 + 0.5) .. " días"
end

return RobotGuia
