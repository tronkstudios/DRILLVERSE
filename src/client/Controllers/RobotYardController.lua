-- Cliente del TALLER DE MECHAS del mundo abierto (ver world/services/RobotYardService).
-- El mostrador del taller y el cartel de cada parcela abren la tienda de mechas
-- (MechaController.openShop): ahí se compran, se ve la obra y se equipan.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RobotYardController = {}

function RobotYardController.start()
	local folder = ReplicatedStorage:WaitForChild("RobotYard", 60)
	if not folder then
		return -- este place no tiene taller
	end
	local ok, MechaController = pcall(require, script.Parent:WaitForChild("MechaController", 30))
	folder:WaitForChild("Open").OnClientEvent:Connect(function()
		if ok and MechaController and MechaController.openShop then
			MechaController.openShop()
		else
			warn("[Taller] no encuentro MechaController.openShop")
		end
	end)
end

return RobotYardController
