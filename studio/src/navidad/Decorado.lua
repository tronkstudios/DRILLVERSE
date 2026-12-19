-- Decorado de Navidad: árbol grande, muñeco de nieve, guirnaldas, árboles en cada puerta, gorros
-- y regalos de las rocas. Solo crea piezas; quien enciende y apaga es el script Navidad.
-- Todo es de adorno: sin colisión (menos los troncos), sin sombra y fuera de los raycasts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Navidad)
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)

local C, A, V = CFrame.new, CFrame.Angles, Vector3.new
local WHITE = Color3.new(1, 1, 1)
local WOOD = Color3.fromRGB(106, 72, 46)

local Decorado = {}

local function box(parent, x, y, z, cf, color, extra)
	local props = { CastShadow = false, CanQuery = false, CanTouch = false }
	for key, value in extra or {} do
		props[key] = value
	end
	return Models.box(parent, x, y, z, cf, color, props)
end

local function bulb(parent, at, index, size)
	local part = box(parent, size, size, size, C(at), Config.LIGHTS[index % #Config.LIGHTS + 1], { Name = "Bombilla", Material = Enum.Material.Neon })
	part:SetAttribute("Luz", index % #Config.LIGHTS)
	part:AddTag("LuzNavidad") -- el cliente las hace cambiar de color despacio
end

-- Guirnalda de luces que cuelga entre dos puntos.
local function garland(parent, a, b, sag)
	local count = math.max(3, math.round((b - a).Magnitude / 4))
	local last = a
	for i = 1, count do
		local t = i / count
		local at = a:Lerp(b, t) - V(0, math.sin(t * math.pi) * sag, 0)
		box(parent, 0.12, 0.12, (at - last).Magnitude, CFrame.lookAt((at + last) / 2, at), Color3.fromRGB(34, 48, 40))
		if i < count then
			bulb(parent, at - V(0, 0.35, 0), i, 0.6)
		end
		last = at
	end
end

local function gift(parent, cf, size, color, ribbon)
	box(parent, size, size * 0.8, size, cf * C(0, size * 0.4, 0), color)
	box(parent, size * 0.22, size * 0.84, size * 1.04, cf * C(0, size * 0.42, 0), ribbon)
	box(parent, size * 1.04, size * 0.83, size * 0.22, cf * C(0, size * 0.415, 0), ribbon)
	box(parent, size * 0.45, size * 0.2, size * 0.45, cf * C(0, size * 0.92, 0) * A(0, math.rad(45), 0), ribbon)
end

-- Abeto escalonado con nieve en cada piso, bolas de luz y estrella.
local function tree(parent, at, height, width, tiers)
	local model = Instance.new("Model")
	model.Name = "Abeto"
	local trunk = height * 0.12
	box(model, width * 0.18, trunk + 0.5, width * 0.18, C(at + V(0, trunk / 2, 0)), WOOD, { CanCollide = true })
	local step = (height - trunk) / tiers
	local n = 0
	for i = 0, tiers - 1 do
		local w = width * (1 - i / tiers * 0.86)
		local y = trunk + step * i
		box(model, w, step * 0.7, w, C(at + V(0, y + step * 0.35, 0)), i % 2 == 0 and Config.GREEN or Config.GREEN:Lerp(WHITE, 0.08))
		box(model, w * 0.82, step * 0.31, w * 0.82, C(at + V(0, y + step * 0.85, 0)), Config.SNOW)
		for k = 0, 3 do
			local turn = C(at + V(0, y + step * 0.2, 0)) * A(0, math.rad(k * 90), 0)
			n += 1
			bulb(model, (turn * C((i % 2 == 0 and 0.28 or -0.2) * w, 0, w / 2)).Position, n + i, math.max(0.5, width * 0.06))
		end
	end
	local star = math.max(0.9, width * 0.13)
	local top = C(at + V(0, height + star * 0.4, 0))
	for k = 0, 1 do
		box(model, star, star, star * (0.4 + k * 0.05), top * A(0, 0, math.rad(k * 45)), Config.GOLD, { Material = Enum.Material.Neon })
	end
	model.Parent = parent
	return model
end

local function snowman(parent, cf)
	local model = Instance.new("Model")
	model.Name = "MunecoNieve"
	local dark = Color3.fromRGB(38, 40, 52)
	box(model, 4, 3, 4, cf * C(0, 1.5, 0), Config.SNOW, { CanCollide = true })
	box(model, 3, 2.4, 3, cf * C(0, 4.1, 0), Config.SNOW)
	box(model, 2.2, 2, 2.2, cf * C(0, 6.2, 0), Config.SNOW)
	box(model, 3.2, 0.5, 3.2, cf * C(0, 5.3, 0), Config.RED)
	box(model, 0.7, 1.8, 0.3, cf * C(0.8, 4.4, -1.6), Config.RED)
	box(model, 0.35, 0.35, 1.2, cf * C(0, 6.1, -1.5), Color3.fromRGB(255, 140, 50))
	for _, s in { -1, 1 } do
		box(model, 0.35, 0.4, 0.2, cf * C(s * 0.5, 6.6, -1.12), dark)
		box(model, 2.4, 0.3, 0.3, cf * C(s * 2.4, 4.6, 0) * A(0, 0, math.rad(s * 25)), WOOD)
	end
	box(model, 3, 0.3, 3, cf * C(0, 7.3, 0), dark)
	box(model, 1.9, 1.6, 1.9, cf * C(0, 8.2, 0), dark)
	model.Parent = parent
end

local function candyCane(parent, cf)
	for i = 0, 5 do
		box(parent, 0.8, 1, 0.8, cf * C(0, i + 0.5, 0), i % 2 == 0 and Config.RED or WHITE)
	end
	box(parent, 0.8, 0.8, 1, cf * C(0, 6.3, -0.4), Config.RED)
	box(parent, 0.8, 0.8, 1, cf * C(0, 6.3, -1.4), WHITE)
	box(parent, 0.8, 0.9, 0.8, cf * C(0, 5.5, -1.9), Config.RED)
end

------------------------------------------------------------------ MAPA
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include

local function floorAt(x, z, near)
	local hit = workspace:Raycast(V(x, near + 24, z), V(0, -34, 0), ground)
	return hit and math.abs(hit.Position.Y - near) < 7 and hit.Position or nil
end

-- Sitio sin nada que estorbe (el suelo y las matas pequeñas no cuentan).
local function free(at, width)
	for _, part in workspace:GetPartBoundsInBox(C(at + V(0, 8, 0)), V(width, 13, width)) do
		if part.Name ~= "Ground" and part.Name ~= "Tile" and part.Name ~= "Limit" and part.Size.Magnitude > 3 then
			return false
		end
	end
	return true
end

local function plaza(folder)
	local model = Instance.new("Model")
	model.Name = "Plaza"
	local at = floorAt(-36, -8, 2)
	if at and free(at, 13) then
		local big = tree(model, at, 28, 14, 7)
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness = Config.GOLD, 34, 0.9
		lamp.Parent = big:FindFirstChild("Bombilla")
		local colors = { Config.RED, Color3.fromRGB(70, 130, 220), Config.GREEN, WHITE }
		for i, p in { { 6, 6.5 }, { 2, 8 }, { -4.5, 7 }, { 8, 1.5 }, { 7.4, -4.5 } } do
			gift(model, C(at + V(p[1], 0, p[2])) * A(0, math.rad(i * 37), 0), 1.8 + i % 3 * 0.5, colors[i % 4 + 1], i % 4 == 3 and Config.RED or Config.GOLD)
		end
	else
		warn("[Navidad] el sitio del árbol grande está ocupado: no se pone")
	end
	local man = floorAt(24, 46, 2)
	if man then
		snowman(model, CFrame.lookAt(man, V(0, man.Y, 62)))
	end
	-- Detrás y a la derecha de la aparición: la aparición mira a la cantera y el cartel la tapaba.
	local sign = floorAt(16, 78, 2)
	if sign then
		Models.postSign(model, CFrame.lookAt(sign, V(0, sign.Y, 60)), 13, 4, "¡Feliz Navidad!", Config.RED)
	end
	for _, s in { -1, 1 } do -- de farola a farola y del castillete a cada farola
		garland(model, V(-25, 10, s * 27), V(25, 10, s * 27), 2.2)
		for _, x in { -1, 1 } do
			garland(model, V(x * 5, 26, s * 5), V(x * 25, 10.4, s * 27), 2)
		end
	end
	model.Parent = folder
end

-- Dos abetos con luces a los lados del camino de cada puerta, por fuera.
local function gate(folder, field)
	local f = field.entry == "E" and 1 or -1
	local model = Instance.new("Model")
	model.Name = "Puerta" .. field.id
	local tops = {}
	for _, s in { -1, 1 } do
		for _, spot in { { 84, 15 }, { 80, 19 }, { 90, 14 }, { 96, 14 }, { 102, 14 } } do
			local at = floorAt(field.center.X + spot[1] * f, field.center.Z + spot[2] * s, field.center.Y)
			if at and free(at, 6) then
				tree(model, at, 12, 6, 4)
				gift(model, C(at + V(-f * 1, 0, -s * 4)), 1.5, s > 0 and Config.RED or Config.GREEN, Config.GOLD)
				tops[s] = at + V(0, 11.5, 0)
				break
			end
		end
		local cane = floorAt(field.center.X + 76 * f, field.center.Z + 12.5 * s, field.center.Y)
		if cane and free(cane, 1.5) then
			candyCane(model, CFrame.lookAt(cane, cane + V(f, 0, 0)))
		end
	end
	if tops[1] and tops[-1] then
		garland(model, tops[1], tops[-1], 1.6)
	end
	model.Parent = folder
end

-- Nieve amontonada: tres bloques bajos, sin colisión para no estorbar.
local function drift(parent, at, size, turn)
	local cf = C(at) * A(0, turn, 0)
	box(parent, size, 0.9, size * 0.8, cf * C(0, 0.3, 0), Config.SNOW)
	box(parent, size * 0.6, 1.5, size * 0.5, cf * C(size * 0.1, 0.5, 0), Config.SNOW:Lerp(WHITE, 0.4))
	box(parent, size * 0.4, 0.8, size * 0.45, cf * C(-size * 0.45, 0.25, size * 0.3), Config.SNOW:Lerp(WHITE, 0.2))
end

-- Dentro de cada zona: abetos, regalos y nieve en sitios libres, separados entre sí y lejos de la puerta.
-- En las Islas Flotantes no hay borde: se busca suelo en toda la zona.
local function inside(folder, field)
	local f = field.entry == "E" and 1 or -1
	local model = Instance.new("Model")
	model.Name = "Zona" .. field.id
	local islands = field.theme == "islands"
	local rng = Random.new(2026 + field.id)
	local list = {}
	if islands then
		for x = -64, 64, 8 do
			for z = -64, 64, 8 do
				table.insert(list, { x, z })
			end
		end
	else
		for i = -62, 62, 4 do -- franja del borde; el lado de la puerta (+X) se deja despejado
			table.insert(list, { i, -62 })
			table.insert(list, { i, 62 })
			table.insert(list, { -62, i })
		end
	end
	rng:Shuffle(list)
	local used, trees, piles = {}, 0, 0
	for _, p in list do
		if trees >= 4 and piles >= 5 then
			break
		end
		local wantTree = trees < 4
		local at = floorAt(field.center.X + p[1] * f, field.center.Z + p[2], field.center.Y)
		local clear = at ~= nil
		for _, other in used do
			clear = clear and (other - at).Magnitude > (islands and 18 or 24)
		end
		if clear and free(at, wantTree and 7 or 4) then
			table.insert(used, at)
			if wantTree then
				trees += 1
				tree(model, at, 10 + trees * 1.5, 6, 4)
				if trees % 2 == 0 then
					gift(model, C(at + V(3.6, 0, 1)), 1.8, trees == 2 and Config.RED or Config.GREEN, Config.GOLD)
				end
			else
				piles += 1
				if field.theme ~= "volcano" then
					drift(model, at, 4 + piles % 3, piles)
				end
				gift(model, C(at + V(2.8, 0, 2)) * A(0, piles, 0), 1.5, piles % 2 == 0 and Config.RED or Color3.fromRGB(70, 130, 220), Config.GOLD)
			end
		end
	end
	model.Parent = folder
end

-- Camino a las zonas: guirnaldas de farola a farola sobre la avenida y abetos en la superficie.
local function avenue(folder)
	local model = Instance.new("Model")
	model.Name = "Avenida"
	for _, row in { { -900, -1380, -40 }, { -1620, -2030, 40 } } do
		for z = row[1], row[2], -64 do
			garland(model, V(-14, row[3] + 9.6, z), V(14, row[3] + 9.6, z), 1.4)
		end
	end
	for i, p in { { -15, -112 }, { -40, -150 }, { -66, -200 }, { -30, -262 }, { -34, -330 }, { 12, -440 }, { 12, -540 }, { -14, -680 }, { 15, 112 }, { -15, 124 }, { 17, 136 } } do
		local hit = workspace:Raycast(V(p[1], 60, p[2]), V(0, -80, 0), ground)
		if hit and hit.Instance.Name == "Ground" and free(hit.Position, 6) then
			tree(model, hit.Position, 11 + i % 3, 6, 4)
		end
	end
	model.Parent = folder
end

-- Bosque Pedrusco (región 1, BosqueBuilder): abeto grande con regalos en el campamento,
-- muñeco de nieve junto a la aparición, guirnalda y bastones en cada boca de mina y nieve
-- amontonada. Se pone y se quita con el resto del decorado (Modo del script Navidad).
local function bosque(folder)
	local map = workspace:FindFirstChild("Map")
	local root = map and map:FindFirstChild("Bosque")
	local services = game:GetService("ServerScriptService"):FindFirstChild("Server")
	services = services and services:FindFirstChild("Services")
	local builder = services and services:FindFirstChild("BosqueBuilder")
	if not root or not builder then
		return
	end
	local B = require(builder)
	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { root:FindFirstChild("Relieve") or workspace.Terrain }
	local function soil(p)
		local hit = workspace:Raycast(V(p.X, p.Y + 60, p.Z), V(0, -120, 0), terrainOnly)
		return hit and hit.Position or nil
	end
	local model = Instance.new("Model")
	model.Name = "Bosque"
	local at = soil(B.plaza(-40, -14))
	if at and free(at, 12) then
		local big = tree(model, at, 24, 12, 6)
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness = Config.GOLD, 28, 0.8
		lamp.Parent = big:FindFirstChild("Bombilla")
		local colors = { Config.RED, Color3.fromRGB(70, 130, 220), Config.GREEN, WHITE }
		for i, p in { { 5, 5.5 }, { 1.5, 7 }, { -4, 6 }, { 7, 1 } } do
			gift(model, C(at + V(p[1], 0, p[2])) * A(0, math.rad(i * 37), 0), 1.6 + i % 3 * 0.5, colors[i % 4 + 1], i % 4 == 3 and Config.RED or Config.GOLD)
		end
	end
	local man = soil(B.plaza(31, 60)) -- a la derecha del enlosado de bienvenida
	if man then
		snowman(model, CFrame.lookAt(man, V(B.SPAWN.X, man.Y, B.SPAWN.Z)))
	end
	local sign = soil(B.plaza(-32, 64))
	if sign then
		Models.postSign(model, CFrame.lookAt(sign, V(B.SPAWN.X, sign.Y, B.SPAWN.Z)), 13, 4, "¡Feliz Navidad!", Config.RED)
	end
	-- Bocas de mina: guirnalda de poste a poste, bastones a los lados y nieve al pie.
	for _, mouth in root:GetDescendants() do
		if mouth:IsA("BasePart") and mouth.Name == "Boca" then
			local cf = mouth.CFrame * C(0, -7.5, -1.5)
			garland(model, (cf * C(-8.6, 15, -1.4)).Position, (cf * C(8.6, 15, -1.4)).Position, 1.8)
			for _, x in { -11.5, 11.5 } do
				local cane = soil((cf * C(x, 0, -3)).Position)
				if cane then
					candyCane(model, CFrame.lookAt(cane, cane + cf.LookVector))
				end
				local pile = soil((cf * C(x * 1.2, 0, -8)).Position)
				if pile then
					drift(model, pile, 4, x)
				end
			end
		end
	end
	-- Nieve amontonada por el campamento.
	local rng = Random.new(25)
	for _ = 1, 14 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(30, 90)
		local p = soil(B.ORIGIN + V(math.cos(a) * r, 0, math.sin(a) * r))
		local nearSpawn = p and (V(p.X, 0, p.Z) - V(B.SPAWN.X, 0, B.SPAWN.Z)).Magnitude < 34
		if p and not nearSpawn and free(p, 5) then
			drift(model, p, rng:NextNumber(3, 6), a)
		end
	end
	model.Parent = folder
end

function Decorado.build()
	local folder = Instance.new("Folder")
	folder.Name = "DecoradoNavidad"
	folder.Parent = workspace
	ground.FilterDescendantsInstances = { workspace.Map }
	plaza(folder)
	avenue(folder)
	local ok, err = pcall(bosque, folder)
	if not ok then
		warn("[Navidad] decorado del Bosque:", err)
	end
	for _, field in Fields do
		gate(folder, field)
		inside(folder, field)
		task.wait()
	end
	return folder
end

------------------------------------------------------------------ GORROS
-- Gorro de bloques unido a una pieza. at = centro de la base respecto a esa pieza.
function Decorado.hat(model, to, at, width)
	local hat = Instance.new("Model")
	hat.Name = "GorroNavidad"
	local base = to.CFrame * at
	for _, p in {
		{ 1.12, 0.26, 1.12, 0, 0.13, Config.SNOW }, { 0.96, 0.34, 0.96, 0, 0.42, Config.RED }, { 0.68, 0.32, 0.68, 0.06, 0.74, Config.RED },
		{ 0.42, 0.3, 0.42, 0.2, 1.02, Config.RED }, { 0.32, 0.32, 0.32, 0.42, 1.14, WHITE },
	} do
		local part = box(hat, p[1] * width, p[2] * width, p[3] * width, base * C(p[4] * width, p[5] * width, 0), p[6])
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = to, part
		weld.Parent = part
		part.Anchored = false
	end
	hat.Parent = model
	return hat
end

-- El robot lleva el gorro en su pieza ancha más alta (así la antena queda dentro).
function Decorado.robotHat(model)
	local root = model.PrimaryPart
	if not root or model:FindFirstChild("GorroNavidad") then
		return
	end
	local mount = model:FindFirstChild("HatMount") -- los robots de RobotModels dicen dónde va
	if mount then
		Decorado.hat(model, mount, C(), mount:GetAttribute("HatWidth") or 1.5)
		return
	end
	local best, top = root, root.Size.Y / 2
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local offset = root.CFrame:ToObjectSpace(part.CFrame)
			local high = offset.Y + part.Size.Y / 2
			if offset.UpVector.Y > 0.9 and math.min(part.Size.X, part.Size.Z) >= 0.75 and math.abs(offset.X) < 0.5 and high > top then
				best, top = part, high
			end
		end
	end
	local at = root.CFrame:ToObjectSpace(best.CFrame)
	Decorado.hat(model, root, C(at.X, top, at.Z), math.clamp(math.min(best.Size.X, best.Size.Z) * 0.85, 0.8, 2.6))
end

------------------------------------------------------------------ ROCAS
-- Nieve arriba y dos regalos apoyados. Como en las vetas, el desgaste corta estas piezas por altura.
function Decorado.rock(rock)
	local radius, height = rock:GetAttribute("Radius"), rock:GetAttribute("Height")
	local base = C(rock:GetAttribute("SpawnPos"))
	local model = Instance.new("Model")
	model.Name = "RocaNavidad"
	box(model, radius * 0.8, 0.35, radius * 0.8, base * C(0, height - 0.1, 0), Config.SNOW)
	for i = 0, 1 do
		local cf = base * A(0, math.rad(40 + i * 170), 0) * C(0, 0, radius + 0.5)
		gift(model, cf, 1.5 - i * 0.3, i == 0 and Config.RED or Config.GREEN, Config.GOLD)
	end
	model.Parent = rock
	local sign = Instance.new("BillboardGui")
	sign.Name = "SignoNavidad"
	sign.Size = UDim2.fromScale(3, 3)
	sign.StudsOffset = V(0, height - rock.Size.Y / 2 + 4.2, 0)
	sign.MaxDistance = 150
	local mark = Instance.new("TextLabel")
	mark.Size = UDim2.fromScale(1, 1)
	mark.BackgroundTransparency = 1
	mark.TextScaled = true
	mark.Text = "🎁"
	mark.Parent = sign
	sign.Parent = rock
end

function Decorado.clearRock(rock)
	for _, name in { "RocaNavidad", "SignoNavidad" } do
		local child = rock:FindFirstChild(name)
		if child then
			child:Destroy()
		end
	end
end

return Decorado
