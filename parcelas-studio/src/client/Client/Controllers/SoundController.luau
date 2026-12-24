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

------------------------------------------------------------------ RESERVA
-- Si Roblox no deja bajar una toma (en el PC de josemi, HTTP 403), suena en su lugar algo de lo que trae el propio
-- programa: volume_slider.ogg es una nota limpia (las melodías siguen afinadas) y los pasos y saltos, golpes secos.
-- Solo entra con las tomas que han fallado de verdad (preload); en un servidor normal no cambia nada.
local NOTE, STEP, THUD = "rbxasset://sounds/volume_slider.ogg", "rbxasset://sounds/action_footsteps_plastic.mp3", "rbxasset://sounds/action_jump_land.mp3"
local failed: { [any]: boolean } = {} -- tomas que no se han podido bajar
local spare: { [any]: any } = {} -- [toma] = { archivo, segundo del ataque, ganancia, velocidad }
local function spareFor(takes, with)
	for _, take in takes do
		if type(take[1]) == "number" then
			spare[take[1]] = with
		end
	end
end
do
	local T, S = Assets.Takes, Assets.Sounds
	for _, def in S do
		for _, layer in def.layers do
			spareFor(layer.takes, { NOTE, 0, 0.5, 1 })
		end
	end
	for name, with in {
		CLINK = { NOTE, 0, 0.5, 2 }, DING = { NOTE, 0, 0.6, 2 }, GLASS = { NOTE, 0, 0.4, 4 }, SHIMMER = { NOTE, 0, 0.15, 4 }, COINS = { NOTE, 0, 0.3, 4 },
		SLAM = { THUD, 0.02, 2.5, 0.9 }, FIRE = { THUD, 0.02, 2, 0.6 }, SPARK = { STEP, 0.04, 2, 2.2 },
	} do
		spareFor(T[name], with)
	end
	spareFor(S.hit_stone.layers[1].takes, { THUD, 0.02, 2.5, 1.6 }) -- pico
	spareFor(S.crack_stone.layers[1].takes, { STEP, 0.04, 2, 1.5 }) -- crujido
	spareFor(S.crack_ice.layers[1].takes, { STEP, 0.04, 1.6, 2 }) -- hielo
	spareFor(S.break_stone.layers[2].takes, { STEP, 0.04, 2, 1.1 }) -- escombro
	-- Las dos fanfarrias no se imitan con una nota: sin ellas queda la melodía.
	for _, name in { "fanfarria", "fanfarriaMayor" } do
		spare[Firmas.INSTRUMENTS[name][1][1]] = nil
	end
end

-- Una toma no se ha podido bajar. La usa preload (y las pruebas).
function SoundController.takeFailed(id)
	failed[id] = true
end

-- El aviso de PreloadAsync da «Success» también con sonidos que no se han podido bajar (visto en Studio con HTTP 403),
-- así que se pregunta por el estado de verdad. Una toma fallida se recuerda y no se vuelve a preguntar.
local function takeFails(id): boolean
	if not failed[id] and type(id) == "number" and ContentProvider:GetAssetFetchStatus(idOf(id)) == Enum.AssetFetchStatus.Failure then
		failed[id] = true
	end
	return failed[id] == true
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
	local take, rate = draw(layer.takes), 1 -- { id, segundo del ataque, ganancia }
	if takeFails(take[1]) then
		take = spare[take[1]]
		if not take then
			return
		end
		rate = take[4]
	end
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
	sound.PlaybackSpeed = (layer.speed or 1) * rate * pitch * (1 + random:NextNumber(-vary, vary))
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

-- Sonidos con `merge` (parcelas): si llegan varios de golpe, porque un taladro muy bueno abre tres parcelas a la
-- vez, suena solo el último.
local merging: string?, releasing = nil, false
-- Tirada de diez: un solo robot protagonista. Mientras suena, los iguales o menores van a media voz y sin fanfarria.
local starDuck, starUntil = 0, 0
local FANFARE = 4 -- s de cola a partir de los que una capa es fanfarria (Firmas.INSTRUMENTS)

local lastPlayed: { [string]: number } = {}
local lastFamily: { [string]: { time: number, rank: number } } = {}
-- Reproduce un sonido de Assets.Sounds. Con position suena en 3D en ese punto.
-- pitch multiplica el tono y gain el volumen; priority (1 a 3) cambia la importancia por defecto.
-- Devuelve true si ha sonado.
local preview = require(game:GetService("ReplicatedStorage").Shared.AudioTaller)
local function localSample(name, clip, level, gap, duck)
	if not preview[clip] then return end
	Assets.Sounds[name] = {layers={{takes={{preview[clip],0,1}},volume=level,vary=0}}, gap=gap,priority=3,duck=duck}
end
localSample("robotTaller",3,.53,1.8,1.7)
localSample("portalTaller",4,.37,4,1.6)
localSample("cobreTaller",5,.46,.085,.12)
-- Las grabaciones de Studio pasan por el mismo límite de voces y el grupo de efectos.
localSample("cuarzoTaller",7,.48,.105,nil)
localSample("fracturaTaller",8,.37,.135,nil)
localSample("presionTaller",9,.52,1.3,nil)
localSample("botonTaller",10,.38,.07,nil)
localSample("hallazgoTaller",11,.35,.085,nil)
localSample("mejoraTaller",12,.51,.28,.35)
localSample("corteTaller",13,.38,.085,nil)
localSample("golpeTaller",14,.48,.082,nil)
localSample("paradaTaller",15,.44,.155,nil)
localSample("esquivaTaller",16,.41,.19,nil)
localSample("sismoTaller",17,.60,.48,.57)
localSample("avisoTaller",18,.32,.49,nil)
-- Grabaciones breves de material. Un canal para el contacto, otro para el
-- último crujido y otro para el desprendimiento. Sin repetir el premio musical.
localSample("golpeMetal",20,.385,.142,nil)
localSample("golpeTierra",21,.34,.122,nil)
localSample("golpeCarbon",22,.38,.117,nil)
localSample("golpeRoca",23,.234,.118,nil)
localSample("golpeGema",24,.26,.155,nil)
localSample("golpeOro",25,.32,.172,nil)
localSample("ultimaGrieta",26,.36,.225,nil)
localSample("pedregal",27,.342,.148,nil)
localSample("fragmentos",28,.29,.135,nil)
localSample("desprendeMetal",29,.42,.172,nil)
localSample("trozosHielo",30,.32,.159,nil)
localSample("robotGuarda",31,.27,.39,nil)
localSample("robotCobra",32,.34,.6,nil)
local banco={
 stone={"golpeRoca","pedregal"}, soft={"golpeTierra","fragmentos"},
 coal={"golpeCarbon","pedregal"}, metal={"golpeMetal","desprendeMetal"},
 gold={"golpeOro","desprendeMetal"}, crystal={"golpeGema","fracturaTaller"},
 ice={"cuarzoTaller","trozosHielo"}, shell={"golpeGema","fragmentos"},
 lava={"golpeCarbon","pedregal"}, cosmic={"golpeOro","fracturaTaller"},
}
local familias={
 gold={"Oro","Oro antiguo","Pirita","Electrum"}, coal={"Carbón","Obsidiana"},
 metal={"Hierro","Cobre","Plata","Estaño","Plomo","Cobalto","Platino","Chatarra","Circuitos","Acero negro","Titanio","Galvanita"},
 crystal={"Aguamarina","Diamante","Cuarzo","Amatista","Fluorita","Zafiro","Ópalo","Granate","Topacio azul","Rubí","Turquesa","Lapislázuli","Cornalina","Peridoto","Cuarzo rosa","Celestita","Cristal de rayo"},
 soft={"Arcilla","Arenisca","Musgorita","Esporita","Azufre","Nubita"},
 ice={"Escarcha","Corazón helado"}, stone={"Piedra","Granito","Pizarra"},
}
local especial={}
for family,names in familias do for _,id in names do especial[id]=family end end
local function toma(id,material,index)
 local group=if material=="ice" and index==-1 then "ice" else especial[id] or material
 local record=banco[group]
 local key=record and record[math.abs(index)]
 if index==2 and id=="Cobre" and preview[5] then key="cobreTaller" end
 if key and Assets.Sounds[key] then return key end
 return (if math.abs(index)==1 then "hit_" else "break_")..material
end
-- También sirve a las pruebas de coherencia de las 12 parcelas.
function SoundController.samplesFor(id,iced)
 local material=materialByRock[id] or "stone"
 if iced then return toma(id,"ice",-1),toma("","ice",2) end
 return toma(id,material,1),toma(id,material,2)
end
local localFx={click="botonTaller",pickup="hallazgoTaller",upgrade="mejoraTaller",geoda_grieta="cuarzoTaller",
	geoda_abre="fracturaTaller",geoda_ojos="presionTaller",geoda_estallido="fracturaTaller",geoda_pose="robotTaller",
	geoda_mejora_1="mejoraTaller",geoda_mejora_2="mejoraTaller",geoda_mejora_3="mejoraTaller"}
function SoundController.hasSample(name:string)
	return Assets.Sounds[name]~=nil
end
function SoundController.play(name: string, position: Vector3?, pitch: number?, gain: number?, priority: number?): boolean
	local localName = localFx[name]
	if localName and Assets.Sounds[localName] then name=localName end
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
	if def.merge and not releasing then
		if not merging then
			task.delay(def.merge, function()
				local last = merging :: string
				merging, releasing = nil, true
				SoundController.play(last, position, pitch, gain, priority)
				releasing = false
			end)
		end
		merging = name
		return true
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
	local backing = false
	if name:find("^robot_") then
		local duck = def.duck or 0
		backing = now < starUntil and duck <= starDuck
		if backing then
			gainNow *= 0.5
		elseif duck > 0 then
			starDuck, starUntil = duck, now + duck
		end
	end
	for _, layer in def.layers do
		if backing and (layer.cut or 0) >= FANFARE then
			continue
		end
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
	if def.duck and not backing then
		SoundController.duck(def.duck)
	end
	return true
end

------------------------------------------------------------------ PARCELA NUEVA
-- El motivo de DRILLVERSE al abrir una parcela: siempre las mismas cinco notas (se reconoce), con el instrumento
-- y el tono de cada bioma. La última encaja a ZONE_LANDS s, cuando el emblema (ZoneController), y todo se apaga
-- hacia el segundo y medio. Ocupa el sitio de Firmas.forZone («zona_N»): Audio.client lo pide igual que antes.
SoundController.ZONE_LANDS = 0.95
local ZONE_LENGTH = 1.5
local MOTIF = { { 0, 0 }, { 7, 0.18 }, { 4, 0.36 }, { 9, 0.62 }, { 12, SoundController.ZONE_LANDS } } -- { semitono, segundo }
-- tema = { instrumento de la melodía, el que adorna la última nota, tono }. Instrumentos de Shared/Firmas.
local ZONE_VOICE = {
	meadow = { "madera", "monedas", 0 }, mushroom = { "madera", "destello", -4 }, coral = { "madera", "cristal", 5 }, quarry = { "metal", "madera", 0 },
	crystal = { "cristal", "destello", 3 }, mine = { "metal", "tambor", -5 }, ice = { "hielo", "destello", 5 }, volcano = { "campana", "fuego", -5 },
	ruins = { "campana", "tambor", -2 }, islands = { "campana", "destello", 4 }, scrap = { "metal", "chispa", 3 }, storm = { "cristal", "chispa", -3 },
}
for id, field in Fields do
	local own = ZONE_VOICE[field.theme] or ZONE_VOICE.meadow
	local name, layers, notes = "zona_" .. id, {}, {}
	local function add(instrument: string, semitone: number, at: number, gain: number)
		local def = Firmas.INSTRUMENTS[instrument]
		table.insert(notes, { instrument = instrument, semitone = semitone, at = at, gain = gain })
		table.insert(layers, {
			takes = { def[1] }, speed = Firmas.speedOf(def, semitone), volume = def[3] * gain, vary = 0, voices = 8,
			cut = math.min(def[4], ZONE_LENGTH - at), delay = if at > 0 then at else nil,
		})
	end
	for i, step in MOTIF do
		add(own[1], own[3] + step[1], step[2], 0.7 + i * 0.07)
	end
	add(own[2], own[3], SoundController.ZONE_LANDS, 0.6)
	if own[1] ~= "campana" then
		add("campana", own[3] + 12, SoundController.ZONE_LANDS, 0.6) -- la misma campana cierra las doce
	end
	Firmas.scores[name] = { notes = notes, grade = 4, finish = SoundController.ZONE_LANDS }
	Assets.Sounds[name] = { layers = layers, gap = 4, priority = 3, duck = ZONE_LENGTH, merge = 0.06 }
	Assets.SoundsNavidad[name] = Assets.SoundsNavidad.unlock
end

-- Parcela abierta. El aviso del servidor (Audio.client) pide lo mismo: suena una sola vez.
function SoundController.zoneUnlocked(id: number)
	SoundController.play(if preview[4] then "portalTaller" else "zona_" .. id)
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
local lastFrozen=false
local previousStrike,beat=0,0
local lastOtherBreak = -math.huge

function SoundController.streak(): number
	return streak
end

-- Golpe propio. Cuanto más rota está la roca, más agudo el golpe y más crujido: se oye que cede.
function SoundController.hit(rock: BasePart, position: Vector3?)
	local material = SoundController.materialOf(rock)
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	local broken = if hp and maxHp and maxHp > 0 then 1 - math.clamp(hp / maxHp, 0, 1) else 0
	local now=os.clock()
	local elapsed=now-lastHitTime
	beat=if lastHitPosition==rock.Position and elapsed<.58 then (beat+1)%5 else 0
	previousStrike=if beat==0 then 0 else elapsed
	lastFrozen=(tonumber(rock:GetAttribute("Ice")) or 0)>0
	lastHitPosition, lastHitTime, lastMaterial = rock.Position, now, material
	lastRockId = tostring(rock:GetAttribute("RockId"))
	lastPitch = SoundController.pitchOf(lastRockId)
	local at = position or rock.Position
	local sample=SoundController.samplesFor(lastRockId,lastFrozen)
	local speed=lastPitch*(1+broken*.118+(if beat==1 then .018 elseif beat==3 then -.017 else 0))
	local density=if previousStrike>0 and previousStrike<.16 then .76 else 1
	SoundController.play(sample,at,speed,density*(if beat==0 then 1.07 else .93),2)
	if broken>.45 and beat%3==1 then
		SoundController.play("crack_" .. material,at,lastPitch*(.95+broken*.12),.23+broken*.20,1)
	end
	-- Raro, épico o legendario: un «tin» flojito encima, cada vez un poco más alto según cede.
	local rarity = SoundController.rarityOf(lastRockId)
	if rarity >= 3 and beat==0 and not lastFrozen then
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
	local _,release=SoundController.samplesFor(lastRockId,lastFrozen)
	SoundController.play(release,position,lastPitch*(1+math.min(streak,10)*.008),1,3)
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
	if stage==3 and preview[26] then
		SoundController.play("ultimaGrieta",position,pitch*1.04,1,2)
	else
		SoundController.play("crack_"..material,position,pitch*(1.1-stage*.08),.46+stage*.13,2)
	end
	SoundController.play("stage",position,1.15-stage*.12,.34+stage*.135,1)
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
-- Es uno solo para el taladro de la mano y el de la geoda (GeodaSound): suena si cualquiera de los dos lo pide.
local loop: Sound? = nil
local drilling = false
local asking = { hand = false, geode = false }
function SoundController.setDrilling(active: boolean, hitsPerSecond: number?, who: string?)
	asking[who or "hand"] = active
	if not active and (asking.hand or asking.geode) then
		return -- el otro sigue taladrando
	end
	if not active and not drilling then
		return
	end
	local def = Assets.DrillLoop
	local s = loop
	if not s then
		s = Instance.new("Sound")
		s.Name = "MotorTaladro"
		s.SoundId = preview[6] or idOf(def.id)
		s.Looped = true
		s.Volume = 0
		s.SoundGroup = sfxGroup
		s.PlaybackRegionsEnabled = not preview[6]
		s.PlaybackRegion = NumberRange.new(def.from, def.to)
		s.LoopRegion = NumberRange.new(def.from, def.to)
		s.Parent = sfxGroup
		loop = s
	end
	if not preview[6] and active and not drilling and takeFails(def.id) then -- reserva: el viento de caer, acelerado, hace de motor
		s.SoundId = "rbxasset://sounds/action_falling.ogg"
		s.PlaybackRegionsEnabled = false
	end
	if active then
		s.PlaybackSpeed = (preview[6] and 1 or def.speed) * math.clamp(0.85 + (hitsPerSecond or 3) * 0.04, 0.85, 1.5)
	end
	if active == drilling then
		return
	end
	drilling = active
	if active then
		s:Play()
		TweenService:Create(s, TweenInfo.new(0.12), { Volume = if preview[6] then .56 elseif failed[def.id] then 1.5 else def.volume }):Play()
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
	for id in seen do
		takeFails(id)
	end
	-- Solo en Studio y si está la preescucha de Codex (Shared/AudioTaller): su «Robot legendario» hace de fanfarria.
	local fanfare = Firmas.INSTRUMENTS.fanfarriaMayor[1][1]
	local module = failed[fanfare] and Shared:FindFirstChild("AudioTaller")
	if module then
		local ok, clips = pcall(require, module)
		if ok and type(clips) == "table" and clips[3] then
			spare[fanfare] = { clips[3], 0.17, 0.9, 1 }
		end
	end
end

return SoundController
