-- Las piedras de bienvenida de la plaza no cuentan para las metas de la parcela (josemi, 25-12: «el contador
-- de la zona empieza en 5/12 al llegar»), pero sí para Bujía y para las misiones del día. Código real de
-- GameService (la roca que se rompe) y MissionService (la meta que avanza).
local V = H.Vector3

local function mundo()
	return H.server({ realMissions = true })
end

local function rompe(w, player, starter, field, index)
	local rock = w.rock(player, { field = field or 1, index = index or 1, hp = 1 })
	if starter then
		rock:SetAttribute("Starter", true)
		rock:SetAttribute("Bienvenida", 1)
	end
	local def, value = w.GS.damageRock(rock, 50, player)
	H.truthy(def, "la roca se rompe")
	w.GS.collect(player, w.DS.get(player), rock, def, value)
	return rock
end

local function meta(data, field, index)
	local list = data.missions[tostring(field)]
	return list and list[index] or 0
end

H.case("cinco piedras de la plaza: Bujía las cuenta y la Pradera sigue a cero", function()
	local w = mundo()
	local player, data = w.join({ userId = 7001, position = V.new(0, 5, 80) })
	local quest = data.quests.Bujia
	local before = data.rocksBroken
	for i = 1, 4 do
		rompe(w, player, true)
	end
	H.eq(quest.step, 1, "Bujía: aún en el primer paso")
	H.eq(quest.progress, 4, "Bujía: 4 de 5")
	rompe(w, player, true)
	H.eq(quest.step, 2, "Bujía: con la quinta pasa a «vende»")
	H.eq(data.rocksBroken - before, 5, "la estadística de rocas sí las suma")
	H.eq(meta(data, 1, 1), 0, "meta «Pica 12 rocas»")
	H.eq(meta(data, 1, 2), 0, "meta de Cobre")
	H.eq(data.boardLevels["1"] and data.boardLevels["1"][1] or 0, 0, "nivel de la meta")
end)

H.case("un cobre de la plaza tampoco adelanta la meta de Cobre", function()
	local w = mundo()
	local player, data = w.join({ userId = 7002, position = V.new(0, 5, 80) })
	local copper
	for i, def in w.Fields[1].rocks do
		if def.id == "Cobre" then
			copper = i
		end
	end
	rompe(w, player, true, 1, copper)
	H.eq(meta(data, 1, 2), 0, "con el de la plaza")
	rompe(w, player, false, 1, copper)
	H.eq(meta(data, 1, 2), 1, "con el de la Pradera")
end)

H.case("en la parcela cuentan todas, y a las 12 paga una vez con un aviso que no dice «nivel»", function()
	local w = mundo()
	local player, data = w.join({ userId = 7003, position = V.new(-160, 12, -180) })
	for i = 1, 5 do
		rompe(w, player, true)
	end
	for i = 1, 11 do
		rompe(w, player, false)
		H.eq(meta(data, 1, 1), i, "tras " .. i .. " rocas de la Pradera")
	end
	local coins, tuercas, from = data.coins, data.tuercas, H.mark()
	rompe(w, player, false)
	H.eq(meta(data, 1, 1), 0, "meta cumplida: la siguiente empieza de cero")
	H.eq(data.boardLevels["1"][1], 1, "un nivel")
	H.eq(data.coins - coins, 10, "monedas del premio")
	H.eq(data.tuercas - tuercas, 5, "tuercas del premio")
	local seen = 0
	for _, args in H.sent("Notify", player, from) do
		local text = tostring(args[1])
		if string.find(text, "Meta de la parcela", 1, true) then
			seen += 1
			H.truthy(string.find(text, "Premio: 10 monedas y 5 tuercas", 1, true), "dice el premio: " .. text)
			H.truthy(not string.find(string.lower(text), "nivel"), "sin la palabra nivel (es la profundidad de la mina)")
		end
	end
	H.eq(seen, 1, "avisos de la meta")
end)

H.case("una partida antigua con 5 de 12 ya apuntadas no pierde nada", function()
	local w = mundo()
	local player, data = w.join({ userId = 7004, position = V.new(-160, 12, -180) })
	data.missions["1"] = { 5, 0, 0 }
	rompe(w, player, true)
	H.eq(meta(data, 1, 1), 5, "la de la plaza no suma ni resta")
	rompe(w, player, false)
	H.eq(meta(data, 1, 1), 6, "la de la parcela sigue donde iba")
end)

H.finish("Metas de la parcela")
