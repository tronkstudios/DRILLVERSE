-- El puntero coge la roca por el contorno que se está viendo, triángulo a triángulo, en cada etapa de desgaste.
-- Caso de partida: Codex, 25-12 06:35 (punto 10), con Models.rock, RockWearController y DrillPuntero de verdad y la cámara
-- en (0,4,18) mirando a (0,4,0) a 1200x800: lapislázuli gastado que pierde 98 puntos de 614, peridoto que deja 128 px
-- de aire por encima y rubí que se encoge para el puntero antes que a la vista.
-- La verdad de referencia se calcula aquí aparte, con los mismos triángulos y sin usar el código que se prueba.
local V = Vector3.new
local nothing = function() end
local LEFT, RIGHT, TOP, BOTTOM = 270, 930, 60, 700 -- px: el trozo de pantalla en el que está la roca
local function world(opts)
	opts = opts or {}
	local W = H.client({ position = V(0, 3, 9) })
	for _, old in W.service("CollectionService"):GetTagged("Rock") do old:Destroy() end -- el banco comparte las etiquetas entre mundos
	local assets = W.service("AssetService")
	function assets:CreateEditableMesh()
		local n = 0
		local function id() n += 1 return n end
		return { AddVertex = id, AddUV = id, AddColor = id, AddNormal = id, AddTriangle = id, SetFaceNormals = nothing, SetFaceColors = nothing, SetFaceUVs = nothing, Destroy = nothing }
	end
	function assets:CreateMeshPartAsync() return Instance.new("MeshPart") end
	W.STUBS["shared/Fijo"] = { contenido = function(mesh) return mesh end }
	W.STUBS["client/Controllers/Effects"] = { stage = nothing }
	W.STUBS["shared/Facetario"] = { estado = function() return "sólido" end, tipo = nothing, plantilla = nothing, track = nothing, preparar = nothing }
	W.part({ name = "Suelo", size = V(200, 1, 200), at = V(0, -0.5, 0) })
	W.wear, W.point = W.require("client/Controllers/RockWearController"), W.require("client/Controllers/DrillPuntero")
	W.shapes, W.sculpt = W.require("shared/FormasMineral"), W.require("shared/MineralEsculpido")
	W.models, W.fields = W.require("shared/Models"), W.require("shared/Config/Fields")
	W.wear.start()
	W.lookFrom(V(0, 4, 18), V(0, 4, 0))
	function W.mineral(id, layer, hp, at)
		for zone, field in W.fields do
			for tier, def in field.rocks do
				if def.id == id then
					local rock = W.models.rock(def, tier, at or V(0, 0, 0))
					for k, v in { FieldId = zone, RockId = id, HP = hp or 12, MaxHP = 12, SpawnPos = at or V(0, 0, 0), Fila = layer } do rock:SetAttribute(k, v) end
					rock.Parent = W.workspace
					rock:AddTag("Rock")
					return rock
				end
			end
		end
		error("no hay " .. id)
	end
	return W
end

-- Lo que se ve de la figura dibujada: { [clave de píxel] = true } en una rejilla de `step` px, y cuántos son.
local function seen(W, rock, step)
	local model = W.wear.visual(rock)
	H.truthy(model ~= rock and model:GetAttribute("Esculpida"), "la figura está puesta")
	local f = W.shapes.hacer(model:GetAttribute("Mineral"), rock:GetAttribute("Fila"), model:GetAttribute("Desgaste"))
	local base, side = model:GetPivot(), model:GetAttribute("Lado")
	local list = {}
	for _, points in { f.cuerpo, f.brillo } do
		for i = 1, #points, 3 do
			local a, b, c = points[i], points[i + 1], points[i + 2]
			table.insert(list, { a.X, a.Y, a.Z, b.X - a.X, b.Y - a.Y, b.Z - a.Z, c.X - a.X, c.Y - a.Y, c.Z - a.Z })
		end
	end
	local pixels, total = {}, 0
	for x = LEFT, RIGHT, step do
		for y = TOP, BOTTOM, step do
			local ray = W.camera:ScreenPointToRay(x, y)
			local o, d = base:PointToObjectSpace(ray.Origin) / side, base:VectorToObjectSpace(ray.Direction) / side
			local floor = if d.Y < 0 then -o.Y / d.Y else math.huge
			local ox, oy, oz, dx, dy, dz = o.X, o.Y, o.Z, d.X, d.Y, d.Z
			-- fuera del cilindro que la envuelve no hay nada que mirar
			local t = -(ox * dx + oz * dz) / (dx * dx + dz * dz)
			local px, pz = ox + dx * t, oz + dz * t
			if px * px + pz * pz < 1 then
				for _, q in list do
					local e1x, e1y, e1z, e2x, e2y, e2z = q[4], q[5], q[6], q[7], q[8], q[9]
					local hx, hy, hz = dy * e2z - dz * e2y, dz * e2x - dx * e2z, dx * e2y - dy * e2x
					local det = e1x * hx + e1y * hy + e1z * hz
					if det > 1e-9 then -- solo caras de frente
						local sx, sy, sz = ox - q[1], oy - q[2], oz - q[3]
						local u = (sx * hx + sy * hy + sz * hz) / det
						if u >= 0 and u <= 1 then
							local qx, qy, qz = sy * e1z - sz * e1y, sz * e1x - sx * e1z, sx * e1y - sy * e1x
							local v = (dx * qx + dy * qy + dz * qz) / det
							local at = (e2x * qx + e2y * qy + e2z * qz) / det
							if v >= 0 and u + v <= 1 and at > 0 and at < floor - 1e-4 then
								pixels[x .. ":" .. y] = true
								total += 1
								break
							end
						end
					end
				end
			end
		end
	end
	return pixels, total
end

-- Puntos que se ven y no se cogen, y los que se cogen a más de `margin` px de cualquier cosa que se vea. Se mira lo que se
-- ve cada `step` px y se prueba el puntero en uno de cada `jump`.
local function compare(W, rock, step, jump, finger, margin)
	local pixels, total = seen(W, rock, step)
	local lost, air, first, far = 0, 0, nil, nil
	local reach = math.ceil(margin / step)
	local tried = 0
	for x = LEFT, RIGHT, step * jump do
		for y = TOP, BOTTOM, step * jump do
			local visible = pixels[x .. ":" .. y]
			local picked = W.point.roca(x, y, finger) == rock
			if visible then
				tried += 1
				if not picked then
					lost += 1
					first = first or x .. "," .. y
				end
			elseif picked then
				local near = false
				for a = -reach, reach do
					for b = -reach, reach do
						near = near or pixels[(x + a * step) .. ":" .. (y + b * step)]
					end
				end
				if not near then
					air += 1
					far = far or x .. "," .. y
				end
			end
		end
	end
	return lost, tried, air, first, far
end

H.case("lapislázuli de la capa 4 a 2 de vida: se coge en todos los puntos que se ven", function()
	local W = world()
	local rock = W.mineral("Lapislázuli", 4, 2)
	H.run(4)
	H.eq(W.wear.visual(rock):GetAttribute("Desgaste"), 3, "etapa dibujada")
	for _, finger in { false, true } do
		local lost, total, _, first = compare(W, rock, 12, 1, finger, 24)
		H.truthy(total > 60, "se ve: " .. total)
		H.eq(lost, 0, string.format("dedo=%s: perdidos de %d, el primero en %s", tostring(finger), total, tostring(first)))
	end
end)

H.case("peridoto de la capa 3 entero: el aire de encima no es roca", function()
	local W = world()
	local rock = W.mineral("Peridoto", 3, 12)
	H.run(4)
	for _, finger in { false, true } do -- el dedo tapa 20 px a su alrededor
		local lost, total, air, first, far = compare(W, rock, 6, 2, finger, if finger then 30 else 24)
		H.eq(lost, 0, string.format("dedo=%s: perdidos de %d, el primero en %s", tostring(finger), total, tostring(first)))
		H.eq(air, 0, string.format("dedo=%s: puntos de aire, el primero en %s", tostring(finger), tostring(far)))
	end
end)

H.case("rubí de la capa 4 que pasa de 12 a 2 con su figura aún sin esculpir: manda la que se ve", function()
	local W = world()
	local rock = W.mineral("Rubí", 4, 12)
	H.run(0.7)
	local before = W.wear.visual(rock)
	H.eq(before ~= rock and before:GetAttribute("Desgaste"), 0, "entera")
	local whole = W.wear.topY(rock)
	rock:SetAttribute("HP", 2)
	H.eq(W.wear.visual(rock), before, "todavía se ve la de antes")
	H.eq(W.wear.topY(rock), whole, "y su altura no cambia")
	for _, finger in { false, true } do
		local lost, total, _, first = compare(W, rock, 14, 1, finger, 28)
		H.eq(lost, 0, string.format("dedo=%s: perdidos de %d, el primero en %s", tostring(finger), total, tostring(first)))
	end
	H.run(6)
	H.eq(W.wear.visual(rock):GetAttribute("Desgaste"), 3, "ya ha cambiado")
	H.truthy(W.wear.topY(rock) < whole * 0.75, "ahora sí baja")
	local lost, total = compare(W, rock, 14, 1, false, 28)
	H.eq(lost, 0, "perdidos de " .. total)
end)

H.case("pierde vida a más de 220 studs: al volver se ve gastada sin esperar a otro golpe", function()
	local W = world()
	local rock = W.mineral("Rubí", 4, 12)
	H.run(6)
	W.root.Position = V(0, 3, 260)
	H.run(1)
	rock:SetAttribute("HP", 2)
	H.run(1)
	H.eq(W.wear.stage(rock), 0, "de lejos no se calcula")
	W.root.Position = V(0, 3, 8)
	H.run(1.5)
	H.eq(W.wear.stage(rock), 3, "etapa al volver")
	H.run(3)
	H.eq(W.wear.visual(rock):GetAttribute("Desgaste"), 3, "y la figura que se ve")
end)

H.case("cada mineral, en capas y etapas alternas: no se pierde nada y no se coge el aire", function()
	local n = 0
	for zone, field in world().fields do
		if n >= 60 then break end
		for tier, def in field.rocks do
			local W = world()
			local rock = W.mineral(def.id, (zone + tier) % 6 + 1, ({ 12, 8, 5, 2 })[(zone + tier * 3) % 4 + 1])
			H.run(4)
			local lost, total, air, first, far = compare(W, rock, 10, 3, n % 2 == 1, 30)
			H.truthy(total > 8, def.id .. " se ve: " .. total)
			H.eq(lost, 0, string.format("%s: perdidos de %d, el primero en %s", def.id, total, tostring(first)))
			H.eq(air, 0, string.format("%s: aire a más de 30 px de la figura, el primero en %s", def.id, tostring(far)))
			n += 1
		end
	end
	H.truthy(n >= 60, "minerales mirados: " .. n)
end)

-- Punto de la pantalla en el que se ve `rock` y ninguna de las demás.
local function spot(W, rock, others)
	local pixels = seen(W, rock, 10)
	for _, other in others do
		for k in seen(W, other, 10) do pixels[k] = nil end
	end
	local best, x, y = -1, nil, nil
	for k in pixels do -- el más rodeado de ella misma
		local a, b = string.match(k, "(.+):(.+)")
		a, b = tonumber(a), tonumber(b)
		local n = 0
		for i = -2, 2 do
			for j = -2, 2 do if pixels[(a + i * 10) .. ":" .. (b + j * 10)] then n += 1 end end
		end
		if n > best then best, x, y = n, a, b end
	end
	return x, y
end

H.case("dos rocas, una detrás de otra: cada una en lo que se ve de ella, y entre las dos nada", function()
	for _, finger in { false, true } do
		local W = world()
		local near, back = W.mineral("Peridoto", 3, 2, V(-1, 0, 3)), W.mineral("Rubí", 4, 12, V(1.5, 0, -6))
		H.run(6)
		local x, y = spot(W, near, {})
		H.eq(W.point.roca(x, y, finger), near, "la de delante")
		x, y = spot(W, back, { near })
		H.eq(W.point.roca(x, y, finger), back, "la de detrás, aunque las piezas invisibles de la otra estén delante")
		local sx, sy = W.screen(V(-9, 0, 2))
		H.eq(W.point.roca(sx, sy, finger), nil, "el suelo de al lado")
	end
end)

H.case("lo que lleva puesto cuenta: el punto débil da el suyo y el hielo es la roca, aunque una pieza invisible esté delante", function()
	local W = world()
	local rock = W.mineral("Peridoto", 3, 12)
	H.run(4)
	local high = V(0, rock:GetAttribute("Height") * 0.9, 1)
	local hidden = nil
	for _, d in rock:GetDescendants() do if d:IsA("BasePart") and d.LocalTransparencyModifier == 1 then hidden = d end end
	H.truthy(hidden, "hay piezas tapadas")
	hidden.Position, hidden.Size = high + V(0, 0, 2), V(2, 2, 1)
	local weak = Instance.new("Part", rock)
	weak.Name, weak.Size, weak.Position = "Weak", V(1.9, 1.9, 1.9), high
	local x, y = W.screen(high)
	local got, isWeak = W.point.roca(x, y, false)
	H.eq(got, rock, "roca del punto débil")
	H.eq(isWeak, true, "punto débil")
	weak.Name = "IceShell"
	got, isWeak = W.point.roca(x, y, false)
	H.eq(got, rock, "roca del hielo")
	H.eq(isWeak, false, "el hielo no es punto débil")
	weak:Destroy()
	H.eq(W.point.roca(x, y, false), nil, "sin nada puesto, eso es aire")
	local vein = Instance.new("Model", rock)
	vein.Name = "Veta"
	local needle = Instance.new("Part", vein)
	needle.Name, needle.Size, needle.Position = "Aguja", V(1, 3, 1), high
	H.eq(W.point.roca(x, y, false), rock, "la aguja de una veta es la roca")
	W.wear.jolt(rock, V(0, 3, 9), 1)
	rock:SetAttribute("HP", 2)
	H.run(4)
	H.eq(needle.LocalTransparencyModifier, 0, "y se sigue viendo con la figura puesta y gastada")
end)

H.case("una geoda delante de la figura se queda la pulsación; detrás, no", function()
	for _, finger in { false, true } do
		local W = world()
		local rock = W.mineral("Rubí", 4, 12)
		H.run(4)
		local x, y = spot(W, rock, {})
		local ray = W.camera:ScreenPointToRay(x, y)
		local geode = W.part({ name = "Body", size = V(3, 3, 1), at = ray.Origin + ray.Direction * 9 })
		geode:AddTag("GachaMachine")
		H.eq(W.point.roca(x, y, finger), nil, "delante: no se pica")
		H.eq(W.point.ajeno({ Position = V(x, y, 0) }), true, "delante: es suya")
		geode.Position = ray.Origin + ray.Direction * 30
		H.eq(W.point.roca(x, y, finger), rock, "detrás: se pica la roca")
		H.eq(W.point.ajeno({ Position = V(x, y, 0) }), false, "detrás: no es suya")
	end
end)

H.case("señalar no vuelve a esculpir nada: usa los triángulos que ya están hechos", function()
	local W = world()
	local rock = W.mineral("Rubí", 4, 12)
	H.run(8)
	local real, times = W.shapes.hacer, 0
	W.shapes.hacer = function(...) times += 1 return real(...) end
	for x = 540, 660, 20 do W.point.roca(x, 420, false) W.point.roca(x, 420, true) end
	H.eq(times, 0, "figuras calculadas al señalar")
	H.truthy(W.point.roca(600, 420, false) == rock, "y se coge")
	W.shapes.hacer = real
end)

H.finish("Contorno")
