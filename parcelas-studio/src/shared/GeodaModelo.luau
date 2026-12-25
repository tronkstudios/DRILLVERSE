-- La Geoda Mecánica: la misma piedra, igual por fuera para cualquier premio, en el puesto de la plaza
-- (GachaMachines) y en la pantalla de apertura (GeodaEscena). Nada de aquí sabe qué hay dentro.
-- Lo de ahora (la piedra de la referencia): Geo.geoda, poner, grietas, latir, brillo, abrir, girarDentro,
-- broca, girar, esquirlas y pedestal; la piedra va con su centro en Geo.ALTO_PEDESTAL + Geo.ASIENTO.
-- Lo de antes, mientras alguien lo llame:
--   Geo.build(padre, cf) -> modelo centrado en cf; frente hacia -Z; radio Geo.RADIUS
--   Geo.surface(modelo, dirección) -> distancia del centro a la corteza en esa dirección (local)
--   Geo.crack(modelo, n) -> trozos de la grieta n (1 a Geo.CRACKS), de arriba abajo, invisibles aún
--   Geo.drill(padre, cf, color) -> taladro con la punta en cf y mirando abajo; Geo.spin(taladro, cf, giro)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

------------------------------------------------------------------ LA GEODA DE LA REFERENCIA
-- Todos los sitios de aquí abajo se dan como los ve quien mira de frente: x a su derecha, y arriba, z hacia
-- él. VISTA los pasa al modelo, que como todo en el juego mira a -Z.
local VISTA = A(0, math.pi, 0)
local ORO, VIVA, BRONCE = RGB(255, 190, 58), RGB(255, 226, 128), RGB(116, 66, 28)

Geo.TONOS = {
	{ roca = RGB(34, 48, 66), roca2 = RGB(66, 88, 104), veta = RGB(255, 178, 40), cristal = RGB(38, 196, 120), cristal2 = RGB(150, 255, 190), luz = RGB(120, 255, 200) },
	{ roca = RGB(42, 38, 72), roca2 = RGB(82, 74, 126), veta = RGB(255, 178, 40), cristal = RGB(158, 72, 232), cristal2 = RGB(222, 160, 255), luz = RGB(205, 130, 255) },
	{ roca = RGB(36, 52, 96), roca2 = RGB(84, 110, 168), veta = RGB(255, 178, 40), cristal = RGB(40, 158, 236), cristal2 = RGB(170, 236, 255), luz = RGB(120, 215, 255) },
}
Geo.ALTO = 5.4 -- lo que mide la piedra; su centro queda a la mitad

-- La piedra: { mitad (-1 izquierda, 1 derecha), x, y, z, ancho, alto, fondo, giros x, y, z, tono 0..1, molde }
-- El cuerpo es el mismo en las tres; cada colección lleva su cumbre, que es lo que se reconoce de lejos.
local PIEDRA = {
	{ -1, -1.15, 0.5, 0.6, 1.3, 2.6, 2.4, 0.05, 0.3, -0.62, 0.4, "Ala" },
	{ -1, -1.7, -0.95, 0.1, 1.15, 2.8, 2.8, 0, 0.3, -0.1, 0.2, "Roca" },
	{ -1, -1.25, -2.05, 0.4, 1.9, 1.5, 2.9, 0.1, 0.4, 0.3, 0.05, "Roca" },
	{ -1, -0.65, -2.35, 0.95, 2.1, 1.15, 1.8, 0.25, 0.2, 0.12, 0.45, "Ala" },
	{ -1, -0.75, -0.2, -1.15, 2.7, 4.7, 1.9, 0, 0.3, 0.04, 0.1, "Roca" },
	{ 1, 1.75, -0.2, -0.3, 1.05, 2.1, 2.3, 0, -0.3, 0.3, 0.75, "Ala" },
	{ 1, 1.55, -1.75, 0.2, 1.6, 2.1, 2.9, 0.1, -0.4, -0.2, 0.2, "Roca" },
	{ 1, 0.5, -2.25, 1.05, 2.3, 1.25, 1.8, 0.25, -0.1, 0.14, 0.65, "Ala" },
	{ 1, 0.85, -0.45, -1.15, 2.5, 4.1, 1.9, 0, -0.3, -0.08, 0.1, "Roca" },
}
local CUMBRES = {
	{ -- Superficie: baja y ancha, redonda por arriba
		{ -1, -0.95, 1.25, 0.1, 2.0, 2.0, 2.6, 0.1, 0.4, -0.2, 0.3, "Roca" },
		{ -1, -0.15, 1.55, -0.6, 1.9, 1.8, 2.3, 0, 0.9, 0.1, 0.55, "Roca" },
		{ 1, 0.95, 1.15, -0.55, 1.7, 1.8, 2.1, 0.1, -0.5, 0.3, 0.35, "Roca" },
	},
	{ -- Subsuelo: dos picos partidos, la de la referencia
		{ -1, -0.95, 1.4, 0.2, 1.9, 2.7, 2.4, 0.12, 0.45, 3.2, 0.3, "Diamante" },
		{ -1, -0.1, 1.4, -0.55, 1.9, 2.8, 2.0, 0, -0.35, 3.02, 0.55, "Diamante" },
		{ 1, 0.9, 1.05, -0.5, 1.5, 2.3, 2.1, 0.1, -0.4, 0.5, 0.35, "Ala" },
	},
	{ -- Alturas: tres agujas, la del medio la más alta
		{ -1, -1.2, 0.55, 0.1, 1.7, 3.8, 2.2, 0.05, 0.5, 0.16, 0.3, "Ala" },
		{ -1, -0.2, 0.75, -0.45, 2.1, 4.7, 2.4, 0, -0.3, -0.03, 0.55, "Ala" },
		{ 1, 1.0, 0.45, -0.5, 1.8, 3.7, 2.2, 0.05, -0.5, -0.2, 0.35, "Ala" },
	},
}
-- Lo que solo lleva cada colección: { mitad, molde, x, y, z, ancho, alto, fondo, giros, color (1 y 2, los de su cristal) }
local MUSGO, MUSGO2, HOJA = RGB(62, 140, 58), RGB(98, 182, 70), RGB(140, 224, 88)
local NIEVE, NUBE = RGB(236, 245, 255), RGB(206, 226, 250)
local ADORNOS = {
	{ -- hierba por encima, un brote y una seta
		{ -1, "Roca", -0.95, 2.0, 0.15, 2.0, 0.75, 2.5, 0.1, 0.4, -0.12, MUSGO },
		{ -1, "Roca", -0.15, 2.3, -0.6, 1.9, 0.7, 2.2, 0, 0.9, 0.05, MUSGO2 },
		{ 1, "Roca", 0.95, 1.85, -0.5, 1.7, 0.7, 2.1, 0.1, -0.5, -0.25, MUSGO },
		{ -1, "Roca", -1.45, 1.55, 1.0, 0.7, 0.9, 0.7, 0.2, 0.3, 0.2, MUSGO2 },
		{ 1, "Roca", 1.8, 0.6, -0.2, 0.95, 0.5, 1.7, 0, -0.3, -0.35, MUSGO2 },
		{ -1, "Ala", -0.72, 2.75, 0.1, 0.5, 1.1, 0.2, 0, 0, 0.8, HOJA },
		{ -1, "Ala", -0.02, 2.8, 0.1, 0.5, 1.2, 0.2, 0, 0, -0.65, HOJA },
		{ -1, "Broca", -1.95, -2.15, 1.25, 0.24, 0.9, 0.24, 0.1, 0, 0.25, MUSGO2 },
		{ -1, "Broca", -1.7, -2.2, 1.5, 0.22, 0.75, 0.22, 0.2, 0, -0.1, HOJA },
		{ 1, "Cono", 1.95, -2.25, 1.25, 0.3, 0.7, 0.3, 0, 0, 0, RGB(250, 236, 206) },
		{ 1, "Domo", 1.95, -1.8, 1.25, 0.85, 0.55, 0.85, 0.1, 0, -0.1, RGB(232, 62, 60) },
	},
	{ -- amatista también por fuera
		{ -1, "Ala", -2.1, -2.0, 0.9, 0.45, 1.3, 0.45, 0.1, 0.4, 0.4, 1 },
		{ -1, "Ala", -1.85, -2.25, 1.3, 0.36, 0.9, 0.36, 0.2, 0.9, 0.15, 2 },
		{ 1, "Ala", 2.15, -2.05, 0.7, 0.42, 1.2, 0.42, 0.1, 0.2, -0.45, 1 },
		{ 1, "Ala", 1.2, 2.0, -0.7, 0.42, 1.1, 0.42, 0, 0.3, -0.5, 1 },
		{ 1, "Ala", 0.75, 2.2, -0.8, 0.5, 1.4, 0.5, 0, 0.7, -0.2, 2 },
	},
	{ -- nieve en las puntas y nubes al pie
		{ -1, "Domo", -2.15, -2.3, 0.9, 1.2, 0.95, 1.2, 0, 0, 0, NIEVE },
		{ -1, "Domo", -1.6, -2.45, 1.55, 0.95, 0.7, 0.95, 0, 0.5, 0, NUBE },
		{ -1, "Domo", -2.35, -2.5, 0.1, 0.9, 0.65, 0.9, 0, 1, 0, NUBE },
		{ 1, "Domo", 2.2, -2.3, 0.7, 1.25, 0.95, 1.25, 0, 0, 0, NIEVE },
		{ 1, "Domo", 1.7, -2.45, 1.4, 1.0, 0.7, 1.0, 0, 0.5, 0, NUBE },
		{ 1, "Roca", 1.85, 0.65, -0.2, 0.9, 0.4, 1.6, 0, -0.3, -0.35, NIEVE },
		{ -1, "Roca", -1.4, 1.35, 0.95, 0.8, 0.5, 0.8, 0.2, 0.3, 0.4, NIEVE },
	},
}
local CASQUETE = V(0.8, 0.36, 0.92) -- Alturas: la nieve de cada aguja, a escala de la aguja
-- El forro de amatista de la boca: la comisura, el techo y la mejilla. { mitad, x, y, z, ancho, alto, fondo, giros, tono }
local FORRO = {
	{ -1, -1.3, -0.75, 0.75, 1.1, 1.0, 1.4, 0.1, 0.5, 0.3, 0.25 },
	{ -1, -1.15, -1.55, 0.75, 0.9, 1.3, 1.3, 0, 0.5, 0.15, 0.0 },
	{ -1, 0.05, 1.5, 0.4, 1.2, 1.6, 1.5, 0.3, 0.3, -0.5, 0.7 },
	{ 1, 0.75, 1.5, 0.2, 1.3, 1.2, 1.5, 0.35, -0.2, 0.35, 0.95 },
	{ 1, 1.35, 0.55, 0.05, 0.8, 1.3, 1.3, 0.2, -0.3, 0.6, 0.35 },
	{ 1, 1.65, -1.05, 0.6, 1.2, 0.7, 1.2, 0, -0.3, 0.8, 0.3 },
}
-- Los cristales, como dientes: { mitad, x, y, z de la raíz, largo, grueso, hacia x, y, z, tono, giro }
local DIENTES = {
	{ -1, -1.15, 0.15, 1.05, 1.25, 0.62, 0.25, -1, 0.05, 0.35, 0.3 },
	{ -1, -0.75, 0.6, 1.1, 1.25, 0.62, 0.3, -1, 0.05, 0.6, 0.9 },
	{ -1, -0.38, 1.05, 1.05, 1.05, 0.55, 0.25, -1, 0.05, 0.25, 0.2 },
	{ -1, 0.1, 1.45, 1.0, 1.5, 0.74, 0.12, -1, 0.05, 0.75, 0.5 },
	{ 1, 0.74, 1.65, 0.8, 1.25, 0.76, 0, -1, 0.1, 0.45, 0.8 },
	{ -1, -1.1, -2.6, 1.3, 1.05, 0.5, -0.2, 1, 0.05, 0.3, 0.4 },
	{ -1, -0.75, -2.55, 1.35, 1.55, 0.6, 0, 1, 0.05, 0.6, 0.8 },
	{ -1, -0.27, -2.5, 1.35, 1.7, 0.66, 0.03, 1, 0.05, 0.95, 0.3 },
	{ 1, 0.18, -2.3, 1.3, 0.95, 0.5, 0, 1, 0.05, 0.4, 0.6 },
	{ 1, 0.56, -2.2, 1.3, 1.0, 0.5, -0.03, 1, 0.05, 0.75, 0.2 },
	{ 1, 0.95, -2.1, 1.25, 1.3, 0.55, -0.05, 1, 0.05, 0.3, 0.7 },
	{ 1, 1.34, -1.75, 1.1, 1.25, 0.54, -0.05, 1, 0.05, 0.8, 0.4 },
	{ 1, 1.7, -1.3, 0.9, 1.3, 0.56, 0.05, 1, 0.05, 0.5, 0.9 },
}
-- Los racimos de dentro. Cerrada no se ven (la boca es un hueco oscuro); salen al abrirse.
local RACIMOS = {
	{ -1, -0.45, -2.0, 0.1, 2.3, 0.8, 0.3, 1, 0.4, 0.85, 0 },
	{ -1, -0.1, -2.0, -0.1, 1.7, 0.6, 0.85, 0.9, 0.35, 0.35, 0.5 },
	{ -1, -0.9, -1.5, 0.3, 1.6, 0.55, 0.1, 1, 0.5, 0.5, 1 },
	{ -1, -0.3, -0.9, -0.2, 1.7, 0.66, 1, 0.55, 0.5, 0.7, 0.4 },
	{ -1, -0.4, 0.0, -0.2, 1.6, 0.62, 1, 0.2, 0.55, 0.3, 0.8 },
	{ -1, -0.5, 0.9, -0.2, 1.4, 0.56, 0.9, -0.1, 0.6, 0.8, 0.2 },
	{ 1, 0.7, -2.0, 0.1, 2.1, 0.76, -0.3, 1, 0.4, 0.85, 0 },
	{ 1, 0.4, -1.9, -0.1, 1.5, 0.58, -0.85, 0.9, 0.35, 0.35, 0.5 },
	{ 1, 0.7, -0.9, -0.2, 1.6, 0.62, -1, 0.55, 0.5, 0.7, 0.4 },
	{ 1, 0.8, 0.0, -0.2, 1.4, 0.58, -1, 0.2, 0.55, 0.3, 0.8 },
	{ 1, 0.8, 0.8, -0.3, 1.2, 0.5, -0.9, -0.1, 0.6, 0.6, 0.2 },
}
-- Por dónde corre cada grieta: de la boca hacia el borde, en zigzag. Son direcciones desde el centro. El
-- segundo trazo de algunas va por la espalda, que en la plaza también se ve.
local GRIETAS = {
	{ { V(-0.62, 0.85, 1.5), V(-0.95, 1.05, 1.4), V(-0.7, 1.4, 1.3), V(-0.6, 1.5, 1.3), V(-0.55, 2.0, 1.1), V(-0.3, 2.3, 0.7) } },
	{ { V(1.68, -1.0, 1.2), V(1.55, -1.65, 1.3), V(1.05, -2.0, 1.5), V(0.9, -2.7, 1.4) } },
	{ { V(-0.95, 1.05, 1.4), V(-1.45, 0.55, 1.2), V(-1.4, 0.05, 1.2), V(-1.6, -0.65, 1.1) } },
	{ { V(-1.35, -2.0, 1.4), V(-1.6, -1.6, 1.1), V(-1.95, -1.55, 0.5), V(-1.9, -2.1, 0.2) }, { V(-1.2, 1.6, -1.2), V(-0.8, 0.8, -1.8), V(-1.1, 0.2, -1.8), V(-0.6, -0.7, -2) } },
	{ { V(1.05, 1.75, 0.5), V(0.75, 1.95, 0.2), V(1.0, 1.9, -0.2), V(0.7, 2.0, -0.8) } },
	{ { V(1.95, -0.7, 0.7), V(2, -1.1, 0.2), V(1.8, -1.6, 0.4), V(2, -2, -0.3) }, { V(1.5, 0.6, -1.3), V(1.0, 0.2, -1.8), V(1.2, -0.6, -1.8), V(0.7, -1.2, -2) } },
}
-- Donde está la broca cian, y por donde asoma la dorada: arriba a la derecha de quien mira.
local HACIA = V(0.58, 0.74, 0.34).Unit
local DENTRO = CFrame.lookAt(V(0.5, -0.4, 0.4), V(0.5, -0.4, 0.4) + HACIA)
Geo.BOCA = VISTA * CFrame.lookAt(V(0.75, 0.05, 0.95), V(0.75, 0.05, 0.95) + HACIA)

-- Las caras de los moldes con los que se hace la piedra, para saber en cuál cae cada punto de una veta.
-- En todas, una caja de 4 y las caras como «n · v <= 1».
local CARAS = { Roca = table.clone(planes), Bisel = {}, Ala = {}, Diamante = { V(0, 0.395, -0.339), V(0, -0.393, -0.403) } }
for _, i in { -1, 1 } do
	for _, j in { -1, 1 } do
		for _, n in { V(i, j, 0), V(i, 0, j), V(0, i, j) } do
			table.insert(CARAS.Bisel, n / 3.54)
		end
		for _, k in { -1, 1 } do
			table.insert(CARAS.Bisel, V(i, j, k) / 5.08)
		end
		table.insert(CARAS.Ala, V(0.366 * i, 0, 0.383 * j))
	end
	for _, n in { V(0.403 * i, -0.477, 0), V(0.446 * i, 0.449, 0), V(0.549 * i, 0.241, 0), V(0, 0.397, 0.397 * i), V(0, -0.364, 0.364 * i) } do
		table.insert(CARAS.Ala, n)
	end
	for _, n in { V(0.685 * i, -0.479, 0), V(0.395 * i, 0.257, 0), V(0.529 * i, -0.37, -0.333), V(0.365 * i, 0.237, -0.219), V(0.439 * i, 0, -0.272) } do
		table.insert(CARAS.Diamante, n)
	end
	for nombre, lista in CARAS do
		if nombre ~= "Ala" then
			table.insert(lista, V(i, 0, 0) / 2)
		end
		table.insert(lista, V(0, i, 0) / 2)
		table.insert(lista, V(0, 0, i) / 2)
	end
end

-- Desde el centro hacia `rumbo`: el punto de la corteza, hacia dónde mira esa cara, cuál es y de qué bulto.
local function toca(bultos, rumbo: Vector3)
	local lejos, normal, cara, dueno = 0, rumbo, "", nil
	for i, b in bultos do
		local escala = b.talla / 4
		local desde, paso = b.cf:PointToObjectSpace(Vector3.zero) / escala, b.cf:VectorToObjectSpace(rumbo) / escala
		local entra, sale, por = -math.huge, math.huge, 0
		local caras = CARAS[b.molde]
		for j, n in caras do
			local falta, prisa = 1 - n:Dot(desde), n:Dot(paso)
			if math.abs(prisa) < 1e-6 then
				if falta < 0 then
					sale = -math.huge
				end
			elseif prisa > 0 then
				if falta / prisa < sale then
					sale, por = falta / prisa, j
				end
			else
				entra = math.max(entra, falta / prisa)
			end
		end
		if sale > entra and sale > lejos then
			lejos, normal, cara, dueno = sale, b.cf:VectorToWorldSpace(caras[por] / escala).Unit, i .. "/" .. por, b
		end
	end
	return rumbo * lejos, normal, cara, dueno
end

-- Una veta: tiras planas metidas en la piedra, una por cada cara que cruza.
local function veta(bultos, puntos, poner)
	local tiras = {}
	local function tira(a, b, normal, dueno)
		if (b - a).Magnitude > 0.05 then
			table.insert(tiras, { a = a, b = b, normal = normal, dueno = dueno })
		end
	end
	for i = 1, #puntos - 1 do
		local de, a = puntos[i], puntos[i + 1]
		local function en(t)
			return toca(bultos, de:Lerp(a, t).Unit)
		end
		local t0, p0, n0, c0, d0 = 0, en(0)
		for s = 1, 14 do
			local t1 = s / 14
			local p1, n1, c1, d1 = en(t1)
			if c1 ~= c0 then -- entre medias cambia de cara: se busca el canto
				local x, y = t0, t1
				for s2 = 14 * t0, s - 1 do
					local tm = s2 / 14
					if tm > x then
						local _, _, c = en(tm)
						if c == c0 then
							x = tm
						end
					end
				end
				for _ = 1, 7 do
					local m = (x + y) / 2
					local _, _, c = en(m)
					if c == c0 then x = m else y = m end
				end
				local fin = en(x)
				tira(p0, fin, n0, d0)
				t0 = y
				p0, n0, c0, d0 = en(y)
			end
			if s == 14 then
				tira(p0, (en(1)), n0, d0)
			end
		end
	end
	for i, t in tiras do
		poner(i, #tiras, t)
	end
end

local function hacia(punto: Vector3, rumbo: Vector3): CFrame -- la punta (+Y) mira a `rumbo`
	return CFrame.lookAt(punto, punto + rumbo, if math.abs(rumbo.Unit.Y) > 0.95 then V(0, 0, 1) else V(0, 1, 0)) * A(-math.pi / 2, 0, 0)
end

------------------------------------------------------------------ LAS BROCAS
-- La helicoidal de verdad si el servidor ya la ha tallado; si no, el cono y la rosca de las tallas de siempre.
-- Punta en `cf`, mirando a -Z. Nunca discos sueltos.
local function helice(padre, cf: CFrame, largo: number, ancho: number, tono, aro: boolean)
	local modulo = script.Parent:FindFirstChild("BrocaHelicoidal")
	if modulo and ReplicatedStorage:FindFirstChild("BrocasTalladas") then
		local bien, piezas = pcall(function()
			local lista = require(modulo).poner(padre, cf * C(0, 0, largo), largo, ancho, tono, { aro = aro })
			return lista
		end)
		if bien then
			return piezas
		end
	end
	local eje = cf * C(0, 0, largo / 2) * A(-math.pi / 2, 0, 0) -- la punta del molde es +Y
	local piezas = {
		Talla.shape(padre, "Alma", "Broca", V(ancho * 0.86, largo * 0.97, ancho * 0.86), eje * C(0, -largo * 0.015, 0), tono.helice:Lerp(tono.cuerpo, 0.4)),
		Talla.shape(padre, "Rosca", "Rosca", V(ancho * 1.12, largo * 0.9, ancho * 1.06), eje * C(0, -largo * 0.02, 0), tono.cuerpo),
		Talla.shape(padre, "Remate", "Broca", V(ancho * 0.24, largo * 0.2, ancho * 0.24), cf * C(0, 0, largo * 0.1) * A(-math.pi / 2, 0, 0), tono.punta),
	}
	if aro then
		table.insert(piezas, Talla.shape(padre, "Aro", "Rueda", V(ancho * 0.14, ancho * 1.14, ancho * 1.14), cf * C(0, 0, largo) * A(0, math.pi / 2, 0), tono.aro))
	end
	return piezas
end

local BROCAS = {
	ataque = { largo = 3.6, ancho = 1.9, tono = { cuerpo = RGB(255, 184, 48), helice = RGB(104, 54, 22), punta = RGB(255, 240, 190), aro = RGB(255, 206, 92) } },
	dorada = { largo = 3.4, ancho = 1.8, tono = { cuerpo = RGB(255, 190, 52), helice = RGB(120, 62, 20), punta = RGB(255, 246, 205), aro = RGB(255, 214, 110) } },
}

-- "ataque": el taladro que la perfora desde fuera, con su motor. "dorada": la punta que asoma desde dentro.
function Geo.broca(estilo: string): Model
	local datos = BROCAS[estilo] or BROCAS.ataque
	local m = Instance.new("Model")
	m.Name = "Broca"
	m.WorldPivot = C()
	helice(m, C(), datos.largo, datos.ancho, datos.tono, true)
	if estilo ~= "dorada" then
		local atras, rueda = datos.largo, A(0, math.pi / 2, 0)
		Talla.shape(m, "Cuello", "Rueda", V(0.5, 1.5, 1.5), C(0, 0, atras + 0.35) * rueda, RGB(44, 43, 82))
		Talla.shape(m, "Motor", "Rueda", V(1.3, 2.2, 2.2), C(0, 0, atras + 1.2) * rueda, RGB(205, 38, 46))
		Talla.shape(m, "Luz", "Rueda", V(0.2, 2.26, 2.26), C(0, 0, atras + 1.0) * rueda, Geo.LIGHT, Enum.Material.Neon)
		Talla.shape(m, "Tapa", "Rueda", V(0.3, 2.34, 2.34), C(0, 0, atras + 1.9) * rueda, ORO)
		Talla.shape(m, "Cola", "Rueda", V(0.6, 1.4, 1.4), C(0, 0, atras + 2.3) * rueda, RGB(170, 182, 214))
	end
	return m
end

function Geo.girar(broca: Model, cf: CFrame, angulo: number)
	broca:PivotTo(cf * A(0, 0, angulo))
end

------------------------------------------------------------------ MONTAR LA GEODA
local HUECO = RGB(20, 17, 40) -- la boca por dentro mientras está cerrada: oscura, para que mande la broca
local moldes = {} -- una hecha por colección; las demás son copias
local fichas = setmetatable({}, { __mode = "k" }) -- lo que cada geoda necesita tener a mano en cada fotograma

local function montar(coleccion: number): Model
	local tono = Geo.TONOS[coleccion] or Geo.TONOS[2]
	local geoda = Instance.new("Model")
	geoda.Name = "Geoda"
	geoda.WorldPivot = C()
	local function parte(nombre)
		local m = Instance.new("Model")
		m.Name = nombre
		m.WorldPivot = C()
		m.Parent = geoda
		return m
	end
	local mitades = { [-1] = parte("Izquierda"), [1] = parte("Derecha") }
	local dentro = parte("Dentro")

	local bultos = {}
	for _, lista in { PIEDRA, CUMBRES[coleccion] or CUMBRES[2] } do
		for _, b in lista do
			local cf = C(b[2], b[3], b[4]) * A(b[8], b[9], b[10])
			local talla = V(b[5], b[6], b[7])
			table.insert(bultos, { cf = cf, talla = talla, mitad = b[1], molde = b[12] })
			Talla.shape(mitades[b[1]], "Roca", b[12], talla, VISTA * cf, tono.roca:Lerp(tono.roca2, b[11]))
			if coleccion == 3 and lista ~= PIEDRA then
				Talla.shape(mitades[b[1]], "Adorno", "Broca", talla * CASQUETE, VISTA * cf * C(0, talla.Y / 2 * (1 - CASQUETE.Y) + 0.42, 0), NIEVE)
			end
		end
	end
	for _, a in ADORNOS[coleccion] or {} do
		local color = if a[12] == 1 then tono.cristal elseif a[12] == 2 then tono.cristal2 else a[12]
		Talla.shape(mitades[a[1]], "Adorno", a[2], V(a[6], a[7], a[8]), VISTA * C(a[3], a[4], a[5]) * A(a[9], a[10], a[11]), color, if type(a[12]) == "number" then Enum.Material.Glass else nil)
	end
	for _, b in FORRO do
		Talla.shape(mitades[b[1]], "Amatista", "Ala", V(b[5], b[6], b[7]), VISTA * C(b[2], b[3], b[4]) * A(b[8], b[9], b[10]), tono.cristal:Lerp(tono.cristal2, b[11] * 0.6))
	end
	local function cristal(nombre, d)
		local rumbo = V(d[7], d[8], d[9]).Unit
		return Talla.shape(mitades[d[1]], nombre, "Ala", V(d[6], d[5], d[6]), VISTA * hacia(V(d[2], d[3], d[4]) + rumbo * d[5] / 2, rumbo) * A(0, d[11] or 0, 0), tono.cristal:Lerp(tono.cristal2, d[10]), Enum.Material.Glass)
	end
	for _, d in DIENTES do
		cristal("Cristal", d)
	end
	for _, d in RACIMOS do
		cristal("Racimo", d).Transparency = 1
	end
	for lado, m in mitades do
		local p = Talla.shape(m, "Fondo", "Roca", V(1.9, 3.6, 1.2), VISTA * C(0.35 + lado * 0.6, -0.35, -0.55) * A(0, 0, lado * 0.2), HUECO)
		p:SetAttribute("Abierta", tono.cristal:Lerp(HUECO, 0.35))
	end
	for n, trazos in GRIETAS do
		for _, puntos in trazos do
			veta(bultos, puntos, function(i, total, t)
				local rumbo = (t.b - t.a).Unit
				local ancho = 0.05 + 0.08 * sin(math.pi * math.clamp((i - 0.5) / total, 0.12, 0.88))
				local medio = (t.a + t.b) / 2 + t.normal * 0.012
				local cf = CFrame.lookAt(medio, medio + rumbo, t.normal)
				local p = Geo.part(mitades[t.dueno.mitad], "Veta" .. n, V(ancho, 0.06, (t.b - t.a).Magnitude + ancho * 0.7), VISTA * cf, tono.veta:Lerp(BRONCE, 0.45), true)
				p:SetAttribute("Orden", i / total)
			end)
		end
	end

	local nucleo = Geo.part(dentro, "Nucleo", V(1.5, 1.5, 1.5), VISTA * C(0.5, -0.4, 0.1), Geo.LIGHT, true)
	nucleo.Shape = Enum.PartType.Ball
	nucleo.Transparency = 0.95
	local luz = Instance.new("PointLight")
	luz.Name = "Brillo"
	luz.Color, luz.Range, luz.Brightness, luz.Shadows = Geo.LIGHT, 9, 1.2, false
	luz.Parent = nucleo
	local broca = Instance.new("Model")
	broca.Name = "Broca"
	broca.WorldPivot = VISTA * DENTRO
	-- Doble, como en la referencia: la punta larga y, por detrás, una contrapunta corta. El cuerpo no es de
	-- neón: con todo encendido no se le ve la rosca.
	local azul = { cuerpo = RGB(34, 196, 236), helice = RGB(190, 252, 255), punta = RGB(210, 252, 255), aro = Geo.LIGHT }
	for _, tramo in { { C(0, 0, -0.9), 1.15 }, { C(0, 0, 0.72) * A(0, math.pi, 0), 0.5 } } do
		for _, p in helice(broca, VISTA * DENTRO * tramo[1], tramo[2], 0.78, azul, false) do
			p.Material = if p.Name == "Rosca" then Enum.Material.SmoothPlastic else Enum.Material.Neon
			p.CastShadow = false
		end
	end
	broca.Parent = dentro
	return geoda
end

function Geo.geoda(coleccion: number): Model
	local id = if Geo.TONOS[coleccion] then coleccion else 2
	-- Si la broca buena llega después de haber montado el molde, se vuelve a montar con ella.
	local tallada = ReplicatedStorage:FindFirstChild("BrocasTalladas") ~= nil
	if not moldes[id] or moldes[id].tallada ~= tallada then
		moldes[id] = { modelo = montar(id), tallada = tallada }
	end
	return moldes[id].modelo:Clone()
end

local function ficha(geoda: Model)
	local f = fichas[geoda]
	if f then
		return f
	end
	local dentro = geoda:FindFirstChild("Dentro")
	local nucleo = dentro and dentro:FindFirstChild("Nucleo")
	f = {
		izquierda = geoda:FindFirstChild("Izquierda"), derecha = geoda:FindFirstChild("Derecha"),
		broca = dentro and dentro:FindFirstChild("Broca"), nucleo = nucleo, luz = nucleo and nucleo:FindFirstChild("Brillo"),
		dentro = dentro, racimos = {}, fondos = {}, sitio = if nucleo then geoda:GetPivot():ToObjectSpace(nucleo.CFrame) else C(), vetas = {}, abierta = 0, angulo = 0,
	}
	for n = 1, Geo.CRACKS do
		f.vetas[n] = {}
	end
	for _, m in { f.izquierda, f.derecha } do
		for _, p in m:GetChildren() do
			if p.Name == "Racimo" then
				table.insert(f.racimos, p)
			elseif p.Name == "Fondo" then
				table.insert(f.fondos, { p = p, abierta = p:GetAttribute("Abierta") or p.Color })
			end
			local n = tonumber(string.match(p.Name, "^Veta(%d+)$"))
			if n and f.vetas[n] then
				table.insert(f.vetas[n], { p = p, orden = p:GetAttribute("Orden") or 0, talla = p.Size, color = p.Color, viva = -1 })
			end
		end
	end
	for _, lista in f.vetas do
		table.sort(lista, function(a, b)
			return a.orden < b.orden
		end)
	end
	fichas[geoda] = f
	return f
end

-- Coloca cada parte con la postura que lleve puesta. Son cuatro llamadas al motor, no una por pieza.
local BISAGRA = 2.3 -- a qué altura por debajo del centro se apoya cada mitad al abrirse
local function posar(geoda: Model, f, cf: CFrame)
	geoda.WorldPivot = cf
	local t = f.abierta
	for lado, m in { [-1] = f.izquierda, [1] = f.derecha } do
		-- Se aparta, cae hacia su lado y gira para enseñar la amatista a quien mira.
		local eje = C(lado * 1.3, -BISAGRA, 0)
		m:PivotTo(if t == 0 then cf else cf * VISTA * C(lado * 1.3 * t, 0, -0.1 * t) * eje * A(0, lado * 0.55 * t, 0) * A(0, 0, -lado * 0.38 * t) * eje:Inverse() * VISTA:Inverse())
	end
	if f.dentro then
		f.dentro.WorldPivot = cf
	end
	if f.nucleo then
		f.nucleo.CFrame = cf * f.sitio
	end
	if f.broca then
		f.broca:PivotTo(cf * VISTA * DENTRO * A(0, 0, f.angulo))
	end
end

function Geo.poner(geoda: Model, cf: CFrame)
	posar(geoda, ficha(geoda), cf)
end

function Geo.grietas(geoda: Model, n: number, k: number?)
	local f = ficha(geoda)
	for i, lista in f.vetas do
		local hasta = if i <= n then 1 elseif i == n + 1 then math.clamp(k or 0, 0, 1) else 0
		for j, v in lista do
			local viva = math.clamp(hasta * #lista - (j - 1), 0, 1)
			if v.viva ~= viva then
				v.viva = viva
				v.p.Color = v.color:Lerp(VIVA, viva)
				v.p.Size = V(v.talla.X * (1 + 0.55 * viva), v.talla.Y * (1 + viva), v.talla.Z)
			end
		end
	end
end

-- El latido de las vetas que aún no se han encendido: 0 apagadas, 1 doradas del todo. Para la geoda en reposo.
function Geo.latir(geoda: Model, k: number)
	for _, lista in ficha(geoda).vetas do
		for _, v in lista do
			if v.viva <= 0 then
				v.p.Color = v.color:Lerp(ORO, k)
			end
		end
	end
end

function Geo.brillo(geoda: Model, k: number)
	local f = ficha(geoda)
	if f.luz then
		f.luz.Brightness = 1.2 * k
		f.luz.Range = 9 + 2 * math.max(0, k - 1)
	end
	if f.nucleo then
		f.nucleo.Transparency = 1 - 0.05 * math.clamp(k, 0, 1) - 0.2 * math.clamp(k - 1, 0, 2)
	end
end

function Geo.abrir(geoda: Model, t: number)
	local f = ficha(geoda)
	f.abierta = math.clamp(t, 0, 1)
	local asoma = f.abierta > 0
	if asoma ~= f.asoma then
		f.asoma = asoma
		for _, p in f.racimos do
			p.Transparency = if asoma then 0 else 1
		end
		for _, x in f.fondos do
			x.p.Color = if asoma then x.abierta else HUECO
		end
	end
	posar(geoda, f, geoda:GetPivot())
end

function Geo.girarDentro(geoda: Model, angulo: number)
	local f = ficha(geoda)
	f.angulo = angulo
	if f.broca then
		f.broca:PivotTo(geoda:GetPivot() * VISTA * DENTRO * A(0, 0, angulo))
	end
end

function Geo.esquirlas(coleccion: number, n: number): { BasePart }
	local tono = Geo.TONOS[coleccion] or Geo.TONOS[2]
	local rng = Random.new(41 * coleccion + 7)
	local lista = {}
	for i = 1, n do
		local talla = rng:NextNumber(0.35, 0.85)
		local p
		if i % 4 == 0 then
			p = Talla.shape(nil, "Esquirla", "Cristal", V(talla * 0.5, talla * 1.3, talla * 0.5), C(), tono.cristal:Lerp(tono.cristal2, rng:NextNumber()), Enum.Material.Glass)
		elseif i % 5 == 1 then
			p = Talla.shape(nil, "Esquirla", "Diamante", V(talla * 0.6, talla * 0.8, talla * 0.35), C(), tono.veta, Enum.Material.Neon)
		else
			p = Talla.shape(nil, "Esquirla", if i % 2 == 0 then "Diamante" else "Roca", V(talla, talla * rng:NextNumber(0.8, 1.4), talla * rng:NextNumber(0.6, 0.9)), C(), tono.roca:Lerp(tono.roca2, rng:NextNumber()))
		end
		table.insert(lista, p)
	end
	return lista
end

------------------------------------------------------------------ EL PEDESTAL
Geo.ALTO_PEDESTAL = 1.62 -- lo alto de la tapa, desde el suelo
Geo.ASIENTO = 2.55 -- del centro de la piedra a donde se apoya: va en ALTO_PEDESTAL + ASIENTO

function Geo.pedestal(_coleccion: number): Model
	local m = Instance.new("Model")
	m.Name = "Pedestal"
	m.WorldPivot = C()
	local NOCHE, NOCHE2, AMBAR = RGB(36, 35, 66), RGB(62, 60, 106), RGB(255, 196, 74)
	local function disco(nombre, y, alto, ancho, color)
		return Talla.shape(m, nombre, "Rueda", V(alto, ancho, ancho), C(0, y, 0) * A(0, 0, math.pi / 2), color)
	end
	local function pieza(nombre, estilo, giro, y, lejos, talla, color, cae, material)
		return Talla.shape(m, nombre, estilo, talla, A(0, giro, 0) * C(0, y, -lejos) * A(cae or 0, 0, 0), color, material)
	end
	disco("Base", 0.1, 0.2, 6.2, NOCHE)
	disco("AroBajo", 0.27, 0.3, 6.1, ORO)
	disco("Tambor", 0.85, 1.1, 5.2, NOCHE)
	disco("AroAlto", 1.42, 0.34, 5.9, ORO)
	disco("Tapa", 1.54, 0.16, 5.2, NOCHE2)
	-- Los aros van a tramos: donde cae un contrafuerte, el oro se corta con un bloque azul noche.
	for i = 1, 8 do
		local giro = (i - 0.5) * math.pi / 4
		pieza("Contrafuerte", "Bisel", giro, 0.86, 2.6, V(0.6, 1.0, 0.7), NOCHE2, 0.18)
		pieza("Pie", "Bisel", giro, 0.24, 2.86, V(0.78, 0.46, 0.6), NOCHE2)
		pieza("Corte", "Bisel", giro, 1.43, 2.7, V(0.36, 0.38, 0.5), NOCHE2)
	end
	for i = 1, 7 do
		local giro = i * math.pi / 4
		pieza("Marco", "Cono", giro, 0.8, 2.56, V(1.3, 0.58, 0.24), RGB(196, 128, 34))
		pieza("Panel", "Cono", giro, 0.78, 2.62, V(1.02, 0.36, 0.24), AMBAR, 0, Enum.Material.Neon)
	end
	-- El escudo del frente, con la broca de oro.
	pieza("Dintel", "Bisel", 0, 1.43, 2.72, V(1.28, 0.4, 0.52), NOCHE2)
	pieza("Escudo", "Bisel", 0, 0.8, 2.5, V(1.4, 1.2, 0.4), NOCHE)
	for _, lado in { -1, 1 } do
		Talla.shape(m, "Tirante", "Bisel", V(0.2, 1.15, 0.24), C(lado * 0.52, 0.76, -2.68) * A(0, 0, -lado * 0.3), NOCHE2)
	end
	helice(m, C(0, 0.24, -2.74) * A(-math.pi / 2, 0, 0), 1.06, 0.9, BROCAS.dorada.tono, true)
	return m
end

return Geo
