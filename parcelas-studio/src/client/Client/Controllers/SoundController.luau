-- Motor de sonido del juego. Los sonidos y la mezcla están en Shared/Config/Assets.lua.
-- Cada sonido es una lista de CAPAS (impacto, peso, crujido, escombro) y cada capa una BOLSA de
-- tomas que no se repiten seguidas. Cada toma empieza en su ataque medido: el golpe se oye a la
-- vez que se ve. Cada mineral suena según su material (piedra, cristal, hielo, metal, lava, cósmico).
-- Mezcla: DrillverseAudio > Musica > Atenuacion / Efectos > Contacto y Ambiente. Las voces se reutilizan.
-- Los sonidos propios (Config/Sonidos) mandan sobre los de Assets cuando están sus archivos.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Fields = require(Shared.Config.Fields)
local Firmas = require(Shared.Firmas)
local Sonidos = require(Shared.Config.Sonidos)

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
local contactGroup = newGroup("Contacto", sfxGroup, 1) -- la broca y la roca: el eco de cada capa solo les toca a ellas (SonidoPicar)
SoundController.contactOutput = contactGroup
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

-- Baja la música sin tocar el ajuste del jugador. Varias bajadas a la vez se suman bien: manda la más profunda
-- mientras dura, así un aviso corto no devuelve la música en mitad de un premio. sesion: quién la pide (ver SESIONES).
local duckLevel = 1
local ducks: { any } = {} -- { hasta, nivel, sesion }
local function duckNow()
	local now, wanted = os.clock(), 1
	for i = #ducks, 1, -1 do
		if ducks[i].hasta <= now + 1e-3 then
			table.remove(ducks, i)
		else
			wanted = math.min(wanted, ducks[i].nivel)
		end
	end
	if wanted ~= duckLevel then
		TweenService:Create(duckGroup, TweenInfo.new(if wanted < duckLevel then 0.2 else 0.9), { Volume = wanted }):Play()
		duckLevel = wanted
	end
end
function SoundController.duck(seconds: number, level: number?, sesion: any?)
	table.insert(ducks, { hasta = os.clock() + seconds, nivel = level or 0.35, sesion = sesion })
	duckNow()
	task.delay(seconds, duckNow)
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

------------------------------------------------------------------ SONIDOS PROPIOS
-- Los de recursos/sonidos/drillverse_2512, con la mezcla de Config/Sonidos. Si no están (ni copiados en Studio ni
-- subidos), `propios` queda vacía y todo suena como antes.
local propios = Sonidos.definiciones()
local PROPIOS = next(propios) ~= nil
local grupos = { contacto = contactGroup, ambiente = ambienceGroup }
local function cascabeles() -- los de Navidad, con los nuestros
	local takes = if PROPIOS then Sonidos.tomas("cascabel_copo") else {}
	for _, layers in if #takes > 0 then Assets.SoundsNavidad else {} do
		for _, layer in layers do
			layer.takes, layer.volume, layer.speed, layer.cut = takes, 0.16, nil, nil
		end
	end
end
cascabeles()
-- Nombres que ya cubre otro aviso mejor puesto (SonidoEventos): pedirlos deja de sonar.
local callados: { [string]: boolean } = {}
function SoundController.callar(name: string)
	callados[name] = true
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
-- así que se pregunta por el estado de verdad. Una toma fallida se recuerda y no se vuelve a preguntar. Vale para los
-- números y para las rutas de la carpeta local, que puede estar a medias.
local function takeFails(id): boolean
	if not failed[id] and ContentProvider:GetAssetFetchStatus(idOf(id)) == Enum.AssetFetchStatus.Failure then
		failed[id] = true
	end
	return failed[id] == true
end

-- Archivo con el que sonaría ese nombre si es de los propios y ha cargado; nil si le faltan todas sus tomas.
function SoundController.propio(name: string): string?
	local def = propios[name]
	for _, take in if def then def.layers[1].takes else {} do
		if not takeFails(take[1]) then
			return idOf(take[1])
		end
	end
	return nil
end

local bags: { [any]: { any } } = {}
local lastTake: { [any]: any } = {}
local function draw(takes)
	if #takes == 1 then
		return takes[1]
	end
	local bag = bags[takes]
	if not bag or #bag == 0 then
		bag = {}
		for _, take in takes do
			if not takeFails(take[1]) then -- el turno de las que no han cargado lo hacen las demás
				table.insert(bag, take)
			end
		end
		if #bag == 0 then
			return takes[random:NextInteger(1, #takes)] -- no hay ninguna: playLayer pone su reserva
		end
		random:Shuffle(bag)
		if bag[#bag] == lastTake[takes] then
			bag[1], bag[#bag] = bag[#bag], bag[1]
		end
		bags[takes] = bag
	end
	local take = table.remove(bag)
	if takeFails(take[1]) then -- se ha sabido después de barajar
		bags[takes] = nil
		return draw(takes)
	end
	lastTake[takes] = take
	return take
end

-- Para quien crea su propio Sound (MechaController): la siguiente toma de ese sonido; nil si no ha cargado ninguna.
function SoundController.toma(name: string): string?
	return if SoundController.propio(name) then idOf(draw(propios[name].layers[1].takes)[1]) else nil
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

-- Apaga una voz con un fundido corto, si sigue con el mismo sonido.
local function fadeVoice(v, token: number, seconds: number)
	local sound = v.sound
	if v.token ~= token or not sound.IsPlaying then
		return
	end
	local fade = TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 })
	v.tween = fade
	fade:Play()
	task.wait(seconds + 0.01)
	if v.token == token then
		v.tween = nil
		sound:Stop()
	end
end

local sesionActual: any = nil -- la que está pidiendo un sonido ahora mismo (ver SESIONES)
local function playLayer(layer, position: Vector3?, pitch: number, gain: number, sesion: any?)
	if not SoundController.audible("sfx") or sesion and not sesion.viva then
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
	sound.SoundGroup = grupos[layer.grupo] or sfxGroup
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
	if sesion then
		table.insert(sesion.voces, { v, token })
	end
	if layer.cut then -- cola recortada con un fundido corto, para que no se amontone
		task.delay(layer.cut, fadeVoice, v, token, 0.12)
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
-- Avisos que se cuentan con el oído: tienen que sonar todos aunque lleguen muy juntos, así que llevan su propio
-- intervalo (s) con cualquier banco de sonidos. Sin él, las grietas de una geoda corta a 15 imágenes por segundo
-- (67 ms entre dos) perdían una, y en la reserva compartían el de cuarzoTaller (105 ms) con los golpes al hielo.
local INTERVALO: { [string]: number } = { geoda_grieta = 0.03 }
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
-- La separación queda por debajo del taladro más rápido (6,4 golpes por segundo, 156 ms): cada golpe se oye.
localSample("golpeMetal",20,.385,.09,nil)
localSample("golpeTierra",21,.34,.09,nil)
localSample("golpeCarbon",22,.38,.09,nil)
localSample("golpeRoca",23,.234,.09,nil)
localSample("golpeGema",24,.26,.09,nil)
localSample("golpeOro",25,.32,.09,nil)
localSample("ultimaGrieta",26,.36,.225,nil)
localSample("pedregal",27,.342,.148,nil)
localSample("fragmentos",28,.29,.135,nil)
localSample("desprendeMetal",29,.42,.172,nil)
localSample("trozosHielo",30,.32,.159,nil)
localSample("robotGuarda",31,.27,.39,nil)
localSample("robotCobra",32,.34,.6,nil)
localSample("denegadoTaller","denegado",.5,.4,.3)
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
local localFx={click="botonTaller",bag_full="denegadoTaller",pickup="hallazgoTaller",upgrade="mejoraTaller",geoda_grieta="cuarzoTaller",
	geoda_abre="fracturaTaller",geoda_ojos="presionTaller",geoda_estallido="fracturaTaller",geoda_pose="robotTaller",
	geoda_mejora_1="mejoraTaller",geoda_mejora_2="mejoraTaller",geoda_mejora_3="mejoraTaller"}
function SoundController.hasSample(name:string)
	return propios[name]~=nil or Assets.Sounds[name]~=nil
end
function SoundController.play(name: string, position: Vector3?, pitch: number?, gain: number?, priority: number?): boolean
	if callados[name] or (position and name=="streak" and propios.suerte_estallido) then
		return false -- el acorde que SuerteController canta con «streak» ya va dentro de los sonidos del bloque
	end
	local clave = if INTERVALO[name] then name else nil
	local def = if SoundController.propio(name) then propios[name] else nil
	if not def then
		local localName = localFx[name]
		if localName and Assets.Sounds[localName] then name=localName end
		def = Assets.Sounds[name]
	end
	if not def or not SoundController.audible("sfx") or tooFar(position) then
		return false
	end
	local now = os.clock()
	local gap = if clave then INTERVALO[clave] else gapOf(name, def)
	if gap > 0 and now - (lastPlayed[clave or name] or -math.huge) < gap then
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
	lastPlayed[clave or name] = now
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
	local sesion = sesionActual
	for _, layer in def.layers do
		if backing and (layer.cut or 0) >= FANFARE then
			continue
		end
		if layer.delay then
			task.delay(layer.delay, playLayer, layer, position, pitchNow, gainNow, sesion)
		else
			playLayer(layer, position, pitchNow, gainNow, sesion)
		end
	end
	-- En Navidad algunos sonidos llevan una capa de cascabeles encima.
	local festive = ReplicatedStorage:GetAttribute("NavidadActiva") == true and Assets.SoundsNavidad[name]
	if festive then
		for _, layer in festive do
			task.delay(layer.delay or 0, playLayer, layer, position, 1, gainNow, sesion)
		end
	end
	if def.duck and not backing then
		SoundController.duck(def.duck, nil, sesion)
	end
	return true
end

------------------------------------------------------------------ SESIONES
-- Una escena con principio y fin, como abrir una geoda. Lo que se pide por su sesión se corta de golpe al cerrar o
-- al saltar: las voces se funden, las notas que faltaban no llegan y la música vuelve. Después de cortar() esa sesión
-- ya no suena más (ni lo que se dejó con task.delay): cada apertura abre la suya.
--   local apertura = SoundController.sesion()
--   apertura.play("geoda_robot", nil, 1, 1)   igual que SoundController.play
--   apertura.duck(5, 0.15)                    igual que SoundController.duck
--   apertura.cortar(0.15)                     segundos de fundido
function SoundController.sesion(): any
	local sesion = { viva = true, voces = {} }
	function sesion.play(name: string, position: Vector3?, pitch: number?, gain: number?, priority: number?): boolean
		if not sesion.viva then
			return false
		end
		local antes = sesionActual
		sesionActual = sesion
		local sono = SoundController.play(name, position, pitch, gain, priority)
		sesionActual = antes
		return sono
	end
	function sesion.duck(seconds: number, level: number?)
		if sesion.viva then
			SoundController.duck(seconds, level, sesion)
		end
	end
	function sesion.cortar(seconds: number?)
		if not sesion.viva then
			return
		end
		sesion.viva = false
		for _, voz in sesion.voces do
			task.spawn(fadeVoice, voz[1], voz[2], seconds or 0.15)
		end
		table.clear(sesion.voces)
		for i = #ducks, 1, -1 do
			if ducks[i].sesion == sesion then
				table.remove(ducks, i)
			end
		end
		duckNow()
	end
	return sesion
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
local function motivo(id: number, field: any)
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
for id, field in Fields do
	motivo(id, field)
end

-- Parcela abierta. El aviso del servidor (Audio.client) pide lo mismo: suena una sola vez.
function SoundController.zoneUnlocked(id: number)
	SoundController.play(if preview[4] and not PROPIOS then "portalTaller" else "zona_" .. id)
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
-- robots, suena más baja para no taparla. info: la ficha de PicarEventos (mio, racha, mineral). Manda sobre lo último
-- que picaste: al saltar deprisa a otra roca, la confirmación de la primera llega cuando ya estás con la segunda.
function SoundController.rockBroken(position: Vector3, color: Color3, info: any?)
	local now = os.clock()
	local last = lastHitPosition ~= nil and now - lastHitTime < 1.5 and (lastHitPosition - position).Magnitude < 1
	local mine = if info and info.mio ~= nil then info.mio else last
	if not mine then
		if now - lastOtherBreak >= 0.08 then -- las roturas ajenas (robots, otros jugadores) no se amontonan
			lastOtherBreak = now
			SoundController.play("break_" .. SoundController.materialOfColor(color), position, pitchByColor[color:ToHex()] or 1, 0.4, 1)
		end
		return
	end
	local id, pitch, frozen = lastRockId, lastPitch, lastFrozen
	if last then
		lastHitPosition = nil
	elseif info and info.mineral then
		id, pitch, frozen = info.mineral, SoundController.pitchOf(info.mineral), false
	end
	streak = if info and (info.racha or 0) > 0 then info.racha elseif now - streakTime < Assets.STREAK_SECONDS then streak + 1 else 1
	streakTime = now
	local _,release=SoundController.samplesFor(id,frozen)
	SoundController.play(release,position,pitch*(1+math.min(streak,10)*.008),1,3)
	SoundController.play("streak", nil, note(streak), 0.6 + math.min(streak, 10) * 0.04, 3)
	local own = Firmas.forBreak(id) -- poco común o mejor: además, el final de su melodía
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
	if propios[tier] then
		SoundController.play(tier) -- cada venta propia es una pieza entera: no se suman
		return tier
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

------------------------------------------------------------------ BUCLES
-- Sonido continuo con su clave («trineo», «robot_12», «cascada_3»). Se puede llamar en cada fotograma: entra y sale
-- fundido y persigue el tono y el volumen sin escalones. o = { en = parte o Vector3 (sin ella, 2D), tono, volumen }.
-- Cuánto suena de cerca y hasta dónde llega está en Sonidos.BUCLES. Devuelve false si ese archivo no está.
local IGUALES = 3 -- cuántos bucles del mismo archivo suenan a la vez: los más cercanos a la cámara
local bucles: { [string]: any } = {}
local salientes: { any } = {} -- los que se apagan porque su clave ha cambiado de archivo
local repaso = 0

local function sitio(en: any): Vector3?
	if typeof(en) == "Vector3" then
		return en
	end
	return if typeof(en) == "Instance" and en.Parent then en.Position else nil
end

local function nuevoBucle(nombre: string, ruta: any): any
	local dato = Sonidos.BUCLES[nombre]
	local sound = Instance.new("Sound")
	sound.Name = nombre
	sound.SoundId = idOf(ruta)
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = grupos[dato[3]] or sfxGroup
	return { nombre = nombre, sound = sound, dato = dato, nivel = 0, meta = 0, tono = 1, tonoMeta = 1, cupo = true, callado = 0 }
end

function SoundController.bucle(clave: string, nombre: string, activo: boolean, o: any?): boolean
	local b = bucles[clave]
	if not activo then
		if b then
			b.meta = 0
		end
		return false
	end
	local ruta = Sonidos.BUCLES[nombre] and Sonidos.ruta(nombre)
	if not ruta then
		return false
	end
	if b and b.nombre ~= nombre then
		b.meta = 0
		table.insert(salientes, b)
		b = nil
	end
	if not b then
		b = nuevoBucle(nombre, ruta)
		bucles[clave] = b
	end
	b.en = o and o.en
	b.tonoMeta = o and o.tono or 1
	b.meta = o and o.volumen or 1
	return true
end

-- Un paso de un bucle. Devuelve false cuando lleva un rato callado y se puede quitar.
local function pasoBucle(b: any, dt: number): boolean
	local sound, donde = b.sound, b.en and sitio(b.en)
	local meta = if b.en and not donde then 0 else b.meta -- su pieza ya no existe
	if not b.cupo or not SoundController.audible("sfx") then
		meta = 0
	end
	b.nivel += (meta - b.nivel) * (1 - math.exp(-dt / (if meta > b.nivel then 0.05 else 0.09)))
	b.tono += (b.tonoMeta - b.tono) * (1 - math.exp(-dt / 0.07))
	if meta <= 0 and b.nivel < 0.004 then
		b.nivel = 0
		if sound.IsPlaying then
			sound:Stop()
		end
		b.callado += dt
		return b.callado < 8 or b.meta > 0
	end
	b.callado = 0
	if not b.puesto then
		b.puesto = true
		if donde then
			b.attachment = Instance.new("Attachment")
			b.attachment.Name = "BucleDrillverse"
			b.attachment.Parent = workspace.Terrain
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 12
			sound.RollOffMaxDistance = math.max(b.dato[2], 30)
		end
		sound.Parent = b.attachment or sfxGroup
	end
	if b.attachment and donde then
		b.attachment.WorldPosition = donde
	end
	sound.Volume = b.dato[1] * b.nivel
	sound.PlaybackSpeed = b.tono
	if not sound.IsPlaying then
		b.tono = b.tonoMeta
		sound.PlaybackSpeed = b.tono
		sound:Play()
		if donde then -- dos iguales a la vez no van a compás
			sound.TimePosition = random:NextNumber() * Sonidos.segundos(b.nombre)
		end
	end
	return true
end

local function quitarBucle(b: any)
	b.sound:Destroy()
	if b.attachment then
		b.attachment:Destroy()
	end
end

function SoundController.pasoBucles(dt: number)
	repaso += dt
	if repaso > 0.25 then -- reparto de sitio: los más cercanos de cada archivo, y ninguno fuera de su alcance
		repaso = 0
		local camera = workspace.CurrentCamera
		local porNombre: { [string]: { any } } = {}
		for _, b in bucles do
			local donde = b.en and sitio(b.en)
			b.lejos = if donde and camera then (camera.CFrame.Position - donde).Magnitude else 0
			b.cupo = not donde or b.lejos <= b.dato[2] + 5
			if donde and b.cupo and b.meta > 0 then
				porNombre[b.nombre] = porNombre[b.nombre] or {}
				table.insert(porNombre[b.nombre], b)
			end
		end
		for _, lista in porNombre do
			if #lista > IGUALES then
				table.sort(lista, function(x, y)
					return x.lejos < y.lejos
				end)
				for i = IGUALES + 1, #lista do
					lista[i].cupo = false
				end
			end
		end
	end
	for clave, b in bucles do
		if not pasoBucle(b, dt) then
			quitarBucle(b)
			bucles[clave] = nil
		end
	end
	for i = #salientes, 1, -1 do
		pasoBucle(salientes[i], dt)
		if salientes[i].nivel == 0 then
			quitarBucle(salientes[i])
			table.remove(salientes, i)
		end
	end
end
if PROPIOS then
	RunService.Heartbeat:Connect(SoundController.pasoBucles)
end

------------------------------------------------------------------ AYUDANTES
-- Un ayudante hace algo: hola, sale, paso, pica, carga, llena, vende, vuelve, recoge, feliz o duerme. rol = su oficio
-- (Miners): cada uno tiene su voz. Hablan de vez en cuando, no en cada viaje. Los de otros, a media voz.
local FRASE = { hola = "alegre", feliz = "alegre", recoge = "alegre", llena = "pregunta", vende = "si", sale = "si" }
local ENTRE_FRASES = { hola = 0.3, feliz = 0.3, recoge = 0.3 } -- s; el resto, HABLA
local HABLA = 7
local hablo: { [string]: number } = {}
function SoundController.ayudante(evento: string, rol: string?, posicion: Vector3?, mio: boolean?): boolean
	local gain, importancia = if mio then 1 else 0.45, if mio then 2 else 1
	local sono = propios["ayudante_" .. evento] ~= nil and SoundController.play("ayudante_" .. evento, posicion, 1, gain, importancia)
	local frase, now = FRASE[evento], os.clock()
	if frase then
		local quien = if propios["voz_" .. tostring(rol) .. "_" .. frase] then rol :: string else "picador"
		if now - (hablo[quien] or -math.huge) >= (ENTRE_FRASES[evento] or HABLA) then
			hablo[quien] = now
			sono = SoundController.play("voz_" .. quien .. "_" .. frase, posicion, 1, gain, importancia) or sono
		end
	end
	return sono
end

-- Carga los archivos propios y apunta los que faltan en la carpeta local, con la misma regla que AudioTaller. Si diera por
-- perdidos más de la mitad, lo que falla es la regla (la carpeta está: lo dice su archivo de prueba) y no se descarta ninguno.
local function sinCargar(list): { string }
	local rutas = {}
	for _, s in list do
		if string.find(s.SoundId, "^rbxasset://") and not s.IsLoaded and ContentProvider:GetAssetFetchStatus(s.SoundId) ~= Enum.AssetFetchStatus.Success then
			table.insert(rutas, s.SoundId)
		end
	end
	return rutas
end
local function cargaPropios(list)
	for _, s in list do
		s.Volume = 0
		s.Parent = SoundService
	end
	ContentProvider:PreloadAsync(list)
	local perdidas, hasta = sinCargar(list), os.clock() + 3 -- a los que tarden se les da un momento
	while #perdidas > 0 and os.clock() < hasta do
		task.wait(0.25)
		perdidas = sinCargar(list)
	end
	for _, ruta in if #perdidas <= #list / 2 then perdidas else {} do
		failed[ruta] = true
	end
	for _, s in list do
		s:Destroy()
	end
end

-- Una lista de sonidos por cargar y cómo añadirle tomas sin repetir.
local function porCargar(seen: { [any]: boolean })
	local list = {}
	return list, function(id)
		-- Los ambientes («amb_») se cargan al sonar: pueden no estar instalados y pedirlos llenaría la consola de errores.
		if not seen[id] and not string.find(tostring(id), "/amb_", 1, true) then
			seen[id] = true
			local s = Instance.new("Sound")
			s.SoundId = idOf(id)
			table.insert(list, s)
		end
	end
end

-- Lo propio, y antes que nada lo de picar.
local function preloadPropios(alCargar: (() -> ())?, seen: { [any]: boolean })
	local list, add = porCargar(seen)
	for _, picar in { true, false } do
		for _, def in propios do
			for _, layer in def.layers do
				for _, take in if (layer.grupo == "contacto") == picar then layer.takes else {} do
					add(take[1])
				end
			end
		end
		for nombre, dato in Sonidos.BUCLES do
			local ruta = (dato[3] == "contacto") == picar and Sonidos.ruta(nombre)
			if ruta then
				add(ruta)
			end
		end
		cargaPropios(list)
		table.clear(list)
	end
	if alCargar then
		task.spawn(alCargar)
	end
end

-- Carga por adelantado: el primer golpe de la partida ya suena a tiempo. alCargar se llama cuando ya se sabe qué archivos
-- propios están (sin ellos, nunca).
function SoundController.preload(alCargar: (() -> ())?)
	local seen = {}
	local list, add = porCargar(seen)
	if PROPIOS then
		preloadPropios(alCargar, seen)
	else
		Sonidos.alLlegar(function()
			preloadPropios(alCargar, {})
		end)
		add(Assets.DrillLoop.id)
	end
	for _, take in Firmas.takes() do
		add(take[1])
	end
	for name, def in Assets.Sounds do
		for _, layer in if propios[name] then {} else def.layers do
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

-- Con los archivos propios, picar suena con Controllers/SonidoPicar: material, profundidad, rareza y Bloque de la
-- Suerte. Cambia hit, stage, rockBroken, collect, streak y setDrilling; sin archivos se quedan los de arriba.
Sonidos.alLlegar(function(tarde: boolean)
	if tarde then -- han contestado con la partida empezada: se monta ahora lo que se habría montado al arrancar
		for nombre, def in Sonidos.definiciones() do
			propios[nombre] = def
		end
		PROPIOS = true
		cascabeles()
		for id, field in Fields do
			motivo(id, field)
		end
		RunService.Heartbeat:Connect(SoundController.pasoBucles)
	end
	local pedido = table.clone(asking)
	for quien in pedido do
		SoundController.setDrilling(false, nil, quien) -- el motor de reserva se para: suena uno u otro
	end
	require(script.Parent.SonidoPicar)(SoundController)
	for quien, gira in pedido do
		if gira then
			SoundController.setDrilling(true, nil, quien)
		end
	end
end)

return SoundController
