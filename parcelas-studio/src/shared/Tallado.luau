-- Cristales y piedras facetadas hechas con las operaciones de sólidos de Roblox (CSG), sin subir
-- ninguna malla. Cada pieza es un bloque al que se le quitan los lados con otros bloques inclinados,
-- así que las aristas son vivas y las caras planas de verdad.
-- Roblox solo deja tallar en el servidor: allí se tallan todas UNA vez al arrancar (Tallado.publish)
-- y se dejan en ReplicatedStorage.PiezasTalladas. El cliente las clona y las estira. Si una pieza no
-- está (todavía tallándose, o falló) se devuelve nil y quien la usa pone bloques normales.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tallado = {}

-- La pieza que se talla tiene que estar dentro del juego: aquí no se ve ni choca.
local BENCH = ReplicatedStorage
local STOCK = "PiezasTalladas"
local BIG = 12 -- lado de los bloques que cortan (la pieza mide 1 x 2 x 1, más o menos)

local function block(size: Vector3, cf: CFrame): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- Quita todo lo que quede al otro lado del plano que pasa por `point` y mira hacia `normal`.
local function plane(point: Vector3, normal: Vector3): Part
	local n = normal.Unit
	local up = if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	return block(Vector3.new(BIG, BIG, BIG), CFrame.lookAt(point + n * BIG / 2, point + n * BIG, up))
end

local function finish(part: PartOperation): PartOperation
	part.UsePartColor = true
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

local function carve(size: Vector3, planes: { Part }, cf: CFrame?): PartOperation
	local base = block(size, cf or CFrame.new())
	base.Parent = BENCH
	local result = (base :: any):SubtractAsync(planes, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
	base:Destroy()
	for _, cutter in planes do
		cutter:Destroy()
	end
	return finish(result)
end

export type Crystal = { sides: number, taper: number, shoulder: number, tip: Vector3, bands: number, slant: number }
export type Band = { part: PartOperation, offset: CFrame, height: number }

-- Cristal de 2 de alto y 1 de ancho, con el pie en y = 0, cortado en bandas oblicuas.
-- taper = cuánto se abre de abajo arriba (rad); shoulder = altura donde empieza la punta;
-- tip = la punta (descentrada: ningún cristal de verdad es simétrico); slant = inclinación de las bandas.
local function buildCrystal(o: Crystal): { Band }
	local planes = {}
	local apothem = 0.5 * math.cos(math.pi / o.sides)
	for i = 0, o.sides - 1 do
		local a = math.pi * 2 * i / o.sides
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		table.insert(planes, plane(out * apothem + Vector3.new(0, o.shoulder, 0), out - Vector3.new(0, o.taper, 0)))
		-- Cara de la punta: pasa por la punta y por la arista del hombro (desigual en cada lado).
		local edge = out * apothem + Vector3.new(0, o.shoulder + 0.1 * math.sin(i * 2.3), 0)
		local along = Vector3.new(-math.sin(a), 0, math.cos(a))
		local normal = along:Cross(o.tip - edge)
		if normal.Y < 0 then
			normal = -normal
		end
		table.insert(planes, plane(o.tip, normal))
	end
	local whole = carve(Vector3.new(2, 4, 2), planes)
	whole.Parent = BENCH
	local bands = {}
	local axis = CFrame.Angles(0, 0.7, o.slant)
	local step = (2 + math.sin(o.slant)) / o.bands
	for i = 0, o.bands - 1 do
		local y = -math.sin(o.slant) * 0.5 + (i + 0.5) * step
		local slab = block(Vector3.new(BIG, step, BIG), CFrame.new(0, y, 0) * axis)
		-- La primera banda llega hasta el pie y la última hasta la punta, sin dejar restos.
		if i == 0 then
			slab.Size = Vector3.new(BIG, BIG, BIG)
			slab.CFrame = CFrame.new(0, y, 0) * axis * CFrame.new(0, step / 2 - BIG / 2, 0)
		elseif i == o.bands - 1 then
			slab.Size = Vector3.new(BIG, BIG, BIG)
			slab.CFrame = CFrame.new(0, y, 0) * axis * CFrame.new(0, BIG / 2 - step / 2, 0)
		end
		local ok, cut = pcall(function()
			return (whole :: any):IntersectAsync({ slab }, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
		end)
		slab:Destroy()
		if ok and cut then
			finish(cut)
			table.insert(bands, { part = cut, offset = cut.CFrame, height = (i + 0.5) / o.bands })
		end
	end
	whole:Destroy()
	return bands
end

-- Pie a ras de suelo: se recorta por debajo de y = 0.
local function buildRock(seed: number): PartOperation
	local rng = Random.new(seed)
	local planes = {}
	for i = 0, 6 do
		local a = math.pi * 2 * i / 7 + rng:NextNumber(-0.25, 0.25)
		local out = Vector3.new(math.cos(a), rng:NextNumber(-0.05, 0.5), math.sin(a))
		table.insert(planes, plane(Vector3.new(out.X, 0, out.Z) * rng:NextNumber(0.4, 0.5), out))
	end
	table.insert(planes, plane(Vector3.new(0, 0.42, 0), Vector3.new(0.35, 1, 0.2)))
	table.insert(planes, plane(Vector3.new(0, 0.4, 0), Vector3.new(-0.5, 1, -0.4)))
	return carve(Vector3.one, planes)
end

-- Herramientas sueltas para otros modelos (LuminariaService). Solo en el servidor. Gastan las piezas
-- que reciben, menos la primera de intersect.
Tallado.plane, Tallado.carve = plane, carve

function Tallado.shape(shape: string, size: Vector3, cf: CFrame): Part
	local part = block(size, cf)
	part.Shape = (Enum.PartType :: any)[shape]
	return part
end

local function operate(method: string, base: BasePart, others: { BasePart }): PartOperation
	base.Parent = BENCH
	local ok, result = pcall(function()
		return (base :: any)[method](base, others, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
	end)
	base.Parent = nil
	for _, other in others do
		other:Destroy()
	end
	if not ok then
		error(result, 2)
	end
	return finish(result)
end

function Tallado.union(parts: { BasePart }): PartOperation
	local base = table.remove(parts, 1) :: BasePart
	local result = operate("UnionAsync", base, parts)
	base:Destroy()
	return result
end

function Tallado.subtract(base: BasePart, cutters: { BasePart }): PartOperation
	local result = operate("SubtractAsync", base, cutters)
	base:Destroy()
	return result
end

function Tallado.intersect(base: BasePart, other: BasePart): PartOperation
	return operate("IntersectAsync", base, { other })
end

-- Lo que se talla al arrancar.
local CRYSTALS: { [string]: Crystal } = {
	prisma = { sides = 5, taper = 0.07, shoulder = 1.42, tip = Vector3.new(0.09, 2, -0.06), bands = 6, slant = 0.5 },
}
local ROCKS = 3

-- Servidor, una vez al arrancar. No bloquea: cada pieza aparece cuando está lista.
function Tallado.publish()
	local stock = Instance.new("Folder")
	stock.Name = STOCK
	stock.Parent = ReplicatedStorage
	local function try(name: string, build: () -> ())
		task.spawn(function()
			local ok, problem = pcall(build)
			if not ok then
				warn("[Tallado]", name, problem)
			end
		end)
	end
	for name, options in CRYSTALS do
		try(name, function()
			local bands = buildCrystal(options)
			assert(#bands == options.bands, "faltan franjas")
			local folder = Instance.new("Folder")
			folder.Name = "Cristal_" .. name
			folder:SetAttribute("Franjas", #bands)
			for i, band in bands do
				band.part.Name = tostring(i)
				band.part.Parent = folder
			end
			folder.Parent = stock
		end)
	end
	for seed = 1, ROCKS do
		try("roca " .. seed, function()
			local rock = buildRock(seed)
			rock.Name = "Roca_" .. seed
			rock.Parent = stock
		end)
	end
end

local function find(name: string): Instance?
	local stock = ReplicatedStorage:FindFirstChild(STOCK)
	return stock and stock:FindFirstChild(name)
end

-- Franjas del cristal, de abajo arriba (clonar antes de usar), o nil. offset = sitio de cada una en
-- un cristal de 1 de ancho y 2 de alto con el pie en el origen.
function Tallado.crystal(name: string): { Band }?
	local folder = find("Cristal_" .. name)
	local count = folder and folder:GetAttribute("Franjas")
	if not folder or not count then
		return nil
	end
	local bands = {}
	for i = 1, count do
		local part = folder:FindFirstChild(tostring(i)) :: PartOperation?
		if not part then
			return nil
		end
		bands[i] = { part = part, offset = part.CFrame, height = (i - 0.5) / count }
	end
	return bands
end

-- Trozo de roca de aristas vivas, de 1 x 1 x 1 aproximadamente y centrado. seed (1 a 3) cambia la forma.
function Tallado.rock(seed: number): PartOperation?
	return find("Roca_" .. seed) :: PartOperation?
end

return Tallado
