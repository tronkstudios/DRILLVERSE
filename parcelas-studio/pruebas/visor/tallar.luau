------------------------------------------------------------------ Sólidos (CSG) para el doble de Roblox
-- Árbol BSP de toda la vida: cada sólido es una lista de polígonos convexos con su plano. Sirve para ver de
-- verdad lo que Roblox tallaría con UnionAsync, SubtractAsync e IntersectAsync, con su tamaño y su centro.
local CSG = {}
local EPS = 1e-4
local function poly(vs)
	local n = (vs[2] - vs[1]):Cross(vs[3] - vs[1])
	local k = 3
	while n.Magnitude < 1e-10 and k < #vs do
		k += 1
		n = (vs[2] - vs[1]):Cross(vs[k] - vs[1])
	end
	if n.Magnitude < 1e-10 then return nil end
	n = n.Unit
	return { v = vs, n = n, w = n:Dot(vs[1]) }
end
local function flipped(p)
	local vs = {}
	for i = #p.v, 1, -1 do table.insert(vs, p.v[i]) end
	return { v = vs, n = -p.n, w = -p.w }
end
local function split(plane, p, cf, cb, front, back)
	local types, all = {}, 0
	for i, v in p.v do
		local t = plane.n:Dot(v) - plane.w
		local k = t < -EPS and 2 or t > EPS and 1 or 0
		all = bit32.bor(all, k)
		types[i] = k
	end
	if all == 0 then
		table.insert(plane.n:Dot(p.n) > 0 and cf or cb, p)
	elseif all == 1 then
		table.insert(front, p)
	elseif all == 2 then
		table.insert(back, p)
	else
		local f, b = {}, {}
		for i, vi in p.v do
			local j = i % #p.v + 1
			local ti, tj, vj = types[i], types[j], p.v[j]
			if ti ~= 2 then table.insert(f, vi) end
			if ti ~= 1 then table.insert(b, vi) end
			if bit32.bor(ti, tj) == 3 then
				local t = (plane.w - plane.n:Dot(vi)) / plane.n:Dot(vj - vi)
				local m = vi:Lerp(vj, t)
				table.insert(f, m)
				table.insert(b, m)
			end
		end
		if #f >= 3 then table.insert(front, { v = f, n = p.n, w = p.w }) end
		if #b >= 3 then table.insert(back, { v = b, n = p.n, w = p.w }) end
	end
end
local Node = {}
Node.__index = Node
local function newNode(polys)
	local n = setmetatable({ polys = {} }, Node)
	if polys then n:build(polys) end
	return n
end
function Node:build(polys)
	local stack = { { self, polys } }
	while #stack > 0 do
		local item = table.remove(stack)
		local node, list = item[1], item[2]
		if #list > 0 then
			if not node.plane then node.plane = { n = list[1].n, w = list[1].w } end
			local front, back = {}, {}
			for _, p in list do split(node.plane, p, node.polys, node.polys, front, back) end
			if #front > 0 then node.front = node.front or newNode() table.insert(stack, { node.front, front }) end
			if #back > 0 then node.back = node.back or newNode() table.insert(stack, { node.back, back }) end
		end
	end
end
function Node:invert()
	for i, p in self.polys do self.polys[i] = flipped(p) end
	if self.plane then self.plane = { n = -self.plane.n, w = -self.plane.w } end
	if self.front then self.front:invert() end
	if self.back then self.back:invert() end
	self.front, self.back = self.back, self.front
end
function Node:clipPolygons(polys)
	if not self.plane then return table.clone(polys) end
	local front, back = {}, {}
	for _, p in polys do split(self.plane, p, front, back, front, back) end
	if self.front then front = self.front:clipPolygons(front) end
	if self.back then back = self.back:clipPolygons(back) else back = {} end
	for _, p in back do table.insert(front, p) end
	return front
end
function Node:clipTo(other)
	self.polys = other:clipPolygons(self.polys)
	if self.front then self.front:clipTo(other) end
	if self.back then self.back:clipTo(other) end
end
function Node:all(out)
	out = out or {}
	for _, p in self.polys do table.insert(out, p) end
	if self.front then self.front:all(out) end
	if self.back then self.back:all(out) end
	return out
end
function CSG.union(A, B)
	local a, b = newNode(A), newNode(B)
	a:clipTo(b) b:clipTo(a) b:invert() b:clipTo(a) b:invert() a:build(b:all())
	return a:all()
end
function CSG.subtract(A, B)
	local a, b = newNode(A), newNode(B)
	a:invert() a:clipTo(b) b:clipTo(a) b:invert() b:clipTo(a) b:invert() a:build(b:all()) a:invert()
	return a:all()
end
function CSG.intersect(A, B)
	local a, b = newNode(A), newNode(B)
	a:invert() b:clipTo(a) b:invert() a:clipTo(b) b:clipTo(a) a:build(b:all()) a:invert()
	return a:all()
end
-- Caras (hacia fuera) de una pieza en coordenadas del mundo.
local function faces(part)
	local s, cf = part.Size / 2, part.CFrame
	local out = {}
	local function add(list)
		local vs, mid = {}, V(0, 0, 0)
		for i, v in list do vs[i] = cf * V(v[1] * s.X, v[2] * s.Y, v[3] * s.Z) mid += vs[i] end
		local p = poly(vs)
		if p then
			if p.n:Dot(mid / #vs - cf.Position) < 0 then p = flipped(p) end
			table.insert(out, p)
		end
	end
	local malla = rawget(part, "_malla")
	if malla then
		for _, t in malla do
			local vs = {}
			for i, v in t do vs[i] = cf * V(v.X * s.X * 2, v.Y * s.Y * 2, v.Z * s.Z * 2) end
			local p = poly(vs)
			if p then table.insert(out, p) end
		end
		return out
	end
	local shape = part.ClassName == "WedgePart" and "Wedge" or part.ClassName == "CornerWedgePart" and "CornerWedge" or (part.Shape and part.Shape.Name) or "Block"
	if shape == "Cylinder" then
		local d = math.min(s.Y, s.Z)
		s = V(s.X, d, d)
		local N, right, left = 24, {}, {}
		for i = 0, N - 1 do
			local a, b = i / N * math.pi * 2, (i + 1) / N * math.pi * 2
			table.insert(right, { 1, math.cos(a), math.sin(a) })
			table.insert(left, { -1, math.cos(a), math.sin(a) })
			add({ { -1, math.cos(a), math.sin(a) }, { -1, math.cos(b), math.sin(b) }, { 1, math.cos(b), math.sin(b) }, { 1, math.cos(a), math.sin(a) } })
		end
		add(right) add(left)
	elseif shape == "Ball" then
		local d = math.min(s.X, s.Y, s.Z)
		s = V(d, d, d)
		local N, K = 16, 10
		local function at(i, j) local a, b = i / N * math.pi * 2, j / K * math.pi return { math.sin(b) * math.cos(a), math.cos(b), math.sin(b) * math.sin(a) } end
		for i = 0, N - 1 do for j = 0, K - 1 do
			if j == 0 then add({ at(i, 0), at(i, 1), at(i + 1, 1) }) elseif j == K - 1 then add({ at(i, j), at(i, K), at(i + 1, j) }) else add({ at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1) }) end
		end end
	elseif shape == "Wedge" then
		add({ { -1, -1, -1 }, { 1, -1, -1 }, { 1, -1, 1 }, { -1, -1, 1 } }) add({ { -1, -1, 1 }, { 1, -1, 1 }, { 1, 1, 1 }, { -1, 1, 1 } })
		add({ { -1, -1, -1 }, { -1, 1, 1 }, { 1, 1, 1 }, { 1, -1, -1 } }) add({ { -1, -1, -1 }, { -1, -1, 1 }, { -1, 1, 1 } }) add({ { 1, -1, -1 }, { 1, 1, 1 }, { 1, -1, 1 } })
	elseif shape == "CornerWedge" then
		add({ { -1, -1, -1 }, { 1, -1, -1 }, { 1, -1, 1 }, { -1, -1, 1 } }) add({ { -1, -1, -1 }, { 1, 1, -1 }, { 1, -1, -1 } }) add({ { 1, -1, -1 }, { 1, 1, -1 }, { 1, -1, 1 } })
		add({ { 1, -1, 1 }, { 1, 1, -1 }, { -1, -1, 1 } }) add({ { -1, -1, 1 }, { 1, 1, -1 }, { -1, -1, -1 } })
	else
		for _, k in { -1, 1 } do
			add({ { k, -1, -1 }, { k, 1, -1 }, { k, 1, 1 }, { k, -1, 1 } }) add({ { -1, k, -1 }, { 1, k, -1 }, { 1, k, 1 }, { -1, k, 1 } }) add({ { -1, -1, k }, { 1, -1, k }, { 1, 1, k }, { -1, 1, k } })
		end
	end
	return out
end
CSG.faces = faces
local mallas = 0
local function solid(base, polys)
	assert(#polys > 0, "la talla se queda en nada")
	local inv = base.CFrame:Inverse()
	local lo, hi = V(math.huge, math.huge, math.huge), V(-math.huge, -math.huge, -math.huge)
	for _, p in polys do for _, v in p.v do local q = inv * v lo, hi = lo:Min(q), hi:Max(q) end end
	local size, mid = hi - lo, (lo + hi) / 2
	local part = make("UnionOperation")
	rawset(part, "Name", "Union")
	for k, v in base._p do part._p[k] = v end
	part._p.Shape = nil
	part._p.Size = size
	part._p.CFrame = base.CFrame * CFrame.new(mid)
	local tris = {}
	for _, p in polys do
		local q = {}
		for i, v in p.v do local o = inv * v q[i] = V((o.X - mid.X) / size.X, (o.Y - mid.Y) / size.Y, (o.Z - mid.Z) / size.Z) end
		for i = 2, #q - 1 do table.insert(tris, { q[1], q[i], q[i + 1] }) end
	end
	mallas += 1
	rawset(part, "_malla", tris)
	rawset(part, "_idMalla", "m" .. mallas)
	return part
end
local function operation(name)
	return function(self, others)
		local polys = faces(self)
		for _, other in others do
			polys = CSG[name](polys, faces(other))
		end
		return solid(self, polys)
	end
end
I.SubtractAsync, I.UnionAsync, I.IntersectAsync = operation("subtract"), operation("union"), operation("intersect")
