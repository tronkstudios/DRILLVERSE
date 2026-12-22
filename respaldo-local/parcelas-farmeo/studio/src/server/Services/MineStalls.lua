-- Puestos de venta junto a las minas: dos por zona, uno a cada lado del campo, y uno por cada
-- mina privada. Usan la misma venta de siempre: el mostrador lleva Shop = "Sell" y su
-- ProximityPrompt, MapService.link lo encuentra al arrancar y GameService paga en el servidor.
-- Se construyen en modo edición y se guardan con el mapa:
--   print(require(game.ServerScriptService.Server.Services.MineStalls).build(workspace.Map))
-- Para quitarlos: MineStalls.clear(workspace.Map). Volver a llamar a build los rehace.
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)

local box = Models.box
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB

local MineStalls = {}
MineStalls.NAME = "PuestoMina"

local SIZE = V(13, 9, 7)       -- hueco que necesita un puesto
local CLEAR = { 2, 0.4 }       -- aire alrededor; si con 2 studs no cabe, se prueba más justo
local SIDE = 59                -- distancia del centro del campo al puesto (el campo mide 70)
local PROMPT_DISTANCE = 16

local GREEN, CREAM, GOLD = RGB(44, 186, 84), RGB(250, 246, 232), RGB(255, 206, 50)
local WOOD, DARK = RGB(150, 104, 62), RGB(96, 66, 42)

------------------------------------------------------------------ PUESTO
-- Pequeño y fácil de reconocer: toldo verde y blanco, cartel VENDER y una moneda encima.
-- cf está en el suelo y mira (-Z) hacia el cliente.
local function stall(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = MineStalls.NAME
	m.Parent = parent
	local solid, soft = { CanCollide = true }, { CastShadow = false }
	local counter = box(m, 10, 3, 2.4, cf * C(0, 1.5, -1), WOOD, { Name = "Counter", CanCollide = true })
	box(m, 10.8, 0.5, 3.2, cf * C(0, 3.2, -1), CREAM, solid)
	box(m, 10.4, 0.6, 2.8, cf * C(0, 0.3, -1), DARK, soft)
	for _, x in { -5, 5 } do
		box(m, 0.8, 8, 0.8, cf * C(x, 4, 2), DARK, solid)
		box(m, 0.8, 7, 0.8, cf * C(x, 3.5, -2), DARK, solid)
	end
	for i = 0, 5 do -- toldo a rayas, inclinado hacia delante
		local x, color = -5 + i * 2, if i % 2 == 0 then GREEN else CREAM
		box(m, 2, 0.4, 6.4, cf * C(x, 7.9, -0.4) * A(math.rad(-11), 0, 0), color, soft)
		box(m, 2, 1.1, 0.35, cf * C(x, 6.75, -3.65), color, soft)
	end
	local sign = box(m, 8, 2, 0.5, cf * C(0, 5.2, -2.4), GREEN, { Name = "Sign", CastShadow = false })
	Models.writeOn(sign, "VENDER", CREAM)
	box(m, 8.5, 0.35, 0.8, cf * C(0, 6.3, -2.4), GOLD, soft)
	box(m, 8.5, 0.35, 0.8, cf * C(0, 4.1, -2.4), GOLD, soft)
	-- Moneda de pie sobre el toldo: se ve de lejos.
	local coin = Instance.new("Part")
	coin.Shape = Enum.PartType.Cylinder
	coin.Anchored, coin.CanCollide, coin.CastShadow = true, false, false
	coin.Material = Enum.Material.SmoothPlastic
	coin.Size = V(0.6, 3, 3)
	coin.Color = GOLD
	coin.CFrame = cf * C(0, 9.7, -0.4) * A(0, math.rad(90), 0)
	coin.Parent = m
	box(m, 0.4, 1.5, 0.75, coin.CFrame * A(0, math.rad(90), 0), RGB(214, 150, 20), soft)
	-- Género: una caja con mineral y una bolsa.
	box(m, 2, 1.4, 1.8, cf * C(-3.2, 4.1, -0.8), DARK, soft)
	box(m, 1.6, 0.8, 1.4, cf * C(-3.2, 4.9, -0.8), GOLD, soft)
	box(m, 1.4, 1.5, 1.2, cf * C(3.2, 4.2, -0.8), RGB(176, 72, 255), soft)

	counter:SetAttribute("Shop", "Sell")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Vender mochila"
	prompt.ObjectText = "Vender"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	m.PrimaryPart = counter
	return m
end

------------------------------------------------------------------ SITIOS LIBRES
-- Altura del suelo en un punto, o nil si ahí no hay suelo (islas).
local function groundAt(x: number, z: number, near: number): number?
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(V(x, near + 3, z), V(0, -8, 0), params)
	return hit and hit.Position.Y or nil
end

-- ¿Cabe un puesto en cf? Suelo llano en las esquinas y nada dentro del hueco.
local function fits(cf: CFrame, clear: number): (boolean, number)
	local y0 = cf.Position.Y
	local low, high = math.huge, -math.huge
	for _, p in { { 0, 0 }, { -6, -3 }, { 6, -3 }, { -6, 3 }, { 6, 3 }, { 0, -6 } } do -- el último: donde se pone el cliente
		local at = (cf * C(p[1], 0, p[2])).Position
		local y = groundAt(at.X, at.Z, y0)
		if not y then
			return false, y0
		end
		low, high = math.min(low, y), math.max(high, y)
	end
	if high - low > 0.35 then
		return false, y0
	end
	local hole = SIZE + V(clear * 2, 0, clear * 2)
	for _, part in Workspace:GetPartBoundsInBox(cf * C(0, high - y0 + 0.5 + SIZE.Y / 2, 0), hole) do
		if part.Transparency < 1 and part.Name ~= "Tile" then
			return false, high
		end
	end
	return true, high
end

-- Primer sitio libre de la lista (ordenada de mejor a peor).
local function place(parent: Instance, candidates: { CFrame }): Model?
	for _, clear in CLEAR do
		for _, cf in candidates do
			local ok, y = fits(cf, clear)
			if ok then
				return stall(parent, cf.Rotation + V(cf.Position.X, y, cf.Position.Z))
			end
		end
	end
	return nil
end

-- side = -1 o 1. Empieza en mitad del lado y se va corriendo; si no cabe, se acerca al centro.
local function fieldSpots(field: any, side: number): { CFrame }
	local list = {}
	for _, depth in { SIDE, SIDE - 4, SIDE - 8, SIDE + 4 } do
		for step = 0, 12 do
			for _, sign in if step == 0 then { 1 } else { 1, -1 } do
				local at = field.center + V(sign * step * 4, 0, side * depth)
				table.insert(list, CFrame.lookAt(at, at - V(0, 0, side)))
			end
		end
	end
	-- Si ese lado está lleno: la pared del fondo o la de la puerta, en la misma mitad del campo.
	for _, wall in { -1, 1 } do
		for _, depth in { SIDE, SIDE - 5, SIDE - 10 } do
			for z = 16, 56, 4 do
				local at = field.center + V(wall * depth, 0, side * z)
				table.insert(list, CFrame.lookAt(at, at - V(wall, 0, 0)))
			end
		end
	end
	-- Y, como último recurso (islas), fuera, junto al camino de la puerta.
	local out = if field.entry == "E" then 1 else -1
	for along = 78, 130, 4 do
		for _, off in { 12, 16, 20, 26 } do
			local at = field.center + V(out * along, 0, side * off)
			table.insert(list, CFrame.lookAt(at, at - V(0, 0, side)))
		end
	end
	return list
end

-- Mina privada: fuera, al lado del camino de la entrada (que da a -Z) y de cara a él. Dentro no:
-- en modo edición la parcela está vacía, pero al mejorar la mina se llena de rocas.
local function plotSpots(center: CFrame): { CFrame }
	local list = {}
	for _, x in { 11, 13, 16, 20 } do
		for z = -33, -57, -3 do
			for _, sign in { 1, -1 } do
				table.insert(list, center * C(sign * x, 0, z) * A(0, math.rad(90) * sign, 0)) -- mira hacia x = 0
			end
		end
	end
	for _, x in { 15, 18, 21, 25, 30 } do -- de espaldas a la valla, mirando al camino
		for _, z in { -30, -33, -37, -42 } do
			for _, sign in { 1, -1 } do
				table.insert(list, center * C(sign * x, 0, z))
			end
		end
	end
	return list
end

------------------------------------------------------------------ MONTAJE
function MineStalls.clear(map: Instance): number
	local removed = 0
	for _, item in map:GetDescendants() do
		if item:IsA("Model") and item.Name == MineStalls.NAME then
			item:Destroy()
			removed += 1
		end
	end
	return removed
end

-- Devuelve cuántos ha puesto y la lista de sitios donde no cabían.
function MineStalls.build(map: Instance): (number, { string })
	MineStalls.clear(map)
	local built, missing = 0, {}
	local models, plots = {}, {}
	for _, item in map:GetDescendants() do
		if item:IsA("Model") then
			if item:GetAttribute("Plot") then
				table.insert(plots, item)
			elseif item:GetAttribute("FieldId") then
				models[item:GetAttribute("FieldId")] = item
			end
		end
	end
	for _, field in Fields do
		for _, side in { -1, 1 } do
			if models[field.id] and place(models[field.id], fieldSpots(field, side)) then
				built += 1
			else
				table.insert(missing, field.name .. (if side < 0 then " (norte)" else " (sur)"))
			end
		end
	end
	for _, plot in plots do
		if place(plot, plotSpots(plot:GetAttribute("Center"))) then
			built += 1
		else
			table.insert(missing, "Mina privada " .. plot:GetAttribute("Plot"))
		end
	end
	return built, missing
end

-- Los dos puestos de una sola parcela (modo parcelas: ParcelasHorno). Quita los que tuviera.
function MineStalls.buildField(model: Instance, field: any): number
	MineStalls.clear(model)
	local built = 0
	for _, side in { -1, 1 } do
		if place(model, fieldSpots(field, side)) then
			built += 1
		end
	end
	return built
end

MineStalls.stall = stall
MineStalls.groundAt = groundAt
return MineStalls
