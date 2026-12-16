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
local RetentionService = require(Services.RetentionService)
local TradeService = require(Services.TradeService)
local EventService = require(Services.EventService)

DataService.start()
MapService.start()
CartService.start()
MinerService.start() -- antes que GameService, para oír la carga de cada jugador
GameService.start()
CombatService.start() -- necesita el mapa y los remotos de GameService
MonetizationService.start()
LeaderboardService.start()
QuestNpcs.start() -- después de MapService y GameService: conecta los personajes del mapa
RetentionService.start(GameService) -- premio diario, misiones del día, Top, códigos y grupo
TradeService.start(GameService)
EventService.start(GameService) -- apagado para el lanzamiento (Config/Events.ENABLED)

print("[Drillverse] servidor listo")
