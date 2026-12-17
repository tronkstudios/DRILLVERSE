-- Arranque del cliente del MUNDO ABIERTO.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
require(Shared.World.WorldSetup).apply()

local Controllers = script:WaitForChild("Controllers")
local PortalController = require(Controllers:WaitForChild("PortalController"))
PortalController.start() -- lo primero: quita la pantalla de carga del viaje

local DrillController = require(Controllers:WaitForChild("DrillController"))
local AmbienceController = require(Controllers:WaitForChild("AmbienceController"))
local CombatController = require(Controllers:WaitForChild("CombatController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local SquadController = require(Controllers:WaitForChild("SquadController"))
local MechaController = require(Controllers:WaitForChild("MechaController"))
local WorldController = require(Controllers:WaitForChild("WorldController"))
local CloudController = require(Controllers:WaitForChild("CloudController"))
local RobotYardController = require(Controllers:WaitForChild("RobotYardController"))

DrillController.start()
AmbienceController.start()
CombatController.start()
SquadController.start()
MechaController.start()
WorldController.start()
CloudController.start()
-- Barra rápida (con el taladro) y vida del ambiente, como en Drillverse, si están.
for _, name in { "HotbarController", "AmbientLife" } do
	local module = Controllers:FindFirstChild(name)
	if module then
		task.spawn(function()
			require(module).start()
		end)
	end
end
-- Brisa en las plantas: el mismo PlantSway que Drillverse, si está en Controllers.
local PlantSway = Controllers:FindFirstChild("PlantSway")
if PlantSway then
	require(PlantSway).start()
end
task.spawn(RobotYardController.start) -- taller de robots grandes (espera a sus remotos)
HudController.start(function(state)
	DrillController.setHitsPerSecond(state.hitsPerSecond)
	SquadController.render(state)
end)
