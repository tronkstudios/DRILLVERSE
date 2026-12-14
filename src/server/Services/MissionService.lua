-- Encargos de cada zona: tres por zona. Al terminar los tres se cobra un premio y,
-- con potencia suficiente, se abre la zona siguiente.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)

local REWARD = 60 -- monedas por encargo = potencia de la zona x 60

local MissionService = {}
local GameService -- se enlaza en start para no requerirse en círculo

function MissionService.start(game_)
	GameService = game_
end

-- kind: "break" (romper rocas), "ore" (conseguir un mineral) o "mechanic".
function MissionService.progress(player, data, fieldId, kind, ore, amount)
	local field = Fields[fieldId]
	if not field or fieldId > data.zones then
		return
	end
	local key = tostring(fieldId)
	for i, mission in field.missions do
		if mission.kind == kind and (kind ~= "ore" or mission.ore == ore) then
			local before = Formulas.missionProgress(data, fieldId, i)
			if before < mission.goal then
				data.missions[key] = data.missions[key] or { 0, 0, 0 }
				data.missions[key][i] = math.min(before + (amount or 1), mission.goal)
				if data.missions[key][i] >= mission.goal then
					local coins = GameService.addCoins(player, data, field.requiredPower * REWARD)
					GameService.notify(player, "¡Encargo cumplido! +" .. NumberFormat(coins) .. " monedas")
				end
			end
		end
	end
	MissionService.tryUnlock(player, data)
end

-- Abre la zona siguiente si ya se cumple todo.
function MissionService.tryUnlock(player, data)
	local nextId = data.zones + 1
	if Fields[nextId] and Formulas.fieldUnlocked(data, nextId) then
		data.zones = nextId
		GameService.notify(player, "¡Zona abierta: " .. Fields[nextId].name .. "!")
	end
end

return MissionService
