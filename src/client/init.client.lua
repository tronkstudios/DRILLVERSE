-- Arranque del cliente de Drillverse.
local Controllers = script:WaitForChild("Controllers")

-- La intro va antes que nada: tapa la pantalla mientras carga el juego.
local IntroController = require(Controllers:WaitForChild("IntroController"))
IntroController.start()

local DrillController = require(Controllers:WaitForChild("DrillController"))
local BarrierController = require(Controllers:WaitForChild("BarrierController"))
local AmbienceController = require(Controllers:WaitForChild("AmbienceController"))
local CartController = require(Controllers:WaitForChild("CartController"))
local CombatController = require(Controllers:WaitForChild("CombatController"))
local HudController = require(Controllers:WaitForChild("HudController"))
local SquadController = require(Controllers:WaitForChild("SquadController"))
local ZoneController = require(Controllers:WaitForChild("ZoneController"))

DrillController.start()
BarrierController.start()
AmbienceController.start()
CartController.start()
CombatController.start()
SquadController.start()
ZoneController.start()
HudController.start(function(state)
	DrillController.setHitsPerSecond(state.hitsPerSecond)
	BarrierController.setZones(state.zones)
	SquadController.render(state)
	ZoneController.render(state)
end)
