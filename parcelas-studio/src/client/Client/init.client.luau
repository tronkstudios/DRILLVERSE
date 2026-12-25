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

local SaltoController = require(Controllers:WaitForChild("SaltoController"))
DrillController.start()
require(Controllers:WaitForChild("FirstView")).start() -- primera cámara hacia la primera roca, solo una vez
require(Controllers:WaitForChild("RockLabels")).start() -- barras de vida de las rocas, pintadas aquí
require(Controllers:WaitForChild("DropsController")).start() -- las tres recompensas de cada roca
BarrierController.start()
AmbienceController.start()
CartController.start()
local GuideController = require(Controllers:WaitForChild("GuideController"))
GuideController.start() -- objetivo de los primeros minutos, con flecha y rastro de luces
-- Bujía explica lo básico al empezar, con dibujos (saltable). Si fallara, el juego sigue igual.
task.spawn(function()
	local ok, err = pcall(function()
		require(Controllers:WaitForChild("BujiaGuia")).start()
	end)
	if not ok then
		warn("[BujiaGuia]", err)
	end
end)
local RevealController = require(Controllers:WaitForChild("RevealController"))
RevealController.start() -- tarjeta de premios sorpresa y minerales nuevos
local LuckPanel = require(Controllers:WaitForChild("LuckPanel"))
LuckPanel.start() -- panel de Tesoros con las probabilidades (se abre desde la Mochila)
-- Renacer, ventas de robots y Bloque de la Suerte (docs/minas-interiores, docs/regiones). Esperan a sus
-- remotos en su propio hilo: si el servidor aún no los tiene, el resto del arranque no se para.
for _, name in { "RenacerController", "RenacerFx", "VentaRobotsController", "SuerteController", "LanternController", "GeodaPuesto", "Fx", "EventoController", "MinaNivel", "ExploracionController" } do
	task.spawn(function()
		local ok, err = pcall(function()
			require(Controllers:WaitForChild(name)).start()
		end)
		if not ok then
			warn("[" .. name .. "]", err)
		end
	end)
end
CombatController.start()
SquadController.start()
ZoneController.start()
QuestController.start()
WaveController.start()
MechaController.start()
task.spawn(function() -- hangar de mecas: catálogo, compra y equipar
	require(Controllers:WaitForChild("HangarController")).start()
end)
local PortalController = require(Controllers:WaitForChild("PortalController"))
PortalController.start() -- puerta al mundo abierto
local HotbarController = require(Controllers:WaitForChild("HotbarController"))
HotbarController.start() -- barra de abajo con los objetos en 3D
NpcAnimator.start()
GachaController.start()
task.spawn(require, Controllers:WaitForChild("GeodaEscena")) -- la geoda y sus sonidos, listos antes del primer premio
LegacyController.start()
local PlantSway = require(Controllers:WaitForChild("PlantSway"))
PlantSway.start() -- hojas y hierba que se mecen cerca de la cámara
local RailsController = require(Controllers:WaitForChild("RailsController"))
RailsController.start() -- vagonetas: panel de destinos y viaje
local AmbientLife = require(Controllers:WaitForChild("AmbientLife"))
AmbientLife.start() -- mariposas, luciérnagas, hojas que caen y brillo del agua
local PremiosController = require(Controllers:WaitForChild("PremiosController"))
PremiosController.start() -- premios del día, mina sin conexión y aviso de la Megaveta
task.spawn(require(Controllers:WaitForChild("BrainbotController")).start) -- sin bloquear el arranque: taller de Brainbots, botón MODO y botín del PvE
local PanelNav = require(Controllers:WaitForChild("PanelNav"))
PanelNav.start() -- mando: selecciona el primer botón al abrir una ventana y B la cierra
local BosqueController = require(Controllers:WaitForChild("BosqueController"))
BosqueController.start() -- candado en las bocas de mina cerradas del Bosque Pedrusco
task.spawn(require(Controllers:WaitForChild("CartelController")).start) -- carteles con ilustración (el mapa del bosque)
HudController.start(function(state)
	DrillController.setHitsPerSecond(state.hitsPerSecond)
	SaltoController.render(state) -- broca nueva, roca de prueba y golpes de antes y de ahora
	BarrierController.setZones(state.zones)
	BosqueController.setZones(state.zones)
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

-- Combate de práctica (pruebas internas). Con PRACTICA en false no se carga nada suyo.
if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Combate).PRACTICA then
	task.spawn(function()
		local ok, err = pcall(function()
			require(Controllers:WaitForChild("PracticaController")).start()
		end)
		if not ok then
			warn("[PracticaController]", err)
		end
	end)
end
