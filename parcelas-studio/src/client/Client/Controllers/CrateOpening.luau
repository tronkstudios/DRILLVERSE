-- Apertura de las cajas de robot (Chatarra, Engranajes, Estelar) y de los robots que regala un
-- personaje. El servidor ya ha decidido y guardado el robot: aquí solo se dibuja.
--   1. Cae una caja 3D y tiembla cada vez más. Por la tapa se escapa una luz que sube de color
--      solo por las rarezas que esa caja puede dar, hasta la de verdad (nunca promete de más).
--   2. Salta la tapa: destello, rayos y confeti del color de la rareza, sonido y vibración.
--   3. Sale el robot sobre una peana de luz y se lee lo que vale: rareza, cuánto pica, qué hace.
--      Legendario y mítico tienen escena propia (tabla SCENE, 2,4 s): se apaga la caja, dos ojos se
--      encienden en la silueta, las paredes caen a destiempo, el robot se despliega, salta, aterriza
--      con peso y usa su herramienta. Su melodía acaba justo cuando aparece el nombre.
--   4. Se cierra al tocar la tarjeta o sola al rato. Tocar antes salta el suspense.
-- Cada rareza añade capas (tabla FX). Con movimiento reducido: sin temblor, destello ni confeti.
-- Con la guía de los primeros minutos (GuiaNino) sale pequeña, a un lado y breve.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local Miners = require(Shared.Config.Miners)
local IconosTexto = require(Shared.IconosTexto)
local Firmas = require(Shared.Firmas)
local Ui = require(script.Parent.Ui)
local EscenaRobot = require(script.Parent.EscenaRobot)
local Juice = require(script.Parent.Juice)
local Motion = require(script.Parent.Motion)
local RockFeel = require(script.Parent.RockFeel)
local SoundController = require(script.Parent.SoundController)

local CrateOpening = {}

local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local WHITE, GOLD = Color3.new(1, 1, 1), RGB(255, 214, 90)
local CENTER = Enum.TextXAlignment.Center
local WIDTH, HEIGHT = 360, 454
local VIEW = Vector2.new(340, 230)
local MIDDLE = UDim2.fromOffset(WIDTH / 2, 160) -- centro del robot dentro de la tarjeta
-- Mientras tiembla, la caja llena la tarjeta; al abrirse sube y deja sitio a los textos.
local BIG_VIEW, BIG_MIDDLE = Vector2.new(340, 380), UDim2.fromOffset(WIDTH / 2, 244)
local CRATE_EYE = CFrame.lookAt(Vector3.new(4.2, 3.6, -12.4), Vector3.new(0, 0.1, 0))
local ROBOT_EYE = CFrame.lookAt(Vector3.new(3.1, 2.4, -9.4), Vector3.new(0, -0.15, 0))

------------------------------------------------------------------ AJUSTES
-- Por orden de rareza (común ... mítico):
--   breath   = s de silencio con la caja a punto de reventar
--   hold     = s a la vista después de abrirse (tocar cierra antes)
--   confetti = trocitos; rays = opacidad de los rayos; wash = opacidad del color a toda pantalla
--   dim      = opacidad del fondo oscuro (solo legendario y mítico, para que signifique algo)
local FX = {
	{ breath = 0.08, hold = 2.6, confetti = 16, rays = 0.4, wash = 0, dim = 0 },
	{ breath = 0.1, hold = 2.8, confetti = 20, rays = 0.46, wash = 0, dim = 0 },
	{ breath = 0.18, hold = 3.2, confetti = 28, rays = 0.56, wash = 0, dim = 0 },
	{ breath = 0.32, hold = 3.8, confetti = 38, rays = 0.68, wash = 0.35, dim = 0 },
	{ breath = 0.45, hold = 4.8, confetti = 50, rays = 0.8, wash = 0.45, dim = 0.45 },
	{ breath = 0.6, hold = 6, confetti = 64, rays = 0.9, wash = 0.5, dim = 0.55 },
}
local DROP = 0.32          -- s que tarda en caer la caja
local BEAT = 0.23          -- s de cada sacudida
local FIRST_BEATS = 3      -- sacudidas con la luz del primer peldaño
local RUNG_BEATS = 2       -- sacudidas de más por cada rareza que sube
local POP = 0.5            -- s de la tapa volando y el robot saliendo
local COMPACT_HOLD = 1.6
local CLOSE_DELAY = 0.35   -- s tras abrirse antes de que un toque cierre (evita cerrar sin querer)
local FLOOR = -1.87         -- donde pisa el robot (encima de la peana)
local INSIDE = -1.5         -- suelo de la caja por dentro
local RIM = 0.72            -- borde de la caja
-- Escena de legendario y mítico, en segundos. Con la caída y una sacudida por peldaño no pasa de 4 s.
local SCENE = { off = 0.35, eyes = 0.5, plates = 0.45, jump = 0.5, work = 0.6 }
local RESOLVE = { [5] = 0.65, [6] = 0.86 } -- s desde que empieza su melodía (Firmas) hasta la última nota
local RESOLVE_RAINBOW = 0.32               -- Arcoíris lleva una escala delante
local MAX_QUEUE_HURRY = 1  -- con más en cola que esto, todo va más deprisa

local gui, queue, busy = nil, {}, false

------------------------------------------------------------------ LO QUE VALE
-- Peldaños de luz: las rarezas que puede dar la caja, de menos a más, hasta la que ha tocado.
function CrateOpening.rungs(crateId, rarityKey)
	local crate = Quests.CRATES[crateId]
	local rungs = {}
	if crate then
		for _, key in Miners.RARITY_ORDER do
			if crate.odds[key] and Miners.RARITY[key].order < Miners.RARITY[rarityKey].order then
				table.insert(rungs, key)
			end
		end
	end
	table.insert(rungs, rarityKey)
	return rungs
end

-- Cuántos Minibots (el primer robot del juego) hacen falta para picar lo mismo por segundo, al
-- mismo nivel. Misma cuenta que Formulas.minerPower entre los segundos por golpe.
local function perSecond(def)
	local mutation = def.mutation and Miners.MUTATIONS[def.mutation].mult or 1
	return Miners.RARITY[def.rarity].mult * Miners.ROLES[def.role].power * mutation / def.interval
end
function CrateOpening.minibots(robotId)
	return perSecond(Miners.byId[robotId]) / perSecond(Miners.byId.Minibot)
end

-- Probabilidad real, solo si la manda el servidor (en %). Nunca se inventa aquí.
local function chanceText(chance)
	if type(chance) ~= "number" or chance ~= chance or chance <= 0 or chance > 100 then
		return ""
	end
	local text = string.format(if chance >= 10 then "%.0f" elseif chance >= 1 then "%.1f" else "%.2f", chance)
	return " · " .. string.gsub(text, "%.", ",") .. " %"
end

local function abilityText(def)
	local role = Miners.ROLES[def.role]
	if role.bonus then
		return role.name .. ": " .. string.format(role.text, role.bonus[def.rarity])
	end
	return role.name .. ": " .. role.text
end

------------------------------------------------------------------ LA CAJA EN 3D
local function block(parent, size, cf, color, material)
	return Ui.make("Part", parent, {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Size = size, CFrame = cf, Color = color,
		Material = material or Enum.Material.SmoothPlastic, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
	})
end

local at = CFrame.new
-- Dibujo del frente: cada caja se reconoce por el suyo.
local function emblem(parent, crateId, dark, steel)
	if crateId == "Estelar" then
		for _, turn in { 0, 45 } do
			block(parent, Vector3.new(0.95, 0.95, 0.12), at(0, -0.6, -1.68) * CFrame.Angles(0, 0, math.rad(turn)), RGB(255, 240, 150), Enum.Material.Neon)
		end
	elseif crateId == "Engranajes" then
		for turn = 0, 135, 45 do
			block(parent, Vector3.new(1.5, 0.36, 0.12), at(0, -0.6, -1.68) * CFrame.Angles(0, 0, math.rad(turn)), GOLD)
		end
		block(parent, Vector3.new(0.5, 0.5, 0.2), at(0, -0.6, -1.7), dark)
	elseif crateId == "Chatarra" then
		for _, turn in { 38, -38 } do
			block(parent, Vector3.new(2.4, 0.34, 0.12), at(0, -0.6, -1.68) * CFrame.Angles(0, 0, math.rad(turn)), steel)
		end
		block(parent, Vector3.new(0.5, 0.5, 0.2), at(0, -0.6, -1.7), GOLD)
	end
end

local function crateColors(color)
	return color:Lerp(Color3.new(0, 0, 0), 0.35), RGB(92, 100, 122)
end

-- La misma caja, hueca y en piezas: suelo y cuatro paredes que giran por abajo (x, z = hacia dónde caen).
local function buildPlates(view, crateId, color)
	local dark, steel = crateColors(color)
	local floor = Ui.make("Model", nil, { Name = "Suelo", WorldPivot = at() })
	block(floor, Vector3.new(4.3, 0.3, 3.5), at(0, -1.65, 0), steel)
	floor.Parent = view
	local plates = {}
	for _, side in { { -1, 0, 0 }, { 1, 0, 0.12 }, { 0, -1, 0.2 }, { 0, 1, 0.32 } } do
		local x, z = side[1], side[2]
		local wall = Ui.make("Model", nil, { Name = "Pared", WorldPivot = at(x * 2, -1.7, z * 1.6) })
		local wide, deep = if x ~= 0 then 0.25 else 3.5, if x ~= 0 then 3.2 else 0.25
		local cx, cz = x * 1.875, z * 1.475
		block(wall, Vector3.new(wide, 2.4, deep), at(cx, -0.5, cz), color)
		for _, y in { -1.1, -0.1 } do
			block(wall, Vector3.new(wide + 0.06, 0.14, deep + 0.06), at(cx, y, cz), dark)
		end
		if x ~= 0 then
			for _, s in { -1, 1 } do
				block(wall, Vector3.new(0.55, 2.5, 0.55), at(x * 1.85, -0.5, s * 1.45), steel)
			end
		elseif z < 0 then
			emblem(wall, crateId, dark, steel)
		end
		wall.Parent = view
		table.insert(plates, { model = wall, hinge = at(x * 2, -1.7, z * 1.6), x = x, z = z, delay = side[3] })
	end
	return plates, floor
end

-- Devuelve cuerpo y tapa (dos modelos con el pivote en el centro de la caja) y la luz de dentro.
local function buildCrate(view, crateId, color)
	local festive = ReplicatedStorage:GetAttribute("NavidadActiva") == true
	local dark, steel = crateColors(color)
	local body = Ui.make("Model", nil, { Name = "Cuerpo", WorldPivot = at() })
	local lid = Ui.make("Model", nil, { Name = "Tapa", WorldPivot = at() })
	block(body, Vector3.new(4, 2.4, 3.2), at(0, -0.5, 0), color)
	for _, y in { -1.1, -0.1 } do -- tablones
		block(body, Vector3.new(4.06, 0.14, 3.26), at(0, y, 0), dark)
	end
	for _, x in { -1, 1 } do -- esquinas de metal
		for _, z in { -1, 1 } do
			block(body, Vector3.new(0.55, 2.5, 0.55), at(x * 1.85, -0.5, z * 1.45), steel)
		end
	end
	block(body, Vector3.new(4.3, 0.3, 3.5), at(0, -1.65, 0), steel)
	emblem(body, crateId, dark, steel)
	block(lid, Vector3.new(4.3, 0.7, 3.5), at(0, 1.1, 0), color:Lerp(WHITE, 0.12))
	block(lid, Vector3.new(4.36, 0.16, 3.56), at(0, 0.82, 0), dark)
	if festive then -- nieve en la tapa y lazo rojo
		block(lid, Vector3.new(4.1, 0.2, 3.3), at(0, 1.5, 0), RGB(245, 250, 255))
		block(lid, Vector3.new(0.6, 0.84, 3.6), at(0, 1.1, 0), RGB(226, 48, 62))
		for _, s in { -1, 1 } do
			block(lid, Vector3.new(0.95, 0.5, 0.4), at(s * 0.5, 1.85, 0) * CFrame.Angles(0, 0, math.rad(s * 22)), RGB(226, 48, 62))
		end
	else
		for _, x in { -1.2, 1.2 } do
			block(lid, Vector3.new(0.4, 0.78, 3.58), at(x, 1.1, 0), steel)
		end
	end
	block(lid, Vector3.new(0.8, 0.8, 0.25), at(0, 0.75, -1.82), GOLD) -- cierre
	local light = block(view, Vector3.new(3.9, 0.1, 3.1), at(0, 0.72, 0), WHITE, Enum.Material.Neon)
	body.Parent, lid.Parent = view, view
	return body, lid, light
end

------------------------------------------------------------------ EFECTOS 2D
local function tween(object, time, goal, style, direction)
	local t = TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

-- Rayos de luz que giran por detrás de la tarjeta.
local function buildRays(parent)
	local holder = Ui.make("Frame", parent, { Name = "Rayos", Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(0.5, 0.5), Position = MIDDLE, BackgroundTransparency = 1, ZIndex = 1 })
	local scale = Ui.make("UIScale", holder, { Scale = 0.3 })
	local rays = {}
	for i = 1, 7 do
		local ray = Ui.make("Frame", holder, {
			Size = UDim2.fromOffset(if i % 2 == 0 then 34 else 58, 620), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Rotation = i * 180 / 7, BackgroundTransparency = 1, BorderSizePixel = 0,
		})
		Ui.make("UIGradient", ray, { Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.25), NumberSequenceKeypoint.new(0.65, 0.25), NumberSequenceKeypoint.new(1, 1),
		}) })
		table.insert(rays, ray)
	end
	local function set(color, opacity, size, time)
		for _, ray in rays do
			ray.BackgroundColor3 = color
			tween(ray, time, { BackgroundTransparency = 1 - opacity })
		end
		tween(scale, time, { Scale = size }, Enum.EasingStyle.Back)
	end
	return holder, set
end

local function confetti(holder, color, count, far)
	for i = 1, count do
		local side = math.random(8, 15)
		local tint = if i % 3 == 0 then GOLD else color:Lerp(WHITE, math.random() * 0.55)
		local bit = Ui.make("Frame", holder, {
			Name = "Confeti", Size = UDim2.fromOffset(side, if i % 2 == 0 then side else side * 0.6), AnchorPoint = Vector2.new(0.5, 0.5), Position = MIDDLE,
			BackgroundColor3 = tint, BorderSizePixel = 0, Rotation = math.random(0, 90), ZIndex = 12,
		})
		local angle, reach = math.random() * math.pi * 2, far * (0.45 + math.random() * 0.55)
		local x, y = math.cos(angle) * reach, math.sin(angle) * reach * 0.8 - 40
		local time = 0.45 + math.random() * 0.2
		tween(bit, time, { Position = MIDDLE + UDim2.fromOffset(x, y), Rotation = math.random(180, 540) })
		task.delay(time, function() -- y luego caen
			tween(bit, 0.7, { Position = MIDDLE + UDim2.fromOffset(x * 1.1, y + 190), Rotation = math.random(540, 900), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		task.delay(time + 0.75, bit.Destroy, bit)
	end
end

local outBack = Motion.outBack

local function smooth(u)
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

------------------------------------------------------------------ SONIDO
-- El sonido de la rareza suena aquí, justo al abrirse. Antes lo ponía Audio al llegar el aviso
-- del servidor y destripaba el premio durante el suspense.
local function revealSound(def)
	SoundController.play(Firmas.forRobot(def.id))
end

------------------------------------------------------------------ UNA APERTURA
local function show(item)
	local def = Miners.byId[item.robot]
	if not def then
		return
	end
	local rarity = Miners.RARITY[def.rarity]
	local mutation = def.mutation and Miners.MUTATIONS[def.mutation]
	local crate = Quests.CRATES[item.from]
	local fx = FX[rarity.order]
	local compact = player:GetAttribute("GuiaNino") == true
	local reduced = Juice.reduced()
	local hurry = if #queue > MAX_QUEUE_HURRY then 0.6 else 1
	local grand = rarity.order >= 5 and not reduced and not compact -- con escena propia

	-- Todo cuelga de un marco: BujiaDialogue mira si hay alguno para no hablar encima.
	local root = Ui.make("Frame", gui, { Name = "Apertura", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local function full(name, color, zindex) -- algo más grande que la pantalla: tapa también los bordes
		return Ui.make("Frame", root, { Name = name, Size = UDim2.fromScale(1.4, 1.4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = color, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = zindex })
	end
	local holder = Ui.make("Frame", root, {
		Name = "Escena", Size = UDim2.fromOffset(WIDTH, HEIGHT), BackgroundTransparency = 1, ZIndex = 2,
		AnchorPoint = if compact then Vector2.new(1, 0.5) else Vector2.new(0.5, 0.5),
		Position = if compact then UDim2.new(1, -16, 0.6, 0) else UDim2.fromScale(0.5, 0.5),
	})
	local fit = Ui.make("UIScale", holder, {})
	item.release = Ui.onResize(gui, function()
		fit.Scale = Ui.fitScale(gui, WIDTH, HEIGHT, 26, 1.1) * (if compact then 0.42 else 1)
	end)
	local _, setRays = buildRays(holder)
	local card = Ui.frame(holder, { Name = "Tarjeta", Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = COLORS.panel, ZIndex = 3 })
	Ui.canvas(card)
	local border = card:FindFirstChildOfClass("UIStroke")
	border.Thickness = 5
	local cardScale = Ui.make("UIScale", card, { Scale = if reduced then 1 else 0.6 })
	local title = Ui.text(card, { Name = "Titulo", Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 10), Text = if crate then crate.name else "¡Un regalo!", TextXAlignment = CENTER, TextColor3 = GOLD, ZIndex = 5 })
	local glow = Ui.make("Frame", card, { Name = "Brillo", Size = UDim2.fromOffset(300, 300), AnchorPoint = Vector2.new(0.5, 0.5), Position = BIG_MIDDLE, BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 4 })
	Ui.make("UICorner", glow, { CornerRadius = UDim.new(1, 0) })
	local view = Ui.make("ViewportFrame", card, {
		Name = "Vista", Size = UDim2.fromOffset(BIG_VIEW.X, BIG_VIEW.Y), AnchorPoint = Vector2.new(0.5, 0.5), Position = BIG_MIDDLE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 5,
		Ambient = RGB(185, 185, 200), LightColor = RGB(255, 250, 240), LightDirection = Vector3.new(-1, -1.5, 1),
	})
	local camera = Ui.make("Camera", view, { FieldOfView = 30, CFrame = CRATE_EYE })
	view.CurrentCamera = camera

	-- Textos del premio: están colocados desde el principio y aparecen al abrirse.
	local name = Ui.text(card, { Name = "Robot", Size = UDim2.new(1, -24, 0, 36), Position = UDim2.fromOffset(12, 276), TextXAlignment = CENTER, ZIndex = 5 })
	local tag = Ui.text(card, { Name = "Rareza", Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 311), TextXAlignment = CENTER, ZIndex = 5 })
	local worth = Ui.text(card, { Name = "Vale", Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 337), TextXAlignment = CENTER, TextColor3 = GOLD, ZIndex = 5 })
	local ability = Ui.text(card, { Name = "Hace", Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 361), TextXAlignment = CENTER, ZIndex = 5 })
	local place = Ui.text(card, { Name = "Donde", Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(12, 382), TextXAlignment = CENTER, TextColor3 = RGB(190, 205, 230), ZIndex = 5 })
	local hint = Ui.text(card, { Name = "Seguir", Size = UDim2.fromOffset(200, 36), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(WIDTH / 2, 408), Text = "¡GENIAL!", TextXAlignment = CENTER, BackgroundColor3 = COLORS.green, BackgroundTransparency = 0, Visible = false, ZIndex = 5 })
	Ui.candy(hint)
	if crate then
		Ui.icon(card, IconosTexto.caja(item.from) or "gift", { Name = "Dibujo", Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(14, 10), ZIndex = 5 })
	end
	title.Position, title.Size = UDim2.fromOffset(52, 10), UDim2.new(1, -104, 0, 34)

	-- Toda la tarjeta se puede tocar: antes de abrirse salta el suspense; después, cierra.
	local opened, skipped, closed = false, false, false
	local since = 0
	if not compact then
		local tap = Ui.make("TextButton", card, { Name = "Tocar", Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Text = "", Selectable = true, ZIndex = 20 })
		local function proceed()
			if not opened then skipped = true
			elseif since >= CLOSE_DELAY then closed = true end
		end
		tap.Activated:Connect(proceed)
		require(script.Parent.Controles).modal(root,proceed)
	end

	---------------------------------------------------------------- 1. suspense
	local crateColor = if crate then crate.color else RGB(226, 60, 80)
	local body, lid, light = buildCrate(view, item.from, crateColor)
	local rungs = CrateOpening.rungs(item.from, def.rarity)
	local function paint(color, opacity, size)
		if light then
			light.Color = color:Lerp(WHITE, 0.15)
		end
		border.Color = color
		glow.BackgroundColor3 = color
		tween(glow, 0.15, { BackgroundTransparency = 1 - opacity * 0.35 })
		setRays(color, opacity, size, 0.18)
	end
	local function pose(lift, tilt, gap)
		local cf = at(0, lift, 0) * CFrame.Angles(0, 0, tilt)
		body:PivotTo(cf)
		lid:PivotTo(cf * at(0, gap, 0))
		light.Size = Vector3.new(3.9, 0.1 + gap * 1.4, 3.1)
		light.CFrame = cf * at(0, 0.72 + gap * 0.5, 0)
	end
	-- Espera `time` segundos llamando a `step(0..1, dt)` en cada fotograma. Un toque lo corta.
	local function during(time, step)
		local t, dt = 0, 0
		while t < time and not skipped do
			step(t / time, dt)
			dt = task.wait()
			t += dt
		end
	end

	-- Robot a un tamaño fijo, con los pies en la peana de luz de su rareza.
	local accent = if mutation then mutation.color else rarity.color
	local drawn, actor = pcall(EscenaRobot.new, item.robot, 3.5, if grand then 3 else nil) -- en su escena se esconde en la caja
	if not drawn then -- si su modelo falla, el premio se anuncia igual, sin dibujo
		warn("[CrateOpening]", item.robot, actor)
		actor = EscenaRobot.new(Instance.new("Model"), 3.5)
	end
	local hover = if actor.flyer then 0.45 else 0
	local pedestal = Ui.make("Model", nil, { Name = "Peana", WorldPivot = at() })
	local flat = CFrame.Angles(0, 0, math.rad(90))
	for i, spec in { { 0.45, 4.2, COLORS.ink }, { 0.16, 4.5, accent } } do
		local disc = block(pedestal, Vector3.new(spec[1], spec[2], spec[2]), at(0, -2.15 + i * 0.1, 0) * flat, spec[3], if i == 2 then Enum.Material.Neon else nil)
		disc.Shape = Enum.PartType.Cylinder
	end
	-- lift = altura sobre la peana; angle = giro; pose = postura (EscenaRobot).
	local function stand(lift, angle, pose, dt)
		actor:place(at(0, FLOOR + hover + lift, 0) * CFrame.Angles(0, angle, 0), pose, dt)
	end
	local sung = false
	local function sing()
		if not sung then
			sung = true
			revealSound(def)
		end
	end
	local function frameRobot(time) -- la caja llenaba la tarjeta; el robot deja sitio a los textos
		tween(view, time, { Size = UDim2.fromOffset(VIEW.X, VIEW.Y), Position = MIDDLE })
		tween(glow, time, { Size = UDim2.fromOffset(210, 210), Position = MIDDLE })
		tween(camera, time, { CFrame = ROBOT_EYE })
	end

	-- Escena de legendario y mítico. Un toque la corta en cualquier punto y se pasa al premio.
	local function scene()
		local color = rarity.color
		local lead = (RESOLVE[rarity.order] or 0.65) + (if def.mutation == "A" then RESOLVE_RAINBOW else 0)
		local face = math.rad(-14) -- de cara a la cámara
		local function due(left) -- la melodía empieza a tiempo de acabar con el nombre
			if left <= lead then
				sing()
			end
		end
		local hinge = at(0, 0.75, 1.75)
		local function open(angle) -- la tapa se abre como un cofre: gira por detrás
			lid:PivotTo(hinge * CFrame.Angles(angle, 0, 0) * hinge:Inverse())
		end

		-- 1. El motor se apaga: se va la luz y la caja se queda quieta.
		SoundController.play("stage", nil, 0.55, 0.7, 2)
		tween(view, 0.2, { Ambient = RGB(78, 80, 104), LightColor = RGB(96, 98, 120) })
		tween(glow, 0.15, { BackgroundTransparency = 1 })
		setRays(color, 0, 0.5, 0.15)
		light.Transparency = 1
		during(SCENE.off * hurry, function(u)
			pose(0, math.rad(3) * math.sin(u * 18) * (1 - u) ^ 2, 0)
		end)
		if skipped then
			return
		end

		-- 2. La tapa se abre sola y dos ojos se encienden en la silueta.
		pose(0, 0, 0)
		actor:light(0)
		actor:eyes("off")
		actor:peek(true)
		actor.model.Parent = view
		local low = RIM + 0.5 - actor.eyeHeight -- los ojos asoman por el borde
		local lit = false
		during(SCENE.eyes * hurry, function(u, dt)
			open(smooth(u / 0.45) * math.rad(62))
			if u >= 0.4 and not lit then
				lit = true
				SoundController.play("streak", nil, 0.75, 1.2, 3)
				RockFeel.haptic("hit")
			end
			-- Se encienden, parpadean una vez y te miran.
			actor:eyes(if lit and not (u > 0.66 and u < 0.76) then "on" else "off")
			actor:place(at(0, low - 0.25 * (1 - smooth(u / 0.4)), 0) * CFrame.Angles(0, face, 0), { fold = 1 }, dt)
		end)
		if skipped then
			return
		end

		-- 3. Las paredes caen a destiempo y el robot se despliega con su color.
		body:Destroy()
		body = nil
		light:Destroy()
		light = nil
		local plates, floor = buildPlates(view, item.from, crateColor)
		actor:eyes("on")
		actor:peek(false)
		tween(view, SCENE.plates * hurry, { Ambient = RGB(185, 185, 200), LightColor = RGB(255, 250, 240) })
		paint(accent, fx.rays * 0.6, 0.8)
		during(SCENE.plates * hurry, function(u, dt)
			for _, plate in plates do
				local k = math.clamp((u - plate.delay) / 0.55, 0, 1)
				if k > 0 and not plate.sounded then
					plate.sounded = true
					SoundController.play("crack_metal", nil, 0.8 + plate.delay, 0.8, 2)
				end
				local angle = k * k * math.rad(92)
				plate.model:PivotTo(plate.hinge * CFrame.Angles(plate.z * angle, 0, -plate.x * angle))
			end
			lid:PivotTo(at(0, 0.75 + u * 5, 1.75 + u * 4) * CFrame.Angles(math.rad(62) + u * 3, 0, u) * hinge:Inverse())
			actor:light(u * 1.3)
			local up = smooth(u)
			actor:place(at(0, low + (INSIDE + hover - low) * up, 0) * CFrame.Angles(0, face, 0), { fold = 1 - outBack(u) }, dt)
		end)
		if skipped then
			return
		end

		-- 4. Coge impulso, salta y aterriza con peso; la caja se hunde y sube la peana.
		actor:light(1)
		lid:Destroy()
		lid = nil
		frameRobot(SCENE.jump * hurry)
		pedestal.Parent = view
		local landed = false
		during(SCENE.jump * hurry, function(u, dt)
			due((SCENE.jump * (1 - u) + SCENE.work) * hurry)
			local fly = math.clamp((u - 0.22) / 0.5, 0, 1)
			local sink = fly * fly * 7
			for _, plate in plates do
				plate.model:PivotTo(at(0, -sink, 0) * plate.hinge * CFrame.Angles(plate.z * math.rad(92), 0, -plate.x * math.rad(92)))
			end
			floor:PivotTo(at(0, -sink, 0))
			local after = math.clamp((u - 0.72) / 0.28, 0, 1)
			local squash = if u < 0.22 then smooth(u / 0.22) * 0.7 elseif u < 0.72 then 0.7 * (1 - smooth(fly * 3)) else (1 - after) ^ 2
			if u >= 0.72 and not landed then
				landed = true
				SoundController.play("break_metal", nil, 0.8, 0.8, 3)
				RockFeel.haptic("hit")
				cardScale.Scale = 1.03
				tween(cardScale, 0.2, { Scale = 1 })
			end
			-- La peana cede un poco con el golpe.
			local dip = if landed then -0.14 * math.sin(math.pi * after) else 0
			pedestal:PivotTo(at(0, -3 * (1 - smooth(fly * 1.5)) + dip, 0))
			local height = (INSIDE - FLOOR) * (1 - fly) + 4 * 0.75 * fly * (1 - fly)
			stand(height + dip, face, { squash = squash, joy = 0.5 * math.sin(math.pi * fly) }, dt)
		end)
		if skipped then
			return
		end
		for _, plate in plates do
			plate.model:Destroy()
		end
		floor:Destroy()
		pedestal:PivotTo(at())

		-- 5. Usa su herramienta.
		local bites = 0
		during(SCENE.work * hurry, function(u, dt)
			due(SCENE.work * (1 - u) * hurry)
			if u * 4 >= bites then
				bites += 1
				SoundController.play("crack_metal", nil, 1.1 + u * 0.4, 0.6, 2)
			end
			stand(0, face + math.rad(20) * smooth(u), { drill = math.min(u * 5, 1), squash = 0.15 * u }, dt)
			setRays(accent, fx.rays * (0.6 + u * 0.2), 0.8 + u * 0.1, 0.1)
		end)
	end

	if reduced then
		pose(0, 0, 0.1)
		paint(rarity.color, 0.4, 0.8)
		during(if compact then 0.4 else 0.7, function() end)
	else
		tween(cardScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
		during(DROP, function(u)
			pose(6 * (1 - u * u), 0, 0)
		end)
		if not skipped then
			SoundController.play("stage", nil, 0.8, 0.8, 2)
			RockFeel.haptic("hit")
		end
		local beat = 0
		for rung, key in rungs do
			local color = Miners.RARITY[key].color
			if skipped then
				break
			end
			paint(color, 0.14 + rung * 0.1, 0.55 + rung * 0.12)
			if rung > 1 then -- ha subido de rareza: se nota en la luz, el tono y el golpe
				SoundController.play("streak", nil, 0.9 + rung * 0.2, 1.5, 3)
				RockFeel.haptic("hit")
				cardScale.Scale = 1 + rung * 0.015
				tween(cardScale, 0.18, { Scale = 1 })
			end
			if Miners.RARITY[key].order >= 5 and not compact then
				tween(full("Oscuro", COLORS.ink, 1), 0.3, { BackgroundTransparency = 1 - FX[Miners.RARITY[key].order].dim })
			end
			for _ = 1, if compact or grand then 1 elseif rung == 1 then FIRST_BEATS else RUNG_BEATS do
				beat += 1
				local force = math.min(0.7 + beat * 0.18, 2.2)
				if not skipped then
					SoundController.play("crack_metal", nil, 0.8 + beat * 0.07, 0.55 + beat * 0.05, 2)
				end
				local side = if beat % 2 == 0 then 1 else -1
				during(BEAT * hurry, function(u)
					pose(math.sin(u * math.pi) * 0.22 * force, math.sin(u * math.pi * 2) * math.rad(4) * force * side, math.sin(u * math.pi) * 0.16 * force)
				end)
			end
		end
		if grand then
			scene()
		else
			-- Aguanta la respiración: vibra muy deprisa con la tapa medio abierta.
			local clock = 0
			during(fx.breath * hurry, function(u)
				clock += 1
				pose(0.05, math.rad(if clock % 2 == 0 then 1.6 else -1.6), 0.25 + u * 0.3)
			end)
		end
	end

	---------------------------------------------------------------- 2. se abre
	opened = true
	SoundController.play("break_metal", nil, 1.15, 0.7, 2)
	sing()
	RockFeel.haptic("break")
	paint(accent, fx.rays, 1)
	title.Text = if item.isNew then "¡ROBOT NUEVO!" elseif crate then "¡TE HA TOCADO!" else "¡Nuevo robot!"
	title.TextColor3 = accent:Lerp(WHITE, 0.25)
	frameRobot(if reduced then 0 else 0.3)
	if not reduced then
		cardScale.Scale = 1.08
		tween(cardScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		confetti(holder, accent, RockFeel.count(if compact then fx.confetti * 0.4 else fx.confetti), 190 + rarity.order * 14)
		if RockFeel.tryFlash() then
			local flash = Ui.make("Frame", card, { Name = "Destello", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 15 })
			Ui.make("UICorner", flash, { CornerRadius = UDim.new(0, 10) })
			tween(flash, 0.3, { BackgroundTransparency = 1 })
			if fx.wash > 0 and not compact then
				local wash = full("Color", accent, 11)
				wash.BackgroundTransparency = 1 - fx.wash
				tween(wash, 0.6, { BackgroundTransparency = 1 })
			end
		end
	end

	-- Tras la escena el robot ya está en su peana; si se ha saltado, aparece en ella de golpe.
	if grand then
		for _, child in view:GetChildren() do
			if child:IsA("PVInstance") and child ~= actor.model then
				child:Destroy()
			end
		end
		view.Ambient, view.LightColor = RGB(185, 185, 200), RGB(255, 250, 240)
		pedestal:PivotTo(at())
		pedestal.Parent = view
	end
	actor:light(1)
	actor:peek(false)
	actor:eyes(if grand or reduced then "happy" else "on")
	actor.model.Parent = view

	name.Text = def.name
	tag.TextColor3 = rarity.color:Lerp(WHITE, 0.2)
	local tagEnd = "  " .. rarity.name .. (if mutation then " " .. mutation.name else "") .. chanceText(item.chance)
	local minis = math.floor(CrateOpening.minibots(item.robot) + 0.05)
	local worthText = if minis >= 2 then "¡Pica como " .. minis .. " Minibots!" else "¡Ya es tuyo!"
	local placeText = if item.where then string.upper(string.sub(item.where, 1, 1)) .. string.sub(item.where, 2) else ""

	if reduced then
		body:Destroy()
		lid:Destroy()
		light:Destroy()
		pedestal.Parent = view
		stand(0, math.rad(-14), { joy = 0.6 })
		tag.Text = string.rep("★", rarity.order) .. tagEnd
		worth.Text, ability.Text, place.Text = worthText, abilityText(def), placeText
	else
		local pop = Ui.make("UIScale", name, { Scale = 0.4 })
		tween(pop, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
	end

	---------------------------------------------------------------- 3. se disfruta
	local hold = if compact then COMPACT_HOLD else fx.hold * hurry
	local stars, crateHere, step = 0, not reduced and not grand, 0
	while since < hold and not closed do
		if not reduced then
			local u = math.min(since / POP, 1)
			local sway = math.sin(since * 1.5) * math.rad(24) - math.rad(14)
			if grand then -- posa: un salto de alegría y se queda con el brazo en alto
				local joy = math.sin(math.pi * math.min(since / 0.7, 1))
				stand(joy * 0.45, sway + math.rad(20) * (1 - smooth(since / 0.4)), { joy = math.max(joy, 0.55 * smooth(since / 0.6)) }, step)
				if since > 1.6 then
					actor:eyes("on")
				end
			else -- da una vuelta entera al salir, enseña cómo trabaja y se mece, siempre de cara
				local work = math.clamp((since - POP - 0.15) / 0.7, 0, 1)
				stand(-1.6 + 1.6 * outBack(u) + math.sin(since * 2.4) * 0.06 * work, (1 - u) * (1 - u) * math.pi * 2 + sway, { drill = math.sin(math.pi * work), squash = 0.5 * math.sin(math.pi * math.clamp((since - POP * 0.7) / 0.25, 0, 1)) }, step)
			end
			if crateHere then
				lid:PivotTo(at(u * 2.4, 0.5 + u * 7, u * 3) * CFrame.Angles(u * 2, 0, -u * 3.4))
				body:PivotTo(at(0, -u * u * 8, 0))
				light.CFrame = at(0, 0.7 - u * u * 8, 0)
				if u >= 1 then
					crateHere = false
					body:Destroy()
					lid:Destroy()
					light:Destroy()
					pedestal.Parent = view
				end
			elseif not grand then -- la peana sube cuando la caja ya se ha ido
				local rise = math.min((since - POP) / 0.18, 1)
				pedestal:PivotTo(at(0, -3 * (1 - rise) * (1 - rise), 0))
			end
			-- Las estrellas entran una a una; luego, lo que vale y lo que hace.
			while stars < rarity.order and since >= 0.18 + stars * 0.09 do
				stars += 1
				tag.Text = string.rep("★", stars) .. tagEnd
				SoundController.play("pickup", nil, 0.9 + stars * 0.12, 1.2, 2)
			end
			if worth.Text == "" and since >= 0.3 + rarity.order * 0.09 then
				worth.Text, ability.Text, place.Text = worthText, abilityText(def), placeText
				local pop = Ui.make("UIScale", worth, { Scale = 1.35 })
				tween(pop, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end
		if not compact and since >= CLOSE_DELAY then
			hint.Visible = true
		end
		step = task.wait()
		since += step
	end

	---------------------------------------------------------------- 4. se cierra
	if closed then
		SoundController.play("click")
	end
	if not reduced then -- la salida es más corta que la entrada y sin rebote
		setRays(accent, 0, 0.6, 0.12)
		for _, child in root:GetChildren() do
			if child.Name == "Oscuro" then
				tween(child, 0.14, { BackgroundTransparency = 1 })
			end
		end
		tween(cardScale, 0.14, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.15)
	end
end

------------------------------------------------------------------ COLA
-- Una a la vez. Si algo falla al dibujar, se limpia y se sigue: el robot ya está guardado.
local function run()
	if busy then
		return
	end
	busy = true
	while #queue > 0 do
		local item = table.remove(queue, 1)
		local ok, err = pcall(show, item)
		if not ok then
			warn("[CrateOpening]", err)
		end
		if item.release then
			item.release()
		end
		gui:ClearAllChildren()
	end
	busy = false
end

-- from = id de la caja, o "quest"/"mythic" si lo da un personaje. where, isNew y chance los manda el
-- servidor (dónde ha quedado el robot, si es la primera vez y el % real que tenía); pueden faltar.
function CrateOpening.push(from, robotId, where, isNew, chance)
	table.insert(queue, { from = from, robot = robotId, where = if type(where) == "string" then where else nil, isNew = isNew == true, chance = chance })
	task.spawn(run)
end

function CrateOpening.start()
	gui = Ui.make("ScreenGui", nil, { Name = "DrillverseCajas", ResetOnSpawn = false, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui.Parent = player:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes:WaitForChild("CrateOpened").OnClientEvent:Connect(CrateOpening.push)
	-- Los robots que da un personaje se enseñan igual que los de las cajas.
	remotes:WaitForChild("RobotGot").OnClientEvent:Connect(function(robotId, from, where, isNew)
		if from == "quest" or from == "mythic" then
			CrateOpening.push(from, robotId, where, isNew)
		end
	end)
end

return CrateOpening
