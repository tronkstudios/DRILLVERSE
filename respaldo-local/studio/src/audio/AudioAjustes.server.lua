-- Guarda el volumen que elige cada jugador (data.audio). El cliente solo manda números y se validan.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataService = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("DataService"))

local remote = Instance.new("RemoteFunction")
remote.Name = "AudioAjustes"

local function volume(value, default: number): number
	if type(value) ~= "number" or value ~= value then
		return default
	end
	return math.clamp(math.floor(value * 100 + 0.5) / 100, 0, 1)
end

local function clean(audio)
	return { music = volume(audio.music, 0.7), sfx = volume(audio.sfx, 0.9), muted = audio.muted == true }
end

remote.OnServerInvoke = function(player, action, value)
	if action == "load" then
		for _ = 1, 40 do -- los datos tardan un poco en cargar al entrar
			local data = DataService.get(player)
			if data then
				return if type(data.audio) == "table" then clean(data.audio) else nil
			elseif not player.Parent then
				return nil
			end
			task.wait(0.5)
		end
	elseif action == "save" and type(value) == "table" then
		local data = DataService.get(player)
		if data then
			data.audio = clean(value)
			return true
		end
	end
	return nil
end
remote.Parent = ReplicatedStorage
