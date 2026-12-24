-- Luminarias: tres familias de farol, una por región, hechas con las operaciones de sólidos (Tallado).
--   Superficie  travesaño de roble, jaula de cobre remachada y globo de vidrio ámbar.
--   Subsuelo    dos mitades de geoda violeta alrededor de un prisma cian de tres tramos.
--   Alturas     bobina oscura con aros de cobre y descarga azul.
-- El mapa está guardado en el place con el farol antiguo (MapProps.lantern): al arrancar se busca cada
-- uno por la medida y el color de su vidrio y se cambia por el de su región, en el mismo sitio, con la
-- misma potencia de luz. Si una pieza no se puede tallar, se quedan los antiguos.
-- El balanceo, la descarga, el pulso y qué luces se encienden los lleva el cliente (LanternController).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tallado = require(Shared.Tallado)
local Zonas = require(Shared.Zonas)
local Fields = require(Shared.Config.Fields)

local LuminariaService = {}

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local TAU = math.pi * 2
LuminariaService.HEIGHT = 2.25 -- del pie al gancho: lo mismo que el farol antiguo con su cadena
local RANGE = 16

local GLASS_SIZE, GLASS_COLOR = V(0.9, 1.2, 0.9), RGB(255, 222, 158)
local OLD_SIZES = { V(1.3, 0.3, 1.3), GLASS_SIZE, V(0.2, 1.2, 0.2), V(1.5, 0.35, 1.5), V(0.8, 0.4, 0.8) }

------------------------------------------------------------------ PIEZAS
local function rod(a: Vector3, b: Vector3, r: number): BasePart
	return Tallado.shape("Cylinder", V((b - a).Magnitude, r * 2, r * 2), CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis) * A(0, math.pi / 2, 0))
end

local function disc(y: number, r: number, h: number): BasePart
	return rod(V(0, y - h / 2, 0), V(0, y + h / 2, 0), r)
end

-- Gancho en forma de «?»: vástago y tres cuartos de aro. y = donde arranca; mide 0.55.
local function hook(list: { BasePart }, y: number)
	table.insert(list, disc(y + 0.05, 0.16, 0.12))
	table.insert(list, rod(V(0, y, 0), V(0, y + 0.24, 0), 0.055))
	local last = V(0, y + 0.22, 0)
	for i = 1, 6 do
		local a = -math.pi / 2 + i * TAU * 0.72 / 6
		local at = V(math.cos(a) * 0.15, y + 0.37 + math.sin(a) * 0.15, 0)
		table.insert(list, rod(last, at, 0.05))
		last = at
	end
end

local function dress(part: BasePart, name: string, color: Color3, material: Enum.Material, transparency: number?): BasePart
	part.Name = name
	part.Color = color
	part.Material = material
	part.Transparency = transparency or 0
	part.CastShadow = false
	return part
end

local COPPER, BRASS, OAK, STEEL = RGB(196, 112, 62), RGB(214, 166, 84), RGB(134, 90, 52), RGB(46, 50, 66)
local METAL, NEON = Enum.Material.Metal, Enum.Material.Neon

local BUILD: { [string]: () -> { BasePart } } = {}

function BUILD.Superficie()
	local copper = { disc(0.3, 0.66, 0.14), disc(1.3, 0.66, 0.14) }
	for i = 1, 6 do
		local a = TAU * (i + 0.5) / 6
		local function pt(r, y)
			return V(math.cos(a) * r, y, math.sin(a) * r)
		end
		table.insert(copper, rod(pt(0.58, 0.3), pt(0.74, 0.76), 0.06))
		table.insert(copper, rod(pt(0.74, 0.76), pt(0.58, 1.3), 0.06))
		for _, y in { 0.3, 1.3 } do -- remaches
			table.insert(copper, Tallado.shape("Ball", V(0.17, 0.17, 0.17), C(pt(0.67, y))))
		end
	end
	local iron = {}
	hook(iron, 1.68)
	return {
		dress(Tallado.union(copper), "Jaula", COPPER, METAL),
		dress(Tallado.union({ disc(0.12, 0.6, 0.24), Tallado.shape("Block", V(1.75, 0.26, 0.42), C(0, 1.56, 0)) }), "Roble", OAK, Enum.Material.Wood),
		dress(Tallado.union(iron), "Gancho", BRASS, METAL),
		dress(Tallado.shape("Ball", V(1.02, 1.02, 1.02), C(0, 0.8, 0)), "Vidrio", RGB(255, 176, 64), Enum.Material.Glass, 0.45),
		dress(Tallado.shape("Ball", V(0.62, 0.62, 0.62), C(0, 0.8, 0)), "Luz1", RGB(255, 150, 44), NEON),
	}
end

-- Huevo de caras planas centrado en `at`, de radios `r`.
local function egg(at: Vector3, r: Vector3, turn: number): BasePart
	local planes = {}
	for ring, tilt in { -0.95, -0.3, 0.35, 0.98 } do
		local count = if ring == 1 or ring == 4 then 5 else 7
		for i = 1, count do
			local a = TAU * i / count + ring * 0.6 + turn
			local n = V(math.cos(a) * math.cos(tilt), math.sin(tilt), math.sin(a) * math.cos(tilt))
			table.insert(planes, Tallado.plane(at + n * r * (0.94 + 0.06 * math.sin(i * 2.7 + ring)), n / r))
		end
	end
	return Tallado.carve(r * 2.2, planes, C(at))
end

function BUILD.Subsuelo()
	local centre = V(0, 0.98, 0)
	local parts = {}
	for _, side in { -1, 1 } do
		local shell = egg(centre, V(0.86, 0.92, 0.66), 0)
		local cut = { egg(centre, V(0.66, 0.72, 0.9), 1), Tallado.plane(centre + V(side * 0.24, 0, 0), V(-side, 0, 0)) }
		table.insert(parts, dress(Tallado.subtract(shell, cut), if side < 0 then "GeodaA" else "GeodaB", RGB(70, 40, 112), Enum.Material.Slate))
		-- Forro de amatista: asoma por dentro de cada mitad.
		local lining = egg(centre, V(0.74, 0.8, 0.52), 0.4)
		cut = { egg(centre, V(0.56, 0.62, 0.8), 1), Tallado.plane(centre + V(side * 0.2, 0, 0), V(-side, 0, 0)) }
		table.insert(parts, dress(Tallado.subtract(lining, cut), if side < 0 then "ForroA" else "ForroB", RGB(150, 66, 214), Enum.Material.SmoothPlastic))
	end
	-- Prisma de seis lados y dos puntas, en tres tramos que se encienden en orden.
	local planes = {}
	for i = 1, 6 do
		local a = TAU * i / 6 + 0.22
		local out = V(math.cos(a), 0, math.sin(a))
		table.insert(planes, Tallado.plane(centre + out * 0.29, out))
		for _, s in { -1, 1 } do
			table.insert(planes, Tallado.plane(centre + V(0, s * 0.7, 0), out + V(0, s * 0.62, 0)))
		end
	end
	local prism = Tallado.carve(V(1, 1.6, 1), planes, C(centre))
	for i = 1, 3 do
		local y = 0.98 + (i - 2) * 0.42
		local tall = if i == 2 then 0.42 else 1
		local slab = Tallado.shape("Block", V(3, tall, 3), C(0, if i == 1 then y + 0.21 - tall / 2 elseif i == 3 then y - 0.21 + tall / 2 else y, 0))
		table.insert(parts, dress(Tallado.intersect(prism, slab), "Luz" .. i, RGB(60 + i * 10, 226, 246), NEON))
	end
	prism:Destroy()
	local brass = { disc(1.68, 0.2, 0.14), disc(0.06, 0.17, 0.12), rod(V(0, 0.06, 0), V(0, 0.34, 0), 0.06), rod(V(0, 1.6, 0), V(0, 1.72, 0), 0.06) }
	hook(brass, 1.7)
	table.insert(parts, dress(Tallado.union(brass), "Gancho", BRASS, METAL))
	return parts
end

function BUILD.Alturas()
	local steel = { disc(0.14, 0.6, 0.26), disc(1.62, 0.6, 0.22), rod(V(-0.62, 0.14, 0), V(-0.62, 1.62, 0), 0.08), rod(V(0.62, 0.14, 0), V(0.62, 1.62, 0), 0.08), disc(0.88, 0.3, 1.4) }
	hook(steel, 1.7)
	local copper = {}
	for _, y in { 0.44, 0.88, 1.32 } do
		local ring = disc(y, 0.6, 0.15)
		table.insert(copper, Tallado.subtract(ring, { disc(y, 0.46, 0.4) }))
	end
	local parts = {
		dress(Tallado.union(steel), "Bobina", STEEL, METAL),
		dress(Tallado.union(copper), "Aros", COPPER, METAL),
		dress(disc(0.88, 0.42, 1.24), "Luz1", RGB(40, 150, 255), NEON, 0.35),
	}
	for index, turn in { 0, 1.9 } do -- dos rayos: el cliente los alterna
		local points = { V(-0.07, 0.27, 0), V(0.14, 0.55, 0), V(-0.1, 0.55, 0), V(0.08, 0.85, 0), V(-0.05, 1.07, 0), V(0.18, 1.18, 0), V(-0.05, 1.18, 0), V(0.1, 1.52, 0) }
		local bolt = {}
		for _, half in { 0, math.pi } do
			local place = A(0, turn + half, 0) * C(0, 0, 0.68)
			for i = 2, #points do
				table.insert(bolt, rod(place * points[i - 1], place * points[i], 0.035))
			end
		end
		table.insert(parts, dress(Tallado.union(bolt), if index == 1 then "RayoA" else "RayoB", RGB(176, 240, 255), NEON, if index == 1 then 0 else 1))
	end
	return parts
end

local REGIONS = { "Superficie", "Subsuelo", "Alturas" }
local LIGHT = { Superficie = RGB(255, 206, 130), Subsuelo = RGB(120, 214, 255), Alturas = RGB(130, 190, 255) }

------------------------------------------------------------------ COLOCAR
local templates: { [string]: Model } = {}

local function template(family: string): Model?
	if templates[family] == nil then
		local ok, result = pcall(BUILD[family])
		if ok then
			local model = Instance.new("Model")
			model.Name = "Luminaria"
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- llega entera al cliente
			for _, part in result do
				part.Anchored = true
				part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
				part.Parent = model
			end
			model.WorldPivot = CFrame.identity
			templates[family] = model
		else
			warn("[Luminarias]", family, result)
		end
	end
	return templates[family]
end

-- Región a la que pertenece un punto.
function LuminariaService.familyAt(position: Vector3): string
	local zone = Zonas.at(position)
	if zone then
		return REGIONS[Fields[zone].region]
	end
	return if position.Y < -10 then "Subsuelo" elseif position.Y > 32 then "Alturas" else "Superficie"
end

-- Pone un farol con el pie en `cf`. power = brillo de su luz (nil: solo la parte que brilla).
-- hangs = cuelga de algo y se balancea. Devuelve nil si no se pudo tallar.
function LuminariaService.place(parent: Instance, cf: CFrame, family: string, power: number?, hangs: boolean): Model?
	local source = template(family)
	if not source then
		return nil
	end
	local model = source:Clone()
	model:PivotTo(cf)
	model:SetAttribute("Familia", family)
	model:SetAttribute("Cuelga", hangs)
	if power then
		local lit = model:FindFirstChild("Luz2") or model:FindFirstChild("Luz1")
		local light = Instance.new("PointLight")
		light.Name = "Luz"
		light.Color = LIGHT[family]
		light.Range = RANGE
		light.Brightness = power
		light.Shadows = false
		light.Enabled = false -- cada cliente enciende las que tiene cerca
		light.Parent = lit
	end
	model.Parent = parent
	CollectionService:AddTag(model, "Luminaria")
	return model
end

local function near(a: Vector3, b: Vector3): boolean
	return (a - b).Magnitude < 0.02
end

local function replace(glass: BasePart): boolean
	local parent = glass.Parent :: Instance
	local base = glass.CFrame * C(0, -0.9, 0)
	local light = glass:FindFirstChildOfClass("PointLight")
	-- Las piezas del antiguo: por su medida y por estar dentro de su hueco.
	local old = {}
	for _, item in parent:GetChildren() do
		if item:IsA("BasePart") then
			local at = base:PointToObjectSpace(item.Position)
			if math.abs(at.X) < 0.6 and math.abs(at.Z) < 0.6 and at.Y > 0 and at.Y < 2.1 then
				for _, size in OLD_SIZES do
					if near(item.Size, size) then
						table.insert(old, item)
						break
					end
				end
			end
		end
	end
	-- Apoyado en algo justo debajo (una repisa, un mostrador) no se balancea.
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = old
	local stands = #workspace:GetPartBoundsInBox(base * C(0, -0.1, 0), V(0.6, 0.1, 0.6), params) > 0
	for _, item in parent:GetChildren() do -- adornos que no responden a consultas
		if not stands and item:IsA("BasePart") and not table.find(old, item) then
			local at, half = item.CFrame:PointToObjectSpace(base.Position + V(0, -0.1, 0)), item.Size / 2
			stands = math.abs(at.X) <= half.X and math.abs(at.Y) <= half.Y and math.abs(at.Z) <= half.Z
		end
	end
	local new = LuminariaService.place(parent, base, LuminariaService.familyAt(base.Position), if light then light.Brightness else nil, not stands)
	if not new then
		return false
	end
	for _, item in old do
		item:Destroy()
	end
	return true
end

function LuminariaService.start(map: Instance?)
	local began = os.clock()
	local found = {}
	for _, item in (map or workspace):GetDescendants() do
		if item:IsA("Part") and near(item.Size, GLASS_SIZE) and item.Color == GLASS_COLOR then
			table.insert(found, item)
		end
	end
	local count = 0
	for _, glass in found do
		if replace(glass) then
			count += 1
		end
	end
	print(string.format("[Luminarias] %d de %d faroles cambiados en %.2f s", count, #found, os.clock() - began))
end

return LuminariaService
