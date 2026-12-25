-- Minas por niveles (josemi, 25-12: «cuando piques toda una fila de minerales, bajes de profundidad o se
-- regeneren instantáneamente, y cuanto más profundo, más minerales»).
local V = H.Vector3

local function setup()
	local w = H.world({})
	w.G.BillboardGui = nil
	w.STUBS["server/Services/MapBuilder"] = { LAND = { edge = V.new(0, 0, 0) }, HALF = 70 }
	w.STUBS["shared/Models"] = { rock = function()
		local part = H.Instance.new("Part")
		part.Name = "Rock"
		part:SetAttribute("Radius", 3)
		part:SetAttribute("Height", 4)
		return part
	end }
	local map = w.require("server/Services/MapService")
	local Niveles = w.require("shared/Config/Niveles")
	local Minas = w.require("server/Services/MinaNiveles")
	local Fields = w.require("shared/Config/Fields")
	local function mine(id)
		local model = H.Instance.new("Model", w.workspace)
		model:SetAttribute("FieldId", id)
		local folder = H.Instance.new("Folder", model)
		folder.Name = "Rocks"
		for i = 1, 20 do -- las veinte rocas que trae el mapa
			local _, place = map.spawnRock(Fields[id], Fields[id].center + V.new((i - 1) % 5 * 16 - 32, 0, math.floor((i - 1) / 5) * 16 - 24), folder)
			place()
		end
		map.fields[id] = model
		return model, folder
	end
	return w, map, Minas, Niveles, Fields, mine
end

local function row(folder)
	local list = {}
	for _, rock in folder:GetChildren() do
		if rock:GetAttribute("Fila") then
			table.insert(list, rock)
		end
	end
	return list
end

-- Como GameService.damageRock: quita la etiqueta y avisa al mapa.
local function smash(map, rock)
	rock:RemoveTag("Rock")
	map.respawnLater(rock)
end

H.case("empieza con una fila corta, cerca de la puerta", function()
	local w, map, Minas, Niveles, Fields, mine = setup()
	local model, folder = mine(1)
	Minas.start(map)
	H.eq(#folder:GetChildren(), Niveles.de(1).rocas, "rocas a la vista")
	H.eq(model:GetAttribute("Nivel"), 1) H.eq(model:GetAttribute("Quedan"), 8) H.eq(model:GetAttribute("Total"), 8)
	local gate = Fields[1].center + V.new(70, 0, 0) -- la 1 entra por el este
	for _, rock in row(folder) do
		H.truthy((rock:GetAttribute("SpawnPos") - gate).Magnitude < 75, "cerca de la puerta")
	end
end)

H.case("al picar la fila entera baja un nivel y sale otra al momento, con más rocas", function()
	local w, map, Minas, Niveles, Fields, mine = setup()
	local model, folder = mine(2)
	Minas.start(map)
	for nivel = 1, Niveles.MAX + 2 do
		local here = math.min(nivel, Niveles.MAX)
		H.eq(model:GetAttribute("Nivel"), here, "nivel") H.eq(#row(folder), Niveles.de(here).rocas, "rocas del nivel " .. here)
		local rocks = row(folder)
		for i, rock in rocks do
			H.eq(model:GetAttribute("Quedan"), #rocks - i + 1, "quedan")
			smash(map, rock)
			if i < #rocks then
				H.eq(#row(folder), #rocks - i, "las picadas no vuelven a salir a medias")
			end
		end
		H.eq(model:GetAttribute("Baja"), nivel, "avisa de la bajada") H.eq(model:GetAttribute("Destino"), math.min(nivel + 1, Niveles.MAX))
		H.run(Niveles.PAUSA + 0.2)
	end
	H.eq(#row(folder), Niveles.de(Niveles.MAX).rocas, "en el fondo se regenera entera")
end)

H.case("cuanto más hondo, más valen: cada nivel, de media, más que el anterior", function()
	local w, map, Minas, Niveles, Fields = setup()
	local before = 0
	for n = 1, Niveles.MAX do
		local mean, total = 0, 0
		for i, weight in Niveles.de(n).pesos do
			mean += weight * Fields[1].rocks[i].value
			total += weight
		end
		H.eq(total, 100, "pesos del nivel " .. n)
		mean /= total
		print(string.format("        nivel %d: %d rocas de %.1f monedas de media", n, Niveles.de(n).rocas, mean))
		H.truthy(mean > before, "nivel " .. n)
		before = mean
	end
end)

H.case("las rocas sueltas de la zona no cuentan para la fila", function()
	local w, map, Minas, Niveles, Fields, mine = setup()
	local model, folder = mine(3)
	Minas.start(map)
	local pearl, place = map.spawnRock(Fields[3], Fields[3].center, folder, { temp = true })
	place()
	smash(map, pearl)
	H.eq(pearl.Parent, nil, "la perla se quita") H.eq(model:GetAttribute("Quedan"), 8, "la fila sigue igual")
	local other, put = map.spawnRock(Fields[3], Fields[3].center, folder, { temp = true })
	put()
	for _, rock in row(folder) do
		smash(map, rock)
	end
	H.run(Niveles.PAUSA + 0.2)
	H.eq(model:GetAttribute("Nivel"), 2, "baja aunque quede una perla") H.eq(other.Parent, folder, "y la perla sigue")
end)

H.case("con más gente dentro salen más rocas; vacía un rato, vuelve al nivel 1", function()
	local w, map, Minas, Niveles, Fields, mine = setup()
	local model, folder = mine(4)
	Minas.start(map)
	local people = {}
	for i = 1, 3 do
		local player = w.newPlayer({ userId = 9500 + i, position = Fields[4].center + V.new(60, 3, 60) })
		table.insert(people, player.Character.HumanoidRootPart)
	end
	for _, rock in row(folder) do
		smash(map, rock)
	end
	H.run(Niveles.PAUSA + 0.2)
	H.eq(#row(folder), Niveles.de(2).rocas + 2 * Niveles.POR_JUGADOR, "tres jugadores")
	H.run(Niveles.VACIA + 10)
	H.eq(model:GetAttribute("Nivel"), 2, "con gente dentro no se rellena")
	for _, root in people do
		root.Position = V.new(0, 5, 0)
	end
	H.run(Niveles.VACIA - 20)
	H.eq(model:GetAttribute("Nivel"), 2, "da tiempo a ir a la plaza")
	H.run(40)
	H.eq(model:GetAttribute("Nivel"), 1, "vuelve al principio") H.eq(#row(folder), 8)
end)

H.case("no sale una roca encima de nadie: espera a que se aparte y mientras cuenta", function()
	local w, map, Minas, Niveles, Fields, mine = setup()
	local model, folder = mine(5)
	Minas.start(map)
	local rocks = row(folder)
	local root = w.newPlayer({ userId = 9510, position = rocks[1]:GetAttribute("SpawnPos") + V.new(0, 3, 0) }).Character.HumanoidRootPart
	for _, rock in rocks do
		smash(map, rock)
	end
	H.run(Niveles.PAUSA + 0.2)
	for _, rock in row(folder) do
		H.truthy((rock:GetAttribute("SpawnPos") - root.Position).Magnitude > 5, "ninguna encima")
	end
	H.eq(#row(folder), Niveles.de(2).rocas, "en otro sitio, pero todas")
end)

H.finish("Minas por niveles")
