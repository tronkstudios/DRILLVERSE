-- Todas las fórmulas del juego, compartidas por servidor y cliente.
local Shared = script.Parent
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)
local Mine = require(Shared.Config.Mine)
local Quests = require(Shared.Config.Quests)

local Formulas = {}

Formulas.BASE_HITS_PER_SECOND = 3
Formulas.BASE_BACKPACK = 25
Formulas.BASE_SHINY_CHANCE = 0.01
Formulas.SHINY_MULTIPLIER = 5
Formulas.UPGRADE_GROWTH = 1.15
Formulas.ALBUM_BONUS = 0.05 -- +5 % de monedas por cada mineral raro del álbum

-- Potencia del taladro sin ayudas: es la que pide cada puerta.
function Formulas.basePower(data)
	return Drills[data.drill].power * (1 + Upgrades.Power.perLevel * data.upgrades.Power)
end

-- Potencia con la que golpeas: la del taladro más lo que suman tus robots mecánicos.
function Formulas.power(data)
	return Formulas.basePower(data) * (1 + Formulas.roleBonus(data, "mecanico", true) / 100)
end

function Formulas.hitsPerSecond(data)
	return Formulas.BASE_HITS_PER_SECOND + Upgrades.Speed.perLevel * data.upgrades.Speed
end

function Formulas.backpackCapacity(data)
	return Formulas.BASE_BACKPACK + Upgrades.Backpack.perLevel * data.upgrades.Backpack
end

function Formulas.shinyChance(data)
	return Formulas.BASE_SHINY_CHANCE + Upgrades.Luck.perLevel * data.upgrades.Luck + Formulas.roleBonus(data, "buscador", true) / 100
end

function Formulas.coinMultiplier(data)
	local found = 0
	for _ in data.album do
		found += 1
	end
	return (1 + Formulas.ALBUM_BONUS * found) * (data.doubleCoins and 2 or 1)
end

function Formulas.upgradeCost(data, kind)
	local up = Upgrades[kind]
	local level = data.upgrades[kind]
	if level >= up.maxLevel then
		return nil
	end
	local base = math.max(Drills[data.drill].price, 20)
	return math.floor(base * up.costPct * Formulas.UPGRADE_GROWTH ^ level)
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
function Formulas.boardGoal(fieldId, index, level)
	local base = Fields[fieldId].missions[index].goal
	return math.max(math.floor(base * Quests.BOARD.GOAL_GROWTH ^ (level - 1) + 0.5), base)
end

-- Premio del nivel level: monedas (antes del multiplicador) y tuercas.
function Formulas.boardReward(fieldId, level)
	local B = Quests.BOARD
	return math.floor(Fields[fieldId].requiredPower * B.REWARD_BASE * B.REWARD_GROWTH ^ (level - 1)), B.TUERCAS * level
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

-- Una zona se abre con la potencia y con los encargos de la anterior. Una vez
-- abierta, se queda abierta.
function Formulas.fieldUnlocked(data, fieldId)
	local field = Fields[fieldId]
	if not field then
		return false
	end
	return data.zones >= fieldId or (data.zones == fieldId - 1 and Formulas.basePower(data) >= field.requiredPower and Formulas.missionsDone(data, fieldId - 1))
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

-- Precio en monedas de un robot de tienda: según el taladro de su zona.
function Formulas.minerPrice(def)
	return math.floor(Drills[def.zone].price * Miners.SHOP_PRICE + 40)
end

-- Los comunes salen en la tienda cuando abres su zona.
function Formulas.minerForSale(data, def)
	return def.currency == "coins" and def.zone <= data.zones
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
	return Formulas.robotBase(data) * Miners.RARITY[def.rarity].mult * Miners.ROLES[def.role].power * (1 + Miners.LEVEL_BONUS * level)
end

-- Daño en combate: los guardianes pegan el doble.
function Formulas.minerCombatPower(data, minerId)
	local def = Formulas.minerDef(minerId)
	return Formulas.minerPower(data, minerId) * (def.role == "guardian" and 2 or 1)
end

-- Coste en tuercas del siguiente nivel (todos los robots de ese tipo suben juntos).
function Formulas.minerUpgradeCost(data, minerId)
	local level = data.minerLevels[minerId] or 0
	if level >= Miners.MAX_LEVEL then
		return nil
	end
	return math.floor(Miners.UPGRADE_BASE * Miners.UPGRADE_GROWTH ^ level)
end

------------------------------------------------------------------ MINA PRIVADA
function Formulas.mineRocks(data)
	return math.min(Mine.BASE_ROCKS + data.mine.Level, Mine.MAX_ROCKS)
end

function Formulas.mineTier(data)
	return math.min(math.floor(data.mine.Level / Mine.LEVELS_PER_TIER) + 1, data.zones, #Fields)
end

function Formulas.mineSlots(data)
	return Mine.BASE_SLOTS + data.mine.Slots + data.mine.ExtraSlots + (data.questSlots or 0)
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
	return Mine.BASE_ESCORTS + data.mine.Escort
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
