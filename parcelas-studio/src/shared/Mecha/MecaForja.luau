-- FORJA: las piezas de chapa con las que se montan los mecas de mina. Son sólidos tallados de verdad, con
-- sus chaflanes y sus caras en ángulo (hombreras, botas, pecho, rodilleras, ojos, cuernos, cristales), no
-- bloques. Cada forma se define con planos que recortan un cubo.
-- Roblox solo talla en el servidor: allí se hacen una vez al arrancar (Forja.publicar) y quedan en
-- ReplicatedStorage.PiezasMeca; todos las clonan y las estiran. Si falta alguna, sale un bloque, una cuña
-- o un cilindro con las mismas medidas, así que un meca nunca queda con huecos.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Tallado = require(script.Parent.Parent.Tallado)

local Forja = {}

local ALMACEN = "PiezasMeca"
local LADO = 4 -- cubo de partida, de -2 a 2 en cada eje

-- Un plano: por dónde pasa (x, y, z) y hacia dónde mira lo que se quita (nx, ny, nz).
type Corte = { number }
type Forma = {
	cortes: { Corte }?,
	hacer: (() -> BasePart)?,
	-- De lado: no es igual a izquierda y derecha (pero sí por delante y por detrás). La del otro lado se
	-- pone girándola media vuelta.
	lateral: boolean?,
	reserva: string?, -- "cuna" o "cilindro" si no está tallada; si no, un bloque
	suave: number?,
}

-- Los cuatro cortes iguales de los lados: con signo en x (espejo).
local function espejo(lista: { Corte }): { Corte }
	local todo = {}
	for _, c in lista do
		table.insert(todo, c)
		table.insert(todo, { -c[1], c[2], c[3], -c[4], c[5], c[6] })
	end
	return todo
end
local function junta(...: { Corte }): { Corte }
	local todo = {}
	for _, lista in { ... } do
		for _, c in lista do
			table.insert(todo, c)
		end
	end
	return todo
end

local function bisel(c: number): { Corte }
	local p = 2 - c / 2
	local todo = {}
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			table.insert(todo, { a * p, b * p, 0, a, b, 0 })
			table.insert(todo, { a * p, 0, b * p, a, 0, b })
			table.insert(todo, { 0, a * p, b * p, 0, a, b })
		end
	end
	return todo
end

local function cristal(): { Corte }
	local todo = {}
	local punta = Vector3.new(0.35, 2, -0.2)
	for i = 0, 5 do
		local a = i * math.pi / 3
		local fuera = Vector3.new(math.cos(a), 0, math.sin(a))
		table.insert(todo, { fuera.X * 1.73, 0, fuera.Z * 1.73, fuera.X, -0.05, fuera.Z })
		local hombro = fuera * 1.73 + Vector3.new(0, 0.75 + 0.25 * math.sin(i * 2.3), 0)
		local n = Vector3.new(-fuera.Z, 0, fuera.X):Cross(punta - hombro)
		if n.Y < 0 then
			n = -n
		end
		table.insert(todo, { punta.X, punta.Y, punta.Z, n.X, n.Y, n.Z })
	end
	return todo
end

local FORMAS: { [string]: Forma } = {
	-- Bloque con todas las aristas en chaflán.
	bloque = { cortes = bisel(0.55) },
	-- Chapa que mira al frente (-Z): esquinas cortadas y cara rebajada, como un escudo.
	placa = { cortes = junta(
		espejo({ { 1.35, 0, -2, 2, 0, -0.65 }, { 1.45, 2, 0, 1, 1, 0 }, { 1.45, -2, 0, 1, -1, 0 } }),
		{ { 0, 1.35, -2, 0, 2, -0.65 }, { 0, -1.35, -2, 0, -2, -0.65 } }
	) },
	-- Hombrera (fuera = +X): caída fuerte hacia fuera y morro delante y detrás.
	hombrera = { lateral = true, cortes = {
		{ 0.1, 2, 0, 1.5, 1.9, 0 }, { 2, -1, 0, 1, -0.7, 0 }, { -2, 1.3, 0, -0.7, 0.8, 0 },
		{ 0, 2, -1.1, 0, 0.8, -1 }, { 0, 2, 1.1, 0, 0.8, 1 },
		{ 2, 0, -1, 1, 0, -1.15 }, { 2, 0, 1, 1, 0, 1.15 },
	} },
	-- Pecho: triángulo invertido, ancho arriba y estrecho en la cintura, con la proa hacia delante.
	pecho = { cortes = junta(
		espejo({ { 2, 1, 0, 3, -1.15, 0 }, { 1.3, 0, -2, 1, 0, -1.1 }, { 1.4, 0, 2, 1, 0, 1 }, { 1.6, 2, 0, 1, 1, 0 } }),
		{ { 0, 0.5, -2, 0, -1, -2.5 }, { 0, 2, -1.4, 0, 1, -1 } }
	) },
	-- Bota: acampanada hacia abajo.
	bota = { cortes = junta(
		espejo({ { 1.15, 2, 0, 3.6, 0.85, 0 }, { 1.05, 0, -2, 1, 0, -1 }, { 1.4, 0, 2, 1, 0, 1 } }),
		{ { 0, 2, -1.05, 0, 0.95, -3.6 }, { 0, 2, 1.3, 0, 0.7, 4 } }
	) },
	-- Pie: puntera en rampa, talón recto.
	pie = { cortes = junta(
		espejo({ { 1.05, 0, -2, 1, 0, -1 }, { 1.45, 2, 0, 1, 1, 0 } }),
		{ { 0, 2, 0.1, 0, 2.2, -2.7 }, { 0, 2, 1.4, 0, 0.6, 4 } }
	) },
	-- Rodillera: escudo con quilla que acaba en punta por abajo.
	rodillera = { cortes = espejo({ { 2, 0.2, 0, 1.1, -1, 0 }, { 2, 0.9, 0, 1.1, 1, 0 }, { 0, 0, -2, 1.5, 0, -2 } }) },
	-- Ojo (dentro = -X, fuera = +X): rasgado y decidido.
	ojo = { lateral = true, cortes = {
		{ -2, 0.1, 0, -1.9, 4, 0 }, { -2, -2, 0, 0.7, -2.9, 0 }, { 2, 2, 0, 3.1, -1.4, 0 }, { -2, -1, 0, -1, -0.45, 0 },
	} },
	-- Cuerno, púa o diente: pirámide que acaba en punta hacia arriba (+Y), un poco echada atrás.
	punta = { cortes = junta(
		espejo({ { 2, -2, 0, 4, 2, 0 } }),
		{ { 0, -2, -2, 0, 2.6, -4 }, { 0, -2, 2, 0, 1.4, 4 } }
	), reserva = "cuna" },
	-- Aleta o pluma (fuera = +X): hoja que se afila hacia arriba y hacia fuera.
	hoja = { lateral = true, cortes = {
		{ -2, -2, 0, -4, 2.4, 0 }, { 2, 0.6, 0, 1.4, -3, 0 }, { 0, 0, -2, 0.55, 0.3, -2 }, { 0, 0, 2, 0.55, 0.3, 2 },
	}, reserva = "cuna" },
	-- Casco: cúpula facetada.
	casco = { cortes = junta(
		espejo({ { 1.05, 2, 0, 1, 1, 0 }, { 1.15, 0, -2, 1, 0, -1 }, { 1.1, 0, 2, 1, 0, 1 }, { 2, -0.7, 0, 2.6, -1, 0 } }),
		{ { 0, 2, -0.9, 0, 1.1, -1 }, { 0, 2, 0.9, 0, 1, 1 }, { 0, -0.6, -2, 0, -0.8, -2 } }
	) },
	cristal = { cortes = cristal(), reserva = "cuna" },
	-- Estrella de cinco puntas con relieve (para la cresta): cinco cometas que se juntan en el centro.
	estrella = { hacer = function()
		local puntas = {}
		for i = 0, 4 do
			local giro = CFrame.Angles(0, 0, i * math.pi * 2 / 5)
			local pico = giro * Vector3.new(0, 2.1, 0)
			local planos = {}
			for _, lado in { -1, 1 } do
				local valle = giro * Vector3.new(lado * 0.52, 0.72, 0)
				for _, cara in { -1, 1 } do
					local lomo = Vector3.new(0, 0, cara * 0.75)
					local n = (pico - valle):Cross(lomo - valle)
					if n:Dot(-valle) > 0 then
						n = -n
					end
					table.insert(planos, Tallado.plane(valle, n))
				end
				-- Corte con la punta de al lado, un pelo más allá para que se fundan.
				table.insert(planos, Tallado.plane(giro * Vector3.new(lado * 0.02, -0.02, 0), giro * Vector3.new(lado * 0.72, -0.52, 0)))
			end
			table.insert(puntas, Tallado.carve(Vector3.new(6, 6, 3), planos))
		end
		return Tallado.union(puntas)
	end },
}
Forja.FORMAS = FORMAS

local function talla(forma: Forma): BasePart
	if forma.hacer then
		return forma.hacer()
	end
	local planos = {}
	for _, c in forma.cortes :: { Corte } do
		table.insert(planos, Tallado.plane(Vector3.new(c[1], c[2], c[3]), Vector3.new(c[4], c[5], c[6])))
	end
	return Tallado.carve(Vector3.new(LADO, LADO, LADO), planos)
end

local tallando = false
-- Servidor (o Studio en modo Edit), una vez. Cede mientras talla; no repite nada si ya está.
function Forja.publicar(): boolean
	if ReplicatedStorage:FindFirstChild(ALMACEN) then
		return true
	end
	if tallando or (RunService:IsRunning() and not RunService:IsServer()) then
		return false
	end
	tallando = true
	local carpeta = Instance.new("Folder")
	carpeta.Name = ALMACEN
	for nombre, forma in FORMAS do
		local bien, pieza = pcall(talla, forma)
		if bien and pieza then
			pieza.Name = nombre
			pcall(function()
				(pieza :: any).SmoothingAngle = forma.suave or 0 -- caras planas y aristas vivas
			end)
			pieza.Parent = carpeta
		else
			warn("[MecaForja]", nombre, pieza) -- esa forma sale de reserva; las demás, talladas
		end
	end
	tallando = false
	carpeta.Parent = ReplicatedStorage
	return true
end

-- La pieza `nombre` con ese tamaño y ese sitio. otroLado = la de la izquierda en las formas laterales.
function Forja.pieza(nombre: string, size: Vector3, cf: CFrame, otroLado: boolean?): BasePart
	local forma = FORMAS[nombre]
	local carpeta = ReplicatedStorage:FindFirstChild(ALMACEN)
	local molde = carpeta and carpeta:FindFirstChild(nombre)
	local p: BasePart
	if molde then
		p = (molde :: BasePart):Clone()
	else
		p = Instance.new(if forma and forma.reserva == "cuna" then "WedgePart" else "Part")
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	end
	p.Name = "Chapa"
	p.Size = size
	p.CFrame = if otroLado and forma and forma.lateral then cf * CFrame.Angles(0, math.pi, 0) else cf
	return p
end

return Forja
