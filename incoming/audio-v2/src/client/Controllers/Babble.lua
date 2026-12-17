-- Balbuceo de los NPC: mientras la caja de diálogo escribe el texto, cada pocas letras suena una sílaba
-- de la voz del personaje (no son palabras, como en muchos juegos de diálogo).
--
-- La caja de diálogo llama a:
--   Babble.char(voice, character)   en cada letra que aparece
--   Babble.stop()                   al saltar o cerrar la línea
-- Voces: "grave", "medio", "agudo", "anciano", "nina" y "robot" (si no la conoce, usa "medio").
-- Cada voz es un audio con 12 sílabas seguidas, una cada 0,25 s (assets/sounds/babble_<voz>.ogg, generado
-- por tools/make_babble.py). Los IDs se pegan en Shared/Config/Audio.lua > Babble.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Audio"))

local Babble = {}

local SLOTS, SLOT = 12, 0.25 -- iguales que en make_babble.py
local SYLLABLE = 0.2 -- lo que suena de cada hueco
local EVERY = 3 -- una sílaba cada tantas letras
local MIN_GAP = 0.06 -- segundos mínimos entre sílabas (por si el texto va muy rápido)

local random = Random.new()
local pool: { [string]: { Sound } } = {}
local counter = 0
local lastAt = 0
local lastSlot = -1
local folder: Folder? = nil

local function getFolder(): Folder
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "Babble"
		f.Parent = SoundService
		folder = f
	end
	return folder :: Folder
end

local function voiceDef(voice: string)
	return Audio.Babble[voice] or Audio.Babble.medio
end

-- Dos sonidos por voz que se turnan, para que una sílaba no corte la anterior de golpe.
local function sounds(voice: string): { Sound }?
	local def = voiceDef(voice)
	local key = Audio.Babble[voice] and voice or "medio"
	if pool[key] then
		return pool[key]
	end
	local id, regions
	if def.id and def.id ~= 0 then
		id, regions = "rbxassetid://" .. tostring(def.id), true
	elseif Audio.BabbleFallback then
		id, regions = Audio.BabbleFallback, false
	else
		return nil
	end
	local list = {}
	for i = 1, 2 do
		local s = Instance.new("Sound")
		s.Name = key .. i
		s.SoundId = id
		s.Volume = def.volume or 0.5
		s.PlaybackRegionsEnabled = regions
		s.Parent = getFolder()
		list[i] = s
	end
	pool[key] = list
	return list
end

local function isLetter(character: string): boolean
	-- Letras y números (incluidas las acentuadas, que en UTF-8 empiezan por un byte >= 0xC0).
	local byte = string.byte(character, 1)
	if not byte then
		return false
	end
	return (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte >= 0xC0
end

-- Suena una sílaba de esa voz (sin contar letras). Útil también para un «¡eh!» al abrir el diálogo.
function Babble.syllable(voice: string?)
	local list = sounds(voice or "medio")
	if not list then
		return
	end
	local def = voiceDef(voice or "medio")
	local s = list[1].IsPlaying and list[2] or list[1]
	local slot = random:NextInteger(0, SLOTS - 1)
	if slot == lastSlot then
		slot = (slot + 1) % SLOTS
	end
	lastSlot = slot
	s.PlaybackSpeed = (def.speed or 1) * (1 + random:NextNumber(-1, 1) * (def.vary or 0.05))
	if s.PlaybackRegionsEnabled then
		s.PlaybackRegion = NumberRange.new(slot * SLOT, slot * SLOT + SYLLABLE)
		s.TimePosition = slot * SLOT
	else
		s.PlaybackSpeed *= def.fallbackSpeed or 1
	end
	s:Play()
end

-- Llamar en cada letra que escribe la caja de diálogo.
function Babble.char(voice: string?, character: string?)
	if not character or not isLetter(character) then
		return
	end
	counter += 1
	local now = os.clock()
	if counter % EVERY ~= 1 and now - lastAt < 0.25 then
		return
	end
	if now - lastAt < MIN_GAP then
		return
	end
	lastAt = now
	Babble.syllable(voice)
end

-- Alternativa: balbucea una línea entera a la velocidad indicada (letras por segundo). Devuelve al acabar.
function Babble.line(voice: string?, text: string, charsPerSecond: number?)
	local cps = charsPerSecond or 40
	counter = 0
	for _, code in utf8.codes(text) do
		Babble.char(voice, utf8.char(code))
		task.wait(1 / cps)
	end
end

function Babble.stop()
	counter = 0
	for _, list in pool do
		for _, s in list do
			s:Stop()
		end
	end
end

return Babble
