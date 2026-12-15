-- Arranque del servidor del MUNDO ABIERTO (place aparte, world.project.json).
-- WorldSetup va lo primero: cambia la configuración compartida antes de que la lea nadie.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
require(Shared.World.WorldSetup).apply()
local World = require(Shared.Config.World)

local Services = script:WaitForChild("Services")
local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local GameService = require(Services.GameService)
local MinerService = require(Services.MinerService)
local CombatService = require(Services.CombatService)
local MonetizationService = require(Services.MonetizationService)
local MechaService = require(Services.MechaService)
local PortalService = require(Services.PortalService)
local WorldService = require(Services.WorldService)
local RobotYardService = require(Services.RobotYardService)
local SpaceService = require(Services.SpaceService)

-- Cada arranque va protegido: si uno falla, avisa y los demás siguen (antes un fallo dejaba
-- sin crear PortalRemotes y el cliente se quedaba esperando para siempre).
local function start(name, service)
	local ok, err = pcall(service.start)
	if not ok then
		warn("[Drillverse] fallo al arrancar " .. name .. ": " .. tostring(err))
	end
end

start("DataService", DataService)
start("PortalService", PortalService) -- pronto: el cliente espera sus remotos al entrar
start("MapService", MapService)       -- mapa (lo construye si falta), vetas y rocas
start("MinerService", MinerService)   -- antes que GameService, para oír la carga de cada jugador
start("GameService", GameService)
start("CombatService", CombatService) -- necesita el mapa y los remotos de GameService
start("MonetizationService", MonetizationService)
start("MechaService", { start = function() -- en el mundo abierto, sin construir zonas
	if MechaService.startOpenWorld then
		MechaService.startOpenWorld()
	else
		MechaService.start()
	end
end })   -- vuelo con OpenWorld; solo XL y XXL vuelan
start("WorldService", WorldService)   -- extracciones, enemigos al azar, mochila y lava
start("RobotYardService", RobotYardService) -- taller de robots grandes por tallas (XS a XXL)
-- Los mechas XL y XXL que despegan llegan al espacio VOLANDO, sin posarse: aparecen sobre
-- la estación, mirando hacia fuera, y desde ahí van libres a donde quieran.
MechaService.spaceDestination = function(_player)
	local station = World.Space.STATION
	local a = math.random() * math.pi * 2
	local at = Vector3.new(station.x + math.cos(a) * (station.r + 40), World.Space.FLOOR + 60, station.z + math.sin(a) * (station.r + 40))
	return CFrame.lookAt(at, at + Vector3.new(math.cos(a), 0, math.sin(a)))
end
-- "Volver a tierra" desde el espacio: baja al suelo justo debajo (dentro del mapa), fuera
-- del agua y de las zonas de extracción no hace falta: cualquier sitio vale.
MechaService.groundDestination = function(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local p = root and root.Position or World.CAMP.center
	local x = math.clamp(p.X, World.X0 + 60, World.X1 - 60)
	local z = math.clamp(p.Z, World.Z0 + 60, World.Z1 - 60)
	local y = MapService.groundAt(x, z)
	return CFrame.new(x, y, z) -- los pies
end
-- Botón SUBIR AL ESPACIO del cliente (solo sale en mecha XL o XXL).
do
	local remote = Instance.new("RemoteEvent")
	remote.Name = "SpaceLaunch"
	remote.Parent = ReplicatedStorage
	remote.OnServerEvent:Connect(function(player)
		if MechaService.launchToSpace then
			MechaService.launchToSpace(player)
		else
			remote:FireClient(player, "fallback") -- el cliente sube el mecha él mismo
		end
	end)
end
-- Planetas del espacio: se taladran como rocas y, si rompes el núcleo, estallan.
MapService.onPlanetBlock = SpaceService.blockBroken
start("SpaceService", { start = function()
	SpaceService.start(GameService, MapService)
end })

print("[Drillverse] mundo abierto listo")
