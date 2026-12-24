-- Decorado de Navidad del campamento (el hub, el único sitio decorado por ahora): el gran abeto en
-- medio (tronco grande, luces, bolas, guirnaldas, estrella y regalos al pie), guirnaldas y coronas en
-- las tres casas, luces bajo los carteles de las entradas y escarcha
-- en lo alto; y los gorros y regalos de las rocas. Josemi (19-12, 14:12): «un árbol gigante en medio
-- [...] y no metas muchos elementos», así que nada de bastones, muñecos ni regalos sueltos.
-- Solo crea piezas; quien enciende y apaga es el script Navidad (build al encender, Destroy al
-- apagar). Casi todo es de adorno: sin colisión, sin sombra y fuera de los raycasts. Lo que se
-- pisa (el pedestal y el tronco) conserva su colisión.
-- Mientras está puesto, el Roble Abuelo se guarda en ServerStorage y vuelve al quitar el decorado.
-- Nieve (josemi: «quiero nieve, pero no tanto blanco»): el prado sigue verde (SNOW_BY_ZONE, que pone
-- el mapa); aquí solo escarcha encima de vallas, farolas, poste y troncos, puntas del abeto y cumbreras.
-- Bóveda: «World Composition and Set Dressing» (un protagonista por zona, mucho más alto que lo
-- demás; despejado alrededor de caminos, avisos y aparición; grupos impares; todo apoyado),
-- «Lobby and Hub Design» (el decorado de evento va en su carpeta y no mueve puestos ni avisos) y
-- «Voxel Palettes» (rampas de 3 a 5 tonos: la sombra tira a azul y la luz a amarillo).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Navidad)
local Models = require(Shared.Models)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local RAD = math.rad
local WHITE = Color3.new(1, 1, 1)
local FIR = { RGB(34, 96, 64), RGB(48, 120, 72) }
local SNOW_LIGHT = RGB(242, 247, 252)

local Decorado = {}

-- Adorno: sin colisión, sin sombra, fuera de los raycasts.
local function box(parent, x, y, z, cf, color, extra)
	local props = { CastShadow = false, CanQuery = false, CanTouch = false }
	for key, value in extra or {} do
		props[key] = value
	end
	return Models.box(parent, x, y, z, cf, color, props)
end
-- Lo que se pisa y da sombra.
local SOLID = { CanCollide = true, CastShadow = true, CanQuery = true }

local function hash(a, b, c)
	local n = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
	return n - math.floor(n)
end

local function bulb(parent, at, index, size)
	local part = box(parent, size, size, size, C(at), Config.LIGHTS[index % #Config.LIGHTS + 1], { Name = "Bombilla", Material = Enum.Material.Neon })
	part:SetAttribute("Luz", index % #Config.LIGHTS)
	part:AddTag("LuzNavidad") -- el cliente las hace cambiar de color despacio
	return part
end

-- Cable fino con bombillas colgando entre dos puntos.
local function lightString(parent, a, b, sag, step, seed)
	local count = math.max(2, math.round((b - a).Magnitude / (step or 2)))
	local last = a
	for i = 1, count do
		local t = i / count
		local at = a:Lerp(b, t) - V(0, math.sin(t * math.pi) * sag, 0)
		box(parent, 0.12, 0.12, (at - last).Magnitude, CFrame.lookAt((at + last) / 2, at), RGB(34, 48, 40))
		if i < count then
			bulb(parent, at - V(0, 0.3, 0), i + (seed or 0), 0.55)
		end
		last = at
	end
end

-- Guirnalda de abeto con luces que cuelga entre dos puntos.
local function garland(parent, a, b, sag, opts)
	opts = opts or {}
	local thick = opts.thick or 0.55
	local count = math.max(3, math.round((b - a).Magnitude / (opts.step or 2.4)))
	local last = a
	for i = 1, count do
		local t = i / count
		local at = a:Lerp(b, t) - V(0, math.sin(t * math.pi) * sag, 0)
		box(parent, thick, thick, (at - last).Magnitude + thick * 0.6, CFrame.lookAt((at + last) / 2, at), FIR[i % 2 + 1])
		if i < count and opts.lights ~= false then
			bulb(parent, at - V(0, thick / 2 + 0.2, 0), i + (opts.seed or 0), opts.bulb or 0.5)
		end
		last = at
	end
end

-- Lazo de cubos que mira a -Z de cf.
local function bow(parent, cf, s, color)
	color = color or Config.RED
	box(parent, 0.5 * s, 0.5 * s, 0.4 * s, cf, Models.dark(color, 0.12))
	for _, side in { -1, 1 } do
		box(parent, 0.75 * s, 0.55 * s, 0.3 * s, cf * C(side * 0.55 * s, 0.12 * s, 0.05 * s) * A(0, 0, RAD(side * 18)), color)
		box(parent, 0.28 * s, 0.8 * s, 0.25 * s, cf * C(side * 0.22 * s, -0.55 * s, 0.02 * s) * A(0, 0, RAD(side * 14)), color)
	end
end

-- Corona de abeto con bayas y lazo. cf: centro, mirando a -Z.
local function wreath(parent, cf, r)
	local n = 8
	local side = 2 * r * math.tan(math.pi / n) + 0.35
	for k = 0, n - 1 do
		box(parent, side, 0.75, 0.6, cf * A(0, 0, k * 2 * math.pi / n) * C(0, r, 0), FIR[k % 2 + 1])
	end
	for k = 0, 2 do
		local a = RAD(205 + k * 22)
		box(parent, 0.42, 0.42, 0.42, cf * C(math.cos(a) * r, math.sin(a) * r, -0.38), Config.RED)
	end
	bow(parent, cf * C(0, -r, -0.4), math.max(0.9, r * 0.75))
end

-- Regalo: caja, dos cintas y lazo. cf en el suelo.
local function gift(parent, cf, w, h, d, color, ribbon, solid)
	box(parent, w, h, d, cf * C(0, h / 2, 0), color, solid and SOLID or nil)
	box(parent, w + 0.08, h + 0.06, math.min(0.42, d * 0.22), cf * C(0, h / 2 + 0.01, 0), ribbon)
	box(parent, math.min(0.42, w * 0.22), h + 0.06, d + 0.08, cf * C(0, h / 2 + 0.01, 0), ribbon)
	local top = cf * C(0, h + 0.18, 0)
	box(parent, 0.5, 0.36, 0.5, top, ribbon)
	for _, s in { -1, 1 } do
		box(parent, 0.72, 0.4, 0.3, top * C(s * 0.48, 0.1, 0) * A(0, 0, RAD(s * 20)), ribbon)
	end
end

local Fiesta = require(Shared.EstrellaInvierno)
local granAbeto = Fiesta.tree

------------------------------------------------------------------ PUNTOS DE VENTA Y TIENDAS
-- Casas de MapProps (house): medidas y dónde está el mostrador respecto al centro de la base.
local HOUSES = {
	Taladros = { w = 26, d = 18, h = 12, counter = 5 },
	Robots = { w = 26, d = 18, h = 12, counter = 5 },
	Vender = { w = 22, d = 14, h = 11, counter = 3.4, highSign = true, pad = true },
}

local function house(folder, shop, counter, spec)
	local model = Instance.new("Model")
	model.Name = "Navidad_" .. shop.Name
	local cf = counter.CFrame * C(0, -2.7, spec.counter)
	local w, d, h = spec.w, spec.d, spec.h
	local base = h + 1.2
	local W, D = w + 3.84, d + 4.8
	-- Guirnalda de abeto con luces bajo el alero de delante (a los lados del cartel si cuelga ahí).
	local z, y = -(D / 2 - 0.1), base - 0.45
	local edge = W / 2 - 1.2
	if spec.highSign then
		local gap = w * 0.23 + 1.2
		for _, s in { -1, 1 } do
			garland(model, (cf * C(s * edge, y, z)).Position, (cf * C(s * gap, y, z)).Position, 1, { seed = s })
		end
	else
		local third = edge * 2 / 3
		for k = 0, 2 do
			local a, b = -edge + third * k, -edge + third * (k + 1)
			garland(model, (cf * C(a, y, z)).Position, (cf * C(b, y, z)).Position, 1.1, { seed = k * 3 })
			if k > 0 then
				bow(model, cf * C(a, y - 0.2, z - 0.45), 1.1)
			end
		end
	end
	-- Coronas en los dos postes de delante.
	for _, s in { -1, 1 } do
		wreath(model, cf * C(s * (w / 2 - 0.7), 0.8 + h * 0.55, -(d / 2 + 0.42)), 1.25)
	end
	-- Un poco de nieve en la cumbrera.
	local layers = math.max(3, math.round(D / 2 / 2.4))
	local top = base + layers * 1.5
	box(model, W - 1.4, 0.3, 1.1, cf * C(0, top + 1.1, 0), SNOW_LIGHT)
	if spec.pad then
		-- Báscula de Don Bellota: luces por el borde (se ve dónde pisar para vender).
		local pad = cf * C(0, 0, -16)
		local seed = 0
		for _, s in { -1, 1 } do
			for k = 0, 4 do
				seed += 1
				bulb(model, (pad * C(-4 + k * 2, 1.4, s * 2.8)).Position, seed, 0.5)
			end
			for k = 0, 1 do
				seed += 1
				bulb(model, (pad * C(s * 4.9, 1.4, -1 + k * 2)).Position, seed, 0.5)
			end
		end
	end
	model.Parent = folder
end

-- Luces bajo el cartel de cada entrada a una zona (MapProps.entrada) y bajo el toldo del puesto de la
-- Mochila (MapProps.drillShop): una tira por pieza, de punta a punta, un poco por delante.
local function lightsUnder(folder, part, sag)
	local model = Instance.new("Model")
	model.Name = "Navidad_" .. part.Name
	local cf, size = part.CFrame, part.Size
	local y, z = -size.Y / 2 - 0.35, -size.Z / 2 - 0.3
	lightString(model, (cf * C(-size.X / 2 + 0.4, y, z)).Position, (cf * C(size.X / 2 - 0.4, y, z)).Position, sag, 1.9, math.floor(cf.X) % 7)
	model.Parent = folder
end

-- Solo el campamento (el hub): sus tres casas, las entradas y el puesto de la Mochila.
-- Los demás mapas, sin decorar por ahora (josemi, 19-12).
local LIT = { CartelEntrada = 0.5, ToldoMochila = 0.35 }
local function shops(folder)
	local map = workspace:FindFirstChild("Map")
	local root = map and (map:FindFirstChild("Plaza") or map:FindFirstChild("Bosque")) -- Plaza: modo parcelas
	local camp = root and (root:FindFirstChild("Campamento") or root)
	if not camp then
		return
	end
	for _, part in camp:GetDescendants() do
		if part:IsA("BasePart") then
			local key = part:GetAttribute("Shop")
			local shop = part.Parent
			local ok, err = true, nil
			if key and shop then
				local spec = HOUSES[shop.Name]
				if spec and part.Name == "Counter" then
					ok, err = pcall(house, folder, shop, part, spec)
				end
			elseif LIT[part.Name] then
				ok, err = pcall(lightsUnder, folder, part, LIT[part.Name])
			end
			if not ok then
				warn("[Navidad] decorado de", part:GetFullName(), err)
			end
		end
	end
end

------------------------------------------------------------------ CAMPAMENTO DEL BOSQUE

-- Escarcha encima de las cosas del campamento (vallas, farolas, poste, troncos): una tira fina de nieve
-- en cada cara de arriba que queda al aire. El suelo sigue verde: la nieve se ve en lo alto, no en el
-- prado. Se calcula con las piezas reales, así que si el mapa mueve algo, la nieve va detrás.
local FROSTED = { Valla = true, Farola = true, Poste = true, Tronco = true }
local function frost(parent, camp)
	local made = 0
	for _, prop in camp:GetChildren() do
		if FROSTED[prop.Name] and prop:IsA("Model") then
			local parts = {}
			for _, d in prop:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 0.3 then
					local cf, size = d.CFrame, d.Size
					local hx = math.abs(cf.RightVector.X) * size.X / 2 + math.abs(cf.UpVector.X) * size.Y / 2 + math.abs(cf.LookVector.X) * size.Z / 2
					local hy = math.abs(cf.RightVector.Y) * size.X / 2 + math.abs(cf.UpVector.Y) * size.Y / 2 + math.abs(cf.LookVector.Y) * size.Z / 2
					local hz = math.abs(cf.RightVector.Z) * size.X / 2 + math.abs(cf.UpVector.Z) * size.Y / 2 + math.abs(cf.LookVector.Z) * size.Z / 2
					local p = cf.Position
					table.insert(parts, { part = d, x0 = p.X - hx, x1 = p.X + hx, y0 = p.Y - hy, y1 = p.Y + hy, z0 = p.Z - hz, z1 = p.Z + hz })
				end
			end
			-- ¿Hay algo encima de este punto de la cara de arriba (o la tapa por dentro)?
			local function covered(me, at, top)
				for _, o in parts do
					if o ~= me and at.X > o.x0 and at.X < o.x1 and at.Z > o.z0 and at.Z < o.z1 and o.y1 > top + 0.02 and o.y0 < top + 8 then
						return true
					end
				end
				return false
			end
			for _, info in parts do
				local d = info.part
				local cf, size = d.CFrame, d.Size
				if cf.UpVector.Y > 0.98 and d.Material ~= Enum.Material.Neon and d.CastShadow and size.X >= 0.4
					and size.Z >= 0.4 and math.min(size.X, size.Z) <= 3.5 then
					local top = info.y1
					local alongX = size.X >= size.Z
					local length = if alongX then size.X else size.Z
					local width = if alongX then size.Z else size.X
					local n = math.max(1, math.floor(length))
					local seg = length / n
					local run = nil
					for k = 1, n + 1 do
						local open = false
						if k <= n then
							local off = -length / 2 + (k - 0.5) * seg
							local at = (cf * (if alongX then C(off, size.Y / 2, 0) else C(0, size.Y / 2, off))).Position
							open = not covered(info, at, top)
						end
						if open and not run then
							run = k
						elseif not open and run then
							local a, b = -length / 2 + (run - 1) * seg, -length / 2 + (k - 1) * seg
							local mid, len = (a + b) / 2, b - a - 0.08
							local sx, sz = if alongX then len else width - 0.08, if alongX then width - 0.08 else len
							local place = cf * (if alongX then C(mid, size.Y / 2 + 0.11, 0) else C(0, size.Y / 2 + 0.11, mid))
							box(parent, sx, 0.22, sz, place, SNOW_LIGHT)
							made += 1
							run = nil
						end
					end
				end
			end
		end
	end
	return made
end

local function stash(folder, camp, center, radius)
	local store = ServerStorage:FindFirstChild("NavidadGuardado")
	if not store then
		store = Instance.new("Folder")
		store.Name = "NavidadGuardado"
		store.Parent = ServerStorage
	end
	local moved = {}
	for _, child in camp:GetChildren() do
		if child:IsA("Model") and not child:FindFirstChildWhichIsA("ProximityPrompt", true) then
			local cf = child:GetBoundingBox()
			local flat = V(cf.X - center.X, 0, cf.Z - center.Z).Magnitude
			if child.Name == "RobleAbuelo" or (camp.Name ~= "Plaza" and flat < radius and child.Name ~= "Caminos") then
				table.insert(moved, child)
				child.Parent = store
			end
		end
	end
	folder.Destroying:Connect(function()
		for _, child in moved do
			if child.Parent == store and camp.Parent then
				child.Parent = camp
			end
		end
	end)
	return #moved
end

local function bosque(folder)
	local map = workspace:FindFirstChild("Map")
	local root = map and (map:FindFirstChild("Plaza") or map:FindFirstChild("Bosque")) -- Plaza: modo parcelas
	local services = game:GetService("ServerScriptService"):FindFirstChild("Server")
	services = services and services:FindFirstChild("Services")
	local builder = services and services:FindFirstChild("BosqueBuilder")
	if not root or not builder then
		return
	end
	local B = require(builder)
	local camp = root:FindFirstChild("Campamento") or root
	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { root:FindFirstChild("Relieve") or map:FindFirstChild("Superficie") or workspace.Terrain }
	local function soil(p)
		local hit = workspace:Raycast(V(p.X, p.Y + 60, p.Z), V(0, -120, 0), terrainOnly)
		return hit and hit.Position or nil
	end
	local function at(x, z)
		local p = B.plaza(x, z)
		return soil(p) or p
	end
	local model = Instance.new("Model")
	model.Name = "Bosque"
	local function try(what, fn)
		local ok, err = pcall(fn)
		if not ok then
			warn("[Navidad] decorado del Bosque (" .. what .. "):", err)
		end
	end
	-- El gran abeto, en el sitio del Roble Abuelo (el centro de la plaza). El roble se guarda solo si
	-- el abeto sale bien.
	local center = at(0, 0)
	local tree = Instance.new("Model")
	local grown, err = pcall(granAbeto, tree, center)
	if grown and tree:FindFirstChild("GranAbeto") then
		if camp then
			stash(folder, camp, center, 21.5)
		end
		tree.GranAbeto.Parent = model
		if camp.Name=="Plaza" then
			try("guirnaldas de la plaza",function() Fiesta.street(model, center) end)
		end
	else
		warn("[Navidad] gran abeto:", err)
	end
	tree:Destroy()
	-- Las luces se quedan en la plaza, fuera de la zona de paso.
	-- Escarcha encima de vallas, farolas, el poste de flechas y los troncos.
	if camp then
		try("escarcha", function()
			frost(model, camp)
		end)
	end
	model.Parent = folder
end

function Decorado.build()
	local folder = Instance.new("Folder")
	folder.Name = "DecoradoNavidad"
	folder.Parent = workspace
	local ok, err = pcall(bosque, folder)
	if not ok then
		warn("[Navidad] decorado del Bosque:", err)
	end
	ok, err = pcall(shops, folder)
	if not ok then
		warn("[Navidad] decorado de las tiendas:", err)
	end
	return folder
end

------------------------------------------------------------------ GORROS
-- Gorro de bloques unido a una pieza. at = centro de la base respecto a esa pieza.
local Talla=require(game.ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Talla"))
function Decorado.hat(model, to, at, width)
	local hat = Instance.new("Model")
	hat.Name = "GorroNavidad"
	local base = to.CFrame * at
	for _,p in {
		{"Suave",1.10,.223,1.10,0,.073,Config.SNOW,0},{"Domo",1.016,.512,.983,.042,.326,Config.RED,-9},
		{"Cono",.525,.57,.53,.213,.594,Config.RED,-36},{"Domo",.295,.301,.296,.467,.777,WHITE,0},
	} do
		local part=Talla.shape(hat,"Gorro",p[1],Vector3.new(p[2],p[3],p[4])*width,base*C(p[5]*width,p[6]*width,0)*CFrame.Angles(0,0,math.rad(p[8])),p[7])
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
		local width=mount:GetAttribute("HatWidth") or 1.5
		if model:GetAttribute("Diseno") then
			-- El gorrito se apoya en una esquina del casco. Se ven las antenas,
			-- la gema central, la luz de mina y el nombre de cada modelo.
			local head=model:FindFirstChild("Head")
			local seat=head or mount
			local roof=0
			for _,p in model:GetChildren() do
				if p:IsA("BasePart") and p.Transparency<.5 and p.Size.X>=width*.67 and p.Size.Z>=width*.39 then
					local cf=seat.CFrame:ToObjectSpace(p.CFrame)
					roof=math.max(roof,cf.Y+.47*p.Size.Y)
				end
			end
			Decorado.hat(model,seat,C(-.224*width,roof-.045,.092*width)*CFrame.Angles(-.11,0,.165),width*.476)
			return
		end
		Decorado.hat(model, mount, C(), width)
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
-- Encima, el icono del regalo (lo pinta el cliente: etiqueta IconoDibujado, atributo Icono).
function Decorado.rock(rock)
	local radius, height = rock:GetAttribute("Radius"), rock:GetAttribute("Height")
	local base = C(rock:GetAttribute("SpawnPos"))
	local model = Instance.new("Model")
	model.Name = "RocaNavidad"
	box(model, radius * 0.8, 0.35, radius * 0.8, base * C(0, height - 0.1, 0), Config.SNOW)
	for i = 0, 1 do
		local cf = base * A(0, RAD(40 + i * 170), 0) * C(0, 0, radius + 0.5)
		local s = 1.5 - i * 0.3
		gift(model, cf, s, s * 0.8, s, i == 0 and Config.RED or Config.GREEN, Config.GOLD)
	end
	model.Parent = rock
	local sign = Instance.new("BillboardGui")
	sign.Name = "SignoNavidad"
	sign.Size = UDim2.fromScale(3, 3)
	sign.StudsOffset = V(0, height - rock.Size.Y / 2 + 4.2, 0)
	sign.MaxDistance = 150
	sign:SetAttribute("Icono", "gift")
	sign:AddTag("IconoDibujado")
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
