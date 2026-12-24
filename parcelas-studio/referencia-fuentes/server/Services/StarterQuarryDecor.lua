-- Decorado de la cantera de bienvenida (StarterQuarry), en cubos y con nieve, como el resto de la plaza.
-- Bóveda: "Teaching Through Level Design" (una señal, un significado) y "Lobby and Hub Design" (desde
-- la aparición se ve la acción principal; la primera estación a menos de 15 s; la tienda en el camino
-- de vuelta).
--   * Un recinto claro: suelo de grava a cuadros, muro bajo de piedra con nieve por tres lados y
--     abierto hacia la aparición y Bujía. Nada dentro estorba: el muro va por el borde y el suelo,
--     las baldosas y los adornos no chocan ni reciben clics.
--   * La primera roca (la más cercana a la aparición) lleva un aro de cubos dorados y destellos.
--   * Lenguaje de caminos: baldosas VERDES llevan a VENDER y NARANJAS a la tienda de TALADROS
--     (mejorar). Cada camino sale de la cantera con su poste y acaba en una plataforma del mismo color.
--   * Rendimiento: unas 330 piezas ancladas, sin sombras en lo pequeño y sin luces dinámicas.
local Workspace = game:GetService("Workspace")

local V = Vector3.new
local RGB = Color3.fromRGB
local Decor = {}

Decor.GROUND_Y = 2
-- Recinto (en planta): x de -62 a -28, z de 14 a 52. Abierto al este y al sureste (Bujía y
-- aparición). La farola y la maceta de la plaza (-26, 27) quedan fuera: antes había una roca al lado.
Decor.MIN = V(-62, 0, 14)
Decor.MAX = V(-28, 0, 52)
Decor.FIRST_SPOT = V(-34, 2, 40) -- la roca más cercana a la aparición (0, 2, 62)
-- Caminos (puntos en planta).
Decor.SELL_PATH = { V(-27, 0, 38), V(-6, 0, 26), V(55, 0, 10), V(67, 0, 9) } -- acaba al alcance del mostrador
-- Vuelta de VENDER a TALADROS (la tienda en el camino de vuelta), sin pisar bancos ni farolas.
Decor.RETURN_PATH = { V(58, 0, 3), V(30, 0, -12), V(-30, 0, -38), V(-54, 0, -44) }
Decor.SHOP_PATH = { V(-56, 0, 11), V(-56, 0, -10), V(-54, 0, -44) }

local SELL = { tile = RGB(88, 196, 96), edge = RGB(46, 128, 58), text = "VENDER" }
local SHOP = { tile = RGB(255, 150, 48), edge = RGB(196, 96, 24), text = "TALADROS" }
local STONE = { RGB(132, 136, 146), RGB(116, 120, 130), RGB(148, 150, 158), RGB(124, 126, 136) }
local GRAVEL = { RGB(150, 140, 126), RGB(138, 128, 114), RGB(160, 150, 136), RGB(144, 136, 124) }
local SNOW = RGB(246, 250, 255)
local WOOD, WOOD_DARK = RGB(150, 102, 62), RGB(110, 72, 44)
local GOLD, LANTERN = RGB(255, 206, 64), RGB(255, 214, 120)

local folder
local rayParams
local rng = Random.new(20261219) -- siempre el mismo dibujo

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
	part.CastShadow = size.Magnitude > 6
	if props then
		for key, value in props do
			(part :: any)[key] = value
		end
	end
	part.Parent = folder
	return part
end

-- Piezas planas o de adorno: ni chocan ni reciben clics ni rayos (no tapan las rocas).
local GHOST = { CanCollide = false, CanQuery = false, CanTouch = false }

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
	local text_ = Instance.new("TextLabel")
	text_.Size = UDim2.fromScale(1, 1)
	text_.BackgroundTransparency = 1
	text_.Font = Enum.Font.FredokaOne
	text_.TextScaled = true
	text_.Text = text
	text_.TextColor3 = color
	text_.TextStrokeColor3 = stroke
	text_.TextStrokeTransparency = 0
	text_.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
	pad.Parent = text_
end

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

-- Suelo de grava a cuadros de 4 studs, con el borde nevado.
local function floor()
	local y = Decor.GROUND_Y
	for x = Decor.MIN.X + 2, Decor.MAX.X - 2, 4 do
		for z = Decor.MIN.Z + 2, Decor.MAX.Z - 2, 4 do
			local edge = x <= Decor.MIN.X + 2 or z <= Decor.MIN.Z + 2 or z >= Decor.MAX.Z - 2
			local h = 0.2 + rng:NextInteger(0, 1) * 0.1
			local color = if edge then SNOW else pick(GRAVEL)
			flat("Grava", V(4, h, 4), CFrame.new(x, y + h / 2, z), color).Material = if edge then Enum.Material.Snow else Enum.Material.SmoothPlastic
		end
	end
end

-- Muro bajo de cubos de piedra (3 studs) con nieve encima; deja huecos donde se indique.
local function wall(from, to, gaps)
	local dir = (to - from).Unit
	local length = (to - from).Magnitude
	local look = CFrame.lookAt(V(), dir)
	local i = 0
	for d = 1.5, length - 1.5, 3 do
		local p = from + dir * d
		local inGap = false
		for _, gap in gaps or {} do
			if (V(p.X, 0, p.Z) - gap.at).Magnitude < gap.half then
				inGap = true
			end
		end
		if not inGap then
			i += 1
			local tall = (i % 3 == 0)
			local base = CFrame.new(p.X, Decor.GROUND_Y + 1.5, p.Z) * look.Rotation
			block("Muro", V(3, 3, 3), base, pick(STONE))
			local top = 3
			if tall then
				block("Muro", V(3, 3, 3), base + V(0, 3, 0), pick(STONE))
				top = 6
			end
			flat("Nieve", V(3.2, 0.5, 3.2), base + V(0, top - 1.25, 0), SNOW).Material = Enum.Material.Snow
		end
	end
end

local function lantern(at, tall)
	local h = tall or 7
	block("Poste", V(0.8, h, 0.8), CFrame.new(at.X, Decor.GROUND_Y + h / 2, at.Z), WOOD_DARK)
	block("Brazo", V(2.2, 0.5, 0.5), CFrame.new(at.X + 0.7, Decor.GROUND_Y + h - 0.3, at.Z), WOOD_DARK, GHOST)
	local lamp = flat("Farol", V(1.2, 1.4, 1.2), CFrame.new(at.X + 1.5, Decor.GROUND_Y + h - 1.3, at.Z), LANTERN)
	lamp.Material = Enum.Material.Neon
	flat("Tapa", V(1.6, 0.3, 1.6), CFrame.new(at.X + 1.5, Decor.GROUND_Y + h - 0.45, at.Z), WOOD_DARK)
end

-- Cartel grande de la cantera, mirando a la aparición (detrás del muro norte).
local function bigSign()
	local c = CFrame.new(-42, Decor.GROUND_Y, 11.5)
	for _, x in { -8, 8 } do
		block("Poste", V(1.2, 13, 1.2), c * CFrame.new(x, 6.5, 0), WOOD_DARK)
	end
	local board = block("Cartel", V(18, 5, 1), c * CFrame.new(0, 10, 0), WOOD)
	flat("Nieve", V(18.4, 0.6, 1.4), c * CFrame.new(0, 12.7, 0), SNOW).Material = Enum.Material.Snow
	label(board, Enum.NormalId.Back, "⛏ CANTERA", RGB(255, 240, 200), RGB(60, 36, 16))
	label(board, Enum.NormalId.Front, "⛏ CANTERA", RGB(255, 240, 200), RGB(60, 36, 16))
	-- Mineral de muestra en cubos sobre el cartel: piedra, arcilla, carbón y cobre.
	for i, color in { RGB(140, 140, 150), RGB(196, 110, 70), RGB(44, 44, 50), RGB(214, 128, 60) } do
		flat("Muestra", V(1.6, 1.6, 1.6), c * CFrame.new(-6 + (i - 1) * 4, 14, 0) * CFrame.Angles(0, math.rad(20 * i), 0), color)
	end
end

-- Vagoneta con mineral y un trozo de vía, fuera del muro oeste (no estorba).
local function cart()
	local c = CFrame.new(-67, Decor.GROUND_Y, 30)
	for _, x in { -1.3, 1.3 } do
		flat("Riel", V(0.4, 0.3, 16), c * CFrame.new(x, 0.15, 0), RGB(90, 90, 98))
	end
	for z = -7, 7, 2 do
		flat("Traviesa", V(4, 0.25, 0.8), c * CFrame.new(0, 0.12, z), WOOD_DARK)
	end
	block("Vagoneta", V(3.6, 2.2, 4.4), c * CFrame.new(0, 1.9, 1), RGB(96, 98, 108))
	block("Borde", V(3.8, 0.4, 4.6), c * CFrame.new(0, 3.1, 1), RGB(70, 72, 80), GHOST)
	for _, w in { V(-1.9, 0.6, -0.4), V(1.9, 0.6, -0.4), V(-1.9, 0.6, 2.4), V(1.9, 0.6, 2.4) } do
		flat("Rueda", V(0.5, 1.2, 1.2), c * CFrame.new(w), RGB(36, 36, 40))
	end
	for i = 1, 7 do
		local color = if i % 3 == 0 then RGB(214, 128, 60) else RGB(44, 44, 50)
		flat("Mena", V(1.1, 1.1, 1.1), c * CFrame.new(rng:NextNumber(-1, 1), 3.4 + (i % 2) * 0.5, 1 + rng:NextNumber(-1.4, 1.4)) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0.3), color)
	end
end

local function crates(at)
	block("Caja", V(2.6, 2.6, 2.6), CFrame.new(at.X, Decor.GROUND_Y + 1.3, at.Z), WOOD)
	block("Caja", V(2.6, 2.6, 2.6), CFrame.new(at.X + 2.8, Decor.GROUND_Y + 1.3, at.Z + 0.4) * CFrame.Angles(0, 0.3, 0), WOOD)
	block("Caja", V(2.2, 2.2, 2.2), CFrame.new(at.X + 1.3, Decor.GROUND_Y + 3.7, at.Z + 0.2) * CFrame.Angles(0, -0.2, 0), WOOD_DARK)
	flat("Nieve", V(2.4, 0.3, 2.4), CFrame.new(at.X + 1.3, Decor.GROUND_Y + 4.95, at.Z + 0.2) * CFrame.Angles(0, -0.2, 0), SNOW)
end

-- Aro de cubos dorados y destellos alrededor de la primera roca.
local function firstMarker()
	local p = Decor.FIRST_SPOT
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		flat("Oro", V(1, 0.6, 1), CFrame.new(p.X + math.cos(a) * 5, Decor.GROUND_Y + 0.5, p.Z + math.sin(a) * 5) * CFrame.Angles(0, a, 0), GOLD).Material = Enum.Material.Neon
	end
	local anchor = flat("Destellos", V(1, 1, 1), CFrame.new(p.X, Decor.GROUND_Y + 2, p.Z), GOLD)
	anchor.Transparency = 1
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(GOLD)
	sparks.LightEmission = 0.8
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.8, 1.4)
	sparks.Rate = 6
	sparks.Speed = NumberRange.new(1.5, 3)
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.Shape = Enum.ParticleEmitterShape.Box
	anchor.Size = V(6, 3, 6)
	sparks.Parent = anchor
end

-- Altura del suelo en (x, z): la plaza está a Y = 2 y el porche de VENDER algo más alto. Se mira desde
-- poco por encima para no dar con tejados ni farolas.
local function ground(x, z)
	local hit = Workspace:Raycast(V(x, Decor.GROUND_Y + 3, z), V(0, -8, 0), rayParams)
	return if hit then hit.Position.Y else Decor.GROUND_Y
end

-- Baldosas de color cada 4,5 studs a lo largo del camino, y una plataforma al final.
local function path(points, style, noEnd)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local dir = (b - a).Unit
		local length = (b - a).Magnitude
		local rot = CFrame.lookAt(V(), dir).Rotation
		local start = if i == 1 then 0 else 4.5
		for d = start, length, 4.5 do
			local p = a + dir * d
			local base = CFrame.new(p.X, ground(p.X, p.Z) + 0.12, p.Z) * rot
			flat("Baldosa", V(3.2, 0.24, 3.2), base, style.edge)
			flat("Baldosa", V(2.4, 0.3, 2.4), base + V(0, 0.04, 0), style.tile)
			-- Bordillo: un cubo bajo de piedra clara a cada lado, una baldosa sí y otra no (oscuro hacía ruido).
			if math.round(d / 4.5) % 2 == 1 then
				for _, side in { -2.9, 2.9 } do
					flat("Bordillo", V(0.9, 0.35, 0.9), base * CFrame.new(side, 0.15, 0), RGB(206, 210, 218))
				end
			end
		end
	end
	if noEnd then
		return
	end
	local last = points[#points]
	local y = ground(last.X, last.Z)
	flat("Plataforma", V(9, 0.24, 9), CFrame.new(last.X, y + 0.12, last.Z), style.edge)
	flat("Plataforma", V(7.6, 0.3, 7.6), CFrame.new(last.X, y + 0.16, last.Z), style.tile)
end

-- Poste indicador a la salida de la cantera: tablón del color del camino con su nombre.
local function signpost(at, toward, style)
	local dir = (V(toward.X, 0, toward.Z) - V(at.X, 0, at.Z)).Unit
	local c = CFrame.lookAt(V(at.X, Decor.GROUND_Y, at.Z), V(at.X, Decor.GROUND_Y, at.Z) + dir)
	block("Poste", V(0.8, 7, 0.8), c * CFrame.new(0, 3.5, 0), WOOD_DARK)
	-- El tablón apunta hacia el destino (punta en forma de flecha con un cubo girado).
	local plank = block("Tablon", V(0.6, 1.8, 6), c * CFrame.new(0, 5.6, -2.4), style.tile, GHOST)
	flat("Punta", V(0.6, 1.3, 1.3), c * CFrame.new(0, 5.6, -5.5) * CFrame.Angles(math.rad(45), 0, 0), style.tile)
	label(plank, Enum.NormalId.Left, style.text, RGB(255, 255, 255), style.edge)
	label(plank, Enum.NormalId.Right, style.text, RGB(255, 255, 255), style.edge)
	flat("Nieve", V(0.9, 0.3, 6.2), c * CFrame.new(0, 6.65, -2.4), SNOW)
end

-- Quita las matas sueltas que quedaban dentro de la cantera o sobre un camino (eran ruido y tapaban).
local function clearClutter()
	local plaza = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Plaza")
	if not plaza then
		return 0
	end
	local function nearPath(p, points)
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local ab = b - a
			local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
			if (p - (a + ab * t)).Magnitude < 3.5 then
				return true
			end
		end
		return false
	end
	local removed = 0
	local candidates = {}
	for _, child in plaza:GetChildren() do
		if child.Name == "Mata" and child:IsA("Model") then
			table.insert(candidates, child)
		end
	end
	-- Hierbas nevadas sueltas del suelo (Superficie.Detalles) dentro del recinto o sobre un camino.
	local details = Workspace.Map:FindFirstChild("Superficie") and Workspace.Map.Superficie:FindFirstChild("Detalles")
	if details then
		for _, child in details:GetChildren() do
			if child:IsA("BasePart") or child:IsA("Model") then
				table.insert(candidates, child)
			end
		end
	end
	for _, child in candidates do
		do
			local p = child:GetPivot().Position
			local flatP = V(p.X, 0, p.Z)
			local inside = p.X > Decor.MIN.X - 2 and p.X < Decor.MAX.X + 4 and p.Z > Decor.MIN.Z - 2 and p.Z < Decor.MAX.Z + 2
			if inside or nearPath(flatP, Decor.SELL_PATH) or nearPath(flatP, Decor.SHOP_PATH) or nearPath(flatP, Decor.RETURN_PATH) then
				child:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

function Decor.build()
	if folder and folder.Parent then
		return folder
	end
	folder = Instance.new("Model")
	folder.Name = "CanteraDecorado"
	rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { folder, Workspace:FindFirstChild("CanteraBienvenida") }
	rayParams.RespectCanCollide = true
	floor()
	-- Muros: oeste entero; norte con hueco para el camino de TALADROS; sur hasta media cantera.
	wall(V(-62, 0, 14), V(-62, 0, 52))
	wall(V(-62, 0, 14), V(-28, 0, 14), { { at = V(-56, 0, 14), half = 4.5 } })
	wall(V(-62, 0, 52), V(-40, 0, 52))
	lantern(V(-59, 0, 17))
	lantern(V(-59, 0, 49))
	lantern(V(-31, 0, 17))
	lantern(V(-38, 0, 54.5), 8)
	bigSign()
	cart()
	crates(V(-46, 0, 48.5))
	firstMarker()
	path(Decor.SELL_PATH, SELL)
	path(Decor.SHOP_PATH, SHOP)
	path(Decor.RETURN_PATH, SHOP, true)
	signpost(V(-25, 0, 32), Decor.SELL_PATH[2], SELL) -- al sur del arranque: no tapa la cámara junto a la primera roca
	signpost(V(-51, 0, 9), Decor.SHOP_PATH[2], SHOP)
	folder:SetAttribute("Matas", clearClutter())
	folder.Parent = Workspace
	return folder
end

return Decor
