-- Región 1, el Bosque Pedrusco (docs/regiones/PLAN.md, fase 1): un bosque grande de terreno al
-- este del mapa de siempre, con el campamento (taller de Bujía, Don Bellota y los robots), la
-- cantera de bienvenida, cuatro montañas con la boca de las minas 1 a 4 y dos túneles cerrados
-- hacia las regiones 2 y 3. Por dentro, cada mina es hoy su zona de siempre (BosqueService lleva
-- y trae); las copias por dentro y por encima del mapa son la fase 2.
--
-- Se hornea en modo edición y se guarda en el place, como el resto del mapa:
--   require(game.ServerScriptService.Server.Services.BosqueBuilder).build()
-- Queda en Workspace.Map.Bosque (así MapService y la guía encuentran sus mostradores). Si se
-- rehace el mapa entero con MapBuilder.build, hay que volver a llamar a esta función.
--
-- Presupuesto para móvil (PLAN §1.6): suelo, montañas, lago y caminos son terreno, no piezas;
-- las piezas son el campamento, las bocas, los árboles y unas matas. Luces: una por boca y dos
-- en el campamento, sin sombras.
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = require(Shared.Models)
local Fields = require(Shared.Config.Fields)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local box, dark, light = Models.box, Models.dark, Models.light
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }

local Bosque = {}

-- Centro del campamento a ras de suelo. El suelo del bosque está a Y = 4 (rejilla del terreno).
Bosque.ORIGIN = V(2000, 4, -100)
Bosque.HALF = 512 -- 1.024 x 1.024 studs
local O = Bosque.ORIGIN
local G = O.Y

-- El campamento copia la colocación de la plaza (probada con la cámara y el tutorial):
-- lo que en la plaza está en (x, z), aquí está en (x + 2000, z - 114).
local function plaza(x, z)
	return V(x + 2000, G, z - 114)
end
Bosque.plaza = plaza
Bosque.SPAWN = plaza(0, 62) -- aparición, mirando al norte
-- Cantera de bienvenida: los mismos sitios que en la plaza (StarterQuarry los usa si hay bosque).
Bosque.QUARRY = {}
for i, p in { { -34, 40 }, { -36, 24 }, { -46, 20 }, { -46, 34 }, { -54, 44 }, { -55, 27 } } do
	Bosque.QUARRY[i] = plaza(p[1], p[2])
end

-- Las cuatro minas: cima de la montaña (centro de la base), radio de la base, altura y boca.
-- La boca mira al campamento. Paseo desde la aparición (medido sobre el plano, a 28 studs/s).
Bosque.MINES = {
	{ id = 1, name = "Monte Pedrusco", peak = O + V(190, 0, 175), r = 95, h = 120, mouth = O + V(112, 0, 112), rock = Enum.Material.Rock, color = RGB(196, 120, 72) },
	{ id = 2, name = "Monte Seta", peak = O + V(270, 0, -300), r = 110, h = 135, mouth = O + V(176, 0, -214), rock = Enum.Material.Slate, color = RGB(120, 190, 100) },
	{ id = 3, name = "Cascada del Lago", peak = O + V(-350, 0, -20), r = 105, h = 125, mouth = O + V(-250, 0, -14), rock = Enum.Material.Rock, color = RGB(80, 170, 230) },
	{ id = 4, name = "Cantera del Roble", peak = O + V(-150, 0, -400), r = 115, h = 150, mouth = O + V(-104, 0, -296), rock = Enum.Material.Basalt, color = RGB(200, 200, 215) },
}
-- Túneles cerrados hacia las regiones que aún no existen.
Bosque.GATES = {
	{ name = "VALLE DE LAS SETAS GIGANTES", at = O + V(-330, 0, 380), color = RGB(170, 110, 230), hint = "Termina el Bosque" },
	{ name = "TIERRAS DE LA TORMENTA", at = O + V(440, 0, -100), color = RGB(240, 200, 60), hint = "Termina el Valle" },
}
Bosque.LAKE = { at = O + V(-200, 0, 90), r = 64 }
-- Bosque salvaje (PvE, PLAN §1.4): al sur, con su borde marcado (suelo de hojas y un arco de
-- troncos). Cada campamento de bichos es una pieza con la etiqueta PveCamp (Config/Pve.Camps).
Bosque.WILD = { at = O + V(0, 0, 360), r = 150, gate = O + V(0, 0, 196) }
Bosque.PVE = {
	{ id = "charca", at = O + V(-62, 0, 300) },
	{ id = "madriguera", at = O + V(62, 0, 292) },
	{ id = "colmena", at = O + V(-60, 0, 410) },
	{ id = "claro", at = O + V(62, 0, 404) },
}
Bosque.PVE_RADIUS = 48

------------------------------------------------------------------ AYUDAS
local function flat(v)
	return V(v.X, 0, v.Z)
end

local function dist2(a, b)
	return (flat(a) - flat(b)).Magnitude
end

-- Distancia de un punto a un tramo (en planta).
local function segDist(p, a, b)
	local ab, ap = flat(b - a), flat(p - a)
	local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-3), 0, 1)
	return (ap - ab * t).Magnitude
end

local function group(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function prompt(parent, action, object, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 16
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- Cartel de madera con texto grande por delante (la cara Front mira hacia donde mira cf).
local function sign(parent, cf, w, h, text, color, textColor)
	local board = box(parent, w, h, 0.6, cf, color or RGB(96, 68, 46), { Name = "Cartel", CanCollide = false })
	box(parent, w + 0.6, h + 0.6, 0.4, cf * C(0, 0, 0.25), dark(color or RGB(96, 68, 46), 0.35), { CanCollide = false })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = textColor or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	return board
end

------------------------------------------------------------------ TERRENO
local terrain = Workspace.Terrain

local function mountain(m)
	local layers = 9
	for i = 0, layers - 1 do
		local t = i / layers
		local radius = m.r * (1 - t) ^ 0.85 + 6
		local y = G + m.h * t
		local material = if t > 0.72 then Enum.Material.Snow elseif t > 0.4 then m.rock else (if i == 0 then Enum.Material.Grass else m.rock)
		terrain:FillCylinder(C(m.peak.X, y + m.h / layers / 2, m.peak.Z), m.h / layers + 4, radius, material)
	end
	-- Cuatro lomas alrededor para que no parezca una tarta de pisos.
	for k = 0, 3 do
		local angle = math.rad(45 + k * 90)
		local at = m.peak + V(math.cos(angle), 0, math.sin(angle)) * m.r * 0.55
		terrain:FillBall(V(at.X, G + m.h * 0.12, at.Z), m.r * 0.42, m.rock)
	end
	-- Hombro de roca en la boca: pared recta con el túnel dentro.
	local out = flat(O - m.mouth).Unit
	local cf = CFrame.lookAt(m.mouth, m.mouth + out)
	terrain:FillBlock(cf * C(0, 15, 22), V(56, 30, 44), m.rock)
	terrain:FillBlock(cf * C(0, 30, 30), V(40, 16, 40), m.rock)
	-- Entrada despejada: un corte delante de la boca (la base de la montaña la tapaba).
	terrain:FillBlock(cf * C(0, 14, -22), V(30, 28, 44), Enum.Material.Air)
	-- Túnel: suelo a ras del bosque, 16 de ancho y 14 de alto.
	terrain:FillBlock(cf * C(0, 8, 14), V(16, 16, 30), Enum.Material.Air)
	-- Explanada delante de la boca.
	terrain:FillBlock(cf * C(0, -2, -14), V(36, 4, 28), Enum.Material.Ground)
end

local function path(a, b, width)
	local mid = (a + b) / 2
	local len = dist2(a, b)
	terrain:FillBlock(CFrame.lookAt(V(mid.X, G - 2, mid.Z), V(b.X, G - 2, b.Z)), V(width, 4, len + width), Enum.Material.Ground)
end

function Bosque.terrain()
	-- Colores del terreno (solo lo usa este bosque): hierba viva y tierra cálida de camino.
	terrain:SetMaterialColor(Enum.Material.Grass, RGB(110, 166, 70))
	terrain:SetMaterialColor(Enum.Material.Ground, RGB(172, 132, 88))
	terrain:SetMaterialColor(Enum.Material.Sand, RGB(222, 204, 150))
	terrain:SetMaterialColor(Enum.Material.Rock, RGB(132, 128, 124))
	terrain:SetMaterialColor(Enum.Material.Slate, RGB(110, 118, 104))
	local size = Bosque.HALF * 2 + 64
	terrain:FillBlock(C(O.X, G - 6, O.Z), V(size, 12, size), Enum.Material.Grass)
	task.wait()
	-- Lomas del borde: cierran el bosque sin paredes invisibles.
	local step = 64
	for s = -Bosque.HALF, Bosque.HALF, step do
		for _, edge in { V(s, 0, -Bosque.HALF), V(s, 0, Bosque.HALF), V(-Bosque.HALF, 0, s), V(Bosque.HALF, 0, s) } do
			local wobble = ((s * 7) % 23) - 11
			terrain:FillBall(O + edge + V(0, -18 + wobble * 0.6, 0), 58 + wobble, Enum.Material.Grass)
			terrain:FillBall(O + edge * 1.06 + V(0, -4 + wobble, 0), 40, Enum.Material.Rock)
		end
		task.wait()
	end
	-- Sierra alta al oeste: tapa el mapa de siempre, que queda detrás.
	for s = -Bosque.HALF, Bosque.HALF, 48 do
		local wobble = ((s * 13) % 29) - 14
		terrain:FillBall(O + V(-Bosque.HALF - 20, 10 + wobble, s), 80 + wobble, Enum.Material.Rock)
		terrain:FillBall(O + V(-Bosque.HALF + 24, -30, s + 20), 64, Enum.Material.Grass)
	end
	task.wait()
	for _, m in Bosque.MINES do
		mountain(m)
		task.wait()
	end
	-- Plaza del campamento: tierra pisada, y caminos de tierra hasta cada boca.
	terrain:FillCylinder(C(O.X, G - 2, O.Z), 4, 96, Enum.Material.Ground)
	-- Cada camino sale del borde del campamento (dentro ya es tierra y no pasa bajo las casas).
	for _, m in Bosque.MINES do
		local out = flat(O - m.mouth).Unit
		path(O - out * 88, m.mouth + out * 10, 16)
	end
	for _, g in Bosque.GATES do
		local out = flat(O - g.at).Unit
		path(O - out * 88, g.at, 12)
	end
	-- Lago (poco hondo: se hace pie) y su orilla.
	-- Agua de 4 studs: se cruza andando, con la cabeza fuera.
	local lake = Bosque.LAKE
	terrain:FillCylinder(C(lake.at.X, G - 4, lake.at.Z), 8, lake.r + 10, Enum.Material.Sand)
	-- El agua no entra en celdas llenas: primero se vacían.
	terrain:FillCylinder(C(lake.at.X, G - 2, lake.at.Z), 4, lake.r, Enum.Material.Air)
	terrain:FillCylinder(C(lake.at.X, G - 2, lake.at.Z), 4, lake.r, Enum.Material.Water)
	-- Los dos túneles cerrados: un montículo de roca con hueco.
	for _, g in Bosque.GATES do
		local out = flat(O - g.at).Unit
		local cf = CFrame.lookAt(g.at, g.at + out)
		terrain:FillBlock(cf * C(0, 14, 18), V(48, 28, 36), Enum.Material.Rock)
		terrain:FillBlock(cf * C(0, 6, 10), V(14, 12, 20), Enum.Material.Air)
	end
end

------------------------------------------------------------------ BOCAS DE MINA
local WOOD = RGB(132, 94, 62)
local BEAM = RGB(96, 68, 46)

local function mouth(parent, m)
	local out = flat(O - m.mouth).Unit
	local cf = CFrame.lookAt(m.mouth, m.mouth + out) -- frente (-Z) hacia el campamento
	local model = group(parent, "Mina" .. m.id)
	-- Se ve desde el campamento aunque esté lejos (40 piezas por boca): siempre cargada.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- Marco de vigas: dos postes, dintel y tornapuntas.
	for _, x in { -8.6, 8.6 } do
		box(model, 2.4, 15, 2.4, cf * C(x, 7.5, 0), WOOD, SOLID)
		box(model, 3.2, 1.2, 3.2, cf * C(x, 0.6, 0), dark(WOOD, 0.3), SOLID)
		box(model, 1.2, 4.6, 1.2, cf * C(x * 0.82, 12.4, 0) * A(0, 0, math.rad(x > 0 and 40 or -40)), BEAM)
	end
	box(model, 21, 2.6, 2.8, cf * C(0, 15.6, 0), BEAM, SOLID)
	box(model, 22, 0.8, 3.2, cf * C(0, 17.1, 0), light(WOOD, 0.1))
	-- Fondo oscuro dentro del túnel y raíles hacia dentro.
	box(model, 18, 16, 1, cf * C(0, 8, 26), RGB(16, 13, 11), { Name = "Fondo", CastShadow = false })
	for _, x in { -2, 2 } do
		box(model, 0.4, 0.3, 34, cf * C(x, 0.25, 10), RGB(80, 80, 88), SOFT)
	end
	for i = 0, 7 do
		box(model, 5.6, 0.25, 0.9, cf * C(0, 0.12, -4 + i * 4), BEAM, SOFT)
	end
	-- Farol con luz (la cosa más brillante de su sitio, PLAN §1.3).
	local lamp = box(model, 1.4, 1.8, 1.4, cf * C(0, 13.2, -1.8), RGB(255, 214, 120), { Material = Enum.Material.Neon, CastShadow = false })
	box(model, 0.3, 1.6, 0.3, cf * C(0, 14.6, -1.8), RGB(60, 60, 66), SOFT)
	local glow = Instance.new("PointLight")
	glow.Range = 18
	glow.Brightness = 1.6
	glow.Color = RGB(255, 210, 140)
	glow.Shadows = false
	glow.Parent = lamp
	-- Cartel con número y nombre, y la franja del color de la mina.
	local board = sign(model, cf * C(0, 20.4, -0.4), 20, 4.2, m.id .. " · " .. string.upper(m.name), BEAM)
	local field = Fields[m.id]
	if field then
		sign(model, cf * C(0, 23.6, -0.4), 15, 2, "Mina: " .. field.name, m.color, RGB(30, 24, 20))
	end
	box(model, 20.6, 0.7, 0.7, cf * C(0, 18.2, -0.8), m.color, SOFT)
	board.Name = "CartelMina"
	-- Vagoneta con mineral del color de la mina, a un lado.
	local cart = cf * C(12.5, 0, -4)
	box(model, 4.6, 2.6, 3.2, cart * C(0, 2.1, 0), RGB(90, 92, 100), SOLID)
	box(model, 4, 0.8, 2.6, cart * C(0, 3.6, 0), m.color)
	for _, x in { -1.5, 1.5 } do
		box(model, 1.1, 1.1, 3.6, cart * C(x, 0.55, 0), RGB(40, 40, 44), SOFT)
	end
	-- Boca: el aviso de «Entrar» y la parte que mira el cliente para pintar el candado.
	local door = box(model, 16, 13, 1, cf * C(0, 7.5, 1.5), RGB(0, 0, 0), { Name = "Boca", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	door:SetAttribute("Mina", m.id)
	door:SetAttribute("Salida", cf * C(0, 3, -12))
	prompt(door, "Entrar", m.id .. " · " .. m.name, 18)
	CollectionService:AddTag(door, "BocaMina")
	-- Dentro del túnel: al pisarlo se entra (para quien no lee el aviso).
	local trigger = box(model, 14, 10, 4, cf * C(0, 5, 14), RGB(0, 0, 0), { Name = "Entrada", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = true, CastShadow = false })
	trigger:SetAttribute("Mina", m.id)
	return model
end

local function gate(parent, g)
	local out = flat(O - g.at).Unit
	local cf = CFrame.lookAt(g.at, g.at + out)
	local model = group(parent, "Tunel")
	for _, x in { -7.4, 7.4 } do
		box(model, 2, 13, 2, cf * C(x, 6.5, 0), WOOD, SOLID)
	end
	box(model, 17, 2, 2.4, cf * C(0, 13.4, 0), BEAM, SOLID)
	-- Puerta de tablones cerrada con candado.
	for i = 0, 5 do
		box(model, 2.2, 12, 0.8, cf * C(-5.5 + i * 2.2, 6, 0.6), if i % 2 == 0 then WOOD else light(WOOD, 0.08), SOLID)
	end
	box(model, 13.4, 1, 1, cf * C(0, 3, 0), BEAM, SOLID)
	box(model, 13.4, 1, 1, cf * C(0, 9, 0), BEAM, SOLID)
	box(model, 2.4, 2.2, 0.8, cf * C(0, 6, -0.4), RGB(250, 200, 40), { Material = Enum.Material.Metal })
	box(model, 1.6, 1.4, 0.5, cf * C(0, 7.7, -0.4), RGB(120, 120, 130))
	sign(model, cf * C(0, 17, -0.6), 22, 3.4, g.name, g.color, RGB(30, 24, 20))
	sign(model, cf * C(0, 14.6, -1.2), 13, 1.8, "CERRADO · " .. g.hint, RGB(60, 50, 44))
	return model
end

------------------------------------------------------------------ CAJA FUERTE Y SALIDAS
-- Puerta de la Caja Fuerte del campamento (CajaFuerteService.bindDoor la conecta al arrancar).
local function vault(parent, cf)
	local model = group(parent, "CajaFuerte")
	local stone, steel, gold = RGB(150, 146, 140), RGB(120, 126, 136), RGB(236, 190, 70)
	box(model, 18, 1, 14, cf * C(0, 0.5, 0), dark(stone, 0.15), SOLID)
	box(model, 16, 11, 12, cf * C(0, 6.5, 2), stone, SOLID)
	box(model, 17, 1.2, 13, cf * C(0, 12.6, 2), light(stone, 0.12), SOLID)
	for _, x in { -6.6, 6.6 } do
		box(model, 1.6, 11, 1.4, cf * C(x, 6.5, -4.3), dark(stone, 0.12), SOLID)
	end
	-- Puerta redonda de acero (en cubos) con su rueda dorada.
	box(model, 8, 8, 0.8, cf * C(0, 5.6, -4.2), steel, SOLID)
	box(model, 6, 9.2, 0.8, cf * C(0, 5.6, -4.25), steel, SOLID)
	box(model, 9.2, 6, 0.8, cf * C(0, 5.6, -4.25), steel, SOLID)
	box(model, 3.6, 0.6, 0.6, cf * C(0, 5.6, -4.9), gold, SOFT)
	box(model, 0.6, 3.6, 0.6, cf * C(0, 5.6, -4.9), gold, SOFT)
	box(model, 1.2, 1.2, 0.8, cf * C(0, 5.6, -5), light(gold, 0.15), SOFT)
	local door = box(model, 9, 10, 1, cf * C(0, 5.6, -5.4), RGB(0, 0, 0), { Name = "PuertaCaja", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	door:SetAttribute("CajaFuerte", 1)
	prompt(door, "Abrir", "Caja Fuerte", 14)
	sign(model, cf * C(0, 15.2, -2), 15, 3, "CAJA FUERTE", RGB(60, 64, 72), gold)
	return model
end

-- Salida de cada mina (1-4) de vuelta a su boca del Bosque: un arco junto a donde se llega.
local function exits(parent, map)
	local folder = group(parent, "Salidas")
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { map }
	for _, m in Bosque.MINES do
		local field = Fields[m.id]
		if field then
			local side = if field.entry == "W" then -1 else 1
			local spot = field.center + V(side * (70 - 22), 0, 16)
			local hit = Workspace:Raycast(spot + V(0, 40, 0), V(0, -90, 0), ray)
			local ground = if hit then hit.Position.Y else field.center.Y
			local at = V(spot.X, ground, spot.Z)
			local cf = CFrame.lookAt(at, V(field.center.X, ground, field.center.Z)) -- frente hacia el centro
			local model = group(folder, "Salida" .. m.id)
			for _, x in { -4.6, 4.6 } do
				box(model, 1.6, 10, 1.6, cf * C(x, 5, 0), WOOD, SOLID)
			end
			box(model, 11.6, 1.6, 2, cf * C(0, 10.6, 0), BEAM, SOLID)
			-- Hojas: es una puerta al bosque, se distingue de las vallas de la zona.
			for i, x in { -4, 0, 4 } do
				box(model, 4, 1.6, 2.6, cf * C(x, 11.8 + (i % 2) * 0.5, 0), RGB(98, 150, 76), SOFT)
			end
			local pad = box(model, 7.6, 9, 0.6, cf * C(0, 4.6, 0), RGB(130, 200, 110), { Name = "Salida", Material = Enum.Material.Neon, Transparency = 0.55, CanCollide = false, CastShadow = false })
			pad:SetAttribute("Mina", m.id)
			prompt(pad, "Salir", "Al Bosque Pedrusco", 14)
			-- El cartel mira hacia el centro de la zona (por donde llega el jugador).
			sign(model, cf * C(0, 13.6, -0.6), 12, 2.2, "AL BOSQUE", RGB(70, 110, 60))
		end
	end
	return folder
end

------------------------------------------------------------------ CAMPAMENTO
function Bosque.camp(parent, Props, QuestNpcs)
	local camp = group(parent, "Campamento")
	local south = A(0, math.rad(180), 0)
	local function shop(make, key, action, object, cf)
		local _, counter = make(camp, cf)
		counter:SetAttribute("Shop", key)
		prompt(counter, action, object, 18)
		return counter
	end
	shop(Props.drillShop, "Drills", "Abrir tienda", "Taller de Bujía", C(plaza(-54, -66)) * south)
	shop(Props.robotShop, "Miners", "Abrir tienda", "Robots mineros", C(plaza(54, -66)) * south)
	local sellCf = CFrame.lookAt(plaza(82, 8), plaza(0, 8))
	local sell = shop(Props.sellShop, "Sell", "Vender mochila", "Don Bellota", sellCf)
	sell:SetAttribute("Bellota", true)
	-- Don Bellota detrás de su mostrador, y Bujía junto a la cantera (como en la plaza).
	QuestNpcs.build(camp, sell.CFrame * C(0, -1.9, 2.6), "Bellota")
	vault(camp, CFrame.lookAt(plaza(-82, 8), plaza(0, 8)))
	-- Bujía y Chispa se mudan al campamento (en la plaza no quedan dos iguales).
	local plazaModel = parent.Parent:FindFirstChild("Plaza")
	for _, id in { "Bujia", "Chispa" } do
		local old = plazaModel and plazaModel:FindFirstChild("Npc_" .. id)
		if old then
			old:Destroy()
		end
	end
	QuestNpcs.build(camp, CFrame.lookAt(plaza(-13, 46), plaza(-4, 62)), "Bujia")
	QuestNpcs.build(camp, CFrame.lookAt(plaza(13, 46), plaza(4, 62)), "Chispa")
	-- El Roble Abuelo: el árbol enorme que se ve desde todo el bosque (Bosque.grandOak).
	Bosque.grandOak(camp, plaza(0, 0))
	-- Faroles del campamento (dos con luz).
	for i, p in { { -22, 30 }, { 22, 30 } } do
		Props.lamp(camp, C(plaza(p[1], p[2])) * A(0, math.rad(i == 1 and 90 or -90), 0))
	end
	-- Recinto de la cantera: valla baja y cartel.
	Props.fence(camp, plaza(-64, 14), plaza(-64, 52), false)
	Props.fence(camp, plaza(-64, 12), plaza(-28, 12), true)
	sign(camp, CFrame.lookAt(plaza(-46, 10) + V(0, 6, 0), plaza(-46, 40) + V(0, 6, 0)) * south, 12, 2.6, "CANTERA", RGB(196, 120, 60))
	for _, x in { -51.5, -40.5 } do
		box(camp, 0.9, 6, 0.9, C(plaza(x, 10) + V(0, 3, 0)), BEAM, SOLID)
	end
	-- Postes con flechas hacia cada mina (con nombre y número).
	local function compass(to)
		local d = flat(to - O)
		if math.abs(d.X) > math.abs(d.Z) then
			return if d.X > 0 then "E" else "W"
		end
		return if d.Z > 0 then "S" else "N"
	end
	local arrows = {}
	for _, m in Bosque.MINES do
		table.insert(arrows, { m.id .. " " .. m.name, compass(m.mouth) })
	end
	Props.signpost(camp, plaza(16, 40), arrows)
	-- Cajas, sacos y barriles para que se note que es un campamento minero.
	Props.crate(camp, C(plaza(12, -10)), 3.4, RGB(150, 146, 140))
	Props.crate(camp, C(plaza(15.6, -8)), 2.8)
	Props.sack(camp, C(plaza(12.4, -6)))
	Props.barrel(camp, C(plaza(-12, 8)))
	Props.barrel(camp, C(plaza(-14.8, 6.6)), RGB(96, 130, 140))
	Props.log(camp, C(plaza(-24, -20)) * A(0, math.rad(30), 0), 9)
	Props.log(camp, C(plaza(24, -22)) * A(0, math.rad(-30), 0), 9)
	-- Aparición: losa de piedra mirando a la primera roca de la cantera.
	local first = Bosque.QUARRY[1]
	local at = CFrame.lookAt(Bosque.SPAWN, V(first.X, Bosque.SPAWN.Y, first.Z)) -- mirando a la primera roca
	Props.masonry(camp, at * C(0, -0.5, 0), 13, 1, 13, 1, 3.2)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "AparicionBosque"
	spawn.Anchored = true
	spawn.Size = V(11, 0.6, 11)
	spawn.CFrame = at * C(0, 0.5, 0)
	spawn.Color = RGB(182, 174, 160)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Neutral = true
	spawn.Duration = 0
	spawn:SetAttribute("Mira", Bosque.QUARRY[1])
	spawn.Parent = camp
	return camp
end

------------------------------------------------------------------ ÁRBOLES Y MATAS
-- ¿Sitio ocupado? Campamento, montañas, bocas, caminos, lago, campamentos de bichos y borde.
function Bosque.blocked(p, margin)
	if dist2(p, O) < 150 then
		return true
	end
	for _, m in Bosque.MINES do
		if dist2(p, m.peak) < m.r + 24 + margin or dist2(p, m.mouth) < 42 then
			return true
		end
		if segDist(p, O, m.mouth) < 14 + margin then
			return true
		end
	end
	for _, g in Bosque.GATES do
		if segDist(p, O, g.at) < 12 + margin or dist2(p, g.at) < 40 then
			return true
		end
	end
	if segDist(p, O, Bosque.WILD.gate) < 12 + margin then
		return true
	end
	for _, camp in Bosque.PVE do
		if dist2(p, camp.at) < Bosque.PVE_RADIUS * 0.55 then
			return true
		end
	end
	if dist2(p, Bosque.LAKE.at) < Bosque.LAKE.r + 14 then
		return true
	end
	return math.abs(p.X - O.X) > Bosque.HALF - 70 or math.abs(p.Z - O.Z) > Bosque.HALF - 70
end

function Bosque.plants(parent, Props)
	local woods = group(parent, "Arboleda")
	local rng = Random.new(1024)
	local blocked = Bosque.blocked
	local trees, bushes, tufts = 0, 0, 0
	local groves = {}
	for _ = 1, 28 do
		table.insert(groves, O + V(rng:NextNumber(-Bosque.HALF + 90, Bosque.HALF - 90), 0, rng:NextNumber(-Bosque.HALF + 90, Bosque.HALF - 90)))
	end
	for i = 1, 1800 do
		local p = O + V(rng:NextNumber(-Bosque.HALF + 60, Bosque.HALF - 60), 0, rng:NextNumber(-Bosque.HALF + 60, Bosque.HALF - 60))
		if i % 3 ~= 0 then -- dos de cada tres, en bosquecillos: así hay claros y espesuras
			local c = groves[rng:NextInteger(1, #groves)]
			p = c + V(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * rng:NextNumber(0, 46)
		end
		if trees < 260 and not blocked(p, 6) then
			local kind = if rng:NextNumber() < 0.55 then "pine" else "oak"
			if Props.plant(kind, woods, p, rng, rng:NextNumber(1.1, 1.6)) then
				trees += 1
			end
		end
		if i % 60 == 0 then
			task.wait()
		end
	end
	-- Muro de pinos junto a las lomas del borde.
	for s = -Bosque.HALF + 80, Bosque.HALF - 80, 36 do
		for _, edge in { V(s, 0, -Bosque.HALF + 66), V(s, 0, Bosque.HALF - 66), V(-Bosque.HALF + 66, 0, s), V(Bosque.HALF - 66, 0, s) } do
			local p = O + edge + V(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6))
			local near = false
			for _, g in Bosque.GATES do
				near = near or dist2(p, g.at) < 50
			end
			if not near and Props.plant("pine", woods, p, rng, rng:NextNumber(1.3, 1.8)) then
				trees += 1
			end
		end
		task.wait()
	end
	-- Arbustos y matas con flores a los lados de los caminos (sin estorbar).
	for _ = 1, 500 do
		local p = O + V(rng:NextNumber(-Bosque.HALF + 70, Bosque.HALF - 70), 0, rng:NextNumber(-Bosque.HALF + 70, Bosque.HALF - 70))
		if not blocked(p, 2) then
			if bushes < 90 and rng:NextNumber() < 0.5 then
				if Props.plant("bush", woods, p, rng) then
					bushes += 1
				end
			elseif tufts < 70 then
				local colors = { RGB(250, 220, 90), RGB(236, 120, 150), RGB(240, 240, 250) }
				if Props.plant("tuft", woods, p, rng, colors[rng:NextInteger(1, 3)]) then
					tufts += 1
				end
			end
		end
	end
	return trees, bushes, tufts
end

------------------------------------------------------------------ BOSQUE SALVAJE (PvE) Y TALLER DE BRAINBOTS
function Bosque.wild(parent)
	local m = group(parent, "BosqueSalvaje")
	-- Suelo de hojas: se nota el cambio sin paredes.
	local w = Bosque.WILD
	terrain:FillCylinder(C(w.at.X, G - 2, w.at.Z), 4, w.r, Enum.Material.LeafyGrass)
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, RGB(86, 128, 62))
	local out = flat(w.gate - O).Unit
	local from = O + out * 92
	local len = dist2(from, w.gate)
	terrain:FillBlock(CFrame.lookAt(V((from.X + w.gate.X) / 2, G - 2, (from.Z + w.gate.Z) / 2), V(w.gate.X, G - 2, w.gate.Z)), V(12, 4, len + 12), Enum.Material.Ground)
	-- Arco de troncos con cartel.
	local cf = CFrame.lookAt(w.gate, w.gate - out) -- frente hacia el campamento
	for _, x in { -8, 8 } do
		for k = 0, 3 do
			box(m, 2.6, 3.4, 2.6, cf * C(x, 1.7 + k * 3.4, 0) * A(0, math.rad(k * 20), 0), if k % 2 == 0 then RGB(110, 80, 56) else RGB(92, 66, 46), SOLID)
		end
	end
	for k = -3, 3 do
		box(m, 2.6, 2.4, 2.8, cf * C(k * 2.6, 14.6 + (3 - math.abs(k)) * 0.4, 0), if k % 2 == 0 then RGB(110, 80, 56) else RGB(92, 66, 46), SOLID)
	end
	sign(m, cf * C(0, 19, -0.6), 18, 3, "BOSQUE SALVAJE", RGB(70, 110, 60))
	sign(m, cf * C(0, 16.6, -1.4), 14, 1.8, "¡Cuidado, bichos! Ve con tu Brainbot", RGB(150, 60, 40))
	-- Marcas de cada campamento de bichos (invisibles) y un claro de piedras alrededor.
	for _, camp in Bosque.PVE do
		local mark = box(m, 4, 1, 4, C(camp.at + V(0, 0.5, 0)), RGB(0, 0, 0), { Name = "PveCamp_" .. camp.id, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
		mark:SetAttribute("Camp", camp.id)
		mark:SetAttribute("Radius", Bosque.PVE_RADIUS)
		CollectionService:AddTag(mark, "PveCamp")
	end
	return m
end

-- Taller de Brainbots en el campamento (BrainbotService abre su tienda con el aviso).
function Bosque.taller(parent, cf)
	local m = group(parent, "TallerBrainbots")
	local wall, roof, steel = RGB(120, 110, 100), RGB(70, 96, 130), RGB(110, 116, 128)
	box(m, 22, 1, 16, cf * C(0, 0.5, 0), dark(wall, 0.2), SOLID)
	box(m, 22, 10, 1.2, cf * C(0, 5.5, 7.4), wall, SOLID)
	for _, x in { -10.4, 10.4 } do
		box(m, 1.2, 10, 16, cf * C(x, 5.5, 0), wall, SOLID)
	end
	for k = 0, 4 do -- tejado en escalones
		box(m, 24 - k * 3, 1, 18, cf * C(0, 10.5 + k, 0), if k % 2 == 0 then roof else light(roof, 0.08), SOLID)
	end
	-- Puerta de garaje a rayas y un Brainbot de cubos de muestra.
	for k = 0, 3 do
		box(m, 9, 0.8, 0.4, cf * C(0, 8.2 + k * 0.4, -7.6), if k % 2 == 0 then RGB(240, 190, 50) else RGB(40, 40, 44), SOFT)
	end
	local bot = cf * C(-5, 1, -2)
	box(m, 3, 3.4, 2.4, bot * C(0, 3.4, 0), RGB(90, 220, 255))
	box(m, 2.4, 2, 2, bot * C(0, 6.1, 0), RGB(200, 210, 220))
	box(m, 1.8, 0.5, 0.3, bot * C(0, 6.2, -1.05), RGB(40, 230, 255), { Material = Enum.Material.Neon })
	for _, x in { -0.8, 0.8 } do
		box(m, 1, 2, 1, bot * C(x, 1, 0), steel)
		box(m, 0.9, 2.6, 0.9, bot * C(x * 2.3, 3.4, 0), steel)
	end
	box(m, 0.3, 1.4, 0.3, bot * C(0, 7.8, 0), steel)
	box(m, 0.6, 0.6, 0.6, bot * C(0, 8.7, 0), RGB(255, 90, 80), { Material = Enum.Material.Neon })
	local counter = box(m, 8, 3.4, 2.4, cf * C(4, 1.7 + 1, -4), RGB(80, 84, 96), { Name = "MostradorBrainbots", CanCollide = true })
	box(m, 8.6, 0.5, 3, cf * C(4, 4.65, -4), light(steel, 0.12), SOLID)
	prompt(counter, "Abrir taller", "Brainbots", 16)
	CollectionService:AddTag(counter, "BrainbotTaller")
	sign(m, cf * C(0, 13.6, -9.2), 16, 3, "BRAINBOTS", RGB(50, 60, 80), RGB(90, 220, 255))
	return m
end

------------------------------------------------------------------ DETALLE (cubos pequeños)
-- Encargo de Josemi (19-12): que nada se vea vacío ni plano. Todo son cubos pequeños, como los
-- taladros y los robots, pero contados: sin colisión, sin sombra y agrupados por zonas para
-- que el streaming los cargue y descargue por trozos.
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { terrain }

local function groundY(x, z)
	local hit = Workspace:Raycast(V(x, G + 300, z), V(0, -400, 0), terrainOnly)
	return hit and hit.Position.Y, hit and hit.Normal, hit and hit.Material
end

local PEBBLE = { RGB(150, 146, 138), RGB(128, 124, 118), RGB(170, 164, 152), RGB(116, 112, 108) }

-- Piedrecitas: 2 o 3 cubos de tamaños distintos, el de arriba más claro.
local function pebbles(m, pos, rng, k)
	k = k or 1
	local n = rng:NextInteger(2, 3)
	for i = 1, n do
		local sz = rng:NextNumber(0.7, 1.6) * k
		local off = V(rng:NextNumber(-1.4, 1.4), 0, rng:NextNumber(-1.4, 1.4)) * k
		local color = PEBBLE[rng:NextInteger(1, #PEBBLE)]
		box(m, sz, sz * 0.7, sz, C(pos + off + V(0, sz * 0.3, 0)) * A(0, math.rad(rng:NextInteger(0, 8) * 11), 0), if i == 1 then light(color, 0.06) else color, SOFT)
	end
end

-- Seta de bosque: pie claro, sombrero rojo con motas blancas (5 cubos).
local function mushroom(m, pos, rng)
	local h = rng:NextNumber(1, 1.8)
	local cap = if rng:NextNumber() < 0.7 then RGB(214, 64, 56) else RGB(190, 140, 90)
	box(m, 0.6, h, 0.6, C(pos + V(0, h / 2, 0)), RGB(240, 232, 214), SOFT)
	box(m, 2, 0.6, 2, C(pos + V(0, h + 0.2, 0)), cap, SOFT)
	box(m, 1.3, 0.5, 1.3, C(pos + V(0, h + 0.65, 0)), light(cap, 0.08), SOFT)
	box(m, 0.35, 0.2, 0.35, C(pos + V(0.5, h + 0.95, 0.2)), RGB(250, 246, 236), SOFT)
	box(m, 0.35, 0.2, 0.35, C(pos + V(-0.4, h + 0.95, -0.3)), RGB(250, 246, 236), SOFT)
end

-- Farolillo de camino sin luz (solo neón): marca el camino de noche sin gastar luces.
local function waypost(m, pos, color)
	box(m, 1.6, 0.5, 1.6, C(pos + V(0, 0.25, 0)), PEBBLE[2], SOFT)
	box(m, 0.7, 5, 0.7, C(pos + V(0, 2.9, 0)), BEAM, SOFT)
	box(m, 1.2, 0.3, 1.2, C(pos + V(0, 5.5, 0)), RGB(70, 70, 76), SOFT)
	box(m, 0.9, 1, 0.9, C(pos + V(0, 6.15, 0)), RGB(255, 220, 140), { Material = Enum.Material.Neon, CastShadow = false })
	box(m, 1.2, 0.3, 1.2, C(pos + V(0, 6.8, 0)), RGB(70, 70, 76), SOFT)
	-- Franja del color de la mina a la que lleva el camino.
	box(m, 0.8, 0.6, 0.8, C(pos + V(0, 4.4, 0)), color, SOFT)
end

-- Bordes de los caminos: piedras a los lados y un farolillo cada tanto.
function Bosque.paths(parent)
	local rng = Random.new(77)
	local folder = group(parent, "Caminos")
	local routes = {}
	for _, m in Bosque.MINES do
		local out = flat(O - m.mouth).Unit
		table.insert(routes, { from = O - out * 92, to = m.mouth + out * 16, width = 16, color = m.color })
	end
	for _, g in Bosque.GATES do
		local out = flat(O - g.at).Unit
		table.insert(routes, { from = O - out * 92, to = g.at + out * 14, width = 12, color = g.color })
	end
	for r, route in routes do
		local m = group(folder, "Camino" .. r)
		local dir = flat(route.to - route.from)
		local len = dir.Magnitude
		dir = dir.Unit
		local side = V(-dir.Z, 0, dir.X)
		local step = 0
		for d = 4, len - 4, 5 do
			step += 1
			for _, s in { -1, 1 } do
				local at = route.from + dir * (d + rng:NextNumber(-1.5, 1.5)) + side * s * (route.width / 2 + rng:NextNumber(0.5, 2.5))
				local y = groundY(at.X, at.Z)
				if y and rng:NextNumber() < 0.8 then
					pebbles(m, V(at.X, y, at.Z), rng, rng:NextNumber(0.8, 1.3))
				end
				if step % 10 == 5 and s == 1 then
					local post = route.from + dir * d + side * (route.width / 2 + 3)
					local py = groundY(post.X, post.Z)
					if py then
						waypost(m, V(post.X, py, post.Z), route.color)
					end
				end
			end
		end
		task.wait()
	end
	return folder
end

-- Ladera de cada montaña: peñascos y pinos sobre el terreno, y piedras sueltas al pie.
function Bosque.slopes(parent, Props)
	local rng = Random.new(512)
	local folder = group(parent, "Laderas")
	for _, mine in Bosque.MINES do
		local m = group(folder, "Ladera" .. mine.id)
		local out = flat(O - mine.mouth).Unit
		local placed = 0
		for _ = 1, 160 do
			local angle = rng:NextNumber(0, math.pi * 2)
			local r = mine.r * rng:NextNumber(0.45, 1.05)
			local x, z = mine.peak.X + math.cos(angle) * r, mine.peak.Z + math.sin(angle) * r
			local y, normal = groundY(x, z)
			local nearMouth = (flat(V(x, 0, z) - mine.mouth) - out * -10).Magnitude < 34
			if y and normal and not nearMouth and y < G + mine.h * 0.6 then
				local p = V(x, y - 0.6, z)
				if normal.Y > 0.82 and rng:NextNumber() < 0.45 then
					if Props.plant("pine", m, p, rng, rng:NextNumber(0.9, 1.3)) then
						placed += 1
					end
				else
					Props.boulder(m, p, rng, rng:NextNumber(3, 7))
					placed += 1
				end
			end
			if placed >= 46 then
				break
			end
		end
		-- Cascajo al pie, alrededor de la boca.
		for _ = 1, 14 do
			local a = rng:NextNumber(-1.2, 1.2)
			local at = mine.mouth + (CFrame.Angles(0, a, 0) * (-out)) * rng:NextNumber(6, 22)
			local y = groundY(at.X, at.Z)
			if y then
				pebbles(m, V(at.X, y, at.Z), rng, rng:NextNumber(1, 1.8))
			end
		end
		task.wait()
	end
	return folder
end

-- Suelo del bosque: matas con flores, setas, piedrecitas, tocones y troncos caídos.
function Bosque.floor(parent, Props, blocked)
	local rng = Random.new(2048)
	local folder = group(parent, "Suelo")
	-- En cuadrados de 128 studs: cada uno es un modelo (el streaming carga trozos).
	local cells = {}
	local function cell(p)
		local key = math.floor((p.X - O.X) / 128) .. "_" .. math.floor((p.Z - O.Z) / 128)
		local m = cells[key]
		if not m then
			m = group(folder, "Trozo" .. key)
			cells[key] = m
		end
		return m
	end
	local counts = { flores = 0, setas = 0, piedras = 0, tocones = 0, troncos = 0 }
	local colors = { RGB(250, 220, 90), RGB(236, 120, 150), RGB(240, 240, 250), RGB(150, 120, 230) }
	for i = 1, 1600 do
		local p = O + V(rng:NextNumber(-Bosque.HALF + 70, Bosque.HALF - 70), 0, rng:NextNumber(-Bosque.HALF + 70, Bosque.HALF - 70))
		if not blocked(p, 1) then
			local roll = rng:NextNumber()
			local m = cell(p)
			if roll < 0.34 and counts.flores < 200 then
				if Props.plant("tuft", m, p, rng, if rng:NextNumber() < 0.7 then colors[rng:NextInteger(1, #colors)] else nil) then
					counts.flores += 1
				end
			elseif roll < 0.62 and counts.piedras < 220 then
				pebbles(m, p, rng, rng:NextNumber(0.8, 1.5))
				counts.piedras += 1
			elseif roll < 0.82 and counts.setas < 90 then
				for _ = 1, rng:NextInteger(1, 3) do
					mushroom(m, p + V(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), rng)
				end
				counts.setas += 1
			elseif roll < 0.93 and counts.tocones < 40 then
				if Props.plant("stump", m, p, rng) then
					counts.tocones += 1
				end
			elseif counts.troncos < 26 then
				if Props.plant("log", m, p, rng) then
					counts.troncos += 1
				end
			end
		end
		if i % 100 == 0 then
			task.wait()
		end
	end
	return counts
end

-- El Roble Abuelo: tronco con raíces, ramas y una copa de cubos de 3-4 studs en capas.
function Bosque.grandOak(parent, base)
	local m = group(parent, "RobleAbuelo")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- se ve desde todo el bosque
	local rng = Random.new(1931)
	local bark, barkDark = RGB(110, 80, 56), RGB(84, 60, 42)
	local leaves = { RGB(84, 140, 64), RGB(98, 156, 72), RGB(72, 124, 58), RGB(112, 168, 80), RGB(128, 176, 86) }
	-- Raíces que salen del tronco.
	for k = 0, 7 do
		local a = math.rad(k * 45 + 10)
		local dir = V(math.cos(a), 0, math.sin(a))
		for j = 0, 2 do
			local sz = 3.4 - j * 0.9
			box(m, sz, sz * 0.8, sz, C(base + dir * (5.5 + j * 2.6) + V(0, sz * 0.35, 0)), if j % 2 == 0 then bark else barkDark, SOLID)
		end
	end
	-- Tronco por anillos de cubos (cada anillo un poco girado).
	local height = 30
	for y = 0, height, 3 do
		local w = 9 - y * 0.08
		local cf = C(base + V(0, y + 1.5, 0)) * A(0, math.rad(y * 3), 0)
		box(m, w, 3.1, w, cf, if (y / 3) % 2 == 0 then bark else light(bark, 0.05), SOLID)
		box(m, w + 0.8, 1.2, w * 0.5, cf * C(0, -0.6, 0), barkDark)
	end
	-- Ramas gruesas hacia fuera, cada una con su racimo de hojas.
	local clusters = {}
	for k = 0, 5 do
		local a = math.rad(k * 60 + 25)
		local dir = V(math.cos(a), 0, math.sin(a))
		local start = base + V(0, 22 + (k % 3) * 3, 0)
		for j = 1, 4 do
			box(m, 2.6, 2.6, 2.6, C(start + dir * j * 2.6 + V(0, j * 1.4, 0)), if j % 2 == 0 then bark else barkDark)
		end
		table.insert(clusters, start + dir * 14 + V(0, 8, 0))
	end
	table.insert(clusters, base + V(0, height + 10, 0))
	table.insert(clusters, base + V(4, height + 16, -3))
	-- Copa: cada racimo es una nube de cubos de 3-4 studs; abajo más oscuros, arriba más claros.
	for _, center in clusters do
		for _ = 1, 22 do
			local off = V(rng:NextNumber(-8, 8), rng:NextNumber(-4, 5), rng:NextNumber(-8, 8))
			if off.Magnitude < 10 then
				local sz = rng:NextInteger(3, 5)
				local shade = leaves[rng:NextInteger(1, #leaves)]
				local tone = if off.Y < -1 then dark(shade, 0.12) elseif off.Y > 2.5 then light(shade, 0.08) else shade
				local part = box(m, sz, sz, sz, C(center + off), tone, SOFT)
				part:SetAttribute("Pivot", base)
				part:SetAttribute("Sway", 0.5)
				part:AddTag("Sway")
			end
		end
	end
	-- Hojas caídas y unas flores al pie.
	for _ = 1, 16 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(9, 16)
		box(m, 1.2, 0.2, 1.2, C(base + V(math.cos(a) * r, 0.1, math.sin(a) * r)) * A(0, a, 0), leaves[rng:NextInteger(1, #leaves)], SOFT)
	end
	return m
end

-- Más vida en el campamento: hoguera, tiendas, leña, vagoneta con mineral y macetas.
function Bosque.campDetail(camp, Props)
	local rng = Random.new(808)
	local m = group(camp, "Detalle")
	-- Hoguera con piedras, troncos y llamas de cubos (una luz cálida).
	local fire = plaza(-20, 40)
	fire = V(fire.X, G, fire.Z)
	for k = 0, 9 do
		local a = math.rad(k * 36)
		box(m, 1.4, 1, 1.4, C(fire + V(math.cos(a) * 3, 0.5, math.sin(a) * 3)) * A(0, a, 0), PEBBLE[k % 4 + 1], SOLID)
	end
	for k = 0, 2 do
		box(m, 4.6, 0.9, 0.9, C(fire + V(0, 0.7, 0)) * A(0, math.rad(k * 60), 0), RGB(96, 66, 44))
	end
	local flames = { { 1.6, 1.4, RGB(255, 140, 40) }, { 1.1, 2.4, RGB(255, 190, 60) }, { 0.6, 3.2, RGB(255, 236, 140) } }
	local core
	for _, f in flames do
		core = box(m, f[1], f[1] * 1.2, f[1], C(fire + V(0, f[2], 0)) * A(0, math.rad(45), 0), f[3], { Material = Enum.Material.Neon, CastShadow = false })
	end
	local glow = Instance.new("PointLight")
	glow.Range = 20
	glow.Brightness = 1.4
	glow.Color = RGB(255, 170, 90)
	glow.Shadows = false
	glow.Parent = core
	for k = 0, 2 do -- troncos para sentarse
		local a = math.rad(30 + k * 120)
		Props.log(m, C(fire + V(math.cos(a) * 8, 0, math.sin(a) * 8)) * A(0, -a + math.pi / 2, 0), 6)
	end
	-- Dos tiendas de lona de cubos.
	for i, spot in { { 30, 50, 200 }, { 44, 40, 160 } } do
		local at = plaza(spot[1], spot[2])
		local cf = C(V(at.X, G, at.Z)) * A(0, math.rad(spot[3]), 0)
		local cloth = if i == 1 then RGB(196, 120, 70) else RGB(90, 140, 120)
		for k = 0, 4 do
			local w = 9 - k * 1.8
			box(m, w, 1.2, 8, cf * C(0, 0.6 + k * 1.2, 0), if k % 2 == 0 then cloth else light(cloth, 0.08), SOLID)
		end
		box(m, 2.4, 3, 0.3, cf * C(0, 1.5, -4.05), dark(cloth, 0.45), SOFT)
		box(m, 0.4, 7.4, 0.4, cf * C(0, 3.7, -4.3), BEAM, SOFT)
	end
	-- Pila de leña.
	local pile = plaza(-28, -40)
	for row = 0, 2 do
		for k = 0, 3 - row do
			box(m, 1.2, 1.2, 5, C(V(pile.X + (k - (3 - row) / 2) * 1.3, G + 0.6 + row * 1.15, pile.Z)), if (k + row) % 2 == 0 then RGB(120, 86, 58) else RGB(146, 108, 72), SOLID)
		end
	end
	-- Vagoneta con mineral junto a Don Bellota.
	local cart = plaza(64, 30)
	local cf = C(V(cart.X, G, cart.Z)) * A(0, math.rad(20), 0)
	box(m, 5, 2.6, 3.4, cf * C(0, 2.1, 0), RGB(90, 92, 100), SOLID)
	box(m, 5.4, 0.4, 3.8, cf * C(0, 3.5, 0), RGB(120, 122, 130))
	for k, col in { RGB(206, 168, 74), RGB(196, 118, 78), RGB(176, 72, 255), RGB(60, 150, 255) } do
		box(m, 1.4, 1.4, 1.4, cf * C(-1.6 + (k - 1) * 1.1, 3.9 + (k % 2) * 0.3, (k % 2 - 0.5) * 1.2), col, SOFT)
	end
	for _, x in { -1.6, 1.6 } do
		for _, z in { -1.8, 1.8 } do
			box(m, 1.2, 1.2, 0.5, cf * C(x, 0.6, z), RGB(40, 40, 44), SOFT)
		end
	end
	-- Macetas, bancos y cajas repartidos por el borde de la explanada.
	for k = 0, 11 do
		local a = math.rad(k * 30 + 8)
		local at = O + V(math.cos(a) * 84, 0, math.sin(a) * 84)
		if k % 3 == 0 then
			Props.pot(m, C(at), if k % 2 == 0 then RGB(216, 150, 120) else RGB(228, 206, 150))
		elseif k % 3 == 1 then
			pebbles(m, at, rng, 1.4)
		else
			Props.crate(m, C(at) * A(0, a, 0), 2.6, RGB(150, 146, 140))
		end
	end
	Props.bench(m, CFrame.lookAt(V(fire.X + 10, G, fire.Z - 6), V(fire.X, G, fire.Z)))
	return m
end

------------------------------------------------------------------ TODO
function Bosque.build()
	local Props = require(script.Parent.MapProps)
	local QuestNpcs = require(script.Parent.QuestNpcs)
	local map = Workspace:FindFirstChild("Map")
	assert(map, "Falta Workspace.Map: hornea antes el mapa (MapService.build)")
	local old = map:FindFirstChild("Bosque")
	if old then
		old:Destroy()
	end
	-- Borra el terreno del bosque de antes (solo su cuadrado).
	local size = Bosque.HALF * 2 + 160
	terrain:FillBlock(C(O.X, G + 100, O.Z), V(size, 260, size), Enum.Material.Air)
	task.wait()
	Bosque.terrain()
	local root = Instance.new("Model")
	root.Name = "Bosque"
	root:SetAttribute("Region", 1)
	root:SetAttribute("Origin", O)
	root:SetAttribute("Half", Bosque.HALF)
	root.Parent = map
	Bosque.camp(root, Props, QuestNpcs)
	local mines = group(root, "Minas")
	for _, m in Bosque.MINES do
		mouth(mines, m)
	end
	local gates = group(root, "Tuneles")
	for _, g in Bosque.GATES do
		gate(gates, g)
	end
	exits(root, map)
	Bosque.wild(root)
	local camp = root:FindFirstChild("Campamento")
	Bosque.taller(camp, CFrame.lookAt(plaza(84, -40), plaza(0, -40)))
	-- Aparición segura del PvE: donde se aparece (al caer, vuelves al campamento con todo).
	local safe = box(camp, 6, 1, 6, C(Bosque.SPAWN + V(0, 0.5, 0)), RGB(0, 0, 0), { Name = "PveSeguro", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	safe:SetAttribute("Region", "bosque")
	CollectionService:AddTag(safe, "PveSafeSpawn")
	Bosque.campDetail(camp, Props)
	local trees, bushes, tufts = Bosque.plants(root, Props)
	Bosque.paths(root)
	Bosque.slopes(root, Props)
	local floor = Bosque.floor(root, Props, Bosque.blocked)
	-- La aparición de la plaza se apaga: se aparece en el bosque.
	local plazaModel = map:FindFirstChild("Plaza")
	local old = plazaModel and plazaModel:FindFirstChildOfClass("SpawnLocation")
	if old then
		old.Enabled = false
	end
	local parts = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	return string.format("Bosque: %d piezas (%d árboles, %d arbustos, %d matas; suelo: %d flores, %d piedras, %d setas, %d tocones, %d troncos)",
		parts, trees, bushes, tufts, floor.flores, floor.piedras, floor.setas, floor.tocones, floor.troncos)
end

return Bosque
