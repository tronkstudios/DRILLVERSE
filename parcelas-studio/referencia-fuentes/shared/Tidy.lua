-- Quita el parpadeo de caras (z-fighting) de un modelo recién construido moviendo lo
-- mínimo: si dos bloques tienen caras en el mismo plano, mirando al mismo lado y
-- solapadas, la pequeña sobresale lo justo (0,07) para dejar de coincidir.
-- Usa el mismo criterio que Shared.Settle (mismo plano = menos de 0,05; solape de 0,08),
-- así que después de Tidy.fix, Settle.check da 0 y Settle.fix no deforma nada.
--   Tidy.fix(modelo) -> pares que quedan (debe ser 0). Llamar antes de soldar o animar.
local Tidy = {}

local SAME_PLANE = 0.056 -- un poco más estricto que Settle (0,05) para no quedar en el límite
local MIN_OVERLAP = 0.07 -- Settle usa 0,08
local MARGIN = 0.08
local PASSES = 30

local function dot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

local function read(part)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = part.CFrame:GetComponents()
	local size = part.Size
	return {
		part = part, p = { x, y, z }, h = { size.X / 2, size.Y / 2, size.Z / 2 },
		axes = { { r00, r10, r20 }, { r01, r11, r21 }, { r02, r12, r22 } },
	}
end

local function facesOf(objects)
	local faces = {}
	for index, o in objects do
		for a = 1, 3 do
			local u, v = a % 3 + 1, (a + 1) % 3 + 1
			for sign = -1, 1, 2 do
				local n = { o.axes[a][1] * sign, o.axes[a][2] * sign, o.axes[a][3] * sign }
				local c = { o.p[1] + n[1] * o.h[a], o.p[2] + n[2] * o.h[a], o.p[3] + n[3] * o.h[a] }
				table.insert(faces, {
					index = index, axis = a, sign = sign, n = n, d = dot(n, c), c = c,
					u = o.axes[u], v = o.axes[v], hu = o.h[u], hv = o.h[v], area = o.h[u] * o.h[v],
				})
			end
		end
	end
	return faces
end

local function overlap(a, b)
	local diff = { b.c[1] - a.c[1], b.c[2] - a.c[2], b.c[3] - a.c[3] }
	for _, axis in { a.u, a.v, b.u, b.v } do
		local reach = a.hu * math.abs(dot(a.u, axis)) + a.hv * math.abs(dot(a.v, axis)) + b.hu * math.abs(dot(b.u, axis)) + b.hv * math.abs(dot(b.v, axis))
		if reach - math.abs(dot(diff, axis)) < MIN_OVERLAP then
			return false
		end
	end
	return true
end

local function findPairs(objects)
	local buckets = {}
	for _, f in facesOf(objects) do
		local key = string.format("%.2f,%.2f,%.2f", f.n[1] + 0.0001, f.n[2] + 0.0001, f.n[3] + 0.0001)
		buckets[key] = buckets[key] or {}
		table.insert(buckets[key], f)
	end
	local found = {}
	for _, list in buckets do
		table.sort(list, function(a, b)
			return a.d < b.d
		end)
		for i = 1, #list do
			local a = list[i]
			for j = i + 1, #list do
				local b = list[j]
				if b.d - a.d >= SAME_PLANE then
					break
				end
				if a.index ~= b.index and overlap(a, b) then
					table.insert(found, { a, b })
				end
			end
		end
	end
	return found
end

function Tidy.fix(model)
	local objects = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(objects, read(part))
		end
	end
	local touched = {}
	local left = 0
	for pass = 1, PASSES + 1 do
		local found = findPairs(objects)
		left = #found
		if left == 0 or pass > PASSES then
			break
		end
		local moves = {}
		for _, pair in found do
			local a, b = pair[1], pair[2]
			local small, other = a, b
			if b.area < a.area - 0.001 or (math.abs(a.area - b.area) <= 0.001 and b.index > a.index) then
				small, other = b, a
			end
			local key = small.index * 10 + small.axis * 2 + (small.sign > 0 and 1 or 0)
			local grow = MARGIN - (small.d - other.d)
			if not moves[key] or moves[key].grow < grow then
				moves[key] = { face = small, grow = grow }
			end
		end
		for _, move in moves do
			local f, grow = move.face, move.grow
			local o = objects[f.index]
			o.h[f.axis] += grow / 2
			for k = 1, 3 do
				o.p[k] += f.n[k] * grow / 2
			end
			touched[o] = true
		end
	end
	for o in touched do
		local old = o.part.CFrame
		o.part.Size = Vector3.new(o.h[1] * 2, o.h[2] * 2, o.h[3] * 2)
		o.part.CFrame = old.Rotation + Vector3.new(o.p[1], o.p[2], o.p[3])
	end
	return left
end

return Tidy
