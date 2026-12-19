-- Cajas de robot con el código real (MissionService): el robot queda guardado antes de enseñarlo,
-- el aviso CrateOpened lleva dónde está y si es nuevo, y ningún texto destripa la sorpresa.
-- Ejecutar: py tests/luau/qa_correr.py cajas_robot
local V = H.Vector3

local function firedTo(player, remote)
	local out = {}
	for _, s in H.sent(remote, player) do
		table.insert(out, s)
	end
	return out
end

local function owned(data, id)
	return (data.miners[id] or 0) + (data.stored[id] or 0)
end

H.case("40 cajas: un robot por caja, con sus datos y sin aviso que lo destripe", function()
	local W = H.server({ realMissions = true })
	local Miners = W.require("shared/Config/Miners")
	local player, data = W.join({ userId = 8101, position = V.new(0, 5, 0) })
	local seen = table.clone(data.dex)
	for i = 1, 40 do
		local opened, notices = #firedTo(player, "CrateOpened"), #firedTo(player, "Notify")
		local before = {}
		for _, def in Miners.list do
			before[def.id] = owned(data, def.id)
		end
		W.Missions.openCrate(player, data, "Chatarra")
		local list = firedTo(player, "CrateOpened")
		H.eq(#list, opened + 1, "un aviso por caja")
		local args = list[#list]
		local crate, id, where, isNew = args[1], args[2], args[3], args[4]
		H.eq(crate, "Chatarra", "caja")
		H.eq(owned(data, id), before[id] + 1, "robot guardado")
		H.eq(type(where), "string", "dónde está")
		H.eq(isNew, not seen[id], "nuevo solo la primera vez")
		seen[id] = true
		local said = firedTo(player, "Notify")
		for n = notices + 1, #said do
			H.truthy(not string.find(tostring(said[n][1]), Miners.byId[id].name, 1, true), "el aviso destripa el robot: " .. tostring(said[n][1]))
		end
	end
end)

H.case("el robot que regala un personaje sí sigue avisando", function()
	local W = H.server({ realMissions = true })
	local player, data = W.join({ userId = 8102, position = V.new(0, 5, 0) })
	W.Missions.grantRobot(player, data, "Topo", "quest")
	local got, said = firedTo(player, "RobotGot"), firedTo(player, "Notify")
	local last = got[#got]
	H.eq(last[1], "Topo", "robot")
	H.eq(last[2], "quest", "origen")
	H.eq(type(last[3]), "string", "dónde")
	H.eq(last[4], true, "nuevo")
	local found = false
	for _, s in said do
		found = found or string.find(tostring(s[1]), "Topo Mecánico", 1, true) ~= nil
	end
	H.truthy(found, "aviso de texto")
end)

H.finish("Cajas de robot")
