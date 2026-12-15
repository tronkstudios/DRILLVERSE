-- Modelos vóxel de la fase de mechas: todo son bloques rectos, hechos por código.
-- Diseños originales. Si más adelante hay modelos de Blender, sustituye estas
-- funciones por clones de los tuyos manteniendo los nombres de las piezas clave:
--   Base (PrimaryPart, a ras de suelo), motores HipL / HipR / Waist / DrillSpin,
--   attachment DrillTip y los atributos CockpitFloor, ArmOffset, DrillReach, Height.
local MechaModels = {}

local C = CFrame.new
local RGB = Color3.fromRGB
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local NEON = Enum.Material.Neon
local Settle = require(script.Parent.Parent.Settle)

local function dark(color, amount)
	return color:Lerp(BLACK, amount or 0.25)
end
local function light(color, amount)
	return color:Lerp(WHITE, amount or 0.25)
end
MechaModels.dark, MechaModels.light = dark, light

-- Bloque: box(padre, ancho, alto, fondo, cframe, color, extra)
local function box(parent, sx, sy, sz, cf, color, extra)
	local part = Instance.new("Part")
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.Size = Vector3.new(sx, sy, sz)
	part.CFrame = cf
	part.Color = color
	if extra then
		for key, value in extra do
			(part :: any)[key] = value
		end
	end
	part.Parent = parent
	return part
end
MechaModels.box = box

local function weld(a, b)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
	return w
end
MechaModels.weld = weld

local function motor(name, part0, part1, jointCFrame)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = part0.CFrame:ToObjectSpace(jointCFrame)
	m.C1 = part1.CFrame:ToObjectSpace(jointCFrame)
	m.Parent = part0
	return m
end

-- Cartel flotante (tamaño en studs).
function MechaModels.billboard(part, text, size, offset, color)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = size
	gui.StudsOffset = offset or Vector3.new(0, 4, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or WHITE
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	return label
end

-- Barra de vida con nombre encima de un enemigo u objetivo.
function MechaModels.healthBar(part, title, offset, width)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Health"
	gui.Size = UDim2.fromScale(width or 22, (width or 22) * 0.2)
	gui.StudsOffsetWorldSpace = offset
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	gui.Parent = part
	local name = Instance.new("TextLabel")
	name.Name = "Title"
	name.Size = UDim2.fromScale(1, 0.55)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = WHITE
	name.TextStrokeTransparency = 0
	name.Text = title
	name.Parent = gui
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Position = UDim2.fromScale(0.1, 0.6)
	bar.Size = UDim2.fromScale(0.8, 0.36)
	bar.BackgroundColor3 = RGB(30, 30, 40)
	bar.BorderSizePixel = 0
	bar.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = RGB(255, 80, 80)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	return gui
end

function MechaModels.setHealth(part, fraction, title)
	local gui = part:FindFirstChild("Health")
	if not gui then
		return
	end
	gui.Bar.Fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	if title then
		gui.Title.Text = title
	end
end

local function emitter(parent, name, color, size, speed)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Color = ColorSequence.new(color, RGB(255, 255, 255))
	e.LightEmission = 1
	e.Size = NumberSequence.new(size, 0)
	e.Speed = NumberRange.new(speed, speed * 1.6)
	e.Lifetime = NumberRange.new(0.3, 0.6)
	e.Rate = 60
	e.SpreadAngle = Vector2.new(12, 12)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Parent = parent
	return e
end

-- Deja todas las piezas sueltas, sin masa y soldadas a la raíz.
-- core (opcional): pieza del torso. Si se da, todo lo que no es pierna cuelga de ella y
-- se une a la raíz con el motor "Waist", para poder inclinar y balancear el cuerpo.
local function finish(model, root, groups, core, waistJoint)
	-- Antes de soldar: separa las caras que quedan a ras para que no parpadeen.
	Settle.fix(model)
	local grouped = {}
	for _, group in groups do
		for i, part in group.parts do
			grouped[part] = true
			if i > 1 then
				weld(group.parts[1], part)
			end
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d ~= root and d ~= core and not grouped[d] then
				weld(core or root, d)
			end
			d.Massless = true
		end
	end
	for _, group in groups do
		motor(group.name, group.parent or root, group.parts[1], group.joint)
	end
	if core then
		motor("Waist", root, core, waistJoint)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		end
	end
end

------------------------------------------------------------------ MECHA
-- def = { name, main, accent, glow, scale, design }. Mira hacia -Z. La Base queda a ras de suelo.
-- design (todo opcional) combina piezas para que cada mecha tenga su silueta:
--   build     = "normal" | "slim" | "bulky"        anchura del torso
--   legs      = "normal" | "slim" | "heavy"
--   head      = "fin" | "horns" | "crown" | "mono" | "jaw"
--   shoulders = "block" | "spike" | "wide" | "cannon"
--   back      = "thrusters" | "wings" | "halo" | "tanks"
--   drill     = "cone" | "lance" | "giga" | "twin"
-- Articulaciones (Motor6D): Waist, HipL/R, KneeL/R, ShoulderL/R, ElbowL/R, DrillSpin(2), WingL/R, Jaw.
-- def.fusion = { main, accent, glow, shoulders, drill }: mitad izquierda del compañero (mecha combinado).
-- La cabina va siempre cerrada, con asiento y palancas; el piloto conduce sentado.
-- withPilot: pone un muñeco de piloto dentro de la cabina (para los enemigos).
local DRILL_SHAPES = {
	cone  = { length = 9.6, width = 4.8, rings = 6, forearm = 3.6 },
	lance = { length = 15,  width = 3.4, rings = 8, forearm = 3 },
	giga  = { length = 13,  width = 8.4, rings = 7, forearm = 5.6 },
	twin  = { length = 8.4, width = 4,   rings = 5, forearm = 3.4 },
}

function MechaModels.mecha(def, scale, withPilot)
	local s = scale or def.scale or 1
	local design = def.design or {}
	local main, accent, glow = def.main, def.accent, def.glow
	local shade = dark(main, 0.35)
	local steel = RGB(70, 75, 90)
	local neon = { Material = NEON }
	-- Mecha combinado (def.fusion): la mitad izquierda es del compañero, con sus colores,
	-- su hombrera y su taladro. Así cada pareja tiene un modelo propio.
	local fusion = def.fusion
	local function sideMain(side)
		return fusion and side < 0 and fusion.main or main
	end
	local function sideAccent(side)
		return fusion and side < 0 and fusion.accent or accent
	end
	local function sideGlow(side)
		return fusion and side < 0 and fusion.glow or glow
	end

	local model = Instance.new("Model")
	model.Name = def.name or "Mecha"
	local base = box(model, 4 * s, 0.4 * s, 4 * s, C(0, 0.2 * s, 0), main, { Name = "Base", Transparency = 1, CanQuery = false })
	model.PrimaryPart = base

	local function b(sx, sy, sz, x, y, z, color, extra)
		return box(model, sx * s, sy * s, sz * s, C(x * s, y * s, z * s), color, extra)
	end

	local torsoW = design.build == "bulky" and 11.6 or design.build == "slim" and 7.4 or 9.4
	local ax = torsoW / 2 + 1.8 -- distancia del centro a los brazos
	-- La cabina nunca es más pequeña que el piloto: en los mechas pequeños se queda a tamaño
	-- real (u = 1) y sobresale del torso, así que los hombros se separan para dejarle sitio.
	local u = math.max(s, 1)
	local narrowAx = ax
	ax = math.max(ax, 3 * u / s + 2.2)
	local legW = design.legs == "heavy" and 1.35 or design.legs == "slim" and 0.8 or 1
	local legX = design.legs == "heavy" and 3 or design.legs == "slim" and 2.1 or 2.5

	-- Piernas articuladas: el muslo gira en la cadera (HipL / HipR) y la espinilla con el
	-- pie en la rodilla (KneeL / KneeR).
	local groups = {}
	for _, side in { -1, 1 } do
		local x = side * legX
		local tag = side < 0 and "L" or "R"
		local lm, la, lg = sideMain(side), sideAccent(side), sideGlow(side)
		local thigh = {
			b(2.6 * legW, 3.4, 2.8 * legW, x, 7.3, 0, steel),
			b(3 * legW, 2.2, 0.6, x, 7.6, -1.4 * legW - 0.3, lm),                    -- blindaje del muslo
			b(0.6, 1.6, 2 * legW, x + side * (1.3 * legW + 0.3), 7.6, 0, la),       -- placa lateral
		}
		local shin = {
			b(3.2 * legW, 1.5, 3.6 * legW, x, 4.9, -0.2, la),                       -- rodillera
			b(1.4 * legW, 0.8, 0.6, x, 5, -0.2 - 1.8 * legW - 0.3, lg, neon),         -- luz de la rodilla
			b(3 * legW, 3.4, 3.2 * legW, x, 2.9, 0, lm),
			b(1, 2.6, 0.6, x, 3, 1.6 * legW + 0.3, steel),                              -- pistón del gemelo
			b(3.6 * legW, 1.4, 5.2 * legW, x, 0.7, -0.8, shade),
			b(3.6 * legW, 0.5, 1, x, 1.2, -2.7 * legW - 0.4, lg, neon),
			b(2.4 * legW, 0.8, 1.2, x, 0.4, -0.8 + 2.6 * legW + 0.6, steel),            -- talón
		}
		if design.legs == "heavy" then
			table.insert(shin, b(1, 3, 3.4, x + side * 2.4, 3.2, 0, la)) -- placa lateral
		end
		table.insert(groups, { name = "Hip" .. tag, parts = thigh, joint = C(x * s, 9 * s, 0) })
		table.insert(groups, { name = "Knee" .. tag, parts = shin, parent = thigh[1], joint = C(x * s, 5.6 * s, 0) })
	end

	-- Cintura y torso.
	b(6, 2, 3.8, 0, 9.4, 0, steel)
	b(torsoW - 1.8, 1.2, 4.6, 0, 10.6, 0, accent)
	local torso = b(torsoW, 5.4, 5.6, 0, 13.3, 0, main, { Name = "Torso" })
	b(torsoW - 3.2, 3.4, 0.8, 0, 13.6, -3, accent)
	b(2, 2, 0.5, 0, 13.6, -3.5, glow, { Material = NEON, Name = "Core" })
	b(1.2, 0.5, 0.5, -2.2, 12.2, -3.5, glow, neon)
	b(1.2, 0.5, 0.5, 2.2, 12.2, -3.5, glow, neon)
	b(torsoW + 0.4, 0.6, 6, 0, 15.9, 0, shade)
	-- Detalles: faldones de la cadera, hebilla, franjas de luz en el pecho y columna.
	b(2.6, 2.4, 0.8, -2.4, 9.2, -2.3, main)
	b(2.6, 2.4, 0.8, 2.4, 9.2, -2.3, main)
	b(4, 2, 0.8, 0, 9.2, 2.3, accent)
	b(1.2, 1, 0.4, 0, 9.6, -2.1, glow, neon)
	b(0.4, 3, 0.4, -(torsoW / 2 - 0.8), 13.4, -3, glow, neon)
	b(0.4, 3, 0.4, torsoW / 2 - 0.8, 13.4, -3, glow, neon)
	b(1.2, 4.6, 0.6, 0, 13.4, 3.1, steel)
	if fusion then
		b(3, 0.9, 0.5, 0, 11.4, -3.05, fusion.main) -- emblema del compañero bajo el pecho
		b(1, 0.5, 0.2, 0, 11.4, -3.4, fusion.glow, neon)
	end
	if design.build == "bulky" then
		b(1.4, 4.2, 4.4, -torsoW / 2 - 0.3, 13.3, 0, accent)
		b(1.4, 4.2, 4.4, torsoW / 2 + 0.3, 13.3, 0, accent)
	end

	-- Cabina cerrada de cristal, con el piloto sentado dentro. Sus piezas van en unidades
	-- "u" (como mínimo 1 stud por unidad) medidas desde el suelo de la cabina.
	local floorY = 16.2 * s
	local function hb(sx, sy, sz, x, y, z, color, extra)
		return box(model, sx * u, sy * u, sz * u, C(x * u, floorY + (y - 16.2) * u, z * u), color, extra)
	end
	if ax > narrowAx then
		-- Ejes que unen el torso con los hombros separados.
		local gap = ax - 1.9 - torsoW / 2 + 0.6
		for _, side in { -1, 1 } do
			b(gap, 1.6, 1.6, side * (torsoW / 2 - 0.3 + gap / 2), 14.6, 0, steel)
		end
	end
	local wall = 5.4
	local wallY = 16.2 + wall / 2
	local glass = { Material = Enum.Material.Glass, Transparency = 0.55 }
	-- Suelo de la cabina: una tarima que tapa la placa del torso (0,1 por encima, sin caras a ras).
	box(model, 6 * u, 0.4, 6 * u, C(0, floorY - 0.1, 0), shade)
	hb(5.4, wall, 0.6, 0, wallY, 2.4, main)
	hb(0.6, wall, 0.6, -2.4, wallY, -2.4, accent)
	hb(0.6, wall, 0.6, 2.4, wallY, -2.4, accent)
	-- La cabina es la cabeza: frente con ojos, dientes y una mandíbula (motor "Jaw") que se
	-- abre hacia fuera para que entre el piloto. A los lados, solo una rendija de cristal.
	local headStyle = design.head or "fin"
	hb(4.2, 2.6, 0.4, 0, 20.3, -2.5, main)
	if headStyle == "mono" then
		hb(3.4, 0.8, 0.2, 0, 20.3, -2.8, glow, { Material = NEON, Name = "Eye" }) -- ojo único
	else
		hb(1.3, 0.7, 0.2, -1, 20.3, -2.8, glow, { Material = NEON, Name = "Eye" })
		hb(1.3, 0.7, 0.2, 1, 20.3, -2.8, glow, { Material = NEON, Name = "Eye" })
		hb(0.5, 1.6, 0.3, 0, 20.2, -2.85, accent)
	end
	for _, x in { -1.5, -0.5, 0.5, 1.5 } do
		hb(0.6, 0.4, 0.4, x, 18.8, -2.5, WHITE) -- dientes de arriba
	end
	local jaw = {
		hb(4.2, 2.4, 0.4, 0, 17.4, -2.5, accent, { Name = "JawPlate" }),
		hb(3.2, 0.3, 0.2, 0, 18.3, -2.8, glow, neon),
	}
	if headStyle == "jaw" then
		table.insert(jaw, hb(6.2, 1.4, 1.2, 0, 16.9, -3.3, accent)) -- mentón grande
		table.insert(jaw, hb(0.8, 0.8, 0.5, -1.6, 16.9, -4.15, glow, neon))
		table.insert(jaw, hb(0.8, 0.8, 0.5, 1.6, 16.9, -4.15, glow, neon))
	else
		table.insert(jaw, hb(2.2, 0.9, 0.3, 0, 16.8, -2.85, main))
	end
	table.insert(groups, { name = "Jaw", parts = jaw, parent = torso, joint = C(0, floorY, -2.5 * u) })
	for _, side in { -1, 1 } do
		hb(0.3, 3, 4.2, side * 2.5, 17.7, 0, main)
		hb(0.3, 1.4, 4.2, side * 2.5, 19.9, 0, glow, glass)
		hb(0.3, 1, 4.2, side * 2.5, 21.1, 0, main)
	end
	local roof = 16.2 + wall + 0.3 -- centro del techo
	hb(5.4, 0.6, 5.4, 0, roof, 0, main)
	hb(5.8, 0.8, 1.2, 0, roof + 0.3, -2.4, accent)
	if not withPilot then
		-- Asiento, consola y dos palancas de mando (LeverL / LeverR), a tamaño de jugador.
		local function ib(sx, sy, sz, x, y, z, color, extra)
			return box(model, sx, sy, sz, C(x, floorY + y, z), color, extra)
		end
		ib(2.4, 1, 1.4, 0, 0.5, 0.2, RGB(40, 42, 54))
		ib(2.4, 4, 0.5, 0, 2, 1.15, RGB(40, 42, 54))
		ib(2, 0.4, 0.5, 0, 4.2, 1.15, accent)
		ib(2.4, 1.4, 0.7, 0, 0.7, -1.75, steel)
		local screen = ib(2, 0.3, 0.5, 0, 1.55, -1.75, glow, neon)
		local lamp = Instance.new("PointLight") -- la cabina es cerrada: luz de la consola
		lamp.Color = glow
		lamp.Brightness = 1.4
		lamp.Range = 9
		lamp.Shadows = false
		lamp.Parent = screen
		for _, side in { -1, 1 } do
			local lever = {
				ib(0.3, 1.8, 0.3, side * 1.5, 0.9, -1.4, RGB(30, 30, 40)),
				ib(0.6, 0.6, 0.6, side * 1.5, 2.1, -1.4, glow, neon),
			}
			table.insert(groups, { name = side < 0 and "LeverL" or "LeverR", parts = lever, parent = torso, joint = C(side * 1.5, floorY, -1.4) })
		end
	end
	-- Adorno de la cabeza: cambia mucho la silueta.
	local head = design.head or "fin"
	if head == "fin" then
		hb(0.6, 3, 2.2, 0, roof + 1.8, 1.6, accent)
		hb(0.4, 0.4, 0.4, 0, roof + 3.5, 1.6, glow, neon)
	elseif head == "horns" then
		for _, side in { -1, 1 } do
			hb(0.9, 2.2, 0.9, side * 2.5, roof + 1.4, 1.8, accent)
			hb(0.9, 0.9, 2.6, side * 2.5, roof + 2.9, 0.9, accent)
			hb(0.7, 0.7, 0.9, side * 2.5, roof + 2.9, -0.8, glow, neon)
		end
	elseif head == "crown" then
		for _, side in { -1, 1 } do
			hb(0.8, 2, 0.8, side * 2.5, roof + 1.3, 2.3, glow, neon)
			hb(0.8, 1.4, 0.8, side * 2.5, roof + 1, 0.4, accent)
		end
		hb(1, 3.6, 1, 0, roof + 2.1, 2.3, accent)
		hb(0.6, 0.6, 0.6, 0, roof + 4.2, 2.3, glow, neon)
	elseif head == "mono" then
		hb(1, 2.2, 2.4, -3.2, wallY, 0.6, accent)
		hb(1, 2.2, 2.4, 3.2, wallY, 0.6, accent)
		hb(0.4, 2.6, 0.4, 3.2, wallY + 2.4, 0.6, steel)
	elseif head == "jaw" then
		hb(0.4, 3.4, 0.4, -2.4, roof + 2, 2.2, steel)
		hb(0.4, 2.4, 0.4, 2.4, roof + 1.5, 2.2, steel)
	end

	-- Hombros. Cada hombro, con su brazo, gira sobre el torso (ShoulderL / ShoulderR).
	local arms = { [-1] = {}, [1] = {} }
	for _, side in { -1, 1 } do
		local x = side * ax
		local shoulders = fusion and side < 0 and fusion.shoulders or design.shoulders or "block"
		local main, accent, glow = sideMain(side), sideAccent(side), sideGlow(side)
		local function sh(...)
			table.insert(arms[side], (b(...)))
		end
		if shoulders == "wide" then
			sh(5.4, 3.4, 6, x + side * 0.6, 14.8, 0, accent)
			sh(6, 1, 6.6, x + side * 0.6, 17, 0, main)
			sh(1, 2.4, 5, x + side * 3.6, 15, 0, glow, neon)
		else
			sh(3.8, 3.8, 4.8, x, 14.6, 0, accent)
			sh(4.2, 1, 5.2, x, 16.8, 0, main)
			if shoulders == "spike" then
				sh(1.6, 3.4, 1.6, x, 19, 0, main)
				sh(0.9, 1.6, 0.9, x, 21.5, 0, glow, neon)
				sh(2.4, 1.4, 1.4, x + side * 2.9, 14.6, 0, glow, neon)
			elseif shoulders == "cannon" then
				sh(2, 2, 7, x, 18.3, -0.6, steel)
				sh(1.2, 1.2, 0.6, x, 18.3, -4.4, glow, neon)
				sh(2.6, 2.6, 1.4, x, 18.3, 2.2, accent)
			else
				sh(1.2, 1.6, 1.2, x + side * 1.1, 18, 0, glow, neon)
			end
		end
	end

	-- Brazo derecho: taladro. El grupo "Drill" gira sobre su eje (motor DrillSpin).
	local shape = DRILL_SHAPES[design.drill or "cone"] or DRILL_SHAPES.cone
	local drill = Instance.new("Model")
	drill.Name = "Drill"
	drill.Parent = model
	local tipAttachment = nil
	local function drillArm(x, motorName, shape)
		local side = x > 0 and 1 or -1
		local main, accent, glow = sideMain(side), sideAccent(side), sideGlow(side)
		table.insert(arms[side], b(2.4, 3, 2.6, x, 11.4, 0, steel))
		-- Antebrazo: gira en el codo (ElbowL / ElbowR) y lleva el taladro.
		local forearm = b(shape.forearm, shape.forearm, 5.2, x, 10, -2.2, main, { Name = "Forearm" })
		local lower = {
			forearm,
			b(shape.forearm + 0.5, shape.forearm + 0.5, 1, x, 10, -5, steel),
			b(shape.forearm + 0.6, 0.8, 2.4, x, 10 + shape.forearm / 2 + 0.4, -2.2, accent),
			b(0.5, 0.6, 3, x + side * (shape.forearm / 2 + 0.25), 10, -2.2, glow, neon),
		}
		table.insert(groups, { name = "Elbow" .. (side < 0 and "L" or "R"), parts = lower, parent = arms[side][1], joint = C(x * s, 10 * s, 0) })
		local parts = {}
		local step = shape.length / shape.rings
		for i = 1, shape.rings do
			local w = shape.width * (1 - 0.82 * (i - 1) / (shape.rings - 1))
			local color = i % 2 == 1 and RGB(205, 210, 220) or RGB(140, 145, 160)
			table.insert(parts, box(drill, w * s, w * s, step * s, C(x * s, 10 * s, (-5.5 - step * (i - 0.5)) * s), color, { Material = Enum.Material.Metal }))
		end
		local tip = box(drill, 0.5 * s, 0.5 * s, 1 * s, C(x * s, 10 * s, (-5.5 - shape.length - 0.4) * s), glow, { Material = NEON, Name = "Tip" })
		table.insert(parts, tip)
		table.insert(groups, { name = motorName, parts = parts, parent = forearm, joint = C(x * s, 10 * s, -5.5 * s) })
		return tip
	end
	local tip = drillArm(ax, "DrillSpin", shape)
	tipAttachment = Instance.new("Attachment")
	tipAttachment.Name = "DrillTip"
	tipAttachment.Parent = tip
	local sparks = emitter(tipAttachment, "Sparks", glow, 1.6 * s, 30)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.EmissionDirection = Enum.NormalId.Front

	-- Brazo izquierdo: puño, o un segundo taladro en los diseños "twin".
	if fusion then
		drillArm(-ax, "DrillSpin2", DRILL_SHAPES[fusion.drill or "cone"] or DRILL_SHAPES.cone) -- el taladro del compañero
	elseif design.drill == "twin" then
		drillArm(-ax, "DrillSpin2", shape)
	else
		table.insert(arms[-1], b(2.4, 4, 2.6, -ax, 10.8, 0, steel))
		local lower = {
			b(3, 4.2, 3.2, -ax, 7, 0, main),
			b(2.8, 2, 2.8, -ax, 4, 0, shade),
			b(3.4, 0.8, 3.6, -ax, 5.6, 0, accent),               -- muñequera
			b(0.5, 2.4, 0.6, -ax - 1.75, 7.4, 0, glow, neon),    -- luz del antebrazo
		}
		table.insert(groups, { name = "ElbowL", parts = lower, parent = arms[-1][1], joint = C(-ax * s, 9 * s, 0) })
	end

	-- Espalda. Las toberas (Nozzle + Thrust) están siempre: son las del despegue.
	local back = design.back or "thrusters"
	for _, side in { -1, 1 } do
		b(2.4, 4.4, 2.2, side * 2.4, 13.6, 3.8, steel)
		local nozzle = b(1.8, 0.6, 1.6, side * 2.4, 11.2, 3.8, glow, { Material = NEON, Name = "Nozzle" })
		emitter(nozzle, "Thrust", glow, 3 * s, 40)
		if back == "wings" then
			-- Alas: se abren y baten al volar (WingL / WingR).
			local wing = {
				b(4, 1.2, 2, side * 5.4, 15.4, 4.6, accent),
				b(4, 1.2, 1.8, side * 8.6, 17, 4.6, main),
				b(4.4, 1.2, 1.6, side * 12, 18.6, 4.6, accent),
				b(1, 3, 1, side * 14, 20.4, 4.6, glow, neon),
				b(3, 0.5, 0.5, side * 8.6, 16.1, 4.6, glow, neon),
			}
			table.insert(groups, { name = side < 0 and "WingL" or "WingR", parts = wing, parent = torso, joint = C(side * 3.4 * s, 15.4 * s, 4.6 * s) })
		elseif back == "tanks" then
			b(3, 7.4, 3, side * 3.4, 15.6, 6.2, accent)
			b(3.4, 1, 3.4, side * 3.4, 17.6, 6.2, shade)
			b(1.4, 1.4, 1.4, side * 3.4, 19.9, 6.2, glow, neon)
		end
	end
	if back == "halo" then
		-- Aro cuadrado de neón detrás de la cabeza.
		b(14, 1, 1, 0, 26, 5.4, glow, neon)
		b(14, 1, 1, 0, 14, 5.4, glow, neon)
		b(1, 11, 0.8, -6.5, 20, 5.4, glow, neon)
		b(1, 11, 0.8, 6.5, 20, 5.4, glow, neon)
		b(1.6, 6, 1.6, 0, 16.5, 4.6, steel) -- soporte: sale del aro de abajo
	end

	if withPilot then
		local pilot = Instance.new("Model")
		pilot.Name = "PilotDummy"
		pilot.Parent = model
		box(pilot, 2, 2.2, 1.2, C(0, 16.2 * s + 1.3, 0.6), def.accent)
		box(pilot, 1.5, 1.5, 1.5, C(0, 16.2 * s + 3.1, 0.6), RGB(255, 205, 150))
		box(pilot, 1.7, 0.8, 1.7, C(0, 16.2 * s + 3.9, 0.6), def.main)
	end

	for _, side in { -1, 1 } do
		table.insert(groups, { name = side < 0 and "ShoulderL" or "ShoulderR", parts = arms[side], parent = torso, joint = C(side * ax * s, 14.6 * s, 0) })
	end
	finish(model, base, groups, torso, C(0, 10 * s, 0))
	local reach = (5.5 + shape.length + 0.9) * s
	model:SetAttribute("Scale", s)
	if def.aura then
		model:SetAttribute("Aura", true) -- el cliente le pinta una doble espiral de energía
	end
	model:SetAttribute("Height", 25 * s)
	model:SetAttribute("CockpitFloor", 16.2 * s) -- altura del suelo de la cabina
	model:SetAttribute("ArmOffset", ax * s)      -- lo que se separa el taladro del centro
	model:SetAttribute("DrillReach", reach)      -- de centro a punta del taladro
	model:SetAttribute("Range", 20 + reach * 1.6) -- alcance para taladrar y atacar
	model:SetAttribute("DrillY", 10 * s)         -- altura del taladro sobre el suelo
	model:SetAttribute("TorsoY", 13.3 * s)
	return model, torso
end

------------------------------------------------------------------ ASIENTO EYECTABLE
-- Asiento con cohetes y paracaídas de bloques. PrimaryPart = Seat (anclado).
function MechaModels.ejectionSeat(def)
	local model = Instance.new("Model")
	model.Name = "AsientoEyectable"
	local seat = box(model, 2.6, 0.6, 2.6, C(0, 0, 0), RGB(50, 50, 60), { Name = "Seat" })
	model.PrimaryPart = seat
	box(model, 2.6, 3.6, 0.6, C(0, 1.8, 1.2), RGB(50, 50, 60))
	box(model, 1.6, 1, 0.7, C(0, 4, 1.2), def.main)
	box(model, 0.5, 0.5, 2.2, C(-1.3, 0.8, 0), def.accent)
	box(model, 0.5, 0.5, 2.2, C(1.3, 0.8, 0), def.accent)
	box(model, 2.8, 0.3, 0.3, C(0, 1.6, 1.6), RGB(255, 210, 40))
	for _, side in { -1, 1 } do
		local rocket = box(model, 0.8, 1.4, 0.8, C(side * 0.9, -0.9, 1), RGB(200, 60, 60))
		local flame = emitter(rocket, "Flame", RGB(255, 170, 40), 2.2, 25)
		flame.Rate = 90
	end
	-- Muñeco del piloto sentado (se quita cuando el piloto "sale").
	local rider = Instance.new("Model")
	rider.Name = "Rider"
	rider.Parent = model
	box(rider, 1.8, 2, 1, C(0, 1.4, 0.4), def.accent)
	box(rider, 1.4, 1.4, 1.4, C(0, 3.1, 0.4), RGB(255, 205, 150))
	box(rider, 1.6, 0.7, 1.6, C(0, 3.8, 0.4), def.main)
	box(rider, 1.8, 0.8, 1.6, C(0, 0.6, -0.5), dark(def.accent, 0.3))
	-- Paracaídas (oculto hasta que se abre).
	local chute = Instance.new("Model")
	chute.Name = "Chute"
	chute.Parent = model
	for i, w in { 9, 7, 4 } do
		local color = i % 2 == 1 and def.main or WHITE
		box(chute, w, 1, w, C(0, 9 + i, 0), color, { Transparency = 1 })
	end
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			box(chute, 0.2, 9, 0.2, C(dx * 2.6, 5.4, dz * 2.6) * CFrame.Angles(math.rad(dz * 17), 0, math.rad(-dx * 17)), WHITE, { Transparency = 1 })
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= seat then
			weld(seat, d)
			d.Anchored = false
			d.Massless = true
		end
	end
	return model
end

function MechaModels.setChute(seatModel, open)
	local chute = seatModel:FindFirstChild("Chute")
	if chute then
		for _, part in chute:GetChildren() do
			if part:IsA("BasePart") then
				part.Transparency = open and 0 or 1
			end
		end
	end
end

function MechaModels.setEmitters(model, name, enabled)
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") and d.Name == name then
			d.Enabled = enabled
		end
	end
end

------------------------------------------------------------------ PILOTO
-- Enemigo a pie hecho de cubos, con Humanoid para andar con MoveTo.
function MechaModels.pilot(def)
	local model = Instance.new("Model")
	model.Name = "Piloto de " .. (def.name or "mecha")
	local skin = RGB(255, 205, 150)
	-- La raíz queda con su base a 2 studs del suelo (HipHeight = 2).
	local root = box(model, 2, 2, 1, C(0, 3, 0), def.accent, { Name = "HumanoidRootPart", Transparency = 1, CanCollide = true })
	model.PrimaryPart = root
	box(model, 2, 2, 1, C(0, 3, 0), def.accent, { Name = "Torso" })
	box(model, 2.1, 0.5, 1.1, C(0, 2.3, 0), dark(def.accent, 0.4))
	box(model, 1.5, 1.5, 1.5, C(0, 4.75, 0), skin, { Name = "Head" })
	box(model, 1.7, 0.8, 1.7, C(0, 5.4, 0), def.main)
	box(model, 1.3, 0.4, 0.2, C(0, 4.9, -0.8), def.glow, { Material = NEON })
	box(model, 0.9, 2, 0.9, C(-1.45, 3, 0), def.main)
	local arm = box(model, 0.9, 0.9, 2, C(1.45, 3.4, -0.6), def.main)
	-- Taladro de mano.
	local drillParts = {}
	for i, w in { 1.2, 0.9, 0.6, 0.3 } do
		table.insert(drillParts, box(model, w, w, 0.5, C(1.45, 3.4, -1.6 - i * 0.5), i % 2 == 1 and RGB(205, 210, 220) or RGB(140, 145, 160)))
	end
	local groups = {
		{ name = "DrillSpin", parts = drillParts, parent = arm, joint = C(1.45, 3.4, -1.8) },
	}
	for _, side in { -1, 1 } do
		local leg = {
			box(model, 0.9, 2, 0.9, C(side * 0.5, 1, 0), dark(def.accent, 0.2)),
			box(model, 1, 0.5, 1.3, C(side * 0.5, 0.25, -0.2), RGB(40, 40, 50)),
		}
		table.insert(groups, { name = side < 0 and "HipL" or "HipR", parts = leg, joint = C(side * 0.5, 2, 0) })
	end
	finish(model, root, groups)
	root.Massless = false

	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.HipHeight = 2
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model
	return model, humanoid
end

------------------------------------------------------------------ OBJETIVOS
-- Todos se construyen anclados, sobre rejilla (medidas enteras y pares) y sin caras
-- coplanares: cada capa es más estrecha que la de abajo y nunca llega a su borde.
local function even(n)
	return math.max(2, math.floor(n / 2 + 0.5) * 2)
end

local SOLID = { CanCollide = true }

-- Pila de capas centradas con un pequeño desplazamiento. widths de abajo a arriba.
local function stack(model, position, layers, rng)
	local y = 0
	local cx, cz = 0, 0
	local previous = nil
	for i, layer in layers do
		local w, d, h = even(layer.w), even(layer.d or layer.w), even(layer.h)
		if previous then
			-- Lo que puede moverse sin asomar por el borde de la capa de abajo.
			local slackX = math.max(0, math.floor((previous.w - w) / 2) - 1)
			local slackZ = math.max(0, math.floor((previous.d - d) / 2) - 1)
			cx = previous.x + rng:NextInteger(-slackX, slackX)
			cz = previous.z + rng:NextInteger(-slackZ, slackZ)
		end
		local part = box(model, w, h, d, C(position + Vector3.new(cx, y + h / 2, cz)), layer.color, layer.extra or SOLID)
		if i == 1 then
			model.PrimaryPart = part
		end
		previous = { w = w, d = d, x = cx, z = cz }
		y += h
	end
	return y, Vector3.new(cx, y, cz)
end

local STYLES = {}

-- MONTAÑAS. Tres siluetas (def.shape): "hill" loma ancha y verde, "mountain" macizo con
-- contrafuertes y cumbre nevada de dos picos, "peak" aguja alta partida en dos con vetas de
-- mineral. Roca clara y cálida abajo, del color del objetivo arriba; hierba, nieve o mineral
-- en las repisas; costillas que rompen las paredes y un pedregal alrededor de la base.
-- Todo cabe en un círculo de radio size / 2; las piezas se apoyan unas en otras sin cruzarse.
local MOUNTAIN_SHAPES = {
	hill     = { layers = 4,  base = 0.66, taper = 0.5,  height = 0.55, grass = 4, lobes = 2, lobeHeight = 0.5,  twin = false, pines = 0.7 },
	mountain = { layers = 7,  base = 0.6,  taper = 0.74, height = 1.25, grass = 3, lobes = 3, lobeHeight = 0.45, twin = true,  pines = 0.45 },
	peak     = { layers = 10, base = 0.52, taper = 0.7,  height = 2,    grass = 1, lobes = 4, lobeHeight = 0.38, twin = true,  pines = 0.15 },
	-- Formas que no son un macizo (form):
	ridge    = { form = "ridge", layers = 5, taper = 0.6,  height = 1.1,  grass = 2, lobes = 0, lobeHeight = 0, twin = false, pines = 0.4 },  -- sierra de tres cumbres en fila
	mesa     = { form = "mesa",  layers = 3, taper = 0.16, height = 0.7,  grass = 3, lobes = 2, lobeHeight = 0.6, twin = false, pines = 0.6 }, -- meseta de paredes rectas y cima plana
	arch     = { form = "arch",  layers = 3, taper = 0.5,  height = 1.3,  grass = 1, lobes = 0, lobeHeight = 0, twin = false, pines = 0.3 },  -- dos pilares y un puente de roca
}
local GRASS, GRASS2 = RGB(112, 184, 92), RGB(96, 166, 84)
local WARM = RGB(206, 182, 140)

local function blend(a, b, t)
	return a:Lerp(b, math.clamp(t, 0, 1))
end

function STYLES.mountain(model, def, position, rng)
	local size = def.size
	-- def.shapes: lista de formas posibles; cada montaña elige una al azar.
	local chosen = def.shapes and def.shapes[rng:NextInteger(1, #def.shapes)] or def.shape
	local shape = MOUNTAIN_SHAPES[chosen or "mountain"] or MOUNTAIN_SHAPES.mountain
	local low = blend(def.color, WARM, 0.55)   -- roca de la mitad baja
	local high = dark(def.color, 0.08)         -- roca de arriba
	local summit = 0

	-- Todo lo que se coloca queda apuntado, para no meter una pieza dentro de otra.
	local placed = {}
	local function clear(w, h, d, x, y, z)
		for _, o in placed do
			if math.abs(x - o.x) < (w + o.w) / 2 - 0.01 and math.abs(z - o.z) < (d + o.d) / 2 - 0.01
				and y < o.y + o.h - 0.01 and o.y < y + h - 0.01 then
				return false
			end
		end
		return true
	end
	local function put(w, h, d, x, y, z, color, extra)
		local part = box(model, w, h, d, C(position + Vector3.new(x, y + h / 2, z)), color, extra or SOLID)
		table.insert(placed, { x = x, y = y, z = z, w = w, h = h, d = d })
		summit = math.max(summit, y + h)
		return part
	end

	-- Cosas que crecen o asoman en una repisa: pino, peñasco o mineral.
	local function ledgeItem(x, y, z, room, t)
		local roll = rng:NextNumber()
		if not clear(room, 8, room, x, y, z) then
			return -- ya hay algo en ese hueco
		end
		if t > 0.55 or roll > 0.85 then
			local w = room >= 4 and 4 or 2
			put(w, w, w, x, y, z, def.top, { CanCollide = true, Material = NEON })
		elseif roll < shape.pines and room >= 4 then
			put(2, 4, 2, x, y, z, RGB(112, 82, 58))
			put(4, 2, 4, x, y + 4, z, RGB(52, 110, 66))
			put(2, 2, 2, x, y + 6, z, RGB(70, 134, 76))
		else
			local w = room >= 4 and 4 or 2
			put(w, 2, w, x, y, z, dark(low, 0.18))
		end
	end

	-- Pila de estratos. Cada uno lleva encima una capa fina de hierba, nieve o roca clara.
	-- Devuelve la lista de estratos { x, z, w, d, bottom, top }.
	local function pile(x, z, w, d, count, total, taper, y0, first, bias)
		if not first and not clear(w, total * 1.25 + count * 2, d, x, y0, z) then
			return nil -- no cabe sin cruzarse con lo que ya hay
		end
		local layers = {}
		local y = y0
		local cx, cz = x, z
		local previous = nil
		for i = 1, count do
			local t = count > 1 and (i - 1) / (count - 1) or 0
			local shrink = 1 - taper * t ^ 0.85
			local lw = math.max(even(w * shrink), 2)
			local ld = math.max(even(d * shrink * rng:NextNumber(0.86, 1)), 2)
			local lh = math.max(even(total / count * rng:NextNumber(0.75, 1.25)), 2)
			if previous then
				-- Se desplaza dentro del estrato de abajo; "bias" empuja la cumbre hacia un lado.
				local slackX = math.max(0, math.floor((previous.w - lw) / 2) - 1)
				local slackZ = math.max(0, math.floor((previous.d - ld) / 2) - 1)
				cx = previous.x + math.clamp(rng:NextInteger(-slackX, slackX) + (bias and bias.X * slackX or 0), -slackX, slackX)
				cz = previous.z + math.clamp(rng:NextInteger(-slackZ, slackZ) + (bias and bias.Z * slackZ or 0), -slackZ, slackZ)
			end
			local height = (y + lh - y0) / math.max(total, 1)
			local rock = blend(low, high, height * 1.3)
			if i % 2 == 0 then
				rock = dark(rock, 0.07)
			end
			local part = put(lw, lh, ld, cx, y, cz, rock)
			if first and i == 1 then
				model.PrimaryPart = part
			end
			-- Costilla: un saliente pegado a una pared alta, para que no quede lisa.
			if lh >= 8 and lw >= 8 and ld >= 8 then
				local alongX = rng:NextNumber() < 0.5
				local sign = rng:NextNumber() < 0.5 and -1 or 1
				local span = alongX and ld or lw
				local rib = math.max(even(span * rng:NextNumber(0.22, 0.4)), 2)
				local slide = rng:NextInteger(-math.floor((span - rib) / 2), math.floor((span - rib) / 2))
				local out = (alongX and lw or ld) / 2 + 1
				if alongX and clear(2, lh - 2, rib, cx + sign * out, y, cz + slide) then
					put(2, lh - 2, rib, cx + sign * out, y, cz + slide, light(rock, 0.06))
				elseif not alongX and clear(rib, lh - 2, 2, cx + slide, y, cz + sign * out) then
					put(rib, lh - 2, 2, cx + slide, y, cz + sign * out, light(rock, 0.06))
				end
			end
			y += lh
			-- Capa de encima: hierba abajo, color de la cumbre arriba, roca clara en medio.
			local cap
			if i <= shape.grass and height < 0.6 then
				cap = (i % 2 == 0) and GRASS2 or GRASS
			elseif height > 0.72 or i == count then
				cap = def.top
			else
				cap = light(rock, 0.1)
			end
			put(lw, 2, ld, cx, y, cz, cap)
			y += 2
			previous = { x = cx, z = cz, w = lw, d = ld, bottom = y - lh - 2, top = y }
			table.insert(layers, previous)
		end
		-- Repisas: lo que sobresale cada estrato respecto al de encima.
		for i = 1, #layers - 1 do
			local a, b = layers[i], layers[i + 1]
			for _ = 1, 3 do
				local alongX = rng:NextNumber() < 0.5
				local sign = rng:NextNumber() < 0.5 and -1 or 1
				local free
				if alongX then
					free = (a.w / 2 - sign * (b.x - a.x)) - b.w / 2
				else
					free = (a.d / 2 - sign * (b.z - a.z)) - b.d / 2
				end
				-- Deja 2 studs junto a la pared para las costillas.
				local room = free >= 8 and 4 or free >= 4 and 2 or 0
				if room > 0 then
					local span = math.max(0, math.floor(((alongX and a.d or a.w) - room) / 2) - 1)
					local slide = rng:NextInteger(-span, span)
					local out = (alongX and a.w or a.d) / 2 - room / 2
					local px = alongX and a.x + sign * out or a.x + slide
					local pz = alongX and a.z + slide or a.z + sign * out
					ledgeItem(px, a.top, pz, room, (a.top - y0) / math.max(total, 1))
				end
			end
		end
		return layers
	end

	local w, d, main
	local total = size * shape.height
	local lean = Vector3.new(rng:NextNumber(-0.7, 0.7), 0, rng:NextNumber(-0.7, 0.7))
	if shape.form == "ridge" then
		-- Sierra: tres macizos en fila, pegados por los lados, con el del centro más alto.
		-- A veces va girada 90 grados.
		local turned = rng:NextNumber() < 0.5
		local long = even(size * 0.32)
		local deep = even(size * rng:NextNumber(0.4, 0.5))
		local order = { 1, rng:NextNumber(0.45, 0.75), rng:NextNumber(0.3, 0.6) }
		for n, offset in { 0, -1, 1 } do
			local x, z = offset * long, 0
			local pw, pd = long, even(deep * (n == 1 and 1 or rng:NextNumber(0.7, 0.9)))
			if turned then
				x, z, pw, pd = z, x, pd, pw
			end
			local built = pile(x, z, pw, pd, n == 1 and shape.layers or shape.layers - 1, total * order[n], shape.taper, 0, n == 1,
				Vector3.new(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6)))
			main = main or built
		end
		w, d = turned and deep or long * 3, turned and long * 3 or deep
	elseif shape.form == "mesa" then
		-- Meseta: paredes casi rectas y una cima grande y llana, con un escalón pegado.
		w = even(size * 0.62)
		d = even(size * rng:NextNumber(0.5, 0.62))
		main = pile(0, 0, w, d, shape.layers, total, shape.taper, 0, true, nil)
		-- Tocones de roca y un pino o dos encima de la cima llana.
		local top = main[#main]
		for _ = 1, 4 do
			local rock = rng:NextInteger(2, 4) * 2
			local x = top.x + rng:NextInteger(-math.floor((top.w - rock) / 4), math.floor((top.w - rock) / 4)) * 2
			local z = top.z + rng:NextInteger(-math.floor((top.d - rock) / 4), math.floor((top.d - rock) / 4)) * 2
			local tall = rng:NextInteger(2, 6) * 2
			if clear(rock, tall + 2, rock, x, top.top, z) then
				put(rock, tall, rock, x, top.top, z, light(high, 0.05))
				put(rock, 2, rock, x, top.top + tall, z, def.top)
			end
		end
	elseif shape.form == "arch" then
		-- Arco: dos pilares de la misma altura y un puente de roca que los une.
		local turned = rng:NextNumber() < 0.5
		local leg = even(size * 0.22)
		local deep = even(size * rng:NextNumber(0.26, 0.34))
		local gap = even(size * 0.3)
		local tall = even(total * 0.62)
		local function across(x, z, pw, pd)
			if turned then
				return z, x, pd, pw
			end
			return x, z, pw, pd
		end
		for n, side in { -1, 1 } do
			local x, z, pw, pd = across(side * (gap / 2 + leg / 2), 0, leg, deep)
			local lower = even(tall * 0.5)
			local base = put(pw, lower, pd, x, 0, z, blend(low, high, 0.15))
			if n == 1 then
				model.PrimaryPart = base
			end
			put(pw, 2, pd, x, lower, z, GRASS)
			put(pw, tall - lower - 2, pd, x, lower + 2, z, dark(blend(low, high, 0.5), 0.05))
			-- Zócalo ancho al pie de cada pilar.
			local fx, fz, fw, fd = across(side * (gap / 2 + leg + 2), 0, 4, deep)
			put(fw, even(lower * 0.6), fd, fx, 0, fz, dark(low, 0.08))
		end
		local span = leg * 2 + gap
		local bx, bz, bw, bd = across(0, 0, span, deep)
		local thick = math.max(even(size * 0.12), 4)
		put(bw, thick, bd, bx, tall, bz, blend(low, high, 0.8))
		put(bw, 2, bd, bx, tall + thick, bz, light(high, 0.1))
		-- Cresta sobre el puente, descentrada.
		local cx, cz, cw, cd = across(rng:NextInteger(-2, 2) * 2, 0, even(span * 0.5), math.max(deep - 4, 2))
		pile(cx, cz, cw, cd, shape.layers, total - tall - thick, shape.taper, tall + thick + 2, false, lean)
		w, d = turned and deep or span, turned and span or deep
		main = {}
	else
		-- Macizo principal, con la cumbre empujada hacia un lado al azar.
		w = even(size * shape.base)
		d = even(size * shape.base * rng:NextNumber(0.85, 1))
		main = pile(0, 0, w, d, shape.layers, total, shape.taper, 0, true, lean)
	end

	-- Segunda cumbre: otra pila más baja sobre una repisa ancha, al lado de la principal.
	if shape.twin then
		for i = 2, #main - 2 do
			local a, b = main[i], main[i + 1]
			local freeX = (a.w / 2 + (b.x - a.x)) - b.w / 2 -- hueco en el lado -X
			if freeX >= 6 and a.d >= 6 then
				local tw = even(math.min(freeX - 2, a.w * 0.4))
				local td = even(math.min(a.d - 2, tw * 1.2))
				pile(a.x - a.w / 2 + tw / 2 + 1, a.z, tw, td, 3, (summit - a.top) * rng:NextNumber(0.45, 0.7), 0.6, a.top, false, nil)
				break
			end
		end
	end

	-- Contrafuertes: lomas pegadas a los lados de la base, que rompen el contorno cuadrado.
	local sides = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	for i = #sides, 2, -1 do
		local k = rng:NextInteger(1, i)
		sides[i], sides[k] = sides[k], sides[i]
	end
	local reach = math.max(even(size * 0.5 - math.max(w, d) / 2), 2) -- lo que cabe hasta el radio
	for n = 1, math.min(shape.lobes, 4) do
		local side = sides[n]
		local alongX = side[1] ~= 0
		local span = alongX and d or w
		local lw = math.max(even(span * rng:NextNumber(0.34, 0.6)), 4)
		local ld = math.max(even(reach * rng:NextNumber(0.7, 1)), 2)
		local slide = rng:NextInteger(-math.floor((span - lw) / 2), math.floor((span - lw) / 2))
		local out = (alongX and w or d) / 2 + ld / 2
		local lx = alongX and side[1] * out or slide
		local lz = alongX and slide or side[2] * out
		local height = total * shape.lobeHeight * rng:NextNumber(0.5, 1)
		pile(lx, lz, alongX and ld or lw, alongX and lw or ld, rng:NextInteger(2, 3), height, 0.4, 0, false, nil)
	end

	-- Pedregal: peñascos grandes y cascotes alrededor, fuera del macizo (no estorban el paso).
	local loose = { CanCollide = false }
	for i = 1, 8 do
		local a = (i + rng:NextNumber() * 0.8) * math.pi / 4
		local rock = math.max(even(size * rng:NextNumber(0.06, 0.16)), 2)
		local r = size * 0.74 + rock
		local x, z = math.floor(math.cos(a) * r / 2) * 2, math.floor(math.sin(a) * r / 2) * 2
		local color = dark(low, 0.1 + (i % 3) * 0.06)
		local fits = clear(rock + 4, rock + 2, rock + 4, x, 0, z)
		if fits then
			box(model, rock, rock, rock, C(position + Vector3.new(x, rock / 2, z)), color, loose)
			table.insert(placed, { x = x, y = 0, z = z, w = rock + 4, h = rock + 2, d = rock + 4 })
		end
		if fits and rock >= 6 then
			box(model, rock - 4, 2, rock - 4, C(position + Vector3.new(x, rock + 1, z)), i % 2 == 0 and GRASS or light(color, 0.08), loose)
			box(model, 2, 2, 2, C(position + Vector3.new(x + rock / 2 + 1, 1, z)), dark(color, 0.1), loose)
		end
	end
	return summit
end

-- Torre de chatarra: bloques de colores apilados con una antena luminosa.
function STYLES.scrap(model, def, position, rng)
	local size = def.size
	local palette = { def.color, dark(def.color, 0.3), light(def.color, 0.25), RGB(90, 95, 110), RGB(200, 120, 50) }
	local layers = {}
	local w = size
	for i = 1, 7 do
		table.insert(layers, {
			w = w, d = w * rng:NextNumber(0.7, 1), h = size * rng:NextNumber(0.12, 0.2),
			color = palette[rng:NextInteger(1, #palette)],
		})
		w = math.max(w * rng:NextNumber(0.72, 0.9), 4)
	end
	local top, tip = stack(model, position, layers, rng)
	box(model, 2, even(size * 0.4), 2, C(position + tip + Vector3.new(0, even(size * 0.4) / 2, 0)), RGB(70, 75, 90), SOLID)
	box(model, 4, 2, 4, C(position + tip + Vector3.new(0, even(size * 0.4) + 1, 0)), def.top, { Material = NEON })
	return top + even(size * 0.4) + 2
end

-- Agujas de cristal: una aguja central alta y varias más bajas alrededor.
function STYLES.spire(model, def, position, rng)
	local size = def.size
	local glassy = { CanCollide = true, Material = Enum.Material.Glass, Transparency = 0.15 }
	local function needle(offset, width, height, primary)
		local layers = {}
		for i = 1, 4 do
			local t = (i - 1) / 3
			table.insert(layers, {
				w = math.max(width * (1 - 0.7 * t), 2), h = height * (0.34 - 0.06 * i),
				color = i == 4 and def.top or (i % 2 == 0 and light(def.color, 0.2) or def.color),
				extra = i == 4 and { CanCollide = true, Material = NEON } or glassy,
			})
		end
		local holder = model
		if not primary then
			holder = Instance.new("Model")
			holder.Parent = model
		end
		return stack(holder, position + offset, layers, rng)
	end
	local top = needle(Vector3.zero, size * 0.45, size * 1.8, true)
	for i = 1, 4 do
		local a = (i + rng:NextNumber(-0.2, 0.2)) * math.pi / 2
		local r = size * 0.5
		needle(Vector3.new(math.floor(math.cos(a) * r), 0, math.floor(math.sin(a) * r)), size * 0.25, size * rng:NextNumber(0.6, 1.1), false)
	end
	return top
end

-- Volcán: cono escalonado con cráter de lava brillante.
function STYLES.volcano(model, def, position, rng)
	local size = def.size
	local layers = {}
	for i = 1, 5 do
		local t = (i - 1) / 4
		table.insert(layers, { w = size * (1 - 0.6 * t), h = size * 0.16, color = dark(def.color, 0.25 * (1 - t)) })
	end
	local top, tip = stack(model, position, layers, rng)
	local crater = even(size * 0.28)
	local lava = box(model, crater, 2, crater, C(position + tip + Vector3.new(0, 1, 0)), def.top, { Material = NEON, CanCollide = true })
	local glow = Instance.new("PointLight")
	glow.Color = def.top
	glow.Range = size
	glow.Parent = lava
	for i = 1, 3 do -- ríos de lava bajando por un lado distinto cada uno
		local a = i * math.pi * 2 / 3 + rng:NextNumber(0, 0.5)
		local r = size * 0.5 + 1
		box(model, 2, 2, 2, C(position + Vector3.new(math.floor(math.cos(a) * r), 1, math.floor(math.sin(a) * r))), def.top, { Material = NEON })
	end
	return top + 2
end

-- Trozo de cielo flotante: placas de cristal alrededor de un núcleo brillante.
function STYLES.shard(model, def, position, rng)
	local size = def.size
	local glassy = { CanCollide = true, Material = Enum.Material.Glass, Transparency = 0.2 }
	local coreSize = even(size * 0.4)
	local core = box(model, coreSize, coreSize, coreSize, C(position + Vector3.new(0, 6 + coreSize / 2, 0)), def.top, { CanCollide = true, Material = NEON })
	model.PrimaryPart = core
	local y = 2
	for i = 1, 6 do
		local w, d = even(size * rng:NextNumber(0.5, 0.9)), even(size * rng:NextNumber(0.5, 0.9))
		-- Cada placa a su altura (nunca dos a la misma) y de tamaño distinto.
		box(model, w + i % 2, 2, d + i % 2, C(position + Vector3.new(rng:NextInteger(-3, 3), y + 1, rng:NextInteger(-3, 3))),
			i % 2 == 0 and def.color or light(def.color, 0.3), glassy)
		y += even(size * 0.16) + 1
	end
	return math.max(y, 6 + coreSize)
end

-- Estrella: cruz de tres ejes de neón que flota sobre un pedestal.
function STYLES.star(model, def, position, rng)
	local size = def.size
	local arm = even(size * 0.9)
	local thick = even(size * 0.3)
	local centre = position + Vector3.new(0, 4 + arm / 2, 0)
	local extra = { CanCollide = true, Material = NEON }
	local core = box(model, thick + 2, thick + 2, thick + 2, C(centre), def.top, extra)
	model.PrimaryPart = core
	box(model, arm, thick, thick, C(centre), def.color, extra)
	box(model, thick - 1, arm, thick - 1, C(centre), def.color, extra)
	box(model, thick - 2, thick - 2, arm, C(centre), def.color, extra)
	local glow = Instance.new("PointLight")
	glow.Color = def.color
	glow.Range = size * 1.5
	glow.Brightness = 2
	glow.Parent = core
	for _ = 1, 5 do
		box(model, 1, 1, 1, C(centre + Vector3.new(rng:NextInteger(-arm, arm), rng:NextInteger(-3, arm / 2), rng:NextInteger(-arm, arm)) * 0.7), WHITE, { Material = NEON })
	end
	return 4 + arm
end

-- Planetoide: cubo con casquete, cráteres y un anillo.
function STYLES.planet(model, def, position, rng)
	local size = def.size
	local body = even(size * 0.75)
	local centre = position + Vector3.new(0, 3 + body / 2, 0)
	local core = box(model, body, body, body, C(centre), def.color, SOLID)
	model.PrimaryPart = core
	box(model, body - 4, 2, body - 4, C(centre + Vector3.new(0, body / 2 + 1, 0)), light(def.color, 0.35), SOLID)
	box(model, body + 2, even(body * 0.2), body + 2, C(centre + Vector3.new(0, -even(body * 0.15), 0)), dark(def.color, 0.25), SOLID)
	box(model, even(size * 1.3), 1, even(size * 1.3), C(centre + Vector3.new(0, 3, 0)), def.top, { Material = NEON, Transparency = 0.25 })
	for i = 1, 3 do
		local w = even(body * rng:NextNumber(0.15, 0.25))
		local face = i == 1 and Vector3.new(1, 0, 0) or i == 2 and Vector3.new(0, 0, 1) or Vector3.new(-1, 0, 0)
		box(model, w, w, w, C(centre + face * (body / 2) + Vector3.new(0, body * 0.3, 0)), dark(def.color, 0.4), SOLID)
	end
	return 3 + body + 2
end

-- Galaxia en miniatura: núcleo brillante y brazos en espiral hechos de cubitos de luz.
function STYLES.galaxy(model, def, position, rng)
	local size = def.size
	local centre = position + Vector3.new(0, size * 0.45, 0)
	local coreSize = even(size * 0.22)
	local core = box(model, coreSize, coreSize, coreSize, C(centre), def.top, { CanCollide = true, Material = NEON })
	model.PrimaryPart = core
	box(model, coreSize + 4, 2, coreSize + 4, C(centre), def.color, { CanCollide = true, Material = NEON, Transparency = 0.3 })
	local glow = Instance.new("PointLight")
	glow.Color = def.color
	glow.Range = math.min(size * 1.5, 60)
	glow.Brightness = 3
	glow.Parent = core
	local arms = 3
	for arm = 0, arms - 1 do
		for i = 1, 9 do
			local t = i / 9
			local angle = arm * math.pi * 2 / arms + t * 3.4
			local r = size * (0.16 + 0.42 * t)
			local w = math.max(1, math.floor(size * 0.07 * (1.2 - t)))
			local offset = Vector3.new(math.floor(math.cos(angle) * r), rng:NextInteger(-1, 1), math.floor(math.sin(angle) * r))
			box(model, w, w, w, C(centre + offset), i % 3 == 0 and WHITE or (i % 2 == 0 and def.color or light(def.color, 0.35)), { CanCollide = true, Material = NEON })
		end
	end
	-- Pedestal fino para que se vea flotando.
	box(model, 2, size * 0.45 - coreSize / 2, 2, C(position + Vector3.new(0, (size * 0.45 - coreSize / 2) / 2, 0)), dark(def.color, 0.5), { Transparency = 0.5 })
	return size * 0.45 + coreSize
end

-- Construye un objetivo taladrable según def.style. Devuelve el modelo.
function MechaModels.target(def, position, rng)
	local model = Instance.new("Model")
	model.Name = def.id
	local build = STYLES[def.style] or STYLES.mountain
	local topY = build(model, def, position, rng)
	model:SetAttribute("Radius", def.size / 2)
	model:SetAttribute("TopY", topY)
	return model
end

------------------------------------------------------------------ ESCENARIO
-- Plataforma con rayas de aviso y cuatro torres. Devuelve la losa central.
function MechaModels.pad(parent, cf, title, color, towers)
	local model = Instance.new("Model")
	model.Name = "Plataforma"
	model.Parent = parent
	local solid = { CanCollide = true }
	box(model, 50, 1, 50, cf * C(0, 0.5, 0), RGB(55, 60, 75), solid)
	local slab = box(model, 40, 1.5, 40, cf * C(0, 0.75, 0), RGB(95, 100, 120), { CanCollide = true, Name = "Pad" })
	-- Rayas amarillas y negras en el borde.
	for i = -5, 5 do
		local stripe = i % 2 == 0 and RGB(255, 210, 40) or RGB(30, 30, 35)
		for _, side in { -1, 1 } do
			box(model, 4, 2, 4, cf * C(i * 4, 1, side * 22), stripe, solid)
			if math.abs(i) < 5 then -- las esquinas ya las ponen las filas de arriba y abajo
				box(model, 4, 2, 4, cf * C(side * 22, 1, i * 4), stripe, solid)
			end
		end
	end
	-- Cruz luminosa en el centro.
	box(model, 26, 0.5, 2, cf * C(0, 1.5, 0), color, { Material = NEON })
	box(model, 2, 0.5, 10, cf * C(0, 1.5, 8), color, { Material = NEON })
	box(model, 2, 0.5, 10, cf * C(0, 1.5, -8), color, { Material = NEON })
	if towers then
		for _, dx in { -1, 1 } do
			for _, dz in { -1, 1 } do
				box(model, 4, 34, 4, cf * C(dx * 26, 17, dz * 26), RGB(70, 75, 90), solid)
				local top = box(model, 5, 2, 5, cf * C(dx * 26, 35, dz * 26), color, { Material = NEON })
				box(model, 1.2, 10, 1.2, cf * C(dx * 26, 41, dz * 26), RGB(230, 60, 60))
				local lamp = Instance.new("PointLight")
				lamp.Color = color
				lamp.Range = 40
				lamp.Parent = top
			end
		end
	end
	MechaModels.billboard(slab, title, UDim2.fromScale(44, 8), Vector3.new(0, 30, 0), color)
	return slab, model
end

-- Puerta de hangar: dos pilares y un dintel con el nombre.
function MechaModels.gate(parent, cf, title, color)
	local model = Instance.new("Model")
	model.Name = "Puerta"
	model.Parent = parent
	local solid = { CanCollide = true }
	for _, side in { -1, 1 } do
		box(model, 8, 46, 8, cf * C(side * 30, 23, 0), RGB(70, 75, 90), solid)
		box(model, 9, 3, 9, cf * C(side * 30, 12, 0), color, { Material = NEON })
		box(model, 9, 3, 9, cf * C(side * 30, 34, 0), color, { Material = NEON })
	end
	local beam = box(model, 70, 8, 9, cf * C(0, 50, 0), RGB(55, 60, 75), solid)
	MechaModels.billboard(beam, title, UDim2.fromScale(64, 9), Vector3.new(0, 10, 0), color)
	return model
end

-- Consola con pantalla para la tienda de mechas. Devuelve la pieza del mostrador.
function MechaModels.console(parent, cf, color)
	local model = Instance.new("Model")
	model.Name = "Consola"
	model.Parent = parent
	local desk = box(model, 6, 3, 3, cf * C(0, 1.5, 0), RGB(70, 75, 90), { CanCollide = true, Name = "Desk" })
	-- Pantalla apoyada en la mesa, con su cristal pegado delante y los botones encima.
	box(model, 5.4, 3.4, 0.5, cf * C(0, 4.7, 1), RGB(30, 30, 40), { CanCollide = true })
	box(model, 4.8, 2.8, 0.2, cf * C(0, 4.7, 0.65), color, { Material = NEON })
	box(model, 1, 0.3, 1, cf * C(-1.6, 3.15, -0.6), RGB(255, 80, 80), { Material = NEON })
	box(model, 1, 0.3, 1, cf * C(0, 3.15, -0.6), RGB(255, 210, 40), { Material = NEON })
	box(model, 1, 0.3, 1, cf * C(1.6, 3.15, -0.6), RGB(90, 220, 120), { Material = NEON })
	return desk, model
end

------------------------------------------------------------------ ROTURAS
-- Rompe un modelo en pedazos que salen volando. Lo usa el servidor.
function MechaModels.shatter(model, origin, force, lifetime)
	local Debris = game:GetService("Debris")
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Transparency >= 1 then
				d:Destroy()
			else
				table.insert(parts, d)
			end
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("BillboardGui") or d:IsA("Humanoid") then
			d:Destroy()
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "Pedazos"
	folder.Parent = workspace
	for _, part in parts do
		part.Anchored = false
		part.CanCollide = true
		part.CanQuery = false
		part.Massless = false
		part.CollisionGroup = MechaModels.DEBRIS_GROUP
		part.Parent = folder
		local away = part.Position - origin
		if away.Magnitude < 0.1 then
			away = Vector3.new(0, 1, 0)
		end
		part.AssemblyLinearVelocity = away.Unit * force * (0.5 + math.random()) + Vector3.new(0, force * 0.6, 0)
		part.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
	end
	model:Destroy()
	Debris:AddItem(folder, lifetime or 5)
	return folder
end
MechaModels.DEBRIS_GROUP = "MechaDebris"

return MechaModels
