-- Qué golpes cuenta el servidor según la altura del personaje. Con el remoto Drill de verdad (GameService.onDrill).
-- Las capas de una mina están a 12 studs (mapa/4-cuevas.luau, STEP) y el centro del personaje, de pie, a 3 del suelo.
local V = H.Vector3

-- Golpea una vez desde `from` a una roca con el pie en `foot`. Devuelve si el servidor la ha tocado.
local function counts(o)
	local w = H.server({})
	local player, data = w.join({ userId = 9100, position = o.from })
	data.zones, data.drill = 12, 12
	local height = o.height or o.radius * 1.728
	local rock = w.rock(player, { field = 9, index = 2, hp = 1e9, value = 80, position = o.foot + V.new(0, o.middle or height * 0.3, 0) })
	rock.Size = V.new(o.radius * 1.6, height * 0.6, o.radius * 1.6)
	for name, value in { MaxHP = 1e9, SpawnPos = o.foot, Radius = o.radius, Height = height } do rock:SetAttribute(name, value) end
	w.remotes.Drill.OnServerEvent:Fire(player, rock, false)
	return rock:GetAttribute("HP") < 1e9
end

H.case("Codex, punto 8: desde la orilla del Desierto no se pica una roca grande de la fila de abajo", function()
	local from, foot = V.new(-128.1, 45, -1637), V.new(-128.1, 30, -1645.2)
	H.eq(counts({ from = from, foot = foot, radius = 5.2725, middle = 2.6362 }), false, "con sus números")
	for _, radius in { 2, 3, 4, 5.3, 6.5 } do
		for _, gap in { radius + 0.6, 9, 14 } do
			H.eq(counts({ from = from, foot = V.new(from.X, 30, from.Z - gap), radius = radius }), false, string.format("radio %g a %g studs", radius, gap))
		end
	end
end)

H.case("en su suelo cuenta con cualquier tamaño: de pie, en lo alto de un salto y un escalón más abajo", function()
	for _, radius in { 1.5, 3, 5.3 } do
		for _, up in { 3, 10.2, 0, -2 } do
			H.eq(counts({ from = V.new(0, up, 0), foot = V.new(0, 0, -radius - 4), radius = radius }), true, string.format("radio %g, a %g del suelo", radius, up))
		end
	end
end)

H.case("subido a una roca se puede seguir picando, aunque sea gigante", function()
	for _, height in { 2.5, 5, 9, 16, 24 } do
		H.eq(counts({ from = V.new(0, height + 3, 0), foot = V.new(0, 0, 1), radius = height / 1.728 }), true, "de pie encima, alto " .. height)
	end
end)

H.case("con los pies en el filo de la orilla, justo encima de una roca de abajo, tampoco cuenta", function()
	for _, radius in { 3, 4.4, 5.3 } do -- los sitios están a 5 studs o más de la pared del pozo
		for _, gap in { 0, 4, 5 } do
			H.eq(counts({ from = V.new(0, 15, 0), foot = V.new(0, 0, -gap), radius = radius }), false, string.format("radio %g a %g", radius, gap))
		end
	end
end)

H.case("desde el pozo no se pica la orilla de arriba, ni nada que quede lejos de lado", function()
	for _, radius in { 2, 5.3 } do
		H.eq(counts({ from = V.new(0, -9, 0), foot = V.new(0, 0, -8), radius = radius }), false, "orilla desde abajo, radio " .. radius)
		H.eq(counts({ from = V.new(0, 3, 0), foot = V.new(0, 0, -15 - radius), radius = radius }), false, "lejos, radio " .. radius)
		H.eq(counts({ from = V.new(0, 3, 0), foot = V.new(0, 0, -13 - radius), radius = radius }), true, "justo al alcance, radio " .. radius)
	end
end)

H.finish("Alcance del servidor")
