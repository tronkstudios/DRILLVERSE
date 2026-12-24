-- Viste los dos puestos del primer minuto, VENDER y TALADROS, con el mismo lenguaje que los caminos:
-- VERDE = vender (moneda), NARANJA = mejorar (taladro). Solo decorado, en cubos y con nieve:
--   · El tablón colgado y el cartel «Písame para vender» toman el color de su camino (antes eran de
--     madera y el de la báscula, anaranjado: chocaba con el camino verde).
--   · Un emblema de cubos a cada lado del tablón: moneda verde y dorada / taladro naranja.
--   · Una guirnalda de banderines del color del puesto bajo el alero, y nieve sobre las tejas que se
--     ven desde arriba.
--   · Una vagoneta con mena junto a cada puesto, donde no estorba (se busca un hueco libre).
-- Rendimiento: unas 200 piezas ancladas, sin luces, sin sombras en lo pequeño; nada choca salvo la
-- vagoneta. Se llama una vez desde StarterQuarry.start(), después del mapa.
local Workspace = game:GetService("Workspace")

local V, RGB = Vector3.new, Color3.fromRGB

local Puestos = {}

Puestos.STYLES = {
	Vender = {
		board = RGB(64, 160, 72), trim = RGB(36, 104, 44), flag = RGB(88, 196, 96), emblem = "coin",
		text = "VENDER", stand = { 11.7, 6 }, -- caballete: studs delante del tablón y a su derecha
		cart = { RGB(255, 206, 64), RGB(88, 196, 96), RGB(232, 236, 240) }, -- monedas y mena
	},
	Taladros = {
		board = RGB(232, 128, 36), trim = RGB(168, 80, 20), flag = RGB(255, 150, 48), emblem = "drill",
		text = "TALADROS", stand = { 10.7, -7 },
		cart = { RGB(44, 44, 50), RGB(214, 128, 60), RGB(150, 150, 160) }, -- carbón, cobre y hierro
	},
}

local WHITE = RGB(250, 250, 246)
local SNOW = RGB(246, 250, 255)
local GOLD = RGB(255, 206, 64)
local IRON = RGB(96, 98, 108)
local WOOD_DARK = RGB(92, 62, 40)
local GHOST = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

local folder
local rng = Random.new(1219)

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

-- Busca la tienda en la plaza (hay varios modelos «Tienda»).
local function findShop(name: string): Model?
	local plaza = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Plaza")
	if not plaza then
		return nil
	end
	for _, d in plaza:GetDescendants() do
		if d.Name == name and d:IsA("Model") and d.Parent and d.Parent.Name == "Tienda" then
			return d
		end
	end
	return nil
end

-- Emblemas de cubos (se leen sin texto). c mira hacia fuera del puesto.
local function coin(c, style)
	flat("Moneda", V(2.6, 2.6, 0.5), c, GOLD).Material = Enum.Material.Neon
	flat("MonedaBorde", V(3, 3, 0.4), c * CFrame.new(0, 0, 0.12), RGB(196, 150, 40))
	flat("MonedaCentro", V(1.3, 1.3, 0.6), c * CFrame.new(0, 0, -0.05), style.board)
end

local function drill(c, style)
	flat("Placa", V(3, 3, 0.4), c * CFrame.new(0, 0, 0.12), style.trim)
	flat("Cuerpo", V(1.4, 1.3, 0.5), c * CFrame.new(-0.6, 0.5, -0.1), style.flag)
	flat("Mango", V(0.6, 1.2, 0.5), c * CFrame.new(-0.8, -0.6, -0.1), WOOD_DARK)
	flat("Broca", V(0.9, 0.9, 0.5), c * CFrame.new(0.5, 0.5, -0.1), RGB(190, 196, 206))
	flat("Punta", V(0.5, 0.5, 0.5), c * CFrame.new(1.15, 0.5, -0.1), RGB(220, 226, 236))
end

local EMBLEMS = { coin = coin, drill = drill }

-- Guirnalda de banderines entre a y b, con algo de caída en el centro.
local function bunting(a: Vector3, b: Vector3, style)
	local dir = b - a
	local length = dir.Magnitude
	local rot = CFrame.lookAt(V(), V(dir.X, 0, dir.Z)).Rotation
	local n = math.floor(length / 1.6)
	local sag = 0.9
	for i = 0, n do
		local t = i / n
		local p = a + dir * t - V(0, sag * 4 * t * (1 - t), 0)
		if i < n then
			local q = a + dir * ((i + 1) / n) - V(0, sag * 4 * ((i + 1) / n) * (1 - (i + 1) / n), 0)
			flat("Cuerda", V(0.12, 0.12, (q - p).Magnitude), CFrame.lookAt((p + q) / 2, q), RGB(60, 44, 32))
		end
		if i > 0 and i < n then
			local color = if i % 2 == 0 then WHITE else style.flag
			-- Banderín en V: dos cubos girados, el de abajo más estrecho.
			flat("Banderin", V(0.9, 0.7, 0.1), CFrame.new(p - V(0, 0.45, 0)) * rot, color)
			flat("Banderin", V(0.5, 0.5, 0.1), CFrame.new(p - V(0, 1, 0)) * rot, color)
		end
	end
end

-- Nieve sobre las piezas del tejado que se ven desde arriba.
local function snowRoof(shop: Model, above: number, front: Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { shop }
	local done = 0
	local snowed = {}
	for _, p in shop:GetDescendants() do
		if p:IsA("BasePart") and p.Position.Y > above and p.CFrame.UpVector.Y > 0.6 and p.Size.X * p.Size.Z >= 2 and p.Size.Y < 2 then
			-- En los tejados escalonados cada fila tapa media fila de abajo: se mira el centro y
			-- los dos bordes, y basta con que uno se vea desde el cielo.
			local seen = false
			for _, dz in { 0, p.Size.Z / 2 - 0.2, -(p.Size.Z / 2 - 0.2) } do
				local top = (p.CFrame * CFrame.new(0, p.Size.Y / 2, dz)).Position
				local hit = Workspace:Raycast(top + V(0, 30, 0), V(0, -31, 0), params)
				if hit and hit.Instance == p then
					seen = true
					break
				end
			end
			if seen then
				flat("Nieve", V(p.Size.X + 0.2, 0.3, p.Size.Z + 0.2), p.CFrame * CFrame.new(0, p.Size.Y / 2 + 0.15, 0), SNOW)
				done += 1
				table.insert(snowed, p)
			end
		end
	end
	-- Desde el suelo no se ve lo de encima del tejado: en la fila más baja de delante la nieve
	-- asoma por el borde (el alero nevado que se ve al llegar).
	local function reach(p, dir)
		local c = p.CFrame
		return math.abs(c.RightVector:Dot(dir)) * p.Size.X / 2 + math.abs(c.UpVector:Dot(dir)) * p.Size.Y / 2 + math.abs(c.LookVector:Dot(dir)) * p.Size.Z / 2
	end
	local edge = -math.huge
	for _, p in snowed do
		edge = math.max(edge, p.Position:Dot(front) + reach(p, front))
	end
	local rot = CFrame.lookAt(V(), front).Rotation
	local right = front:Cross(V(0, 1, 0))
	for _, p in snowed do
		local far = p.Position:Dot(front) + reach(p, front)
		if far > edge - 0.6 then
			local width = reach(p, right) * 2 + 0.2
			local at = p.Position + front * (far - p.Position:Dot(front) + 0.12) + V(0, reach(p, V(0, 1, 0)) - 0.05, 0)
			flat("Alero", V(width, 0.6, 0.25), CFrame.new(at) * rot, SNOW)
			for x = -width / 2 + 1, width / 2 - 1, 2.6 do -- carámbanos de nieve, uno sí y otro no
				flat("Gota", V(0.4, 0.5, 0.25), CFrame.new(at + right * x - V(0, 0.5, 0)) * rot, SNOW)
			end
		end
	end
	return done
end

-- Vagoneta con mena (sin vía), en el primer hueco libre cerca de «near».
local function oreCart(near: Vector3, facing: Vector3, style, shop: Model)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { folder }
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Exclude
	ground.FilterDescendantsInstances = { folder }
	ground.RespectCanCollide = true
	for radius = 0, 8, 2 do
		for k = 0, 7 do
			local a = k * math.pi / 4
			local at = near + V(math.cos(a) * radius, 0, math.sin(a) * radius)
			local hit = Workspace:Raycast(V(at.X, near.Y + 12, at.Z), V(0, -24, 0), ground)
			if hit and not hit.Instance:IsDescendantOf(shop) then
				local y = hit.Position.Y
				local free = true
				for _, p in Workspace:GetPartBoundsInBox(CFrame.new(at.X, y + 2.4, at.Z), V(5, 4, 6), overlap) do
					if p.Name ~= "Ground" and p.Name ~= "Tile" and p.Name ~= "Baldosa" then
						free = false
						break
					end
				end
				if free then
					local c = CFrame.lookAt(V(at.X, y, at.Z), V(at.X, y, at.Z) + facing)
					block("Vagoneta", V(3.6, 2.2, 4.4), c * CFrame.new(0, 1.9, 0), IRON, { CanCollide = true })
					flat("Borde", V(3.8, 0.4, 4.6), c * CFrame.new(0, 3.1, 0), RGB(70, 72, 80))
					for _, w in { V(-1.9, 0.6, -1.4), V(1.9, 0.6, -1.4), V(-1.9, 0.6, 1.4), V(1.9, 0.6, 1.4) } do
						flat("Rueda", V(0.5, 1.2, 1.2), c * CFrame.new(w), RGB(36, 36, 40))
					end
					for i = 1, 8 do
						local color = style.cart[i % #style.cart + 1]
						local ore = flat("Mena", V(1.1, 1.1, 1.1), c * CFrame.new(rng:NextNumber(-1, 1), 3.4 + (i % 2) * 0.5, rng:NextNumber(-1.4, 1.4)) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0.3), color)
						if color == GOLD then
							ore.Material = Enum.Material.Neon
						end
					end
					flat("Nieve", V(3.4, 0.25, 1.4), c * CFrame.new(0, 3.35, -1.6), SNOW)
					return at
				end
			end
		end
	end
	return nil
end

local function label(part, face, text, stroke)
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
	t.TextColor3 = WHITE
	t.TextStrokeColor3 = stroke
	t.TextStrokeTransparency = 0
	t.Parent = gui
	return t
end

-- Caballete bajo junto a la plataforma, a la altura de la cabeza del jugador. El tablón colgado
-- queda detrás de la barra superior del HUD mientras uno se acerca (medido: de 40 a 10 studs, entre
-- y=109 e y=154 en 1096x452); este se lee por debajo de ella. El colgado sigue para cuando llegas.
local function stand(at: Vector3, front: Vector3, style, shop: Model)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	params.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { folder }
	local right = front:Cross(V(0, 1, 0))
	for _, shift in { 0, 1.5, -1.5, 3, -3 } do
		local p = at + right * shift
		local hit = Workspace:Raycast(V(p.X, at.Y + 12, p.Z), V(0, -30, 0), params)
		if hit and not hit.Instance:IsDescendantOf(shop) then
			local y = hit.Position.Y
			local free = true
			for _, part in Workspace:GetPartBoundsInBox((CFrame.new(p.X, y, p.Z) * CFrame.lookAt(V(), front).Rotation) * CFrame.new(-1.2, 3, 0), V(12.5, 4, 2), overlap) do
				if part.CanCollide and part.Name ~= "Ground" and part.Name ~= "Tile" then
					free = false
					break
				end
			end
			if free then
				local c = CFrame.lookAt(V(p.X, y, p.Z), V(p.X, y, p.Z) + front)
				for _, x in { -4.5, 4.5 } do -- por fuera del marco: no cruzan las letras
					flat("Pata", V(0.6, 6, 0.6), c * CFrame.new(x, 3, 0.3), WOOD_DARK) -- sin choque: está junto al camino de vuelta
				end
				flat("Marco", V(8.4, 3.4, 0.5), c * CFrame.new(0, 4.6, 0.05), style.trim)
				local board = flat("Cartel", V(8, 3, 0.4), c * CFrame.new(0, 4.6, -0.05), style.flag) -- el tono claro: suele estar a contraluz
				for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
					-- Fondo pintado en la propia etiqueta (sin luz): a contraluz no se vuelve marrón.
					local t = label(board, face, style.text, style.trim)
					t.BackgroundTransparency = 0
					t.BackgroundColor3 = style.flag
				end
				EMBLEMS[style.emblem](c * CFrame.new(-6.4, 4.6, -0.05), style) -- al lado, a la vista (encima lo tapaba la barra)
				flat("Nieve", V(9.6, 0.3, 0.8), c * CFrame.new(0, 6.45, 0.1), SNOW)
				flat("Travesano", V(9.6, 0.5, 0.5), c * CFrame.new(0, 6.05, 0.3), WOOD_DARK)
				return true
			end
		end
	end
	return false
end

local function dress(name: string, cartNear: Vector3)
	local style = Puestos.STYLES[name]
	local shop = findShop(name)
	local sign = shop and shop:FindFirstChild("Sign")
	if not shop or not sign or not sign:IsA("BasePart") then
		return false
	end
	local front = shop:GetPivot().LookVector
	front = V(front.X, 0, front.Z).Unit
	local right = front:Cross(V(0, 1, 0))
	-- Tablón del color del camino, con el borde más oscuro.
	sign.Color = style.board
	local letrero = shop:FindFirstChild("Letrero")
	local small = letrero and letrero:FindFirstChild("Sign")
	if small and small:IsA("BasePart") then
		small.Color = style.board
	end
	local s = sign.Position
	local half = sign.Size.X / 2
	local facing = CFrame.lookAt(V(), front).Rotation
	for _, side in { -1, 1 } do
		local at = s + right * side * (half + 2.2) + front * 0.4
		EMBLEMS[style.emblem](CFrame.new(at) * facing, style) -- la cara de delante mira a la plaza
	end
	-- Banderines delante del alero, de lado a lado del puesto.
	local _, size = shop:GetBoundingBox()
	local width = math.min(math.max(size.X, size.Z) - 4, 24)
	bunting(s + front * 1.6 + V(0, 2.2, 0) - right * width / 2, s + front * 1.6 + V(0, 2.2, 0) + right * width / 2, style)
	snowRoof(shop, s.Y + 1, front)
	oreCart(cartNear, right, style, shop)
	stand(V(s.X, 2, s.Z) + front * style.stand[1] + right * style.stand[2], front, style, shop)
	return true
end

function Puestos.build()
	if folder and folder.Parent then
		return folder
	end
	folder = Instance.new("Model")
	folder.Name = "PuestosDecorado"
	folder.Parent = Workspace
	dress("Vender", V(60, 2, 19)) -- al norte del camino verde, junto a la báscula
	dress("Taladros", V(-70, 2, -47)) -- al oeste de la plataforma naranja
	return folder
end

return Puestos
