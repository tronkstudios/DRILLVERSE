-- Verificador del mapa y de los modelos: ni caras solapadas, ni objetos metidos unos en
-- otros, ni piezas flotando. Se pasa antes de cada commit que toque mapa o modelos:
--   local Check = require(game.ServerScriptService.Server.Services.MapCheck)
--   print(Check.report(Check.map()))            -- el mapa entero, resumido por zona
--   print(Check.model(modelo))                  -- nº de trozos sueltos de un modelo
-- Flotante = pieza que no llega al suelo tocando otras piezas (hueco mayor que GAP).
-- Solape = dos objetos (modelos con el atributo Objeto) que se meten más de DEEP.
-- Lo que flota a propósito (nubes, la base de una isla...) lleva el atributo AllowFloating: se
-- cuenta como excepción y vale de suelo para lo que se apoya en ello.
local Settle = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Settle)

local GAP = 0.2     -- hueco que se perdona entre una pieza y su apoyo
local DEEP = 0.45   -- cuánto puede rozar un objeto con otro
local SUNK = 0.85   -- parte de una pieza dentro del suelo a partir de la cual está hundida
local CELL = 14

local Check = {}

local function up(part, name)
	local at, found = part, nil
	while at and at ~= workspace do
		if at:GetAttribute(name) then
			found = at
		end
		at = at.Parent
	end
	return found
end

local function collect(root)
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Size.Magnitude > 0.2 then
			local cf, half = d.CFrame, d.Size / 2
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local reach = Vector3.new(
				math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
				math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z,
				math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
			)
			local straight = math.max(math.abs(r.X), math.abs(r.Y), math.abs(r.Z)) > 0.9999 and math.max(math.abs(u.X), math.abs(u.Y), math.abs(u.Z)) > 0.9999
			table.insert(list, { part = d, p = cf.Position, reach = reach, half = half, axes = { r, u, l }, straight = straight, base = d.Name == "Ground" or d.Name == "Beach" or d.Name == "Water" })
		end
	end
	return list
end

-- Cuánto se meten dos piezas (negativo = hueco entre ellas). Ejes separadores.
local function depth(a, b)
	local diff = b.p - a.p
	local best = math.min(a.reach.X + b.reach.X - math.abs(diff.X), a.reach.Y + b.reach.Y - math.abs(diff.Y), a.reach.Z + b.reach.Z - math.abs(diff.Z))
	if best < -GAP or (a.straight and b.straight) then
		return best
	end
	local function test(axis)
		local size = axis.Magnitude
		if size < 0.01 then
			return
		end
		axis /= size
		local reach = 0
		for _, o in { a, b } do
			local h = o.half
			reach += math.abs(o.axes[1]:Dot(axis)) * h.X + math.abs(o.axes[2]:Dot(axis)) * h.Y + math.abs(o.axes[3]:Dot(axis)) * h.Z
		end
		best = math.min(best, reach - math.abs(diff:Dot(axis)))
	end
	for i = 1, 3 do
		test(a.axes[i])
		test(b.axes[i])
		for j = 1, 3 do
			test(a.axes[i]:Cross(b.axes[j]))
		end
	end
	return best
end

-- Recorre los pares de piezas que se tocan o casi: fn(i, j, cuánto se meten).
local function pairsOf(list, fn)
	local cells, big = {}, {}
	local done = 0
	local function breathe()
		done += 1
		if done % 1500 == 0 then
			task.wait()
		end
	end
	local function visit(i, j)
		local d = depth(list[i], list[j])
		if d >= -GAP then
			fn(i, j, d)
		end
	end
	for i, a in list do
		breathe()
		if a.reach.X > 45 or a.reach.Z > 45 then -- losas enormes: contra todas
			table.insert(big, i)
			continue
		end
		local lo, hi = a.p - a.reach - Vector3.one * GAP, a.p + a.reach + Vector3.one * GAP
		local seen = {}
		for x = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
			for y = math.floor(lo.Y / CELL), math.floor(hi.Y / CELL) do
				for z = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
					local key = (x + 500) * 4000000 + (y + 100) * 2000 + z + 1000
					local cell = cells[key]
					if not cell then
						cells[key] = { i }
					else
						for _, j in cell do
							if not seen[j] then
								seen[j] = true
								visit(i, j)
							end
						end
						table.insert(cell, i)
					end
				end
			end
		end
	end
	for k, i in big do
		for j in list do
			local other = list[j]
			if j ~= i and not ((other.reach.X > 45 or other.reach.Z > 45) and j < i) then
				visit(i, j)
			end
		end
		if k % 4 == 0 then
			task.wait()
		end
	end
end

-- Lo más cercano a un grupo suelto: « a 0.5 de Valla/Part».
local function nearest(list, group)
	local mine = {}
	for _, i in group do
		mine[list[i].part] = true
	end
	for _, gap in { 0.5, 1, 2, 4 } do
		for k = 1, math.min(#group, 80) do
			local part = list[group[k]].part
			for _, other in workspace:GetPartBoundsInBox(part.CFrame, part.Size + Vector3.one * gap * 2) do
				if not mine[other] then
					local p, s = other.Position, part.Size
					return string.format(" [%.1fx%.1fx%.1f] a %.1f de %s (%.1f, %.1f, %.1f)", s.X, s.Y, s.Z, gap, other.Name, p.X, p.Y, p.Z)
				end
			end
		end
	end
	return " lejos de todo"
end

-- Analiza root. Devuelve { [zona] = { solapes, flotantes, hundidas, excepciones, casos } }.
-- grounds: carpetas de fuera de root cuyo suelo y agua valen de apoyo (p. ej. el mar de workspace.Map
-- para la zona de mechas). Sus piezas no se cuentan ni se informan.
function Check.run(root, grounds)
	local list = collect(root)
	for _, extra in grounds or {} do
		for _, a in collect(extra) do
			if a.base then
				a.outside = true
				table.insert(list, a)
			end
		end
	end
	local links, objects = {}, {}
	local zones = {}
	local outsideZone = { solapes = 0, flotantes = 0, hundidas = 0, excepciones = 0, casos = {} }
	local function zone(part)
		if not part:IsDescendantOf(root) then
			return outsideZone
		end
		local at = part
		while at.Parent ~= root do
			at = at.Parent
		end
		zones[at.Name] = zones[at.Name] or { solapes = 0, flotantes = 0, hundidas = 0, excepciones = 0, casos = {} }
		return zones[at.Name]
	end
	local function case(z, text, part, other)
		if #z.casos < 100000 then
			local p = part.Position
			local owner = up(part, "Objeto")
			table.insert(z.casos, string.format("%s %s%s (%.0f, %.0f, %.0f)%s", text, owner and owner.Name .. "/" or "", part.Name, p.X, p.Y, p.Z, other and " con " .. (up(other, "Objeto") or other).Name or ""))
		end
	end
	for i, a in list do
		links[i] = {}
		objects[i] = up(a.part, "Objeto")
		zone(a.part)
	end
	local clash = {}
	pairsOf(list, function(i, j, d)
		table.insert(links[i], j)
		table.insert(links[j], i)
		local a, b = list[i], list[j]
		local oa, ob = objects[i], objects[j]
		if d > DEEP and oa and ob and oa ~= ob then
			clash[oa] = clash[oa] or {}
			if not clash[oa][ob] and not (clash[ob] and clash[ob][oa]) then
				clash[oa][ob] = true
				local z = zone(a.part)
				z.solapes += 1
				case(z, "solape", a.part, b.part)
			end
		end
		-- Pieza casi entera dentro de una losa del suelo.
		for _, o in { { a, b, oa }, { b, a, ob } } do
			local piece, slab = o[1], o[2]
			if o[3] and slab.base and slab.part.Name ~= "Water" and slab.straight and piece.part.CanCollide then
				local diff = piece.p - slab.p
				local inside = slab.reach.X - math.abs(diff.X) > 0 and slab.reach.Z - math.abs(diff.Z) > 0
				local under = (slab.p.Y + slab.reach.Y - (piece.p.Y - piece.reach.Y)) / (piece.reach.Y * 2)
				if inside and under > SUNK and diff.Y > -slab.reach.Y then
					local z = zone(piece.part)
					z.hundidas += 1
					case(z, "hundida", piece.part)
				end
			end
		end
	end)
	-- Desde el suelo, todo lo que se alcanza tocando.
	local reached, queue = {}, {}
	for i, a in list do
		local allowed = not a.base and up(a.part, "AllowFloating")
		if allowed then
			zone(a.part).excepciones += 1
		end
		if a.base or allowed then
			reached[i] = true
			table.insert(queue, i)
		end
	end
	local head = 1
	while queue[head] do
		for _, j in links[queue[head]] do
			if not reached[j] then
				reached[j] = true
				table.insert(queue, j)
			end
		end
		head += 1
	end
	for i, a in list do -- un caso por grupo suelto
		if not reached[i] then
			local group, at = { i }, 1
			reached[i] = true
			while group[at] do
				for _, j in links[group[at]] do
					if not reached[j] then
						reached[j] = true
						table.insert(group, j)
					end
				end
				at += 1
			end
			local z = zone(a.part)
			z.flotantes += #group
			case(z, "flota (" .. #group .. " piezas" .. nearest(list, group) .. ")", a.part)
		end
	end
	return zones
end

function Check.map()
	return Check.run(workspace.Map)
end

-- Resumen en una línea y, debajo, una línea por zona con algo que mirar.
function Check.report(zones)
	local total = { solapes = 0, flotantes = 0, hundidas = 0, excepciones = 0 }
	local lines = {}
	for name, z in zones do
		for key in total do
			total[key] += z[key]
		end
		if z.solapes + z.flotantes + z.hundidas > 0 then
			table.insert(lines, string.format("%s: %d solapes, %d flotantes, %d hundidas\n    %s", name, z.solapes, z.flotantes, z.hundidas, table.concat(z.casos, "\n    ")))
		end
	end
	table.sort(lines)
	local faces = Settle.check(workspace.Map)
	table.insert(lines, 1, string.format("Solapes: %d (caras que parpadean: %d) · Flotantes: %d · Hundidas: %d · Excepciones: %d", total.solapes, faces, total.flotantes, total.hundidas, total.excepciones))
	return table.concat(lines, "\n")
end

-- Trozos separados de un modelo suelto (1 = todo unido) y las piezas fuera del mayor.
function Check.model(model)
	local list = collect(model)
	local parent = {}
	for i in list do
		parent[i] = i
	end
	local function find(i)
		while parent[i] ~= i do
			parent[i] = parent[parent[i]]
			i = parent[i]
		end
		return i
	end
	pairsOf(list, function(i, j)
		parent[find(i)] = find(j)
	end)
	local size, names = {}, {}
	for i in list do
		size[find(i)] = (size[find(i)] or 0) + 1
	end
	local groups, main = 0, nil
	for root, n in size do
		groups += 1
		if not main or n > size[main] then
			main = root
		end
	end
	for i, a in list do
		if find(i) ~= main and not up(a.part, "AllowFloating") then
			table.insert(names, a.part.Name)
		end
	end
	return groups, names
end

return Check
