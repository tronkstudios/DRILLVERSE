-- Prisma de la Suerte: cinco puntas de cristal desiguales que salen de una roca índigo partida,
-- cada una con sus franjas de arcoíris oblicuas, y tres astillas que flotan. Es solo el dibujo: la
-- roca que se pica (vida, dueño, premio) sigue siendo la pieza "BloqueSuerte" del servidor.
-- Nada lleva etiquetas ni responde al ratón o a los choques. Los movimientos, en PrismaVisual.
local Tallado = require(script.Parent.Tallado)

local PrismaModel = {}

local RGB = Color3.fromRGB
PrismaModel.BANDS = 6
PrismaModel.HEIGHT = 6.4 -- la punta más alta; la roca que se pica mide lo mismo (LuckyService)
PrismaModel.WIDTH = 4.6

-- at = dónde nace, width/height = medidas, yaw = giro propio, lean = hacia fuera (rad), hue = en
-- qué color empieza. keep = etapa de desgaste hasta la que aguanta (la central, siempre).
PrismaModel.TIPS = {
	{ at = Vector3.new(-0.1, 0.5, -0.1), width = 2.1, height = 5.9, yaw = 0.2, lean = 0.06, toward = 2.6, hue = 0, keep = 3 },
	{ at = Vector3.new(1.0, 0.45, 0.35), width = 1.55, height = 4.1, yaw = 1.4, lean = 0.36, toward = 0.3, hue = 0.2, keep = 2 },
	{ at = Vector3.new(-1.1, 0.4, 0.45), width = 1.45, height = 3.3, yaw = 2.5, lean = 0.42, toward = 2.8, hue = 0.45, keep = 1 },
	{ at = Vector3.new(-0.55, 0.45, -1.05), width = 1.3, height = 4.5, yaw = 3.3, lean = 0.3, toward = 4.3, hue = 0.65, keep = 1 },
	{ at = Vector3.new(0.3, 0.35, 1.2), width = 1.2, height = 2.4, yaw = 4.4, lean = 0.4, toward = 1.35, hue = 0.85, keep = 0 },
}
local ROCKS = 7
local DARK = { RGB(56, 40, 104), RGB(74, 52, 134), RGB(44, 36, 86), RGB(66, 44, 116) }

local function plain(part: BasePart, name: string): BasePart
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Color de una franja: fraction = altura dentro del cristal (0-1), turn = cuánto ha girado el arcoíris.
function PrismaModel.color(hue: number, fraction: number, turn: number): Color3
	return Color3.fromHSV((hue + fraction * 0.82 + turn) % 1, 0.82, 1)
end

-- Una punta: lista de { part, base, fraction }. base = sitio respecto al pie del Prisma.
local function tip(parent: Instance, spec, foot: CFrame)
	local out = {}
	local scale = Vector3.new(spec.width, spec.height / 2, spec.width)
	local bands = Tallado.crystal("prisma")
	for i = 1, PrismaModel.BANDS do
		local part: BasePart
		local offset: CFrame
		local fraction = (i - 0.5) / PrismaModel.BANDS
		if bands then
			local source = bands[i]
			part = source.part:Clone()
			part.Size = source.part.Size * scale
			offset = CFrame.new(source.offset.Position * scale) * source.offset.Rotation
		else -- sin tallado: tramos cuadrados que se estrechan hacia la punta
			local width = spec.width * (if i == PrismaModel.BANDS then 0.35 elseif i == PrismaModel.BANDS - 1 then 0.6 else 0.78)
			part = Instance.new("Part")
			part.Size = Vector3.new(width, spec.height / PrismaModel.BANDS, width)
			offset = CFrame.new(0, spec.height * fraction, 0)
		end
		plain(part, "Franja" .. i)
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = 0.08
		part.Color = PrismaModel.color(spec.hue, fraction, 0)
		part.Parent = parent
		table.insert(out, { part = part, base = foot * offset, fraction = fraction })
	end
	return out
end

-- Hace el modelo completo en `origin` (el suelo, en el centro).
-- Devuelve model y las piezas que PrismaVisual mueve: tips[i] = { spec, foot, bands },
-- rocks[i] = { part, base, out }, cracks[i] y shards[i] = { part, ... }.
function PrismaModel.build(origin: CFrame)
	local model = Instance.new("Model")
	model.Name = "PrismaDeLaSuerte"
	local tips, rocks, cracks, shards = {}, {}, {}, {}
	for index, spec in PrismaModel.TIPS do
		local outward = CFrame.Angles(0, -spec.toward, 0)
		local foot = CFrame.new(spec.at) * outward * CFrame.Angles(0, 0, -spec.lean) * outward:Inverse() * CFrame.Angles(0, spec.yaw, 0)
		local folder = Instance.new("Model")
		folder.Name = "Punta" .. index
		folder.Parent = model
		tips[index] = { spec = spec, foot = foot, bands = tip(folder, spec, foot), model = folder }
	end
	for i = 1, ROCKS do
		local a = math.pi * 2 * i / ROCKS + 0.2 * math.sin(i * 7)
		local shape = Tallado.rock(1 + i % 3)
		local part: BasePart = if shape then shape:Clone() else Instance.new("Part")
		local tall = 1.7 + 0.7 * math.abs(math.sin(i * 2.1))
		part.Size = Vector3.new(1.9 + 0.3 * math.sin(i * 3), tall, 1.7)
		plain(part, "Roca" .. i)
		part.Material = Enum.Material.Slate
		part.Color = DARK[i % #DARK + 1]
		part.CastShadow = true
		part.Parent = model
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		rocks[i] = {
			part = part, out = out,
			base = CFrame.new(out * 1.65 + Vector3.new(0, tall * 0.32, 0)) * CFrame.Angles(0, -a + i, 0) * CFrame.Angles(0.12 * math.sin(i * 5), 0, 0.2),
		}
		-- Grieta con luz entre este trozo y el siguiente: por aquí corre la onda de cada golpe.
		local b = a + math.pi / ROCKS
		local crack = plain(Instance.new("Part"), "Grieta" .. i)
		crack.Size = Vector3.new(1.5, 0.16, 0.16)
		crack.Material = Enum.Material.Neon
		crack.Color = PrismaModel.color(i / ROCKS, 0, 0)
		crack.Parent = model
		cracks[i] = {
			part = crack, hue = i / ROCKS,
			base = CFrame.new(math.cos(b) * 1.65, 0.75, math.sin(b) * 1.65) * CFrame.Angles(0, -b, 0) * CFrame.Angles(0, 0, -0.75),
		}
	end
	local bands = Tallado.crystal("prisma")
	for i = 1, 3 do
		local part: BasePart = if bands then bands[PrismaModel.BANDS].part:Clone() else Instance.new("Part")
		part.Size = Vector3.new(0.42, 0.95 - i * 0.12, 0.42)
		plain(part, "Astilla" .. i)
		part.Material = Enum.Material.Neon
		part.Color = PrismaModel.color(i / 3, 0.2, 0)
		part.Parent = model
		shards[i] = { part = part, angle = math.pi * 2 * i / 3, height = 3 + i * 0.9 }
	end
	for _, list in tips do
		for _, band in list.bands do
			band.part.CFrame = origin * band.base
		end
	end
	for _, list in { rocks, cracks } do
		for _, item in list do
			item.part.CFrame = origin * item.base
		end
	end
	for _, item in shards do
		item.part.CFrame = origin * CFrame.Angles(0, item.angle, 0) * CFrame.new(2.5, item.height, 0) * CFrame.Angles(0, 0, 0.3)
	end
	return { model = model, origin = origin, tips = tips, rocks = rocks, cracks = cracks, shards = shards }
end

return PrismaModel
