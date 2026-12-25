-- Farolas de ida y vuelta entre la plaza y las dos primeras zonas (Pradera Pedrusca y Bosque de
-- Setas), y la aparición mirando a la cantera. Solo decorado: no cambia rocas, precios ni datos.
-- Reglas («Teaching Through Level Design», «Lobby and Hub Design»): una señal, un significado.
--   · Farolas de cubos a lo largo del camino de arena que ya existe: de noche y de día marcan la ruta.
--   · Cada zona tiene su color y un pictograma de cubos encima del poste (hierba y pico / seta).
--   · Nada encima del camino: los postes van a un lado y no se ponen donde ya hay algo.
-- Se llama una vez desde StarterQuarry.start(), después del mapa.
local Workspace = game:GetService("Workspace")

local V, RGB = Vector3.new, Color3.fromRGB

local Senderos = {}

-- Camino de arena de la plaza al cruce de las zonas (medido en el mapa, eje y a 0).
Senderos.ROAD = { V(4, 0, -44), V(4, 0, -100), V(-12, 0, -140), V(-12, 0, -200), V(-4, 0, -262), V(2, 0, -326) }
Senderos.LANTERN_STEP = 30
Senderos.SIDE = 8 -- separación de la farola respecto al centro del camino

Senderos.ZONES = {
	{ key = "meadow", text = "PRADERA", gate = V(-88, 0, -350), tile = RGB(150, 196, 74), edge = RGB(70, 112, 34) },
	{ key = "mushroom", text = "SETAS", gate = V(92, 0, -350), tile = RGB(176, 96, 214), edge = RGB(92, 40, 120) },
}

local Parcelas = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Parcelas)
local Luminarias = require(script.Parent.LuminariaService)
if Parcelas.ON then
	Senderos.ROAD = Parcelas.CAMINO
	Senderos.ROAD2 = Parcelas.CAMINO2
	Senderos.ZONES[1].text, Senderos.ZONES[2].text = "PARCELA 1", "PARCELA 2"
	Senderos.ZONES[1].gate, Senderos.ZONES[2].gate = Parcelas.CAMINO[#Parcelas.CAMINO], Parcelas.CAMINO2[#Parcelas.CAMINO2]
end

local WOOD_DARK = RGB(92, 62, 40)
local LANTERN = RGB(255, 214, 120)
local SNOW = RGB(236, 242, 250)
local GHOST = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

local folder
local rayParams, overlap

local function block(name, size, cframe, color, props)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CastShadow = false
	if props then
		for key, value in props do
			(part :: any)[key] = value
		end
	end
	part.Parent = folder
	return part
end

local function flat(name, size, cframe, color)
	return block(name, size, cframe, color, GHOST)
end

local function label(part, face, text, color, stroke)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeColor3 = stroke
	t.TextStrokeTransparency = 0
	t.Parent = gui
end

-- Altura del suelo en (x, z), sin contar lo que construye este módulo.
local function ground(x, z)
	local hit = Workspace:Raycast(V(x, 160, z), V(0, -320, 0), rayParams)
	return if hit then hit.Position.Y else 2
end

-- ¿Hay algo (árbol, valla, banco...) en el sitio del poste? Entonces no se pone.
local function busy(at, y)
	local parts = Workspace:GetPartBoundsInBox(CFrame.new(at.X, y + 4, at.Z), V(3, 6, 3), overlap)
	for _, p in parts do
		if p.Name ~= "Ground" and p.Name ~= "Tile" and p.CanCollide then
			return true
		end
	end
	return false
end

local function lantern(at)
	local y = ground(at.X, at.Z)
	if busy(at, y) then
		return false
	end
	local h = 6
	block("Poste", V(0.8, h, 0.8), CFrame.new(at.X, y + h / 2, at.Z), WOOD_DARK, { CanCollide = true })
	flat("Base", V(1.6, 0.6, 1.6), CFrame.new(at.X, y + 0.3, at.Z), RGB(120, 120, 130))
	-- Farol de la región colgado de un brazo. Si no se puede tallar, el cubo de luz de siempre.
	local family = Luminarias.familyAt(V(at.X, y, at.Z))
	local hung = CFrame.new(at.X, y + h - 0.35, at.Z)
	if Luminarias.place(folder, hung * CFrame.new(1.35, 0.15 - Luminarias.HEIGHT, 0), family, nil, true) then
		block("Brazo", V(2.3, 0.4, 0.4), hung * CFrame.new(0.75, 0.3, 0), WOOD_DARK, GHOST)
		flat("Nieve", V(2.4, 0.2, 0.6), hung * CFrame.new(0.75, 0.6, 0), SNOW)
		flat("Nieve", V(1, 0.25, 1), CFrame.new(at.X, y + h + 0.12, at.Z), SNOW)
		return true
	end
	local lamp = flat("Farol", V(1.3, 1.3, 1.3), CFrame.new(at.X, y + h + 0.65, at.Z), LANTERN)
	lamp.Material = Enum.Material.Neon
	flat("Tapa", V(1.8, 0.35, 1.8), CFrame.new(at.X, y + h + 1.45, at.Z), WOOD_DARK)
	flat("Nieve", V(1.9, 0.25, 1.9), CFrame.new(at.X, y + h + 1.75, at.Z), SNOW)
	return true
end

-- Pictogramas de cubos encima de los postes: se entienden sin leer.
local function grassIcon(c)
	flat("Tierra", V(2.4, 0.8, 2.4), c * CFrame.new(0, 0.4, 0), RGB(120, 84, 52))
	flat("Hierba", V(2.4, 0.5, 2.4), c * CFrame.new(0, 1.05, 0), RGB(118, 186, 64))
	flat("Mango", V(0.35, 2.6, 0.35), c * CFrame.new(0.3, 2.3, 0) * CFrame.Angles(0, 0, math.rad(-25)), RGB(150, 104, 60))
	flat("Pico", V(2.2, 0.45, 0.45), c * CFrame.new(0.85, 3.45, 0) * CFrame.Angles(0, 0, math.rad(-25)), RGB(170, 176, 190))
end

local function mushroomIcon(c)
	flat("Pie", V(0.9, 1.6, 0.9), c * CFrame.new(0, 0.8, 0), RGB(240, 230, 210))
	flat("Sombrero", V(2.6, 1, 2.6), c * CFrame.new(0, 2, 0), RGB(196, 64, 70))
	flat("Copete", V(1.6, 0.5, 1.6), c * CFrame.new(0, 2.7, 0), RGB(196, 64, 70))
	for _, p in { { 0.8, 0.8 }, { -0.7, -0.6 }, { 0.6, -0.9 } } do
		flat("Lunar", V(0.5, 0.2, 0.5), c * CFrame.new(p[1], 2.55, p[2]), RGB(255, 250, 240))
	end
end

local ICONS = { meadow = grassIcon, mushroom = mushroomIcon }

-- Poste con un tablón por zona, cada uno apuntando hacia su puerta.
local function crossroad(at, zones)
	local y = ground(at.X, at.Z)
	local base = CFrame.new(at.X, y, at.Z)
	block("Poste", V(1, 9, 1), base * CFrame.new(0, 4.5, 0), WOOD_DARK, { CanCollide = true })
	for i, zone in zones do
		local dir = (V(zone.gate.X, 0, zone.gate.Z) - V(at.X, 0, at.Z)).Unit
		local c = CFrame.lookAt(V(at.X, y, at.Z), V(at.X, y, at.Z) + dir)
		local h = 7.6 - (i - 1) * 2.2
		local plank = flat("Tablon", V(0.6, 1.9, 7), c * CFrame.new(0, h, -3.2), zone.tile)
		flat("Punta", V(0.6, 1.4, 1.4), c * CFrame.new(0, h, -6.8) * CFrame.Angles(math.rad(45), 0, 0), zone.tile)
		label(plank, Enum.NormalId.Left, zone.text, RGB(255, 255, 255), zone.edge)
		label(plank, Enum.NormalId.Right, zone.text, RGB(255, 255, 255), zone.edge)
		-- El pictograma va al final del tablón, sobre la punta.
		local icon = ICONS[zone.key]
		if icon then
			icon(c * CFrame.new(0, h + 1, -6.2))
		end
	end
	flat("Nieve", V(1.4, 0.35, 1.4), base * CFrame.new(0, 9.15, 0), SNOW)
end

-- La aparición mira a la primera roca marcada (antes miraba a la torre).
function Senderos.orientSpawn(target: Vector3)
	local plaza = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Plaza")
	local spawn = plaza and plaza:FindFirstChildOfClass("SpawnLocation")
	if not spawn or typeof(target) ~= "Vector3" then
		return false
	end
	local p = spawn.Position
	spawn.CFrame = CFrame.lookAt(p, V(target.X, p.Y, target.Z))
	spawn:SetAttribute("Mira", target) -- FirstView coloca ahí la primera cámara
	return true
end

function Senderos.build()
	if folder and folder.Parent then
		return folder
	end
	folder = Instance.new("Model")
	folder.Name = "SenderosZonas"
	rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { folder }
	rayParams.RespectCanCollide = true
	overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { folder }

	local placed, skipped = 0, 0
	local road = Senderos.ROAD
	local side = 1
	local pieces = {}
	for _, path in { road, Senderos.ROAD2 } do
		for i = 1, #path - 1 do
			table.insert(pieces, { path[i], path[i + 1] })
		end
	end
	for i, piece in pieces do
		local a, b = piece[1], piece[2]
		local length = (b - a).Magnitude
		local dir = (b - a).Unit
		local normal = V(-dir.Z, 0, dir.X)
		local d = if i == 1 then 0 else Senderos.LANTERN_STEP / 2
		while d < length do
			local at = a + dir * d + normal * Senderos.SIDE * side
			if lantern(at) then
				placed += 1
			else
				-- Si el sitio está ocupado, prueba al otro lado antes de rendirse.
				if lantern(a + dir * d - normal * Senderos.SIDE * side) then
					placed += 1
				else
					skipped += 1
				end
			end
			side = -side
			d += Senderos.LANTERN_STEP
		end
	end

	-- Salida sur de la plaza: un tablón por zona, visible desde la tienda de taladros. En el cruce
	-- de las zonas ya hay un poste con sus nombres (Superficie.Detalles.Poste): no se duplica.
	crossroad(road[1] + V(-9, 0, 2), Senderos.ZONES)

	folder:SetAttribute("Farolas", placed)
	folder:SetAttribute("Omitidas", skipped)
	folder.Parent = Workspace
	return folder
end

return Senderos
