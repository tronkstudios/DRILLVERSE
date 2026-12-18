-- Arranque del servidor de Drillverse.
local Services = script:WaitForChild("Services")
local GachaService = require(Services.GachaService)
local LegacyService = require(Services.LegacyService)

local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local CartService = require(Services.CartService)
local CombatService = require(Services.CombatService)
local GameService = require(Services.GameService)
local MinerService = require(Services.MinerService)
local MonetizationService = require(Services.MonetizationService)
local LeaderboardService = require(Services.LeaderboardService)
local QuestNpcs = require(Services.QuestNpcs)
local RetentionService = require(Services.RetentionService)
local TradeService = require(Services.TradeService)
local EventService = require(Services.EventService)

DataService.start()
-- Si el mapa falla, el resto de servicios arranca igual (con aviso) para que existan los remotos.
local mapOk, mapError = pcall(MapService.start)
if not mapOk then
	warn("[Drillverse] MapService no ha arrancado:", mapError)
end
CartService.start()
MinerService.start() -- antes que GameService, para oír la carga de cada jugador
GameService.start()
GachaService.start(GameService) -- después de GameService: máquinas de cápsulas
LegacyService.start(GameService) -- La Estirpe: relevo del taladro
local PortalService = require(Services.PortalService)
PortalService.start() -- puerta al mundo abierto (necesita DataService y el mapa)
local RailsService = require(Services.RailsService)
RailsService.start() -- vagonetas (necesita el mapa y la carpeta Remotes de GameService)
CombatService.start() -- necesita el mapa y los remotos de GameService
local MechaService = require(Services.MechaService)
MechaService.start()
MonetizationService.start()
LeaderboardService.start()
QuestNpcs.start() -- después de MapService y GameService: conecta los personajes del mapa
RetentionService.start(GameService) -- premio diario, misiones del día, Top, códigos y grupo
TradeService.start(GameService)
EventService.start(GameService) -- apagado para el lanzamiento (Config/Events.ENABLED)

print("[Drillverse] servidor listo")
