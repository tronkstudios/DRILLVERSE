-- Patio de inicio: el primer bucle entero se ve desde la aparición y se hace en unos 100 studs.
--   de frente   la cantera de bienvenida (la primera roca, en el eje del camino; Bujía al lado)
--   a la derecha el puesto VENDER verde, con el aro verde en el suelo («pisa aquí»)
--   al fondo    el TALLER naranja de taladros, delante de la torre de la plaza (el hito)
-- Elegido tras medir en Play dos distribuciones (tests/studio/medir_recorrido.luau): la plaza
-- compacta con ramales gana al circuito corto (103 frente a 152 studs, 0 giros, los cuatro
-- destinos a la vista desde la aparición). Bóveda: «Level Design Principles - Flow Sightlines and
-- Landmarks» (destino visible desde la aparición, luz y forma antes que texto) y «Tutorial Step
-- Design Patterns - Teach by Doing» (un destino a la vez; lo cumple el servidor).
--
-- Mismos símbolos en todo el mapa: delante de CADA mostrador de venta hay un aro verde con una
-- moneda a la altura de un niño, y delante de cada taller de taladros uno naranja con un taladro.
-- Las rocas de la cantera cuentan como zona 1 para misiones y encargos y vuelven a salir en su sitio.
--
-- Todo se monta al arrancar el servidor (no hay que volver a hornear el mapa). Se quita con
-- StarterQuarry.ENABLED = false (vuelve la plaza de antes) o StarterQuarry.YARD = false (solo
-- la cantera, en el eje, sin patio ni aros).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local MapService = require(script.Parent.MapService)

local V, C, A, RGB = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local box = Models.box

local StarterQuarry = {}

StarterQuarry.ENABLED = true
StarterQuarry.YARD = true
StarterQuarry.FIELD = 1
StarterQuarry.RESPAWN = 3 -- segundos
StarterQuarry.FLOOR = 2 -- suelo de la plaza
-- La primera es la del eje: la aparición (0, 62) mira al norte y la tiene 16 studs delante.
-- Las demás, en semicírculo, con Bujía (-13, 46) a un lado sin taparlas.
StarterQuarry.SPOTS = { V(0, 2, 46), V(-7, 2, 41), V(-17, 2, 47), V(-2, 2, 36), V(-13, 2, 36), V(-19, 2, 41) }
-- Qué sale: sobre todo piedra y arcilla, a veces carbón y, muy de vez en cuando, cobre (sorpresa).
-- La roca del eje es siempre piedra: la más fácil (primera roca en pocos segundos).
StarterQuarry.POOL = { Piedra = 55, Arcilla = 27, ["Carbón"] = 12, Cobre = 6 }
StarterQuarry.FIRST = "Piedra"

-- Sitios del patio (suelo, mirando hacia donde se pone el jugador).
StarterQuarry.SELL = CFrame.lookAt(V(19, 2, 36), V(9, 2, 45)) -- a la derecha de la cantera
StarterQuarry.SHOP = CFrame.lookAt(V(0, 2, 21), V(0, 2, 40)) -- al fondo, de cara a la aparición
-- Lo que molestaba a la vista desde la aparición (medido en Play): las cápsulas competían con
-- VENDER y Chispa tapaba el puesto. Se apartan, sin quitarlas: los veteranos las siguen teniendo.
StarterQuarry.MOVE = {
	Gacha_1 = CFrame.new(72, 5, 40) * A(0, math.rad(-90), 0),
	Gacha_2 = CFrame.new(72, 5, 50) * A(0, math.rad(-90), 0),
	Gacha_3 = CFrame.new(72, 5, 60) * A(0, math.rad(-90), 0),
}
-- Bujía, a la izquierda de la primera roca y mirando a la aparición: no tapa la roca ni el VENDER,
-- y su nombre no se pisa con las etiquetas de las rocas (antes estaba dentro del corro de rocas).
StarterQuarry.NPC_MOVE = {
	Chispa = CFrame.lookAt(V(32, 2, 58), V(10, 2, 52)),
	Bujia = CFrame.lookAt(V(-5, 2, 47), V(0, 2, 62)),
}
-- Hojarasca suelta (matas, arbustos, sacos) dentro del patio: ruido visual y tropiezos.
StarterQuarry.CLEAR_NAMES = { Mata = true, Arbusto = true, Saco = true }
StarterQuarry.CLEAR_BOX = { min = V(-28, -5, 14), max = V(32, 20, 58) }

local GREEN, GREEN_DARK, CREAM, GOLD = RGB(44, 186, 84), RGB(26, 120, 54), RGB(250, 246, 232), RGB(255, 206, 50)
local ORANGE, ORANGE_DARK = RGB(255, 140, 40), RGB(196, 90, 20)
local WOOD, DARK = RGB(150, 104, 62), RGB(96, 66, 42)
local STEEL = RGB(170, 178, 190)

local folder
local yard
local rng = Random.new()
local GameService -- lo pasa init al arrancar

------------------------------------------------------------------ ROCAS
local function pick(field, index)
	local chosen = if index == 1 then StarterQuarry.FIRST else nil
	if not chosen then
		local total = 0
		for _, weight in StarterQuarry.POOL do
			total += weight
		end
		local roll = rng:NextNumber(0, total)
		for id, weight in StarterQuarry.POOL do
			roll -= weight
			chosen = id
			if roll <= 0 then
				break
			end
		end
	end
	for _, def in field.rocks do
		if def.id == chosen then
			return def
		end
	end
	return field.rocks[1]
end

local function spawnAt(index)
	if not folder or not folder.Parent then
		return
	end
	local field = Fields[StarterQuarry.FIELD]
	local ok, err = pcall(function()
		-- temp: MapService no la repone al romperse; la repone esta cantera en el mismo sitio.
		local rock, place = MapService.spawnRock(field, StarterQuarry.SPOTS[index], folder, { def = pick(field, index), temp = true })
		rock:SetAttribute("Starter", true)
		if index == 1 then
			rock:SetAttribute("PrimeraRoca", true) -- la del eje: la guía la señala la primera
		end
		place()
		rock.Destroying:Connect(function()
			task.delay(StarterQuarry.RESPAWN, spawnAt, index)
		end)
	end)
	if not ok then
		warn("[StarterQuarry]", err)
	end
end

------------------------------------------------------------------ PIEZAS
local soft = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }

local function ground(x, z, from)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local ignore = {}
	for _, item in { folder, yard } do
		table.insert(ignore, item)
	end
	for _, p in Players:GetPlayers() do
		table.insert(ignore, p.Character)
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(V(x, (from or StarterQuarry.FLOOR) + 6, z), V(0, -14, 0), params)
	return hit and hit.Position.Y or nil
end

local function cylinder(parent, size, cf, color, props)
	local p = box(parent, size.X, size.Y, size.Z, cf, color, props or soft)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Moneda de canto: el símbolo de VENDER en todo el mapa.
local function coin(parent, cf, diameter)
	local c = cylinder(parent, V(0.6, diameter, diameter), cf * A(0, math.rad(90), 0), GOLD)
	c.Name = "Moneda"
	c.Material = Enum.Material.SmoothPlastic
	box(parent, 0.7, diameter * 0.5, diameter * 0.18, cf, RGB(214, 150, 20), soft) -- la ranura de la moneda
	return c
end

-- Taladro de pie: el símbolo del TALLER (cuerpo, broca en escalones y mango).
local function drill(parent, cf, height)
	local s = height / 6
	box(parent, 2.4 * s, 2.6 * s, 2.4 * s, cf * C(0, 4.6 * s, 0), ORANGE, soft).Name = "Taladro"
	box(parent, 1.4 * s, 1.2 * s, 1.4 * s, cf * C(0, 2.8 * s, 0), STEEL, soft)
	box(parent, 1.0 * s, 1.0 * s, 1.0 * s, cf * C(0, 1.7 * s, 0), STEEL, soft)
	box(parent, 0.5 * s, 1.0 * s, 0.5 * s, cf * C(0, 0.8 * s, 0), RGB(230, 236, 244), soft)
	box(parent, 0.8 * s, 2.0 * s, 0.8 * s, cf * C(1.6 * s, 4.2 * s, 0) * A(0, 0, math.rad(-20)), ORANGE_DARK, soft)
end

-- Aro en el suelo, donde se pone el jugador. kind = "Sell" (verde) o "Drills" (naranja).
local function ring(parent, at, kind)
	local color = if kind == "Sell" then GREEN else ORANGE
	local m = Instance.new("Model")
	m.Name = if kind == "Sell" then "AroVender" else "AroTaller"
	local disc = cylinder(m, V(0.3, 7, 7), CFrame.new(at + V(0, 0.16, 0)) * A(0, 0, math.rad(90)), color, {
		CanCollide = false, CanQuery = false, CanTouch = true, CastShadow = false,
	})
	disc.Name = "Aro"
	disc.Material = Enum.Material.Neon
	disc.Transparency = 0.35
	cylinder(m, V(0.32, 5.4, 5.4), CFrame.new(at + V(0, 0.18, 0)) * A(0, 0, math.rad(90)), CREAM).Transparency = 0.2
	disc:SetAttribute("Aro", kind)
	m.PrimaryPart = disc
	m.Parent = parent
	return m, disc
end

-- Poste a la altura de un niño (el símbolo queda a 4-6 studs, a la altura de la cámara).
local function signPost(parent, at, kind, facing)
	local m = Instance.new("Model")
	m.Name = if kind == "Sell" then "PosteVender" else "PosteTaller"
	local color = if kind == "Sell" then GREEN else ORANGE
	local cf = CFrame.lookAt(at, at + facing)
	box(m, 0.6, 4, 0.6, cf * C(0, 2, 0), if kind == "Sell" then GREEN_DARK else ORANGE_DARK, { CanCollide = true, CastShadow = false })
	box(m, 3.6, 3.6, 0.5, cf * C(0, 5.6, 0), color, soft).Name = "Placa"
	if kind == "Sell" then
		coin(m, cf * C(0, 5.6, -0.6), 2.8)
	else
		drill(m, cf * C(0, 4.1, -0.7), 3)
	end
	m.Parent = parent
	return m
end

------------------------------------------------------------------ AROS EN CADA MOSTRADOR
-- Sitio libre delante del mostrador: se prueban 8 lados, con preferencia por el de cara al cliente.
local function frontOf(counter)
	local look = counter.CFrame.LookVector * V(1, 0, 1)
	local best, bestScore
	for k = 0, 7 do
		local a = k * math.pi / 4
		local dir = V(math.cos(a), 0, math.sin(a))
		local reach = math.max(counter.Size.X, counter.Size.Z) / 2 + 4
		local at = counter.Position + dir * reach
		local y = ground(at.X, at.Z, counter.Position.Y)
		if y and math.abs(y - (counter.Position.Y - counter.Size.Y / 2)) < 3 then
			local free = true
			for _, part in Workspace:GetPartBoundsInBox(CFrame.new(at.X, y + 3, at.Z), V(4, 5, 4)) do
				if part.CanCollide and part.Transparency < 1 and not part:IsDescendantOf(folder) then
					free = false
					break
				end
			end
			if free then
				local score = if look.Magnitude > 0 then dir:Dot(look.Unit) else 0
				if not bestScore or score > bestScore then
					best, bestScore = V(at.X, y, at.Z), score
				end
			end
		end
	end
	return best
end

local function onRing(disc, kind)
	-- Aro verde: lo enlaza la venta (GameService.bindSellPoint: sin prompt, vende al pisar, con su
	-- control anti-doble y de distancia). Si no existe (place antiguo), se pisa y se llama a sell.
	if kind == "Sell" and GameService and GameService.bindSellPoint then
		GameService.bindSellPoint(disc)
		return
	end
	local recent = {}
	disc.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player then
			return
		end
		local now = os.clock()
		if recent[player] and now - recent[player] < (if kind == "Sell" then 0.5 else 5) then
			return
		end
		recent[player] = now
		if kind == "Sell" then
			-- Misma venta de siempre (servidor). El tope por jugador lo pone GameService.
			if GameService and GameService.sell then
				GameService.sell(player)
			end
		else
			local remotes = ReplicatedStorage:FindFirstChild("Remotes")
			local open = remotes and remotes:FindFirstChild("OpenShop")
			if open then
				open:FireClient(player, "Drills")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		recent[player] = nil
	end)
end

-- Conecta un mostrador nuevo como los del mapa horneado. Si GameService ya expone
-- bindSellPoint (hilo de ventas), se usa ese, con su control anti-doble.
local function bindCounter(counter, kind)
	if kind == "Sell" then
		table.insert(MapService.sellPoints, counter) -- la venta desde el HUD mira esta lista
		if GameService and GameService.bindSellPoint then
			GameService.bindSellPoint(counter)
		elseif GameService then
			counter:FindFirstChildOfClass("ProximityPrompt").Triggered:Connect(GameService.sell)
		end
	else
		counter:FindFirstChildOfClass("ProximityPrompt").Triggered:Connect(function(player)
			local open = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("OpenShop")
			if open then
				open:FireClient(player, kind)
			end
		end)
	end
end

local function prompt(counter, action, object, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText = action, object
	p.HoldDuration = 0
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.Parent = counter
	return p
end

-- Un aro y un poste delante de cada mostrador de venta y de cada taller, en todo el mapa.
local function markAll(map)
	local marks = Instance.new("Folder")
	marks.Name = "SimbolosTiendas"
	local count = 0
	for _, counter in map:GetDescendants() do
		local kind = counter:IsA("BasePart") and counter:GetAttribute("Shop")
		if (kind == "Sell" or kind == "Drills") and not counter:GetAttribute("Patio") then
			local at = frontOf(counter)
			if at then
				local _, disc = ring(marks, at, kind)
				onRing(disc, kind)
				local side = (at - counter.Position) * V(1, 0, 1)
				local across = if side.Magnitude > 0 then side.Unit:Cross(V(0, 1, 0)) else V(1, 0, 0)
				signPost(marks, at + across * 4.6, kind, -side)
				count += 1
			end
		end
	end
	marks.Parent = map
	return count
end

------------------------------------------------------------------ PATIO
local function sellStall(parent, cf)
	local m = Instance.new("Model")
	m.Name = "VenderInicio"
	local solid = { CanCollide = true }
	local counter = box(m, 10, 3, 2.4, cf * C(0, 1.5, -1), WOOD, { Name = "Counter", CanCollide = true })
	box(m, 10.8, 0.5, 3.2, cf * C(0, 3.2, -1), CREAM, solid)
	for _, x in { -5, 5 } do
		box(m, 0.8, 9, 0.8, cf * C(x, 4.5, 2), DARK, solid)
		box(m, 0.8, 8, 0.8, cf * C(x, 4, -2), DARK, solid)
	end
	for i = 0, 5 do -- toldo a rayas verde y blanco
		local x, color = -5 + i * 2, if i % 2 == 0 then GREEN else CREAM
		box(m, 2, 0.4, 6.4, cf * C(x, 8.9, -0.4) * A(math.rad(-11), 0, 0), color, soft)
		box(m, 2, 1.1, 0.35, cf * C(x, 7.75, -3.65), color, soft)
	end
	local sign = box(m, 8, 2.2, 0.5, cf * C(0, 5.9, -2.4), GREEN, { Name = "Sign", CastShadow = false })
	Models.writeOn(sign, "VENDER", CREAM)
	coin(m, cf * C(0, 11.4, -0.4), 4) -- moneda grande encima: se ve desde la aparición
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = GREEN, 14, 1.4
	light.Parent = sign
	counter:SetAttribute("Shop", "Sell")
	counter:SetAttribute("Patio", true)
	prompt(counter, "Vender mochila", "Vender", 16)
	m.PrimaryPart = counter
	m.Parent = parent
	return counter
end

local function workshop(parent, cf)
	local m = Instance.new("Model")
	m.Name = "TallerInicio"
	local solid = { CanCollide = true }
	local counter = box(m, 10, 3, 2.6, cf * C(0, 1.5, -1.2), WOOD, { Name = "Counter", CanCollide = true })
	box(m, 10.8, 0.5, 3.4, cf * C(0, 3.2, -1.2), CREAM, solid)
	box(m, 11, 8, 0.6, cf * C(0, 4, 2.4), ORANGE_DARK, solid) -- pared del fondo
	for _, x in { -5.2, 5.2 } do
		box(m, 0.8, 9, 0.8, cf * C(x, 4.5, -2.6), DARK, solid)
	end
	box(m, 12, 0.6, 6.4, cf * C(0, 9.2, -0.2), ORANGE, solid) -- tejado
	local sign = box(m, 8, 2.2, 0.5, cf * C(0, 6.6, -2.8), ORANGE, { Name = "Sign", CastShadow = false })
	Models.writeOn(sign, "TALLER", CREAM)
	drill(m, cf * C(0, 9.5, -0.2), 7) -- taladro gigante en el tejado: la silueta del taller
	-- Herramientas en el mostrador: un taladro de muestra (el «ejemplo visual» de lo que compras).
	drill(m, cf * C(-3, 3.45, -1.2), 2.2)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = ORANGE, 14, 1.4
	light.Parent = sign
	counter:SetAttribute("Shop", "Drills")
	counter:SetAttribute("Patio", true)
	prompt(counter, "Mejorar taladro", "Taller", 16)
	m.PrimaryPart = counter
	m.Parent = parent
	return counter
end

-- Losetas planas del color del destino, de un sitio a otro (caminos cortos, sin colisión).
local function stones(parent, from, to, color)
	local flat = (to - from) * V(1, 0, 1)
	local steps = math.floor(flat.Magnitude / 3.2)
	for i = 1, steps - 1 do
		local at = from + flat * (i / steps)
		local y = ground(at.X, at.Z)
		if y then
			local s = box(parent, 2.2, 0.2, 2.2, CFrame.lookAt(V(at.X, y + 0.1, at.Z), V(to.X, y + 0.1, to.Z)) * A(0, math.rad(45), 0), color, soft)
			s.Name = "Loseta"
			s.Material = Enum.Material.Slate
		end
	end
end

local function floorPatch(parent, center, radius)
	local y = ground(center.X, center.Z) or StarterQuarry.FLOOR
	local p = cylinder(parent, V(0.2, radius * 2, radius * 2), CFrame.new(center.X, y + 0.08, center.Z) * A(0, 0, math.rad(90)), RGB(150, 118, 84))
	p.Name = "SueloCantera"
	p.Material = Enum.Material.Ground
	return p
end

-- Mueve un personaje de misión sin romper su animación (NpcAnimator lee Root y Pivot).
local function moveNpc(model, cf)
	local root = model:GetAttribute("Root")
	if typeof(root) ~= "CFrame" then
		return false
	end
	local delta = cf * root:Inverse()
	model:PivotTo(delta * model:GetPivot())
	model:SetAttribute("Root", cf)
	-- QuestNpcs guarda los pivotes de cabeza, brazos y torso en coordenadas
	-- locales. NpcAnimator ya aplica Root, trasladarlos aquí separaría las piezas.
	return true
end

local function tidy(map)
	local plaza = map:FindFirstChild("Plaza")
	if not plaza then
		return 0, 0
	end
	local moved, cleared = 0, 0
	for name, cf in StarterQuarry.MOVE do
		local item = plaza:FindFirstChild(name)
		if item and item:IsA("Model") then
			item:PivotTo(cf)
			moved += 1
		end
	end
	for id, cf in StarterQuarry.NPC_MOVE do
		local npc = plaza:FindFirstChild("Npc_" .. id)
		if npc and moveNpc(npc, cf) then
			moved += 1
		end
	end
	local lo, hi = StarterQuarry.CLEAR_BOX.min, StarterQuarry.CLEAR_BOX.max
	for _, item in plaza:GetChildren() do
		if StarterQuarry.CLEAR_NAMES[item.Name] then
			local at = if item:IsA("Model") then item:GetPivot().Position elseif item:IsA("BasePart") then item.Position else nil
			if at and at.X > lo.X and at.X < hi.X and at.Z > lo.Z and at.Z < hi.Z then
				item.Parent = nil -- se guarda en memoria: StarterQuarry.restore() lo devuelve
				table.insert(StarterQuarry.cleared, { item = item, parent = plaza })
				cleared += 1
			end
		end
	end
	return moved, cleared
end

local function buildYard(map)
	yard = Instance.new("Model")
	yard.Name = "PatioInicio"
	floorPatch(yard, V(-7, 0, 43), 13)
	local sellCf = StarterQuarry.SELL
	local shopCf = StarterQuarry.SHOP
	local sell = sellStall(yard, sellCf)
	local shop = workshop(yard, shopCf)
	-- Aros y postes delante de los dos mostradores del patio.
	local sellFront = sellCf.Position + sellCf.LookVector * 5
	local shopFront = shopCf.Position + shopCf.LookVector * 5.5
	local _, sellRing = ring(yard, V(sellFront.X, ground(sellFront.X, sellFront.Z) or StarterQuarry.FLOOR, sellFront.Z), "Sell")
	local _, shopRing = ring(yard, V(shopFront.X, ground(shopFront.X, shopFront.Z) or StarterQuarry.FLOOR, shopFront.Z), "Drills")
	signPost(yard, sellCf * V(-6.8, 0, -2.5), "Sell", sellCf.LookVector)
	signPost(yard, shopCf * V(7, 0, -3), "Drills", shopCf.LookVector)
	-- Caminos cortos: cantera → VENDER (verde) y VENDER → TALLER (naranja).
	stones(yard, V(4, 2, 44), sellFront, GREEN)
	stones(yard, sellFront + V(-1, 0, -3), shopFront + V(3, 0, 1), ORANGE)
	yard.Parent = map
	bindCounter(sell, "Sell")
	bindCounter(shop, "Drills")
	onRing(sellRing, "Sell")
	onRing(shopRing, "Drills")
	return yard
end

------------------------------------------------------------------ ARRANQUE
StarterQuarry.cleared = {}

function StarterQuarry.start(gameService)
	GameService = gameService
	if not StarterQuarry.ENABLED or not Fields[StarterQuarry.FIELD] then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "CanteraBienvenida"
	folder.Parent = Workspace
	local map = Workspace:FindFirstChild("Map")
	if StarterQuarry.YARD and map then
		local ok, err = pcall(function()
			local moved, cleared = tidy(map)
			buildYard(map)
			local marked = markAll(map)
			print(string.format("[StarterQuarry] patio de inicio listo: %d movidos, %d estorbos fuera, %d tiendas marcadas", moved, cleared, marked))
		end)
		if not ok then
			warn("[StarterQuarry] patio:", err)
		end
	end
	for i in StarterQuarry.SPOTS do
		spawnAt(i)
	end
end

-- Devuelve lo que se apartó (para comparar antes y después en Studio).
function StarterQuarry.restore()
	for _, entry in StarterQuarry.cleared do
		entry.item.Parent = entry.parent
	end
	table.clear(StarterQuarry.cleared)
end

return StarterQuarry
