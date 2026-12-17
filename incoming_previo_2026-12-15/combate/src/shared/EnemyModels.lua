-- Enemigos originales estilo cubo: mechas con la cara en el pecho, mandíbula
-- que se abre, hombreras, mochila con tubos de escape y un brazo-taladro.
-- Cada zona les pone su tocado (seta, cristales, casco de minero...) y cada
-- tipo de enemigo tiene su silueta. Todo hecho con piezas, sin assets.
--
-- Estructura del modelo (la usan CombatService y los controladores):
--   Model (tag "DrillEnemy")
--     Root        Part invisible, anclada; el servidor mueve el modelo con PivotTo.
--     Body        el torso. Arm = brazo del taladro. Fist = brazo del puño.
--     Jaw         mandíbula. LegL, LegR = patas.
--     Bit         Model con las piezas de la broca.
--     Tip         Attachment en Root en la punta de la broca (punto de choque).
--   Articulaciones (Motor6D dentro de Root, salvo Spin que está en Arm). El
--   cliente las anima con Motor6D.Transform, que no se replica ni choca con
--   el movimiento del servidor:
--     BodyJoint, JawJoint, LegLJoint, LegRJoint, ArmJoint (taladro), FistJoint, Spin (broca)
--   Atributos: Size (tamaño base), TipAhead y TipSide (dónde queda la punta
--   de la broca respecto al centro, en studs).
--
-- Regla de construcción: ninguna pieza se mete dentro de otra ni queda en el
-- aire. Todas se colocan con on(), que apoya una pieza a ras sobre una cara de
-- otra; por eso no hay piezas giradas salvo los tramos de la broca, que giran
-- sobre su propio eje.
local Shared = script.Parent
local Models = require(Shared.Models)

local P = Models.P
local C = CFrame.new
local RAD = math.rad
local RGB = Color3.fromRGB

local EnemyModels = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local GOLD = RGB(255, 205, 60)
local BONE = RGB(245, 245, 235)
local STEEL = RGB(200, 200, 215)
local NEON = Enum.Material.Neon
local METAL = Enum.Material.Metal

-- Proporciones del torso de cada tipo (en veces el tamaño): ancho, alto, fondo.
local SHAPES = {
	Grunt    = { w = 1.0,  h = 1.0,  d = 1.0 },
	Swarm    = { w = 1.0,  h = 0.9,  d = 1.0 },
	Charger  = { w = 1.1,  h = 0.85, d = 1.2 },  -- bajo y alargado, como un toro
	Shooter  = { w = 0.85, h = 1.15, d = 0.85 }, -- alto y estrecho
	Brute    = { w = 1.25, h = 1.05, d = 1.05 }, -- un armario
	Burrower = { w = 1.0,  h = 0.8,  d = 1.1 },  -- achaparrado
	Shield   = { w = 1.0,  h = 1.0,  d = 1.0 },
	Boss     = { w = 1.15, h = 1.1,  d = 1.05 },
}

-- look: { name, body, accent, size, kind, theme }  elite: más grande, con cuernos dorados.
-- kind = tipo de enemigo (silueta). theme = número de zona (tocado).
function EnemyModels.enemy(look, elite: boolean?)
	local s = look.size * (elite and 1.35 or 1)
	local kind = SHAPES[look.kind] and look.kind or "Grunt"
	local shape = SHAPES[kind]
	local W, H, D = s * shape.w, s * shape.h, s * shape.d
	local T = math.min(0.2, s * 0.04) -- grosor de las placas de la cara
	local body, accent = look.body, look.accent
	local dark = body:Lerp(BLACK, 0.55)
	local light = body:Lerp(WHITE, 0.28)
	local model = Instance.new("Model")
	model.Name = look.name

	-- El origen (Root) está en el suelo, mirando a -Z.
	local root = P(model, {
		Name = "Root", Size = Vector3.new(s, s * 1.6, s), CFrame = C(0, s * 0.8, 0),
		Transparency = 1, CanCollide = false, CastShadow = false,
	})
	model.PrimaryPart = root
	-- Pivote en el suelo para que PivotTo coloque los pies.
	root.PivotOffset = C(0, -s * 0.8, 0)

	-- Cada pieza pertenece a un grupo; cada grupo se mueve como un bloque.
	local groups = {} -- [nombre] = { main = Part, parts = { Part }, joint = CFrame }
	-- Crea una pieza: centro c y tamaño z (Vector3). Devuelve { c, z } para apoyar otras encima.
	local function B(groupName: string, c: Vector3, z: Vector3, color: Color3, material: Enum.Material?, name: string?)
		local part = P(model, { Name = name or "Part", Size = z, CFrame = C(c), Color = color, Material = material or Enum.Material.SmoothPlastic })
		local group = groups[groupName]
		if not group then
			group = { main = part, parts = {} }
			groups[groupName] = group
		end
		table.insert(group.parts, part)
		return { c = c, z = z, part = part }
	end
	-- Apoya una pieza nueva a ras sobre una cara de otra. u, v la desplazan por
	-- esa cara: en top/bottom son (x, z); en front/back, (x, y); en left/right, (y, z).
	local function on(base, face: string, groupName: string, sx: number, sy: number, sz: number, u: number?, v: number?, color: Color3, material: Enum.Material?, name: string?)
		local a, b = u or 0, v or 0
		local offset
		if face == "top" then
			offset = Vector3.new(a, base.z.Y / 2 + sy / 2, b)
		elseif face == "bottom" then
			offset = Vector3.new(a, -(base.z.Y / 2 + sy / 2), b)
		elseif face == "front" then
			offset = Vector3.new(a, b, -(base.z.Z / 2 + sz / 2))
		elseif face == "back" then
			offset = Vector3.new(a, b, base.z.Z / 2 + sz / 2)
		elseif face == "left" then
			offset = Vector3.new(-(base.z.X / 2 + sx / 2), a, b)
		else
			offset = Vector3.new(base.z.X / 2 + sx / 2, a, b)
		end
		return B(groupName, base.c + offset, Vector3.new(sx, sy, sz), color, material, name)
	end

	---------------------------------------------------------------- TORSO
	-- Alturas (en veces s): pies 0-0,12 · patas 0,12-0,30 · cadera 0,30-0,44 · torso desde 0,44.
	local hipY = s * 0.44
	local torso = B("Body", Vector3.new(0, hipY + H / 2, 0), Vector3.new(W, H, D), body, nil, "Body")
	groups.Body.joint = C(0, hipY, 0) -- se balancea desde la cadera
	on(torso, "bottom", "Body", W * 0.7, s * 0.14, D * 0.6, 0, 0, dark)
	local cap = on(torso, "top", "Body", W + s * 0.06, s * 0.12, D + s * 0.06, 0, 0, accent)

	-- Cara: placa clara, ojos de neón con pupila, cejas en escalón, rejillas y boca.
	local plate = on(torso, "front", "Body", W * 0.86, H * 0.86, T, 0, 0, light)
	for _, side in { -1, 1 } do
		local eye = on(plate, "front", "Body", W * 0.24, H * 0.14, T, side * W * 0.22, H * 0.16, accent, NEON, "Eye")
		on(eye, "front", "Body", W * 0.07, H * 0.08, T / 2, -side * W * 0.04, 0, dark)
		on(plate, "front", "Body", W * 0.32, H * 0.08, T * 1.5, side * W * 0.22, H * 0.27, dark)
		on(plate, "front", "Body", W * 0.1, H * 0.06, T * 1.5, side * W * 0.05, H * 0.2, dark)
		for i = 0, 2 do
			on(plate, "front", "Body", W * 0.1, H * 0.03, T / 2, side * W * 0.36, -H * 0.02 - i * H * 0.07, dark)
		end
	end
	local mouth = on(plate, "front", "Body", W * 0.54, H * 0.16, T, 0, -H * 0.16, dark)
	for i = -2, 2 do
		on(mouth, "front", "Body", W * 0.07, H * 0.07, T / 2, i * W * 0.1, H * 0.045, BONE)
	end
	-- Mandíbula: grupo aparte para que se abra al rugir y al atacar.
	local jaw = on(plate, "front", "Jaw", W * 0.6, H * 0.14, T * 2, 0, -H * 0.31, body:Lerp(BLACK, 0.25), nil, "Jaw")
	for i = -2, 1 do
		on(jaw, "top", "Jaw", W * 0.07, H * 0.06, T, i * W * 0.1 + W * 0.05, -T / 2, BONE)
	end
	groups.Jaw.joint = C(jaw.c + Vector3.new(0, H * 0.07, T))

	-- Franjas de energía en los costados y mochila con tubos de escape.
	for _, side in { "left", "right" } do
		on(torso, side, "Body", T / 2, H * 0.5, D * 0.1, -H * 0.1, D * 0.34, accent, NEON)
	end
	if kind ~= "Swarm" then
		local pack = on(torso, "back", "Body", W * 0.6, H * 0.5, s * 0.18, 0, H * 0.1, dark)
		on(pack, "back", "Body", W * 0.3, H * 0.12, T / 2, 0, 0, accent, NEON)
		for _, side in { -1, 1 } do
			if kind == "Shooter" and side == 1 then
				-- Lanzabrocas: antena con mira en lugar de un tubo.
				local pole = on(pack, "top", "Body", s * 0.07, s * 0.6, s * 0.07, side * W * 0.18, 0, dark)
				on(pole, "top", "Body", s * 0.18, s * 0.18, s * 0.18, 0, 0, RGB(255, 70, 70), NEON)
			else
				local pipe = on(pack, "top", "Body", s * 0.1, s * 0.22, s * 0.1, side * W * 0.18, 0, STEEL, METAL)
				on(pipe, "top", "Body", s * 0.1, s * 0.05, s * 0.1, 0, 0, accent, NEON)
			end
		end
	end

	---------------------------------------------------------------- HOMBRERAS
	local big = kind == "Brute" or kind == "Boss"
	local padW, padH, padD = s * (big and 0.4 or 0.2), s * (big and 0.4 or 0.24), s * (big and 0.6 or 0.5)
	if kind ~= "Swarm" then
		for _, side in { "left", "right" } do
			local pad = on(torso, side, "Body", padW, padH, padD, H / 2 - padH / 2, -s * 0.05, dark)
			local out = side == "left" and -1 or 1
			if big then
				on(pad, "top", "Body", s * 0.16, s * 0.1, s * 0.16, out * s * 0.1, 0, accent, NEON)
			end
			if kind == "Charger" then
				-- Embestidor: cuernos hacia delante, uno en cada hombrera.
				local horn = on(pad, "front", "Body", s * 0.12, s * 0.12, s * 0.4, 0, 0, BONE)
				on(horn, "front", "Body", s * 0.07, s * 0.07, s * 0.12, 0, 0, accent, NEON)
			end
		end
	end

	---------------------------------------------------------------- CABEZA (tapa)
	if elite then
		for _, side in { -1, 1 } do
			on(cap, "top", "Body", s * 0.14, s * 0.4, s * 0.14, side * (W / 2 - s * 0.09), 0, GOLD, NEON)
		end
	end
	if kind == "Burrower" then
		on(cap, "front", "Body", s * 0.24, s * 0.12, s * 0.1, 0, 0, RGB(255, 250, 200), NEON) -- lámpara de topo
	end
	local function shards(color: Color3, scale: number)
		on(cap, "top", "Body", s * 0.14, s * 0.5 * scale, s * 0.14, 0, 0, color, NEON)
		on(cap, "top", "Body", s * 0.1, s * 0.3 * scale, s * 0.1, -s * 0.16, s * 0.08, color, NEON)
		on(cap, "top", "Body", s * 0.1, s * 0.36 * scale, s * 0.1, s * 0.15, -s * 0.06, color, NEON)
	end
	local function helmet(color: Color3, lamp: boolean)
		local dome = on(cap, "top", "Body", s * 0.5, s * 0.16, s * 0.6, 0, 0, color)
		on(dome, "top", "Body", s * 0.12, s * 0.06, s * 0.6, 0, 0, color:Lerp(WHITE, 0.3))
		if lamp then
			on(dome, "front", "Body", s * 0.16, s * 0.1, s * 0.08, 0, s * 0.02, RGB(255, 250, 200), NEON)
		else
			on(dome, "front", "Body", s * 0.5, s * 0.05, s * 0.12, 0, -s * 0.055, color)
		end
	end
	local theme = look.theme
	if kind == "Boss" then
		-- Jefe: corona de cuatro puntas con una gema en el centro.
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				on(cap, "top", "Body", s * 0.16, s * 0.4, s * 0.16, sx * (W / 2 - s * 0.1), sz * (D / 2 - s * 0.1), GOLD, NEON)
			end
		end
		local gem = on(cap, "top", "Body", s * 0.3, s * 0.14, s * 0.3, 0, 0, GOLD)
		on(gem, "top", "Body", s * 0.18, s * 0.36, s * 0.18, 0, 0, accent, NEON)
	elseif kind == "Swarm" then
		on(cap, "top", "Body", s * 0.1, s * 0.3, D * 0.5, 0, 0, accent) -- cresta
	elseif theme == 1 then -- Pradera: mechón de hierba
		local green = RGB(110, 200, 80)
		on(cap, "top", "Body", s * 0.08, s * 0.2, s * 0.08, -s * 0.12, 0, green)
		on(cap, "top", "Body", s * 0.08, s * 0.3, s * 0.08, 0, s * 0.05, green)
		on(cap, "top", "Body", s * 0.08, s * 0.16, s * 0.08, s * 0.12, -s * 0.05, green)
	elseif theme == 2 then -- Bosque de Setas: una seta en la cabeza
		local stem = on(cap, "top", "Body", s * 0.24, s * 0.45, s * 0.24, 0, 0, RGB(240, 230, 210))
		local hat = on(stem, "top", "Body", s * 0.8, s * 0.2, s * 0.8, 0, 0, RGB(220, 60, 60))
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				on(hat, "top", "Body", s * 0.14, s * 0.05, s * 0.14, sx * s * 0.2, sz * s * 0.2, WHITE)
			end
		end
	elseif theme == 3 then -- Playa de Coral: rama de coral
		local coral = RGB(255, 120, 150)
		local trunk = on(cap, "top", "Body", s * 0.14, s * 0.3, s * 0.14, 0, 0, coral)
		on(trunk, "left", "Body", s * 0.14, s * 0.1, s * 0.1, s * 0.05, 0, coral)
		on(trunk, "right", "Body", s * 0.14, s * 0.1, s * 0.1, -s * 0.05, 0, coral)
		on(trunk, "top", "Body", s * 0.1, s * 0.14, s * 0.1, 0, 0, RGB(255, 190, 210), NEON)
	elseif theme == 4 then -- Cantera: casco de obra
		helmet(RGB(245, 200, 50), false)
	elseif theme == 5 then -- Cueva de Cristal
		shards(RGB(190, 110, 255), 1)
	elseif theme == 6 then -- Mina Abandonada: casco con lámpara
		helmet(RGB(200, 120, 50), true)
	elseif theme == 7 then -- Gruta Helada: carámbanos
		shards(RGB(160, 230, 255), 0.85)
	elseif theme == 8 then -- Volcán: brasas
		shards(RGB(255, 120, 30), 0.6)
	elseif theme == 9 then -- Desierto de Ruinas: tocado de faraón
		local base = on(cap, "top", "Body", s * 0.5, s * 0.24, s * 0.5, 0, 0, GOLD)
		local stripe = on(base, "top", "Body", s * 0.5, s * 0.06, s * 0.5, 0, 0, RGB(40, 90, 200))
		on(stripe, "top", "Body", s * 0.36, s * 0.06, s * 0.36, 0, 0, GOLD)
		on(base, "front", "Body", s * 0.1, s * 0.2, s * 0.08, 0, 0, RGB(60, 200, 255), NEON)
	elseif theme == 10 then -- Islas Flotantes: nubecilla
		local puff = on(cap, "top", "Body", s * 0.4, s * 0.16, s * 0.4, 0, 0, WHITE)
		on(puff, "top", "Body", s * 0.26, s * 0.12, s * 0.26, s * 0.03, 0, WHITE)
	elseif theme == 11 then -- Chatarrería: antena y engranaje
		local pole = on(cap, "top", "Body", s * 0.06, s * 0.5, s * 0.06, -s * 0.12, 0, dark)
		on(pole, "top", "Body", s * 0.12, s * 0.12, s * 0.12, 0, 0, RGB(255, 70, 70), NEON)
		local gear = on(cap, "top", "Body", s * 0.2, s * 0.1, s * 0.2, s * 0.12, s * 0.05, STEEL, METAL)
		on(gear, "top", "Body", s * 0.1, s * 0.08, s * 0.1, 0, 0, STEEL, METAL)
	elseif theme == 12 then -- Cumbre de la Tormenta: pararrayos
		local rod = on(cap, "top", "Body", s * 0.08, s * 0.6, s * 0.08, 0, 0, STEEL, METAL)
		local cross = on(rod, "top", "Body", s * 0.3, s * 0.06, s * 0.08, 0, 0, STEEL, METAL)
		on(cross, "top", "Body", s * 0.14, s * 0.14, s * 0.14, 0, 0, RGB(255, 240, 90), NEON)
	else
		on(cap, "top", "Body", s * 0.1, s * 0.3, D * 0.5, 0, 0, accent) -- cresta
	end

	---------------------------------------------------------------- PATAS
	for _, side in { -1, 1 } do
		local name = side < 0 and "LegL" or "LegR"
		local shin = B(name, Vector3.new(side * W * 0.22, s * 0.21, 0), Vector3.new(s * 0.24, s * 0.18, s * 0.24), dark, nil, name)
		on(shin, "front", name, s * 0.2, s * 0.12, s * 0.06, 0, 0, light) -- rodillera
		local foot = on(shin, "bottom", name, s * 0.34, s * 0.12, s * 0.46, 0, -s * 0.08, accent)
		if kind == "Burrower" then
			for _, claw in { -1, 1 } do
				on(foot, "front", name, s * 0.08, s * 0.08, s * 0.16, claw * s * 0.1, 0, BONE) -- garras para cavar
			end
		end
		groups[name].joint = C(side * W * 0.22, s * 0.3, 0)
	end

	---------------------------------------------------------------- BRAZOS
	-- Los brazos salen del costado, por debajo de la hombrera, y llegan justo
	-- hasta el frente del torso.
	local armY = math.min(-s * 0.05, H / 2 - padH - s * 0.17) -- respecto al centro del torso
	local armZ = s * 0.1 - D / 4
	local armLen = D / 2

	-- Brazo derecho: puño cuadrado (enorme en los pisones).
	local fistArm = on(torso, "right", "Fist", s * 0.22, s * 0.22, armLen, armY, armZ, dark, nil, "Fist")
	local knuckleSize = s * (kind == "Brute" and 0.5 or 0.32)
	local knuckleTall = math.min(knuckleSize, s * 0.34)
	local knuckle = on(fistArm, "front", "Fist", knuckleSize, knuckleTall, s * 0.3, knuckleSize / 2 - s * 0.11, 0, accent)
	if kind ~= "Shield" then
		on(knuckle, "front", "Fist", knuckleSize * 0.7, knuckleTall * 0.3, T / 2, 0, 0, dark) -- nudillos
	end
	groups.Fist.joint = C(fistArm.c + Vector3.new(0, 0, armLen / 2))
	if kind == "Shield" then
		-- Blindado: escudo delante, sujeto con el puño.
		local shield = on(knuckle, "front", "Fist", W * 0.9, s * 1.1, s * 0.12, W * 0.25 - knuckle.c.X, 0, RGB(150, 155, 170), METAL, "Shield")
		on(shield, "front", "Fist", s * 0.3, s * 0.3, s * 0.08, 0, 0, accent, NEON)
		for _, edge in { -1, 1 } do
			on(shield, "front", "Fist", W * 0.9, s * 0.08, s * 0.05, 0, edge * s * 0.51, dark)
		end
	end

	-- Brazo izquierdo con el taladro (apunta a -Z). Va a la izquierda para que,
	-- cara a cara, quede enfrente de la mano derecha del jugador.
	local drillArm = on(torso, "left", "Arm", s * 0.28, s * 0.28, armLen, armY, armZ, dark, nil, "Arm")
	local cuff = on(drillArm, "front", "Arm", s * 0.4, s * 0.34, s * 0.18, -s * 0.06, 0, accent)
	groups.Arm.joint = C(drillArm.c + Vector3.new(0, 0, armLen / 2))
	local arm = drillArm.part

	-- Broca: cono escalonado de bloques (estética cubo). Cada tramo apoya en el
	-- anterior; los pares van girados 45° sobre su eje.
	local bit = Instance.new("Model")
	bit.Name = "Bit"
	bit.Parent = model
	local steps = 5
	local bitLength = s * 0.88
	local bitX, bitY = cuff.c.X, cuff.c.Y
	local z0 = cuff.c.Z - cuff.z.Z / 2
	local hub
	local bitParts = {}
	for i = 1, steps do
		local t = (i - 1) / steps
		local width = s * 0.38 * (1 - t * 0.85)
		local piece = P(bit, {
			Name = i == 1 and "Hub" or "Step",
			Size = Vector3.new(width, width, bitLength / steps),
			CFrame = C(bitX, bitY, z0 - bitLength * (t + 0.5 / steps)) * CFrame.Angles(0, 0, RAD(i % 2 == 0 and 45 or 0)),
			Color = i % 2 == 0 and accent or STEEL,
			Material = i == steps and NEON or METAL,
		})
		table.insert(bitParts, piece)
		if i == 1 then
			hub = piece
		end
	end
	bit.PrimaryPart = hub

	local function loosen(part: BasePart)
		part.Anchored = false
		part.Massless = true
		part.CanCollide = false
	end
	local function weld(part0: BasePart, part1: BasePart)
		local constraint = Instance.new("WeldConstraint")
		constraint.Part0 = part0
		constraint.Part1 = part1
		constraint.Parent = part1
	end

	-- Cada grupo: piezas soldadas a su pieza principal, y esta a Root con un Motor6D.
	for name, group in groups do
		for _, part in group.parts do
			loosen(part)
			if part ~= group.main then
				weld(group.main, part)
			end
		end
		local joint = Instance.new("Motor6D")
		joint.Name = name .. "Joint"
		joint.Part0 = root
		joint.Part1 = group.main
		joint.C0 = root.CFrame:ToObjectSpace(group.joint)
		joint.C1 = group.main.CFrame:ToObjectSpace(group.joint)
		joint.Parent = root
	end
	-- La broca: tramos soldados al Hub y el Hub al brazo con el Motor6D "Spin".
	for _, part in bitParts do
		loosen(part)
		if part ~= hub then
			weld(hub, part)
		end
	end
	local spin = Instance.new("Motor6D")
	spin.Name = "Spin"
	spin.Part0 = arm
	spin.Part1 = hub
	spin.C0 = arm.CFrame:ToObjectSpace(C(bitX, bitY, hub.Position.Z))
	spin.C1 = CFrame.new()
	spin.Parent = arm

	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.CFrame = root.CFrame:ToObjectSpace(C(bitX, bitY, z0 - bitLength))
	tip.Parent = root

	local glow = Instance.new("PointLight")
	glow.Color = accent
	glow.Range = s * 2
	glow.Brightness = 0.6
	glow.Parent = torso.part

	model:SetAttribute("Size", s)
	model:SetAttribute("TipAhead", -(z0 - bitLength))
	model:SetAttribute("TipSide", -bitX)
	return model
end

return EnemyModels
