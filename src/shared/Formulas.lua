-- Todas las fórmulas del juego, compartidas por servidor y cliente.
local Shared = script.Parent
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)
local Mine = require(Shared.Config.Mine)

local Formulas = {}

Formulas.BASE_HITS_PER_SECOND = 3
Formulas.BASE_BACKPACK = 25
Formulas.BASE_SHINY_CHANCE = 0.01
Formulas.SHINY_MULTIPLIER = 5
Formulas.UPGRADE_GROWTH = 1.15
Formulas.ALBUM_BONUS = 0.05 -- +5 % de monedas por cada mineral raro del álbum

function Formulas.power(data)
	return Drills[data.drill].power * (1 + Upgrades.Power.perLevel * data.upgrades.Power)
end

function Formulas.hitsPerSecond(data)
	return Formulas.BASE_HITS_PER_SECOND + Upgrades.Speed.perLevel * data.upgrades.Speed
end

function Formulas.backpackCapacity(data)
	return Formulas.BASE_BACKPACK + Upgrades.Backpack.perLevel * data.upgrades.Backpack
end

function Formulas.shinyChance(data)
	return Formulas.BASE_SHINY_CHANCE + Upgrades.Luck.perLevel * data.upgrades.Luck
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
function Formulas.missionProgress(data, fieldId, index)
	local progress = data.missions[tostring(fieldId)]
	return progress and progress[index] or 0
end

function Formulas.missionsDone(data, fieldId)
	for i, mission in Fields[fieldId].missions do
		if Formulas.missionProgress(data, fieldId, i) < mission.goal then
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
	return data.zones >= fieldId or (data.zones == fieldId - 1 and Formulas.power(data) >= field.requiredPower and Formulas.missionsDone(data, fieldId - 1))
end

------------------------------------------------------------------ ROBOTS
function Formulas.minerDef(minerId)
	for _, def in Miners.list do
		if def.id == minerId then
			return def
		end
	end
	return nil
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
	return def.power * (1 + Miners.UPGRADE_BONUS * level)
end

function Formulas.minerUpgradeCost(data, minerId)
	local def = Formulas.minerDef(minerId)
	local level = data.minerLevels[minerId] or 0
	if level >= Miners.MAX_LEVEL then
		return nil
	end
	local base = def.currency == "robux" and 5000 or def.price
	return math.floor(base * 0.5 * Miners.UPGRADE_GROWTH ^ level)
end

------------------------------------------------------------------ MINA PRIVADA
function Formulas.mineRocks(data)
	return math.min(Mine.BASE_ROCKS + data.mine.Level, Mine.MAX_ROCKS)
end

function Formulas.mineTier(data)
	return math.min(math.floor(data.mine.Level / Mine.LEVELS_PER_TIER) + 1, data.zones, #Fields)
end

function Formulas.mineSlots(data)
	return Mine.BASE_SLOTS + data.mine.Slots + data.mine.ExtraSlots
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
function Formulas.mineRock(data, def)
	local tier = Formulas.mineTier(data) - 1
	return math.ceil(def.hp * Mine.TIER_SOFTNESS ^ tier), def.value * Mine.TIER_VALUE ^ tier * (1 + Mine.VALUE_BONUS * data.mine.Level)
end

return Formulas
