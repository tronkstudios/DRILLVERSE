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
local QuestController = require(Controllers:WaitForChild("QuestController"))
local RetentionController = require(Controllers:WaitForChild("RetentionController"))
local TradeController = require(Controllers:WaitForChild("TradeController"))

DrillController.start()
BarrierController.start()
AmbienceController.start()
CartController.start()
local GuideController = require(Controllers:WaitForChild("GuideController"))
GuideController.start() -- objetivo de los primeros minutos, con flecha y rastro de luces
CombatController.start()
SquadController.start()
ZoneController.start()
QuestController.start()
RetentionController.start() -- Diario, Top, Comerciar, Códigos y aviso de eventos
TradeController.start(RetentionController)
HudController.start(function(state)
	DrillController.setHitsPerSecond(state.hitsPerSecond)
	BarrierController.setZones(state.zones)
	SquadController.render(state)
	ZoneController.render(state)
end)
-- Menús nuevos: la tienda de robots y el inventario reciben también el estado de misiones.
SquadController.onQuest = HudController.renderQuest
SquadController.onOpen = function()
	HudController.openInventory(2)
end
if SquadController.quest() then
	HudController.renderQuest(SquadController.quest())
end
