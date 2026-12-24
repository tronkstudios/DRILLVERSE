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
local Props = require(script.Parent.MapProps)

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
-- Fácil de reconocer (toldo verde y blanco, cartel VENDER y una moneda encima) y con el detalle
-- del resto del mapa (20-12, encargo de Josemi): tarima de tablas, mostrador con cajones y
-- encimera, postes con basa y capitel, toldo en tres escalones con flecos, cartel con marco y
-- remaches, báscula, cajas con mineral y un farol. Cabe en el mismo hueco que el de antes (SIZE).
-- cf está en el suelo y mira (-Z) hacia el cliente.
local function stall(parent: Instance, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = MineStalls.NAME
	m.Parent = parent
	local solid, soft = { CanCollide = true }, { CastShadow = false }
	local light, dark = Models.light, Models.dark
	local woods = Props.WOOD
	-- Tarima de tablas con travesaños.
	box(m, 12, 0.3, 6.4, cf * C(0, 0.15, 0.2), dark(WOOD, 0.35), solid)
	for i = 0, 5 do
		box(m, 1.9, 0.25, 6.2, cf * C(-5 + i * 2, 0.38, 0.2), woods[i % 3 + 1], soft)
	end
	-- Mostrador con cajones (Props.counter): lleva Name = "Counter".
	local counter = Props.counter(m, cf * C(0, 0.3, -1.3), 9.4)
	-- Postes con basa y capitel; los de atrás, más altos (el toldo cae hacia delante).
	for _, x in { -5.4, 5.4 } do
		Props.post(m, cf * C(x, 0.3, -2.7), 6.6, 0.7)
		Props.post(m, cf * C(x, 0.3, 2.6), 8, 0.7)
		box(m, 0.4, 0.4, 5.4, cf * C(x, 6.9, -0.05) * A(math.rad(-15), 0, 0), Props.BEAM, soft) -- larguero
	end
	-- Trasera de tablas con un estante de frascos de mineral.
	Props.slats(m, cf * C(0, 0.3, 2.7), 10, 5.4, 0.4, 7)
	box(m, 9.4, 0.3, 1, cf * C(0, 3.9, 2.1), light(woods[3], 0.1), soft)
	for i, ore in { RGB(255, 206, 50), RGB(176, 72, 255), RGB(60, 150, 255) } do
		local jar = cf * C(-2.4 + (i - 1) * 2.4, 4.6, 2.1)
		box(m, 1, 1.1, 0.8, jar, RGB(200, 236, 250), { CastShadow = false, Material = Enum.Material.Glass, Transparency = 0.35 })
		box(m, 0.7, 0.6, 0.5, jar * C(0, -0.2, 0), ore, soft)
		box(m, 0.8, 0.2, 0.6, jar * C(0, 0.62, 0), Props.BEAM, soft)
	end
	-- Toldo a rayas en tres escalones, con ribete y flecos alternos.
	for i = 0, 5 do
		local x, color = -5 + i * 2, if i % 2 == 0 then GREEN else CREAM
		for k = 0, 2 do
			box(m, 2, 0.35, 2.3, cf * C(x, 8.5 - k * 0.6, 1.9 - k * 2.1), if k == 1 then light(color, 0.06) else color, soft)
		end
		box(m, 2, if i % 2 == 0 then 0.8 else 0.55, 0.3, cf * C(x, if i % 2 == 0 then 7 else 7.12, -3.4), color, soft)
		box(m, 0.9, 0.3, 0.32, cf * C(x, if i % 2 == 0 then 6.45 else 6.7, -3.4), dark(color, 0.12), soft)
	end
	box(m, 12.4, 0.35, 0.5, cf * C(0, 7.4, -3.35), GOLD, soft)
	box(m, 12.4, 0.5, 0.5, cf * C(0, 8.95, 2.6), dark(GREEN, 0.3), soft)
	-- Cartel con marco, remaches y franjas doradas, colgado bajo el toldo.
	local sign = box(m, 7.4, 1.9, 0.45, cf * C(0, 5.15, -2.95), GREEN, { Name = "Sign", CastShadow = false })
	Models.writeOn(sign, "VENDER", CREAM)
	box(m, 8, 2.5, 0.3, cf * C(0, 5.15, -2.75), DARK, soft)
	box(m, 7.8, 0.3, 0.55, cf * C(0, 6.2, -2.95), GOLD, soft)
	box(m, 7.8, 0.3, 0.55, cf * C(0, 4.1, -2.95), GOLD, soft)
	for _, x in { -3.6, 3.6 } do
		for _, y in { 4.4, 5.9 } do
			box(m, 0.3, 0.3, 0.6, cf * C(x, y, -3), RGB(255, 236, 150), soft)
		end
		box(m, 0.15, 0.9, 0.15, cf * C(x * 0.8, 6.65, -2.95), Props.IRON, soft) -- cadenita
	end
	-- Moneda de pie sobre el toldo, con canto y relieve: se ve de lejos.
	local function disc(size, depth, color, at)
		local coin = Instance.new("Part")
		coin.Shape = Enum.PartType.Cylinder
		coin.Anchored, coin.CanCollide, coin.CastShadow = true, false, false
		coin.Material = Enum.Material.SmoothPlastic
		coin.Size = V(depth, size, size)
		coin.Color = color
		coin.CFrame = at
		coin.Parent = m
		return coin
	end
	local face = cf * C(0, 10.4, 0.6) * A(0, math.rad(90), 0)
	disc(3.2, 0.55, RGB(214, 150, 20), face)
	disc(2.6, 0.7, GOLD, face)
	box(m, 0.8, 1.4, 0.4, face * A(0, math.rad(90), 0) * C(0, 0, -0.35), RGB(255, 236, 150), soft)
	box(m, 0.8, 1.4, 0.4, face * A(0, math.rad(90), 0) * C(0, 0, 0.35), RGB(255, 236, 150), soft)
	box(m, 0.5, 1, 0.5, cf * C(0, 9, 0.6), DARK, soft) -- soporte
	-- Báscula de platillos en el mostrador y saquito de monedas.
	local scale = cf * C(-2.6, 4.25, -1.3)
	box(m, 1.6, 0.3, 1, scale, Props.BEAM, soft)
	box(m, 0.25, 1.8, 0.25, scale * C(0, 1, 0), RGB(184, 146, 80), soft)
	box(m, 3, 0.2, 0.25, scale * C(0, 1.9, 0), light(RGB(184, 146, 80), 0.15), soft)
	for _, x in { -1.3, 1.3 } do
		box(m, 0.08, 0.8, 0.08, scale * C(x, 1.45, 0), Props.IRON, soft)
		box(m, 1, 0.15, 1, scale * C(x, 1.05, 0), RGB(184, 146, 80), soft)
	end
	box(m, 0.6, 0.6, 0.6, scale * C(1.3, 1.4, 0) * A(0, 0.6, 0), RGB(176, 72, 255), soft)
	local bag = cf * C(2.6, 4.25, -1.4)
	box(m, 1.4, 1.1, 1.2, bag * C(0, 0.55, 0), RGB(188, 164, 122), soft)
	box(m, 0.8, 0.4, 0.7, bag * C(0, 1.3, 0), dark(RGB(188, 164, 122), 0.2), soft)
	box(m, 0.5, 0.5, 0.2, bag * C(0, 0.6, -0.62), GOLD, soft)
	-- Al lado: caja con oro y un farol colgado del poste.
	Props.crate(m, cf * C(-4.3, 0.3, 1.1), 2.2, GOLD)
	box(m, 0.2, 1, 0.2, cf * C(5.4, 5.7, -3.15), Props.IRON, soft)
	Props.lantern(m, cf * C(5.4, 3.6, -3.15), 0.4)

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
