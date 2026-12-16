-- Sonidos del juego. Los IDs y la mezcla están en Shared/Config/Assets.lua.
-- Cada mineral suena según su material (piedra, cristal, metal, lava, cósmico).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Fields = require(Shared.Config.Fields)

local SoundController = {}

local group: SoundGroup? = nil
local loop: Sound? = nil
local random = Random.new()

-- Tablas de consulta: mineral -> material y color del mineral -> material.
local materialByRock: { [string]: string } = {}
local materialByColor: { [string]: string } = {}
for _, field in Fields do
	for _, rock in field.rocks do
		local material = Assets.RockMaterial[rock.id] or Assets.ThemeMaterial[field.theme] or Assets.OreMaterial[rock.ore] or "stone"
		materialByRock[rock.id] = material
		materialByColor[rock.color:ToHex()] = material
	end
end

local function soundGroup(): SoundGroup
	if not group then
		local g = Instance.new("SoundGroup")
		g.Name = "DrillverseSFX"
		g.Volume = 1
		g.Parent = SoundService
		group = g
	end
	return group :: SoundGroup
end

local function source(def): (string?, number, number)
	if def.id and def.id ~= 0 then
		return "rbxassetid://" .. tostring(def.id), def.speed or 1, def.volume or 0.5
	elseif def.fallback then
		return def.fallback, def.fallbackSpeed or 1, def.fallbackVolume or def.volume or 0.5
	end
	return nil, 1, 0
end

function SoundController.materialOf(rock: Instance): string
	return materialByRock[tostring(rock:GetAttribute("RockId"))] or "stone"
end

function SoundController.materialOfColor(color: Color3): string
	return materialByColor[color:ToHex()] or "stone"
end

-- Reproduce un sonido de Assets.Sounds. Con position suena en 3D en ese punto.
function SoundController.play(name: string, position: Vector3?, pitch: number?)
	local def = Assets.Sounds[name]
	local id, speed, volume = source(def or {})
	if not id then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	local vary = def.vary or 0
	sound.PlaybackSpeed = speed * (pitch or 1) * (1 + random:NextNumber(-vary, vary))
	sound.SoundGroup = soundGroup()

	local holder: Instance = sound
	if position then
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.one
		part.Position = position
		part.Parent = workspace
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 12
		sound.RollOffMaxDistance = 140
		sound.Parent = part
		holder = part
	else
		sound.Parent = SoundService
	end
	sound.Ended:Once(function()
		holder:Destroy()
	end)
	task.delay(6, function()
		holder:Destroy()
	end)
	sound:Play()
end

function SoundController.hit(rock: BasePart, position: Vector3?)
	SoundController.play("hit_" .. SoundController.materialOf(rock), position or rock.Position)
end

function SoundController.rockBroken(position: Vector3, color: Color3)
	SoundController.play("break_" .. SoundController.materialOfColor(color), position)
end

-- Motor del taladro: actívalo mientras se perfora. speed sube el tono con los golpes/s.
function SoundController.setDrilling(active: boolean, hitsPerSecond: number?)
	local def = Assets.Sounds.drill_loop
	local id, speed, volume = source(def)
	if not id then
		return
	end
	if not loop then
		local s = Instance.new("Sound")
		s.Name = "DrillLoop"
		s.SoundId = id
		s.Looped = true
		s.Volume = 0
		s.SoundGroup = soundGroup()
		s.Parent = SoundService
		loop = s
	end
	local s = loop :: Sound
	if active then
		s.PlaybackSpeed = speed * math.clamp(0.8 + (hitsPerSecond or 3) * 0.05, 0.8, 1.6)
		s.Volume = volume
		if not s.IsPlaying then
			s:Play()
		end
	elseif s.IsPlaying then
		s.Volume = 0
		s:Stop()
	end
end

return SoundController
