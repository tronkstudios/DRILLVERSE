-- Arranque del servidor de Drillverse.
local Services = script:WaitForChild("Services")

local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local CartService = require(Services.CartService)
local CombatService = require(Services.CombatService)
local GameService = require(Services.GameService)
local MinerService = require(Services.MinerService)
local MonetizationService = require(Services.MonetizationService)
local LeaderboardService = require(Services.LeaderboardService)
local QuestNpcs = require(Services.QuestNpcs)
local GachaService = require(Services.GachaService)
local LegacyService = require(Services.LegacyService)

DataService.start()
require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Tallado).publish() -- cristales y rocas facetadas del Prisma y los faroles (solo se puede tallar en el servidor)
-- Guía de Bujía: solo guarda si se saltó o se terminó (cliente: BujiaGuia).
local guiaOk, guiaError = pcall(function()
	require(Services.GuiaService).start(DataService)
end)
if not guiaOk then
	warn("[Drillverse] GuiaService no ha arrancado:", guiaError)
end
-- Si el mapa falla, el resto de servicios arranca igual (con aviso) para que existan los remotos.
local mapOk, mapError = pcall(MapService.start)
if not mapOk then
	warn("[Drillverse] MapService no ha arrancado:", mapError)
end
local farolesOk, farolesError = pcall(require(Services.LuminariaService).start, workspace:FindFirstChild("Map")) -- faroles de cada región
if not farolesOk then
	warn("[Drillverse] LuminariaService no ha arrancado:", farolesError)
end
CartService.start()
MinerService.start() -- antes que GameService, para oír la carga de cada jugador
GameService.start()
local VeinService = require(Services.VeinService)
VeinService.start(GameService) -- vetas misteriosas y revelaciones (después de las mecánicas de zona)
require(Services.ColeccionService).start() -- colección y vitrina: escucha a VeinService y MissionService
local StarterQuarry = require(Services.StarterQuarry)
StarterQuarry.start() -- cantera lateral de la plaza original
-- El mapa está guardado con las máquinas de cápsulas: se cambian por los puestos de la Geoda Mecánica.
local puestosOk, puestosError = pcall(require(Services.GachaMachines).refresh)
if not puestosOk then
	warn("[Drillverse] puestos de geoda:", puestosError)
end
GachaService.start(GameService) -- después de GameService: máquinas de cápsulas
LegacyService.start(GameService) -- La Estirpe: relevo del taladro
require(Services.RebirthService).start(GameService, require(Services.MissionService), require(Services.PlotService), MapService) -- renacer y Taller del Renacer
require(Services.PremiosService).start(GameService) -- premios del día y mina sin conexión (después de La Estirpe)
require(Services.MegavetaService).start(GameService) -- roca gigante de todo el servidor, cada 10 minutos
require(Services.TravelService).start(GameService, DataService, MapService) -- botones TALADROS, VENDER y MINAS del HUD
-- Exploración: miradores, hitos y secretos de los 12 biomas. Si fallara, el juego sigue igual.
local exploraOk, exploraError = pcall(require(Services.ExploracionService).start, GameService, DataService)
if not exploraOk then
	warn("[Drillverse] ExploracionService no ha arrancado:", exploraError)
end
-- Bosque Pedrusco (región 1): bocas de las minas, salidas y puerta de la Caja Fuerte.
local bosqueOk, bosqueError = pcall(require(Services.BosqueService).start, GameService, DataService, MapService, require(Services.TravelService))
if not bosqueOk then
	warn("[Drillverse] BosqueService no ha arrancado:", bosqueError)
end
local PortalService = require(Services.PortalService)
PortalService.start() -- puerta al mundo abierto (necesita DataService y el mapa)
local RailsService = require(Services.RailsService)
RailsService.start() -- vagonetas (necesita el mapa y la carpeta Remotes de GameService)
CombatService.start() -- necesita el mapa y los remotos de GameService
require(Services.BrainbotService).start(GameService, CombatService, DataService) -- Ayudantes de geoda para las minas
require(Services.PveService).start(GameService, CombatService, DataService) -- PvE: bichos de los campamentos (PveCamp)
local MechaService = require(Services.MechaService)
MechaService.start()
MonetizationService.start()
LeaderboardService.start()
QuestNpcs.start() -- después de MapService y GameService: conecta los personajes del mapa
-- Habilidades de la sala de práctica: comprar con monedas del juego y equipar. Con PRACTICA en false no se carga.
if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Combate).PRACTICA then
	local habilidadesOk, habilidadesError = pcall(function()
		require(Services.PracticaHabilidadesService).start(GameService, DataService)
	end)
	if not habilidadesOk then
		warn("[Drillverse] PracticaHabilidadesService no ha arrancado:", habilidadesError)
	end
end

print("[Drillverse] servidor listo")
