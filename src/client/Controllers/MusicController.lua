-- Música por zona, solo en tu pantalla (bóveda: "Music and Adaptive Audio").
--   * Dos platos con fundido cruzado; la música entra suave al empezar.
--   * Cada zona tiene su lista (Assets.Music) y recuerda por dónde iba al volver.
--   * Entre pistas hay un descanso en silencio para que no canse.
--   * Un jefe en tu zona manda sobre la zona. En el borde no cambia de golpe (margen y espera).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Fields = require(Shared.Config.Fields)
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
local insideAt = 0 -- última vez que estabas dentro de la zona actual
local bossField: number? = nil

local function insideZone(id: number, position: Vector3, extra: number): boolean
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

local function start(name: string, seconds: number)
	local list = Assets.Music[name]
	local saved = place[name] or { index = math.random(#list), time = 0 }
	place[name] = saved
	local track = list[saved.index]
	active = 3 - active
	local deck = decks[active]
	local sound = deck.sound
	sound:Stop()
	sound.SoundId = "rbxassetid://" .. track[1]
	sound:Play()
	sound.TimePosition = saved.time
	deck.startedAt = os.clock()
	fade(deck, track[2], seconds)
	sound.Volume = 0
end

local function step()
	zone = currentZone()
	local wanted = if bossField and bossField == zone then "boss" elseif zone then Fields[zone].theme else "hub"
	if not Assets.Music[wanted] then
		wanted = "hub"
	end
	local deck = decks[active]
	if wanted ~= context then
		local seconds = if wanted == "boss" or context == "boss" then BOSS_FADE else FADE
		if context then
			if silenceUntil == 0 and deck.sound.IsPlaying then
				place[context].time = deck.sound.TimePosition
			end
			stopDeck(deck, seconds)
		end
		context = wanted
		silenceUntil = 0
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
	local ending = sound.IsLoaded and sound.TimeLength > 0 and sound.TimePosition >= sound.TimeLength - FADE
	local failed = os.clock() - deck.startedAt > 12 and not (sound.IsLoaded and sound.IsPlaying) -- retirada o no carga
	if ending or failed then
		place[wanted] = { index = place[wanted].index % #Assets.Music[wanted] + 1, time = 0 }
		stopDeck(deck, FADE)
		silenceUntil = os.clock() + FADE + (if wanted == "boss" then 0 else Assets.MUSIC_SILENCE)
	end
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
