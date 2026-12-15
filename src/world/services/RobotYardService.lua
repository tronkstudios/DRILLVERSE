-- TALLER DE ROBOTS del mundo abierto: robots grandes por tallas (Config/RobotSizes).
--
-- * Se monta al arrancar, sin tocar el mapa guardado: una plataforma de obra al este de la
--   zona de llegada con la tienda (edificio con mostrador, como la de taladros) y 8 parcelas.
-- * Al comprar, en tu parcela empieza la obra: primero los cimientos con las varillas, al lado
--   una pila de chapas, una grúa y un andamio que sube; las piezas van cayendo de abajo arriba
--   en metal pelado, al final se pintan y se encienden las luces. Va con la hora real, así que
--   sigue aunque te vayas.
-- * Listos, trabajan solos: XS, S, M y L pican las vetas de robot del campo de alrededor del
--   taller; XL y XXL despegan y se van al espacio a taladrar planetas con el láser.
--
-- Remotos en ReplicatedStorage.RobotYard: State (servidor -> cliente), Open (abrir la tienda)
-- y Request (RemoteFunction: "Buy", id).
-- Datos: data.bigRobots = { list = { { uid, id } }, build = { id, start, finish } o nil, nextUid }
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RobotSizes = require(Shared.Config.RobotSizes)
local BigRobotModels = require(Shared.BigRobotModels)
local NumberFormat = require(Shared.NumberFormat)
local World = require(Shared.Config.World)

local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local RGB = Color3.fromRGB
local rad = math.rad

local RobotYardService = {}

local TICK = 1 / 12          -- pasos de los robots
local GROUND_EVERY = 0.3     -- cada cuánto mira cada robot la altura del suelo (rayo)
local BUILD_TICK = 0.5       -- pasos de las obras
local PARCEL = 26            -- lado de cada parcela
local SPACE_CYCLES = 4       -- tandas en un planeta antes de cambiar de sitio
local BREAK_EVERY = { XL = 1.6, XXL = 0.7 } -- segundos entre bloques de planeta rotos por el láser

local CONCRETE = RGB(168, 166, 160)
local STEEL = RGB(150, 156, 168)
local IRON = RGB(70, 72, 82)
local HAZARD = RGB(250, 196, 40)
local GLASS = RGB(150, 200, 230)
local DECK = { RGB(112, 116, 126), RGB(102, 106, 116) }

local yard          -- Model del taller
local deckY = 0     -- altura del suelo de la plataforma
local center        -- centro de la plataforma (a la altura del suelo)
local groundParams  -- rayos al relieve y a la plataforma
local fieldParams   -- rayos solo al relieve
local remotes
local parcels = {}  -- [i] = { cf, owner, sign, crane }
local veins = {}    -- vetas del campo: { model, position, radius, big, taken, readyAt }
local asteroids = {} -- cinturón propio (si no hay planetas con etiqueta)
local players = {}  -- [Player] = { parcel, build, workers, dirty, earned }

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
		part(m, V(w / 2 + 2, 0.6, d + 3), cf * C(s * w / 4, h + 2, 0) * A(0, 0, rad(-s * 16)), RGB(130, 136, 146), Enum.Material.CorrugatedSteel)
	end
	part(m, V(w, 4.5, 1), cf * C(0, h + 0.5, d / 2 - 0.5), wallColor, Enum.Material.CorrodedMetal)
	-- Letrero grande sobre la entrada.
	local sign = part(m, V(w - 4, 4, 0.8), cf * C(0, h + 2.5, -d / 2 - 0.6), RGB(38, 42, 58), Enum.Material.SmoothPlastic)
	write(sign, "TALLER DE ROBOTS", Enum.NormalId.Front, HAZARD)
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
	prompt.ActionText = "Ver robots"
	prompt.ObjectText = "Taller de robots"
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

local function buildParcel(parent, index, cf)
	local m = group(parent, "Parcela" .. index)
	local half = PARCEL / 2
	deco(m, V(PARCEL, 0.3, PARCEL), cf * C(0, 0.15, 0), RGB(150, 140, 120), Enum.Material.Ground)
	-- Borde amarillo con esquinas negras.
	for _, side in { -1, 1 } do
		deco(m, V(PARCEL, 0.14, 1), cf * C(0, 0.35, side * (half - 0.5)), HAZARD, Enum.Material.SmoothPlastic)
		deco(m, V(1, 0.14, PARCEL - 2), cf * C(side * (half - 0.5), 0.35, 0), HAZARD, Enum.Material.SmoothPlastic)
		for _, other in { -1, 1 } do
			deco(m, V(1.2, 0.18, 1.2), cf * C(side * (half - 0.5), 0.37, other * (half - 0.5)), RGB(30, 30, 34), Enum.Material.SmoothPlastic)
		end
	end
	-- Cartel con el dueño, mirando al pasillo.
	local post = cf * C(-half + 2, 0, -half - 0.2)
	deco(m, V(0.5, 6, 0.5), post * C(0, 3, 0), IRON, Enum.Material.Metal)
	local board = deco(m, V(7, 2.6, 0.4), post * C(3, 5.4, 0), RGB(38, 42, 58), Enum.Material.SmoothPlastic)
	local label = write(board, "Parcela " .. index .. " · libre", Enum.NormalId.Front)
	-- Cada parcela tiene su terminal: también abre la tienda (con 60 jugadores, un mostrador no da abasto).
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Encargar robot"
	prompt.ObjectText = "Parcela " .. index
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	return { cf = cf, model = m, label = label, index = index, prompt = prompt }
end

-- Vetas del campo: piedra con cristales; las grandes para los robots M y L.
local ORE = { RGB(80, 220, 255), RGB(255, 200, 60), RGB(160, 255, 120), RGB(255, 110, 200), RGB(200, 150, 255) }
local function buildVein(parent, position, big, rng)
	local m = group(parent, "VetaRobot")
	local k = big and 2.6 or 1
	local ore = ORE[rng:NextInteger(1, #ORE)]
	local stone = RGB(110, 106, 100):Lerp(RGB(140, 130, 116), rng:NextNumber())
	for i = 1, 4 do
		local s = (2 + rng:NextNumber() * 1.6) * k
		local off = V(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * k * 1.2
		deco(m, V(s, s * 0.8, s), C(position + off + V(0, s * 0.3, 0)) * A(0, rng:NextNumber() * 6, rng:NextNumber(-0.3, 0.3)), stone, Enum.Material.Slate)
	end
	for i = 1, big and 5 or 3 do
		local s = (0.8 + rng:NextNumber()) * k
		local off = V(rng:NextNumber(-1.3, 1.3), 0, rng:NextNumber(-1.3, 1.3)) * k
		deco(m, V(s * 0.6, s * 1.6, s * 0.6), C(position + off + V(0, s * 1.1, 0)) * A(rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-0.5, 0.5)), ore, Enum.Material.Neon)
	end
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return { model = m, position = position, radius = 2.4 * k, big = big, taken = nil, readyAt = 0 }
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
		for j = 0, 24 do
			local x = spec.x - spec.width / 2 + spec.width * i / 8
			local z = spec.z - spec.depth / 2 + spec.depth * j / 24
			local y = rayDown(x, z, 600, fieldParams) or World.CAMP.center.Y
			top, low = math.max(top, y), math.min(low, y)
		end
	end
	deckY = top + 1.2
	center = V(spec.x, deckY, spec.z)
	clearSite(spec.x, spec.z, spec.width, spec.depth, low)

	yard = Instance.new("Model")
	yard.Name = "TallerDeRobots"
	yard.Parent = workspace
	local floor = group(yard, "Plataforma")
	-- Suelo de chapa en losas de dos tonos.
	local tilesX, tilesZ = 6, 16
	for i = 0, tilesX - 1 do
		for j = 0, tilesZ - 1 do
			local w, d = spec.width / tilesX, spec.depth / tilesZ
			part(floor, V(w, 1.2, d), C(spec.x - spec.width / 2 + w * (i + 0.5), deckY - 0.6, spec.z - spec.depth / 2 + d * (j + 0.5)), DECK[(i + j) % 2 + 1], Enum.Material.DiamondPlate)
		end
	end
	-- Pilares hasta el suelo y barandilla.
	for i = 0, 6 do
		for j = 0, 16 do
			local x = spec.x - spec.width / 2 + 2 + (spec.width - 4) * i / 6
			local z = spec.z - spec.depth / 2 + 2 + (spec.depth - 4) * j / 16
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

	groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Include
	groundParams.FilterDescendantsInstances = { relieve, workspace.Terrain, floor }

	-- Tienda en la franja oeste (mirando a la llegada) y las parcelas en 4 columnas con dos
	-- pasillos a lo largo: cada parcela mira a su pasillo.
	local west = spec.x - spec.width / 2
	local shopCf = CFrame.lookAt(V(west + 18, deckY, spec.z), V(west - 100, deckY, spec.z))
	local _, prompt = buildShop(yard, shopCf)
	prompt.Triggered:Connect(function(player)
		remotes.Open:FireClient(player)
		RobotYardService.push(player)
	end)
	for _, dz in { -spec.depth / 4, spec.depth / 4 } do
		local signPost = C(west + 18, deckY, spec.z + dz)
		deco(yard, V(0.6, 9, 0.6), signPost * C(0, 4.5, 0), IRON, Enum.Material.Metal)
		write(deco(yard, V(0.4, 3.2, 12), signPost * C(0, 8, 0), RGB(38, 42, 58)), "PARCELAS DE OBRA", Enum.NormalId.Left, HAZARD)
	end
	-- Columnas (x desde el borde oeste) y hacia dónde miran (+1 = este, -1 = oeste).
	local columns = { { 36 + 13, 1 }, { 36 + 26 + 18 + 13, -1 }, { 36 + 26 + 18 + 26 + 13, 1 }, { 36 + 26 + 18 + 26 + 26 + 18 + 13, -1 } }
	local rows = RobotSizes.PARCEL_ROWS
	local index = 0
	for row = 1, rows do
		for _, column in columns do
			index += 1
			local z = spec.z + (row - (rows + 1) / 2) * (PARCEL + 4)
			local at = V(west + column[1], deckY, z)
			local parcel = buildParcel(yard, index, CFrame.lookAt(at, at + V(column[2], 0, 0)))
			parcel.prompt.Triggered:Connect(function(player)
				remotes.Open:FireClient(player)
				RobotYardService.push(player)
			end)
			parcels[index] = parcel
		end
	end

	-- Campo de los robots de tierra alrededor del taller.
	local field = group(yard, "CampoDeRobots")
	local rng = Random.new(904)
	local spec2 = RobotSizes.FIELD
	local tries = 0
	local halfW, halfD = spec.width / 2, spec.depth / 2
	while #veins < spec2.veins and tries < spec2.veins * 30 do
		tries += 1
		local x = spec.x + rng:NextNumber(-halfW - spec2.outer, halfW + spec2.outer)
		local z = spec.z + rng:NextNumber(-halfD - spec2.outer, halfD + spec2.outer)
		local inYard = math.abs(x - spec.x) < halfW + spec2.inner and math.abs(z - spec.z) < halfD + spec2.inner
		local nearCamp = (V(x, 0, z) - World.CAMP.center * V(1, 0, 1)).Magnitude < World.EXTRACT_RADIUS + 50
		local inside = x > World.X0 + 20 and x < World.X1 - 20 and z > World.Z0 + 20 and z < World.Z1 - 20
		local y = inside and not inYard and not nearCamp and rayDown(x, z, 600, fieldParams)
		if y and y > 1.5 and math.abs(y - deckY) < 50 then
			table.insert(veins, buildVein(field, V(x, y, z), #veins % 3 == 0, rng))
		end
	end
	yard.ModelStreamingMode = Enum.ModelStreamingMode.Default
end

-- Cinturón de asteroides propio, por si el espacio no trae planetas con etiqueta "Planet".
local function buildBelt()
	local space = RobotSizes.SPACE
	local folder = group(yard, "CinturonDeRobots")
	local rng = Random.new(77)
	for i = 1, space.belt do
		local a = i / space.belt * math.pi * 2
		local at = center + V(math.cos(a) * space.beltRadius, space.height + rng:NextNumber(-60, 60), math.sin(a) * space.beltRadius)
		local s = rng:NextNumber(30, 60)
		local rock = part(folder, V(s, s * 0.8, s * 0.9), C(at) * A(rng:NextNumber() * 6, rng:NextNumber() * 6, 0), RGB(96, 90, 100), Enum.Material.Slate, { CanCollide = true })
		rock.Name = "Asteroide"
		for k = 1, 3 do
			deco(folder, V(s * 0.18, s * 0.5, s * 0.18), rock.CFrame * C(rng:NextNumber(-0.3, 0.3) * s, s * 0.4, rng:NextNumber(-0.3, 0.3) * s), ORE[(i + k) % #ORE + 1], Enum.Material.Neon)
		end
		table.insert(asteroids, rock)
	end
end

------------------------------------------------------------------ ESTADO
local function bigData(data)
	data.bigRobots = data.bigRobots or { list = {}, build = nil, nextUid = 1 }
	return data.bigRobots
end

function RobotYardService.push(player)
	local data, info = DataService.get(player), players[player]
	if not data or not remotes then
		return
	end
	local big = bigData(data)
	local robots = {}
	for _, r in big.list do
		local worker = info and info.workers[r.uid]
		table.insert(robots, { uid = r.uid, id = r.id, state = worker and worker.state or "idle", earned = worker and worker.earned or 0 })
	end
	remotes.State:FireClient(player, {
		coins = data.coins, now = os.time(), build = big.build, robots = robots,
		parcel = info and info.parcel and info.parcel.index, max = RobotSizes.MAX_ROBOTS,
	})
end

local function popup(model, amount)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 40)
	gui.StudsOffsetWorldSpace = V(0, model:GetExtentsSize().Y + 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 260
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = RGB(255, 220, 80)
	label.TextStrokeTransparency = 0.2
	label.Text = "+" .. NumberFormat(amount)
	label.Parent = gui
	gui.Parent = root
	TweenService:Create(gui, TweenInfo.new(1.4), { StudsOffsetWorldSpace = gui.StudsOffsetWorldSpace + V(0, 6, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(gui, 1.5)
end

local function pay(player, worker)
	local data = DataService.get(player)
	local info = players[player]
	if not data or not info then
		return
	end
	local size = worker.def.sizeDef
	local amount = GameService.addCoins(player, data, size.income * size.cycle)
	worker.earned += amount
	info.dirty = true
	popup(worker.model, amount)
end

------------------------------------------------------------------ OBRA
-- Grúa, cimientos, andamio y pila de chapas alrededor del robot en obra.
local function startConstruction(player, info, build)
	local def = RobotSizes.byId[build.id]
	local parcel = info.parcel
	local site = group(yard, "Obra" .. parcel.index)
	site.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local robot = BigRobotModels.build(def.id)
	robot:PivotTo(parcel.cf * C(0, 0.3, 0))
	local _, extents = robot:GetBoundingBox()
	local height = BigRobotModels.height(def.id)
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
	local towerAt = parcel.cf * C(-PARCEL / 2 + 1.5, 0, PARCEL / 2 - 1.5)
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
	title.Text = "EN OBRA: " .. def.name .. " (" .. def.size .. ")"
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

	-- Piezas del robot de abajo arriba; al principio, invisibles.
	local pieces = {}
	for _, p in robot:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Root" then
			table.insert(pieces, { part = p, color = p.Color, material = p.Material, cf = p.CFrame, shown = false, painted = false })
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
		def = def, site = site, robot = robot, pieces = pieces, rebar = rebar, pile = pile, poles = poles,
		half = half, foot = foot, height = height, welder = welder, jib = jib, towerAt = towerAt, towerH = towerH,
		cable = cable, hook = hook, jibLength = jibLength, fill = fill, timeLabel = timeLabel, floors = 0,
		start = build.start, finish = build.finish,
	}
	parcel.label.Text = player.DisplayName .. " · en obra"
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
			part.Transparency = 0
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

------------------------------------------------------------------ TRABAJO
local function groundAt(x, z, fromY)
	return rayDown(x, z, fromY + 60, groundParams)
end

local function place(worker, dt, speed)
	local root = worker.model.PrimaryPart
	local look = worker.look
	local cf = CFrame.lookAt(worker.position, worker.position + look)
	local turn = root.CFrame.Rotation:Lerp(cf.Rotation, math.min(dt * 5, 1))
	root.CFrame = C(worker.position + V(0, worker.bob or 0, 0)) * turn * worker.rootOffset
end

local function moveFlat(worker, goal, dt)
	local speed = worker.def.sizeDef.speed
	local offset = (goal - worker.position) * V(1, 0, 1)
	local distance = offset.Magnitude
	if distance > 0.2 then
		worker.look = offset.Unit
		worker.position += offset.Unit * math.min(distance, speed * dt)
	end
	local now = os.clock()
	if not worker.groundY or now >= (worker.nextRay or 0) then
		worker.nextRay = now + GROUND_EVERY
		worker.groundY = groundAt(worker.position.X, worker.position.Z, worker.position.Y) or worker.groundY
	end
	local y = worker.groundY
	if y then
		local dy = y - worker.position.Y
		worker.position += V(0, math.clamp(dy, -speed * dt * 1.5, speed * dt * 1.5), 0)
	end
	return distance
end

local function pickVein(worker)
	local big = worker.def.sizeDef.order >= 3
	local best, bestD
	local now = os.clock()
	for _, vein in veins do
		if not vein.taken and vein.readyAt <= now and vein.big == big then
			local d = (vein.position - worker.position).Magnitude + math.random() * 30
			if not bestD or d < bestD then
				best, bestD = vein, d
			end
		end
	end
	return best
end

local function stepGround(player, worker, dt, now)
	if worker.state == "drill" then
		worker.bob = math.abs(math.sin(now * 14)) * 0.08 * worker.def.sizeDef.scale
		local vein = worker.vein
		if now >= worker.timer then
			pay(player, worker)
			BigRobotModels.effect(worker.model, "Sparks", false)
			if vein then
				vein.taken = nil
				vein.readyAt = now + RobotSizes.FIELD.respawn
				for _, p in vein.model:GetChildren() do
					p.Transparency = 1
				end
				task.delay(RobotSizes.FIELD.respawn, function()
					for _, p in vein.model:GetChildren() do
						p.Transparency = 0
					end
				end)
			end
			worker.vein, worker.state = nil, "idle"
		end
		place(worker, dt)
		return
	end
	if not worker.vein then
		worker.vein = pickVein(worker)
		if worker.vein then
			worker.vein.taken = worker
			worker.state = "walk"
		end
	end
	local vein = worker.vein
	if not vein then
		-- Sin vetas libres: da vueltas cerca de su parcela.
		worker.state = "idle"
		local home = worker.home.Position
		worker.wander = worker.wander or home
		if ((worker.wander - worker.position) * V(1, 0, 1)).Magnitude < 2 then
			worker.wander = home + V(math.random(-30, 30), 0, math.random(-30, 30))
		end
		moveFlat(worker, worker.wander, dt)
		worker.bob = math.abs(math.sin(now * 6)) * 0.12 * worker.def.sizeDef.scale
		place(worker, dt)
		return
	end
	local reach = vein.radius + 1.6 * worker.def.sizeDef.scale + 1
	local away = (worker.position - vein.position) * V(1, 0, 1)
	local goal = vein.position + (away.Magnitude > 0.1 and away.Unit or V(1, 0, 0)) * reach
	local distance = moveFlat(worker, goal, dt)
	worker.bob = math.abs(math.sin(now * 7)) * 0.15 * worker.def.sizeDef.scale
	if distance < 0.6 then
		worker.state = "drill"
		worker.look = ((vein.position - worker.position) * V(1, 0, 1)).Unit
		worker.timer = now + worker.def.sizeDef.cycle
		BigRobotModels.effect(worker.model, "Sparks", true)
	end
	place(worker, dt)
end

-- Sitio del espacio al que ir: uno de los planetas de World.Space (se apunta a un bloque
-- suyo, etiqueta "PlanetBlock") o, si no hay espacio, un asteroide del cinturón propio.
local function spaceTarget(worker)
	local options = {}
	local space = World.Space
	for index, p in space and space.PLANETS or {} do
		table.insert(options, { index = index, center = V(p.x, p.y, p.z), radius = p.r * space.BLOCK })
	end
	if #options == 0 then
		for _, rock in asteroids do
			table.insert(options, { center = rock.Position, radius = math.max(rock.Size.X, rock.Size.Y, rock.Size.Z) / 2 })
		end
	end
	if #options == 0 then
		return nil
	end
	local pick = options[math.random(1, #options)]
	-- Se queda flotando a un lado del planeta, a su altura, a cierta distancia.
	local angle = math.random() * math.pi * 2
	local out = V(math.cos(angle), math.random(-30, 30) / 100, math.sin(angle)).Unit
	local standoff = pick.radius + 14 + worker.def.sizeDef.scale * 4
	local stand = pick.center + out * standoff
	local surface = pick.center + out * pick.radius
	-- Apunta al bloque de ese planeta más cercano (si el planeta está entero).
	if pick.index then
		local best, bestD
		for _, block in CollectionService:GetTagged("PlanetBlock") do
			if block:GetAttribute("Planet") == pick.index and block:IsA("BasePart") then
				local d = (block.Position - stand).Magnitude
				if not bestD or d < bestD then
					best, bestD = block, d
				end
			end
		end
		if best then
			surface = best.Position
		end
	end
	return { center = pick.center, surface = surface, stand = stand, index = pick.index }
end

-- Bloque del planeta `index` más cercano a `position` (o nil si no le queda ninguno).
local function nearestBlock(index, position)
	local best, bestD
	for _, block in CollectionService:GetTagged("PlanetBlock") do
		if block:GetAttribute("Planet") == index and block:IsA("BasePart") and block:HasTag("Rock") and block.Parent then
			local d = (block.Position - position).Magnitude
			if not bestD or d < bestD then
				best, bestD = block, d
			end
		end
	end
	return best
end

function RobotYardService.spaceHeight()
	return World.Space and World.Space.FLOOR or center.Y + RobotSizes.SPACE.height
end

local function setLaser(worker, target)
	if worker.beam then
		worker.beam:Destroy()
		worker.beamEnd:Destroy()
		worker.beam, worker.beamEnd = nil, nil
	end
	if not target then
		return
	end
	local tip = worker.model:FindFirstChild("Drill", true)
	local at0 = tip and tip:FindFirstChild("Tip")
	if not at0 then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "Laser"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = V(1, 1, 1)
	anchor.Position = target
	anchor.Parent = worker.model
	local at1 = Instance.new("Attachment")
	at1.Parent = anchor
	local hit = Instance.new("ParticleEmitter")
	hit.Rate = 50
	hit.Lifetime = NumberRange.new(0.3, 0.7)
	hit.Speed = NumberRange.new(10, 26)
	hit.SpreadAngle = Vector2.new(90, 90)
	hit.Size = NumberSequence.new(1.6, 0)
	hit.Color = ColorSequence.new(worker.def.glow, RGB(255, 200, 120))
	hit.LightEmission = 1
	hit.Parent = at1
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = at0, at1
	beam.Width0, beam.Width1 = worker.def.sizeDef.scale * 0.5, worker.def.sizeDef.scale * 0.9
	beam.Color = ColorSequence.new(Color3.new(1, 1, 1), worker.def.glow)
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = worker.model
	worker.beam, worker.beamEnd = beam, anchor
end

local function flyTo(worker, goal, dt, speed)
	local offset = goal - worker.position
	local distance = offset.Magnitude
	if distance > 0.5 then
		worker.position += offset.Unit * math.min(distance, speed * dt)
		local flat = offset * V(1, 0, 1)
		if flat.Magnitude > 1 then
			worker.look = flat.Unit
		end
	end
	return distance
end

local function stepSpace(player, worker, dt, now)
	local size = worker.def.sizeDef
	local speed = size.speed
	worker.bob = math.sin(now * 1.5 + worker.uid) * 0.6 * size.scale * 0.3
	if worker.state == "idle" or worker.state == "launch" then
		-- Despegue en vertical desde la parcela.
		worker.state = "launch"
		BigRobotModels.effect(worker.model, "Flame", true)
		local goal = V(worker.position.X, RobotYardService.spaceHeight(), worker.position.Z)
		if flyTo(worker, goal, dt, speed * (worker.position.Y - center.Y < 30 and 0.4 or 1.2)) < 2 then
			worker.state = "cruise"
			worker.target = spaceTarget(worker)
		end
	elseif worker.state == "cruise" then
		if not worker.target then
			worker.target = spaceTarget(worker)
			if not worker.target then
				place(worker, dt)
				return
			end
		end
		if flyTo(worker, worker.target.stand, dt, speed * 2) < 2 then
			worker.state = "drill"
			worker.cycles = 0
			worker.timer = now + size.cycle
			worker.look = ((worker.target.surface - worker.position) * V(1, 0, 1)).Unit
			BigRobotModels.effect(worker.model, "Flame", false)
			BigRobotModels.effect(worker.model, "Sparks", true)
			setLaser(worker, worker.target.surface)
		end
	elseif worker.state == "drill" then
		-- El láser rompe de verdad los bloques del planeta, uno tras otro (el planeta se rehace
		-- solo: SpaceService). Si el planeta ya no tiene bloques, se busca otro.
		if worker.target.index and now >= (worker.nextBreak or 0) then
			worker.nextBreak = now + BREAK_EVERY[worker.def.size]
			local block = nearestBlock(worker.target.index, worker.position)
			if block then
				setLaser(worker, block.Position)
				GameService.damageRock(block, block:GetAttribute("HP") or math.huge, player)
			else
				worker.cycles = SPACE_CYCLES -- planeta destruido: a otro
				worker.timer = now
			end
		end
		if now >= worker.timer then
			pay(player, worker)
			worker.cycles += 1
			worker.timer = now + size.cycle
			if worker.cycles >= SPACE_CYCLES then
				setLaser(worker, nil)
				BigRobotModels.effect(worker.model, "Sparks", false)
				BigRobotModels.effect(worker.model, "Flame", true)
				worker.state = "cruise"
				worker.target = spaceTarget(worker)
			end
		end
	end
	place(worker, dt)
end

local function spawnWorker(player, info, record, fresh)
	local def = RobotSizes.byId[record.id]
	if not def or not info.parcel then
		return
	end
	local model = BigRobotModels.build(def.id)
	model.Name = def.id .. "_" .. player.UserId
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	-- Salen de su parcela un poco repartidos para no aparecer unos dentro de otros.
	local count = 0
	for _ in info.workers do
		count += 1
	end
	local spread = fresh and V(0, 0, 0) or V((count % 3 - 1) * 6, 0, (count // 3 % 3 - 1) * 6)
	local home = info.parcel.cf * C(0, 0.3, 0)
	local start = home.Position + spread
	model:PivotTo(C(start) * home.Rotation)
	BigRobotModels.rig(model)
	model.Parent = yard
	local worker = {
		uid = record.uid, id = def.id, def = def, model = model, state = "idle", earned = 0,
		position = start, look = home.LookVector, home = home,
		rootOffset = model:GetPivot():ToObjectSpace(model.PrimaryPart.CFrame),
	}
	info.workers[record.uid] = worker
	return worker
end

local function clearWorker(worker)
	if worker.vein then
		worker.vein.taken = nil
	end
	worker.model:Destroy()
end

local function finishBuild(player, info, data)
	local big = bigData(data)
	local build = big.build
	if not build then
		return
	end
	local def = RobotSizes.byId[build.id]
	big.build = nil
	if def then
		local record = { uid = big.nextUid, id = def.id }
		big.nextUid += 1
		table.insert(big.list, record)
		if info.build then
			info.build.site:Destroy()
			info.build = nil
		end
		spawnWorker(player, info, record, true)
		GameService.notify(player, "¡" .. def.name .. " (" .. def.size .. ") está listo! " .. (def.sizeDef.space and "Despega hacia el espacio." or "Ya pica en el campo del taller."))
	end
	info.parcel.label.Text = player.DisplayName .. " · " .. #big.list .. " robots"
	RobotYardService.push(player)
end

------------------------------------------------------------------ JUGADORES
local function assignParcel(player)
	for _, parcel in parcels do
		if not parcel.owner then
			parcel.owner = player
			return parcel
		end
	end
	return nil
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
	local info = { parcel = assignParcel(player), workers = {}, build = nil, dirty = false }
	players[player] = info
	local big = bigData(data)
	if info.parcel then
		info.parcel.label.Text = player.DisplayName .. " · " .. #big.list .. " robots"
		for _, record in big.list do
			spawnWorker(player, info, record)
		end
		if big.build then
			if os.time() >= big.build.finish then
				finishBuild(player, info, data)
			else
				startConstruction(player, info, big.build)
			end
		end
	end
	RobotYardService.push(player)
end

local function onLeave(player)
	local info = players[player]
	players[player] = nil
	if not info then
		return
	end
	for _, worker in info.workers do
		clearWorker(worker)
	end
	if info.build then
		info.build.site:Destroy()
	end
	if info.parcel then
		info.parcel.owner = nil
		info.parcel.label.Text = "Parcela " .. info.parcel.index .. " · libre"
	end
end

local function buy(player, id)
	local data, info = DataService.get(player), players[player]
	local def = type(id) == "string" and RobotSizes.byId[id]
	if not data or not info or not def then
		return false, "No se puede comprar ahora"
	end
	local big = bigData(data)
	if not info.parcel then
		return false, "No queda ninguna parcela libre en este servidor"
	elseif big.build then
		return false, "Tu parcela ya tiene un robot en obra"
	elseif #big.list >= RobotSizes.MAX_ROBOTS then
		return false, "Ya tienes " .. RobotSizes.MAX_ROBOTS .. " robots grandes"
	elseif data.coins < def.sizeDef.price then
		return false, "Te faltan monedas"
	end
	data.coins -= def.sizeDef.price
	local now = os.time()
	big.build = { id = def.id, start = now, finish = now + def.sizeDef.build }
	startConstruction(player, info, big.build)
	GameService.sync(player)
	RobotYardService.push(player)
	return true, "¡Empieza la obra de " .. def.name .. "!"
end

------------------------------------------------------------------ ARRANQUE
local elapsed, buildElapsed = 0, 0
local function step(dt)
	elapsed += dt
	buildElapsed += dt
	if elapsed >= TICK then
		local delta = elapsed
		elapsed = 0
		local now = os.clock()
		for player, info in players do
			for _, worker in info.workers do
				if worker.def.sizeDef.space then
					stepSpace(player, worker, delta, now)
				else
					stepGround(player, worker, delta, now)
				end
			end
		end
	end
	if buildElapsed >= BUILD_TICK then
		buildElapsed = 0
		local now = DateTime.now().UnixTimestampMillis / 1000
		for player, info in players do
			if info.build and stepConstruction(info, now) then
				local data = DataService.get(player)
				if data then
					finishBuild(player, info, data)
				end
			end
		end
	end
end

function RobotYardService.start()
	local folder = Instance.new("Folder")
	folder.Name = "RobotYard"
	local state = Instance.new("RemoteEvent")
	state.Name = "State"
	state.Parent = folder
	local open = Instance.new("RemoteEvent")
	open.Name = "Open"
	open.Parent = folder
	local request = Instance.new("RemoteFunction")
	request.Name = "Request"
	request.Parent = folder
	folder.Parent = ReplicatedStorage
	remotes = { State = state, Open = open, Request = request }
	request.OnServerInvoke = function(player, action, arg)
		if action == "Buy" then
			return buy(player, arg)
		elseif action == "State" then
			RobotYardService.push(player)
			return true
		end
		return false
	end

	buildYard()
	if not World.Space then
		buildBelt() -- sin espacio propio del mundo: cinturón de asteroides del taller
	end

	Players.PlayerAdded:Connect(function(player)
		task.spawn(onPlayer, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(onLeave)
	RunService.Heartbeat:Connect(step)
	-- Avisos de monedas como mucho una vez por segundo.
	task.spawn(function()
		while true do
			task.wait(1)
			for player, info in players do
				if info.dirty then
					info.dirty = false
					GameService.sync(player)
				end
			end
		end
	end)
end

return RobotYardService
