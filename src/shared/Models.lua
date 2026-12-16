-- Modelos originales de estilo voxel: TODO está hecho con bloques rectos, sin bolas
-- ni cilindros. Si más adelante hay modelos de Blender, sustituye estas funciones
-- por clones de los tuyos (mismos nombres).
local Settle = require(script.Parent.Settle)
local DrillModels = require(script.Parent.DrillModels)
local Drills = require(script.Parent.Config.Drills)

local Models = {}

local RAD = math.rad
local C = CFrame.new
local A = CFrame.Angles
local RGB = Color3.fromRGB
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local NEON = { Material = Enum.Material.Neon }
local STEEL = RGB(212, 218, 232)

-- Piezas que van unidas a una articulación (broca, brazo, pierna) en vez de al cuerpo.
local owners = setmetatable({}, { __mode = "k" })
local currentGroup = nil

local function P(parent, props)
	local part = Instance.new("Part")
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.Anchored = true
	for key, value in props do
		part[key] = value
	end
	if currentGroup then
		owners[part] = currentGroup
	end
	part.Parent = parent
	return part
end
Models.P = P

-- Bloque por tamaño y posición: box(padre, ancho, alto, fondo, cframe, color, extra)
local function box(parent, sx, sy, sz, cf, color, extra)
	local props = { Size = Vector3.new(sx, sy, sz), CFrame = cf, Color = color }
	for k, v in extra or {} do
		props[k] = v
	end
	return P(parent, props)
end
Models.box = box

local function dark(color, amount)
	return color:Lerp(BLACK, amount or 0.25)
end
local function light(color, amount)
	return color:Lerp(WHITE, amount or 0.25)
end
Models.dark, Models.light = dark, light

-- Crea una articulación invisible en cf; lo que construya fn se mueve con ella.
local function group(parent, name, cf, fn)
	local joint = box(parent, 0.2, 0.2, 0.2, cf, WHITE, { Name = name, Transparency = 1, CastShadow = false, CanQuery = false })
	joint:SetAttribute("Joint", true)
	local previous = currentGroup
	currentGroup = joint
	fn()
	currentGroup = previous
	return joint
end

-- Une todo al cuerpo. Las articulaciones usan un Weld "Joint" cuyo C0 anima el cliente.
local function weldAll(model, root)
	Settle.fix(model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			local to = owners[d] or root
			if d:GetAttribute("Joint") then
				local weld = Instance.new("Weld")
				weld.Name = "Joint"
				weld.Part0 = to
				weld.Part1 = d
				weld.C0 = to.CFrame:ToObjectSpace(d.CFrame)
				weld.Parent = d
			else
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = to
				weld.Part1 = d
				weld.Parent = d
			end
			d.Anchored = false
			d.Massless = true
			d.CanTouch = false
		end
	end
end

------------------------------------------------------------------ TEXTOS
local function label(gui, text, color)
	local l = Instance.new("TextLabel")
	l.Name = "Label"
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.Size = UDim2.fromScale(0.94, 0.84)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color or WHITE
	l.Text = text
	l.Parent = gui
	local stroke = Instance.new("UIStroke") -- contorno grueso: se lee de lejos
	stroke.Thickness = 3
	stroke.Color = RGB(30, 26, 44)
	stroke.Parent = l
	return l
end

-- Escribe en la cara delantera y trasera de un bloque.
function Models.writeOn(part, text, color)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Parent = part
		label(gui, text, color)
	end
end

-- Cambia el texto de un cartel ya hecho.
function Models.rewrite(part, text)
	for _, d in part:GetDescendants() do
		if d:IsA("TextLabel") then
			d.Text = text
		end
	end
end

-- Cartel de bloques con marco.
function Models.sign(parent, cf, width, height, text, color, name)
	box(parent, width + 1, height + 1, 0.8, cf, dark(color, 0.5))
	local board = box(parent, width, height, 1.2, cf, color, { Name = name or "Sign" })
	Models.writeOn(board, text)
	return board
end

-- Letrero de madera clavado en el suelo: dos postes, tablón con marco oscuro y texto grueso.
-- cf = punto del suelo bajo el centro del letrero, mirando hacia quien lo lee (-Z).
-- Sustituye a los textos flotantes del mapa.
function Models.postSign(parent, cf, width, height, text, color)
	local model = Instance.new("Model")
	model.Name = "Letrero"
	model:SetAttribute("Objeto", true)
	local wood = color or RGB(196, 150, 96)
	local post = dark(wood, 0.45)
	local lift = 1.6 -- hueco entre el suelo y el tablón
	for _, side in { -1, 1 } do
		box(model, 0.5, lift + height + 0.4, 0.5, cf * C(side * (width / 2 - 0.6), (lift + height + 0.4) / 2, 0.55), post)
	end
	box(model, width + 0.6, height + 0.6, 0.5, cf * C(0, lift + height / 2, 0), dark(wood, 0.55))
	local board = box(model, width, height, 0.7, cf * C(0, lift + height / 2, -0.05), wood, { Name = "Sign" })
	Models.writeOn(board, text, RGB(255, 248, 228))
	box(model, width + 0.9, 0.3, 0.9, cf * C(0, lift + height + 0.45, 0), dark(wood, 0.3)) -- tejadillo
	model.Parent = parent
	return model, board
end

-- Antes era un texto flotante (BillboardGui). Ahora es siempre un cartel físico:
--   sin desplazamiento: el texto va escrito en las dos caras de la propia pieza;
--   con desplazamiento: placa con marco y patas apoyada en el borde delantero de la
--   cara de arriba de la pieza, del tamaño pedido (recortado al ancho de la pieza).
-- Devuelve la etiqueta (su Parent es un SurfaceGui: admite .AlwaysOnTop = false).
function Models.billboard(part, text, size, offset, color)
	local width = size.X.Scale > 0 and size.X.Scale or size.X.Offset / 40
	local height = size.Y.Scale > 0 and size.Y.Scale or size.Y.Offset / 40
	if not offset or offset.Magnitude < 0.01 then
		Models.writeOn(part, text, color)
		return part:FindFirstChildOfClass("SurfaceGui").Label
	end
	width = math.min(width, part.Size.X)
	height = math.min(height, math.max(width * 0.3, 1.5), 8)
	local plate = Instance.new("Model")
	plate.Name = "Placa"
	plate:SetAttribute("Objeto", true)
	local base = part.CFrame * C(0, part.Size.Y / 2, -part.Size.Z / 2 + 0.6)
	local lift = 0.8
	for _, side in { -1, 1 } do
		box(plate, 0.4, lift + 0.2, 0.4, base * C(side * (width / 2 - 0.5), (lift + 0.2) / 2, 0), RGB(60, 56, 66))
	end
	box(plate, width + 0.5, height + 0.5, 0.4, base * C(0, lift + height / 2, 0.05), RGB(40, 36, 50))
	local board = box(plate, width, height, 0.5, base * C(0, lift + height / 2, -0.15), RGB(70, 66, 86), { Name = "Sign" })
	Models.writeOn(board, text, color)
	plate.Parent = part.Parent
	return board:FindFirstChildOfClass("SurfaceGui").Label
end

------------------------------------------------------------------ TALADROS
-- Broca en espiral: bloques cada vez más finos, cada uno girado un poco más.
-- Apunta hacia -Z de cf y gira alrededor de ese eje (articulación "Bit").
local function bit(parent, cf, length, width, color, tip, extra)
	group(parent, "Bit", cf, function()
		local rings = 7
		local step = length / rings
		for i = 1, rings do
			local w = width * (1 - 0.84 * (i - 1) / (rings - 1))
			local shade = i % 2 == 1 and color or dark(color, 0.32)
			box(parent, w, w, step * 1.02, cf * C(0, 0, -step * (i - 0.5)) * A(0, 0, RAD(20 * i)), shade, extra)
		end
		box(parent, width * 0.12, width * 0.12, step * 0.7, cf * C(0, 0, -length - step * 0.3), tip, NEON)
	end)
end
Models.bit = bit

-- La empuñadura (Handle) es vertical; el cuerpo y la broca miran hacia -Z.
local DRILL_BUILDERS = {}

local function genericDrill(tool, h, o)
	h.Size = Vector3.new(0.5, 1.3, 0.6)
	h.Color = o.grip
	local X, Y, Z = o.body.X, o.body.Y, o.body.Z
	local mid = 0.3 - Z / 2
	box(tool, X, Y, Z, C(0, 0.75, mid), o.color)
	box(tool, X * 0.7, Y * 0.7, 0.4, C(0, 0.75, 0.5), dark(o.color, 0.35)) -- motor trasero
	box(tool, X * 0.5, 0.25, Z * 0.7, C(0, 0.75 + Y / 2 + 0.1, mid), o.stripe)
	for _, side in { -1, 1 } do
		box(tool, 0.12, Y * 0.35, Z * 0.6, C(side * (X / 2 + 0.05), 0.75, mid), o.stripe)
	end
	local front = 0.3 - Z
	box(tool, X * 0.8, Y * 0.8, 0.4, C(0, 0.75, front - 0.2), dark(o.stripe, 0.2))
	bit(tool, C(0, 0.75, front - 0.4), o.bitLength, o.bitWidth, o.bit, o.tip, o.bitExtra)
end

DRILL_BUILDERS[2] = function(tool, h) -- Taladro de mano
	genericDrill(tool, h, {
		grip = RGB(60, 60, 70), color = RGB(255, 205, 40), stripe = RGB(45, 45, 60),
		body = Vector3.new(0.8, 0.9, 1.5), bit = STEEL, bitLength = 1.6, bitWidth = 0.7, tip = WHITE,
	})
end

DRILL_BUILDERS[3] = function(tool, h) -- Taladro eléctrico
	genericDrill(tool, h, {
		grip = RGB(35, 35, 45), color = RGB(255, 120, 30), stripe = RGB(35, 35, 45),
		body = Vector3.new(1, 1.1, 1.9), bit = STEEL, bitLength = 2.2, bitWidth = 1, tip = RGB(120, 220, 255),
	})
	box(tool, 0.9, 0.5, 0.9, C(0, -0.8, 0), RGB(80, 200, 255)) -- batería
end

DRILL_BUILDERS[5] = function(tool, h) -- Perforadora
	genericDrill(tool, h, {
		grip = RGB(45, 45, 50), color = RGB(230, 45, 55), stripe = RGB(255, 215, 60),
		body = Vector3.new(1.4, 1.4, 2.4), bit = RGB(150, 156, 175), bitLength = 3, bitWidth = 1.5, tip = RGB(255, 220, 60),
	})
	box(tool, 0.3, 0.6, 0.3, C(0, 1.8, 0), RGB(45, 45, 50)) -- asa superior
	box(tool, 0.3, 0.6, 0.3, C(0, 1.8, -1.4), RGB(45, 45, 50))
	box(tool, 0.3, 0.3, 1.7, C(0, 2.2, -0.7), RGB(45, 45, 50))
end

DRILL_BUILDERS[11] = function(tool, h) -- Taladro láser
	genericDrill(tool, h, {
		grip = RGB(120, 130, 160), color = RGB(240, 243, 255), stripe = RGB(0, 205, 255),
		body = Vector3.new(1.4, 1.4, 2.4), bit = RGB(0, 190, 255), bitLength = 3.6, bitWidth = 1.8, bitExtra = NEON, tip = WHITE,
	})
	local glow = Instance.new("PointLight")
	glow.Color = RGB(0, 210, 255)
	glow.Range = 10
	glow.Parent = h
end

DRILL_BUILDERS[12] = function(tool, h) -- Barrena Titán
	genericDrill(tool, h, {
		grip = RGB(50, 50, 60), color = RGB(45, 130, 120), stripe = RGB(255, 200, 60),
		body = Vector3.new(2.2, 2.2, 2.8), bit = RGB(235, 190, 95), bitLength = 5.5, bitWidth = 3, tip = RGB(120, 255, 220),
	})
	for _, side in { -1, 1 } do -- blindaje lateral
		box(tool, 0.35, 1.5, 1.8, C(side * 1.4, 0.75, -1.1), RGB(255, 200, 60))
	end
end

DRILL_BUILDERS[4] = function(tool, h) -- Taladro marino, con depósitos de aire
	genericDrill(tool, h, {
		grip = RGB(30, 70, 110), color = RGB(30, 160, 200), stripe = RGB(255, 236, 170),
		body = Vector3.new(1.1, 1.2, 2), bit = RGB(255, 140, 150), bitLength = 2.6, bitWidth = 1.2, tip = RGB(255, 250, 235),
	})
	for _, side in { -1, 1 } do
		box(tool, 0.4, 0.5, 1.6, C(side * 0.9, 1, -0.5), RGB(255, 206, 60))
	end
end

DRILL_BUILDERS[6] = function(tool, h) -- Taladro de cuarzo
	genericDrill(tool, h, {
		grip = RGB(80, 60, 130), color = RGB(150, 100, 235), stripe = RGB(255, 190, 232),
		body = Vector3.new(1.4, 1.4, 2.3), bit = RGB(255, 170, 235), bitLength = 3.2, bitWidth = 1.6, tip = WHITE,
	})
	for i, x in { -0.4, 0.1, 0.5 } do -- cristales en el lomo
		box(tool, 0.35, 0.9 + i % 2 * 0.5, 0.35, C(x, 2, -0.2 - i * 0.5), RGB(120, 230, 255), NEON)
	end
end

DRILL_BUILDERS[7] = function(tool, h) -- Taladro de vapor
	genericDrill(tool, h, {
		grip = RGB(70, 46, 34), color = RGB(186, 112, 62), stripe = RGB(240, 200, 96),
		body = Vector3.new(1.5, 1.5, 2.4), bit = RGB(196, 190, 180), bitLength = 3.2, bitWidth = 1.8, tip = RGB(255, 180, 60),
	})
	for i = 0, 1 do -- chimeneas
		box(tool, 0.45, 1.2, 0.45, C(0, 2, -0.2 - i * 0.9), RGB(96, 66, 50))
		box(tool, 0.65, 0.25, 0.65, C(0, 2.65, -0.2 - i * 0.9), RGB(240, 200, 96))
	end
end

DRILL_BUILDERS[8] = function(tool, h) -- Rompehielos
	genericDrill(tool, h, {
		grip = RGB(50, 70, 110), color = RGB(232, 244, 255), stripe = RGB(60, 150, 240),
		body = Vector3.new(1.6, 1.6, 2.4), bit = RGB(130, 220, 255), bitLength = 3.6, bitWidth = 2, tip = WHITE,
	})
	for _, side in { -1, 1 } do -- colmillos de hielo
		box(tool, 0.4, 0.4, 1.8, C(side * 1.1, 0.4, -2.4), RGB(170, 240, 255), NEON)
	end
end

DRILL_BUILDERS[9] = function(tool, h) -- Taladro de magma
	genericDrill(tool, h, {
		grip = RGB(40, 30, 34), color = RGB(76, 48, 52), stripe = RGB(255, 130, 20),
		body = Vector3.new(1.8, 1.8, 2.6), bit = RGB(255, 110, 20), bitLength = 3.9, bitWidth = 2.2, bitExtra = NEON, tip = RGB(255, 230, 90),
	})
	for i = 0, 2 do
		box(tool, 2.1, 0.25, 0.3, C(0, 0.75, 0 - i * 0.8), RGB(255, 170, 40), NEON)
	end
end

DRILL_BUILDERS[10] = function(tool, h) -- Barrena del faraón
	genericDrill(tool, h, {
		grip = RGB(30, 50, 120), color = RGB(255, 205, 70), stripe = RGB(36, 84, 200),
		body = Vector3.new(1.9, 1.8, 2.6), bit = RGB(255, 214, 100), bitLength = 4.4, bitWidth = 2.3, tip = RGB(40, 220, 210),
	})
	box(tool, 1.2, 1.2, 0.3, C(0, 2.3, -0.7), RGB(255, 226, 130)) -- disco solar
	box(tool, 0.6, 0.6, 0.5, C(0, 2.3, -0.7), RGB(255, 90, 50), NEON)
end

DRILL_BUILDERS[13] = function(tool, h) -- Taladro de tormenta
	genericDrill(tool, h, {
		grip = RGB(40, 44, 80), color = RGB(72, 82, 150), stripe = RGB(255, 236, 80),
		body = Vector3.new(2.2, 2.1, 2.9), bit = RGB(130, 170, 255), bitLength = 5.2, bitWidth = 2.8, bitExtra = NEON, tip = RGB(255, 250, 170),
	})
	for _, side in { -1, 1 } do -- bobinas
		for i = 0, 2 do
			box(tool, 0.5, 0.9, 0.4, C(side * 1.35, 1.2, 0 - i * 0.9), i % 2 == 0 and RGB(255, 236, 80) or WHITE, NEON)
		end
	end
end

DRILL_BUILDERS[14] = function(tool, h) -- Barrena Infinita
	genericDrill(tool, h, {
		grip = RGB(30, 26, 50), color = RGB(250, 250, 255), stripe = RGB(255, 90, 200),
		body = Vector3.new(2.4, 2.3, 3), bit = RGB(110, 255, 220), bitLength = 6.2, bitWidth = 3.2, bitExtra = NEON, tip = WHITE,
	})
	for i, color in { RGB(255, 90, 90), RGB(255, 206, 60), RGB(90, 230, 120), RGB(80, 170, 255) } do
		box(tool, 2.7, 0.4, 0.35, C(0, 1.4, 0.4 - i * 0.65), color, NEON)
	end
	local glow = Instance.new("PointLight")
	glow.Color = RGB(160, 255, 230)
	glow.Range = 12
	glow.Parent = h
end

-- Los taladros con diseño de brazo (guantelete sin mango) salen de DrillModels;
-- el resto usa los constructores de arriba.
local function buildDrill(into, handle, drill)
	local design = DrillModels.designOf(drill)
	if design then
		DrillModels.build(into, handle, design, { box = box, group = group })
	else
		DRILL_BUILDERS[drill.id](into, handle)
	end
end

function Models.drillTool(drill)
	local tool = Instance.new("Tool")
	tool.Name = drill.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("DrillId", drill.id)
	local handle = P(tool, { Name = "Handle", CFrame = CFrame.new() })
	buildDrill(tool, handle, drill)
	weldAll(tool, handle)
	handle.Anchored = false
	-- Empuñadura vertical en la mano, broca hacia delante (-Z).
	tool.Grip = C(0, 0, 0)
	return tool
end

-- Taladro de exposición (anclado) para los puestos.
function Models.drillDisplay(parent, drillId, cf, scale)
	local model = Instance.new("Model")
	model.Name = "Expo"
	local root = P(model, { Name = "Handle", CFrame = CFrame.new() })
	buildDrill(model, root, Drills[drillId])
	Settle.fix(model)
	model.PrimaryPart = root
	model:ScaleTo(scale or 1)
	model:PivotTo(cf)
	model.Parent = parent
	return model
end

------------------------------------------------------------------ ROBOTS MINEROS
local EYE = RGB(25, 25, 35)
local MINER_BUILDERS = {}

MINER_BUILDERS.Minibot = function(m, root)
	local blue = RGB(60, 150, 255)
	root.Size = Vector3.new(1.7, 1.2, 1.4)
	root.Color = blue
	box(m, 1.5, 1.2, 1.3, C(0, 1.25, 0), RGB(240, 243, 255))
	box(m, 1, 0.2, 0.9, C(0, 0.62, 0), dark(blue, 0.3)) -- cuello
	box(m, 1.2, 0.7, 0.1, C(0, 1.3, -0.7), EYE) -- pantalla
	box(m, 0.25, 0.3, 0.1, C(-0.3, 1.3, -0.76), RGB(90, 255, 220), NEON)
	box(m, 0.25, 0.3, 0.1, C(0.3, 1.3, -0.76), RGB(90, 255, 220), NEON)
	box(m, 0.15, 0.5, 0.15, C(0, 2.1, 0), RGB(80, 80, 95))
	box(m, 0.35, 0.35, 0.35, C(0, 2.5, 0), RGB(255, 70, 80), NEON)
	box(m, 0.8, 0.4, 0.1, C(0, 0.1, -0.72), RGB(255, 205, 50))
	for _, s in { -1, 1 } do
		box(m, 0.45, 0.5, 1.5, C(s * 0.6, -0.8, 0), RGB(45, 45, 60)) -- orugas
		box(m, 0.3, 0.8, 0.4, C(s * 1, 0, 0), dark(blue, 0.2))
	end
	bit(m, C(1, -0.25, -0.2), 1.3, 0.6, STEEL, WHITE)
end

MINER_BUILDERS.Topo = function(m, root)
	local fur = RGB(145, 98, 66)
	root.Size = Vector3.new(2, 1.8, 2)
	root.Color = fur
	box(m, 1.3, 0.8, 0.5, C(0, -0.1, -1.2), light(fur, 0.3)) -- hocico
	box(m, 0.5, 0.4, 0.3, C(0, 0.15, -1.5), RGB(255, 130, 165))
	for _, s in { -1, 1 } do
		box(m, 0.3, 0.35, 0.1, C(s * 0.55, 0.45, -1.03), EYE)
		box(m, 0.5, 0.4, 0.6, C(s * 0.6, -0.95, -0.2), dark(fur, 0.3))
		bit(m, C(s * 1.2, -0.4, -0.4), 1.4, 0.7, STEEL, WHITE)
	end
	box(m, 2.2, 0.3, 2.2, C(0, 1, 0), RGB(255, 205, 40)) -- casco
	box(m, 1.5, 0.6, 1.5, C(0, 1.4, 0), RGB(255, 205, 40))
	box(m, 0.5, 0.5, 0.3, C(0, 1.35, -0.85), RGB(255, 255, 200), NEON)
end

MINER_BUILDERS.Dron = function(m, root)
	root.Size = Vector3.new(1.6, 0.8, 1.6)
	root.Color = RGB(70, 215, 130)
	box(m, 1, 0.4, 1, C(0, 0.55, 0), RGB(50, 55, 70))
	box(m, 0.9, 0.35, 0.1, C(0, 0.05, -0.83), RGB(0, 255, 190), NEON)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box(m, 0.5, 0.25, 0.5, C(x, 0.1, z), RGB(50, 55, 70))
			box(m, 0.12, 0.2, 0.12, C(x * 1.2, 0.25, z * 1.2), RGB(50, 55, 70)) -- eje de la hélice
			box(m, 1.3, 0.1, 0.25, C(x * 1.2, 0.35, z * 1.2), WHITE)
			box(m, 0.25, 0.1, 1.3, C(x * 1.2, 0.35, z * 1.2), WHITE)
		end
	end
	bit(m, C(0, -0.4, 0) * A(RAD(-90), 0, 0), 1.4, 0.8, STEEL, WHITE)
end

MINER_BUILDERS.Excavadora = function(m, root)
	local yellow = RGB(255, 195, 25)
	root.Size = Vector3.new(2.2, 0.9, 2.6)
	root.Color = yellow
	for _, s in { -1, 1 } do
		box(m, 0.7, 0.9, 3, C(s * 1.3, -0.5, 0), RGB(45, 45, 55))
		box(m, 0.75, 0.3, 2, C(s * 1.3, -0.5, 0), RGB(120, 125, 140))
	end
	box(m, 1.5, 1.3, 1.4, C(0, 1.1, 0.4), yellow)
	box(m, 1.2, 0.7, 0.1, C(0, 1.25, -0.33), RGB(130, 215, 255))
	box(m, 1.7, 0.2, 1.6, C(0, 1.85, 0.4), dark(yellow, 0.35))
	box(m, 0.35, 0.35, 0.35, C(0, 2.1, 0.4), RGB(255, 120, 30), NEON)
	box(m, 0.5, 0.5, 1, C(0, 0.4, -1.7), dark(yellow, 0.2))
	bit(m, C(0, 0.2, -2.1), 1.8, 1.4, STEEL, RGB(255, 90, 60))
end

MINER_BUILDERS.MechaDorado = function(m, root)
	local gold = RGB(255, 195, 40)
	root.Size = Vector3.new(2, 1.8, 1.4)
	root.Color = gold
	box(m, 1.2, 1, 1.1, C(0, 1.45, 0), light(gold, 0.2))
	box(m, 0.8, 0.2, 0.8, C(0, 0.92, 0), RGB(65, 65, 85)) -- cuello
	box(m, 0.9, 0.3, 0.1, C(0, 1.5, -0.57), RGB(0, 240, 255), NEON)
	box(m, 0.3, 0.5, 0.3, C(0, 2.15, 0), RGB(255, 80, 90))
	box(m, 0.8, 0.8, 0.1, C(0, 0.1, -0.72), RGB(0, 240, 255), NEON)
	for _, s in { -1, 1 } do
		box(m, 0.7, 1.6, 0.8, C(s * 0.55, -1.6, 0), RGB(65, 65, 85))
		box(m, 0.9, 0.4, 1.2, C(s * 0.55, -2.2, -0.1), gold)
		box(m, 0.9, 0.9, 1.1, C(s * 1.4, 0.6, 0), light(gold, 0.15))
		box(m, 0.75, 0.8, 0.7, C(s * 1.4, -0.15, 0.15), RGB(65, 65, 85)) -- codo
		bit(m, C(s * 1.4, -0.1, -0.2), 2, 0.95, RGB(230, 240, 255), RGB(0, 240, 255))
	end
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = gold
	sparkle.Parent = root
end

-- Altura del centro de cada robot sobre el suelo, para que pisen y no floten.
-- Los robots nuevos están en RobotModels (se carga al usarlo: RobotModels usa Models).
-- "Robot+G" (dorado) y "Robot+A" (arcoíris) usan el modelo del robot normal, repintado.
local function splitMutation(minerId)
	local base, mutation = string.match(minerId, "^(.-)%+([GA])$")
	if base then
		return base, mutation
	end
	return minerId, nil
end

local BASE_HEIGHT = { Minibot = 1.1, Topo = 1.2, Dron = 5, Excavadora = 1, MechaDorado = 2.5 }
Models.MINER_HEIGHT = setmetatable({}, {
	__index = function(_, id)
		local base = splitMutation(id)
		return BASE_HEIGHT[base] or require(script.Parent.RobotModels).HEIGHT[base] or 2
	end,
})

-- Los que vuelan taladran desde arriba.
function Models.isFlyer(minerId)
	local base = splitMutation(minerId)
	if base == "Dron" then
		return true
	end
	local spec = require(script.Parent.RobotModels).SPECS[base]
	return spec ~= nil and spec.kind == "flyer"
end

local GOLD_TINT = RGB(255, 196, 40)
local function paintMutation(m, mutation)
	for _, part in m:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Root" and part.Transparency < 1 then
			if mutation == "G" then
				if part.Material == Enum.Material.Neon then
					part.Color = RGB(255, 244, 170)
				else
					part.Color = part.Color:Lerp(GOLD_TINT, 0.78)
					part.Material = Enum.Material.Metal
					part.Reflectance = 0.25
				end
			else
				-- Arcoíris: el color recorre el robot de abajo arriba y de lado a lado.
				local p = part.Position
				local hue = ((p.X + p.Y * 1.5 + p.Z) * 0.14) % 1
				if part.Material == Enum.Material.Neon then
					part.Color = Color3.fromHSV(hue, 0.35, 1)
				else
					part.Color = Color3.fromHSV(hue, 0.7, 1)
					part.Material = Enum.Material.Glass
					part.Reflectance = 0.15
				end
			end
		end
	end
	m:SetAttribute("Mutation", mutation)
end

-- El Root queda anclado: para mover el robot basta con mover esa pieza.
function Models.miner(minerId)
	local base, mutation = splitMutation(minerId)
	local m = Instance.new("Model")
	m.Name = minerId
	local root = P(m, { Name = "Root", CFrame = CFrame.new(), CanQuery = false, CanTouch = false })
	if MINER_BUILDERS[base] then
		MINER_BUILDERS[base](m, root)
	else
		require(script.Parent.RobotModels).build(m, root, base)
	end
	if mutation then
		paintMutation(m, mutation)
	end
	m.PrimaryPart = root
	weldAll(m, root)
	return m
end

------------------------------------------------------------------ ROCAS
-- Medidas en proporción al tamaño de la roca: { ancho, alto, fondo, x, y, z, giro }.
-- El primer bloque es la pieza principal. anchors = sitios donde asoma el mineral.
local ROCK_SHAPES = {
	mound = {
		height = 1.15, radius = 0.95,
		blocks = { { 1.2, 0.75, 1.2, 0, 0.375, 0 }, { 0.75, 0.5, 0.75, 0.55, 0.25, 0.35 }, { 0.7, 0.42, 0.7, -0.55, 0.21, -0.4 }, { 0.75, 0.35, 0.75, -0.05, 0.9, 0.05 } },
		anchors = { { -0.05, 1.08, 0.05 }, { 0.45, 0.76, -0.38 }, { -0.42, 0.76, 0.42 }, { 0.05, 0.45, -0.62 }, { 0.72, 0.5, 0.4 } },
	},
	pillar = {
		height = 2.15, radius = 0.75,
		blocks = { { 0.8, 1.7, 0.8, 0, 0.85, 0 }, { 1.1, 0.35, 1.1, 0, 0.175, 0 }, { 0.5, 0.8, 0.5, 0.5, 0.4, 0.3 }, { 0.58, 0.35, 0.58, 0.05, 1.86, 0 } },
		anchors = { { 0.05, 2.03, 0 }, { 0.42, 1.25, -0.1 }, { -0.42, 0.8, 0.1 }, { 0, 1.45, -0.42 }, { 0.5, 0.82, 0.3 }, { 0, 0.65, -0.45 } },
	},
	geode = {
		height = 1.35, radius = 0.95,
		blocks = { { 1.4, 0.3, 1.3, 0, 0.15, 0 }, { 1.3, 1.15, 0.35, 0, 0.6, 0.5 }, { 0.35, 0.85, 1, 0.58, 0.45, 0.05 }, { 0.35, 0.7, 1, -0.58, 0.4, 0.05 }, { 0.8, 0.3, 0.5, 0, 1.25, 0.45 } },
		inner = { 0.82, 0.22, 0.85, 0, 0.36, -0.05 },
		anchors = { { 0, 0.5, 0.12 }, { -0.24, 0.48, -0.12 }, { 0.26, 0.48, -0.16 }, { 0, 0.8, 0.32 }, { 0.3, 0.75, 0.3 } },
	},
	slab = {
		height = 1.05, radius = 1.05,
		blocks = { { 1.8, 0.4, 1.35, 0, 0.2, 0 }, { 1.3, 0.35, 1.05, 0.12, 0.57, 0.06 }, { 0.8, 0.3, 0.65, -0.1, 0.89, 0.1 } },
		anchors = { { -0.1, 1.04, 0.1 }, { 0.6, 0.76, -0.2 }, { -0.68, 0.41, -0.4 }, { 0.1, 0.55, -0.5 }, { -0.5, 0.76, 0.3 } },
	},
	stack = {
		height = 1.95, radius = 0.8,
		blocks = { { 1, 0.78, 1, 0, 0.39, 0 }, { 0.76, 0.66, 0.76, 0.06, 1.1, 0 }, { 0.5, 0.45, 0.5, 0, 1.65, 0.04 }, { 0.42, 0.42, 0.42, -0.62, 0.21, -0.4 } },
		anchors = { { 0, 1.87, 0.04 }, { 0.5, 0.42, 0.1 }, { -0.36, 1.12, 0 }, { 0, 0.4, -0.5 }, { 0.2, 1.15, -0.42 } },
	},
	arch = {
		height = 1.9, radius = 1.05,
		blocks = { { 1.8, 0.2, 0.9, 0, 0.1, 0 }, { 0.48, 1.3, 0.6, -0.62, 0.8, 0 }, { 0.48, 1.3, 0.6, 0.62, 0.8, 0 }, { 1.85, 0.42, 0.68, 0, 1.6, 0 } },
		anchors = { { 0, 1.32, 0 }, { -0.3, 1.82, 0 }, { 0.5, 1.82, 0.05 }, { -0.62, 0.9, -0.32 }, { 0.62, 0.6, -0.32 } },
	},
	cluster = {
		height = 1.9, radius = 0.85,
		blocks = { { 1.15, 0.4, 1.15, 0, 0.2, 0 }, { 0.6, 0.3, 0.6, 0.6, 0.15, -0.3 } },
		anchors = {},
	},
}

local ORE_SHAPES = {}
function ORE_SHAPES.nuggets(add, color, i)
	local s = 0.34 - i * 0.025
	add(s, s, s, 0, 0, 0, color, 0)
	add(s * 0.6, s * 0.6, s * 0.6, s * 0.75, -s * 0.15, s * 0.3, light(color, 0.3), 0)
end
function ORE_SHAPES.vein(add, color, i)
	add(0.62, 0.16, 0.17, 0, 0, 0, color, i * 90)
	add(0.17, 0.18, 0.46, 0.14, 0, 0.1, light(color, 0.18), i * 90)
end
function ORE_SHAPES.shards(add, color, i)
	add(0.2, 0.7 - i * 0.06, 0.2, 0, 0.12, 0, color, i * 90)
	add(0.13, 0.42, 0.13, 0.16, 0.04, 0.08, light(color, 0.35), i * 90)
end
function ORE_SHAPES.blocks(add, color, i)
	local s = 0.42 - i * 0.03
	add(s, s, s, 0, 0, 0, color, 0)
	add(s * 1.12, s * 0.25, s * 1.12, 0, 0, 0, light(color, 0.28), 0)
end
function ORE_SHAPES.rings(add, color, i)
	if i % 2 == 0 then
		add(0.2, 0.2, 0.2, 0, 0.05, 0, light(color, 0.4), 45)
		return
	end
	for _, s in { -1, 1 } do -- anillo cuadrado de pie con una gema dentro
		add(0.1, 0.62, 0.1, s * 0.26, 0.3, 0, color, 0)
		add(0.62, 0.1, 0.1, 0, 0.3 + s * 0.26, 0, color, 0)
	end
	add(0.3, 0.3, 0.3, 0, 0.3, 0, light(color, 0.5), 45)
end

-- Roca con mineral. Devuelve el bloque principal, que es el que lleva la etiqueta
-- "Rock"; el resto va dentro. position = punto del suelo.
function Models.rock(def, tier, position, scale)
	local shape = ROCK_SHAPES[def.shape] or ROCK_SHAPES.mound
	local s = (3.4 + math.min(tier * 0.15, 1.5) + math.random(0, 2) * 0.4) * (scale or 1)
	local stone = def.stone or RGB(150, 152, 160)
	local base = C(position) * A(0, RAD(math.random(0, 3) * 90), 0)
	local glow = (def.rare or def.glow) and NEON or nil
	local rock
	for i, b in shape.blocks do
		local tone = i == 1 and stone or (i % 2 == 0 and light(stone, 0.1) or dark(stone, 0.12))
		local part = box(rock, s * b[1], s * b[2], s * b[3], base * C(s * b[4], s * b[5], s * b[6]) * A(0, RAD(b[7] or 0), 0), tone, { CanCollide = true })
		if i == 1 then
			rock = part
			rock.Name = "Rock"
		end
	end
	-- Ribete oscuro en la base, para que la silueta se lea de lejos.
	local first = shape.blocks[1]
	box(rock, s * first[1] + 0.3, 0.35, s * first[3] + 0.3, base * C(0, 0.17, 0), dark(stone, 0.45), { CastShadow = false })
	if shape.inner then
		local n = shape.inner
		box(rock, s * n[1], s * n[2], s * n[3], base * C(s * n[4], s * n[5], s * n[6]), dark(def.color, 0.2), glow)
	end
	if def.shape == "cluster" then -- los propios cristales son la roca
		for i, c in { { 0.42, 1.4, 0, 0.05 }, { 0.32, 0.95, 0.4, 0.2 }, { 0.3, 0.8, -0.4, 0.12 }, { 0.26, 0.6, 0.14, -0.36 }, { 0.22, 0.45, -0.28, -0.36 } } do
			local at = base * C(s * c[3], s * 0.3, s * c[4])
			local tone = i % 2 == 1 and def.color or light(def.color, 0.22)
			box(rock, s * c[1], s * c[2], s * c[1], at * C(0, s * c[2] / 2, 0), tone, glow)
			box(rock, s * c[1] * 0.6, s * c[1] * 0.6, s * c[1] * 0.6, at * C(0, s * (c[2] + c[1] * 0.2), 0), light(tone, 0.4), NEON)
		end
	end
	for i, a in shape.anchors do
		local at = base * C(s * a[1], s * a[2], s * a[3])
		ORE_SHAPES[def.ore](function(w, h, d, x, y, z, color, turn, tilt)
			box(rock, s * w, s * h, s * d, at * A(0, RAD(turn or 0), RAD(tilt or 0)) * C(s * x, s * y, s * z), color, glow)
		end, def.color, i)
	end
	Settle.fix(rock)
	rock:SetAttribute("OreColor", def.color)
	rock:SetAttribute("Height", s * shape.height)
	rock:SetAttribute("Radius", s * shape.radius)
	if def.rare then
		local shine = Instance.new("ParticleEmitter")
		shine.Color = ColorSequence.new(light(def.color, 0.4))
		shine.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 0) })
		shine.Lifetime = NumberRange.new(0.8, 1.6)
		shine.Rate = 9
		shine.Speed = NumberRange.new(2, 5)
		shine.SpreadAngle = Vector2.new(60, 60)
		shine.LightEmission = 0.8
		shine.Parent = rock
		local lamp = Instance.new("PointLight")
		lamp.Color = def.color
		lamp.Range = 12
		lamp.Brightness = 1.2
		lamp.Parent = rock
	end
	return rock
end

------------------------------------------------------------------ DECORACIÓN
-- rng: generador con semilla, para que el mapa salga siempre igual.
local V = Vector3.new
local function pick3(rng, a, b, c)
	return ({ a, b, c })[rng:NextInteger(1, 3)]
end

function Models.tree(parent, pos, leaf, rng)
	local h = rng:NextInteger(5, 8)
	local bark = RGB(140, 88, 50)
	box(parent, 2, h, 2, C(pos + V(0, h / 2, 0)), bark, { CanCollide = true })
	for i = 0, 3 do -- raíces
		local turn = C(pos) * A(0, RAD(i * 90), 0)
		box(parent, 1, i % 2 == 0 and 1.4 or 0.9, 1.4, turn * C(0, i % 2 == 0 and 0.7 or 0.45, -1.5), dark(bark, 0.15))
	end
	local side = rng:NextInteger(0, 1) * 2 - 1
	box(parent, 1.8, 0.8, 0.8, C(pos + V(side * 1.8, h - 1.4, 0)), bark) -- rama
	box(parent, 2.4, 2.2, 2.4, C(pos + V(side * 3.4, h - 0.8, 0.2)), dark(leaf, 0.1))
	-- Copa en cuatro niveles.
	box(parent, 6, 1, 6, C(pos + V(0, h + 0.3, 0)), dark(leaf, 0.3))
	box(parent, 8, 2.6, 8, C(pos + V(0, h + 2, 0)), dark(leaf, 0.14))
	box(parent, 6, 2.4, 6, C(pos + V(0, h + 4.4, 0)), leaf)
	box(parent, 3.4, 1.8, 3.4, C(pos + V(0, h + 6.4, 0)), light(leaf, 0.18))
	box(parent, 2.6, 2.2, 2.6, C(pos + V(-side * 3.6, h + 3, 2.6)), leaf)
	box(parent, 2.2, 1.8, 2.2, C(pos + V(side * 3, h + 4, -2.8)), light(leaf, 0.12))
	local fruit = pick3(rng, RGB(255, 80, 80), RGB(255, 190, 60), RGB(255, 255, 255))
	for i = -1, 1 do
		box(parent, 0.8, 0.8, 0.5, C(pos + V(i * 2.4, h + 1.6 + (i + 1) % 2, 4.1)), fruit, { CastShadow = false })
	end
end

function Models.pine(parent, pos, leaf)
	box(parent, 1.6, 3, 1.6, C(pos + V(0, 1.5, 0)), RGB(118, 76, 46), { CanCollide = true })
	box(parent, 2.4, 0.7, 2.4, C(pos + V(0, 0.35, 0)), RGB(96, 62, 38))
	for i = 0, 3 do
		local w = 7 - i * 1.6
		box(parent, w, 1.4, w, C(pos + V(0, 3.4 + i * 2.2, 0)), dark(leaf, 0.18))
		box(parent, w - 1.1, 0.9, w - 1.1, C(pos + V(0, 4.5 + i * 2.2, 0)), i % 2 == 0 and leaf or light(leaf, 0.12))
	end
	box(parent, 0.8, 1.4, 0.8, C(pos + V(0, 12.2, 0)), light(leaf, 0.3))
end

function Models.flower(parent, pos, rng)
	local petal = pick3(rng, RGB(255, 90, 140), RGB(255, 255, 255), RGB(160, 120, 255))
	box(parent, 0.3, 1.2, 0.3, C(pos + V(0, 0.6, 0)), RGB(60, 160, 60), { CastShadow = false })
	box(parent, 0.9, 0.25, 0.4, C(pos + V(0.45, 0.5, 0)), RGB(86, 190, 80), { CastShadow = false })
	box(parent, 1.4, 0.4, 0.5, C(pos + V(0, 1.4, 0)), petal, { CastShadow = false })
	box(parent, 0.5, 0.5, 1.4, C(pos + V(0, 1.4, 0)), petal, { CastShadow = false })
	box(parent, 0.6, 0.8, 0.6, C(pos + V(0, 1.5, 0)), RGB(255, 214, 60), { CastShadow = false })
end

function Models.bush(parent, pos, color)
	box(parent, 3.6, 1.6, 2.8, C(pos + V(0, 0.8, 0)), dark(color, 0.14))
	box(parent, 2.4, 1.4, 2.2, C(pos + V(-0.4, 2.1, 0)), color)
	box(parent, 1.6, 1.6, 1.8, C(pos + V(1.8, 1, 0.8)), light(color, 0.12))
	for i = -1, 1 do
		box(parent, 0.5, 0.5, 0.4, C(pos + V(i * 1.1, 1 + i % 2 * 0.4, 1.5)), RGB(255, 90, 110), { CastShadow = false })
	end
end

function Models.mushroom(parent, pos, color)
	box(parent, 1.1, 2, 1.1, C(pos + V(0, 1, 0)), RGB(248, 238, 218))
	box(parent, 2.4, 0.4, 2.4, C(pos + V(0, 1.9, 0)), RGB(232, 214, 190))
	box(parent, 3.4, 1, 3.4, C(pos + V(0, 2.6, 0)), color)
	box(parent, 2.2, 0.8, 2.2, C(pos + V(0, 3.5, 0)), light(color, 0.12))
	box(parent, 0.8, 0.4, 0.8, C(pos + V(1.2, 3.2, 1.2)), WHITE)
	box(parent, 0.7, 0.7, 0.4, C(pos + V(-0.7, 2.6, 1.7)), WHITE)
	box(parent, 0.6, 1, 0.6, C(pos + V(-2, 0.5, 0.8)), RGB(248, 238, 218)) -- la pequeña
	box(parent, 1.4, 0.7, 1.4, C(pos + V(-2, 1.3, 0.8)), color)
end

-- Racimo de cristales rectos con punta escalonada y base de roca.
function Models.crystal(parent, pos, color, rng, big)
	local k = big and 2 or 1
	box(parent, 5 * k, 0.8, 4 * k, C(pos + V(0, 0.4, 0)), dark(color, 0.62), { CanCollide = true })
	for i, spot in { { 0, 0 }, { 1.8, 0.8 }, { -1.8, 0.6 }, { 0.9, -1.3 } } do
		local h = (i == 1 and rng:NextInteger(5, 8) or rng:NextInteger(2, 4)) * k
		local w = (i == 1 and 1.8 or 1.2) * k
		local tone = i % 2 == 1 and color or light(color, 0.2)
		local at = pos + V(spot[1] * k, 0.6, spot[2] * k)
		box(parent, w, h, w, C(at + V(0, h / 2, 0)), tone, { CanCollide = true })
		box(parent, w * 0.62, w * 0.6, w * 0.62, C(at + V(0, h + w * 0.3, 0)), light(tone, 0.3), NEON)
		box(parent, w * 0.3, h * 0.6, 0.3, C(at + V(0, h * 0.5, w / 2)), light(tone, 0.45), NEON)
	end
end

function Models.lamp(parent, pos, color)
	local metal = RGB(72, 76, 102)
	box(parent, 2.2, 0.8, 2.2, C(pos + V(0, 0.4, 0)), metal)
	box(parent, 1.4, 0.8, 1.4, C(pos + V(0, 1.2, 0)), light(metal, 0.15))
	box(parent, 0.8, 6, 0.8, C(pos + V(0, 4.6, 0)), metal, { CanCollide = true })
	box(parent, 2.2, 0.4, 2.2, C(pos + V(0, 7.6, 0)), metal)
	local bulb = box(parent, 1.6, 1.8, 1.6, C(pos + V(0, 8.7, 0)), color, NEON)
	for _, x in { -0.9, 0.9 } do
		for _, z in { -0.9, 0.9 } do
			box(parent, 0.3, 1.8, 0.3, C(pos + V(x, 8.7, z)), metal, { CastShadow = false })
		end
	end
	box(parent, 2.6, 0.5, 2.6, C(pos + V(0, 9.8, 0)), metal)
	box(parent, 1.2, 0.6, 1.2, C(pos + V(0, 10.3, 0)), RGB(255, 206, 50))
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 14
	glow.Brightness = 0.35
	glow.Parent = bulb
end

function Models.bench(parent, cf)
	local wood = RGB(206, 138, 78)
	for i = -1, 1 do
		box(parent, 6, 0.4, 0.6, cf * C(0, 1.6, i * 0.7), wood, { CanCollide = true })
	end
	for i = 0, 1 do
		box(parent, 6, 0.6, 0.3, cf * C(0, 2.5 + i * 0.9, 1.3), dark(wood, 0.1))
	end
	for _, x in { -2.3, 2.3 } do
		box(parent, 0.6, 1.4, 2.4, cf * C(x, 0.7, 0.1), RGB(72, 76, 102))
		box(parent, 0.5, 2.6, 0.4, cf * C(x, 2.7, 1.6), RGB(72, 76, 102))
	end
end

-- Caja con listones.
function Models.crate(parent, pos, s)
	local wood = RGB(204, 140, 78)
	box(parent, s, s, s, C(pos + V(0, s / 2, 0)), wood, { CanCollide = true })
	for _, y in { 0.12, 0.88 } do
		box(parent, s + 0.3, s * 0.18, s + 0.3, C(pos + V(0, s * y, 0)), dark(wood, 0.28))
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box(parent, s * 0.16, s * 0.6, s * 0.16, C(pos + V(x * s * 0.46, s / 2, z * s * 0.46)), dark(wood, 0.36))
		end
	end
end

-- Barril octogonal de bloques con aros de metal.
function Models.barrel(parent, pos, color)
	color = color or RGB(184, 112, 62)
	box(parent, 2.6, 3.6, 1.8, C(pos + V(0, 1.8, 0)), color, { CanCollide = true })
	box(parent, 1.8, 3.6, 2.6, C(pos + V(0, 1.8, 0)), light(color, 0.08), { CanCollide = true })
	for _, y in { 0.8, 2.8 } do
		box(parent, 2.9, 0.4, 2.1, C(pos + V(0, y, 0)), RGB(96, 102, 128))
		box(parent, 2.1, 0.5, 2.9, C(pos + V(0, y, 0)), RGB(96, 102, 128))
	end
	box(parent, 1.5, 0.3, 1.5, C(pos + V(0, 3.7, 0)), dark(color, 0.3))
end

-- Vagoneta llena de mineral; si rails > 0, con ese largo de vía.
function Models.cart(parent, cf, ore, rails)
	local metal = RGB(98, 106, 136)
	if rails and rails > 0 then
		for _, x in { -1.3, 1.3 } do
			box(parent, 0.4, 0.4, rails, cf * C(x, 0.5, 0), RGB(176, 182, 202))
		end
		for i = 0, math.floor(rails / 2) - 1 do
			box(parent, 4, 0.3, 0.8, cf * C(0, 0.15, -rails / 2 + 1 + i * 2), RGB(140, 92, 54))
		end
	end
	box(parent, 3.2, 0.6, 4, cf * C(0, 1.5, 0), dark(metal, 0.35))
	box(parent, 4, 2, 5, cf * C(0, 2.8, 0), metal, { CanCollide = true })
	box(parent, 4.5, 0.5, 5.5, cf * C(0, 3.9, 0), RGB(255, 196, 50))
	for _, x in { -1.7, 1.7 } do
		for _, z in { -1.4, 1.4 } do
			box(parent, 0.6, 1.3, 1.3, cf * C(x, 1.1, z), RGB(50, 54, 76))
			box(parent, 0.8, 0.5, 0.5, cf * C(x, 1.1, z), RGB(200, 206, 224))
		end
	end
	for i = 0, 5 do
		local s = i % 2 == 0 and 1.5 or 1.2
		box(parent, s, s, s, cf * C(i % 2 == 0 and -0.8 or 0.8, 4.4 + i % 3 * 0.3, -1.5 + math.floor(i / 2) * 1.5), i % 3 == 0 and light(ore, 0.25) or ore)
	end
end

-- Carretilla de mano con mineral.
function Models.barrow(parent, cf, ore)
	local red = RGB(235, 78, 66)
	box(parent, 2.6, 1.4, 3.4, cf * C(0, 2, 0), red, { CanCollide = true })
	box(parent, 3, 0.4, 3.8, cf * C(0, 2.8, 0), dark(red, 0.25))
	box(parent, 0.6, 1.6, 1.6, cf * C(0, 0.8, -2), RGB(50, 54, 76))
	for _, x in { -1, 1 } do
		box(parent, 0.4, 0.4, 3, cf * C(x, 1.9, 3), RGB(176, 116, 66))
		box(parent, 0.4, 1.4, 0.4, cf * C(x, 0.7, 1.4), RGB(72, 76, 102))
		box(parent, 1.1, 1.1, 1.1, cf * C(x * 0.65, 3.2, x * 0.7), ore)
		box(parent, 0.9, 0.9, 0.9, cf * C(x * 0.6, 3.1, -x * 0.8), light(ore, 0.25))
	end
end

-- Charca cuadrada (agua o lava) con borde de bloques en dos alturas.
function Models.pool(parent, pos, w, color, rim, neon)
	box(parent, w, 0.5, w, C(pos + V(0, 0.2, 0)), color, { CastShadow = false, Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	box(parent, w * 0.4, 0.3, w * 0.25, C(pos + V(-w * 0.12, 0.5, w * 0.14)), light(color, 0.3), { CastShadow = false, Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	box(parent, w * 0.2, 0.3, w * 0.2, C(pos + V(w * 0.25, 0.5, -w * 0.22)), light(color, 0.3), { CastShadow = false, Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	for _, s in { -1, 1 } do
		box(parent, w + 3, 1, 1.5, C(pos + V(0, 0.5, s * (w + 1.5) / 2)), rim, { CanCollide = true })
		box(parent, 1.5, 1.2, w, C(pos + V(s * (w + 1.5) / 2, 0.6, 0)), light(rim, 0.08), { CanCollide = true })
		box(parent, 2.4, 1.8, 2.4, C(pos + V(s * (w + 1) / 2, 0.9, s * (w + 1) / 2)), light(rim, 0.16), { CanCollide = true })
	end
end

function Models.crater(parent, pos, w)
	Models.pool(parent, pos, w, RGB(120, 125, 150), RGB(232, 236, 248))
	box(parent, w * 0.5, 0.5, w * 0.5, C(pos + V(0, 0.2, 0)), RGB(88, 92, 116), { CastShadow = false })
end

function Models.windmill(parent, pos)
	local at = function(x, y, z) return C(pos + V(x, y, z)) end
	local wall, red = RGB(250, 240, 220), RGB(225, 75, 65)
	box(parent, 10, 5, 10, at(0, 2.5, 0), RGB(150, 152, 165), { CanCollide = true })
	box(parent, 8.5, 12, 8.5, at(0, 10, 0), wall, { CanCollide = true })
	box(parent, 3, 4.5, 0.4, at(0, 2.3, 5), RGB(120, 76, 45))
	box(parent, 2.4, 2.4, 0.4, at(0, 11, 4.3), RGB(110, 200, 255))
	box(parent, 10.5, 1.6, 10.5, at(0, 16.6, 0), red)
	box(parent, 7, 2, 7, at(0, 18.4, 0), red)
	box(parent, 3.5, 2, 3.5, at(0, 20.4, 0), red)
	box(parent, 1.6, 1.6, 2.4, at(0, 16, 5.6), RGB(90, 60, 40))
	for i = 0, 3 do
		local blade = at(0, 16, 6.6) * A(0, 0, RAD(i * 90 + 20))
		box(parent, 0.6, 11, 0.4, blade * C(0, 5.5, 0), RGB(120, 76, 45))
		box(parent, 2.6, 8, 0.3, blade * C(1.5, 6.6, 0), WHITE)
	end
end

function Models.rocket(parent, pos)
	local at = function(x, y, z) return C(pos + V(x, y, z)) end
	local red, white = RGB(255, 70, 75), RGB(245, 246, 255)
	box(parent, 14, 1, 14, at(0, 0.5, 0), RGB(90, 95, 115), { CanCollide = true })
	box(parent, 5, 12, 5, at(0, 9, 0), white, { CanCollide = true })
	box(parent, 5.2, 1.2, 5.2, at(0, 6, 0), red)
	box(parent, 5.2, 1.2, 5.2, at(0, 13.5, 0), red)
	box(parent, 4, 2, 4, at(0, 16, 0), red)
	box(parent, 2.6, 2, 2.6, at(0, 18, 0), red)
	box(parent, 1.2, 2, 1.2, at(0, 20, 0), white)
	box(parent, 2.2, 2.2, 5.4, at(0, 10.5, 0), RGB(110, 205, 255))
	for _, s in { -1, 1 } do
		box(parent, 2.5, 4, 1, at(s * 3.5, 3.5, 0), red)
		box(parent, 1, 4, 2.5, at(0, 3.5, s * 3.5), red)
	end
	box(parent, 3, 1.5, 3, at(0, 2.2, 0), RGB(255, 170, 50), NEON)
end

-- Planeta cúbico con anillo cuadrado.
function Models.planet(parent, pos, color, w)
	box(parent, w, w, w, C(pos), color)
	box(parent, w * 1.02, w * 0.2, w * 1.02, C(pos + V(0, w * 0.15, 0)), light(color, 0.35))
	local r = w * 0.95
	for _, s in { -1, 1 } do
		box(parent, r * 2, 0.6, w * 0.25, C(pos + V(0, 0, s * r)), RGB(255, 220, 150))
		box(parent, w * 0.25, 0.6, r * 2 - w * 0.25, C(pos + V(s * r, 0, 0)), RGB(255, 220, 150))
	end
end

-- Marco de portal. Devuelve la lámina de dentro (la que se toca).
function Models.portal(parent, cf, color, width, height)
	local frame = dark(color, 0.45)
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			box(parent, 2, height / 3, 2.4, cf * C(s * (width / 2 + 1), height / 3 * (i + 0.5), 0), i % 2 == 0 and frame or color, { CanCollide = true })
		end
	end
	box(parent, width + 6, 2, 3, cf * C(0, height + 1, 0), frame)
	box(parent, width + 5, 0.6, 5, cf * C(0, 0.2, 0), frame, { CanCollide = true })
	return box(parent, width, height, 0.6, cf * C(0, height / 2, 0), color, { Name = "Portal", Material = Enum.Material.Neon, Transparency = 0.35 })
end

------------------------------------------------------------------ PUESTOS
-- cf = suelo, en el centro del mostrador; el frente mira a -Z.
function Models.stand(parent, cf, title, color, width)
	width = width or 14
	local model = Instance.new("Model")
	model.Name = title
	local wood, half = RGB(190, 128, 72), width / 2
	local counter = box(model, width, 3, 3.5, cf * C(0, 1.5, 0), wood, { Name = "Counter", CanCollide = true })
	box(model, width + 1, 0.6, 4.4, cf * C(0, 3.3, 0), light(wood, 0.45), { CanCollide = true })
	box(model, width + 0.1, 0.8, 3.7, cf * C(0, 0.4, 0), dark(wood, 0.35))
	for _, x in { -half + 0.5, half - 0.5 } do
		for _, z in { -1.2, 5 } do
			box(model, 1, 10, 1, cf * C(x, 5, z), RGB(245, 240, 230), { CanCollide = true })
		end
	end
	box(model, width, 6, 0.6, cf * C(0, 3, 5.4), dark(color, 0.25), { CanCollide = true }) -- pared trasera
	-- Toldo escalonado a rayas, con flecos.
	local stripes = math.floor(width / 2)
	local w = (width + 2) / stripes
	for i = 1, stripes do
		local x = -half - 1 + w * (i - 0.5)
		local tone = i % 2 == 1 and color or WHITE
		box(model, w, 0.8, 5, cf * C(x, 10.6, 3.6), tone)
		box(model, w, 0.8, 4, cf * C(x, 10, -0.8), tone)
		box(model, w, 1.4, 0.6, cf * C(x, 9.3, -2.9), tone)
	end
	Models.sign(model, cf * C(0, 13.4, 0), width - 1, 3.4, title, color)
	model.PrimaryPart = counter
	model.Parent = parent
	return model, counter
end

-- Piezas que el cliente anima (ver AmbienceController): "Spin" gira sobre el eje Y
-- de su pivote y "Bob" sube y baja.
local function animated(parent, tag, pivot, speed, fn)
	local model = Instance.new("Model")
	model.Name = tag
	fn(model)
	model.WorldPivot = pivot
	model:SetAttribute("Speed", speed)
	model:AddTag(tag)
	model.Parent = parent
	return model
end

-- Broca gigante que gira, apuntando hacia -Z de cf.
function Models.spinningBit(parent, cf, length, width, color, tip, speed)
	return animated(parent, "Spin", cf * A(RAD(90), 0, 0), speed or 1.5, function(model)
		bit(model, cf, length, width, color, tip)
	end)
end

-- Moneda cuadrada gigante, con el canto oscuro.
function Models.coin(parent, cf, w)
	box(parent, w, w, w * 0.22, cf, RGB(255, 196, 40))
	box(parent, w * 0.72, w * 0.72, w * 0.26, cf, RGB(255, 224, 96))
	box(parent, w * 0.2, w * 0.44, w * 0.3, cf, RGB(224, 148, 24))
end

-- Pieza central de la plaza: taladro gigante que gira sobre una fuente con luces.
function Models.statue(parent, pos)
	local at = function(x, y, z) return C(pos + V(x, y, z)) end
	local stone, navy, gold = RGB(236, 232, 226), RGB(54, 60, 92), RGB(255, 206, 50)
	box(parent, 30, 1, 30, at(0, 0.5, 0), dark(stone, 0.28), { CanCollide = true })
	box(parent, 28, 1, 28, at(0, 1, 0), stone, { CanCollide = true })
	for _, s in { -1, 1 } do -- borde de la fuente
		box(parent, 26, 1.6, 2, at(0, 2, s * 12), stone, { CanCollide = true })
		box(parent, 2, 1.6, 22, at(s * 12, 2, 0), stone, { CanCollide = true })
		box(parent, 26.6, 0.5, 2.6, at(0, 2.9, s * 12), gold)
		box(parent, 2.6, 0.5, 21.4, at(s * 12, 2.9, 0), gold)
	end
	local water = box(parent, 22, 0.6, 22, at(0, 1.9, 0), RGB(70, 190, 255), { CastShadow = false })
	local spray = Instance.new("ParticleEmitter")
	spray.Color = ColorSequence.new(RGB(225, 246, 255))
	spray.Size = NumberSequence.new(0.5, 0.1)
	spray.Lifetime = NumberRange.new(0.7, 1.1)
	spray.Rate = 45
	spray.Speed = NumberRange.new(9, 14)
	spray.SpreadAngle = Vector2.new(12, 12)
	spray.Acceleration = V(0, -28, 0)
	spray.Parent = water
	box(parent, 13, 4, 13, at(0, 3.6, 0), dark(stone, 0.12), { CanCollide = true })
	box(parent, 14, 0.8, 14, at(0, 5.8, 0), gold)
	for _, r in { 0, 90, 180, 270 } do -- el nombre del juego en los cuatro lados
		Models.sign(parent, C(pos) * A(0, RAD(r), 0) * C(0, 3.9, -6.9), 12, 2.6, "DRILLVERSE", navy)
	end
	box(parent, 8, 5, 8, at(0, 8.6, 0), stone, { CanCollide = true })
	box(parent, 9, 1.2, 9, at(0, 11.6, 0), navy)
	box(parent, 6, 2.4, 6, at(0, 13.2, 0), dark(stone, 0.2))
	for _, s in { -1, 1 } do
		for _, z in { -1, 1 } do -- farolillos de las esquinas
			box(parent, 2, 4.6, 2, at(s * 12, 4.6, z * 12), navy)
			local bulb = box(parent, 2.6, 2, 2.6, at(s * 12, 7.8, z * 12), RGB(255, 232, 150), NEON)
			local glow = Instance.new("PointLight")
			glow.Color = RGB(255, 226, 150)
			glow.Range = 16
			glow.Brightness = 0.5
			glow.Parent = bulb
		end
	end
	Models.spinningBit(parent, at(0, 14.8, 0) * A(RAD(90), 0, 0), 21, 9.6, RGB(222, 230, 246), gold, 1.1)
end

------------------------------------------------------------------ TIENDAS
-- cf = suelo, en el centro del edificio; el frente (mostrador) mira a -Z.
local function lampOn(parent, cf, color)
	box(parent, 0.5, 1.2, 0.5, cf * C(0, 0.6, 0), RGB(60, 60, 78))
	box(parent, 1.4, 1, 1.4, cf * C(0, -0.4, 0), color, NEON)
end

-- Local abierto por delante: suelo, paredes, mostrador, toldo, tejado y cartel.
local function shell(model, cf, o)
	local w, d, h = o.w, o.d, o.h
	local wall, trim, color = o.wall, o.trim, o.color
	local half, back = w / 2, d / 2
	box(model, w + 3, 0.8, d + 4, cf * C(0, 0.4, 0), dark(trim, 0.2), { CanCollide = true })
	box(model, w + 2, 0.3, d + 3, cf * C(0, 0.9, 0), RGB(240, 226, 200), { CanCollide = true })
	box(model, w, h, 1, cf * C(0, 1 + h / 2, back - 0.5), wall, { CanCollide = true })
	for _, s in { -1, 1 } do
		box(model, 1, h, d - 3, cf * C(s * (half - 0.5), 1 + h / 2, 1.5), wall, { CanCollide = true })
		box(model, 1.2, 2, d - 2.8, cf * C(s * (half - 0.5), 2, 1.5), trim)
		box(model, 1.8, h + 0.6, 1.8, cf * C(s * (half - 0.6), 1 + h / 2, -back + 2), trim, { CanCollide = true })
		box(model, 0.4, 3.4, 4.4, cf * C(s * (half + 0.05), 1 + h * 0.58, 1), WHITE) -- ventana
		box(model, 0.5, 2.6, 3.6, cf * C(s * (half + 0.1), 1 + h * 0.58, 1), RGB(130, 220, 255))
	end
	box(model, w + 0.2, 2, 0.3, cf * C(0, 2, back - 1.1), trim)
	-- Mostrador con ribete.
	local counter = box(model, w - 4, 3, 2.6, cf * C(0, 2.5, -back + 3.4), color, { Name = "Counter", CanCollide = true })
	box(model, w - 3.4, 0.6, 3.4, cf * C(0, 4.2, -back + 3.4), light(trim, 0.75), { CanCollide = true })
	box(model, w - 3.8, 0.7, 2.8, cf * C(0, 1.3, -back + 3.4), dark(color, 0.4))
	-- Tejado con cornisa.
	box(model, w + 1.6, 1.2, d + 1, cf * C(0, 1.6 + h, 0.4), trim, { CanCollide = true })
	box(model, w + 2.6, 0.7, d + 2, cf * C(0, 2.5 + h, 0.4), light(color, 0.2))
	-- Toldo a rayas en dos escalones con flecos.
	local stripes = math.floor(w / 2)
	local sw = (w + 1) / stripes
	for i = 1, stripes do
		local x = -half - 0.5 + sw * (i - 0.5)
		local tone = i % 2 == 1 and color or WHITE
		box(model, sw, 0.8, 2.6, cf * C(x, h + 0.2, -back - 0.4), tone)
		box(model, sw, 0.8, 2.6, cf * C(x, h - 0.7, -back - 2.6), tone)
		box(model, sw, 1.3, 0.5, cf * C(x, h - 1.5, -back - 3.8), i % 2 == 1 and dark(color, 0.12) or RGB(236, 236, 240))
	end
	for _, x in { -w * 0.3, 0, w * 0.3 } do
		lampOn(model, cf * C(x, h - 0.4, -back + 3), RGB(255, 236, 170))
	end
	-- Cartel grande con marco.
	Models.sign(model, cf * C(0, h + 5.6, -back + 0.6), w - 4, 4.6, o.title, color)
	for _, s in { -1, 1 } do
		box(model, 1, 1.6, 1, cf * C(s * (half - 5), h + 2.8, -back + 0.6), dark(color, 0.5))
	end
	model.PrimaryPart = counter
	return counter
end

local function newShop(parent, title)
	local model = Instance.new("Model")
	model.Name = title
	model.Parent = parent
	return model
end

-- Taller de taladros: un taladro gigante girando en el tejado y expositores.
function Models.drillShop(parent, cf)
	local model = newShop(parent, "Taladros")
	local orange, navy = RGB(255, 126, 30), RGB(60, 66, 96)
	local counter = shell(model, cf, { w = 26, d = 16, h = 11, wall = RGB(255, 226, 180), trim = navy, color = orange, title = "TALADROS" })
	-- Taladro del tejado.
	local roof = cf * C(0, 20.5, 4) * A(RAD(16), RAD(90), 0)
	box(model, 4, 4, 4, cf * C(0, 15.6, 4), navy)
	box(model, 6, 6, 9, roof * C(0, 0, 3), orange)
	box(model, 6.6, 1.6, 9.4, roof * C(0, 0, 3), RGB(255, 208, 50))
	box(model, 5, 5, 2, roof * C(0, 0, 8.2), navy)
	box(model, 5.2, 5.2, 1.4, roof * C(0, 0, -2), navy)
	Models.spinningBit(model, roof * C(0, 0, -2.6), 11, 5.6, RGB(214, 222, 240), RGB(255, 240, 150), 2.4)
	-- Panel de herramientas al fondo y taladros en el mostrador.
	box(model, 18, 6, 0.4, cf * C(0, 7.4, 6.8), RGB(150, 102, 62))
	for i = 0, 5 do
		box(model, 0.7, 3 + i % 3, 0.5, cf * C(-7.5 + i * 3, 7.4, 6.4), i % 2 == 0 and RGB(200, 206, 222) or RGB(240, 90, 60))
	end
	for i, id in { 3, 5, 4 } do
		Models.drillDisplay(model, id, cf * C(-12 + i * 6, 5.6, -4.4) * A(0, RAD(70), 0), 1.1)
	end
	-- Pedestales con los dos mejores, delante.
	for i, id in { 12, 11 } do
		local at = cf * C(i == 1 and 11 or -11, 1, -10.5)
		box(model, 5, 0.8, 5, at * C(0, 0, 0), navy, { CanCollide = true })
		box(model, 3.6, 2.6, 3.6, at * C(0, 1.4, 0), WHITE, { CanCollide = true })
		box(model, 4.2, 0.5, 4.2, at * C(0, 2.8, 0), RGB(255, 208, 50))
		local show = Models.drillDisplay(model, id, at * C(0, 4.4, 1) * A(RAD(20), RAD(i == 1 and 25 or -25), 0), id == 12 and 0.85 or 1.15)
		show.Name = "Destacado"
	end
	return model, counter
end

-- Robot de exposición (anclado).
function Models.minerDisplay(parent, minerId, cf, scale)
	local robot = Models.miner(minerId)
	robot.Name = "Expo"
	for _, d in robot:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		elseif d:IsA("WeldConstraint") or d:IsA("Weld") then
			d.Enabled = false
		end
	end
	robot:ScaleTo(scale or 1)
	robot:PivotTo(cf * C(0, math.min(Models.MINER_HEIGHT[minerId], 2.5) * (scale or 1), 0))
	robot.Parent = parent
	return robot
end

-- Fábrica de robots: cabeza de robot en el tejado, chimeneas y vitrinas.
function Models.robotShop(parent, cf)
	local model = newShop(parent, "Robots")
	local blue, steel = RGB(48, 138, 255), RGB(86, 96, 132)
	local counter = shell(model, cf, { w = 26, d = 16, h = 11, wall = RGB(212, 226, 246), trim = steel, color = blue, title = "ROBOTS MINEROS" })
	-- Cabeza de robot gigante.
	box(model, 10, 7, 7, cf * C(0, 17.6, 4.4), light(blue, 0.1))
	box(model, 10.6, 1, 7.6, cf * C(0, 21.3, 4.4), dark(blue, 0.3))
	box(model, 2.4, 3, 2.4, cf * C(0, 23.2, 4.4), steel)
	box(model, 2, 2, 2, cf * C(0, 25.4, 4.4), RGB(255, 80, 90), NEON)
	for _, s in { -1, 1 } do
		box(model, 1.4, 4, 4, cf * C(s * 5.6, 17.6, 4.4), steel)
		-- La cara asoma por encima del cartel.
		box(model, 2, 1.8, 0.4, cf * C(s * 2.5, 19.6, 0.8), RGB(120, 255, 230), NEON)
		-- Chimeneas con humo.
		box(model, 2.6, 8, 2.6, cf * C(s * 10, 17, 5), RGB(200, 92, 70))
		local top = box(model, 3.2, 1, 3.2, cf * C(s * 10, 21.4, 5), WHITE)
		local smoke = Instance.new("ParticleEmitter")
		smoke.Color = ColorSequence.new(WHITE)
		smoke.Size = NumberSequence.new(1, 3.2)
		smoke.Transparency = NumberSequence.new(0.35, 1)
		smoke.Lifetime = NumberRange.new(2, 3)
		smoke.Rate = 5
		smoke.Speed = NumberRange.new(4, 6)
		smoke.Parent = top
		-- Vitrinas.
		local at = cf * C(s * 11, 0.8, -10.5)
		box(model, 6, 1.2, 6, at * C(0, 0.4, 0), steel, { CanCollide = true })
		box(model, 5, 5.6, 5, at * C(0, 3.8, 0), RGB(170, 230, 255), { Transparency = 0.75, CanCollide = true, CastShadow = false })
		box(model, 6, 0.8, 6, at * C(0, 7, 0), blue)
		Models.minerDisplay(model, s < 0 and "MechaDorado" or "Excavadora", at * C(0, 1, 0), 0.92)
	end
	-- Cinta transportadora con piezas, al fondo.
	box(model, 20, 1.4, 3, cf * C(0, 5, 5.4), RGB(58, 62, 84))
	for i = 0, 4 do
		box(model, 1.6, 1.6, 1.6, cf * C(-8 + i * 4, 6.5, 5.4), i % 2 == 0 and RGB(255, 206, 50) or RGB(255, 100, 80))
	end
	for i, id in { "Minibot", "Topo", "Dron" } do
		Models.minerDisplay(model, id, cf * C(-12 + i * 6, 4.5, -4.6), 0.95)
	end
	return model, counter
end

-- Puesto de venta: tolva con mineral, montones, báscula y monedas.
function Models.sellShop(parent, cf)
	local model = newShop(parent, "Vender")
	local green, wood = RGB(44, 186, 84), RGB(170, 112, 66)
	local counter = shell(model, cf, { w = 22, d = 13, h = 10, wall = RGB(226, 246, 214), trim = wood, color = green, title = "VENDER" })
	-- Tolva del tejado, llena de mineral.
	for i = 0, 3 do
		box(model, 5 + i * 2.4, 1.8, 5 + i * 1.4, cf * C(0, 14 + i * 1.8, 2.4), i % 2 == 0 and RGB(150, 160, 186) or RGB(124, 134, 164))
	end
	local ores = { RGB(255, 206, 50), RGB(176, 72, 255), RGB(255, 60, 80), RGB(60, 150, 255), RGB(80, 230, 150), RGB(255, 140, 50) }
	for i = 0, 11 do
		box(model, 2.2, 2.2, 2.2, cf * C(-4.4 + i % 4 * 3, 20.8 + (i % 3) * 0.5, 0.2 + math.floor(i / 4) * 2.3) * A(0, RAD(i * 25), RAD(i * 15)), ores[i % #ores + 1])
	end
	-- Montones de mineral a los lados.
	for _, s in { -1, 1 } do
		local at = cf * C(s * 14, 0, -2)
		box(model, 6, 1.4, 7, at * C(0, 0.7, 0), wood, { CanCollide = true })
		for i = 0, 8 do
			local layer = i < 6 and 0 or 1
			box(model, 1.9, 1.9, 1.9, at * C(-1.6 + i % 3 * 1.6, 2 + layer * 1.5, layer == 0 and -1.6 + math.floor(i / 3) * 3 or 0) * A(0, RAD(i * 30), 0), ores[(i + s + 1) % #ores + 1])
		end
	end
	-- Báscula en el mostrador.
	box(model, 2, 0.8, 1.6, cf * C(0, 4.9, -3.1), RGB(70, 76, 104))
	box(model, 0.5, 2.6, 0.5, cf * C(0, 6, -3.1), RGB(255, 206, 50))
	box(model, 7, 0.5, 0.5, cf * C(0, 7.3, -3.1), RGB(255, 206, 50))
	for _, s in { -1, 1 } do
		box(model, 2.4, 0.4, 2, cf * C(s * 3.3, 5.5, -3.1), RGB(255, 222, 110))
		box(model, 0.2, 1.8, 0.2, cf * C(s * 3.3, 6.4, -3.1), RGB(90, 90, 110))
	end
	box(model, 1.2, 1.2, 1.2, cf * C(3.3, 6.2, -3.1), ores[2])
	-- Moneda gigante que gira sobre el cartel.
	local at = cf * C(0, 27, 1)
	animated(model, "Spin", C(at.Position), 1.6, function(m)
		Models.coin(m, at, 6)
	end)
	-- Plataforma de venta automática.
	local pad = box(model, 16, 0.5, 8, cf * C(0, 0.3, -15), RGB(80, 240, 120), { Name = "SellPad", Material = Enum.Material.Neon, CanCollide = true, CastShadow = false })
	box(model, 18, 0.5, 10, cf * C(0, 0.15, -15), RGB(26, 120, 60), { CanCollide = true, CastShadow = false })
	Models.postSign(model, cf * C(10.6, 0, -15) * A(0, RAD(90), 0), 6, 1.8, "Písame para\nvender")
	return model, counter, pad
end

-- Puesto de mejorar mina: flecha verde animada, plano y herramientas.
function Models.upgradeStand(parent, cf)
	local purple = RGB(160, 84, 240)
	local model, counter = Models.stand(parent, cf, "MEJORAR MINA", purple, 13)
	for i, color in { RGB(255, 206, 50), RGB(80, 200, 255), RGB(255, 100, 120) } do
		box(model, 1.5, 1.5, 1.5, cf * C(-6 + i * 2.4, 4.3, 0) * A(0, RAD(i * 25), 0), color)
	end
	box(model, 4, 0.2, 2.6, cf * C(3.6, 3.75, 0), RGB(90, 160, 255)) -- plano de la mina
	box(model, 2.6, 0.25, 0.3, cf * C(3.6, 3.8, 0.4), WHITE)
	box(model, 0.3, 0.25, 1.6, cf * C(3, 3.8, 0), WHITE)
	local at = cf * C(0, 18.4, 0)
	animated(model, "Bob", at, 2, function(m)
		box(m, 1.6, 2.6, 1.2, at * C(0, -1, 0), RGB(90, 235, 110), NEON)
		box(m, 4.4, 1.1, 1.2, at * C(0, 0.8, 0), RGB(90, 235, 110), NEON)
		box(m, 2.8, 1.1, 1.2, at * C(0, 1.9, 0), RGB(90, 235, 110), NEON)
		box(m, 1.2, 1.1, 1.2, at * C(0, 3, 0), RGB(150, 255, 160), NEON)
	end)
	return model, counter
end

-- Cambia el tamaño de un modelo manteniendo su base en cf.
function Models.resize(model, cf, k)
	local offset = cf:ToObjectSpace(model:GetPivot())
	model:ScaleTo(k)
	model:PivotTo(cf * (offset - offset.Position + offset.Position * k))
end

------------------------------------------------------------------ TABLONES, SEÑALES Y BANDERINES
-- Tablón con título y filas de texto por delante (-Z). Devuelve la pizarra.
function Models.board(parent, cf, width, height, title, color, rows)
	local wood = RGB(150, 98, 58)
	for _, s in { -1, 1 } do
		box(parent, 1.2, height + 3, 1.2, cf * C(s * (width / 2 + 0.2), (height + 3) / 2, 0), wood, { CanCollide = true })
		box(parent, 1.8, 0.8, 1.8, cf * C(s * (width / 2 + 0.2), height + 3.2, 0), RGB(255, 206, 50))
	end
	box(parent, width + 1.2, height + 0.8, 0.9, cf * C(0, height / 2 + 2, 0), dark(color, 0.45), { CanCollide = true })
	local face = box(parent, width, height, 1.1, cf * C(0, height / 2 + 2, 0), RGB(46, 42, 66), { Name = "Board" })
	Models.sign(parent, cf * C(0, height + 3.6, 0), width - 1, 2.8, title, color)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "List"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = face
	for i, text in rows do
		local l = label(gui, text, i <= 3 and #rows > 5 and RGB(255, 220, 90) or WHITE)
		l.Name = "R" .. i
		l.AnchorPoint = Vector2.zero
		l.Size = UDim2.new(1, -40, 1 / #rows, -8)
		l.Position = UDim2.new(0, 20, (i - 1) / #rows, 6)
		l.TextXAlignment = Enum.TextXAlignment.Left
	end
	return face
end

-- Señal única de todo el mapa: poste grueso recto y una tabla ancha por destino, con
-- ribete blanco y el color de su región. Se lee andando hacia el norte (-Z) y hacia el
-- sur. La tabla es más gruesa que el poste: nada atraviesa el texto.
-- arrows = { { texto, color, "W" | "E" | "N" | "S" } } de arriba abajo.
function Models.signpost(parent, pos, arrows)
	local W, H, GAP = 22, 3.6, 1.6
	local wood, trim = RGB(150, 98, 58), RGB(252, 252, 255)
	local top = 6 + #arrows * (H + GAP)
	box(parent, 5, 1, 5, C(pos + V(0, 0.5, 0)), RGB(90, 94, 120), { CanCollide = true })
	box(parent, 3.6, 1, 3.6, C(pos + V(0, 1.4, 0)), RGB(124, 128, 154), { CanCollide = true })
	box(parent, 1.8, top, 1.8, C(pos + V(0, top / 2, 0)), wood, { CanCollide = true })
	box(parent, 2.8, 1, 2.8, C(pos + V(0, top + 0.5, 0)), RGB(255, 206, 50))
	for i, arrow in arrows do
		local text, color, dir = arrow[1], arrow[2], arrow[3]
		local y = top - GAP - (i - 1) * (H + GAP) - H / 2
		local plate = box(parent, W, H, 3, C(pos + V(0, y, 0)), color, { Name = "Arrow" })
		box(parent, W + 0.8, H + 0.8, 2.4, C(pos + V(0, y, 0)), trim)
		local north, south = text, text
		if dir == "N" or dir == "S" then
			north = (dir == "N" and "▲  " or "▼  ") .. text
			south = (dir == "N" and "▼  " or "▲  ") .. text
		else -- punta escalonada hacia su lado, con el mismo ribete
			local side = dir == "E" and 1 or -1
			for k, h in { 5.6, 3.8, 1.8 } do
				local x = side * (W / 2 + k * 1.2 - 0.2)
				box(parent, 1.2, h, 3, C(pos + V(x, y, 0)), color)
				box(parent, 1.8, h + 0.8, 2.4, C(pos + V(x, y, 0)), trim)
			end
		end
		Models.writeOn(plate, north)
		for _, gui in plate:GetChildren() do
			if gui:IsA("SurfaceGui") and gui.Face == Enum.NormalId.Front then
				gui.Label.Text = south
			end
		end
	end
end

-- Cuerda de banderines entre dos puntos.
function Models.bunting(parent, a, b)
	local colors = { RGB(255, 90, 90), RGB(255, 206, 50), RGB(80, 210, 110), RGB(70, 160, 255), RGB(220, 110, 255) }
	local n = math.floor((b - a).Magnitude / 2.4)
	local function at(t)
		return a:Lerp(b, t) - V(0, math.sin(t * math.pi) * 2.2, 0)
	end
	for i = 1, n do
		local p, q = at((i - 1) / n), at(i / n)
		box(parent, 0.2, 0.2, (q - p).Magnitude, CFrame.lookAt(p:Lerp(q, 0.5), q), WHITE, { CastShadow = false })
		local flag = CFrame.lookAt(p:Lerp(q, 0.5), q) * A(0, RAD(90), 0)
		box(parent, 1.3, 0.9, 0.2, flag * C(0, -0.6, 0), colors[i % #colors + 1], { CastShadow = false })
		box(parent, 0.7, 0.6, 0.2, flag * C(0, -1.3, 0), colors[i % #colors + 1], { CastShadow = false })
	end
end

function Models.planter(parent, cf, width)
	box(parent, width, 1.6, 3, cf * C(0, 0.8, 0), RGB(250, 246, 236), { CanCollide = true })
	box(parent, width + 0.4, 0.5, 3.4, cf * C(0, 1.6, 0), RGB(214, 206, 196))
	box(parent, width - 0.6, 1.4, 2.2, cf * C(0, 2.3, 0), RGB(72, 186, 76))
	local colors = { RGB(255, 100, 150), RGB(255, 226, 80), RGB(255, 255, 255), RGB(170, 120, 255) }
	for i = 0, math.floor(width / 1.6) - 1 do
		box(parent, 0.8, 0.8, 0.8, cf * C(-width / 2 + 1.2 + i * 1.6, 3.2, i % 2 == 0 and -0.5 or 0.5), colors[i % #colors + 1], { CastShadow = false })
	end
end

return Models
