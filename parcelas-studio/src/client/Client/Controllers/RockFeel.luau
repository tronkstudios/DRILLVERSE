-- Reglas comunes de "cómo se siente picar" (solo cliente, nada cambia premios ni daño):
--   * Comodidad: menos movimiento, menos destellos y vibración. Vale el ajuste de Roblox o los
--     atributos ReducedMotion, ReducedFlashes y NoHaptics del jugador (botón ComfortButton).
--   * Calidad: mide los FPS y baja partículas y fragmentos si el dispositivo va justo.
--   * Material de cada roca (piedra, metal, cristal, hielo, lava, cósmico) y su receta de efectos.
--   * Ritmo: rocas seguidas sin parar. Solo sube el espectáculo (chispas, giro de broca, tono).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Fields = require(Shared.Config.Fields)
local Minerals = require(Shared.Config.Minerals)
local PicarEventos = require(Shared.PicarEventos)

local player = Players.LocalPlayer
local RGB = Color3.fromRGB

local RockFeel = {}

------------------------------------------------------------------ COMODIDAD
function RockFeel.reducedMotion(): boolean
	return player:GetAttribute("ReducedMotion") == true or GuiService.ReducedMotionEnabled
end

function RockFeel.reducedFlashes(): boolean
	return player:GetAttribute("ReducedFlashes") == true or RockFeel.reducedMotion()
end

-- Como mucho 3 destellos grandes por segundo, también con los destellos activados.
local flashes: { number } = {}
function RockFeel.tryFlash(): boolean
	if RockFeel.reducedFlashes() then
		return false
	end
	local now = os.clock()
	while flashes[1] and now - flashes[1] > 1 do
		table.remove(flashes, 1)
	end
	if #flashes >= 3 then
		return false
	end
	table.insert(flashes, now)
	return true
end

-- Vibración del móvil o del mando en los momentos fuertes (romper una etapa o la roca).
local haptics: { [string]: HapticEffect } = {}
function RockFeel.haptic(kind: string)
	if player:GetAttribute("NoHaptics") or RockFeel.reducedMotion() then
		return
	end
	pcall(function()
		local effect = haptics[kind]
		if not effect then
			effect = Instance.new("HapticEffect")
			effect.Type = if kind == "break" then Enum.HapticEffectType.GameplayExplosion else Enum.HapticEffectType.GameplayCollision
			effect.Parent = workspace
			haptics[kind] = effect
		end
		effect:Play()
	end)
end

-- Toque corto de cada golpe: se nota la broca en la mano sin llegar a cansar. fuerza de 0 a 1.
local TICK_GAP = 0.13 -- s: con muchos golpes por segundo no zumba
local ticks: { [number]: HapticEffect } = {}
local lastTick = -10
function RockFeel.tick(fuerza: number)
	if player:GetAttribute("NoHaptics") or RockFeel.reducedMotion() or os.clock() - lastTick < TICK_GAP then
		return
	end
	lastTick = os.clock()
	pcall(function()
		local level = math.clamp(math.ceil(fuerza * 4), 1, 4)
		local effect = ticks[level]
		if not effect then
			effect = Instance.new("HapticEffect")
			effect.Type = Enum.HapticEffectType.Custom
			effect:SetWaveformKeys({
				FloatCurveKey.new(0, level / 4, Enum.KeyInterpolationMode.Linear), FloatCurveKey.new(0.05, 0, Enum.KeyInterpolationMode.Linear),
			})
			effect.Parent = workspace
			ticks[level] = effect
		end
		effect:Play()
	end)
end

------------------------------------------------------------------ CALIDAD
-- 1 = justo, 2 = medio, 3 = sobrado. Baja rápido (2 s mal) y sube despacio (10 s bien).
local LIMITS = {
	{ scale = 0.4, chips = 24, numbers = 6, others = 45 },
	{ scale = 0.7, chips = 50, numbers = 10, others = 80 },
	{ scale = 1, chips = 90, numbers = 14, others = 130 },
}
local tier = 2
local average = 1 / 60
local slowFor, fastFor = 0, 0

function RockFeel.tier(): number
	return tier
end

function RockFeel.limits()
	return LIMITS[tier]
end

-- Cuántas partículas o fragmentos soltar de verdad.
function RockFeel.count(wanted: number): number
	return math.max(math.floor(wanted * LIMITS[tier].scale + 0.5), 1)
end

local function measure(dt: number)
	if dt > 0.25 then
		return -- un tirón suelto no cuenta
	end
	average += (dt - average) * math.min(dt * 2, 1)
	if average > 1 / 40 then
		slowFor += dt
		fastFor = 0
		if slowFor > 2 then
			slowFor = 0
			tier = math.max(tier - 1, 1)
		end
	elseif average < 1 / 52 then
		fastFor += dt
		slowFor = 0
		if fastFor > 10 then
			fastFor = 0
			tier = math.min(tier + 1, 3)
		end
	else
		slowFor, fastFor = 0, 0
	end
end

------------------------------------------------------------------ MATERIALES
-- shape: cube (cascote), plate (esquirla plana), shard (astilla larga).
-- gravity y bounce mueven los fragmentos; spark* y dust* son las partículas.
-- recoil = cuánto rebota el taladro; jolt = cuánto se sacude la roca.
local PROFILES = {
	stone = {
		shape = "cube", material = Enum.Material.Slate, gravity = 95, bounce = 0.32, chipAlpha = 0, oreMix = 0.3,
		sparks = 5, sparkColor = RGB(255, 214, 150), sparkSpeed = 22, sparkSize = 0.26, sparkAccel = -60, sparkLife = 0.4,
		dust = 5, dustColor = RGB(206, 198, 186), dustSize = 2.6, dustRise = 1, recoil = 1, jolt = 1,
	},
	metal = {
		shape = "plate", material = Enum.Material.Metal, gravity = 110, bounce = 0.5, chipAlpha = 0, oreMix = 0.55,
		sparks = 18, sparkColor = RGB(255, 176, 60), sparkSpeed = 46, sparkSize = 0.2, sparkAccel = -85, sparkLife = 0.55,
		dust = 1, dustColor = RGB(120, 120, 128), dustSize = 1.6, dustRise = 3, recoil = 1.35, jolt = 0.6,
	},
	crystal = {
		shape = "shard", material = Enum.Material.Glass, gravity = 70, bounce = 0.42, chipAlpha = 0.15, oreMix = 0.9,
		sparks = 10, sparkColor = nil, sparkSpeed = 16, sparkSize = 0.42, sparkAccel = -14, sparkLife = 0.8,
		dust = 0, dustColor = RGB(255, 255, 255), dustSize = 1.5, dustRise = 0, recoil = 0.8, jolt = 0.8,
	},
	ice = {
		shape = "shard", material = Enum.Material.Ice, gravity = 80, bounce = 0.2, chipAlpha = 0.25, oreMix = 0.1, chipColor = RGB(176, 232, 255),
		sparks = 7, sparkColor = RGB(214, 244, 255), sparkSpeed = 12, sparkSize = 0.32, sparkAccel = -8, sparkLife = 0.9,
		dust = 5, dustColor = RGB(222, 244, 255), dustSize = 3.2, dustRise = -2, recoil = 0.75, jolt = 0.7,
	},
	lava = {
		shape = "cube", material = Enum.Material.Basalt, gravity = 85, bounce = 0.2, chipAlpha = 0, oreMix = 0.45, oreNeon = true,
		sparks = 12, sparkColor = RGB(255, 120, 30), sparkSpeed = 14, sparkSize = 0.34, sparkAccel = 22, sparkLife = 1,
		dust = 4, dustColor = RGB(74, 62, 60), dustSize = 3, dustRise = 7, recoil = 1.1, jolt = 1,
	},
	cosmic = {
		shape = "shard", material = Enum.Material.Neon, gravity = 16, bounce = 0.6, chipAlpha = 0, oreMix = 0.8,
		sparks = 12, sparkColor = nil, sparkSpeed = 20, sparkSize = 0.36, sparkAccel = 10, sparkLife = 0.9,
		dust = 2, dustColor = RGB(150, 110, 255), dustSize = 2.4, dustRise = 3, recoil = 0.9, jolt = 0.9,
	},
}

local materialById: { [string]: string } = {}
local materialByColor: { [string]: string } = {}
local stoneByColor: { [string]: Color3 } = {}
for _, field in Fields do
	for _, rock in field.rocks do
		local material = Minerals.MATERIAL[rock.id] or Assets.RockMaterial[rock.id] or (field.theme == "ice" and "ice") or Assets.ThemeMaterial[field.theme] or Assets.OreMaterial[rock.ore] or "stone"
		materialById[rock.id] = material
		materialByColor[rock.color:ToHex()] = material
		stoneByColor[rock.color:ToHex()] = rock.stone
	end
end

function RockFeel.profile(material: string?)
	return PROFILES[material or "stone"] or PROFILES.stone
end

-- Una roca helada se siente como hielo hasta que se le rompe la capa.
function RockFeel.materialOf(rock: Instance): string
	if (tonumber(rock:GetAttribute("Ice")) or 0) > 0 then
		return "ice"
	end
	return RockFeel.materialOfId(tostring(rock:GetAttribute("RockId")))
end

function RockFeel.materialOfId(id: string): string
	return materialById[id] or Minerals.MATERIAL[id] or "stone"
end

function RockFeel.materialOfColor(color: Color3): string
	return materialByColor[color:ToHex()] or "stone"
end

-- Color de la piedra de un mineral (el aviso de rotura solo trae el color del mineral).
function RockFeel.stoneOfColor(color: Color3): Color3
	return stoneByColor[color:ToHex()] or Color3.fromRGB(150, 152, 162)
end

------------------------------------------------------------------ RITMO
local RHYTHM_HOLD = 3.5 -- s sin golpear antes de perder el ritmo (andar a la roca de al lado cabe)
local RHYTHM_FULL = 12 -- rocas seguidas para el máximo espectáculo
RockFeel.MILESTONES = { [3] = true, [6] = true, [12] = true, [25] = true, [50] = true, [100] = true }

local rhythm, lastWork = 0, -10

function RockFeel.work()
	lastWork = os.clock()
end

-- Has roto una roca: devuelve cuántas llevas seguidas.
function RockFeel.broke(): number
	rhythm = if os.clock() - lastWork <= RHYTHM_HOLD then rhythm + 1 else 1
	lastWork = os.clock()
	return rhythm
end

function RockFeel.rhythm(): number
	if rhythm > 0 and os.clock() - lastWork > RHYTHM_HOLD then
		rhythm = 0
	end
	return rhythm
end

-- 0 = frío, 1 = al rojo. La primera roca no calienta.
function RockFeel.heat(): number
	return math.clamp((RockFeel.rhythm() - 1) / (RHYTHM_FULL - 1), 0, 1)
end

PicarEventos.usar({ material = RockFeel.materialOf, materialDe = RockFeel.materialOfId, calor = RockFeel.heat })

local started = false
function RockFeel.start()
	if not started then
		started = true
		RunService.Heartbeat:Connect(measure)
	end
end

return RockFeel
