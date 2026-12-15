-- TALLER DE MECHAS del mundo abierto: obra de los mechas que compras y peana del que llevas.
--
-- * Se monta al arrancar, sin tocar el mapa guardado: una plataforma al este de la zona de
--   llegada con la tienda (nave con mostrador, como la de taladros) y 60 parcelas, una por
--   jugador, enfrente de la tienda.
-- * Al comprar un mecha (MechaService.purchase guarda data.mechaBuild y avisa con
--   MechaPurchased), en tu parcela empieza la obra: cimientos con varillas, pila de chapas que
--   se gasta, grúa que gira hacia cada pieza, andamio que sube y las piezas del mecha cayendo de
--   abajo arriba en metal pelado; al final se pintan y se encienden las luces. Va con la hora
--   real (MechaService la termina aunque no estés aquí).
-- * El mecha se construye como maqueta a escala: los grandes son del tamaño de un planeta.
-- * Sin obra, la parcela es tu sitio para subirte: MechaService pone ahí el aviso y la
--   animación de subir al mecha equipado (MechaService.setDock / clearDock), sin estatua.
--
-- Remoto: ReplicatedStorage.RobotYard.Open (el servidor pide al cliente abrir la tienda de mechas).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobotSizes = require(Shared.Config.RobotSizes)
local MechaConfig = require(Shared.Mecha.MechaConfig)
local MechaModels = require(Shared.Mecha.MechaModels)
local World = require(Shared.Config.World)

local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)
local MechaService = require(script.Parent.MechaService)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local RGB = Color3.fromRGB
local rad = math.rad

local RobotYardService = {}

local BUILD_TICK = 0.5       -- pasos de las obras
local MAQUETTE_HEIGHT = 15   -- alto máximo de la maqueta del mecha en obra
local BAY = RobotSizes.BAY    -- lado de cada nave del astillero
local PARCEL = BAY
local HALL_H = 18            -- alto de las naves

local CONCRETE = RGB(168, 166, 160)
local STEEL = RGB(150, 156, 168)
local IRON = RGB(70, 72, 82)
local HAZARD = RGB(250, 196, 40)
local GLASS = RGB(150, 200, 230)
local DECK = { RGB(112, 116, 126), RGB(102, 106, 116) }

local yard          -- Model del taller
local deckY = 0     -- altura del suelo de la plataforma
local fieldParams   -- rayos solo al relieve
local remotes
local bays = {}      -- naves del astillero: { cf, model, label, shutter, index, owner }
local dockCf        -- plataforma para subirse al mecha  -- [i] = { cf, owner, sign, crane }
local players = {}  -- [Player] = { parcel, build }

------------------------------------------------------------------ AYUDAS
local function part(parent, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function deco(parent, size, cf, color, material)
	return part(parent, size, cf, color, material, { CanCollide = false, CanQuery = false, CanTouch = false })
end

local function group(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function write(p, text, face, color)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = gui
	return label
end

local function rayDown(x, z, top, params)
	local hit = workspace:Raycast(V(x, top, z), V(0, -top - 200, 0), params)
	return hit and hit.Position.Y, hit
end

------------------------------------------------------------------ TALLER
-- Quita plantas y piedras sueltas del sitio de la plataforma (el relieve y las extracciones no).
local function clearSite(cx, cz, w, d, y)
	local map = workspace:FindFirstChild("Map")
	if not map then
		return
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { map }
	local keep = { map:FindFirstChild("Relieve"), map:FindFirstChild("Spots") }
	for _, child in map:GetChildren() do
		if string.find(child.Name, "^Extraccion") then
			table.insert(keep, child)
		end
	end
	for _, p in workspace:GetPartBoundsInBox(C(cx, y + 40, cz), V(w + 10, 90, d + 10), overlap) do
		local kept = false
		for _, k in keep do
			if k and p:IsDescendantOf(k) then
				kept = true
				break
			end
		end
		if not kept and p.Size.X < 100 and p.Size.Z < 100 then
			p:Destroy()
		end
	end
end

local function buildShop(parent, cf)
	-- Nave de chapa con mostrador, abierta hacia la llegada (-Z local mira al oeste).
	local m = group(parent, "TiendaRobots")
	local w, d, h = 30, 22, 14
	deco(m, V(w, 0.6, d), cf * C(0, 0.3, 0), RGB(90, 94, 104), Enum.Material.DiamondPlate)
	local wallColor = RGB(214, 120, 52)
	part(m, V(w, h, 1), cf * C(0, h / 2, d / 2 - 0.5), wallColor, Enum.Material.CorrodedMetal)
	for _, s in { -1, 1 } do
		part(m, V(1, h, d), cf * C(s * (w / 2 - 0.5), h / 2, 0), wallColor, Enum.Material.CorrodedMetal)
		-- Columnas del frente.
		part(m, V(1.6, h, 1.6), cf * C(s * (w / 2 - 0.8), h / 2, -d / 2 + 0.8), IRON, Enum.Material.Metal)
		for i = 0, 2 do -- ventanas laterales
			deco(m, V(1.2, 3, 3.2), cf * C(s * (w / 2 - 0.5), 8, -5 + i * 5), GLASS, Enum.Material.Glass).Transparency = 0.3
		end
	end
	-- Tejado a dos aguas de chapa ondulada.
	for _, s in { -1, 1 } do
		part(m, V(w / 2 + 2, 0.6, d + 3), cf * C(s * w / 4, h + 2, 0) * A(0, 0, rad(-s * 16)), RGB(130, 136, 146), Enum.Material.DiamondPlate)
	end
	part(m, V(w, 4.5, 1), cf * C(0, h + 0.5, d / 2 - 0.5), wallColor, Enum.Material.CorrodedMetal)
	-- Letrero grande sobre la entrada.
	local sign = part(m, V(w - 4, 4, 0.8), cf * C(0, h + 2.5, -d / 2 - 0.6), RGB(38, 42, 58), Enum.Material.SmoothPlastic)
	write(sign, "TALLER DE MECHAS", Enum.NormalId.Front, HAZARD)
	for _, s in { -1, 1 } do
		local lamp = deco(m, V(1, 1, 1), cf * C(s * (w / 2 - 3), h + 0.2, -d / 2 - 1), HAZARD, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Range = 20
		light.Color = HAZARD
		light.Parent = lamp
	end
	-- Mostrador con caja registradora y piezas.
	local counter = part(m, V(16, 3.6, 2.6), cf * C(0, 2.1, -2), RGB(64, 68, 80), Enum.Material.Metal)
	deco(m, V(16.6, 0.4, 3.2), cf * C(0, 4.1, -2), STEEL, Enum.Material.DiamondPlate)
	deco(m, V(2.2, 1.6, 1.6), cf * C(5, 5, -2), RGB(40, 44, 56), Enum.Material.Metal)
	local screen = deco(m, V(1.8, 1, 0.1), cf * C(5, 5.3, -2.85), RGB(110, 230, 255), Enum.Material.Neon)
	write(screen, "$", Enum.NormalId.Front, RGB(30, 40, 60))
	for i = 0, 3 do -- tuercas y engranajes sobre la encimera
		local at = cf * C(-6 + i * 2.2, 4.75, -2)
		deco(m, V(1.4, 0.9, 1.4), at * A(0, rad(i * 25), 0), i % 2 == 0 and STEEL or HAZARD, Enum.Material.Metal)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ver mechas"
	prompt.ObjectText = "Taller de mechas"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	-- Estanterías del fondo con chapas, tornillería y bidones.
	for row = 0, 2 do
		deco(m, V(22, 0.4, 2.4), cf * C(0, 3 + row * 3.4, d / 2 - 2.2), RGB(80, 84, 94), Enum.Material.Metal)
		for k = 0, 6 do
			local s = 0.9 + (k + row) % 3 * 0.35
			deco(m, V(s * 1.6, s, s), cf * C(-9 + k * 3, 3.2 + row * 3.4 + s / 2, d / 2 - 2.2), ({ STEEL, HAZARD, RGB(120, 130, 160), IRON })[(k + row) % 4 + 1], Enum.Material.Metal)
		end
	end
	for _, s in { -1, 1 } do
		deco(m, V(0.6, 10.4, 2.4), cf * C(s * 11.2, 5.4, d / 2 - 2.2), IRON, Enum.Material.Metal)
	end
	-- Brazo robótico de exposición junto a la entrada (sin robots enteros a la venta).
	local arm = cf * C(-11, 0.6, -8)
	deco(m, V(2.4, 1, 2.4), arm * C(0, 0.5, 0), IRON, Enum.Material.Metal)
	deco(m, V(0.9, 4, 0.9), arm * C(0, 3, 0), HAZARD, Enum.Material.Metal)
	deco(m, V(0.8, 0.8, 3.4), arm * C(0, 5, -1.3) * A(rad(-25), 0, 0), HAZARD, Enum.Material.Metal)
	deco(m, V(0.5, 0.5, 1.2), arm * C(0, 5.3, -3.2), STEEL, Enum.Material.Metal)
	return m, prompt
end

-- Nave del astillero: suelo de hormigón, línea amarilla delante, persiana (bajada si está
-- libre), letrero con el número y lámpara colgada. Mira a su pasillo (-Z local).
local function buildBay(parent, index, cf)
	local m = group(parent, "Nave" .. index)
	local half = BAY / 2
	deco(m, V(BAY - 0.8, 0.25, BAY), cf * C(0, 0.12, 0), RGB(128, 128, 124), Enum.Material.Concrete)
	deco(m, V(BAY - 0.8, 0.28, 0.9), cf * C(0, 0.14, -half + 0.6), HAZARD, Enum.Material.SmoothPlastic)
	for i = 0, 4 do -- rayas de peligro en la entrada
		deco(m, V(1.2, 0.3, 0.92), cf * C(-half + 2.5 + i * 4.6, 0.15, -half + 0.6) * A(0, rad(35), 0), RGB(30, 30, 34), Enum.Material.SmoothPlastic)
	end
	-- Persiana de chapa ondulada: se ve con la nave libre y se sube al empezar una obra.
	local shutter = part(m, V(BAY - 1, HALL_H - 3, 0.4), cf * C(0, (HALL_H - 3) / 2, -half + 0.2), RGB(120, 132, 146), Enum.Material.DiamondPlate)
	shutter.Name = "Persiana"
	deco(m, V(BAY - 1, 1.2, 0.8), cf * C(0, HALL_H - 2.4, -half + 0.2), IRON, Enum.Material.Metal) -- cajón de la persiana
	-- Letrero con el número de nave (y el dueño mientras hay obra).
	local board = deco(m, V(10, 2.4, 0.4), cf * C(0, HALL_H - 0.4, -half - 0.1), RGB(34, 38, 52), Enum.Material.SmoothPlastic)
	local label = write(board, "NAVE " .. index, Enum.NormalId.Front, HAZARD)
	-- Lámpara de nave industrial.
	deco(m, V(0.2, 3, 0.2), cf * C(0, HALL_H - 1.5, 0), IRON, Enum.Material.Metal)
	deco(m, V(3, 0.8, 3), cf * C(0, HALL_H - 3.2, 0), IRON, Enum.Material.Metal)
	local bulb = deco(m, V(2, 0.3, 2), cf * C(0, HALL_H - 3.7, 0), RGB(255, 236, 190), Enum.Material.Neon)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Range = 26
	light.Angle = 100
	light.Brightness = 2
	light.Color = RGB(255, 236, 200)
	light.Parent = bulb
	return { cf = cf, model = m, label = label, shutter = shutter, index = index }
end

local function buildYard()
	local spec = RobotSizes.YARD
	local mapFolder = workspace:FindFirstChild("Map")
	local relieve = mapFolder and mapFolder:FindFirstChild("Relieve") or mapFolder or workspace.Terrain
	fieldParams = RaycastParams.new()
	fieldParams.FilterType = Enum.RaycastFilterType.Include
	fieldParams.FilterDescendantsInstances = { relieve, workspace.Terrain }

	-- La plataforma va a la altura del punto más alto del suelo que cubre, más un poco.
	local top, low = -math.huge, math.huge
	for i = 0, 8 do
		for j = 0, 6 do
			local x = spec.x - spec.width / 2 + spec.width * i / 8
			local z = spec.z - spec.depth / 2 + spec.depth * j / 6
			local y = rayDown(x, z, 600, fieldParams) or World.CAMP.center.Y
			top, low = math.max(top, y), math.min(low, y)
		end
	end
	deckY = top + 1.2
	clearSite(spec.x, spec.z, spec.width, spec.depth, low)

	yard = Instance.new("Model")
	yard.Name = "TallerDeMechas"
	yard.Parent = workspace
	local floor = group(yard, "Plataforma")
	-- Suelo de chapa en losas de dos tonos.
	local tilesX, tilesZ = 8, 3
	for i = 0, tilesX - 1 do
		for j = 0, tilesZ - 1 do
			local w, d = spec.width / tilesX, spec.depth / tilesZ
			part(floor, V(w, 1.2, d), C(spec.x - spec.width / 2 + w * (i + 0.5), deckY - 0.6, spec.z - spec.depth / 2 + d * (j + 0.5)), DECK[(i + j) % 2 + 1], Enum.Material.DiamondPlate)
		end
	end
	-- Pilares hasta el suelo y barandilla.
	for i = 0, 8 do
		for j = 0, 3 do
			local x = spec.x - spec.width / 2 + 2 + (spec.width - 4) * i / 8
			local z = spec.z - spec.depth / 2 + 2 + (spec.depth - 4) * j / 3
			local g = rayDown(x, z, deckY - 1, fieldParams) or (deckY - 6)
			local h = deckY - 1.2 - g + 2
			if h > 0.5 then
				deco(floor, V(2, h, 2), C(x, g - 2 + h / 2, z), IRON, Enum.Material.Metal)
			end
		end
	end
	for _, s in { -1, 1 } do
		for i = 0, 14 do
			local x = spec.x - spec.width / 2 + 5 + i * (spec.width - 10) / 14
			deco(floor, V(0.4, 3, 0.4), C(x, deckY + 1.5, spec.z + s * (spec.depth / 2 - 0.4)), HAZARD, Enum.Material.Metal)
		end
		deco(floor, V(spec.width - 8, 0.4, 0.4), C(spec.x, deckY + 3, spec.z + s * (spec.depth / 2 - 0.4)), HAZARD, Enum.Material.Metal)
	end
	-- Rampas: tres hacia la llegada (oeste) y tres al campo (este).
	for _, s in { -1, 1 } do
		for _, dz in { -spec.depth / 3, 0, spec.depth / 3 } do
			local edge = spec.x + s * spec.width / 2
			local g = rayDown(edge + s * 10, spec.z + dz, deckY + 5, fieldParams) or (deckY - 4)
			local drop = math.max(deckY - g, 0.5)
			local length = math.max(drop * 3.2, 8)
			-- La cuña es alta por +Z local: ese lado va pegado al borde de la plataforma.
			local wedge = Instance.new("WedgePart")
			wedge.Size = V(24, drop, length)
			wedge.CFrame = C(edge + s * length / 2, g + drop / 2, spec.z + dz) * A(0, rad(s == 1 and -90 or 90), 0)
			wedge.Color = DECK[2]
			wedge.Material = Enum.Material.DiamondPlate
			wedge.Anchored = true
			wedge.Name = "Rampa"
			wedge.Parent = floor
		end
	end

	-- Tienda en la franja oeste (mirando a la llegada). En medio, el astillero: dos filas de
	-- naves a los lados de un pasillo, con pórtico, tabiques, vigas de grúa puente y luces.
	-- Al fondo del pasillo, la plataforma para subirte a tu mecha.
	local west = spec.x - spec.width / 2
	local shopCf = CFrame.lookAt(V(west + 18, deckY, spec.z), V(west - 100, deckY, spec.z))
	local _, prompt = buildShop(yard, shopCf)
	prompt.Triggered:Connect(function(player)
		remotes.Open:FireClient(player)
	end)

	local hall = group(yard, "Astillero")
	local count = RobotSizes.BAYS_PER_ROW
	local x0 = west + 36
	local x1 = x0 + count * BAY
	local aisle = RobotSizes.AISLE / 2
	local wallColor = RGB(96, 110, 128)
	local index = 0
	for _, side in { -1, 1 } do
		local zc = spec.z + side * (aisle + BAY / 2)
		local zBack = spec.z + side * (aisle + BAY)
		local front = spec.z + side * aisle
		-- Pared del fondo y tabiques entre naves.
		part(hall, V(x1 - x0 + 0.8, HALL_H, 0.8), C((x0 + x1) / 2, deckY + HALL_H / 2, zBack + side * 0.4), wallColor, Enum.Material.DiamondPlate)
		for i = 0, count do
			local x = x0 + i * BAY
			part(hall, V(0.8, HALL_H, BAY), C(x, deckY + HALL_H / 2, zc), wallColor, Enum.Material.DiamondPlate)
			-- Pilar delantero con franjas de peligro abajo.
			part(hall, V(1.6, HALL_H + 2, 1.6), C(x, deckY + (HALL_H + 2) / 2, front), IRON, Enum.Material.Metal)
			for k = 0, 2 do
				deco(hall, V(1.7, 0.8, 1.7), C(x, deckY + 0.8 + k * 1.6, front), k % 2 == 0 and HAZARD or RGB(30, 30, 34), Enum.Material.SmoothPlastic)
			end
			-- Viga sobre el tabique.
			deco(hall, V(1, 1.2, BAY + 1), C(x, deckY + HALL_H + 1.4, zc), IRON, Enum.Material.Metal)
		end
		-- Vigas de la grúa puente a lo largo, delante y detrás.
		for _, z in { front, zBack } do
			deco(hall, V(x1 - x0 + 2, 1.4, 1.4), C((x0 + x1) / 2, deckY + HALL_H + 2.6, z), HAZARD, Enum.Material.Metal)
		end
		-- Las naves, mirando al pasillo.
		for i = 1, count do
			index += 1
			local at = V(x0 + (i - 0.5) * BAY, deckY, zc)
			bays[index] = buildBay(hall, index, CFrame.lookAt(at, at - V(0, 0, side)))
		end
	end
	-- Luces de suelo a los lados del pasillo.
	for _, side in { -1, 1 } do
		deco(hall, V(x1 - x0, 0.2, 0.5), C((x0 + x1) / 2, deckY + 0.1, spec.z + side * (aisle - 1.2)), RGB(120, 220, 255), Enum.Material.Neon)
	end
	-- Pórtico de entrada con el nombre, mirando a la tienda.
	for _, side in { -1, 1 } do
		part(hall, V(2, HALL_H + 6, 2), C(x0 - 3, deckY + (HALL_H + 6) / 2, spec.z + side * (aisle - 0.5)), HAZARD, Enum.Material.Metal)
	end
	local arch = part(hall, V(2, 4, RobotSizes.AISLE + 2), C(x0 - 3, deckY + HALL_H + 4.5, spec.z), RGB(34, 38, 52), Enum.Material.SmoothPlastic)
	write(arch, "ASTILLERO DE MECHAS", Enum.NormalId.Left, HAZARD)

	-- Plataforma redonda para subirse al mecha, al fondo del pasillo.
	local padAt = V((x1 + spec.x + spec.width / 2) / 2, deckY, spec.z)
	local pad = group(yard, "PlataformaDeSubida")
	part(pad, V(0.5, 32, 32), C(padAt + V(0, 0.2, 0)) * A(0, 0, rad(90)), HAZARD, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, CanCollide = false })
	part(pad, V(0.7, 29, 29), C(padAt + V(0, 0.35, 0)) * A(0, 0, rad(90)), RGB(52, 56, 70), Enum.Material.DiamondPlate, { Shape = Enum.PartType.Cylinder })
	part(pad, V(0.75, 10, 10), C(padAt + V(0, 0.38, 0)) * A(0, 0, rad(90)), RGB(34, 38, 52), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	for i = 0, 3 do
		local a = rad(45 + i * 90)
		local at = padAt + V(math.cos(a) * 15.5, 0, math.sin(a) * 15.5)
		deco(pad, V(0.8, 8, 0.8), C(at + V(0, 4, 0)), IRON, Enum.Material.Metal)
		local lamp = deco(pad, V(1.4, 1.4, 1.4), C(at + V(0, 8.6, 0)), HAZARD, Enum.Material.Neon)
		local glow = Instance.new("PointLight")
		glow.Range = 18
		glow.Color = HAZARD
		glow.Parent = lamp
	end
	local post = CFrame.lookAt(padAt + V(-17, 0, 12), padAt + V(-40, 0, 12))
	deco(pad, V(0.5, 7, 0.5), post * C(0, 3.5, 0), IRON, Enum.Material.Metal)
	local board = deco(pad, V(9, 3, 0.4), post * C(0, 7, 0), RGB(34, 38, 52), Enum.Material.SmoothPlastic)
	write(board, "SUBE A TU MECHA", Enum.NormalId.Front, HAZARD)
	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.ActionText = "Tienda de mechas"
	shopPrompt.ObjectText = "Astillero"
	shopPrompt.HoldDuration = 0
	shopPrompt.MaxActivationDistance = 12
	shopPrompt.RequiresLineOfSight = false
	shopPrompt.Parent = board
	shopPrompt.Triggered:Connect(function(player)
		remotes.Open:FireClient(player)
	end)
	dockCf = CFrame.lookAt(padAt + V(0, 0.8, 0), padAt + V(-1, 0.8, 0))

	yard.ModelStreamingMode = Enum.ModelStreamingMode.Default
end

------------------------------------------------------------------ OBRA
-- Mecha de la obra: el modelo de MechaModels, anclado y sin juntas, con los pies en la parcela.
local function mechaModel(player, def, at)
	local data = DataService.get(player)
	local paint = data and data.mecha and data.mecha.paint
	local model = MechaModels.mecha(MechaConfig.painted(def, paint), def.scale)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Motor6D") then
			d:Destroy()
		elseif d:IsA("ProximityPrompt") or d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
			d.Enabled = false -- en obra, sin luces ni efectos (la peana enseña el mecha de verdad)
		end
	end
	-- Los mechas grandes son enormes (los XXL, como planetas): en la parcela se construye una
	-- maqueta a escala que cabe en ella. El mecha de verdad solo se ve al subirte.
	local _, full = model:GetBoundingBox()
	local fit = math.min(MAQUETTE_HEIGHT / full.Y, (PARCEL - 6) / math.max(full.X, full.Z), 1)
	if fit < 1 then
		model:ScaleTo(model:GetScale() * fit)
	end
	model:PivotTo(at)
	local box, size = model:GetBoundingBox()
	model:PivotTo(model:GetPivot() + V(0, at.Y - (box.Y - size.Y / 2), 0))
	return model
end

-- Grúa, cimientos, andamio y pila de chapas alrededor del mecha en obra.
local function startConstruction(player, info, build)
	local def = MechaConfig.Mechas[build.id]
	if not def then
		return
	end
	local parcel = info.parcel
	local site = group(yard, "Obra" .. parcel.index)
	site.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local robot = mechaModel(player, def, parcel.cf * C(0, 0.6, 0))
	local _, extents = robot:GetBoundingBox()
	local height = extents.Y
	local foot = math.min(math.max(extents.X, extents.Z) + 2, PARCEL - 3)

	-- Cimientos: losa de hormigón con varillas que asoman.
	local slab = deco(site, V(foot, 0.6, foot), parcel.cf * C(0, 0.6, 0), CONCRETE, Enum.Material.Concrete)
	local rebar = {}
	local n = math.clamp(math.floor(foot / 3), 3, 7)
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local x, z = -foot / 2 + 1 + i * (foot - 2) / (n - 1), -foot / 2 + 1 + j * (foot - 2) / (n - 1)
			table.insert(rebar, deco(site, V(0.25, 2.4, 0.25), parcel.cf * C(x, 2, z), RGB(150, 90, 60), Enum.Material.Metal))
		end
	end
	-- Pila de chapas y vigas a un lado (se va gastando).
	local pile = {}
	for i = 0, 7 do
		local at = parcel.cf * C(PARCEL / 2 - 3, 0.6 + i * 0.5, PARCEL / 2 - 4 - (i % 2) * 0.4) * A(0, rad(i * 7), 0)
		table.insert(pile, deco(site, V(3.4, 0.45, 4.2), at, i % 3 == 0 and STEEL or RGB(120, 126, 136), Enum.Material.Metal))
	end
	for i = 0, 2 do
		table.insert(pile, deco(site, V(0.8, 0.8, 7), parcel.cf * C(-PARCEL / 2 + 2.5 + i * 1, 0.7, PARCEL / 2 - 5), HAZARD, Enum.Material.Metal))
	end
	-- Andamio: cuatro postes que crecen con la obra y plataformas cada cierto alto.
	local half = foot / 2 + 0.6
	local poles = {}
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			table.insert(poles, deco(site, V(0.4, 1, 0.4), parcel.cf * C(x * half, 1, z * half), STEEL, Enum.Material.Metal))
		end
	end
	-- Grúa: torre en una esquina y pluma que gira hacia la pieza que se coloca.
	local towerAt = parcel.cf * C(-PARCEL / 2 + 2.2, 0, PARCEL / 2 - 2.2)
	local towerH = height + 10
	deco(site, V(2, towerH, 2), towerAt * C(0, towerH / 2, 0), HAZARD, Enum.Material.Metal)
	local jibLength = PARCEL * 0.9
	local jib = deco(site, V(1.4, 1.4, jibLength), towerAt * C(0, towerH + 0.7, -jibLength / 2 + 3), HAZARD, Enum.Material.Metal)
	deco(site, V(2.6, 2.2, 2.6), towerAt * C(0, towerH - 1, 0), RGB(60, 64, 78), Enum.Material.Metal)
	local cable = deco(site, V(0.15, 6, 0.15), towerAt * C(0, towerH - 3, -jibLength + 4), IRON, Enum.Material.Metal)
	local hook = deco(site, V(1, 1, 1), towerAt * C(0, towerH - 6, -jibLength + 4), IRON, Enum.Material.Metal)
	-- Soldador: chispas y luz en la pieza de arriba.
	local welder = deco(site, V(0.5, 0.5, 0.5), parcel.cf * C(0, 1, 0), HAZARD, Enum.Material.Neon)
	welder.Transparency = 1
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 35
	sparks.Lifetime = NumberRange.new(0.2, 0.5)
	sparks.Speed = NumberRange.new(5, 11)
	sparks.SpreadAngle = Vector2.new(80, 80)
	sparks.Acceleration = V(0, -25, 0)
	sparks.Size = NumberSequence.new(0.3, 0)
	sparks.Color = ColorSequence.new(RGB(255, 240, 170), RGB(255, 140, 40))
	sparks.LightEmission = 1
	sparks.Parent = welder
	local flash = Instance.new("PointLight")
	flash.Color = RGB(170, 220, 255)
	flash.Range = 14
	flash.Parent = welder
	-- Cartel flotante con el progreso.
	local bill = Instance.new("BillboardGui")
	bill.Size = UDim2.fromOffset(240, 74)
	bill.StudsOffsetWorldSpace = V(0, towerH + 6, 0)
	bill.MaxDistance = 300
	bill.Adornee = slab
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.3
	title.Text = "EN OBRA: " .. def.name .. (def.size and " (" .. def.size .. ")" or "")
	title.Parent = bill
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 0, 22)
	back.Position = UDim2.fromOffset(0, 34)
	back.BackgroundColor3 = RGB(30, 24, 40)
	back.Parent = bill
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = HAZARD
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local timeLabel = Instance.new("TextLabel")
	timeLabel.Size = UDim2.fromScale(1, 1)
	timeLabel.BackgroundTransparency = 1
	timeLabel.Font = Enum.Font.FredokaOne
	timeLabel.TextScaled = true
	timeLabel.TextColor3 = Color3.new(1, 1, 1)
	timeLabel.ZIndex = 2
	timeLabel.Parent = back
	bill.Parent = site

	-- Piezas del mecha de abajo arriba; al principio, invisibles.
	local pieces = {}
	for _, p in robot:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			if p.Transparency < 0.99 then -- las piezas invisibles del mecha se quedan invisibles
				table.insert(pieces, { part = p, color = p.Color, material = p.Material, cf = p.CFrame, alpha = p.Transparency, shown = false, painted = false })
			end
			p.Transparency = 1
		end
	end
	table.sort(pieces, function(a, b)
		local ya, yb = a.cf.Y - a.part.Size.Y / 2, b.cf.Y - b.part.Size.Y / 2
		if math.abs(ya - yb) > 0.05 then
			return ya < yb
		end
		return a.cf.Position.Magnitude < b.cf.Position.Magnitude
	end)
	robot.Parent = site

	info.build = {
		id = build.id, def = def, site = site, robot = robot, pieces = pieces, rebar = rebar, pile = pile, poles = poles,
		half = half, foot = foot, height = height, welder = welder, jib = jib, towerAt = towerAt, towerH = towerH,
		cable = cable, hook = hook, jibLength = jibLength, fill = fill, timeLabel = timeLabel, floors = 0,
		start = build.start, finish = build.finish,
	}
end

local function clock(seconds)
	seconds = math.max(0, math.floor(seconds))
	local h, m, s = seconds // 3600, seconds % 3600 // 60, seconds % 60
	if h > 0 then
		return string.format("%d h %02d min", h, m)
	end
	return string.format("%d:%02d", m, s)
end

local function stepConstruction(info, now)
	local b = info.build
	local p = math.clamp((now - b.start) / math.max(b.finish - b.start, 1), 0, 1)
	b.fill.Size = UDim2.fromScale(p, 1)
	b.timeLabel.Text = math.floor(p * 100) .. " %  ·  " .. clock(b.finish - now)
	-- Varillas: se van tapando a partir del 10 %.
	local covered = math.floor(#b.rebar * math.clamp((p - 0.06) / 0.1, 0, 1))
	for i, r in b.rebar do
		r.Transparency = i <= covered and 1 or 0
	end
	-- Pila: se gasta hasta el 85 %.
	local used = math.floor(#b.pile * math.clamp(p / 0.85, 0, 1))
	for i, plate in b.pile do
		plate.Transparency = i > #b.pile - used and 1 or 0
	end
	-- Piezas en metal pelado del 8 % al 85 %, pintura y luces del 85 % al 100 %.
	local built = math.floor(#b.pieces * math.clamp((p - 0.08) / 0.77, 0, 1))
	local painted = math.floor(#b.pieces * math.clamp((p - 0.85) / 0.15, 0, 1))
	local topY = b.robot:GetPivot().Y
	for i, piece in b.pieces do
		local part = piece.part
		if i <= built and not piece.shown then
			piece.shown = true
			part.Transparency = piece.alpha
			part.Color = STEEL
			part.Material = Enum.Material.Metal
			-- La pieza baja desde arriba, como si la soltara la grúa.
			part.CFrame = piece.cf + V(0, 5 + b.height * 0.15, 0)
			TweenService:Create(part, TweenInfo.new(0.45, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = piece.cf }):Play()
		end
		if i <= painted and not piece.painted then
			piece.painted = true
			part.Color = piece.color
			part.Material = piece.material
		end
		if piece.shown then
			topY = math.max(topY, piece.cf.Y + part.Size.Y / 2)
		end
	end
	-- Soldador en la pieza más alta puesta; andamio hasta ahí.
	local last = b.pieces[math.max(built, 1)]
	local spot = last and last.cf.Position or b.robot:GetPivot().Position
	b.welder.Position = spot
	b.welder.ParticleEmitter.Enabled = p > 0.04 and p < 0.99
	b.welder.PointLight.Brightness = math.random() * 3
	local poleH = math.max(topY - b.robot:GetPivot().Y + 2, 1)
	for _, pole in b.poles do
		local base = pole.CFrame.Position
		pole.Size = V(0.4, poleH, 0.4)
		pole.CFrame = C(base.X, b.robot:GetPivot().Y + 0.3 + poleH / 2, base.Z)
	end
	local floors = math.floor(poleH / 6)
	while b.floors < floors do
		b.floors += 1
		local y = b.floors * 6
		for _, side in { -1, 1 } do
			deco(b.site, V(b.half * 2 + 1, 0.3, 1.4), info.parcel.cf * C(0, 0.3 + y, side * b.half), RGB(160, 120, 70), Enum.Material.WoodPlanks)
			deco(b.site, V(1.4, 0.3, b.half * 2 + 1), info.parcel.cf * C(side * b.half, 0.3 + y, 0), RGB(160, 120, 70), Enum.Material.WoodPlanks)
		end
	end
	-- La pluma de la grúa gira hacia el soldador; el gancho baja hasta él.
	local base = b.towerAt * C(0, b.towerH + 0.7, 0)
	local flat = V(spot.X, base.Y, spot.Z)
	local dir = (flat - base.Position)
	if dir.Magnitude > 1 then
		local look = CFrame.lookAt(base.Position, flat)
		TweenService:Create(b.jib, TweenInfo.new(BUILD_TICK), { CFrame = look * C(0, 0, -b.jibLength / 2 + 3) }):Play()
		local reach = math.min(dir.Magnitude, b.jibLength - 3)
		local hookY = math.max(spot.Y + 3, b.robot:GetPivot().Y + 2)
		local cableLen = math.max(base.Y - hookY, 1)
		TweenService:Create(b.cable, TweenInfo.new(BUILD_TICK), { Size = V(0.15, cableLen, 0.15), CFrame = look * C(0, -cableLen / 2, -reach) }):Play()
		TweenService:Create(b.hook, TweenInfo.new(BUILD_TICK), { CFrame = look * C(0, -cableLen, -reach) }):Play()
	end
	return p >= 1
end

------------------------------------------------------------------ JUGADORES
-- Las naves se reparten al empezar cada obra y se liberan al acabar: con 60 jugadores no
-- hace falta una por cabeza (las obras van con la hora real y se ven en cuanto hay nave).
local function takeBay(player)
	for _, bay in bays do
		if not bay.owner then
			bay.owner = player
			bay.shutter.Transparency = 1
			bay.shutter.CanCollide = false
			bay.label.Text = player.DisplayName
			return bay
		end
	end
	return nil
end

local function releaseBay(info)
	local bay = info.parcel
	info.parcel = nil
	if bay then
		bay.owner = nil
		bay.shutter.Transparency = 0
		bay.shutter.CanCollide = true
		bay.label.Text = "NAVE " .. bay.index
	end
end

local function clearBuild(info)
	if info.build then
		info.build.site:Destroy()
		info.build = nil
	end
	releaseBay(info)
end

-- Sin obra: te subes a tu mecha equipado desde la plataforma del astillero.
local function dock(player, info)
	clearBuild(info)
	if MechaService.setDock and dockCf then
		MechaService.setDock(player, dockCf)
	end
end

-- Obra nueva o la que ya tenía guardada (si hay nave libre; si no, se reintenta).
local function showBuild(player, info)
	local data = DataService.get(player)
	local build = data and data.mechaBuild
	if not build then
		return
	end
	if info.build and info.build.id == build.id and info.build.finish == build.finish then
		return
	end
	if info.build then
		info.build.site:Destroy()
		info.build = nil
	end
	info.parcel = info.parcel or takeBay(player)
	if not info.parcel then
		if not info.warned then
			info.warned = true
			GameService.notify(player, "Todas las naves del astillero están ocupadas: tu mecha se construye igual y lo verás en cuanto quede una libre")
		end
		return
	end
	startConstruction(player, info, build)
end

local function onPlayer(player)
	-- Espera a que se carguen sus datos.
	local data
	for _ = 1, 60 do
		data = DataService.get(player)
		if data or not player.Parent then
			break
		end
		task.wait(0.5)
	end
	if not data or not player.Parent then
		return
	end
	local info = { parcel = nil, build = nil }
	players[player] = info
	if data.mechaBuild and os.time() >= data.mechaBuild.finish and MechaService.finishBuild then
		MechaService.finishBuild(player)
	end
	if data.mechaBuild then
		showBuild(player, info)
	else
		dock(player, info)
	end
end

local function onLeave(player)
	local info = players[player]
	players[player] = nil
	if not info then
		return
	end
	clearBuild(info)
	if MechaService.clearDock then
		MechaService.clearDock(player)
	end
end

------------------------------------------------------------------ ARRANQUE
local elapsed = 0
local function step(dt)
	elapsed += dt
	if elapsed < BUILD_TICK then
		return
	end
	elapsed = 0
	local now = DateTime.now().UnixTimestampMillis / 1000
	for player, info in players do
		if info.build then
			if stepConstruction(info, now) then
				-- Hora cumplida: MechaService entrega el mecha (si ya lo hizo, no pasa nada).
				if MechaService.finishBuild then
					MechaService.finishBuild(player)
				end
				local data = DataService.get(player)
				if data and not data.mechaBuild then
					GameService.notify(player, "¡Tu " .. info.build.def.name .. " está listo! Equípalo en la tienda de mechas.")
					dock(player, info)
				end
			end
		else
			local data = DataService.get(player)
			if data and data.mechaBuild then
				showBuild(player, info) -- esperaba nave libre
			end
		end
	end
end

function RobotYardService.start()
	local folder = Instance.new("Folder")
	folder.Name = "RobotYard"
	local open = Instance.new("RemoteEvent")
	open.Name = "Open"
	open.Parent = folder
	folder.Parent = ReplicatedStorage
	remotes = { Open = open }

	buildYard()

	if MechaService.MechaPurchased then
		MechaService.MechaPurchased:Connect(function(player)
			local info = players[player]
			if info then
				showBuild(player, info)
			end
		end)
	end
	if MechaService.MechaBuilt then
		MechaService.MechaBuilt:Connect(function(player)
			local info = players[player]
			if info and info.build then
				dock(player, info)
			end
		end)
	end
	Players.PlayerAdded:Connect(function(player)
		task.spawn(onPlayer, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(onLeave)
	RunService.Heartbeat:Connect(step)
end

return RobotYardService
