-- 1. ACERCAR LAS PARCELAS 1 Y 2 (josemi, 25-12: «que el trayecto de la plaza a las parcelas no sea tan largo»).
-- Cambia de sitio dos trozos del mapa: la parcela pasa a donde estaba el bosque de al lado de la plaza y ese
-- trozo de bosque (suelo y árboles) pasa a donde estaba la parcela. No crea ni borra nada más que relleno por
-- debajo. Se puede repetir: si ya está hecho, no toca nada (atributo Cerca del mapa).
local map = workspace.Map
if map:GetAttribute("Cerca") then return "las parcelas ya estaban cerca" end
local V = Vector3.new
local S = map.Superficie
local HALF = 72 -- media parcela con su valla
local MOVES = {
	{ name = "Pradera Pedrusca", from = V(-160, 8, -350), to = V(-160, 8, -180) },
	{ name = "Bosque de Setas", from = V(160, 2, -350), to = V(160, 10, -180) },
}
local BASE = -4 -- por debajo están las capas de la isla entera: no se tocan

local function extents(p: BasePart)
	local s = p.Size
	if math.abs(p.CFrame.LookVector.X) > 0.5 then s = V(s.Z, s.Y, s.X) end
	return p.Position - s / 2, p.Position + s / 2
end
-- Recorta un bloque del suelo por el cuadrado: lo de fuera se queda y devuelve lo de dentro.
local function carve(p: BasePart, x0, x1, z0, z1): BasePart?
	local lo, hi = extents(p)
	if hi.X <= x0 + 0.01 or lo.X >= x1 - 0.01 or hi.Z <= z0 + 0.01 or lo.Z >= z1 - 0.01 or hi.Y <= BASE + 0.01 then return nil end
	if lo.X >= x0 - 0.01 and hi.X <= x1 + 0.01 and lo.Z >= z0 - 0.01 and hi.Z <= z1 + 0.01 then return p end
	local function piece(ax, bx, az, bz)
		if bx - ax < 0.05 or bz - az < 0.05 then return nil end
		local c = p:Clone()
		c.Size = V(bx - ax, hi.Y - lo.Y, bz - az)
		c.CFrame = CFrame.new((ax + bx) / 2, (lo.Y + hi.Y) / 2, (az + bz) / 2)
		c.Parent = p.Parent
		return c
	end
	local ax, bx = math.max(lo.X, x0), math.min(hi.X, x1)
	piece(lo.X, ax, lo.Z, hi.Z) piece(bx, hi.X, lo.Z, hi.Z)
	piece(ax, bx, lo.Z, math.max(lo.Z, z0)) piece(ax, bx, math.min(hi.Z, z1), hi.Z)
	local inner = piece(ax, bx, math.max(lo.Z, z0), math.min(hi.Z, z1))
	p:Destroy()
	return inner
end
-- Sitios guardados como atributo (SpawnPos de las rocas, Pivot de las hojas...): se mueven igual.
local function shiftAttributes(root: Instance, center: Vector3, delta: Vector3): number
	local n = 0
	local list = root:GetDescendants()
	table.insert(list, root)
	for _, d in list do
		for name, value in d:GetAttributes() do
			local at = if typeof(value) == "Vector3" then value elseif typeof(value) == "CFrame" then value.Position else nil
			if at and (at - center).Magnitude < 170 then
				d:SetAttribute(name, value + delta)
				n += 1
			end
		end
	end
	return n
end
local function move(d: Instance, delta: Vector3)
	if d:IsA("Model") then d:PivotTo(d:GetPivot() + delta) elseif d:IsA("BasePart") then d.CFrame += delta end
end
local function pivot(d: Instance): Vector3?
	return if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
end

local report = {}
for _, m in MOVES do
	local parcel = map:FindFirstChild(m.name)
	local delta = m.to - m.from
	local function patch(c: Vector3): { BasePart }
		local list = {}
		for _, p in S:GetChildren() do
			if p.Name == "Ground" and p:IsA("BasePart") then
				local inner = carve(p, c.X - HALF, c.X + HALF, c.Z - HALF, c.Z + HALF)
				if inner then table.insert(list, inner) end
			end
		end
		return list
	end
	local forest, floor = patch(m.to), patch(m.from)
	local plants = {}
	for _, g in { S.Vegetacion, S.Detalles } do
		for _, d in g:GetChildren() do
			local at = pivot(d)
			if at and math.abs(at.X - m.to.X) < HALF and math.abs(at.Z - m.to.Z) < HALF then table.insert(plants, d) end
		end
	end
	for _, p in forest do p.CFrame -= delta end
	for _, d in plants do shiftAttributes(d, m.to, -delta) move(d, -delta) end
	for _, p in floor do p.CFrame += delta end
	local attrs = shiftAttributes(parcel, m.from, delta)
	parcel:PivotTo(parcel:GetPivot() + delta)
	-- Relleno: debajo de la parcela y alrededor del trozo de bosque (el suelo es una cáscara fina).
	local fill = Instance.new("Model")
	fill.Name = "RellenoTanda_" .. m.name
	local function solid(name, lo, hi, color)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CastShadow = name, true, false
		p.Material, p.Color = Enum.Material.SmoothPlastic, color
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Size, p.CFrame = hi - lo, CFrame.new((lo + hi) / 2)
		p.Parent = fill
	end
	solid("Base", V(m.to.X - HALF, BASE - 1, m.to.Z - HALF), V(m.to.X + HALF, m.to.Y - 3.4, m.to.Z + HALF), Color3.fromRGB(112, 96, 84))
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Include
	rays.FilterDescendantsInstances = forest
	local skirts = 0
	for side = 1, 4 do -- faldón de 4 en 4 por los cuatro lados, juntando los de la misma altura
		local run, height
		local function flush(stop)
			if run and height > BASE + 1 then
				local a, b = -HALF + run * 4, -HALF + stop * 4
				local c = m.from
				local lo, hi
				if side == 1 then lo, hi = V(c.X + a, BASE - 1, c.Z - HALF), V(c.X + b, height - 0.6, c.Z - HALF + 1.5)
				elseif side == 2 then lo, hi = V(c.X + a, BASE - 1, c.Z + HALF - 1.5), V(c.X + b, height - 0.6, c.Z + HALF)
				elseif side == 3 then lo, hi = V(c.X - HALF, BASE - 1, c.Z + a), V(c.X - HALF + 1.5, height - 0.6, c.Z + b)
				else lo, hi = V(c.X + HALF - 1.5, BASE - 1, c.Z + a), V(c.X + HALF, height - 0.6, c.Z + b) end
				solid("Faldon", lo, hi, Color3.fromRGB(122, 96, 72))
				skirts += 1
			end
			run = nil
		end
		for i = 0, HALF * 2 / 4 - 1 do
			local along = -HALF + i * 4 + 2
			local x = if side <= 2 then along elseif side == 3 then -HALF + 0.7 else HALF - 0.7
			local z = if side == 1 then -HALF + 0.7 elseif side == 2 then HALF - 0.7 else along
			local hit = workspace:Raycast(V(m.from.X + x, 140, m.from.Z + z), V(0, -170, 0), rays)
			local h = if hit then math.round(hit.Position.Y * 2) / 2 else BASE
			if h ~= height or not run then
				flush(i)
				run, height = i, h
			end
		end
		flush(HALF * 2 / 4)
	end
	fill.Parent = S
	table.insert(report, string.format("%s: %d bloques de bosque y %d plantas al sitio viejo, %d bloques de suelo con ella, %d sitios guardados, %d faldones", m.name, #forest, #plants, #floor, attrs, skirts))
end
-- El camino viejo de losas (era de la plaza a la puerta de antes).
local old = map.Plaza:FindFirstChild("CaminoParcelas")
if old then old:Destroy() end
map:SetAttribute("Cerca", 1)
return table.concat(report, "\n")
