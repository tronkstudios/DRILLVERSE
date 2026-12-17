-- Evita el parpadeo de caras (z-fighting): busca pares de bloques con caras en el
-- mismo plano, mirando al mismo lado y solapadas, y hace sobresalir un poco la pequeña.
--   Settle.check(raíz)  -> nº de pares y lista con ejemplos (no toca nada)
--   Settle.fix(raíz)    -> corrige y devuelve los pares que quedan (debe ser 0)
-- Comprobar el mapa: print(require(game.ReplicatedStorage.Shared.Settle).check(workspace.Map))
local Settle = {}

local STEP = 0.12      -- cuánto sobresale la pieza corregida
local SAME_PLANE = 0.05 -- más cerca que esto se considera el mismo plano
local MIN_OVERLAP = 0.08
local CELL = 24
local PASSES = 14

local AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }

local function partsOf(root)
	local list = {}
	local function add(p)
		if p:IsA("BasePart") and p.Transparency < 1 then
			table.insert(list, p)
		end
	end
	if typeof(root) == "table" then
		for _, p in root do
			add(p)
		end
		return list
	end
	add(root)
	for _, d in root:GetDescendants() do
		add(d)
	end
	return list
end

-- Caras de un bloque: normal, distancia al origen, centro y medias medidas.
local function facesOf(part, index, out)
	local cf, half = part.CFrame, part.Size / 2
	local h = { half.X, half.Y, half.Z }
	local dirs = { cf.RightVector, cf.UpVector, -cf.LookVector }
	local tile = part.Name == "Tile" -- de las baldosas solo se ve la cara de arriba
	for a = tile and 2 or 1, tile and 2 or 3 do
		local u, v = a % 3 + 1, (a + 1) % 3 + 1
		for sign = tile and 1 or -1, 1, 2 do
			local n = dirs[a] * sign
			local center = cf.Position + n * h[a]
			table.insert(out, {
				part = part, index = index, axis = a, sign = sign, n = n, d = n:Dot(center), c = center,
				u = dirs[u], v = dirs[v], hu = h[u], hv = h[v], area = h[u] * h[v],
			})
		end
	end
end

-- ¿Se solapan dos rectángulos del mismo plano? (ejes separadores)
local function overlap(a, b)
	local diff = b.c - a.c
	for _, axis in { a.u, a.v, b.u, b.v } do
		local reach = a.hu * math.abs(a.u:Dot(axis)) + a.hv * math.abs(a.v:Dot(axis)) + b.hu * math.abs(b.u:Dot(axis)) + b.hv * math.abs(b.v:Dot(axis))
		if reach - math.abs(diff:Dot(axis)) < MIN_OVERLAP then
			return false
		end
	end
	return true
end

-- Con muchas piezas (el mapa entero) cede cada ~40 ms para no agotar el tiempo de
-- un script del servidor; con pocas (un modelo) va de un tirón.
local YIELD_FROM = 1500
local function breather(count: number)
	if count < YIELD_FROM then
		return function() end
	end
	local last = os.clock()
	return function()
		if os.clock() - last > 0.04 then
			task.wait()
			last = os.clock()
		end
	end
end

local function findPairs(parts)
	local breathe = breather(#parts)
	local planes = {}
	local faces = {}
	for i, part in parts do
		facesOf(part, i, faces)
		breathe()
	end
	for _, f in faces do
		local key = string.format("%.2f,%.2f,%.2f", f.n.X + 0.0001, f.n.Y + 0.0001, f.n.Z + 0.0001)
		local byDistance = planes[key]
		if not byDistance then
			byDistance = {}
			planes[key] = byDistance
		end
		local slot = math.floor(f.d / 0.25)
		byDistance[slot] = byDistance[slot] or {}
		table.insert(byDistance[slot], f)
	end
	local found = {}
	local function test(a, b)
		if a.part ~= b.part and math.abs(a.d - b.d) < SAME_PLANE and overlap(a, b) then
			table.insert(found, { a, b })
		end
	end
	for _, byDistance in planes do
		for slot, list in byDistance do
			-- Dentro de cada plano, una cuadrícula para comparar solo las cercanas.
			local cells, big, seen = {}, {}, {}
			local nextList = byDistance[slot + 1] or {}
			local function insert(f, mine)
				breathe()
				if f.hu + f.hv > CELL * 3 then
					table.insert(big, { f, mine })
					return
				end
				local r = math.max(f.hu, f.hv) * 1.42
				for x = math.floor((f.c.X - r) / CELL), math.floor((f.c.X + r) / CELL) do
					for y = math.floor((f.c.Y - r) / CELL), math.floor((f.c.Y + r) / CELL) do
						for z = math.floor((f.c.Z - r) / CELL), math.floor((f.c.Z + r) / CELL) do
							local key = x * 73856093 + y * 19349663 + z * 83492791
							cells[key] = cells[key] or {}
							table.insert(cells[key], { f, mine })
						end
					end
				end
			end
			for _, f in list do
				insert(f, true)
			end
			for _, f in nextList do
				insert(f, false)
			end
			local function pair(a, b)
				breathe()
				if not (a[2] or b[2]) or a[1].part == b[1].part then
					return
				end
				local i, j = a[1].index, b[1].index
				local id = i < j and i * 100000 + j or j * 100000 + i
				if not seen[id] then
					seen[id] = true
					test(a[1], b[1])
				end
			end
			for _, cell in cells do
				for i = 1, #cell do
					for j = i + 1, #cell do
						pair(cell[i], cell[j])
					end
				end
			end
			for i, b in big do
				for j = i + 1, #big do
					pair(b, big[j])
				end
				for _, f in list do
					if f.hu + f.hv <= CELL * 3 then
						pair(b, { f, true })
					end
				end
				for _, f in nextList do
					if f.hu + f.hv <= CELL * 3 then
						pair(b, { f, false })
					end
				end
			end
		end
	end
	return found
end

function Settle.check(root)
	local found = findPairs(partsOf(root))
	local samples = {}
	for i = 1, math.min(#found, 12) do
		local a, b = found[i][1], found[i][2]
		table.insert(samples, string.format("%s %s | %s %s | normal %s", a.part.Name, tostring(a.part.Size), b.part.Name, tostring(b.part.Size), tostring(a.n)))
	end
	return #found, samples
end

-- parts: modelo o lista. Solo mueve piezas sin soldar (se llama antes de soldar).
function Settle.fix(root)
	local parts = partsOf(root)
	local found
	for _ = 1, PASSES do
		found = findPairs(parts)
		if #found == 0 then
			return 0
		end
		local moved = {}
		for _, pair in found do
			local a, b = pair[1], pair[2]
			local small = a.area < b.area - 0.001 and a or b.area < a.area - 0.001 and b or (a.index > b.index and a or b)
			moved[small.part] = moved[small.part] or {}
			local id = small.axis * small.sign
			if not moved[small.part][id] then
				moved[small.part][id] = true
				small.part.Size += AXES[small.axis] * STEP
				small.part.CFrame += small.n * STEP / 2
			end
		end
	end
	return #findPairs(parts)
end

return Settle
