-- Arranque del servidor del MUNDO ABIERTO (place aparte, world.project.json).
-- WorldSetup va lo primero: cambia la configuración compartida antes de que la lea nadie.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
require(Shared.World.WorldSetup).apply()

local Services = script:WaitForChild("Services")
local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local GameService = require(Services.GameService)
local MinerService = require(Services.MinerService)
local CombatService = require(Services.CombatService)
local MonetizationService = require(Services.MonetizationService)
local MechaService = require(Services.MechaService)
local PortalService = require(Services.PortalService)
local WorldService = require(Services.WorldService)

DataService.start()
MapService.start()      -- mapa (lo construye si falta), vetas y rocas
MinerService.start()    -- antes que GameService, para oír la carga de cada jugador
GameService.start()
CombatService.start()   -- necesita el mapa y los remotos de GameService
MonetizationService.start()
MechaService.start()    -- base de mechas al norte y espacio encima; vuelo con OpenWorld
PortalService.start()
WorldService.start()    -- zona segura, enemigos, lava y portal de vuelta

print("[Drillverse] mundo abierto listo")
