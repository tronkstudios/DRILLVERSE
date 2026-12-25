-- Trabajo por mina y rendimiento de los robots con mochila.
--
-- Cada robot que no te acompaña trabaja en la parcela de una zona que ya has abierto (1 a 12) o en tu MINA
-- PRIVADA ("privada"), si lo has mandado allí. La parcela se guarda por tipo de robot en data.robotMine[id]
-- (si falta, va a la mejor); los enviados a la mina, en data.minasPrivadas.robots[id].
-- En los dos sitios la cuenta es la de abajo (rate) y lo que sacan va a sus mochilas; MinerService solo pone
-- los robots para que se vea que trabajan.
-- Compartido por servidor y cliente (la tienda enseña lo mismo que cobra el servidor).
local Shared = script.Parent
local Fields = require(Shared.Config.Fields)
local Drills = require(Shared.Config.Drills)
local Mine = require(Shared.Config.Mine)
local Miners = require(Shared.Config.Miners)
local Formulas = require(Shared.Formulas)

local RobotWork = {}
RobotWork.PRIVATE = "privada"
RobotWork.ORES_PER_ROCK = 4 -- minerales por roca (los mismos que en la mina privada)
-- LO QUE GANA UN ROBOT (25-12-2026, josemi: «el sistema de los robotitos habrá que verlo y mejorarlo»).
-- Antes salía de golpes, paseos y un techo escondido: al comprar otro robot bajaba lo que ganaban los demás y
-- subir un nivel a veces no sumaba nada. Ahora cada robot gana SIEMPRE lo suyo, y comprar suma lo que dice:
--   monedas/min = RARITY[r].mine x potencia de su mina x (1 + 0,1 x nivel) x mutación x Miners.grade
--   (grade: los robots de cada parcela nueva son un poco mejores que los de la anterior)
RobotWork.PICADOR = 1.2 -- los picadores, un 20 % más
RobotWork.PRIMERA = 5 -- picando en la primera parcela, cinco veces más: tu primer robot tiene que notarse
RobotWork.AYUDANTE = 0.6 -- el ayudante de la geoda: monedas/s por punto de potencia, por la suya (0,20 a 0,35)
-- Rocas/s de cada robot, como mucho: así le da tiempo a llenar la mochila e ir a vender aunque el mostrador
-- esté lejos. Si gana más que eso, saca más de cada roca (tercer valor de rate).
RobotWork.MAX_ROCKS = 0.12

local function deepest(data): number
	return math.clamp(math.floor(tonumber(data.zones) or 1), 1, #Fields)
end

-- ¿Se pueden dejar robots en esa parcela? A la mina privada se va con ENVIAR, no eligiendo sitio.
function RobotWork.valid(data, place: any): boolean
	return type(place) == "number" and place == math.floor(place) and place >= 1 and place <= deepest(data)
end

-- Parcelas donde se puede dejar robots, de la más honda a la primera.
function RobotWork.places(data): { number }
	local list = {}
	for zone = deepest(data), 1, -1 do
		table.insert(list, zone)
	end
	return list
end

-- Parcela en la que trabajan los robots de ese tipo que ni te acompañan ni están en la mina privada.
function RobotWork.placeOf(data, minerId: string): number
	local wanted = type(data.robotMine) == "table" and data.robotMine[minerId]
	return if RobotWork.valid(data, wanted) then wanted else deepest(data)
end

-- Zona que decide cuánto se gana en ese sitio (en la mina privada, tu mejor parcela).
function RobotWork.zoneOf(data, place: any): number
	if place == RobotWork.PRIVATE then
		return deepest(data)
	end
	return math.clamp(tonumber(place) or 1, 1, #Fields)
end

------------------------------------------------------------------ MINA PRIVADA
-- Se manda a los robots con ENVIAR, ahí ganan un 20 % más, y se les trae con RECOGER, que vende en el acto lo que
-- lleven. Caben según las parcelas abiertas y sacan minerales de todas ellas y de ninguna otra. Si las ocho minas
-- del valle están ocupadas la cuenta es la misma y se les ve picar en su parcela.
-- data.minasPrivadas = { robots = { [id] = cuántos }, viajes = veces recogidos, ganado = monedas }
RobotWork.SEATS = { { zone = 2, seats = 1 }, { zone = 5, seats = 2 }, { zone = 8, seats = 3 }, { zone = 11, seats = 4 } }
RobotWork.MINE_BONUS = 1.2

-- Robots que caben ahora y con cuántas parcelas abiertas cabe otro más (nil si ya caben todos).
function RobotWork.seats(data): (number, number?)
	local seats, zones = 0, deepest(data)
	for _, row in RobotWork.SEATS do
		if zones < row.zone then
			return seats, row.zone
		end
		seats = row.seats
	end
	return seats, nil
end

-- La ficha de la mina, creada o arreglada si hace falta. Solo el servidor.
function RobotWork.mina(data)
	local mina = data.minasPrivadas
	if type(mina) ~= "table" then
		mina = {}
		data.minasPrivadas = mina
	end
	if type(mina.robots) ~= "table" then
		mina.robots = {}
	end
	for _, key in { "viajes", "ganado" } do
		local n = mina[key]
		if type(n) ~= "number" or n ~= n or n < 0 or n == math.huge then
			mina[key] = 0
		end
	end
	return mina
end

-- Quién está dentro de verdad: { [id] = cuántos } y el total. Nunca más de los que caben ni de los que trabajan,
-- diga lo que diga la partida. No escribe nada.
function RobotWork.inside(data): ({ [string]: number }, number)
	local out, used, seats = {}, 0, RobotWork.seats(data)
	local sent = type(data.minasPrivadas) == "table" and data.minasPrivadas.robots
	if seats == 0 or type(sent) ~= "table" then
		return out, used
	end
	local ids = {}
	for id in sent do
		if type(id) == "string" and Miners.byId[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids) -- siempre los mismos
	for _, id in ids do
		local n, count = sent[id], data.miners[id] or 0
		local working = count - math.min(data.followers[id] or 0, count)
		n = if type(n) == "number" and n == n then math.clamp(math.floor(n), 0, math.min(working, seats - used)) else 0
		if n > 0 then
			out[id] = n
			used += n
		end
	end
	return out, used
end

-- Dónde está el robot número n de ese tipo: primero los que te acompañan, luego los de la mina, luego la parcela.
function RobotWork.siteOf(data, id: string, n: number, inside: { [string]: number }?): any
	local count = data.miners[id] or 0
	local with = math.min(data.followers[id] or 0, count)
	if n <= with then
		return "conmigo"
	elseif n <= with + ((inside or RobotWork.inside(data))[id] or 0) then
		return RobotWork.PRIVATE
	end
	return RobotWork.placeOf(data, id)
end

-- El carácter de cada robot, siempre el mismo para la misma mochila: se nota en cómo se mueve.
local CHARACTERS = { "alegre", "valiente", "curioso", "dormilon", "presumido", "grunon" }
function RobotWork.caracter(key: string): string
	local sum = 0
	for i = 1, #key do
		sum = (sum * 31 + string.byte(key, i)) % 1000003
	end
	return CHARACTERS[sum % #CHARACTERS + 1]
end

-- Una roca de la mina: de cualquier parcela abierta, más de las hondas. Las dos tiradas, en [0, 1).
function RobotWork.loot(data, rollZone: number, rollRock: number): (any, number)
	local zones = deepest(data)
	local at, zone = rollZone * zones * (zones + 1) / 2, zones
	for i = 1, zones do
		at -= i
		if at < 0 then
			zone = i
			break
		end
	end
	return RobotWork.pickRock(zone, rollRock), zone
end

function RobotWork.placeName(data, place: any): string
	if place == RobotWork.PRIVATE then
		return "Mi mina"
	end
	local field = Fields[RobotWork.zoneOf(data, place)]
	return field and field.name or "Mina"
end

-- Robots que trabajan en cada mina: { [mina] = { [id] = cuántos } }. Los que te acompañan, no.
-- Los ayudantes excepcionales comparten un único puesto extra. No entran
-- en miners, followers ni robotMine. Esta clave solo vive en la cuadrilla.
local share={C=.20,PC=.222,R=.244,E=.266,L=.288,M=.31}
function RobotWork.helper(data)
	local bb=data.brainbots
	if type(bb)~="table" or type(bb.owned)~="table" or type(bb.active)~="string" or bb.active=="" then return nil end
	local row=bb.owned and bb.owned[bb.active]
	if type(row)~="table" then return nil end
	local config=require(Shared.Config.Brainbots)
	local def=config.byId[bb.active]
	if not def then return nil end
	local zone=deepest(data)
	local level=math.clamp(tonumber(row.level) or 0,0,config.MAX_LEVEL)
	local power=math.min(.35,(share[def.rarity] or .2)+level*.008)
	return {id="@"..def.id, zone=zone, power=power, interval=math.max(.41,.79/math.sqrt(power/.2))}
end

function RobotWork.crews(data)
	local crews, inside = {}, RobotWork.inside(data)
	local function add(place: any, id: string, n: number)
		if n > 0 then
			crews[place] = crews[place] or {}
			crews[place][id] = n
		end
	end
	for id, count in data.miners do
		if Miners.byId[id] then
			local there = inside[id] or 0
			add(RobotWork.PRIVATE, id, there)
			add(RobotWork.placeOf(data, id), id, count - math.min(data.followers[id] or 0, count) - there)
		end
	end
	local extra=RobotWork.helper(data)
	if extra then
		local place=extra.zone
		crews[place]=crews[place] or {}
		crews[place][extra.id]=1
	end
	return crews
end

-- Monedas por segundo de UN robot (o del ayudante) en esa zona, sin acarreadores ni multiplicador.
local function earns(data, id: string, zone: number, helper, level: number?): number
	local power = Fields[zone].requiredPower
	if helper and id == helper.id then
		return RobotWork.AYUDANTE * helper.power * power
	end
	local def = Miners.byId[id]
	if not def then
		return 0
	end
	level = level or type(data.minerLevels) == "table" and data.minerLevels[id] or 0
	return Miners.RARITY[def.rarity].mine / 60 * power * Miners.grade(def) * (1 + Miners.LEVEL_BONUS * level)
		* (if def.mutation then Miners.MUTATIONS[def.mutation].mult else 1)
		* (if def.role == "picador" then RobotWork.PICADOR else 1)
		-- Por dónde pica, no por cuántas parcelas tienes: al abrir Setas, el que se quedaba en Pradera caía de
		-- 10,8 a 2,2 por minuto sin moverse (josemi, 25-12). En Setas gana aún más (17), así que mudarse compensa.
		* (if zone == 1 then RobotWork.PRIMERA else 1)
end

-- Lo que gana cada robot de ese tipo en su parcela, también si está guardado (monedas por segundo, sin multiplicador).
-- level = con otro nivel que el suyo. Hasta la entrega 5 ahí iba «tiene mina» (true o false), y las geodas de quien ya
-- la tenía no se abrían: lo que no sea un número no cuenta.
function RobotWork.each(data, id: string, level: any): number
	return earns(data, id, RobotWork.placeOf(data, id), nil, if type(level) == "number" then level else nil)
end
-- Lo mismo en la mina privada: pica en su mejor parcela abierta y con el extra de la mina.
function RobotWork.enMina(data, id: string, level: any): number
	return earns(data, id, RobotWork.zoneOf(data, RobotWork.PRIVATE), nil, if type(level) == "number" then level else nil) * RobotWork.MINE_BONUS
end

-- Lo que deja una roca de esa mina, de media: a secas y con los acarreadores (Formulas.mineRock).
local function averageRock(data, place: any): (number, number)
	local total, plain, real = 0, 0, 0
	for _, def in Fields[RobotWork.zoneOf(data, place)].rocks do
		local _, worth = Formulas.mineRock(data, def)
		total += def.weight
		plain += def.value * Mine.ROCK_VALUE * def.weight
		real += worth * def.weight
	end
	return plain / total * RobotWork.ORES_PER_ROCK, real / total * RobotWork.ORES_PER_ROCK
end

-- Una cuadrilla en una mina: rocas por segundo, monedas por segundo (sin multiplicador) y cuánto rinde de
-- más cada roca (1 = lo normal). MinerService saca esas rocas y las mete en las mochilas con ese valor.
function RobotWork.rate(data, place: any, crew: { [string]: number }): (number, number, number)
	local plain, real = averageRock(data, place)
	local zone, helper = RobotWork.zoneOf(data, place), RobotWork.helper(data)
	local wanted, hands = 0, 0
	for id, count in crew do
		local coins = if count > 0 then earns(data, id, zone, helper) else 0
		if place == RobotWork.PRIVATE then
			coins *= RobotWork.MINE_BONUS
		end
		if coins > 0 then
			wanted += count * coins / plain
			hands += count
		end
	end
	local rocks = math.min(wanted, hands * RobotWork.MAX_ROCKS)
	return rocks, wanted * real, if rocks > 0 then wanted / rocks else 1
end

-- RELEVO: con el equipo lleno, un robot mejor ocupa el sitio de otro, con SU NIVEL, y el otro descansa en el
-- almacén (nadie se pierde y lo gastado en mejoras tampoco). Los que te acompañan no se tocan.
-- Se compara lo que gana el EQUIPO ENTERO antes y después, no un robot con otro: quitar a un acarreador quita también
-- su bono a los demás (josemi, 25-12: con la Recicladora sola, pagar 5,6 M por Nubetrón hacía perder 5.434 al minuto).

-- Copia de la partida con lo que mueven una compra, un relevo, una mejora y un envío: se prueba en ella y no en la de verdad.
local function rehearsal(data)
	local trial = table.clone(data)
	for _, key in { "miners", "minerLevels", "stored", "followers" } do
		trial[key] = table.clone(data[key] or {})
	end
	local mina = data.minasPrivadas
	if type(mina) == "table" and type(mina.robots) == "table" then
		trial.minasPrivadas = { robots = table.clone(mina.robots) }
	end
	return trial
end

-- weakest = a quién tiene que relevar el robot id para que el equipo gane lo máximo, y cuánto más gana (monedas/s sin
-- multiplicador). nil y 0 si con ninguno se gana más. now = RobotWork.total de ahora, si ya se sabe.
function RobotWork.weakest(data, id: string, now: number?): (string?, number)
	local total = now or (RobotWork.total(data))
	local pick, most = nil, total * 1e-6
	local ids = {}
	for other, count in data.miners do
		if Miners.byId[other] and other ~= id and count > math.min(data.followers[other] or 0, count) then
			table.insert(ids, other)
		end
	end
	table.sort(ids) -- siempre el mismo
	for _, other in ids do
		local trial = rehearsal(data)
		RobotWork.relieve(trial, other, id)
		local gain = RobotWork.total(trial) - total
		if gain > most then
			pick, most = other, gain
		end
	end
	return pick, if pick then most else 0
end

-- Hace el relevo en esos datos: worst descansa y entra uno más de id con el nivel del que se va. Si el que se va
-- era de los que estaban en la mina privada, el nuevo ocupa también ese sitio.
function RobotWork.relieve(data, worst: string, id: string)
	local before = RobotWork.inside(data)[worst] or 0
	data.miners[worst] -= 1
	data.stored[worst] = (data.stored[worst] or 0) + 1
	data.miners[id] = (data.miners[id] or 0) + 1
	data.minerLevels[id] = math.max(data.minerLevels[id] or 0, data.minerLevels[worst] or 0)
	if before > (RobotWork.inside(data)[worst] or 0) then
		local sent = data.minasPrivadas.robots
		sent[worst] = if before > 1 then before - 1 else nil
		sent[id] = (RobotWork.inside(data)[id] or 0) + 1
	end
end

-- ENVIAR uno de ese tipo a la mina privada, en esos datos: va el que está en la parcela; si no hay, uno de los que te
-- acompañan; si no, uno del almacén, si cabe otro trabajando. Contesta false y por qué si no se puede, sin tocar nada:
-- "cerrada", "llena", "dentro" (ya están todos), "falta" (no tiene ninguno) o "equipo" (no cabe otro trabajando).
function RobotWork.enviar(data, id: string): (boolean, string?)
	local seats = RobotWork.seats(data)
	local inside, used = RobotWork.inside(data)
	if seats == 0 then
		return false, "cerrada"
	elseif used >= seats then
		return false, "llena"
	end
	local there, count = inside[id] or 0, data.miners[id] or 0
	local with = math.min(data.followers[id] or 0, count)
	if count - with - there <= 0 then
		if with > 0 then
			data.followers[id] = with - 1
		elseif (data.stored[id] or 0) <= 0 then
			return false, if count > 0 then "dentro" else "falta"
		elseif Formulas.minerCount(data) >= Formulas.mineSlots(data) then
			return false, "equipo"
		else
			data.stored[id] -= 1
			data.miners[id] = count + 1
		end
	end
	-- Lo que hay dentro de verdad, uno más: así una partida con la ficha rara queda arreglada.
	local mina = RobotWork.mina(data)
	mina.robots = inside
	mina.robots[id] = there + 1
	return true
end

-- Los que conviene tener en la mina: los que más suman al entrar, sin quitarte a los que te acompañan. { [id] = cuántos }
-- y cuánto más gana así el equipo (monedas/s sin multiplicador; 0 si ya están los mejores).
function RobotWork.mejores(data, now: number?): ({ [string]: number }, number)
	local seats, list = RobotWork.seats(data), {}
	for id, count in data.miners do
		if Miners.byId[id] then
			local plus = RobotWork.enMina(data, id) - RobotWork.each(data, id)
			for _ = 1, math.min(count - math.min(data.followers[id] or 0, count), seats) do
				table.insert(list, { id = id, plus = plus })
			end
		end
	end
	table.sort(list, function(a, b)
		return if a.plus == b.plus then a.id < b.id else a.plus > b.plus
	end)
	local best = {}
	for i = 1, math.min(seats, #list) do
		best[list[i].id] = (best[list[i].id] or 0) + 1
	end
	local total = now or (RobotWork.total(data))
	local trial = rehearsal(data)
	RobotWork.mina(trial).robots = best
	local gain = RobotWork.total(trial) - total
	return best, if gain > total * 1e-6 then gain else 0
end

-- ENTREGAR un robot (geodas, premios): a trabajar si cabe; si no, al almacén, que no tiene tope. Un repetido es
-- otro robot de verdad, con su propia mochila. No cede el turno: se llama en el mismo paso en que se cobra, y
-- quien la llama responde de no repetir la operación. Después, MinerService.cambiado(player).
--   -> { id, donde = "trabaja" | "almacen", nuevo, cuantos, releva? } o nil si ese robot no existe.
function RobotWork.entregar(data, id: any)
	if type(id) ~= "string" or not Miners.byId[id] then
		return nil
	end
	local fits = Formulas.minerCount(data) < Formulas.mineSlots(data)
	local list = if fits then data.miners else data.stored
	local new = not data.dex[id] -- el premio de cada 10 lo da MissionService.apuntar, al avisar a MinerService
	list[id] = (list[id] or 0) + 1
	data.dex[id] = data.dex[id] or true
	return {
		id = id, donde = if fits then "trabaja" else "almacen", nuevo = new, cuantos = (data.miners[id] or 0) + (data.stored[id] or 0),
		releva = if fits then nil else RobotWork.weakest(data, id),
	}
end

-- Ganancia marginal real a precios actuales, incluidas las demás cuadrillas.
function RobotWork.extraPerMinute(data, id)
	local trial=table.clone(data)
	trial.brainbots=table.clone(data.brainbots)
	trial.brainbots.owned=table.clone(data.brainbots.owned)
	trial.brainbots.owned[id]=trial.brainbots.owned[id] or {level=0}
	trial.brainbots.active=""
	local without=RobotWork.total(trial)
	trial.brainbots.active=id
	local with=RobotWork.total(trial)
	return math.max(0,with-without)*60*Formulas.coinMultiplier(data)*Formulas.sellBonus(data)
end

-- Lo que sacan todas tus minas: monedas por segundo sin multiplicador, y el detalle por mina.
function RobotWork.total(data): (number, { [any]: { rocks: number, coins: number } })
	local sum, detail = 0, {}
	for place, crew in RobotWork.crews(data) do
		local rocks, coins = RobotWork.rate(data, place, crew)
		detail[place] = { rocks = rocks, coins = coins }
		sum += coins
	end
	return sum, detail
end

-- Lo que saca cada tipo de robot (y el ayudante especial), en monedas por segundo sin multiplicador.
-- Entre todos suman lo mismo que total: la tienda enseña lo que gana cada uno.
function RobotWork.share(data): { [string]: number }
	local out = {}
	for place, crew in RobotWork.crews(data) do
		for id, count in crew do
			out[id] = (out[id] or 0) + select(2, RobotWork.rate(data, place, { [id] = count }))
		end
	end
	return out
end

-- Elige el mineral de una roca de esa zona según sus pesos. roll en [0, 1).
function RobotWork.pickRock(zone: number, roll: number)
	local field = Fields[math.clamp(zone, 1, #Fields)]
	local total = 0
	for _, def in field.rocks do
		total += def.weight
	end
	local at = roll * total
	for _, def in field.rocks do
		at -= def.weight
		if at < 0 then
			return def
		end
	end
	return field.rocks[#field.rocks]
end

------------------------------------------------------------------ PRECIOS CON MONEDAS
-- Lo que vale un robot de esa rareza en tu zona más alta (con su mutación).
function RobotWork.worth(data, minerId: string): number
	local def = Miners.byId[minerId]
	if not def then
		return math.huge
	end
	return Formulas.minerPrice(def, data) * (if def.mutation then Miners.MUTATIONS[def.mutation].mult else 1)
end

-- Monedas del siguiente nivel en la tienda (todos los robots de ese tipo suben juntos).
function RobotWork.upgradeCost(data, minerId: string): number?
	local def = Miners.byId[minerId]
	if not def then
		return nil
	end
	local level = (type(data.minerLevels) == "table" and data.minerLevels[minerId]) or 0
	if level >= Miners.MAX_LEVEL then
		return nil
	end
	return Miners.round(RobotWork.worth(data, minerId) * Miners.UPGRADE_COINS * Miners.UPGRADE_COINS_GROWTH ^ level)
end

------------------------------------------------------------------ CUÁNTO SUMA DE VERDAD UNA COMPRA
-- La tienda enseña lo que subirían tus minas y avisa si la compra tardaría más de WEAK_MINUTES en pagarse
-- sola (subir de nivel cuesta cada vez más y da siempre lo mismo).
RobotWork.WEAK_MINUTES = 120

-- Lo que cambian tus minas, en monedas/s sin multiplicador, con un robot más de ese tipo ("buy"), con el mejor
-- relevo posible ("swap"; 0 si ninguno mejora: entonces nadie se mueve), con un nivel más ("up") o con uno de los tuyos
-- enviado a la mina privada ("mine"; 0 si no se puede).
-- now = RobotWork.total de ahora, si ya se sabe. No toca data ni maquilla el resultado.
function RobotWork.gain(data, id: string, what: string, now: number?): number
	local total = now or (RobotWork.total(data))
	if what == "swap" then
		return (select(2, RobotWork.weakest(data, id, total)))
	end
	local trial = rehearsal(data)
	if what == "up" then
		trial.minerLevels[id] = (trial.minerLevels[id] or 0) + 1
	elseif what == "mine" then
		if not RobotWork.enviar(trial, id) then
			return 0
		end
	else
		trial.miners[id] = (trial.miners[id] or 0) + 1
	end
	return RobotWork.total(trial) - total
end

-- Quién sale del almacén si hay un sitio más: el que más sube lo que gana el EQUIPO ENTERO, y cuánto (monedas/s sin
-- multiplicador). nil y 0 si no descansa nadie. Un acarreador puede valer más por el bono que da que por lo que saca él.
-- Lo usan la tienda, la guía y la compra del sitio, para que salga el que se anuncia (josemi, 25-12: con la Estrella en la
-- mina privada aconsejaba a Ballena, +472.250, y salía Pulpotrón, +398.772).
function RobotWork.suplente(data, now: number?): (string?, number)
	local total = now or (RobotWork.total(data))
	local ids = {}
	for id, count in data.stored do
		if count > 0 and Miners.byId[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids) -- si dos empatan, siempre el mismo
	local pick, most = nil, 0
	for _, id in ids do
		local gain = RobotWork.gain(data, id, "buy", total)
		if not pick or gain > most then
			pick, most = id, gain
		end
	end
	return pick, most
end

-- ¿Tarda demasiado en pagarse?
function RobotWork.weak(cost: number, perMinute: number): boolean
	return perMinute * RobotWork.WEAK_MINUTES < cost
end

-- Precio de un hueco más (la mejora «Huecos de robots» de la mina), o nil si ya no hay más.
function RobotWork.slotCost(data): number?
	return Formulas.mineUpgradeCost(data, "Slots")
end

return RobotWork
