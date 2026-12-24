-- La Geoda Mecánica: la misma piedra, igual por fuera para cualquier premio, en el puesto de la plaza
-- (GachaMachines) y en la pantalla de apertura (GeodaEscena). Nada de aquí sabe qué hay dentro.
--   Geo.build(padre, cf) -> modelo centrado en cf; frente hacia -Z; radio Geo.RADIUS
--   Geo.surface(modelo, dirección) -> distancia del centro a la corteza en esa dirección (local)
--   Geo.crack(modelo, n) -> trozos de la grieta n (1 a Geo.CRACKS), de arriba abajo, invisibles aún
--   Geo.drill(padre, cf, color) -> taladro con la punta en cf y mirando abajo; Geo.spin(taladro, cf, giro)
local Talla = require(script.Parent.Talla)
local Geo = {}

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local sin, cos = math.sin, math.cos

Geo.RADIUS = 2.25
Geo.CRACKS = 6
Geo.LIGHT = RGB(120, 240, 255) -- la luz de dentro es siempre la misma: no adelanta la rareza
local DARK, PALE = RGB(48, 36, 116), RGB(134, 74, 224)
local QUARTZ, STEEL, INK = RGB(48, 191, 248), RGB(185, 203, 236), RGB(33, 37, 74)
local SHELL = 34 -- trozos de corteza
local GOLDEN = math.pi * (3 - math.sqrt(5))

function Geo.part(parent, name, size, cf, color, lit)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.CastShadow = not lit
	p.Parent = parent
	return p
end

-- Dirección a partir del giro (0 = frente) y la altura, en radianes.
local function toward(around, up)
	return V(sin(around) * cos(up), sin(up), -cos(around) * cos(up))
end
Geo.toward = toward

local function facing(at, out) -- un bloque en `at` con su fondo (Z) hacia fuera
	return CFrame.lookAt(at, at + out, if math.abs(out.Y) > 0.95 then V(0, 0, 1) else V(0, 1, 0))
end

function Geo.build(parent, cf)
	local rock = Instance.new("Model")
	rock.Name = "GeodaMecanica"
	rock.WorldPivot = cf
	local rng = Random.new(827) -- siempre la misma piedra
	-- Corteza de basalto facetado en 34 trozos separados para la rotura.
	for i = 1, SHELL do
		local y = 1 - 2 * (i - 0.5) / SHELL
		local around, flat = i * GOLDEN, math.sqrt(1 - y * y)
		local out = V(cos(around) * flat, y, sin(around) * flat)
		local size = V(rng:NextNumber(1.54, 1.92), rng:NextNumber(1.5, 1.89), 1.29)
		local deep = Geo.RADIUS - 0.62 + rng:NextNumber(-0.09, 0.07)
		local tilt = A(rng:NextNumber(-0.16, 0.16), rng:NextNumber(-0.16, 0.16), rng:NextNumber(0, math.pi))
		Talla.shape(rock, "Corteza", "Roca", size, cf * facing(out * deep, out) * tilt, DARK:Lerp(PALE, rng:NextNumber()))
	end
	-- Corazón de luz: solo se ve por las grietas y al abrirse.
	Talla.shape(rock, "Nucleo", "Roca", V(3.2, 3.2, 3.2), cf * A(0.6, 0.4, 0.2), Geo.LIGHT, Enum.Material.Neon)
	-- Racimos de cuarzo por los lados: se reconoce de lejos que es una geoda.
	for _, spot in { { 1.35, 0.29 }, { -1.28, -0.43 }, { 2.55, 0.57 }, { -2.65, 0.29 } } do
		for k = 1, 3 do
			local out = toward(spot[1] + (k - 2) * 0.2, spot[2] + (k % 2) * 0.2)
			local long = .93 + (k % 3) * .26
			local base = cf * facing(out * (Geo.RADIUS + long * .12), out) * A(0, 0, k) * A(-math.pi*.5,0,0)
			Talla.shape(rock, "Cuarzo", "Cristal", V(.54,long,.54),base,QUARTZ:Lerp(Geo.LIGHT,k*.15),Enum.Material.Glass).Transparency=.04
			Talla.shape(rock, "Punta", "Cristal", V(.24,.34,.24),base*C(0,long*.405,0),Geo.LIGHT,Enum.Material.Neon)
		end
	end
	rock.Parent = parent
	return rock
end

-- Mismos planos de corte que el molde Roca. Una grieta sigue las caras del
-- cristal incluso dentro del ViewportFrame, donde no hay raycasts de Workspace.
local planes = {}
local function plane(x,y,z,d)
	table.insert(planes,V(x,y,z)/d)
end
for _,i in {-1,1} do
	for _,j in {-1,1} do
		plane(i,j,0,2.97)
		plane(i,0,j,2.97)
		plane(0,i,j,2.97)
		for _,k in {-1,1} do plane(i,j,k,3.84) end
	end
end
plane(.78,1,-.28,2.39)
plane(-.4,.64,.76,2.11)
plane(1,-.25,.78,2.32)
plane(-.67,.9,-1,2.68)

function Geo.facetPoint(piece,v)
	local limit=math.max(math.abs(v.X),math.abs(v.Y),math.abs(v.Z))*.5
	for _,n in planes do limit=math.max(limit,n:Dot(v)) end
	return piece.CFrame*(piece.Size*v*(.252/math.max(.001,limit)))
end
local function clipped(part,from,along,enter,leave)
	if not part:IsA("PartOperation") then return leave end
	local scale=V(4,4,4)/part.Size
	local start,dir=from*scale,along*scale
	for _,n in planes do
		local remaining,speed=1-n:Dot(start),n:Dot(dir)
		if math.abs(speed)<1e-6 then
			if remaining<0 then return -math.huge end
		elseif speed>0 then
			leave=math.min(leave,remaining/speed)
		else
			enter=math.max(enter,remaining/speed)
		end
		if enter>=leave then return -math.huge end
	end
	return leave
end

function Geo.surface(rock, out)
	local center = rock:GetPivot()
	local origin, ray = center.Position, center:VectorToWorldSpace(out.Unit)
	local far = Geo.RADIUS * 0.8
	for _, part in rock:GetChildren() do
		if part.Name == "Corteza" then
			local from, along = part.CFrame:PointToObjectSpace(origin), part.CFrame:VectorToObjectSpace(ray)
			local half, enter, leave = part.Size / 2, -math.huge, math.huge
			for _, axis in { "X", "Y", "Z" } do
				local o, d, h = from[axis], along[axis], half[axis]
				if math.abs(d) < 1e-6 then
					if math.abs(o) > h then
						leave = -math.huge
					end
				else
					local a, b = (-h - o) / d, (h - o) / d
					enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
				end
			end
			if leave > enter then
				far = math.max(far, clipped(part,from,along,enter,leave))
			end
		end
	end
	return far
end

-- Por dónde baja cada grieta: { giro, altura de arriba, altura de abajo }. La sexta rodea el frente.
local PATHS = { { 0.05, 1.3, -0.45 }, { -0.7, 1.2, -0.3 }, { 0.75, 1.2, -0.5 }, { -1.35, 1.1, -0.2 }, { 1.4, 1.1, -0.35 } }
local STEPS = 12
local ZIG = { 0.12, -0.05, 0.08, -0.15, 0.03, -0.1, 0.14 } -- desigual, como una grieta de verdad

function Geo.crack(rock, n)
	local center = rock:GetPivot()
	local points = {}
	for i = 0, STEPS do
		local k = i / STEPS
		local zig = if i == 0 then 0 else ZIG[(i + n * 2) % #ZIG + 1]
		local path = PATHS[n]
		local out = if path then toward(path[1] + zig, path[2] + (path[3] - path[2]) * k) else toward(-1.25 + 2.5 * k, -0.4 + zig)
		table.insert(points, center * (out * (Geo.surface(rock, out) + 0.05)))
	end
	local pieces = {}
	for i = 1, STEPS do
		local a, b = points[i], points[i + 1]
		local wide = 0.19 - 0.008 * i
		local part = Geo.part(rock, "Grieta", V(wide, wide, (b - a).Magnitude + 0.08), CFrame.lookAt((a + b) / 2, b, V(0.2, 0.3, 1)), Geo.LIGHT, true)
		part.Transparency = 1
		table.insert(pieces, part)
	end
	return pieces
end

------------------------------------------------------------------ TALADRO
-- El motor del pórtico es independiente de los taladros de brazo del jugador.
local PI=math.pi
function Geo.drill(parent, cf, color)
	local drill = Instance.new("Model")
	drill.Name = "Taladro"
	drill.WorldPivot = cf
	local function make(name,style,size,offset,tint,lit)
		local part=Talla.shape(drill,name,style,size,cf*offset,tint,if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
		part:SetAttribute("Descanso",cf:ToObjectSpace(part.CFrame))
		return part
	end
	local function ring(at,height,dia,tint,lit)
		make("Motor","Rueda",V(height,dia,dia),C(0,at,0)*A(0,0,PI/2),tint,lit)
	end
	local axis=C(0,.873,0)*A(PI,0,0)
	make("Broca","Broca",V(1.13,1.66,1.13),axis,RGB(90,91,134))
	make("Broca","Rosca",V(1.25,1.61,1.18),axis,RGB(255,195,53))
	make("Broca","Broca",V(.26,.39,.26),C(0,.195,0)*A(PI,0,0),RGB(255,238,140),true)
	ring(1.68,.22,1.42,INK)
	ring(1.85,.21,1.52,STEEL)
	ring(2.42,1.03,1.90,color)
	ring(2.04,.21,1.95,INK)
	ring(2.31,.16,1.96,Geo.LIGHT,true)
	ring(2.90,.32,2.06,INK)
	ring(3.13,.14,1.85,RGB(251,170,34))
	ring(3.50,.72,1.17,STEEL)
	drill.Parent = parent
	return drill
end

function Geo.spin(drill, cf, turn)
	local spun=cf*A(0,turn,0)
	local previous=drill:GetPivot()
	for _,part in drill:GetChildren() do
		if part:IsA("BasePart") then
			local pose=part:GetAttribute("Descanso")
			if not pose then
				pose=previous:ToObjectSpace(part.CFrame)
				part:SetAttribute("Descanso",pose)
			end
			part.CFrame=(if part.Name=="Broca" then spun else cf)*pose
		end
	end
	drill.WorldPivot=cf
end

return Geo
