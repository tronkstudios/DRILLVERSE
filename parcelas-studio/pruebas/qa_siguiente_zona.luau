-- La misión de abrir zonas nombra siempre la siguiente que está cerrada (Codex, 25-12: en Pradera decía «Abre la
-- parcela 3» con la 2 cerrada). Código real de MissionService: lo que se manda a la tarjeta y a la ventana.
local V = H.Vector3

local function jugador(id)
	local w = H.server({ realMissions = true })
	local _, data = w.join({ userId = id, position = V.new(0, 5, 80) })
	return w, data
end

-- Paso de la cadena que toca con esas zonas abiertas: el primero de «zone» sin cumplir.
local function pasoDe(w, zones)
	local chain = w.require("shared/Config/Quests").byId.Bujia.chain
	for i, quest in chain do
		if quest.kind == "zone" and quest.goal > zones then
			return i, chain
		end
	end
	return nil, chain
end

H.case("con cada zona, se pide la siguiente y nunca una ya abierta ni una más lejana", function()
	local w, data = jugador(7101)
	local Fields = w.Fields
	for zones = 1, #Fields - 1 do
		data.zones = zones
		local step = pasoDe(w, zones)
		data.quests.Bujia = { step = step, progress = 0 }
		local info = w.require("server/Services/MissionService").snapshot(data).npcs.Bujia
		H.truthy(info.text:find(Fields[zones + 1].name, 1, true), "con " .. zones .. " abiertas dice: " .. info.text)
		H.truthy(not info.text:find("%d"), "sin números de parcela: " .. info.text)
		for other, field in Fields do
			if other ~= zones + 1 then
				H.truthy(not info.text:find(field.name, 1, true), "no nombra " .. field.name)
			end
		end
		H.truthy(info.goal >= 1 and info.progress < info.goal, string.format("cuenta %d/%d", info.progress, info.goal))
	end
end)

H.case("Pradera: «Abre el Bosque de Setas», 0 de 2; al abrirlo, Playa de Coral, 1 de 2, y el premio llega con ella", function()
	local w, data = jugador(7102)
	local MS = w.require("server/Services/MissionService")
	local step, chain = pasoDe(w, 1)
	data.zones = 1
	data.quests.Bujia = { step = step, progress = 0 }
	local info = MS.snapshot(data).npcs.Bujia
	H.eq(info.text, "Abre el Bosque de Setas", "texto")
	H.eq(info.progress .. "/" .. info.goal, "0/2", "cuenta")
	data.zones = 2
	info = MS.snapshot(data).npcs.Bujia
	H.eq(info.text, "Abre la Playa de Coral", "texto")
	H.eq(info.progress .. "/" .. info.goal, "1/2", "cuenta")
	H.eq(info.status, "active", "sin premio todavía")
	H.eq(info.reward.crate, chain[step].reward.crate, "el premio es el de siempre")
	data.zones = 3
	H.eq(MS.npcStatus(data, w.require("shared/Config/Quests").byId.Bujia), "ready", "con la 3 se cobra")
end)

H.case("con todo abierto no falla y ningún personaje nombra una parcela por su número", function()
	local w, data = jugador(7103)
	data.zones = #w.Fields
	local MS, Quests = w.require("server/Services/MissionService"), w.require("shared/Config/Quests")
	for step = 1, #Quests.byId.Bujia.chain + 1 do
		data.quests.Bujia = { step = step, progress = 0 }
		H.truthy(MS.snapshot(data).npcs.Bujia, "paso " .. step)
	end
	for _, quest in Quests.byId.Bujia.chain do
		H.truthy(not quest.text:find("arcela %d"), quest.text)
	end
end)

H.case("no se manda hablar con personajes que no están en el mapa; si aparecen, vuelven con lo que llevaban", function()
	local w, data = jugador(7104)
	local MS, Quests = w.require("server/Services/MissionService"), w.require("shared/Config/Quests")
	data.zones = 12
	data.quests.Trufa = { step = 2, progress = 3 }
	local npcs = MS.snapshot(data).npcs
	for _, npc in Quests.NPCS do
		if type(npc.place) == "number" then
			H.eq(npcs[npc.id], nil, npc.name)
		end
	end
	H.truthy(npcs.Bujia and npcs.Chispa, "Bujía y Chispa siguen")
	H.eq(data.quests.Trufa.progress, 3, "lo que llevaba sigue guardado")
	MS.bindNpc({ Triggered = { Connect = function() end } }, "Trufa") -- lo que hace QuestNpcs al encontrarlo
	npcs = MS.snapshot(data).npcs
	H.eq(npcs.Trufa and npcs.Trufa.progress, 3, "si está en el mapa, vuelve")
	H.eq(npcs.Azadon, nil, "y el que no está, no")
end)

H.finish("Siguiente zona")
