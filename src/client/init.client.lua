-- Arranque del cliente de Drillverse.
local Controllers = script:WaitForChild("Controllers")

local DrillController = require(Controllers.DrillController)
local BarrierController = require(Controllers.BarrierController)
local HudController = require(Controllers.HudController)

DrillController.start()
BarrierController.start()
HudController.start(function(state)
	DrillController.setHitsPerSecond(state.hitsPerSecond)
	BarrierController.setPower(state.power)
end)
