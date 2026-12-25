-- 3. CAMINOS NUEVOS a las parcelas 1 y 2: tierra pisada, 10 studs de ancho, con rampa suave donde el monte sube.
-- Se puede repetir: borra y rehace solo su grupo (workspace.Map.CaminosTanda).
local V, C = Vector3.new, CFrame.new
local map = workspace.Map
local S = map.Superficie
local old = map:FindFirstChild("CaminosTanda")
if old then old:Destroy() end
local root = Instance.new("Model")
root.Name = "CaminosTanda"
local WIDTH = 10
local PATH, PATH2, EDGE, SOIL = Color3.fromRGB(176, 140, 98), Color3.fromRGB(166, 130, 90), Color3.fromRGB(132, 100, 68), Color3.fromRGB(104, 78, 56)
local ROADS = {
	{ V(4, 2.12, -97), V(-14, 3.14, -136), V(-52, 4.14, -172), V(-66, 4.3, -177), V(-83, 8.3, -180), V(-93, 8.4, -180) },
	{ V(5, 2.14, -98), V(10, 2.3, -110), V(31, 10.3, -146), V(56, 10.35, -173), V(84, 10.2, -180), V(93, 10.12, -180) },
}
local function part(name, size, cf, color, solid)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CastShadow = name, true, solid == true, false
	p.Material, p.Color = Enum.Material.SmoothPlastic, color
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame = size, cf
	p.Parent = root
	return p
end
-- Suelo que sobresale por encima del camino: se rebaja a trocitos de 4 x 4.
local function lower(x, z, y)
	local cut = 0
	for _, p in S:GetChildren() do
		if p.Name == "Ground" and p:IsA("BasePart") then
			local s = p.Size
			if math.abs(p.CFrame.LookVector.X) > 0.5 then s = V(s.Z, s.Y, s.X) end
			local lo, hi = p.Position - s / 2, p.Position + s / 2
			if hi.Y > y and hi.X > x - 2 + 0.01 and lo.X < x + 2 - 0.01 and hi.Z > z - 2 + 0.01 and lo.Z < z + 2 - 0.01 then
				local function piece(ax, bx, az, bz, top)
					if bx - ax < 0.05 or bz - az < 0.05 or top - lo.Y < 0.05 then return end
					local c = p:Clone()
					c.Size = V(bx - ax, top - lo.Y, bz - az)
					c.CFrame = C((ax + bx) / 2, (lo.Y + top) / 2, (az + bz) / 2)
					c.Parent = S
				end
				local ax, bx, az, bz = math.max(lo.X, x - 2), math.min(hi.X, x + 2), math.max(lo.Z, z - 2), math.min(hi.Z, z + 2)
				piece(lo.X, ax, lo.Z, hi.Z, hi.Y) piece(bx, hi.X, lo.Z, hi.Z, hi.Y)
				piece(ax, bx, lo.Z, az, hi.Y) piece(ax, bx, bz, hi.Z, hi.Y)
				piece(ax, bx, az, bz, y)
				p:Destroy()
				cut += 1
			end
		end
	end
	return cut
end
local tiles, gone, cut = 0, 0, 0
local lowered = {}
for r, road in ROADS do
	for i = 1, #road - 1 do
		local a, b = road[i], road[i + 1]
		-- Fuera las plantas que pisan el camino.
		for _, g in { S.Vegetacion, S.Detalles } do
			for _, d in g:GetChildren() do
				local at = if d:IsA("Model") then d:GetBoundingBox().Position elseif d:IsA("BasePart") then d.Position else nil
				if at then
					local ab, ap = (b - a) * V(1, 0, 1), (at - a) * V(1, 0, 1)
					local t = math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1)
					local reach = if d.Name == "Mata" or d.Name == "Arbusto" then 8 else 17
					if (ap - ab * t).Magnitude < reach and d.Name ~= "Farola" then d:Destroy() gone += 1 end
				end
			end
		end
		local n = math.max(1, math.round((b - a).Magnitude / 4))
		local step = (b - a).Magnitude / n
		for k = 1, n do
			local at = CFrame.lookAt(a:Lerp(b, (k - 0.5) / n), b)
			local y = at.Position.Y
			for side = -2, 2 do -- el terreno que asoma
				local q = (at * C(side * 3, 0, 0)).Position
				local gx, gz = math.floor(q.X / 4) * 4 + 2, math.floor(q.Z / 4) * 4 + 2
				local key = gx .. "/" .. gz
				if not lowered[key] or lowered[key] > y - 0.35 then
					lowered[key] = y - 0.35
					cut += lower(gx, gz, y - 0.35)
				end
			end
			local lift = (i % 2) * 0.015 + r * 0.01
			part("Senda", V(WIDTH, 0.6, step + 0.3), at * C(0, -0.3 + lift, 0), if k % 2 == 0 then PATH else PATH2, true)
			for _, side in { -1, 1 } do
				part("Borde", V(0.7, 0.7, step + 0.3), at * C(side * (WIDTH / 2 + 0.2), -0.25 + lift, 0), EDGE)
			end
			part("Talud", V(WIDTH + 0.6, 6, step + 0.4), at * C(0, -3.62, 0), SOIL, true)
			tiles += 1
		end
		if i > 1 then -- curva redonda
			part("Curva", V(0.6, WIDTH + 0.6, WIDTH + 0.6), C(a.X, a.Y - 0.31, a.Z) * CFrame.Angles(0, 0, math.rad(90)), PATH, true).Shape = Enum.PartType.Cylinder
		end
	end
end
root.Parent = map
return string.format("caminos: %d tramos, %d plantas fuera, %d bloques de monte rebajados", tiles, gone, cut)
