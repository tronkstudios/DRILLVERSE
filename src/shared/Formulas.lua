-- Todas las fórmulas del juego, compartidas por servidor y cliente.
local Shared = script.Parent
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)

local Formulas = {}

Formulas.BASE_HITS_PER_SECOND = 3
Formulas.BASE_BACKPACK = 25
Formulas.BASE_SHINY_CHANCE = 0.01
Formulas.SHINY_MULTIPLIER = 5
Formulas.UPGRADE_GROWTH = 1.15
Formulas.CORE_BONUS = 0.10        -- +10 % de monedas por Núcleo
Formulas.REBIRTH_DIVISOR = 250000 -- Núcleos = floor(sqrt(ganado / 250K))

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
	return (1 + Formulas.CORE_BONUS * data.cores) * (data.doubleCoins and 2 or 1)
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

function Formulas.coresForRebirth(runEarned)
	return math.floor(math.sqrt(runEarned / Formulas.REBIRTH_DIVISOR))
end

function Formulas.fieldUnlocked(data, fieldId)
	local field = Fields[fieldId]
	return field ~= nil and Formulas.power(data) >= field.requiredPower
end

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

return Formulas
