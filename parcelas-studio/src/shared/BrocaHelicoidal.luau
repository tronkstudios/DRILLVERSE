-- BROCA HELICOIDAL: el cono con rosca que llevan los mecas (y quien quiera la misma, como los robots).
-- Es UNA pieza de metal tallada de verdad: un cono al que se le abre una ranura que da vueltas sin
-- cortarse desde la boca hasta la punta. Al girar se ve subir la rosca hacia la base, como en un
-- sacacorchos. Nada de anillos de cubos apilados.
--
--   local piezas, largo = BrocaHelicoidal.poner(padre, cframe, largo, ancho, {
--       cuerpo = Color3, -- la rosca (metal)
--       helice = Color3, -- el fondo de la ranura
--       punta  = Color3, -- el remate de la punta
--       aro    = Color3, -- el collar que la une al antebrazo
--   }, { zurda = true, neon = true })
--   cframe = centro de la base, mirando hacia la punta (la broca crece hacia su LookVector).
--   Devuelve las piezas (ancladas, sin choque y sin masa: quien las use las suelda y las suelta).
--
-- Roblox solo deja tallar en el servidor: allí se hace UNA vez (publicar, unas décimas de segundo) y
-- queda en ReplicatedStorage.BrocasTalladas; todos la clonan y la estiran. Mientras no está, sale una
-- broca de reserva con las mismas medidas, hecha con discos redondos inclinados.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Tallado = require(script.Parent.Tallado)

local Broca = {}

local ALMACEN = "BrocasTalladas"
local LARGO, RADIO = 5, 1.35 -- medidas a las que se talla (luego se estira)
local CARAS = 18 -- lados del cono: con el suavizado se ve redondo
local CUARTOS = 18 -- cuartos de vuelta de rosca
local MENGUA = 0.935 -- cada cuarto es un poco más corto que el anterior: la rosca se aprieta hacia la punta
local HASTA = 0.86 -- parte del largo que lleva rosca; el resto es la punta lisa
local FONDO = 0.74 -- grosor del alma que se ve al fondo de la ranura

-- Radio del cono a una distancia z de la base.
local function radio(z: number): number
	return RADIO * math.clamp(1 - z / LARGO, 0, 1)
end

-- Cono entre dos alturas, con la base en el origen y la punta hacia -Z.
local function cono(largo: number, ancho: number): PartOperation
	local planos = {}
	local r = ancho * math.cos(math.pi / CARAS)
	for i = 0, CARAS - 1 do
		local a = math.pi * 2 * i / CARAS
		local fuera = Vector3.new(math.cos(a), math.sin(a), 0)
		table.insert(planos, Tallado.plane(fuera * r, (fuera * largo + Vector3.new(0, 0, -r)).Unit))
	end
	return Tallado.carve(Vector3.new(ancho * 2, ancho * 2, largo), planos, CFrame.new(0, 0, -largo / 2))
end

-- La rosca. La ranura se quita por cuartos de vuelta: cada corte ocupa su cuarto del cono y sus dos paredes
-- empiezan justo donde acaban las del cuarto anterior. Por eso da toda la vuelta sin un solo escalón.
local function rosca(zurda: boolean): PartOperation
	local suma = 0
	for k = 1, CUARTOS do
		suma += MENGUA ^ (k - 1)
	end
	local paso = (LARGO * HASTA - 0.4) / suma
	local cerca, lejos = { [0] = 0.4 }, {} -- los dos bordes de la ranura, a lo largo de la broca
	for k = 1, CUARTOS do
		cerca[k] = cerca[k - 1] + paso * MENGUA ^ (k - 1)
	end
	for k = 0, CUARTOS do
		lejos[k] = cerca[k] + 0.05 + 0.46 * MENGUA ^ k -- la ranura también se estrecha hacia la punta
	end
	local mano = if zurda then -1 else 1
	local function canto(k: number, z: number): Vector3 -- punto del borde del cono al empezar el cuarto k
		local a = mano * k * math.pi / 2
		return Vector3.new(math.cos(a) * radio(z), math.sin(a) * radio(z), -z)
	end
	local cortes = {}
	for k = 0, CUARTOS - 1 do
		local function pared(z, sentido: number): Part
			local a, b = canto(k, z[k]), canto(k + 1, z[k + 1])
			local eje = Vector3.new(0, 0, -(z[k] + z[k + 1]) / 2)
			local normal = (a - eje):Cross(b - eje)
			if normal.Z * sentido < 0 then
				normal = -normal
			end
			return Tallado.plane(eje, normal)
		end
		local giro = CFrame.Angles(0, 0, mano * (k + 0.5) * math.pi / 2 - math.pi / 4)
		-- El bloque se mete 0,02 en los cuartos vecinos: así no queda una lámina suelta entre los dos.
		local cuarto = giro * CFrame.new(1.98, 1.98, -(cerca[k] + lejos[k + 1]) / 2)
		table.insert(cortes, Tallado.carve(Vector3.new(4, 4, 3), { pared(cerca, 1), pared(lejos, -1) }, cuarto))
	end
	return Tallado.subtract(cono(LARGO, RADIO), cortes)
end

local function pieza(nombre: string, talla: PartOperation, carpeta: Folder)
	talla.Name = nombre
	-- Lo que mide y dónde cae respecto a la base, para volver a montarla a cualquier tamaño.
	talla:SetAttribute("Centro", talla.CFrame.Position)
	talla:SetAttribute("Medida", talla.Size)
	pcall(function()
		(talla :: any).SmoothingAngle = 35 -- redondea el cono y deja vivos los filos de la rosca
	end)
	talla.Parent = carpeta
end

local tallando = false
-- Servidor (o Studio en modo Edit), una vez. No repite nada si ya está. Cede mientras talla.
function Broca.publicar(): boolean
	local carpeta = ReplicatedStorage:FindFirstChild(ALMACEN)
	if carpeta then
		return true
	end
	if tallando or (RunService:IsRunning() and not RunService:IsServer()) then
		return false
	end
	tallando = true
	local nueva = Instance.new("Folder")
	nueva.Name = ALMACEN
	local bien, fallo = pcall(function()
		pieza("Rosca", rosca(false), nueva)
		pieza("RoscaZurda", rosca(true), nueva)
		pieza("Cono", cono(LARGO, RADIO), nueva)
	end)
	tallando = false
	if not bien then
		warn("[BrocaHelicoidal]", fallo)
		nueva:Destroy()
		return false
	end
	nueva.Parent = ReplicatedStorage -- entera o nada: nadie ve media broca
	return true
end

local function suelta(p: BasePart, color: Color3, padre: Instance?)
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	p.Parent = padre
	return p
end

local function disco(largo: number, ancho: number, cf: CFrame, color: Color3, padre: Instance?): BasePart
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = Vector3.new(largo, ancho, ancho)
	p.CFrame = cf * CFrame.Angles(0, math.pi / 2, 0) -- el eje del cilindro es X
	suelta(p, color, padre)
	return p
end

export type Colores = { cuerpo: Color3, helice: Color3, punta: Color3, aro: Color3 }
export type Opciones = { zurda: boolean?, neon: boolean?, aro: boolean? }

function Broca.poner(padre: Instance?, cf: CFrame, largo: number, ancho: number, colores: Colores, opciones: Opciones?): ({ BasePart }, number)
	local o: Opciones = opciones or {}
	local piezas: { BasePart } = {}
	local carpeta = ReplicatedStorage:FindFirstChild(ALMACEN)
	local k = Vector3.new(ancho / (RADIO * 2), ancho / (RADIO * 2), largo / LARGO)
	local function copia(nombre: string, color: Color3, escala: Vector3, donde: CFrame): BasePart
		local molde = (carpeta :: Instance):FindFirstChild(nombre) :: BasePart
		local p = molde:Clone()
		p.Size = (molde:GetAttribute("Medida") :: Vector3) * escala
		p.CFrame = donde * CFrame.new((molde:GetAttribute("Centro") :: Vector3) * escala)
		p.Material = Enum.Material.SmoothPlastic
		suelta(p, color, padre)
		table.insert(piezas, p)
		return p
	end
	if carpeta then
		local cuerpo = copia(if o.zurda then "RoscaZurda" else "Rosca", colores.cuerpo, k, cf)
		cuerpo.Name = "Rosca"
		cuerpo.Reflectance = 0.16
		cuerpo.CastShadow = true
		local alma = copia("Cono", colores.helice, Vector3.new(k.X * FONDO, k.Y * FONDO, k.Z * 0.97), cf)
		alma.Name = "Alma"
		if o.neon then
			alma.Material = Enum.Material.Neon
		end
		-- La punta tapa el final liso de la rosca: un pelo más gorda, para que no parpadee.
		local parte = 0.17
		local desde = largo * (1 - parte)
		local punta = copia("Cono", colores.punta, Vector3.new(k.X * parte * 1.16, k.Y * parte * 1.16, k.Z * parte * 1.03), cf * CFrame.new(0, 0, -desde))
		punta.Name = "Remate"
	else
		-- Reserva sin tallar: discos redondos, cada uno inclinado un poco más que el anterior.
		local n = 9
		local fino = largo * 0.86 / n
		for i = 1, n do
			local t = (i - 0.5) / n * 0.86
			local d = ancho * (1 - t)
			local ladeo = CFrame.Angles(0, 0, i * 1.9) * CFrame.Angles(0.16, 0, 0)
			local p = disco(fino * (if i % 2 == 1 then 1.12 else 0.9), if i % 2 == 1 then d else d * FONDO, cf * CFrame.new(0, 0, -largo * t) * ladeo,
				if i % 2 == 1 then colores.cuerpo else colores.helice, padre)
			p.Name = if i % 2 == 1 then "Rosca" else "Alma"
			table.insert(piezas, p)
		end
		for i = 1, 3 do -- la punta, en tres discos cada vez más finos
			local remate = disco(largo * 0.05, ancho * (0.15 - i * 0.035), cf * CFrame.new(0, 0, -largo * (0.835 + i * 0.048)), colores.punta, padre)
			remate.Name = "Remate"
			table.insert(piezas, remate)
		end
	end
	if o.aro ~= false then
		local grueso = ancho * 0.13
		local aro = disco(grueso, ancho * 1.12, cf * CFrame.new(0, 0, grueso * 0.35), colores.aro, padre)
		aro.Name, aro.Reflectance = "Aro", 0.16
		table.insert(piezas, aro)
	end
	return piezas, largo
end

return Broca
