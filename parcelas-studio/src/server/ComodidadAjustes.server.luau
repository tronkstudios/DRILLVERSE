-- Guarda las opciones de comodidad de cada jugador (data.comfort). El cliente solo manda sí o no.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataService = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Services"):WaitForChild("DataService"))

local remote = Instance.new("RemoteFunction")
remote.Name = "ComodidadAjustes"

local function clean(value)
	return {
		ReducedMotion = value.ReducedMotion == true,
		ReducedFlashes = value.ReducedFlashes == true,
		NoHaptics = value.NoHaptics == true,
	}
end

remote.OnServerInvoke = function(player, action, value)
	if action == "load" then
		for _ = 1, 40 do -- los datos tardan un poco en cargar al entrar
			local data = DataService.get(player)
			if data then
				return if type(data.comfort) == "table" then clean(data.comfort) else nil
			elseif not player.Parent then
				return nil
			end
			task.wait(0.5)
		end
	elseif action == "save" and type(value) == "table" then
		local data = DataService.get(player)
		if data then
			data.comfort = clean(value)
			return true
		end
	end
	return nil
end
remote.Parent = ReplicatedStorage
