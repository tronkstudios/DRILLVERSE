-- Trabajo por mina y rendimiento de los robots con mochila.
--
-- Cada robot que no te acompaña trabaja en una MINA: la de una zona que ya has abierto (1 a 12) o,
-- cuando el mapa la tenga, tu MINA PRIVADA ("privada", la parcela de PlotService). Se guarda por
-- tipo de robot en data.robotMine[id] (campo nuevo, se crea al elegir; si falta, va a la mejor mina).
--   * En la mina privada pican rocas de verdad (MinerService.workAtMine, como siempre).
--   * En las minas de zona la cuenta es la de abajo (rate) y lo que sacan va a sus mochilas;
--     MinerService pone los robots en la boca de esa mina para que se vea que trabajan.
-- Compartido por servidor y cliente (la tienda enseña lo mismo que cobra el servidor).
local Shared = script.Parent
local Fields = require(Shared.Config.Fields)
local Drills = require(Shared.Config.Drills)
local Miners = require(Shared.Config.Miners)
local Formulas = require(Shared.Formulas)

local RobotWork = {}
RobotWork.PRIVATE = "privada"
RobotWork.ORES_PER_ROCK = 4 -- minerales por roca (los mismos que en la mina privada)
RobotWork.TECHO = 0.6 -- techo: monedas/s por punto de potencia de tu parcela más alta
RobotWork.WALK_SECONDS = 2 -- de una roca a otra (el mismo supuesto que Enganche y robots.py)

local function deepest(data): number
	return math.clamp(math.floor(tonumber(data.zones) or 1), 1, #Fields)
end

-- ¿Se puede trabajar ahí? hasPrivate = el jugador tiene parcela en el mapa.
function RobotWork.valid(data, place: any, hasPrivate: boolean?): boolean
	if place == RobotWork.PRIVATE then
		return hasPrivate == true
	end
	return type(place) == "number" and place == math.floor(place) and place >= 1 and place <= deepest(data)
end

-- Minas donde se puede dejar robots, de la más honda a la primera (la privada delante, si hay).
function RobotWork.places(data, hasPrivate: boolean?): { any }
	local list = {}
	if hasPrivate then
		table.insert(list, RobotWork.PRIVATE)
	end
	for zone = deepest(data), 1, -1 do
		table.insert(list, zone)
	end
	return list
end

-- Mina en la que trabajan los robots de ese tipo que no te acompañan.
function RobotWork.placeOf(data, minerId: string, hasPrivate: boolean?): any
	local wanted = type(data.robotMine) == "table" and data.robotMine[minerId]
	if RobotWork.valid(data, wanted, hasPrivate) then
		return wanted
	end
	return if hasPrivate then RobotWork.PRIVATE else deepest(data)
end

-- Zona cuyos minerales salen en esa mina (la privada saca los de su nivel, Formulas.mineTier).
function RobotWork.zoneOf(data, place: any): number
	if place == RobotWork.PRIVATE then
		return Formulas.mineTier(data)
	end
	return math.clamp(tonumber(place) or 1, 1, #Fields)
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

function RobotWork.crews(data, hasPrivate: boolean?)
	local crews = {}
	for id, count in data.miners do
		local working = Miners.byId[id] and count - math.min(data.followers[id] or 0, count) or 0
		if working > 0 then
			local place = RobotWork.placeOf(data, id, hasPrivate)
			crews[place] = crews[place] or {}
			crews[place][id] = working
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

-- Rocas por segundo y monedas por segundo (sin multiplicador) de una cuadrilla en una mina.
-- La misma cuenta que validó tools/economia/robots.py para la mina privada: cada robot tarda
-- golpes x intervalo + el paseo por roca, y no pueden romper más rocas de las que vuelven a salir
-- (Formulas.mineRocks / mineRespawn: las mejoras de mina valen en todas las minas).
local function rawRate(data, place: any, crew: { [string]: number }): (number, number)
	local field = Fields[RobotWork.zoneOf(data, place)]
	local total, value = 0, 0
	local rocks = {}
	for _, def in field.rocks do
		local hp, worth = Formulas.mineRock(data, def)
		total += def.weight
		value += worth * def.weight
		table.insert(rocks, { hp = hp, weight = def.weight })
	end
	local perSecond = 0
	local average=value/math.max(total,1)*RobotWork.ORES_PER_ROCK
	local helper=RobotWork.helper(data)
	for id, count in crew do
		local def = Miners.byId[id]
		if def and count > 0 then
			local damage, seconds = math.max(Formulas.minerPower(data, id), 1e-6), 0
			for _, rock in rocks do
				seconds += (math.ceil(rock.hp / damage) * def.interval + RobotWork.WALK_SECONDS) * rock.weight / total
			end
			perSecond += count / seconds
		elseif helper and id==helper.id and place==helper.zone and count==1 and average>0 then
			-- Fracción del mismo techo bruto. Se convierte en rocas aquí, pasa por
			-- el factor común y se paga una sola vez por VentaRobotsService.
			local target=RobotWork.cap(data)*helper.power
			perSecond+=math.min(1/(helper.interval*3+RobotWork.WALK_SECONDS),target/average)
		end
	end
	return perSecond, perSecond * value / total * RobotWork.ORES_PER_ROCK
end

-- TECHO (20-12-2026): entre todos tus robots nunca sacan más de TECHO x potencia de tu parcela más alta (monedas/s).
-- Cada robot de más suma un poco menos: real = techo x (1 - e^(-bruto / techo)).
function RobotWork.cap(data): number
	return RobotWork.TECHO * Fields[deepest(data)].requiredPower
end

function RobotWork.factor(data): number
	local raw = 0
	for place, crew in RobotWork.crews(data, false) do
		raw += select(2, rawRate(data, place, crew))
	end
	if raw <= 0 then
		return 1
	end
	local cap = RobotWork.cap(data)
	return cap * (1 - math.exp(-raw / cap)) / raw
end

function RobotWork.rate(data, place: any, crew: { [string]: number }): (number, number)
	local rocks, coins = rawRate(data, place, crew)
	local factor = RobotWork.factor(data)
	return rocks * factor, coins * factor
end

-- Ganancia marginal real a precios actuales, incluidas las demás cuadrillas.
function RobotWork.extraPerMinute(data, id)
	local trial=table.clone(data)
	trial.brainbots=table.clone(data.brainbots)
	trial.brainbots.owned=table.clone(data.brainbots.owned)
	trial.brainbots.owned[id]=trial.brainbots.owned[id] or {level=0}
	trial.brainbots.active=""
	local without=RobotWork.total(trial,false)
	trial.brainbots.active=id
	local with=RobotWork.total(trial,false)
	return math.max(0,with-without)*60*Formulas.coinMultiplier(data)
end

-- Lo que sacan todas tus minas: monedas por segundo sin multiplicador, y el detalle por mina.
function RobotWork.total(data, hasPrivate: boolean?): (number, { [any]: { rocks: number, coins: number } })
	local sum, detail = 0, {}
	for place, crew in RobotWork.crews(data, hasPrivate) do
		local rocks, coins = RobotWork.rate(data, place, crew)
		detail[place] = { rocks = rocks, coins = coins }
		sum += coins
	end
	return sum, detail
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
	local mutation = def.mutation and Miners.MUTATIONS[def.mutation].mult or 1
	return Miners.SHOP_POWER * Fields[deepest(data)].requiredPower * (Miners.RARITY[def.rarity].price or 1) * mutation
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
	return math.max(math.floor(RobotWork.worth(data, minerId) * Miners.UPGRADE_COINS * Miners.UPGRADE_COINS_GROWTH ^ level), 1)
end

------------------------------------------------------------------ CUÁNTO SUMA DE VERDAD UNA COMPRA
-- Con el TECHO, cada robot de más suma menos. La tienda enseña lo que subirían tus minas y avisa si
-- la compra tardaría más de WEAK_MINUTES en pagarse sola. Medido (entregas/economia-pruebas/resultados/
-- avisos.md): quien compra todo lo que puede llega al taladro 14 en 26,8 h con el aviso y en 38,8 h sin él.
RobotWork.WEAK_MINUTES = 120

-- Lo que subirían tus minas, en monedas/s sin multiplicador, con un robot más de ese tipo ("buy") o
-- con un nivel más ("up"). now = RobotWork.total de ahora, si ya se sabe. No toca data.
function RobotWork.gain(data, hasPrivate: boolean?, id: string, what: string, now: number?): number
	local trial = table.clone(data)
	if what == "buy" then
		trial.miners = table.clone(data.miners)
		trial.miners[id] = (trial.miners[id] or 0) + 1
	else
		trial.minerLevels = table.clone(data.minerLevels)
		trial.minerLevels[id] = (trial.minerLevels[id] or 0) + 1
	end
	local after = RobotWork.total(trial, hasPrivate) -- solo el primer valor
	return math.max(after - (now or (RobotWork.total(data, hasPrivate))), 0)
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
