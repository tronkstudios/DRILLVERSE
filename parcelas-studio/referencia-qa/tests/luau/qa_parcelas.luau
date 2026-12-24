-- Modo parcelas (19-12-2026): el horneado que deja el mapa guardado listo (ParcelasHorno).
-- Código real: server/Services/ParcelasHorno + shared/Config/{Fields, Parcelas, Gacha}.
-- Dobles: el suelo (Workspace:Raycast da el suelo de la parcela que haya debajo), Models.rewrite,
-- MapService.spawnRock, MineStalls, BosqueBuilder.plaza y GachaMachines.build.
-- Ejecutar: py tests/luau/qa_correr.py parcelas
local V = Vector3.new

C3.ToHSV = function(c)
	return c.R, c.G, c.B
end
-- El doble de CFrame no gira; aquí además suma los desplazamientos (cf * CFrame.new(0, y, 0)).
CF.__mul = function(a, b)
	if type(b) == "table" and b.__kind == "Vector3" then
		return a.Position + b
	end
	return CFrame.new(a.Position + b.Position)
end

if not H.world().require("shared/Config/Parcelas").ON then
	print("Parcelas.ON está apagado: el horneado no hace nada y no hay nada que probar")
	do return end
end

local function part(parent, name, position, size)
	local p = Instance.new("Part", parent)
	p.Name = name
	p.Position = position
	p.Size = size or V(2, 2, 2)
	p.Transparency = 0
	return p
end

local function label(parent, text)
	local gui = Instance.new("SurfaceGui", parent)
	local l = Instance.new("TextLabel", gui)
	l.Text = text
	return l
end

local function count(folder, fn)
	local n = 0
	for _, d in folder:GetDescendants() do
		if fn(d) then
			n += 1
		end
	end
	return n
end

local function setup(o)
	o = o or {}
	local W = H.world()
	local Fields = W.require("shared/Config/Fields")
	W.G.RaycastParams = { new = function() return {} end }
	-- Suelo llano a la altura del centro de cada parcela; fuera de las parcelas, vacío.
	function W.workspace:Raycast(origin)
		for _, field in Fields do
			local d = origin - field.center
			if math.abs(d.X) <= 72 and math.abs(d.Z) <= 72 then
				return { Position = V(origin.X, field.center.Y, origin.Z) }
			end
		end
		if o.camp and math.abs(origin.X - 2000) < 160 then
			return { Position = V(origin.X, 4, origin.Z) }
		end
		return nil
	end
	local spawned, stalls, gachas = {}, {}, {}
	W.STUBS["shared/Models"] = {
		box = function(parent, x, y, z, cf)
			local p = Instance.new("Part", parent)
			p.Size, p.CFrame = V(x, y, z), cf
			return p
		end,
		rewrite = function(p, text)
			for _, d in p:GetDescendants() do
				if d.ClassName == "TextLabel" then
					d.Text = text
				end
			end
		end,
	}
	local mapService = {
		spawnRock = function(field, position, folder)
			local rock = Instance.new("Model")
			rock.Name = "Roca"
			rock:SetAttribute("FieldId", field.id)
			table.insert(spawned, { field = field.id, at = position })
			return rock, function()
				rock.Parent = folder
			end
		end,
	}
	local stallStub = {
		NAME = "PuestoMina",
		buildField = function(model, field)
			table.insert(stalls, field.id)
			for _ = 1, 2 do
				local m = Instance.new("Model", model)
				m.Name = "PuestoMina"
			end
			return 2
		end,
	}
	W.STUBS["server/Services/BosqueBuilder"] = {
		plaza = function(x, z)
			return V(x + 2000, 4, z - 114)
		end,
		SPAWN = V(2000, 4, 6),
	}
	W.STUBS["server/Services/GachaMachines"] = {
		build = function(parent, cf, i)
			local m = Instance.new("Model", parent)
			m.Name = "Gacha_" .. i
			table.insert(gachas, cf.Position)
			return m
		end,
	}
	local map = Instance.new("Folder", W.workspace)
	map.Name = "Map"
	local models = {}
	for id, field in Fields do
		local m = Instance.new("Model", map)
		m.Name = field.name
		models[id] = m
		local c = field.center
		local f = if field.entry == "E" then 1 else -1
		part(m, "Tile", c + V(0, -0.5, 0), V(20, 1, 20))
		-- Tablón y placa de la puerta, como los deja MapBuilder.
		local board = part(m, "Board", c + V(56 * f, 7, 40), V(16, 10, 1))
		local title = part(m, "Sign", c + V(56 * f, 14, 40), V(15, 2.4, 1))
		label(title, "ENCARGOS")
		if id > 1 then
			local barrier = part(m, "Barrier", c + V(68 * f, 5, 0), V(22, 10, 1))
			barrier.Transparency = 0.4
			local plaque = Instance.new("Model", barrier)
			plaque.Name = "PlacaRequisito"
			label(part(plaque, "Sign", c + V(68 * f, 8, -1), V(12, 4, 0.6)), "N de potencia\nEncargos de X")
		end
		if id <= 4 and not o.restored then
			-- Jubilada por el Bosque: sin FieldId, sin rocas, sin NPC ni puesto, y con un portal.
			m:SetAttribute("Retirada", true)
			local list = board:FindFirstChild("List")
			if list then
				list:Destroy()
			end
			-- Portal como Models.portal(old, cf, color, 18, 11) y el cartel de retireOldField.
			local base = c + V(68 * f, 0.3, 0)
			local w, h = 18, 11
			for _, s in { -1, 1 } do
				for i = 0, 2 do
					part(m, "Marco", base + V(s * (w / 2 + 1), h / 3 * (i + 0.5), 0), V(2, h / 3, 2.4))
				end
			end
			part(m, "Marco", base + V(0, h + 1, 0), V(w + 6, 2, 3))
			part(m, "Marco", base + V(0, 0.2, 0), V(w + 5, 0.6, 5))
			local pad = part(m, "Portal", base + V(0, h / 2, 0), V(w, h, 0.6))
			pad:SetAttribute("Zona", id)
			pad:AddTag("PasoPradera")
			label(part(m, "Cartel", base + V(0, 14.6, -0.8), V(20, 3, 0.6)), "Hacia el Bosque")
			part(m, "Marco", base + V(0, 14.6, -0.55), V(20.6, 3.6, 0.4))
		else
			m:SetAttribute("FieldId", id)
			board:SetAttribute("Missions", id)
			board:AddTag("MissionBoard")
			local rocks = Instance.new("Folder", m)
			rocks.Name = "Rocks"
			Instance.new("Model", rocks).Name = "RocaVieja"
			local npc = Instance.new("Model", m)
			npc.Name = "Npc_Zona" .. id
			local cart = Instance.new("Model", m)
			cart.Name = "Aparcamiento"
			if id ~= 7 then -- la 7 se queda sin puestos, para ver que se ponen
				Instance.new("Model", m).Name = "PuestoMina"
			end
		end
	end
	if o.camp then
		local bosque = Instance.new("Model", map)
		bosque.Name = "Bosque"
		local camp = Instance.new("Model", bosque)
		camp.Name = "Campamento"
		if o.campBlocked then
			part(camp, "Arbusto", V(2000, 6, -180), V(40, 4, 6)) -- tapa la primera fila (z = -66)
		end
	end
	local Horno = W.require("server/Services/ParcelasHorno")
	return {
		W = W, Fields = Fields, map = map, models = models, spawned = spawned, stalls = stalls, gachas = gachas,
		run = function()
			return Horno.run({ mapService = mapService, stalls = stallStub, plaza = false })
		end,
		Horno = Horno,
	}
end

H.case("recupera las parcelas 1 a 4: FieldId, sin portal al Bosque y con 20 rocas", function()
	local t = setup({ camp = true })
	local report = t.run()
	for id = 1, 4 do
		local m = t.models[id]
		H.eq(m:GetAttribute("FieldId"), id, "FieldId de la parcela " .. id)
		H.eq(m:GetAttribute("Retirada"), nil, "ya no está jubilada " .. id)
		H.eq(count(m, function(d) return d.Name == "Portal" or d.Name == "Cartel" or d.Name == "Marco" end), 0, "sin portal ni cartel " .. id)
		H.eq(#m.Rocks:GetChildren(), t.Horno.ROCKS, "rocas en la parcela " .. id)
		if id > 1 then
			H.eq(count(m, function(d) return d.Name == "Barrier" or d.Name == "PlacaRequisito" end), 2, "la barrera y su placa siguen en " .. id)
		end
	end
	local portals = 0
	for _, line in report do
		if string.find(line, "(11 piezas)", 1, true) then
			portals += 1
		end
	end
	H.eq(portals, 4, "cada portal se quita entero (11 piezas: marco, techo, losa, cristal y cartel)")
end)

H.case("las rocas nuevas caen dentro de la parcela, separadas, fuera del paso de la puerta y de la franja de robots", function()
	local t = setup()
	t.run()
	local byField = {}
	for _, s in t.spawned do
		byField[s.field] = byField[s.field] or {}
		table.insert(byField[s.field], s.at)
	end
	for id = 1, 4 do
		local field = t.Fields[id]
		local f = if field.entry == "E" then 1 else -1
		for i, at in byField[id] do
			local x, z = (at.X - field.center.X) * f, at.Z - field.center.Z
			H.truthy(math.abs(x) <= t.Horno.REACH and math.abs(z) <= t.Horno.REACH, "dentro de la parcela")
			H.eq(at.Y, field.center.Y, "apoyada en el suelo")
			H.truthy(math.abs(z) > 9 or x < 20, "no tapa la puerta")
			H.truthy(not (x < t.Horno.ROBOTS_X and math.abs(z) < t.Horno.ROBOTS_Z), "no pisa a los robots")
			for j = i + 1, #byField[id] do
				local other = byField[id][j]
				H.truthy((V(other.X, 0, other.Z) - V(at.X, 0, at.Z)).Magnitude >= t.Horno.ROCK_GAP, "separadas")
			end
		end
	end
	H.eq(byField[5], nil, "a las parcelas que ya tenían rocas no se les ponen más")
end)

H.case("en las 12 parcelas: fuera NPC de encargos y carretilla; tablón con sus piedras; placa con el taladro que la abre", function()
	local t = setup()
	t.run()
	for id, field in t.Fields do
		local m = t.models[id]
		H.eq(count(m, function(d) return string.sub(d.Name, 1, 4) == "Npc_" or d.Name == "Aparcamiento" end), 0, "sin NPC ni carretilla en " .. id)
		local texts = {}
		for _, d in m:GetDescendants() do
			if d.ClassName == "TextLabel" then
				texts[d.Text] = true
			end
		end
		H.truthy(not texts.ENCARGOS, "el tablón ya no dice ENCARGOS en " .. id)
		H.truthy(texts[t.Horno.TITULO], "título nuevo en " .. id)
		for _, rock in field.rocks do
			H.truthy(texts["• " .. rock.id], rock.id .. " en el tablón de " .. id)
		end
		H.truthy(texts[t.Horno.PIE], "pie del tablón en " .. id)
		if id == 2 then
			H.truthy(texts["Necesitas el Taladro eléctrico"], "parcela 2: «Necesitas el Taladro eléctrico»")
		elseif id == 4 then
			H.truthy(texts["Necesitas la Perforadora"], "parcela 4: «Necesitas la Perforadora»")
		end
		H.eq(count(m, function(d) return d:GetAttribute("Missions") ~= nil or d:HasTag("MissionBoard") end), 0, "sin misiones en " .. id)
		if id > 1 then
			local needed
			for _, drill in t.W.require("shared/Config/Drills") do
				if not needed and drill.power >= field.requiredPower then
					needed = drill
				end
			end
			local first = string.match(needed.name, "^%S+")
			local article = if string.sub(first, -1) == "a" then "la " else "el "
			H.truthy(texts["Necesitas " .. article .. needed.name], "la placa nombra el taladro que abre la parcela " .. id)
		end
	end
end)

H.case("puestos de VENDER: se ponen donde faltan y no se duplican", function()
	local t = setup()
	t.run()
	table.sort(t.stalls)
	H.eq(table.concat(t.stalls, ","), "1,2,3,4,7", "parcelas a las que se les ponen puestos")
	for id in t.Fields do
		H.truthy(count(t.models[id], function(d) return d.Name == "PuestoMina" end) >= 1, "puesto en " .. id)
	end
end)

H.case("gachapón: 3 máquinas en el campamento, buscan hueco y no se repiten", function()
	local t = setup({ camp = true, campBlocked = true })
	local report = t.run()
	H.eq(#t.gachas, 3, "tres máquinas")
	for _, at in t.gachas do
		H.truthy(at.Z ~= -180, "la fila tapada no se usa")
	end
	local again = t.run()
	H.eq(#t.gachas, 3, "repetir el horneado no pone más máquinas")
	H.eq(#again, #t.Fields, "segunda vez: solo una línea por parcela (ni portales ni gachapón)")
	H.eq(#report, #t.Fields + 4 + 1, "primera vez: parcelas, 4 portales y el gachapón")
	H.eq(t.map:GetAttribute("Parcelas"), t.Horno.VERSION, "marca del horneado")
end)

H.case("repetir el horneado no planta más rocas ni quita nada más", function()
	local t = setup()
	t.run()
	local rocks = #t.spawned
	t.run()
	H.eq(#t.spawned, rocks, "mismas rocas")
	for id = 1, 4 do
		H.eq(#t.models[id].Rocks:GetChildren(), t.Horno.ROCKS, "rocas en " .. id)
	end
end)

H.case("sin campamento avisa y no rompe", function()
	local t = setup()
	local report = t.run()
	H.truthy(string.find(report[#report], "Campamento", 1, true) ~= nil, "aviso del gachapón")
end)

H.finish("Parcelas (horneado)")
