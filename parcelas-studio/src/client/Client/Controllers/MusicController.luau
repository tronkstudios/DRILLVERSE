-- Música por zona, solo en tu pantalla (bóveda: "Music and Adaptive Audio").
--   * Dos platos con fundido cruzado; la música entra suave al empezar.
--   * Cada zona tiene su lista (Assets.Music) y recuerda por dónde iba al volver.
--   * Entre pistas hay un descanso en silencio para que no canse.
--   * Con la Navidad encendida (atributo NavidadActiva) suenan los villancicos de
--     Assets.MusicNavidad; al apagarla vuelve la música normal por donde iba.
--   * Debajo suena muy bajo el ambiente de la zona (Assets.Ambience): pájaros, olas, lava...
--   * Un jefe en tu zona manda sobre la zona. En el borde no cambia de golpe (margen y espera).
--   * Dentro de la mina grande de una zona suena la de cueva (Assets.Music.cueva) con goteo; al entrar,
--     un golpe con eco, y al bajar de planta una nota cada vez más grave.
--   * Prioridad: escena (menú principal, MusicController.setScene) > jefe > mina > zona > región (el
--     Bosque, Assets.MusicRegions) > plaza. La región es el fondo: al salir de una mina o zona vuelve
--     la del bosque, no la de la plaza.
--   * Parcela recién abierta (MusicController.welcome): tras el motivo entra suave su música un rato, aunque aún no
--     hayas llegado. Si llegas mientras suena, sigue sin cortarse; si no, vuelve la del sitio.
--   * Una pista que ya suena no se corta ni se duplica: si la comparte el sitio nuevo sigue por donde va, y si
--     vuelves mientras se apagaba, sube otra vez desde ahí.
--   * Respeta los ajustes: con la música (o todo) en 0 las pistas se pausan en vez de sonar a volumen cero,
--     y al volver el volumen siguen por donde iban. Lo mismo con el ambiente y los efectos.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Fields = require(Shared.Config.Fields)
local Zonas = require(Shared.Zonas)
local SoundController = require(script.Parent.SoundController)

local MusicController = {}
local player = Players.LocalPlayer
local HALF, MARGIN = 70, 18 -- igual que ZoneController; el margen evita cambios al pisar el borde
local FADE, BOSS_FADE, LEAVE_WAIT = 2.5, 1, 5

local decks, active = {}, 1
local context: string? = nil
local place: { [string]: { index: number, time: number } } = {} -- por dónde iba cada contexto
local silenceUntil = 0
local zone: number? = nil
local ambience
local insideAt = 0 -- última vez que estabas dentro de la zona actual
local bossField: number? = nil
local scene: string? = nil -- "menu" mientras está el menú principal
-- Mina grande (Zonas.inMine): música de cueva dentro, un golpe con eco al entrar y una nota más
-- grave al bajar cada planta. Para salir hace falta estar fuera un momento (la boca no parpadea).
local MINE_LEAVE_WAIT = 1.5
local inMine, mineOutAt, planta = false, 0, nil
local WELCOME_WAIT, WELCOME_TIME = 1.5, 30 -- s que se deja al motivo de la parcela y s que suena su música sin estar en ella
local welcome: { theme: string, from: number, zone: number? }? = nil
local SCENE_FADE = 1.5 -- la música del menú entra algo más rápido que un cambio de zona

local function insideZone(id: number, position: Vector3, extra: number): boolean
	if Zonas.inArea(Fields[id], position) then
		return true -- las zonas de la región 1 son mapas enteros
	end
	local offset = position - Fields[id].center
	return math.abs(offset.X) < HALF + extra and math.abs(offset.Z) < HALF + extra and math.abs(offset.Y) < 60
end

local function currentZone(): number?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return zone
	end
	if zone and insideZone(zone, root.Position, MARGIN) then
		insideAt = os.clock()
		return zone
	end
	for id in Fields do
		if insideZone(id, root.Position, 0) then
			insideAt = os.clock()
			return id
		end
	end
	return if zone and os.clock() - insideAt < LEAVE_WAIT then zone else nil
end

-- Región en la que estás (fuera de las zonas): la caja de Assets.MusicRegions que te contiene.
local function currentRegion(): string?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	for _, region in Assets.MusicRegions or {} do
		local offset = root.Position - region.center
		if math.abs(offset.X) < region.half and math.abs(offset.Z) < region.half and math.abs(offset.Y) < (region.height or 400) then
			return region.context
		end
	end
	return nil
end

-- ¿Estás dentro de la mina de tu zona? Solo en las zonas con mapa propio y por debajo de la boca (encima
-- de la montaña no cuenta). Devuelve también la planta.
local function mineState(id: number?): (boolean, number?)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local field = id and Fields[id]
	if not root or not field or not field.area or not Zonas.inMine or not Zonas.inArea then
		return false, nil
	end
	local position = root.Position
	local inside = position.Y < field.area.center.Y + 16 and Zonas.inArea(field, position) and Zonas.inMine(id, position)
	return inside, if inside and Zonas.planta then Zonas.planta(id, position) else nil
end

local function updateMine(id: number?): boolean
	local inside, floor = mineState(id)
	if inside then
		if not inMine then
			SoundController.play("mine_enter")
		elseif floor and planta and floor > planta then
			SoundController.play("planta_down", nil, 1 - (floor - 1) * 0.12)
		end
		inMine, mineOutAt, planta = true, 0, floor or planta
	elseif inMine then
		if mineOutAt == 0 then
			mineOutAt = os.clock()
		elseif os.clock() - mineOutAt > MINE_LEAVE_WAIT then
			inMine, planta = false, nil
		end
	end
	return inMine
end

local function fade(deck, volume: number, seconds: number)
	deck.fade = (deck.fade or 0) + 1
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

-- "navidad/plaza" y "plaza" son contextos distintos: cada uno recuerda su pista.
local function festive(): boolean
	return ReplicatedStorage:GetAttribute("NavidadActiva") == true
end

local preview = require(Shared.AudioTaller)
local localTrack = if preview[1] then { { preview[1], 0.29 } } else nil
local winterTrack = if preview[19] then { { preview[19], 0.26 } } else nil
local function listOf(name: string)
	if winterTrack and (name == "navidad/hub" or name == "navidad/plaza") then return winterTrack end
	if localTrack then return localTrack end
	return Assets.MusicNavidad[name:match("^navidad/(.+)$") or ""] or Assets.Music[name]
end

local function start(name: string, seconds: number)
	local list = listOf(name)
	local saved = place[name] or { index = 1, time = 0 }
	place[name] = saved
	local track = list[saved.index]
	active = 3 - active
	local deck = decks[active]
	local sound = deck.sound
	if deck.track == track[1] and sound.IsPlaying then -- aún se estaba apagando: vuelve a subir sin reiniciarse
		fade(deck, track[2], seconds)
		return
	end
	deck.track = track[1]
	sound:Stop()
	sound.Volume = 0 -- antes del fundido: el tween parte de aquí y no hay chasquido
	sound.SoundId = if type(track[1]) == "string" then track[1] else "rbxassetid://" .. track[1]
	sound:Play()
	sound.TimePosition = saved.time
	deck.startedAt = os.clock()
	fade(deck, track[2], seconds)
end

-- Ambiente de fondo: dos bucles que se cruzan, igual que la música.
local beds, bedOn, bedName = {}, 1, nil
function ambience(name: string?)
	local def = name and Assets.Ambience[name]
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
		deck.track = def[1]
		deck.sound:Stop()
		deck.sound.SoundId = "rbxassetid://" .. def[1]
		deck.sound.PlaybackSpeed = def[3] or 1
		deck.sound.Volume = 0
		deck.sound:Play()
		fade(deck, def[2], 2.5)
	end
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

local function step()
	local musicOn, ambienceOn = SoundController.audible("music"), SoundController.audible("sfx")
	for i = 1, 2 do
		setPaused(decks[i], not musicOn)
		setPaused(beds[i], not ambienceOn)
	end
	zone = currentZone()
	local mine = updateMine(zone)
	local wanted = if bossField and bossField == zone then "boss"
		elseif zone and mine and Assets.Music.cueva then "cueva"
		elseif zone then Fields[zone].theme
		else currentRegion() or "hub"
	if not Assets.Music[wanted] then
		wanted = "hub"
	end
	local isScene = scene ~= nil and Assets.Music[scene] ~= nil
	if isScene then
		wanted = scene :: string
	end
	local isBoss = wanted == "boss"
	ambience(if isBoss or isScene then nil else wanted)
	if welcome and os.clock() >= welcome.from then
		local elsewhere = zone ~= nil and zone ~= welcome.zone -- has entrado en una parcela: manda la suya
		if isBoss or isScene or elsewhere or os.clock() > welcome.from + WELCOME_TIME then
			welcome = nil
		else
			wanted = welcome.theme
		end
	end
	if not musicOn then
		return -- con la música en 0 no se cambia de pista: al subirla sigue por donde iba
	end
	if festive() and (Assets.MusicNavidad[wanted] or (winterTrack and (wanted == "hub" or wanted == "plaza"))) then
		wanted = "navidad/" .. wanted
	end
	local deck = decks[active]
	if wanted ~= context then
		local previous = context
		local seconds = if isBoss or (context and context:find("boss", 1, true)) then BOSS_FADE
			elseif isScene then SCENE_FADE
			else FADE
		local shared = nil -- ¿la pista que suena está también en la lista del sitio nuevo?
		if context and silenceUntil == 0 and deck.sound.IsPlaying then
			place[context].time = deck.sound.TimePosition
			for i, track in listOf(wanted) do
				if track[1] == deck.track then
					shared = i
					break
				end
			end
		end
		context = wanted
		silenceUntil = 0
		if shared then
			place[wanted] = { index = shared, time = deck.sound.TimePosition }
			fade(deck, listOf(wanted)[shared][2], seconds)
			return
		end
		if previous then
			stopDeck(deck, seconds)
		end
		start(wanted, seconds)
		return
	end
	if silenceUntil > 0 then
		if os.clock() >= silenceUntil then
			silenceUntil = 0
			start(wanted, FADE)
		end
		return
	end
	-- Fin de pista: se funde antes de acabar y, tras el descanso, entra la siguiente de la lista.
	local sound = deck.sound
	if localTrack and sound.IsLoaded then
		sound.Looped = true
		return
	end
	local ending = sound.IsLoaded and sound.TimeLength > 0 and sound.TimePosition >= sound.TimeLength - FADE
	local failed = os.clock() - deck.startedAt > 12 and not (sound.IsLoaded and sound.IsPlaying) -- retirada o no carga
	if ending or failed then
		place[wanted] = { index = place[wanted].index % #listOf(wanted) + 1, time = 0 }
		stopDeck(deck, FADE)
		silenceUntil = os.clock() + FADE + (if isBoss or isScene then 0 else Assets.MUSIC_SILENCE)
	end
end

-- Escena que manda sobre todo lo demás (el menú principal pone "menu"; nil la quita y vuelve la
-- música del sitio con el fundido normal). Se puede llamar antes de start.
function MusicController.setScene(name: string?)
	scene = name
end

-- Parcela recién abierta: deja sonar su motivo y luego entra su música (tema de Config/Fields).
function MusicController.welcome(theme: string)
	if Assets.Music[theme] then
		welcome = { theme = theme, from = os.clock() + WELCOME_WAIT, zone = zone }
	end
end

function MusicController.scene(): string?
	return scene
end

-- ¿Dentro de una mina? y en qué planta (para pruebas).
function MusicController.mine(): (boolean, number?)
	return inMine, planta
end

-- Contexto que suena y su Sound (para pruebas).
function MusicController.current(): (string?, Sound?)
	return context, decks[active] and decks[active].sound
end

function MusicController.start()
	for i = 1, 2 do
		local sound = Instance.new("Sound")
		sound.Name = "Musica" .. i
		sound.Volume = 0
		sound.SoundGroup = SoundController.musicOutput
		sound.Parent = SoundController.musicOutput
		decks[i] = { sound = sound, startedAt = 0 }
		local bed = Instance.new("Sound")
		bed.Name = "Ambiente" .. i
		bed.Looped = true
		bed.Volume = 0
		bed.SoundGroup = SoundController.ambienceOutput
		bed.Parent = SoundController.ambienceOutput
		beds[i] = { sound = bed }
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
	task.spawn(function()
		while true do
			step()
			task.wait(0.4)
		end
	end)
end

return MusicController
