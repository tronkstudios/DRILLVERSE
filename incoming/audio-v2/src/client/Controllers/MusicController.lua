-- Música de fondo: «Pradera» (tranquila) mientras exploras y minas, y «Frenesí» cuando peleas.
-- Detecta el combate solo, escuchando los avisos del combate a pie (CombatRemotes): si te golpean, golpeas a
-- un enemigo o entras en un choque, pasa a la música de combate; tras unos segundos sin golpes vuelve a la
-- tranquila con un fundido. La música tranquila se pausa (no vuelve a empezar) mientras dura el combate.
--
-- Uso: MusicController.start() después de la intro (si la intro sigue en pantalla, espera a que acabe).
-- Para otros sistemas (jefes, mechas): MusicController.setCombat(true/false) fuerza el modo, y
-- MusicController.pulse() cuenta como un golpe. IDs y volúmenes: Shared/Config/Audio.lua.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Audio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Audio"))
local M = Audio.Music

local MusicController = {}

local player = Players.LocalPlayer
local group: SoundGroup? = nil
local tracks: { [string]: Sound } = {}
local lastCombat = -math.huge
local forced: boolean? = nil
local mode = "lobby"
local started = false

local function soundGroup(): SoundGroup
	if not group then
		local g = Instance.new("SoundGroup")
		g.Name = "DrillverseMusic"
		g.Volume = 1
		g.Parent = SoundService
		group = g
	end
	return group :: SoundGroup
end

local function makeTrack(name: string, def): Sound?
	if not def.id or def.id == 0 then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = "Music_" .. name
	s.SoundId = "rbxassetid://" .. tostring(def.id)
	s.Looped = true
	s.Volume = 0
	s.SoundGroup = soundGroup()
	s.Parent = SoundService
	s:SetAttribute("Target", def.volume or 0.35)
	return s
end

local function inCombat(): boolean
	if forced ~= nil then
		return forced
	end
	return os.clock() - lastCombat < (M.combatHold or 9)
end

-- Un golpe o choque del jugador: mantiene la música de combate unos segundos más.
function MusicController.pulse()
	lastCombat = os.clock()
end

-- true / false fuerza la música; nil vuelve a la detección automática.
function MusicController.setCombat(value: boolean?)
	forced = value
end

-- Volumen general de la música (0..1), por ejemplo para un ajuste en el menú.
function MusicController.setVolume(volume: number)
	soundGroup().Volume = math.clamp(volume, 0, 1)
end

local function listenCombat()
	local remotes = ReplicatedStorage:WaitForChild("CombatRemotes", 30)
	if not remotes then
		return
	end
	local function hook(name: string, isMine: (...any) -> boolean)
		local remote = remotes:WaitForChild(name, 10)
		if remote and remote:IsA("RemoteEvent") then
			remote.OnClientEvent:Connect(function(...)
				local ok, mine = pcall(isMine, ...)
				if ok and mine then
					MusicController.pulse()
				end
			end)
		end
	end
	hook("Hit", function(_model, _damage, who)
		return who == player
	end)
	hook("PlayerHit", function(victim)
		return victim == player
	end)
	hook("ClashStart", function(who, _enemy, _mode, _levelA, _levelB, rival)
		return who == player or rival == player
	end)
	hook("Finisher", function(who)
		return who == player
	end)
end

function MusicController.start()
	if started then
		return
	end
	started = true
	task.spawn(function()
		-- Si la intro está en pantalla, la música empieza cuando acaba.
		local ok, Intro = pcall(function()
			return require(script.Parent:WaitForChild("IntroController", 2))
		end)
		if ok and Intro and Intro.isRunning and Intro.isRunning() then
			Intro.Finished:Wait()
		end

		tracks.lobby = makeTrack("lobby", M.lobby)
		tracks.combat = makeTrack("combat", M.combat)
		if tracks.lobby then
			tracks.lobby:Play()
		end
		task.spawn(listenCombat)

		RunService.Heartbeat:Connect(function(dt)
			local want = inCombat() and tracks.combat and "combat" or "lobby"
			if want ~= mode then
				mode = want
				if mode == "combat" and tracks.combat then
					tracks.combat.TimePosition = 0 -- el combate siempre arranca desde el principio, con fuerza
				end
			end
			for name, s in tracks do
				local target = name == mode and s:GetAttribute("Target") or 0
				local fade = (target > s.Volume) and (mode == "combat" and M.fadeToCombat or M.fadeToLobby)
					or (mode == "combat" and 0.6 or M.fadeToLobby)
				local step = (s:GetAttribute("Target") or 0.35) * dt / math.max(0.05, fade)
				if s.Volume < target then
					s.Volume = math.min(target, s.Volume + step)
				elseif s.Volume > target then
					s.Volume = math.max(target, s.Volume - step)
				end
				if s.Volume > 0 then
					if not s.IsPlaying then
						if s.IsPaused then
							s:Resume()
						else
							s:Play()
						end
					end
				elseif s.IsPlaying then
					s:Pause()
				end
			end
		end)
	end)
end

function MusicController.mode(): string
	return mode
end

return MusicController
