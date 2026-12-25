-- Música por zona, solo en tu pantalla (bóveda: "Music and Adaptive Audio").
--   * Cada zona tiene su pieza propia (Config/Sonidos.MUSICA) en dos mezclas de la misma duración: «calma» cuando
--     paseas y «viva» cuando picas (SoundController.actividad). Al cambiar, la otra entra por el mismo segundo.
--   * Al acabar hay un descanso largo, solo con el ambiente, para que no canse.
--   * Dentro de una mina la música pierde agudos y gana eco según bajas. Al llegar a la tercera capa entra la pieza
--     de cueva, afinada en el tono de esa zona, y desde ahí se turna con la de la zona hasta que vuelves arriba.
--   * Entre zonas la vieja se va antes de que entre la nueva: dos tonos a la vez suenan mal. En el borde no cambia
--     de golpe (margen y espera), y cada sitio recuerda por dónde iba.
--   * Si faltan las piezas propias (servidor sin subirlas) suenan las listas de siempre de Assets.Music y, con la
--     Navidad encendida (atributo NavidadActiva), los villancicos de Assets.MusicNavidad. Se instalan aparte de los
--     golpes, así que tienen su propio testigo (Sonidos.TESTIGO_MUSICA): sin él se descartan todas a la vez, antes
--     de empezar. Y cada pista se comprueba al pedirla: si falta solo una, la siguiente entra en un segundo.
--   * Debajo suena muy bajo el ambiente de la zona (Sonidos.AMBIENTE; sin él, Assets.Ambience): viento, olas, lava...
--   * Prioridad: escena (menú principal, setScene) > jefe > sala (hangar, setRoom) > zona > región (el Bosque,
--     Assets.MusicRegions) > plaza. La del hangar entra y sale con su panel (avisos hangar_abrir y hangar_cerrar);
--     si su archivo falta, sigue la que sonaba.
--   * Parcela recién abierta (MusicController.welcome): tras el motivo entra suave su música un rato, aunque aún no
--     hayas llegado. Si llegas mientras suena, sigue sin cortarse; si no, vuelve la del sitio. Con el hangar abierto
--     espera a que se cierre.
--   * Respeta los ajustes: con la música (o todo) en 0 las pistas se pausan en vez de sonar a volumen cero,
--     y al volver el volumen siguen por donde iban. Lo mismo con el ambiente y los efectos.
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Fields = require(Shared.Config.Fields)
local Firmas = require(Shared.Firmas)
local Sonidos = require(Shared.Config.Sonidos)
local Zonas = require(Shared.Zonas)
local SoundController = require(script.Parent.SoundController)

local MusicController = {}
local player = Players.LocalPlayer
local random = Random.new()
local HALF, MARGIN = 70, 18 -- igual que ZoneController; el margen evita cambios al pisar el borde
local ABAJO = math.max(Zonas.FONDO or 0, 90) -- la sexta capa de una mina está 60 studs por debajo de la puerta
local FADE, BOSS_FADE, LEAVE_WAIT = 2.5, 1, 5
local SCENE_FADE = 1.5 -- la música del menú entra algo más rápido que un cambio de zona
local SALE, HUECO = 1.7, 1.1 -- s que tarda en irse la de una zona y s hasta que empieza la de la siguiente
local SUBE, BAJA = 1.8, 4.5 -- s de fundido al ponerte a picar y al dejarlo
local PICANDO, PASEANDO = 0.6, 0.12 -- de SoundController.actividad (0 a 1): por encima, viva; por debajo, calma
local PASO = 12 -- studs que baja cada capa de una mina (el servidor lo dice en el atributo Cueva de la parcela)
local HONDA, FUERA = 3, 1 -- capa en la que entra la pieza de cueva y capa en la que vuelve la de la zona
local ENTRA_CUEVA = 30 -- s sin repetir el golpe con eco de la entrada
local ANDANDO = 60 -- studs entre dos miradas: más es un viaje, no una entrada a pie
local ESPERA, TARDA = 1.5, 12 -- s que se espera al testigo antes de empezar y s que se le dan a una pista si nadie dice que falta
local RESTO = 45 -- si a una pieza le quedaban menos segundos cuando te fuiste, al volver empieza de nuevo

type Pista = { calma: any, viva: any?, volumen: { number }, velocidad: number?, dura: number? } -- dura: solo en las nuestras

local context: string? = nil
local place: { [string]: { index: number, time: number } } = {} -- por dónde iba cada contexto
local silenceUntil = 0
local zone: number? = nil
local insideAt = 0 -- última vez que estabas dentro de la zona actual
local bossField: number? = nil
local scene: string? = nil -- "menu" mientras está el menú principal
local room: string? = nil -- "hangar" mientras estás en una sala con música propia
local WELCOME_WAIT, WELCOME_TIME = 1.5, 30 -- s que se deja al motivo de la parcela y s que suena su música sin estar en ella
local WELCOME_REST = 8 -- s que le tienen que quedar para volver a ella al cerrar el hangar
local welcome: { theme: string, from: number, zone: number? }? = nil
local capa = 0 -- capa de la mina en la que estás (1 a 6), o 0 fuera
local honda = false -- ¿suena la música de cueva?
local entradaAt = -math.huge
local antes: Vector3? = nil -- dónde estabas la última vez que se miró la capa
local perdidas: { [any]: boolean } = {} -- archivos que no han cargado: no se vuelven a pedir

------------------------------------------------------------------ DÓNDE ESTÁS
local function rootPosition(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

local function insideZone(id: number, position: Vector3, extra: number): boolean
	if Zonas.inArea(Fields[id], position) then
		return true -- zona con mapa propio
	end
	local offset = position - Fields[id].center
	if extra == 0 and (if Fields[id].entry == "W" then -offset.X else offset.X) > Zonas.PUERTA then
		return false -- delante de la puerta, por fuera: todavía no se ha entrado
	end
	return math.abs(offset.X) < HALF + extra and math.abs(offset.Z) < HALF + extra and offset.Y < 60 and offset.Y > -ABAJO
end

local function currentZone(): number?
	local position = rootPosition()
	if not position then
		return zone
	end
	if zone and insideZone(zone, position, MARGIN) then
		insideAt = os.clock()
		return zone
	end
	for id in Fields do
		if insideZone(id, position, 0) then
			insideAt = os.clock()
			return id
		end
	end
	return if zone and os.clock() - insideAt < LEAVE_WAIT then zone else nil
end

-- Región en la que estás (fuera de las zonas): la caja de Assets.MusicRegions que te contiene.
local function currentRegion(): string?
	local position = rootPosition()
	for _, region in if position then Assets.MusicRegions or {} else {} do
		local offset = position - region.center
		if math.abs(offset.X) < region.half and math.abs(offset.Z) < region.half and math.abs(offset.Y) < (region.height or 400) then
			return region.context
		end
	end
	return nil
end

-- Studs que baja cada capa si esa parcela es una cueva, o nil. Lo dicen el servidor (atributo Cueva de la parcela) y
-- las cajas CuevaZona del mapa (Parcela): basta con uno de los dos.
local cuevas: { [number]: boolean } = {}
local function conCueva(caja: Instance)
	cuevas[tonumber(caja:GetAttribute("Parcela")) or 0] = true
end
local function pasoDe(id: number): number?
	local map = workspace:FindFirstChild("Map")
	local model = map and map:FindFirstChild(Fields[id].name)
	local paso = model and tonumber(model:GetAttribute("Cueva"))
	return if paso and paso > 0 then paso elseif cuevas[id] then PASO else nil
end

-- Capa de la mina: 1 a ras de la puerta y una más por cada suelo. Al cambiar, la música se oye más o menos dentro.
local eco, tapa
local function ponerCapa(nueva: number, aPie: boolean)
	if nueva >= HONDA then
		honda = true
	elseif nueva <= FUERA then
		honda = false
	end
	if nueva == capa then
		return
	end
	if capa == 0 and aPie and scene == nil and os.clock() - entradaAt > ENTRA_CUEVA then
		entradaAt = os.clock()
		SoundController.play("mine_enter")
	end
	capa = nueva
	local hondo = if capa == 0 then 0 else 0.12 + 0.88 * (capa - 1) / 5
	local suave = TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	TweenService:Create(tapa, suave, { HighGain = -11 * hondo, MidGain = -1.5 * hondo, LowGain = 1.5 * hondo }):Play()
	TweenService:Create(eco, suave, { WetLevel = if capa == 0 then -80 else -24 + 13 * hondo }):Play()
end
local function mirarCapa(id: number?)
	local position = rootPosition()
	if not position then
		return
	end
	local aPie = antes ~= nil and (position - antes).Magnitude < ANDANDO
	antes = position
	local paso = id and insideZone(id, position, 0) and pasoDe(id)
	if not id or not paso then
		ponerCapa(0, aPie)
	else
		-- De pie, el centro del cuerpo queda unos 3 studs sobre el suelo: con 5 de margen, saltar no cambia de capa.
		ponerCapa(math.clamp(math.floor((Fields[id].center.Y + 5 - position.Y) / paso + 0.5) + 1, 1, 6), aPie)
	end
end

------------------------------------------------------------------ PLATOS
-- Cuatro Sounds que se turnan: la mezcla que suena, la otra ya preparada y las que se están yendo.
local platos: { any } = {}
local beds, bedOn, bedName = {}, 1, nil

local function fade(deck, volume: number, seconds: number)
	deck.fade = (deck.fade or 0) + 1
	deck.meta = volume
	TweenService:Create(deck.sound, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Volume = volume }):Play()
	return deck.fade
end

local function stopDeck(deck, seconds: number)
	local id = fade(deck, 0, seconds)
	task.delay(seconds + 0.05, function()
		if deck.fade == id then
			deck.sound:Stop()
		end
	end)
end

local function idOf(id: any): string
	return if type(id) == "string" then id else "rbxassetid://" .. id
end

-- ¿Está ese archivo? Se pregunta una vez, en segundo plano, igual que AudioTaller. El aviso de PreloadAsync no sirve:
-- da por buenos sonidos que no se han podido bajar.
local miradas: { [any]: string } = {} -- "pedida" o, cuando ya hay respuesta, "sabida"
local function comprueba(id: any)
	if miradas[id] then
		return
	end
	miradas[id] = "pedida"
	local prueba = Instance.new("Sound")
	prueba.SoundId = idOf(id)
	prueba.Volume = 0
	prueba.Parent = SoundService
	local ok = pcall(function()
		ContentProvider:PreloadAsync({ prueba })
	end)
	if ok and not prueba.IsLoaded and ContentProvider:GetAssetFetchStatus(prueba.SoundId) ~= Enum.AssetFetchStatus.Success then
		perdidas[id] = true
	end
	miradas[id] = "sabida"
	prueba:Destroy()
end

-- Pausa o reanuda un plato según el ajuste del jugador (la pista se guarda donde iba).
local function setPaused(deck, paused: boolean)
	if deck.paused == paused then
		return
	end
	deck.paused = paused
	if paused then
		if deck.sound.IsPlaying then
			deck.wasPlaying = true
			deck.sound:Pause()
		end
	elseif deck.wasPlaying then
		deck.wasPlaying = false
		if deck.sound.Volume > 0.01 then
			deck.sound:Resume()
			deck.startedAt = os.clock() -- da margen para que la pista vuelva a sonar antes de darla por fallida
		else
			deck.sound:Stop() -- era un plato que ya se estaba apagando
		end
	end
end

------------------------------------------------------------------ QUÉ SUENA EN CADA SITIO
local function festive(): boolean
	return ReplicatedStorage:GetAttribute("NavidadActiva") == true
end

local function propias(name: string): { Pista }
	local list = {}
	for _, def in (festive() and Sonidos.MUSICA_NAVIDAD[name]) or Sonidos.MUSICA[name] or {} do
		local calma, viva = Sonidos.ruta(def.calma), def.viva and Sonidos.ruta(def.viva)
		if calma and not perdidas[calma] then
			table.insert(list, { calma = calma, viva = if viva and not perdidas[viva] then viva else nil, volumen = def.volumen, dura = Sonidos.segundos(def.calma) })
		end
	end
	return list
end

-- «cueva 3» es la cueva de la zona 3: suena primero la de cueva, en el tono de la zona, y después la de la zona.
local function cuevaDe(name: string): number?
	return tonumber(string.match(name, "^cueva (%d+)$"))
end
local function base(name: string): string
	return if cuevaDe(name) then "cueva" else name
end

local preview = require(Shared.AudioTaller)
local function listOf(name: string): { Pista }
	local id = cuevaDe(name)
	if id then
		local both, tono = listOf("cueva"), Firmas.keyOf(Fields[id].rocks[1].id)
		for _, pista in both do
			if pista.dura then -- está escrita en do; seis semitonos se bajan en vez de subirse, que en una cueva va mejor
				pista.velocidad = 2 ^ ((if tono > 4 then tono - 12 else tono) / 12)
			end
		end
		for _, pista in listOf(Fields[id].theme) do
			table.insert(both, pista)
		end
		return both
	end
	local list = propias(name)
	if #list > 0 then
		return list
	end
	-- Sin las nuestras: en Studio, las grabaciones locales que haya (las de la biblioteca no se descargan ahí).
	local winter = festive() and (name == "hub" or name == "plaza")
	local sample = if winter then preview[19] or preview[1] else preview[1]
	if sample and not perdidas[sample] then
		return { { calma = sample, volumen = { if sample == preview[19] then 0.26 else 0.29 } } }
	end
	for _, track in (festive() and Assets.MusicNavidad[name]) or Assets.Music[name] or {} do
		if not perdidas[track[1]] then
			table.insert(list, { calma = track[1], volumen = { track[2] } })
		end
	end
	return list
end
local function existe(name: string): boolean
	return Assets.Music[base(name)] ~= nil or Sonidos.MUSICA[base(name)] ~= nil
end

-- Una sala solo cambia la música si tiene la suya y ya ha cargado. Mientras llega, o si falta, sigue la que sonaba: no
-- se corta la de la zona para poner la de reserva.
local function salaLista(name: string): boolean
	local pista = propias(name)[1]
	if not pista then
		return Assets.Music[name] ~= nil
	end
	task.spawn(comprueba, pista.calma)
	return miradas[pista.calma] == "sabida" and not perdidas[pista.calma]
end

------------------------------------------------------------------ LA PIEZA QUE SUENA
local pieza: any = nil -- { contexto, pista, lado = "calma" | "viva", deck, otro = plato con la otra mezcla }

local function libre(): any
	local mejor
	for _, deck in platos do
		if not pieza or (deck ~= pieza.deck and deck ~= pieza.otro) then
			if not deck.sound.IsPlaying then
				return deck
			elseif not mejor or deck.sound.Volume < mejor.sound.Volume then
				mejor = deck -- todas ocupadas: la que menos se oiga
			end
		end
	end
	return mejor
end

local function carga(deck, id: any, speed: number)
	deck.fade = (deck.fade or 0) + 1 -- que no la pare un fundido viejo
	deck.sound:Stop()
	deck.sound.Volume = 0 -- antes del fundido: el tween parte de aquí y no hay chasquido
	deck.track, deck.speed = id, speed -- la velocidad se guarda aparte: el Sound la redondea y ya no sería igual
	deck.sound.SoundId = idOf(id)
	deck.sound.PlaybackSpeed = speed
	deck.sound.Looped = false
end

local function volumenDe(pista: Pista, lado: string): number
	return if lado == "viva" then pista.volumen[2] or pista.volumen[1] else pista.volumen[1]
end

local function start(name: string, seconds: number)
	local list = listOf(name)
	if #list == 0 then
		pieza = nil
		return
	end
	local saved = place[name] or { index = 1, time = 0 }
	saved.index = (saved.index - 1) % #list + 1
	place[name] = saved
	local pista = list[saved.index]
	local speed = pista.velocidad or 1
	if pista.dura and saved.time > pista.dura - RESTO then
		saved.time = 0
	end
	local viva = pista.viva ~= nil and SoundController.actividad ~= nil and SoundController.actividad() >= PICANDO
	local lado = if viva then "viva" else "calma"
	local id = if viva then pista.viva else pista.calma
	pieza = nil
	local deck
	for _, other in platos do
		if other.track == id and other.sound.IsPlaying and other.speed == speed then
			deck = other -- aún se estaba apagando: vuelve a subir sin reiniciarse
		end
	end
	if not deck then
		task.spawn(comprueba, id)
		deck = libre()
		carga(deck, id, speed)
		deck.sound:Play()
		deck.sound.TimePosition = saved.time
	end
	deck.startedAt = os.clock()
	fade(deck, volumenDe(pista, lado), seconds)
	pieza = { contexto = name, pista = pista, lado = lado, deck = deck }
	if pista.viva then -- la otra mezcla se va cargando, para que el cambio sea inmediato
		local otro = libre()
		task.spawn(comprueba, if viva then pista.calma else pista.viva)
		carga(otro, if viva then pista.calma else pista.viva, speed)
		pieza.otro = otro
	end
end

local function guardar()
	if pieza and place[pieza.contexto] and pieza.deck.sound.IsPlaying then
		place[pieza.contexto].time = pieza.deck.sound.TimePosition
	end
end

local function para(seconds: number)
	if not pieza then
		return
	end
	stopDeck(pieza.deck, seconds)
	if pieza.otro and pieza.otro.sound.IsPlaying then
		stopDeck(pieza.otro, seconds)
	end
	pieza = nil
end

-- Pasa de una mezcla a la otra por el mismo segundo: mismos acordes, así que el cruce no se nota.
local function mezcla(lado: string)
	local ahora, otro = pieza.deck, pieza.otro
	if pieza.lado == lado or not otro or not otro.sound.IsLoaded then
		return
	end
	local seconds = if lado == "viva" then SUBE else BAJA
	if not otro.sound.IsPlaying then
		otro.sound:Play()
	end
	otro.sound.TimePosition = ahora.sound.TimePosition
	otro.startedAt = os.clock()
	fade(otro, volumenDe(pieza.pista, lado), seconds)
	stopDeck(ahora, seconds)
	pieza.deck, pieza.otro, pieza.lado = otro, ahora, lado
end

------------------------------------------------------------------ AMBIENTE
-- Dos bucles que se cruzan, igual que la música.
local function ambience(name: string?)
	local own = name and Sonidos.AMBIENTE[name]
	local ruta = own and Sonidos.ruta(own[1])
	local def = if ruta and not perdidas[ruta] then { ruta, own[2], own[3] } else name and Assets.Ambience[name]
	local key = def and name or nil
	if key == bedName then
		return
	end
	bedName = key
	local before = beds[bedOn]
	if def and before.track == def[1] and before.sound.IsPlaying then -- el mismo bucle en los dos sitios: no se corta
		TweenService:Create(before.sound, TweenInfo.new(2.5), { PlaybackSpeed = def[3] or 1 }):Play()
		fade(before, def[2], 2.5)
		return
	end
	stopDeck(before, 2.5)
	if def then
		bedOn = 3 - bedOn
		local deck = beds[bedOn]
		carga(deck, def[1], def[3] or 1)
		deck.sound.Looped = true
		deck.sound:Play()
		fade(deck, def[2], 2.5)
	end
end

------------------------------------------------------------------ CADA 0,4 S
local function descanso(context: string): number
	local name = base(context)
	local rango = if #propias(name) > 0 then Sonidos.DESCANSO[name] or Sonidos.DESCANSO.zona else nil
	return if rango then random:NextNumber(rango[1], rango[2]) else Assets.MUSIC_SILENCE
end

local entra = 0 -- cuándo empieza la de la zona nueva, mientras se va la vieja
local function step()
	local musicOn, ambienceOn = SoundController.audible("music"), SoundController.audible("sfx")
	for _, deck in platos do
		setPaused(deck, not musicOn)
	end
	for _, deck in beds do
		setPaused(deck, not ambienceOn)
	end
	zone = currentZone()
	mirarCapa(zone)
	local enSala = room ~= nil and salaLista(room)
	local wanted = if bossField and bossField == zone then "boss"
		elseif enSala then room :: string
		elseif zone and honda then "cueva " .. zone
		elseif zone then Fields[zone].theme
		else currentRegion() or "hub"
	if not existe(wanted) then
		wanted = "hub"
	end
	local isScene = scene ~= nil and existe(scene)
	if isScene then
		wanted = scene :: string
	end
	local isBoss = wanted == "boss"
	ambience(if isBoss or isScene then nil elseif wanted ~= room and capa >= 2 and (Sonidos.AMBIENTE.cueva or Assets.Ambience.cueva) then "cueva" else wanted)
	if welcome and os.clock() >= welcome.from then
		local elsewhere = zone ~= nil and zone ~= welcome.zone -- has entrado en una parcela: manda la suya
		if isBoss or isScene or elsewhere or os.clock() > welcome.from + WELCOME_TIME then
			welcome = nil
		elseif not enSala then -- con el hangar abierto manda el hangar; si se cierra a tiempo, sigue la bienvenida
			wanted = welcome.theme
		elseif os.clock() > welcome.from + WELCOME_TIME - WELCOME_REST then
			welcome = nil
		end
	end
	if not musicOn then
		return -- con la música en 0 no se cambia de pista: al subirla sigue por donde iba
	end
	local now = os.clock()
	if wanted ~= context then
		local rapido = isBoss or context == "boss" or isScene or context == "menu"
		local seconds = if isBoss or context == "boss" then BOSS_FADE elseif isScene then SCENE_FADE else FADE
		guardar()
		local first = context == nil or pieza == nil
		local abajo = cuevaDe(wanted) ~= nil
		if abajo and place[wanted] and place[wanted].index ~= 1 then
			place[wanted] = nil -- al bajar entra siempre la de cueva
		end
		-- ¿La pista que suena es también la del sitio nuevo? Entonces sigue como está.
		if pieza then
			for i, pista in listOf(wanted) do
				if pista.calma == pieza.pista.calma and pista.velocidad == pieza.pista.velocidad and (i == 1 or not abajo) then
					place[wanted] = { index = i, time = pieza.deck.sound.TimePosition }
					pieza.contexto, pieza.pista = wanted, pista
					context, silenceUntil, entra = wanted, 0, 0
					fade(pieza.deck, volumenDe(pista, pieza.lado), seconds)
					return
				end
			end
		end
		context, silenceUntil = wanted, 0
		para(if rapido then seconds else SALE)
		entra = if first or rapido then 0 else now + HUECO
		if entra == 0 then
			start(wanted, seconds)
		end
		return
	end
	if entra > 0 then
		if now >= entra then
			entra = 0
			start(wanted, FADE)
		end
		return
	end
	if silenceUntil > 0 then
		if now >= silenceUntil then
			silenceUntil = 0
			start(wanted, FADE)
		end
		return
	end
	if not pieza then
		return
	end
	local actividad = if SoundController.actividad then SoundController.actividad() else 0
	if actividad >= PICANDO then
		mezcla("viva")
	elseif actividad <= PASEANDO then
		mezcla("calma")
	end
	-- Fin de pista: se funde antes de acabar y, tras el descanso, entra la siguiente de la lista.
	local deck = pieza.deck
	local sound = deck.sound
	local ending = sound.IsLoaded and sound.TimeLength > 0 and sound.TimePosition >= sound.TimeLength - 0.8
	local acabada = sound.IsLoaded and not sound.IsPlaying and not deck.paused
	if not sound.IsLoaded and (perdidas[deck.track] or now - deck.startedAt > TARDA) then -- no está: entra ya la siguiente de la lista
		perdidas[deck.track] = true
		place[wanted].time = 0
		para(0.7)
		start(wanted, 1)
	elseif ending or acabada then
		place[wanted] = { index = place[wanted].index + 1, time = 0 }
		para(0.7)
		silenceUntil = now + (if isBoss then 0 else descanso(wanted))
	end
end

-- Escena que manda sobre todo lo demás (el menú principal pone "menu"; nil la quita y vuelve la
-- música del sitio con el fundido normal). Se puede llamar antes de start.
function MusicController.setScene(name: string?)
	scene = name
end

-- Sala con música propia dentro del mundo ("hangar"); nil al salir.
function MusicController.setRoom(name: string?)
	room = name
end

-- Parcela recién abierta: deja sonar su motivo y luego entra su música (tema de Config/Fields).
function MusicController.welcome(theme: string)
	if existe(theme) then
		welcome = { theme = theme, from = os.clock() + WELCOME_WAIT, zone = zone }
	end
end

-- Tema de la zona en la que estás («hub» en la plaza) y capa de la mina, 0 fuera. Lo usa SonidoMundo.
function MusicController.lugar(): (string, number)
	return if zone then Fields[zone].theme else currentRegion() or "hub", capa
end

function MusicController.scene(): string?
	return scene
end

-- ¿Dentro de una mina? y en qué capa (para pruebas).
function MusicController.mine(): (boolean, number?)
	return capa > 0, if capa > 0 then capa else nil
end

-- Contexto que suena («cueva» en las capas hondas de cualquier zona), su Sound y su mezcla (para pruebas).
function MusicController.current(): (string?, Sound?, string?)
	return context and base(context), pieza and pieza.deck.sound, pieza and pieza.lado
end

function MusicController.start()
	local output = SoundController.musicOutput
	tapa = Instance.new("EqualizerSoundEffect")
	tapa.Name = "Hondura"
	tapa.LowGain, tapa.MidGain, tapa.HighGain = 0, 0, 0
	tapa.Parent = output
	eco = Instance.new("ReverbSoundEffect")
	eco.Name = "EcoHondura"
	eco.DryLevel, eco.WetLevel, eco.DecayTime, eco.Density, eco.Diffusion = 0, -80, 2.6, 1, 1
	eco.Parent = output
	for i = 1, 4 do
		local sound = Instance.new("Sound")
		sound.Name = "Musica" .. i
		sound.Volume = 0
		sound.SoundGroup = output
		sound.Parent = output
		platos[i] = { sound = sound, startedAt = 0 }
	end
	for i = 1, 2 do
		local bed = Instance.new("Sound")
		bed.Name = "Ambiente" .. i
		bed.Looped = true
		bed.Volume = 0
		bed.SoundGroup = SoundController.ambienceOutput
		bed.Parent = SoundController.ambienceOutput
		beds[i] = { sound = bed, startedAt = 0 }
	end
	CollectionService:GetInstanceAddedSignal("CuevaZona"):Connect(conCueva)
	for _, caja in CollectionService:GetTagged("CuevaZona") do
		conCueva(caja)
	end
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("CombatRemotes", 60)
		local boss = folder and folder:WaitForChild("Boss", 60)
		if boss then
			boss.OnClientEvent:Connect(function(what, fieldId)
				if what == "start" or what == "phase" then
					bossField = fieldId
				elseif what == "end" and bossField == fieldId then
					bossField = nil
				end
			end)
		end
	end)
	local mecha = Shared:FindFirstChild("Mecha")
	local avisos = mecha and mecha:FindFirstChild("MecaEventos")
	if avisos then -- el panel del hangar avisa siempre que se ve o deja de verse, lo cierre quien lo cierre
		local MecaEventos = require(avisos)
		MecaEventos.conectar("hangar_abrir", function()
			MusicController.setRoom("hangar")
		end)
		MecaEventos.conectar("hangar_cerrar", function()
			MusicController.setRoom(nil)
		end)
	end
	local faltan = 0
	local function miraTestigos(tarde: boolean)
		for prefijo, testigo in { mus_ = Sonidos.TESTIGO_MUSICA, amb_ = Sonidos.TESTIGO_AMBIENTE } do
			faltan += 1
			task.spawn(function()
				local ruta = Sonidos.ruta(testigo)
				if ruta then
					comprueba(ruta)
					if perdidas[ruta] then
						Sonidos.quitar(prefijo)
					end
				end
				faltan -= 1
				if tarde and faltan == 0 then -- ya sonaba la de reserva: la propia entra como al cambiar de zona
					context, bedName = if context then "" else nil, nil
				end
			end)
		end
	end
	miraTestigos(false)
	Sonidos.alLlegar(function(tarde: boolean)
		if tarde then
			miraTestigos(true)
		end
	end)
	task.spawn(function()
		local desde = os.clock()
		while faltan > 0 and os.clock() - desde < ESPERA do
			task.wait()
		end
		while true do
			step()
			task.wait(0.4)
		end
	end)
end

return MusicController
