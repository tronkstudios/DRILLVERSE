-- Lo que el servidor cuenta de cada roca rota (tercer valor de RockBroken y nivel en Drops), para el sonido, los
-- efectos y los trozos del cliente. No cambia premios ni daño.
local V = H.Vector3
local function broken(o)
	local w = H.server({})
	local player, data = w.join({ userId = 9001, position = V.new(0, 5, 0) })
	local rock = w.rock(player, { field = o.field or 5, index = o.index or 4, hp = 5, value = 80, owner = o.owner })
	for name, value in o.attrs or {} do rock:SetAttribute(name, value) end
	if o.id then
		w.STUBS["server/Services/MapService"].defOf = function() return { id = o.id, color = "blanco" } end
	end
	local from = H.mark()
	local def, value = w.GS.damageRock(rock, 20, if o.nobody then nil else player)
	local sent = H.sent("RockBroken", nil, from)
	return w, player, data, rock, def, value, sent
end

H.case("mineral, rareza, nivel y quién", function()
	local _, player, _, _, def, _, sent = broken({ attrs = { Fila = 5 } })
	H.eq(#sent, 1, "avisos")
	local info = sent[1][3]
	H.eq(info.mineral, def.id, "mineral") H.eq(info.rareza, 4, "rareza") H.eq(info.nivel, 5, "nivel")
	H.eq(info.de, player.UserId, "quién") H.eq(info.privada, false, "privada") H.eq(info.misteriosa, false, "veta")
end)

H.case("sin nivel ni jugador, y fuera de la zona, no falla", function()
	local _, _, _, _, _, _, sent = broken({ nobody = true, id = "Perla" })
	local info = sent[1][3]
	H.eq(info.mineral, "Perla", "mineral") H.eq(info.rareza, nil, "una perla no tiene rareza de zona")
	H.eq(info.nivel, 1, "nivel") H.eq(info.de, nil, "nadie")
end)

H.case("la veta misteriosa se dice aunque VeinService la borre al romperse", function()
	local w = H.server({})
	local player = w.join({ userId = 9001, position = V.new(0, 5, 0) })
	w.STUBS["server/Services/VeinService"].rockBroken = function(_, rock) rock:SetAttribute("Vein", nil) end
	local rock = w.rock(player, { field = 5, index = 1, hp = 5, value = 80 })
	rock:SetAttribute("Vein", true)
	local from = H.mark()
	w.GS.damageRock(rock, 20, player)
	H.eq(H.sent("RockBroken", nil, from)[1][3].misteriosa, true, "veta")
end)

H.case("Drops lleva el nivel, y una perla sigue contando como rareza 1", function()
	for _, o in { { attrs = { Fila = 3 }, nivel = 3, rareza = 4 }, { id = "Perla", nivel = 1, rareza = 1 } } do
		local w, player, data, rock, def, value = broken(o)
		local from = H.mark()
		w.GS.collect(player, data, rock, def, value)
		local sent = H.sent("Drops", player, from)
		H.eq(#sent, 1, "avisos")
		H.eq(sent[1][1].nivel, o.nivel, "nivel") H.eq(sent[1][1].rarity, o.rareza, "rareza")
	end
end)

H.finish("Picar, servidor")
