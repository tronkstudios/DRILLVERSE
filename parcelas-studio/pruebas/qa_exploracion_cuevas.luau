-- El cruce de la exploración con las cuevas: quien mira detrás de la cascada (marca en u = -80, fuera del cuadrado de
-- la zona) sigue en su mina, y la capa abierta no se cierra a su espalda. Usa el MinaNiveles de Mapa tal como está.
local V = Vector3.new
local PASO, CAPAS, MARCA = 12, 6, -80

local function pieza(W, parent, name, class)
	local p = W.G.Instance.new(class or "Part", parent)
	p.Name = name
	return p
end

-- Una mina con su cueva y su marca, como las deja mapa/4-cuevas.luau, y la exploración en marcha.
local function monta(id)
	local W = H.server()
	local Fields, Zonas = W.require("shared/Config/Fields"), W.require("shared/Zonas")
	local Minas, Niveles = W.require("server/Services/MinaNiveles"), W.require("shared/Config/Niveles")
	local field = Fields[id]
	local f = if field.entry == "E" then 1 else -1
	local map = W.workspace:FindFirstChild("Map") or pieza(W, W.workspace, "Map", "Folder")
	local cave = pieza(W, map:FindFirstChild("Cuevas") or pieza(W, map, "Cuevas", "Model"), "Cueva_" .. id, "Model")
	cave:SetAttribute("Suelo1", field.center.Y)
	cave:SetAttribute("Paso", PASO)
	local marca = pieza(W, cave, "HitoSecreto")
	marca.Size, marca.Position = V(3, 0.4, 3), field.center + V(MARCA * f, 0.2, 0)
	for k, v in { Bioma = id, Tipo = "secreto", Radio = 6 } do marca:SetAttribute(k, v) end
	marca:AddTag("HitoExploracion")
	local model = pieza(W, map, field.name, "Model")
	model:SetAttribute("FieldId", id)
	local rocks = pieza(W, model, "Rocks", "Folder")
	for i = 1, 20 do
		local rock = pieza(W, rocks, "Rock")
		rock:SetAttribute("SpawnPos", field.center + V((i - 1) % 5 * 16 - 32, 0, math.floor((i - 1) / 5) * 16 - 24))
		rock:SetAttribute("FieldId", id)
	end
	-- Lo que MinaNiveles pide a MapService, sin nada más
	local mapa = { fields = { [id] = model }, fieldAt = Zonas.at }
	function mapa.spawnRock(_, spot, folder)
		local rock = pieza(W, nil, "Rock")
		rock.Position = spot
		for k, v in { FieldId = id, SpawnPos = spot, MaxHP = 10, HP = 10 } do rock:SetAttribute(k, v) end
		rock:AddTag("Rock")
		return rock, function() rock.Parent = folder end
	end
	Minas.start(mapa)
	local ES = W.require("server/Services/ExploracionService")
	ES.start(W.GS, W.DS)
	H.run(0)
	local M = { W = W, ES = ES, field = field, model = model, Niveles = Niveles }
	function M.fila()
		local n = 0
		for _, rock in rocks:GetChildren() do n += if rock:GetAttribute("Fila") then 1 else 0 end
		return n
	end
	function M.u(u, v, y) return field.center + V(u * f, 3 + (y or 0), v or 0) end
	function M.baja(capa) -- pica filas enteras hasta esa capa
		while model:GetAttribute("Nivel") < capa do
			for _, rock in rocks:GetChildren() do
				if rock:GetAttribute("Fila") then
					rock:RemoveTag("Rock")
					Minas.broken(rock)
				end
			end
			H.run(Niveles.PAUSA + 1)
		end
	end
	return M
end

H.case("185 segundos detrás de la cascada, con la capa 6 abierta: la mina sigue en la 6, en los 11 biomas con cueva", function()
	for id = 1, 12 do
		if id ~= 10 then
			local M = monta(id)
			local p = M.W.join()
			M.W.moveTo(p, M.u(0, 0))
			M.baja(CAPAS)
			H.eq(M.model:GetAttribute("Nivel"), CAPAS, "llega a la capa 6")
			M.W.moveTo(p, M.u(MARCA))
			H.run(1)
			H.eq(p:GetAttribute("EnSitio"), "secreto_" .. id, "está en el secreto")
			H.run(185)
			H.eq(M.model:GetAttribute("Nivel"), CAPAS, "capa del bioma " .. id .. " a los 185 s")
		end
	end
end)

H.case("En cualquier punto del hueco se sigue dentro; al irse de verdad, la mina se cierra a los tres minutos", function()
	local M = monta(1)
	local p = M.W.join()
	M.W.moveTo(p, M.u(0, 0))
	M.baja(3)
	for _, at in { { -72.6, 0 }, { -76, 7.5 }, { -76, -7.5 }, { -86.5, 7 }, { -86.5, -7 } } do -- las paredes: u de -72,5 a -88,5 y v de -9 a 9
		M.W.moveTo(p, M.u(at[1], at[2]))
		H.run(M.Niveles.VACIA + 10)
		H.eq(M.model:GetAttribute("Nivel"), 3, "en u " .. at[1] .. ", v " .. at[2])
	end
	M.W.moveTo(p, V(0, 5, 0))
	H.run(M.Niveles.VACIA + 10)
	H.eq(M.model:GetAttribute("Nivel"), 1, "vacía de verdad")
end)

-- Posición tomada en Play, delante de la puerta cerrada de Setas (josemi, 25-12): 76 studs hacia la avenida, 14 al lado.
local SETAS = V(83.701, 13.096, -165.839)
H.case("Fuera de la puerta no se está en la mina: ni la mantiene abierta ni le añade rocas, en las 11", function()
	for id = 1, 12 do
		if id ~= 10 then
			local filas = {}
			for _, donde in { "plaza", "puerta" } do
				local M = monta(id)
				local fuera = if donde == "plaza" then V(0, 5, 0) elseif id == 2 then SETAS else M.u(76.3, 14.2)
				local minero, mira = M.W.join({ userId = 1 }), M.W.join({ userId = 2 })
				M.W.moveTo(minero, M.u(0, 0))
				M.W.moveTo(mira, fuera)
				M.baja(2)
				filas[donde] = M.fila()
				M.baja(CAPAS)
				M.W.moveTo(minero, V(0, 5, 0))
				H.run(M.Niveles.VACIA + 10)
				H.eq(M.model:GetAttribute("Nivel"), 1, "bioma " .. id .. ", con alguien en la " .. donde)
				H.eq(mira:GetAttribute("EnSitio"), nil, "no está en ningún sitio")
			end
			H.eq(filas.puerta, filas.plaza, "rocas de la segunda fila del bioma " .. id)
		end
	end
end)

H.case("Por fuera de la montaña, al lado, encima o detrás del hueco, tampoco", function()
	local M = monta(2)
	local p = M.W.join()
	for _, at in { { -80, 20 }, { -80, -20 }, { -80, 0, 27 }, { -92, 0 }, { 88, 0 } } do
		M.W.moveTo(p, M.u(0, 0))
		H.run(5)
		M.baja(2)
		M.W.moveTo(p, M.u(at[1], at[2], at[3]))
		H.run(M.Niveles.VACIA + 10)
		H.eq(M.model:GetAttribute("Nivel"), 1, "en u " .. at[1] .. ", v " .. at[2])
	end
end)

H.finish("El cruce con las cuevas")
