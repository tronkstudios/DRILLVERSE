-- Arranque del servidor de Drillverse.
local Services = script:WaitForChild("Services")

local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local GameService = require(Services.GameService)
local MinerService = require(Services.MinerService)
local MonetizationService = require(Services.MonetizationService)
local LeaderboardService = require(Services.LeaderboardService)
local QuestNpcs = require(Services.QuestNpcs)
local GachaService = require(Services.GachaService)
local LegacyService = require(Services.LegacyService)

DataService.start()
MapService.start()
MinerService.start() -- antes que GameService, para oír la carga de cada jugador
GameService.start()
GachaService.start(GameService) -- después de GameService: máquinas de cápsulas
LegacyService.start(GameService) -- La Estirpe: relevo del taladro
MonetizationService.start()
LeaderboardService.start()
QuestNpcs.start() -- después de MapService y GameService: conecta los personajes del mapa

print("[Drillverse] servidor listo")
