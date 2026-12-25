-- Todas las fórmulas del juego, compartidas por servidor y cliente.
local Shared = script.Parent
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)
local Mine = require(Shared.Config.Mine)
local Quests = require(Shared.Config.Quests)
local Drops = require(Shared.Config.Drops)
local Gacha = require(Shared.Config.Gacha)
local Legacy = require(Shared.Config.Legacy)
local Products = require(Shared.Config.Products)
local Rebirth = require(Shared.Config.Rebirth)
local LuckyBlock = require(Shared.Config.LuckyBlock)
local Parcelas = require(Shared.Config.Parcelas)
local Regiones = require(Shared.Config.Regiones)

local Formulas = {}

Formulas.BASE_HITS_PER_SECOND = 4
Formulas.BASE_BACKPACK = 25
Formulas.BASE_SHINY_CHANCE = 0.004 -- por tirada (hay 3 por roca): el peso de «shiny» en Config/Drops
Formulas.SHINY_MULTIPLIER = 5
Formulas.UPGRADE_GROWTH = 1.20 -- por defecto; cada mejora puede traer el suyo (Upgrades[kind].growth)
Formulas.UPGRADE_COST_FLOOR = 300 -- base mínima del coste (el primer taladro es gratis)
Formulas.ALBUM_BONUS = 0.05 -- +5 % de monedas por cada mineral raro del álbum

-- Potencia del taladro sin ayudas: es la que pide cada puerta.
function Formulas.basePower(data)
	return Drills[data.drill].power * (1 + Upgrades.Power.perLevel * data.upgrades.Power)
end

-- Potencia con la que golpeas: la del taladro más lo que suman tus robots mecánicos.
function Formulas.power(data)
	local legacy = Legacy.effects(data)
	return Formulas.basePower(data) * (1 + Formulas.roleBonus(data, "mecanico", true) / 100) * Formulas.levelBonus(data) * legacy.power / legacy.hardness
		* Rebirth.mult(data, "Power") * Formulas.prismPower(data)
end

-- Taladro Prisma del Bloque de la Suerte: +10 % de potencia para siempre. Como Brazo fuerte, no
-- cuenta para las puertas (basePower): ayuda a picar, no salta plantas.
function Formulas.prismPower(data)
	local lucky = data.lucky
	local owned = type(lucky) == "table" and type(lucky.owned) == "table" and lucky.owned.TaladroPrisma
	return if owned then 1 + LuckyBlock.byId.TaladroPrisma.power else 1
end

-- Lo que paga de más el renacer al vender (mochila y Caja Fuerte). Ver Config/Rebirth.
function Formulas.sellBonus(data)
	return Rebirth.sellBonus(data)
end

------------------------------------------------------------------ NIVEL DE JUGADOR
-- Sin tope. Cada nivel da +2 % de potencia y pide 100 x nivel de experiencia.
-- La experiencia sale de las misiones, los encargos y las cápsulas.
Formulas.LEVEL_BONUS = 0.02
Formulas.XP_PER_LEVEL = 100
Formulas.FRIEND_XP = 0.10 -- +10 % de experiencia si hay un amigo tuyo en el servidor

function Formulas.xpNeed(level)
	return Formulas.XP_PER_LEVEL * level
end

function Formulas.levelBonus(data)
	return 1 + Formulas.LEVEL_BONUS * ((data.level or 1) - 1)
end

-- Suma experiencia y devuelve cuántos niveles se han subido.
function Formulas.addXp(data, amount)
	data.xp = (data.xp or 0) + math.max(0, math.floor(amount))
	data.level = data.level or 1
	local gained = 0
	while data.xp >= Formulas.xpNeed(data.level) do
		data.xp -= Formulas.xpNeed(data.level)
		data.level += 1
		gained += 1
	end
	return gained
end

function Formulas.hitsPerSecond(data)
	return ((Drills[data.drill].speed or Formulas.BASE_HITS_PER_SECOND) + Upgrades.Speed.perLevel * data.upgrades.Speed) * Legacy.effects(data).speed
		* Rebirth.mult(data, "Speed") * LuckyBlock.boost(data, "speed")
end

-- more: niveles de más, para decir cuánto cabrá con la siguiente mejora.
function Formulas.backpackCapacity(data, more)
	return math.floor((Formulas.BASE_BACKPACK + Upgrades.Backpack.perLevel * (data.upgrades.Backpack + (more or 0))) * Legacy.effects(data).backpack * Rebirth.mult(data, "Backpack"))
end

-- Suerte de las tiradas de roca (Config/Drops): puntos que se suman a las filas «lucky».
-- Mejora Suerte: +0,1 puntos de % por nivel. Robots buscadores que te acompañan: su bonus
-- (un buscador común, +0,02 puntos; uno mítico, +0,15). La Estirpe lo multiplica. Tope en Drops.MAX_LUCK.
function Formulas.dropLuck(data)
	local base = Formulas.BASE_SHINY_CHANCE
	local bonus = Upgrades.Luck.perLevel * data.upgrades.Luck + Formulas.roleBonus(data, "buscador", true) / 100
	return math.clamp((base + bonus) * Legacy.effects(data).shiny - base, 0, Drops.MAX_LUCK)
end

-- Probabilidad de brillante en cada una de las tres tiradas.
function Formulas.shinyChance(data)
	return Formulas.BASE_SHINY_CHANCE + Formulas.dropLuck(data)
end

function Formulas.coinMultiplier(data)
	local found = 0
	for _ in data.album do
		found += 1
	end
	local legacy = Legacy.effects(data)
	local rain = legacy.rain and (data.legacy.rainUntil or 0) > os.time() and 2 or 1
	return (1 + Formulas.ALBUM_BONUS * found) * (data.doubleCoins and 2 or 1) * legacy.coins * legacy.value * rain
end

-- Nivel máximo que deja tu taladro actual: las mejoras que se conservan (keep) se van
-- desbloqueando perDrill niveles por taladro.
function Formulas.upgradeCap(data, kind)
	local up = Upgrades[kind]
	if up.keep and up.perDrill then
		return math.min(up.maxLevel, up.perDrill * data.drill)
	end
	return up.maxLevel
end

function Formulas.upgradeCost(data, kind)
	local up = Upgrades[kind]
	local level = data.upgrades[kind] or 0 -- las Botas no estaban en las partidas viejas
	if level >= Formulas.upgradeCap(data, kind) then
		return nil
	end
	local base = math.max(Drills[data.drill].price, Formulas.UPGRADE_COST_FLOOR)
	return math.max(math.floor(base * up.costPct * (up.growth or Formulas.UPGRADE_GROWTH) ^ level), 1)
end

------------------------------------------------------------------ ZONAS Y ENCARGOS
-- Los tres encargos de cada zona se repiten por niveles (Quests.BOARD).
-- data.missions[zona][i] = progreso del nivel actual; data.boardLevels[zona][i] = niveles hechos.
function Formulas.missionProgress(data, fieldId, index)
	local progress = data.missions[tostring(fieldId)]
	return progress and progress[index] or 0
end

function Formulas.boardLevel(data, fieldId, index)
	local levels = data.boardLevels[tostring(fieldId)]
	return levels and levels[index] or 0
end

-- Meta del nivel level (1 = el primero) del encargo index de la zona.
-- data (opcional): si ya terminó esta planta en una vida anterior, el nivel 1 pide la mitad
-- («Ya conoces la planta», Config/Rebirth). Sin data, la meta normal.
function Formulas.boardGoal(fieldId, index, level, data)
	local base = Fields[fieldId].missions[index].goal
	if level == 1 and data and Rebirth.known(data, fieldId) then
		base = math.max(1, math.ceil(base * Rebirth.KNOWN_GOAL))
	end
	-- Al menos una más por nivel: con metas pequeñas (la geoda gigante pide 1) el redondeo repetía
	-- la misma meta en dos niveles seguidos y se cobraban casi gratis.
	return math.max(math.floor(base * Quests.BOARD.GOAL_GROWTH ^ (level - 1) + 0.5), base + level - 1)
end

-- Premio del nivel level: monedas (antes del multiplicador) y tuercas.
function Formulas.boardReward(fieldId, level)
	local B = Quests.BOARD
	-- Parte del precio del taladro siguiente al de la zona: el premio vale lo mismo, en tiempo
	-- de juego, en la primera zona que en la última (antes eran 120 x potencia: en las tres
	-- primeras zonas los encargos pagaban varios taladros de golpe).
	local drill = Drills[math.min(fieldId + 1, #Drills)]
	return math.max(math.floor(drill.price * B.REWARD_PCT * B.REWARD_GROWTH ^ (level - 1)), 10), B.TUERCAS * level
end

-- El nivel que toca ahora del encargo (el siguiente sin hacer).
function Formulas.boardCurrent(data, fieldId, index)
	return Formulas.boardLevel(data, fieldId, index) + 1
end

-- La zona siguiente se abre con el nivel 1 de los tres encargos.
function Formulas.missionsDone(data, fieldId)
	for i in Fields[fieldId].missions do
		if Formulas.boardLevel(data, fieldId, i) < 1 then
			return false
		end
	end
	return true
end

-- Velocidad al andar: la base del modo parcelas y las Botas (Config/Upgrades).
function Formulas.walkSpeed(data)
	local boots = Upgrades.Botas
	local level = boots and type(data.upgrades) == "table" and tonumber(data.upgrades.Botas) or 0
	return Parcelas.WALK_SPEED + (if boots then boots.perLevel * level else 0)
end

-- Una zona se abre con la potencia y con los encargos de la anterior. Una vez
-- abierta, se queda abierta. En modo parcelas (Config/Parcelas), con la potencia y las seis capas de la
-- anterior, contadas por jugador (Config/Regiones; josemi, 25-12).
function Formulas.fieldUnlocked(data, fieldId)
	local field = Fields[fieldId]
	if not field then
		return false
	end
	if data.zones >= fieldId then
		return true
	end
	if data.zones ~= fieldId - 1 or Formulas.basePower(data) < field.requiredPower then
		return false
	end
	if Parcelas.ON then
		return Regiones.capas(data, fieldId - 1) >= Regiones.CAPAS
	end
	return Formulas.missionsDone(data, fieldId - 1)
end

------------------------------------------------------------------ CÁPSULAS
function Formulas.dexCount(data)
	local total = 0
	for _ in data.dex or {} do
		total += 1
	end
	return total
end

-- Suerte de las cápsulas y su desglose (para enseñarlo en la máquina). Solo se gana jugando.
function Formulas.gachaLuck(data)
	local parts = {}
	local luck = 1
	local estirpe = Legacy.effects(data).luck
	if estirpe > 1 then
		luck *= estirpe
		table.insert(parts, { name = "Estirpe", mult = estirpe })
	end
	local steps = math.floor(Formulas.dexCount(data) / Gacha.DEX_STEP)
	if steps > 0 then
		local mult = 1 + Gacha.LUCK.dexStep * steps
		luck *= mult
		table.insert(parts, { name = "Robodéx", mult = mult })
	end
	return math.min(luck, Gacha.LUCK_CAP), parts
end

-- Precio en monedas de una geoda: según la zona más alta que has abierto, igual en las tres colecciones.
-- El único descuento es el del mutador Fiebre de La Estirpe. Segundo valor: el precio sin descuento.
function Formulas.capsulePrice(data, _capsuleId)
	local normal = Gacha.precio(data.zones)
	return math.floor(normal * Legacy.effects(data).capsulePrice), normal
end

function Formulas.capsuleUnlocked(data, capsuleId)
	local capsule = Gacha.CAPSULES[capsuleId]
	return capsule ~= nil and data.zones >= capsule.firstZone
end

------------------------------------------------------------------ ROBOTS
function Formulas.minerDef(minerId)
	return Miners.byId[minerId]
end

-- Potencia base de los robots: la de tu zona más alta.
function Formulas.robotBase(data)
	return Fields[math.clamp(data.zones, 1, #Fields)].requiredPower
end

-- Suma lo que dan los robots de una función: escorts = solo los que te acompañan;
-- false = solo los que están en la mina. En puntos (5 = +5 %).
function Formulas.roleBonus(data, role, escorts)
	local total = 0
	for id, count in data.miners do
		local def = Miners.byId[id]
		local bonus = def and def.role == role and Miners.ROLES[role].bonus
		if bonus then
			local following = math.min(data.followers[id] or 0, count)
			total += bonus[def.rarity] * (escorts and following or count - following)
		end
	end
	return total
end

-- Precio en monedas de un robot de tienda: según el taladro de su zona y su rareza (el común, x1;
-- el raro, x2; el épico, x3: Miners.RARITY[r].price).
function Formulas.minerPrice(def, data)
	local zone = if data then math.clamp(data.zones, 1, #Fields) else def.zone
	local first = if zone == 1 then Miners.SHOP_FIRST else 1
	return Miners.round(Miners.SHOP_POWER * first * Fields[zone].requiredPower * (Miners.RARITY[def.rarity].price or 1) * Miners.grade(def))
end

-- Los comunes salen en la tienda cuando abres su zona.
function Formulas.minerForSale(data, def)
	return def.currency == "coins" and def.zone <= data.zones
end

-- Fichas de todos los robots que tiene el jugador (mina y almacén), mutados incluidos,
-- ordenadas como en Miners.list. Úsalo en vez de recorrer Miners.list.
function Formulas.ownedDefs(data)
	local seen, defs = {}, {}
	for _, list in { data.miners, data.stored or {} } do
		for id, count in list do
			local def = Miners.byId[id]
			if def and count > 0 and not seen[id] then
				seen[id] = true
				table.insert(defs, def)
			end
		end
	end
	table.sort(defs, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.id < b.id
	end)
	return defs
end

function Formulas.minerCount(data)
	local total = 0
	for _, count in data.miners do
		total += count
	end
	return total
end

function Formulas.minerPower(data, minerId)
	local def = Formulas.minerDef(minerId)
	local level = data.minerLevels[minerId] or 0
	local mutation = def.mutation and Miners.MUTATIONS[def.mutation].mult or 1
	return Formulas.robotBase(data) * Miners.RARITY[def.rarity].mult * Miners.ROLES[def.role].power * mutation * (1 + Miners.LEVEL_BONUS * level) / Legacy.effects(data).hardness
end

-- Daño en combate: los guardianes pegan el doble.
function Formulas.minerCombatPower(data, minerId)
	local def = Formulas.minerDef(minerId)
	return Formulas.minerPower(data, minerId) * (def.role == "guardian" and 2 or 1)
end

-- Coste en tuercas del siguiente nivel (todos los robots de ese tipo suben juntos).
-- El nivel n cuesta 20 x n^1,6 (nivel 10: unas 800). nil = ya está en Miners.MAX_LEVEL, el mismo tope que con monedas.
function Formulas.minerUpgradeCost(data, minerId)
	local level = data.minerLevels[minerId] or 0
	if level >= Miners.MAX_LEVEL then
		return nil
	end
	return math.floor(Miners.UPGRADE_BASE * (level + 1) ^ Miners.UPGRADE_POWER)
end

-- Tuercas que da desguazar un robot.
function Formulas.minerScrap(minerId)
	local def = Formulas.minerDef(minerId)
	local mutation = def.mutation and Miners.MUTATIONS[def.mutation].scrap or 1
	return Miners.RARITY[def.rarity].scrap * mutation
end

------------------------------------------------------------------ MINA PRIVADA
function Formulas.mineRocks(data)
	return math.min(Mine.BASE_ROCKS + data.mine.Level, Mine.MAX_ROCKS)
end

function Formulas.mineTier(data)
	return math.min(math.floor(data.mine.Level / Mine.LEVELS_PER_TIER) + 1, data.zones, #Fields)
end

function Formulas.mineSlots(data)
	local vip = data.passes and data.passes.Vip and Products.VIP_SLOTS or 0
	return Mine.BASE_SLOTS + data.mine.Slots + data.mine.ExtraSlots + (data.questSlots or 0) + vip + Legacy.effects(data).slots
end

-- Robots guardados en el almacén (los que no caben en la mina).
function Formulas.storedCount(data)
	local total = 0
	for _, count in data.stored do
		total += count
	end
	return total
end

-- Cuántos robots pueden acompañar al jugador a la vez.
function Formulas.maxEscorts(data)
	return Mine.BASE_ESCORTS + data.mine.Escort + Legacy.effects(data).escorts
end

function Formulas.escortCount(data)
	local total = 0
	for _, count in data.followers do
		total += count
	end
	return total
end

function Formulas.mineRespawn(data)
	return Mine.BASE_RESPAWN - Mine.upgrades.Respawn.perLevel * data.mine.Respawn
end

function Formulas.mineUpgradeCost(data, kind)
	local up = Mine.upgrades[kind]
	local level = data.mine[kind]
	if level >= up.maxLevel then
		return nil
	end
	return math.floor(up.price * up.growth ^ level)
end

-- Vida y valor de una roca dentro de la mina privada.
-- Los acarreadores que trabajan en la mina suben el valor de todo lo que se pica allí.
function Formulas.mineRock(data, def)
	local carry = math.min(Formulas.roleBonus(data, "acarreador", false) / 100, Mine.MAX_ROLE_BONUS)
	return math.ceil(def.hp * Mine.ROCK_HP), def.value * Mine.ROCK_VALUE * (1 + Mine.VALUE_BONUS * data.mine.Level) * (1 + carry)
end

return Formulas
