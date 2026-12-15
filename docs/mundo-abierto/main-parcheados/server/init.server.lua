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

DataService.start()
MapService.start()
CartService.start()
MinerService.start() -- antes que GameService, para oír la carga de cada jugador
GameService.start()
local PortalService = require(Services.PortalService)
PortalService.start() -- puerta al mundo abierto (necesita DataService y el mapa)
CombatService.start() -- necesita el mapa y los remotos de GameService
local MechaService = require(Services.MechaService)
MechaService.start()
MonetizationService.start()
LeaderboardService.start()
QuestNpcs.start() -- después de MapService y GameService: conecta los personajes del mapa

print("[Drillverse] servidor listo")
