-- Arranque del servidor de Drillverse.
local Services = script:WaitForChild("Services")

local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local GameService = require(Services.GameService)
local MinerService = require(Services.MinerService)
local MonetizationService = require(Services.MonetizationService)

DataService.start()
MapService.start()
GameService.start()
MinerService.start()
MonetizationService.start()

print("[Drillverse] servidor listo")
