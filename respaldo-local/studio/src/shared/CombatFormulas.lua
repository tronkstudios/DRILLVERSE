-- Fórmulas del combate, compartidas por servidor y cliente.
local Shared = script.Parent
local Combat = require(Shared.Config.Combat)
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)

local CombatFormulas = {}

-- Nivel de combate que corresponde a una potencia de taladro.
function CombatFormulas.levelForPower(power: number): number
	return 1 + math.floor(math.log(math.max(power, 1)) / math.log(Combat.LEVEL_BASE) + 1e-6)
end

-- Potencia "de referencia" de un nivel (inversa de levelForPower).
function CombatFormulas.powerForLevel(level: number): number
	return Combat.LEVEL_BASE ^ (level - 1)
end

function CombatFormulas.playerLevel(data): number
	return CombatFormulas.levelForPower(Formulas.power(data))
end

function CombatFormulas.fieldBaseLevel(fieldId: number): number
	local field = Fields[fieldId]
	return CombatFormulas.levelForPower(field and field.requiredPower or 1)
end

function CombatFormulas.enemyMaxHp(level: number): number
	return math.ceil(Combat.ENEMY_HITS_TO_KILL * CombatFormulas.powerForLevel(level))
end

-- Daño de un golpe normal del enemigo a un jugador (vida 100).
function CombatFormulas.enemyDamage(enemyLevel: number, playerLevel: number): number
	local damage = Combat.ENEMY_BASE_DAMAGE * Combat.DAMAGE_GROWTH ^ (enemyLevel - playerLevel)
	return math.clamp(damage, 2, 1000)
end

function CombatFormulas.enemyReward(fieldId: number, level: number): number
	local field = Fields[fieldId]
	local base = field and field.rocks[1].value or 1
	local extra = math.max(level - CombatFormulas.fieldBaseLevel(fieldId), 0)
	return math.ceil(base * Combat.REWARD_ROCKS * Combat.REWARD_LEVEL_GROWTH ^ extra)
end

-- Parte de sus monedas que pierde la víctima en PvP (y gana quien la mata).
-- Mismo nivel: dropFraction. Víctima más fuerte que el asesino: más (hasta
-- dropMaxFactor veces). Víctima más débil: cada vez menos (hasta dropMinFactor).
function CombatFormulas.pvpDropFraction(killerLevel: number, victimLevel: number): number
	local pvp = Combat.PVP
	local factor = math.clamp(pvp.dropLevelGrowth ^ (victimLevel - killerLevel), pvp.dropMinFactor, pvp.dropMaxFactor)
	return math.clamp(pvp.dropFraction * factor, 0, 0.9)
end

-- Monedas por matar a un jugador en PvP. La base depende del nivel de la
-- víctima y se multiplica según la diferencia: un rival más fuerte da hasta
-- x3, uno más débil da cada vez menos (un principiante, casi nada).
function CombatFormulas.pvpReward(killerLevel: number, victimLevel: number): number
	local pvp = Combat.PVP
	-- Base: lo que vale el mejor campo al que la víctima puede entrar.
	local value = Fields[1].rocks[1].value
	for fieldId, field in Fields do
		if CombatFormulas.fieldBaseLevel(fieldId) <= victimLevel then
			value = math.max(value, field.rocks[1].value)
		end
	end
	local base = value * pvp.rewardRocks
	local factor = math.clamp(pvp.rewardLevelGrowth ^ (victimLevel - killerLevel), pvp.rewardMinFactor, pvp.rewardMaxFactor)
	return math.ceil(base * factor)
end

-- Estilo (color de energía y habilidad) del taladro con ese id.
function CombatFormulas.drillStyle(drillId: number?)
	local id = math.floor(tonumber(drillId) or 1)
	while id > 1 and not Combat.DrillStyles[id] do
		id -= 1
	end
	return Combat.DrillStyles[id] or { energy = Combat.PLAYER_ENERGY, ability = "Quake" }
end

-- Tipo de choque según la diferencia de nivel:
--   "crushed"  -> el enemigo es demasiado fuerte: 2 s y tu taladro estalla.
--   "instant"  -> tú eres demasiado fuerte: lo atraviesas sin quick time.
--   "qte"      -> quick time de machacar botón.
function CombatFormulas.clashMode(playerLevel: number, enemyLevel: number): string
	local diff = enemyLevel - playerLevel
	if diff >= Combat.OVERWHELM_GAP then
		return "crushed"
	elseif diff <= -Combat.OVERWHELM_GAP then
		return "instant"
	end
	return "qte"
end

-- Empuje por pulsación del jugador y empuje por segundo del enemigo.
function CombatFormulas.clashRates(playerLevel: number, enemyLevel: number): (number, number)
	local advantage = playerLevel - enemyLevel
	local perPress = Combat.PUSH_PER_PRESS * Combat.PUSH_LEVEL_GROWTH ^ advantage
	local enemyPerSec = Combat.ENEMY_PUSH_PER_SEC * Combat.PUSH_LEVEL_GROWTH ^ -advantage
	return perPress, enemyPerSec
end

-- Color del cartel de nivel de un enemigo visto por un jugador.
function CombatFormulas.threatColor(playerLevel: number, enemyLevel: number): Color3
	local diff = enemyLevel - playerLevel
	if diff >= Combat.OVERWHELM_GAP then
		return Color3.fromRGB(190, 60, 255) -- imposible
	elseif diff >= 3 then
		return Color3.fromRGB(255, 70, 70)
	elseif diff >= -2 then
		return Color3.fromRGB(255, 210, 60)
	end
	return Color3.fromRGB(110, 230, 110)
end

return CombatFormulas
