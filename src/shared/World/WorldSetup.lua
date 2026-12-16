-- Ajustes del place del mundo abierto. Se llama lo PRIMERO (antes de requerir ningún
-- servicio o controlador) en el servidor y en el cliente de ese place. En el juego
-- principal no se llama, así que allí todo queda como estaba.
local Shared = script.Parent.Parent
local World = require(Shared.Config.World)
local Fields = require(Shared.Config.Fields)
local Combat = require(Shared.Config.Combat)
local MechaConfig = require(Shared.Mecha.MechaConfig)
local Formulas = require(Shared.Formulas)

local WorldSetup = {}
local done = false

function WorldSetup.apply()
	if done then
		return
	end
	done = true
	World.IS_WORLD = true

	-- La base de mechas, al norte del mundo a pie; el espacio, encima.
	local floor = World.MECHA_FLOOR
	MechaConfig.MOUNTAIN_ORIGIN = CFrame.lookAt(Vector3.new(0, floor, World.Z0), Vector3.new(0, floor, World.Z0 - 1000))
	MechaConfig.BUILD_GROUND = false -- la losa la pone WorldBuilder
	MechaConfig.SPACE_MIN_Y = World.Sky.SPACE_START -- por encima de 1100 ya es espacio (la estación está a 1600)

	-- Aquí no hay mecánicas de zona ni temblores: los minerales de cada zona salen en vetas
	-- y los enemigos rondan solos.
	for _, field in Fields do
		field.mechanic = nil
		Combat.TREMOR.disabledFields[field.id] = true
	end
	Combat.PVP.enabled = true

	-- En el mundo abierto no hay puertas: todas las zonas cuentan como abiertas y lo que
	-- frena es la dureza de sus rocas y el nivel de sus enemigos.
	Formulas.fieldUnlocked = function()
		return true
	end
end

return WorldSetup
