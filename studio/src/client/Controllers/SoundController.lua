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
local Firmas = require(Shared.Firmas)

local SoundController = {}
local random = Random.new()
local VOICES_PER_TAKE = 4 -- copias a la vez de una misma toma; la siguiente roba la más antigua
local MAX_VOICES = 24 -- sonidos a la vez en total; por encima solo entran los importantes
-- Voces que puede ocupar cada importancia: los adornos dejan sitio libre para lo tuyo y los premios.
local VOICE_LIMIT = { [1] = 18, [2] = MAX_VOICES, [3] = math.huge }
local HEAR_DISTANCE = 150 -- más lejos de la cámara que esto no se oye: ni se crea la voz

------------------------------------------------------------------ AJUSTES DEL JUGADOR
-- Los niveles del jugador (0 a 1). El volumen real es el nivel al cuadrado: el oído no es lineal.
local levels = { master = 1, music = 0.7, sfx = 0.9 }

------------------------------------------------------------------ GRUPOS DE MEZCLA
local function newGroup(name: string, parent: Instance, volume: number): SoundGroup
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = volume
	group.Parent = parent
	return group
end
local master = newGroup("DrillverseAudio", SoundService, 1)
local musicGroup = newGroup("Musica", master, levels.music ^ 2)
local duckGroup = newGroup("Atenuacion", musicGroup, 1) -- baja sola en los premios, sin tocar el ajuste del jugador
local sfxGroup = newGroup("Efectos", master, levels.sfx ^ 2)
local ambienceGroup = newGroup("Ambiente", sfxGroup, 1) -- fondo de cada zona: sigue al volumen de Efectos
SoundController.musicOutput = duckGroup
SoundController.sfxOutput = sfxGroup
SoundController.ambienceOutput = ambienceGroup

local groupOf = { music = musicGroup, sfx = sfxGroup, master = master }
local volumeTween: { [string]: Tween } = {}

-- value va de 0 a 1. Cambia con un fundido corto para que no suene a chasquido.
function SoundController.setVolume(kind: string, value: number)
	local key = if kind == "music" or kind == "sfx" then kind else "master"
	local level = if type(value) == "number" and value == value then math.clamp(value, 0, 1) else levels[key]
	levels[key] = level
	local previous = volumeTween[key]
	if previous then
		previous:Cancel()
	end
	local tween = TweenService:Create(groupOf[key], TweenInfo.new(0.08), { Volume = level ^ 2 })
	volumeTween[key] = tween
	tween:Play()
end

function SoundController.getVolume(kind: string): number
	return levels[if kind == "music" or kind == "sfx" then kind else "master"]
end

-- ¿Se oiría algo de ese grupo? Con el volumen en 0 o todo silenciado no se crea ni una voz.
function SoundController.audible(kind: string): boolean
	return levels.master > 0.001 and levels[if kind == "music" then "music" else "sfx"] > 0.001
end

-- Baja la música sin tocar el ajuste del jugador. Varias bajadas seguidas se suman bien:
-- manda la más profunda y la que dura más, así un aviso corto no devuelve la música en mitad de un premio.
local duckLevel, duckUntil, duckId = 1, 0, 0
function SoundController.duck(seconds: number, level: number?)
	local now = os.clock()
	local wanted = level or 0.35
	if now < duckUntil then
		wanted = math.min(wanted, duckLevel)
		duckUntil = math.max(duckUntil, now + seconds)
	else
		duckUntil = now + seconds
	end
	duckId += 1
	local id = duckId
	if wanted ~= duckLevel then
		TweenService:Create(duckGroup, TweenInfo.new(0.2), { Volume = wanted }):Play()
	end
	duckLevel = wanted
	task.delay(duckUntil - now, function()
		if id == duckId then
			duckLevel = 1
			TweenService:Create(duckGroup, TweenInfo.new(0.9), { Volume = 1 }):Play()
		end
	end)
end

------------------------------------------------------------------ MATERIALES
-- Cada mineral: material del sonido (Assets.RockSound, si no el de siempre), tono propio y rareza.
local materialByRock: { [string]: string } = {}
local materialByColor: { [string]: string } = {}
local pitchByRock: { [string]: number } = {}
local pitchByColor: { [string]: number } = {}
local rarityByRock: { [string]: number } = {}
for _, field in Fields do
	for rarity, rock in field.rocks do
		local own = Assets.RockSound and Assets.RockSound[rock.id]
		local material = own and own[1] or Assets.RockMaterial[rock.id] or Assets.ThemeMaterial[field.theme] or Assets.OreMaterial[rock.ore] or "stone"
		if not Assets.Sounds["hit_" .. material] then
			material = "stone"
		end
		local pitch = own and own[2] or (Assets.RARITY_PITCH and Assets.RARITY_PITCH[math.clamp(rarity, 1, 5)]) or 1
		materialByRock[rock.id] = material
		materialByColor[rock.color:ToHex()] = material
		pitchByRock[rock.id] = pitch
		pitchByColor[rock.color:ToHex()] = pitch
		rarityByRock[rock.id] = math.clamp(rarity, 1, 5)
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

-- Tono propio del mineral (1 = sin cambio) y su rareza (1 común ... 5 legendario).
function SoundController.pitchOf(rockId: string?): number
	return pitchByRock[tostring(rockId)] or 1
end

function SoundController.rarityOf(rockId: string?): number
	return rarityByRock[tostring(rockId)] or 1
end

------------------------------------------------------------------ VOCES
local function idOf(id): string
	return if type(id) == "number" then "rbxassetid://" .. id else id
end

local pools: { [string]: { any } } = {} -- [id + 2D/3D] = voces
local function voice(id: string, spatial: boolean, copies: number?)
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
	if #pool >= (copies or VOICES_PER_TAKE) then -- las melodías (Firmas) piden más para no cortarse las notas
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
	local v = { sound = sound, attachment = attachment, started = 0, token = 0, tween = nil }
	table.insert(pool, v)
	return v
end

-- Cuántas voces suenan ahora. Se cuenta como mucho cada 50 ms y se suma al arrancar una.
local activeCount, activeAt = 0, -math.huge
local function activeVoices(): number
	local now = os.clock()
	if now - activeAt > 0.05 then
		activeAt = now
		activeCount = 0
		for _, pool in pools do
			for _, v in pool do
				if v.sound.IsPlaying then
					activeCount += 1
				end
			end
		end
	end
	return activeCount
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

-- Importancia de cada sonido: 1 = adorno (crujidos, clics, roturas ajenas), 2 = lo que haces tú (golpe,
-- recogida), 3 = nunca se pierde (tu rotura y su nota, premios, avisos, ventas, compras).
-- Con muchas voces seguidas se pierden primero los de adorno. Quien llama puede darla al reproducir.
local function priorityOf(name: string, def): number
	if def.priority then
		return def.priority
	end
	local kind = name:match("^(%a+)_") or name
	if kind == "hit" or kind == "crack" or kind == "stage" or kind == "pickup" or kind == "streak" or kind == "click" then
		return 1
	elseif kind == "break" then
		return 2
	end
	return 3
end

-- Tiempo mínimo entre dos repeticiones del mismo sonido, si Assets no dice otra cosa.
local DEFAULT_GAP = { hit = 0.04, crack = 0.06, stage = 0.1, pickup = 0.025, click = 0.04, sell = 0.1, buy = 0.06 }
local function gapOf(name: string, def): number
	if def.gap then
		return def.gap
	end
	return DEFAULT_GAP[name:match("^(%a+)_") or name] or 0
end

local function playLayer(layer, position: Vector3?, pitch: number, gain: number)
	if not SoundController.audible("sfx") then
		return
	end
	local take = draw(layer.takes) -- { id, segundo del ataque, ganancia }
	local v = voice(idOf(take[1]), position ~= nil, layer.voices)
	local sound = v.sound
	v.token += 1
	v.started = os.clock()
	activeCount += 1
	local token = v.token
	if v.tween then -- la voz robada aún se estaba fundiendo a 0: se corta para que no apague el sonido nuevo
		v.tween:Cancel()
		v.tween = nil
	end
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
			local fade = TweenService:Create(sound, TweenInfo.new(0.12), { Volume = 0 })
			v.tween = fade
			fade:Play()
			task.wait(0.13)
			if v.token == token then
				v.tween = nil
				sound:Stop()
			end
		end)
	end
end

-- ¿Está el punto demasiado lejos para oírse? Sin cámara (o sin punto) siempre se oye.
local function tooFar(position: Vector3?): boolean
	local camera = workspace.CurrentCamera
	return position ~= nil and camera ~= nil and (camera.CFrame.Position - position).Magnitude > HEAR_DISTANCE
end

local lastPlayed: { [string]: number } = {}
local lastFamily: { [string]: { time: number, rank: number } } = {}
-- Reproduce un sonido de Assets.Sounds. Con position suena en 3D en ese punto.
-- pitch multiplica el tono y gain el volumen; priority (1 a 3) cambia la importancia por defecto.
-- Devuelve true si ha sonado.
function SoundController.play(name: string, position: Vector3?, pitch: number?, gain: number?, priority: number?): boolean
	local def = Assets.Sounds[name]
	if not def or not SoundController.audible("sfx") or tooFar(position) then
		return false
	end
	local now = os.clock()
	local gap = gapOf(name, def)
	if gap > 0 and now - (lastPlayed[name] or -math.huge) < gap then
		return false -- repeticiones seguidas: suenan una vez y no machacan
	end
	-- Familia: sonidos que cuentan lo mismo (comprar y mejorar). El de rango menor cede ante el de mayor.
	if def.family then
		local last = lastFamily[def.family]
		if last and now - last.time < (def.familyGap or 0.3) and (def.rank or 1) <= last.rank then
			return false
		end
	end
	local importance = math.clamp(priority or priorityOf(name, def), 1, 3)
	if activeVoices() + #def.layers > VOICE_LIMIT[importance] then
		return false -- demasiados sonidos a la vez: se pierden los de adorno, nunca los premios
	end
	lastPlayed[name] = now
	if def.family then
		lastFamily[def.family] = { time = now, rank = def.rank or 1 }
	end
	local pitchNow, gainNow = pitch or 1, gain or 1
	for _, layer in def.layers do
		if layer.delay then
			task.delay(layer.delay, playLayer, layer, position, pitchNow, gainNow)
		else
			playLayer(layer, position, pitchNow, gainNow)
		end
	end
	-- En Navidad algunos sonidos llevan una capa de cascabeles encima.
	local festive = ReplicatedStorage:GetAttribute("NavidadActiva") == true and Assets.SoundsNavidad[name]
	if festive then
		for _, layer in festive do
			task.delay(layer.delay or 0, playLayer, layer, position, 1, gainNow)
		end
	end
	if def.duck then
		SoundController.duck(def.duck)
	end
	return true
end

------------------------------------------------------------------ PICAR
-- Escala pentatónica mayor: cualquier nota de la racha suena bien con la anterior.
local SCALE = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 }
local function note(step: number): number
	return 2 ^ (SCALE[math.clamp(step, 1, #SCALE)] / 12)
end

local streak, streakTime = 0, 0
local lastHitPosition: Vector3? = nil
local lastHitTime, lastMaterial, lastPitch = 0, "stone", 1
local lastRockId = ""
local lastOtherBreak = -math.huge

function SoundController.streak(): number
	return streak
end

-- Golpe propio. Cuanto más rota está la roca, más agudo el golpe y más crujido: se oye que cede.
function SoundController.hit(rock: BasePart, position: Vector3?)
	local material = SoundController.materialOf(rock)
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	local broken = if hp and maxHp and maxHp > 0 then 1 - math.clamp(hp / maxHp, 0, 1) else 0
	lastHitPosition, lastHitTime, lastMaterial = rock.Position, os.clock(), material
	lastRockId = tostring(rock:GetAttribute("RockId"))
	lastPitch = SoundController.pitchOf(lastRockId)
	local at = position or rock.Position
	SoundController.play("hit_" .. material, at, lastPitch * (1 + broken * 0.14), 1, 2)
	if broken > 0.2 then
		SoundController.play("crack_" .. material, at, lastPitch * (0.95 + broken * 0.15), 0.35 + broken * 0.65)
	end
	-- Raro, épico o legendario: un «tin» flojito encima, cada vez un poco más alto según cede.
	local rarity = SoundController.rarityOf(lastRockId)
	if rarity >= 3 and (tonumber(rock:GetAttribute("Ice")) or 0) <= 0 then
		SoundController.play("shine_" .. rarity, at, 1 + broken * 0.12, 1, 1)
	end
end

-- Rotura. La tuya lleva todas las capas y una nota que sube con la racha; la de otros, o la de tus
-- robots, suena más baja para no taparla.
function SoundController.rockBroken(position: Vector3, color: Color3)
	local now = os.clock()
	local mine = lastHitPosition ~= nil and now - lastHitTime < 1.5 and (lastHitPosition - position).Magnitude < 1
	if not mine then
		if now - lastOtherBreak >= 0.08 then -- las roturas ajenas (robots, otros jugadores) no se amontonan
			lastOtherBreak = now
			SoundController.play("break_" .. SoundController.materialOfColor(color), position, pitchByColor[color:ToHex()] or 1, 0.4, 1)
		end
		return
	end
	lastHitPosition = nil
	streak = if now - streakTime < Assets.STREAK_SECONDS then streak + 1 else 1
	streakTime = now
	SoundController.play("break_" .. lastMaterial, position, lastPitch * (1 + math.min(streak, 10) * 0.008), 1, 3)
	SoundController.play("streak", nil, note(streak), 0.6 + math.min(streak, 10) * 0.04, 3)
	local own = Firmas.forBreak(lastRockId) -- poco común o mejor: además, el final de su melodía
	if own then
		SoundController.play(own)
	end
	if streak % 10 == 0 then
		SoundController.play("streak_big")
	end
end

-- La roca pierde una etapa (1-3): crujido fuerte del material y un golpe grave que baja con cada etapa.
-- La etapa llega justo después de tu golpe: usa el material y el tono de sonido de esa roca.
function SoundController.stage(material: string, stage: number, position: Vector3)
	stage = math.clamp(tonumber(stage) or 1, 1, 3)
	local pitch = 1
	if os.clock() - lastHitTime < 1 then
		material, pitch = lastMaterial, lastPitch
	end
	if not Assets.Sounds["crack_" .. tostring(material)] then
		material = "stone"
	end
	SoundController.play("crack_" .. material, position, pitch * (1.1 - stage * 0.08), 0.8 + stage * 0.25)
	SoundController.play("stage", position, 1.15 - stage * 0.12, 0.6 + stage * 0.2)
end

-- Cada gema que llega a ti: pops que suben de nota, y empiezan más arriba con la racha.
-- Si dos gemas llegan casi a la vez, la segunda espera un poco: el arpegio se oye entero.
local PICKUP_SPACING, PICKUP_MAX_WAIT = 0.045, 0.3
local nextPickupAt = 0
function SoundController.collect(index: number, rocksInARow: number?, _position: Vector3?)
	local base = math.clamp((rocksInARow or streak) - 1, 0, 5)
	local pitch = note(base + math.max(index, 1)) * 0.8
	local now = os.clock()
	local at = math.max(now, nextPickupAt)
	if at - now > PICKUP_MAX_WAIT then
		return -- demasiadas a la vez: mejor perder una nota que oírla tarde
	end
	nextPickupAt = at + PICKUP_SPACING
	if at <= now then
		SoundController.play("pickup", nil, pitch, 1, 2)
	else
		task.delay(at - now, SoundController.play, "pickup", nil, pitch, 1, 2)
	end
end

------------------------------------------------------------------ VENTAS
-- La venta suena según lo que ganas comparado con tus ventas de antes: normal, buena (cascada de
-- monedas) o de las mejores (además ka-ching y destello). Con pocas ventas aún, la primera grande ya
-- lo es. Solo sonido: no toca monedas.
local saleAverage: number? = nil
local saleCount = 0
function SoundController.sold(amount: number?): string
	local value = tonumber(amount) or 0
	local tier = "sell"
	if value > 0 then
		local average = saleAverage
		if average and average > 0 then
			local ratio = value / average
			tier = if ratio >= 2 then "sell_big" elseif ratio >= 1.15 then "sell_more" else "sell"
		end
		saleCount += 1
		-- Media que se mueve: las ventas de ahora pesan más que las del principio.
		saleAverage = if average then average + (value - average) * (if saleCount < 4 then 0.5 else 0.25) else value
	end
	SoundController.play("sell")
	if tier ~= "sell" then
		SoundController.play("sell_more")
		if tier == "sell_big" then
			SoundController.play("sell_big")
		end
	end
	return tier
end

------------------------------------------------------------------ COMPRAS
-- Sonido de cada petición que el servidor acepta (HudController.request). Las mejoras seguidas
-- suben de nota, como la racha. Lo que no es una compra (seguir a un robot, ponerse un aspecto) ya
-- sonó con el clic del botón y aquí no repite.
local PURCHASE = { Upgrade = "upgrade", UpgradeMine = "upgrade", Drill = "upgrade", BuyMiner = "buy" }
local NOT_A_PURCHASE = { SetFollower = true, SetSkin = true, LeaveCart = true }
local upgradeRun, upgradeAt = 0, -math.huge
function SoundController.purchased(action: string?)
	if action and NOT_A_PURCHASE[action] then
		return
	end
	local name = action and PURCHASE[action] or "buy"
	if name ~= "upgrade" then
		SoundController.play(name)
		return
	end
	local now = os.clock()
	upgradeRun = if now - upgradeAt < 1.5 then math.min(upgradeRun + 1, 4) else 1
	upgradeAt = now
	SoundController.play("upgrade", nil, note(upgradeRun))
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
	for _, take in Firmas.takes() do
		add(take[1])
	end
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
