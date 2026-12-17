-- Motor de sonido del juego. Los sonidos y la mezcla están en Shared/Config/Assets.lua.
-- Cada sonido es una lista de CAPAS (impacto, peso, crujido, escombro) y cada capa una BOLSA de
-- tomas que no se repiten seguidas. Cada toma empieza en su ataque medido: el golpe se oye a la
-- vez que se ve. Cada mineral suena según su material (piedra, cristal, hielo, metal, lava, cósmico).
-- Mezcla: DrillverseAudio > Musica > Atenuacion / Efectos. Las voces se reutilizan.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Fields = require(Shared.Config.Fields)

local SoundController = {}
local random = Random.new()
local VOICES_PER_TAKE = 4 -- copias a la vez de una misma toma; la siguiente roba la más antigua

------------------------------------------------------------------ GRUPOS DE MEZCLA
local function newGroup(name: string, parent: Instance): SoundGroup
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = 1
	group.Parent = parent
	return group
end
local master = newGroup("DrillverseAudio", SoundService)
local musicGroup = newGroup("Musica", master)
local duckGroup = newGroup("Atenuacion", musicGroup) -- baja sola en los premios, sin tocar el ajuste del jugador
local sfxGroup = newGroup("Efectos", master)
local ambienceGroup = newGroup("Ambiente", sfxGroup) -- fondo de cada zona: sigue al volumen de Efectos
SoundController.musicOutput = duckGroup
SoundController.sfxOutput = sfxGroup
SoundController.ambienceOutput = ambienceGroup

-- value va de 0 a 1; al cuadrado porque el oído no es lineal.
function SoundController.setVolume(kind: string, value: number)
	local group = if kind == "music" then musicGroup elseif kind == "sfx" then sfxGroup else master
	group.Volume = math.clamp(value, 0, 1) ^ 2
end

local duckId = 0
function SoundController.duck(seconds: number, level: number?)
	duckId += 1
	local id = duckId
	TweenService:Create(duckGroup, TweenInfo.new(0.2), { Volume = level or 0.35 }):Play()
	task.delay(seconds, function()
		if id == duckId then
			TweenService:Create(duckGroup, TweenInfo.new(0.9), { Volume = 1 }):Play()
		end
	end)
end

------------------------------------------------------------------ MATERIALES
local materialByRock: { [string]: string } = {}
local materialByColor: { [string]: string } = {}
for _, field in Fields do
	for _, rock in field.rocks do
		local material = Assets.RockMaterial[rock.id] or Assets.ThemeMaterial[field.theme] or Assets.OreMaterial[rock.ore] or "stone"
		materialByRock[rock.id] = material
		materialByColor[rock.color:ToHex()] = material
	end
end

function SoundController.materialOf(rock: Instance): string
	if (rock:GetAttribute("Ice") or 0) > 0 then
		return "ice" -- todavía congelada
	end
	return materialByRock[tostring(rock:GetAttribute("RockId"))] or "stone"
end

function SoundController.materialOfColor(color: Color3): string
	return materialByColor[color:ToHex()] or "stone"
end

------------------------------------------------------------------ VOCES
local function idOf(id): string
	return if type(id) == "number" then "rbxassetid://" .. id else id
end

local pools: { [string]: { any } } = {} -- [id + 2D/3D] = voces
local function voice(id: string, spatial: boolean)
	local key = id .. (if spatial then "|3D" else "|2D")
	local pool = pools[key]
	if not pool then
		pool = {}
		pools[key] = pool
	end
	local oldest
	for _, v in pool do
		if not v.sound.IsPlaying then
			return v
		end
		if not oldest or v.started < oldest.started then
			oldest = v
		end
	end
	if #pool >= VOICES_PER_TAKE then
		return oldest
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.SoundGroup = sfxGroup
	local attachment
	if spatial then
		attachment = Instance.new("Attachment")
		attachment.Name = "SonidoDrillverse"
		attachment.Parent = workspace.Terrain
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 16
		sound.RollOffMaxDistance = 140
	end
	sound.Parent = attachment or sfxGroup
	local v = { sound = sound, attachment = attachment, started = 0, token = 0 }
	table.insert(pool, v)
	return v
end

local bags: { [any]: { any } } = {}
local lastTake: { [any]: any } = {}
local function draw(takes)
	if #takes == 1 then
		return takes[1]
	end
	local bag = bags[takes]
	if not bag or #bag == 0 then
		bag = table.clone(takes)
		random:Shuffle(bag)
		if bag[#bag] == lastTake[takes] then
			bag[1], bag[#bag] = bag[#bag], bag[1]
		end
		bags[takes] = bag
	end
	local take = table.remove(bag)
	lastTake[takes] = take
	return take
end

local function playLayer(layer, position: Vector3?, pitch: number, gain: number)
	local take = draw(layer.takes) -- { id, segundo del ataque, ganancia }
	local v = voice(idOf(take[1]), position ~= nil)
	local sound = v.sound
	v.token += 1
	v.started = os.clock()
	local token = v.token
	local vary = layer.vary or 0.04
	if v.attachment then
		v.attachment.WorldPosition = position
	end
	sound.PlaybackSpeed = (layer.speed or 1) * pitch * (1 + random:NextNumber(-vary, vary))
	sound.Volume = (layer.volume or 0.5) * (take[3] or 1) * gain * random:NextNumber(0.9, 1.08)
	sound:Play()
	sound.TimePosition = take[2] or 0
	if layer.cut then -- cola recortada con un fundido corto, para que no se amontone
		task.delay(layer.cut, function()
			if v.token ~= token or not sound.IsPlaying then
				return
			end
			TweenService:Create(sound, TweenInfo.new(0.12), { Volume = 0 }):Play()
			task.wait(0.13)
			if v.token == token then
				sound:Stop()
			end
		end)
	end
end

local lastPlayed: { [string]: number } = {}
-- Reproduce un sonido de Assets.Sounds. Con position suena en 3D en ese punto.
-- pitch multiplica el tono y gain el volumen.
function SoundController.play(name: string, position: Vector3?, pitch: number?, gain: number?)
	local def = Assets.Sounds[name]
	if not def then
		return
	end
	local now = os.clock()
	if def.gap and now - (lastPlayed[name] or -math.huge) < def.gap then
		return -- avisos repetidos: suenan una vez y no machacan
	end
	lastPlayed[name] = now
	for _, layer in def.layers do
		if layer.delay then
			task.delay(layer.delay, playLayer, layer, position, pitch or 1, gain or 1)
		else
			playLayer(layer, position, pitch or 1, gain or 1)
		end
	end
	-- En Navidad algunos sonidos llevan una capa de cascabeles encima.
	local festive = ReplicatedStorage:GetAttribute("NavidadActiva") == true and Assets.SoundsNavidad[name]
	if festive then
		for _, layer in festive do
			task.delay(layer.delay or 0, playLayer, layer, position, 1, gain or 1)
		end
	end
	if def.duck then
		SoundController.duck(def.duck)
	end
end

------------------------------------------------------------------ PICAR
-- Escala pentatónica mayor: cualquier nota de la racha suena bien con la anterior.
local SCALE = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 }
local function note(step: number): number
	return 2 ^ (SCALE[math.clamp(step, 1, #SCALE)] / 12)
end

local streak, streakTime = 0, 0
local lastHitPosition: Vector3? = nil
local lastHitTime, lastMaterial = 0, "stone"

function SoundController.streak(): number
	return streak
end

-- Golpe propio. Cuanto más rota está la roca, más agudo el golpe y más crujido: se oye que cede.
function SoundController.hit(rock: BasePart, position: Vector3?)
	local material = SoundController.materialOf(rock)
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	local broken = if hp and maxHp and maxHp > 0 then 1 - math.clamp(hp / maxHp, 0, 1) else 0
	lastHitPosition, lastHitTime, lastMaterial = rock.Position, os.clock(), material
	local at = position or rock.Position
	SoundController.play("hit_" .. material, at, 1 + broken * 0.14)
	if broken > 0.2 then
		SoundController.play("crack_" .. material, at, 0.95 + broken * 0.15, 0.35 + broken * 0.65)
	end
end

-- Rotura. La tuya lleva todas las capas y una nota que sube con la racha; la de otros, o la de tus
-- robots, suena más baja para no taparla.
function SoundController.rockBroken(position: Vector3, color: Color3)
	local now = os.clock()
	local mine = lastHitPosition ~= nil and now - lastHitTime < 1.5 and (lastHitPosition - position).Magnitude < 1
	if not mine then
		SoundController.play("break_" .. SoundController.materialOfColor(color), position, 1, 0.4)
		return
	end
	lastHitPosition = nil
	streak = if now - streakTime < Assets.STREAK_SECONDS then streak + 1 else 1
	streakTime = now
	SoundController.play("break_" .. lastMaterial, position, 1 + math.min(streak, 10) * 0.008)
	SoundController.play("streak", nil, note(streak), 0.6 + math.min(streak, 10) * 0.04)
	if streak % 10 == 0 then
		SoundController.play("streak_big")
	end
end

-- La roca pierde una etapa (1-3): crujido fuerte del material y un golpe grave que baja con cada etapa.
function SoundController.stage(material: string, stage: number, position: Vector3)
	stage = math.clamp(tonumber(stage) or 1, 1, 3)
	SoundController.play("crack_" .. material, position, 1.1 - stage * 0.08, 0.8 + stage * 0.25)
	SoundController.play("stage", position, 1.15 - stage * 0.12, 0.6 + stage * 0.2)
end

-- Cada gema que llega a ti: pops que suben de nota, y empiezan más arriba con la racha.
function SoundController.collect(index: number, rocksInARow: number?, _position: Vector3?)
	local base = math.clamp((rocksInARow or streak) - 1, 0, 5)
	SoundController.play("pickup", nil, note(base + math.max(index, 1)) * 0.8)
end

------------------------------------------------------------------ MOTOR DEL TALADRO
-- Bucle mientras perforas. speed sube con los golpes/s; entra y sale con un fundido corto.
local loop: Sound? = nil
local drilling = false
function SoundController.setDrilling(active: boolean, hitsPerSecond: number?)
	if not active and not drilling then
		return
	end
	local def = Assets.DrillLoop
	local s = loop
	if not s then
		s = Instance.new("Sound")
		s.Name = "MotorTaladro"
		s.SoundId = idOf(def.id)
		s.Looped = true
		s.Volume = 0
		s.SoundGroup = sfxGroup
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(def.from, def.to)
		s.LoopRegion = NumberRange.new(def.from, def.to)
		s.Parent = sfxGroup
		loop = s
	end
	if active then
		s.PlaybackSpeed = def.speed * math.clamp(0.85 + (hitsPerSecond or 3) * 0.04, 0.85, 1.5)
	end
	if active == drilling then
		return
	end
	drilling = active
	if active then
		s:Play()
		TweenService:Create(s, TweenInfo.new(0.12), { Volume = def.volume }):Play()
	else
		TweenService:Create(s, TweenInfo.new(0.18), { Volume = 0 }):Play()
		task.delay(0.2, function()
			if not drilling then
				s:Stop()
			end
		end)
	end
end

-- Carga por adelantado: el primer golpe de la partida ya suena a tiempo.
function SoundController.preload()
	local list, seen = {}, {}
	local function add(id)
		if not seen[id] then
			seen[id] = true
			local s = Instance.new("Sound")
			s.SoundId = idOf(id)
			table.insert(list, s)
		end
	end
	add(Assets.DrillLoop.id)
	for _, def in Assets.Sounds do
		for _, layer in def.layers do
			for _, take in layer.takes do
				add(take[1])
			end
		end
	end
	for _, layers in Assets.SoundsNavidad do
		for _, layer in layers do
			for _, take in layer.takes do
				add(take[1])
			end
		end
	end
	ContentProvider:PreloadAsync(list)
end

return SoundController
