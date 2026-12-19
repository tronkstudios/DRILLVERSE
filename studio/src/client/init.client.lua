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
local WaveController = require(Controllers:WaitForChild("WaveController"))
local MechaController = require(Controllers:WaitForChild("MechaController"))
local NpcAnimator = require(Controllers:WaitForChild("NpcAnimator"))
local GachaController = require(Controllers:WaitForChild("GachaController"))
local LegacyController = require(Controllers:WaitForChild("LegacyController"))

DrillController.start()
require(Controllers:WaitForChild("FirstView")).start() -- primera cámara hacia la primera roca, solo una vez
require(Controllers:WaitForChild("RockLabels")).start() -- barras de vida de las rocas, pintadas aquí
require(Controllers:WaitForChild("DropsController")).start() -- las tres recompensas de cada roca
BarrierController.start()
AmbienceController.start()
CartController.start()
local GuideController = require(Controllers:WaitForChild("GuideController"))
GuideController.start() -- objetivo de los primeros minutos, con flecha y rastro de luces
local RevealController = require(Controllers:WaitForChild("RevealController"))
RevealController.start() -- tarjeta de premios sorpresa y minerales nuevos
local LuckPanel = require(Controllers:WaitForChild("LuckPanel"))
LuckPanel.start() -- panel de Tesoros con las probabilidades (se abre desde la Mochila)
CombatController.start()
SquadController.start()
ZoneController.start()
QuestController.start()
WaveController.start()
MechaController.start()
local PortalController = require(Controllers:WaitForChild("PortalController"))
PortalController.start() -- puerta al mundo abierto
local HotbarController = require(Controllers:WaitForChild("HotbarController"))
HotbarController.start() -- barra de abajo con los objetos en 3D
NpcAnimator.start()
GachaController.start()
LegacyController.start()
local PlantSway = require(Controllers:WaitForChild("PlantSway"))
PlantSway.start() -- hojas y hierba que se mecen cerca de la cámara
local RailsController = require(Controllers:WaitForChild("RailsController"))
RailsController.start() -- vagonetas: panel de destinos y viaje
local AmbientLife = require(Controllers:WaitForChild("AmbientLife"))
AmbientLife.start() -- mariposas, luciérnagas, hojas que caen y brillo del agua
local PremiosController = require(Controllers:WaitForChild("PremiosController"))
PremiosController.start() -- premios del día, mina sin conexión y aviso de la Megaveta
local PanelNav = require(Controllers:WaitForChild("PanelNav"))
PanelNav.start() -- mando: selecciona el primer botón al abrir una ventana y B la cierra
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
-- Todos escuchan ya: pide el estado completo. El primero llegó cuando solo escuchaba
-- DrillController y el HUD (monedas, mochila) y la guía de Bujía se quedaban vacíos.
game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("State"):FireServer("ready")
