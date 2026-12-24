-- Enemigos originales estilo cubo. Cada tipo es un diseño distinto, con su
-- cuerpo, su cara y su silueta:
--   Grunt    cabezón con la cara en el pecho y mochila con tubos de escape
--   Swarm    bicho bajo y ancho, un solo ojo enorme, antenas y pinza
--   Charger  toro alargado con cabeza adelantada, cuernos, colmillos y joroba
--   Shooter  alto y delgado, cabeza con visor y monóculo, brazo-cañón
--   Brute    gorila: pecho enorme con horno, cabeza pequeña y puño gigante
--   Burrower topo con hocico, gafas, placas en el lomo y zarpas
--   Shield   caballero con yelmo de visor en T, capa, penacho y escudo torre
--   Boss     rey: fauces en el pecho, cabeza coronada, torres en los hombros
-- Además cada zona les pone su tocado (seta, cristales, casco de minero...).
-- Todo hecho con piezas, sin assets.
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
--   Atributos: Size (tamaño base), Height (altura total), TipAhead y TipSide (dónde queda la punta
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

local KINDS = { Grunt = true, Swarm = true, Charger = true, Shooter = true, Brute = true, Burrower = true, Shield = true, Boss = true }

-- look: { name, body, accent, size, kind, theme }  elite: más grande, con cuernos dorados.
-- kind = tipo de enemigo (diseño). theme = número de zona (tocado).
function EnemyModels.enemy(look, elite: boolean?)
	if require(Shared.Talla).has("Rosca") then
		return require(Shared.Guardianes).build(look,elite,P)
	end
	local s = look.size * (elite and 1.35 or 1)
	local kind = KINDS[look.kind] and look.kind or "Grunt"
	local T = math.min(0.2, s * 0.04) -- grosor de las placas finas
	local body, accent = look.body, look.accent
	local dark = body:Lerp(BLACK, 0.55)
	local mid = body:Lerp(BLACK, 0.25)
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
	local top = 0 -- punto más alto del modelo
	-- Crea una pieza: centro c y tamaño z (Vector3). Devuelve { c, z } para apoyar otras encima.
	local function B(groupName: string, c: Vector3, z: Vector3, color: Color3, material: Enum.Material?, name: string?)
		local part = P(model, { Name = name or "Part", Size = z, CFrame = C(c), Color = color, Material = material or Enum.Material.SmoothPlastic })
		local group = groups[groupName]
		if not group then
			group = { main = part, parts = {} }
			groups[groupName] = group
		end
		table.insert(group.parts, part)
		top = math.max(top, c.Y + z.Y / 2)
		return { c = c, z = z, part = part }
	end
	-- Apoya una pieza nueva a ras sobre una cara de otra. Las medidas van en
	-- veces el tamaño (s). u, v la desplazan por esa cara: en top/bottom son
	-- (x, z); en front/back, (x, y); en left/right, (y, z).
	local function raw(base, face: string, groupName: string, sx: number, sy: number, sz: number, a: number, b: number, color: Color3, material: Enum.Material?, name: string?)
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
	local function on(base, face: string, groupName: string, sx: number, sy: number, sz: number, u: number?, v: number?, color: Color3, material: Enum.Material?, name: string?)
		return raw(base, face, groupName, sx * s, sy * s, sz * s, (u or 0) * s, (v or 0) * s, color, material, name)
	end
	local t = T / s -- grosor de placa en veces s, para usarlo con on()
	local function box(groupName: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, color: Color3, material: Enum.Material?, name: string?)
		return B(groupName, Vector3.new(x, y, z) * s, Vector3.new(sx, sy, sz) * s, color, material, name)
	end
	local function sides(fn: (string, number) -> ())
		fn("left", -1)
		fn("right", 1)
	end

	-- Lo que cada diseño deja preparado para las partes comunes.
	local torso -- pieza principal del cuerpo
	local crown, g -- pieza cuadrada (lado g, en veces s) donde va el tocado de la zona
	local hipY, legTop, legX, shinW, footW, footD = 0.44, 0.3, 0.22, 0.24, 0.34, 0.46
	local armBase, armY, armZ, armLen -- de dónde salen los brazos
	local armW, cuffW, cuffH, cuffD, bitW, bitLen = 0.28, 0.4, 0.34, 0.18, 0.38, 0.88
	local fistW = 0.22
	local hornsDone = false
	local useTheme = true

	local function makeTorso(w: number, h: number, d: number)
		torso = box("Body", 0, hipY + h / 2, 0, w, h, d, body, nil, "Body")
		groups.Body.joint = C(0, hipY * s, 0) -- se balancea desde la cadera
		armBase, armLen, armZ = torso, d / 2, 0.1 - d / 4
		return torso
	end
	local function pelvis(w: number, d: number)
		local piece = on(torso, "bottom", "Body", w, hipY - legTop, d, 0, 0, dark)
		on(piece, "front", "Body", 0.2, math.min(0.1, (hipY - legTop) * 0.7), t, 0, 0, GOLD, METAL) -- hebilla
		return piece
	end
	local function jawJoint(jaw, dy: number)
		groups.Jaw.joint = C(jaw.c + Vector3.new(0, dy * s, jaw.z.Z / 2))
	end
	local function sideHorns(base, hw: number, hh: number)
		sides(function(side)
			raw(base, side, "Body", hw * s, hh * s, hw * s, hh * s / 2 - base.z.Y / 2, 0, GOLD, NEON)
		end)
		hornsDone = true
	end

	if kind == "Grunt" then
		------------------------------------------------------------ PEÓN
		-- Cabezón: el cuerpo entero es una cara cuadrada con mandíbula.
		makeTorso(1, 1, 1)
		pelvis(0.7, 0.6)
		local cap = on(torso, "top", "Body", 1.06, 0.12, 1.06, 0, 0, accent)
		crown, g = cap, 1
		local plate = on(torso, "front", "Body", 0.86, 0.86, t, 0, 0, light)
		for _, side in { -1, 1 } do
			local eye = on(plate, "front", "Body", 0.24, 0.14, t, side * 0.22, 0.16, accent, NEON, "Eye")
			on(eye, "front", "Body", 0.07, 0.08, t / 2, -side * 0.04, 0, dark)
			on(eye, "front", "Body", 0.04, 0.04, t / 2, side * 0.06, 0.03, WHITE, NEON) -- brillo
			for _, vertical in { -1, 1 } do
				on(plate, "front", "Body", 0.04, 0.04, t / 2, side * 0.39, vertical * 0.39, STEEL, METAL) -- remaches
			end
			on(torso, "front", "Body", 0.05, 1, t, side * 0.475, 0, dark) -- cantoneras
			on(plate, "front", "Body", 0.32, 0.08, t * 1.5, side * 0.22, 0.27, dark) -- cejas en escalón
			on(plate, "front", "Body", 0.1, 0.06, t * 1.5, side * 0.05, 0.2, dark)
			for i = 0, 2 do
				on(plate, "front", "Body", 0.1, 0.03, t / 2, side * 0.36, -0.02 - i * 0.07, dark) -- rejillas
			end
		end
		local mouth = on(plate, "front", "Body", 0.54, 0.16, t, 0, -0.16, dark)
		for i = -2, 2 do
			on(mouth, "front", "Body", 0.07, 0.07, t / 2, i * 0.1, 0.045, BONE)
		end
		local jaw = on(plate, "front", "Jaw", 0.6, 0.14, t * 2, 0, -0.31, mid, nil, "Jaw")
		for i = -2, 1 do
			on(jaw, "top", "Jaw", 0.07, 0.06, t, i * 0.1 + 0.05, -t / 2, BONE)
		end
		for _, side in { -1, 1 } do
			on(jaw, "front", "Jaw", 0.05, 0.05, t / 2, side * 0.24, 0, STEEL, METAL) -- tornillos de la bisagra
		end
		jawJoint(jaw, 0.07)
		sides(function(side)
			on(torso, side, "Body", t / 2, 0.5, 0.1, -0.1, 0.34, accent, NEON) -- franja de energía
			on(torso, side, "Body", 0.06, 0.2, 0.5, -0.38, -0.05, dark) -- faldón de blindaje
			on(cap, side, "Body", t / 2, 0.06, 0.5, 0, 0, dark)
			on(torso, side, "Body", 0.2, 0.24, 0.5, 0.38, -0.05, dark) -- hombrera
		end)
		local pack = on(torso, "back", "Body", 0.6, 0.5, 0.18, 0, 0.1, dark)
		on(pack, "back", "Body", 0.3, 0.12, t / 2, 0, 0, accent, NEON)
		for i = 0, 1 do
			on(pack, "back", "Body", 0.4, 0.03, t / 2, 0, -0.15 - i * 0.05, STEEL, METAL)
		end
		sides(function(side, sign)
			local tank = on(pack, side, "Body", 0.08, 0.3, 0.12, 0, 0, STEEL, METAL)
			on(tank, "top", "Body", 0.08, 0.03, 0.12, 0, 0, accent)
			local pipe = on(pack, "top", "Body", 0.1, 0.22, 0.1, sign * 0.18, 0, STEEL, METAL)
			on(pipe, "top", "Body", 0.1, 0.05, 0.1, 0, 0, accent, NEON)
		end)
		armY = -0.05
		if elite then
			for _, side in { -1, 1 } do
				on(cap, "top", "Body", 0.14, 0.4, 0.14, side * 0.41, 0, GOLD, NEON)
			end
			hornsDone = true
		end
	elseif kind == "Swarm" then
		------------------------------------------------------------ ENJAMBRE
		-- Bicho bajo y ancho: un ojo enorme, antenas, caparazón y pinza.
		hipY, legTop, legX, shinW, footW, footD = 0.3, 0.2, 0.3, 0.14, 0.3, 0.36
		makeTorso(1.1, 0.6, 1)
		pelvis(0.76, 0.5)
		local shell = on(torso, "top", "Body", 0.9, 0.12, 0.8, 0, 0, accent)
		local shell2 = on(shell, "top", "Body", 0.5, 0.1, 0.5, 0, 0, accent:Lerp(WHITE, 0.2))
		crown, g = shell2, 0.5
		for _, z in { -0.32, 0.32 } do
			on(shell, "top", "Body", 0.7, 0.03, 0.08, 0, z, dark) -- nervios del caparazón
		end
		local socket = on(torso, "front", "Body", 0.6, 0.4, t, 0, 0.04, dark)
		local eye = on(socket, "front", "Body", 0.46, 0.28, t, 0, 0, accent, NEON, "Eye")
		on(eye, "front", "Body", 0.08, 0.22, t / 2, 0, 0, BLACK) -- pupila rasgada
		on(eye, "front", "Body", 0.06, 0.06, t / 2, 0.14, 0.07, WHITE, NEON)
		on(socket, "front", "Body", 0.6, 0.06, t * 1.5, 0, 0.17, mid) -- párpado
		for _, side in { -1, 1 } do
			on(torso, "front", "Body", 0.12, 0.12, t, side * 0.42, 0.14, dark) -- ojillos laterales
			on(torso, "front", "Body", 0.08, 0.08, t, side * 0.42, -0.04, accent, NEON)
			local antenna = on(torso, "top", "Body", 0.08, 0.4, 0.08, side * 0.5, -0.45, dark)
			on(antenna, "top", "Body", 0.14, 0.14, 0.14, 0, 0, accent, NEON)
			local wing = on(torso, "back", "Body", 0.4, 0.4, 0.06, side * 0.3, 0, light) -- élitros
			on(wing, "back", "Body", 0.06, 0.3, t / 2, 0, 0, accent, NEON)
		end
		local jaw = on(torso, "front", "Jaw", 0.5, 0.1, t * 2, 0, -0.23, mid, nil, "Jaw")
		for _, side in { -1, 1 } do
			on(jaw, "front", "Jaw", 0.08, 0.1, 0.14, side * 0.18, 0, BONE) -- colmillos
		end
		jawJoint(jaw, 0.05)
		local sting = on(torso, "back", "Body", 0.16, 0.16, 0.3, 0, -0.2, dark) -- aguijón
		on(sting, "back", "Body", 0.08, 0.08, 0.14, 0, 0, accent, NEON)
		sides(function(side)
			on(torso, side, "Body", t / 2, 0.06, 0.3, 0.2, 0.25, accent, NEON)
		end)
		armY, armW, cuffW, cuffH, cuffD, bitW, bitLen, fistW = -0.08, 0.22, 0.32, 0.28, 0.14, 0.3, 0.7, 0.18
		if elite then
			sideHorns(shell2, 0.1, 0.36)
		end
	elseif kind == "Charger" then
		------------------------------------------------------------ EMBESTIDOR
		-- Toro: cuerpo alargado, cabeza adelantada con cuernos, joroba y cola.
		hipY, legTop, legX, shinW, footW, footD = 0.42, 0.28, 0.26, 0.28, 0.36, 0.4
		makeTorso(0.95, 0.75, 1.3)
		pelvis(0.8, 0.7)
		local head = on(torso, "front", "Body", 0.7, 0.55, 0.4, 0, -0.06, mid, nil, "Head")
		local cap = on(head, "top", "Body", 0.4, 0.06, 0.4, 0, 0, accent)
		crown, g = cap, 0.4
		local snout = on(head, "front", "Body", 0.4, 0.24, 0.14, 0, -0.12, light)
		for _, side in { -1, 1 } do
			on(head, "front", "Body", 0.16, 0.08, t, side * 0.2, 0.12, accent, NEON, "Eye")
			on(head, "front", "Body", 0.22, 0.05, t * 1.5, side * 0.2, 0.185, BLACK) -- ceño
			on(snout, "front", "Body", 0.06, 0.06, t / 2, side * 0.1, 0.04, BLACK) -- ollares
		end
		on(snout, "bottom", "Body", 0.16, 0.08, 0.06, 0, -0.03, GOLD, METAL) -- aro de la nariz
		sides(function(side, sign)
			local horn = on(head, side, "Body", 0.3, 0.12, 0.12, 0.2, 0, BONE)
			local up = on(horn, "top", "Body", 0.12, 0.26, 0.12, sign * 0.09, 0, BONE)
			on(up, "top", "Body", 0.08, 0.1, 0.08, 0, 0, accent, NEON)
			on(torso, side, "Body", 0.14, 0.3, 0.5, 0.225, -0.3, dark) -- placa del hombro
			on(torso, side, "Body", t / 2, 0.08, 0.4, 0.12, 0.35, accent, NEON)
			on(torso, side, "Body", t / 2, 0.08, 0.4, -0.08, 0.35, accent, NEON)
		end)
		local jaw = on(head, "bottom", "Jaw", 0.7, 0.1, 0.3, 0, -0.03, dark, nil, "Jaw")
		sides(function(side)
			on(jaw, side, "Jaw", 0.06, 0.2, 0.08, 0.05, -0.08, BONE) -- colmillos
		end)
		groups.Jaw.joint = C(jaw.c + Vector3.new(0, 0.05 * s, 0.15 * s))
		local hump = on(torso, "top", "Body", 0.7, 0.16, 0.5, 0, -0.3, dark) -- joroba
		on(hump, "top", "Body", 0.2, 0.12, 0.3, 0, 0, accent)
		for i = 0, 1 do
			on(torso, "top", "Body", 0.2, 0.14 - i * 0.04, 0.2, 0, 0.15 + i * 0.3, accent) -- placas del lomo
		end
		local tail = on(torso, "back", "Body", 0.1, 0.1, 0.3, 0, 0.2, dark)
		on(tail, "back", "Body", 0.18, 0.18, 0.14, 0, 0, accent)
		armY = -0.22
		if elite then
			sideHorns(cap, 0.1, 0.3)
		end
	elseif kind == "Shooter" then
		------------------------------------------------------------ TIRADOR
		-- Alto y delgado: cabeza con visor y monóculo, cohetes a la espalda y brazo-cañón.
		hipY, legTop, legX, shinW, footW, footD = 0.6, 0.5, 0.18, 0.16, 0.24, 0.4
		makeTorso(0.7, 0.7, 0.6)
		pelvis(0.56, 0.4)
		local neck = on(torso, "top", "Body", 0.24, 0.1, 0.24, 0, 0, dark)
		local head = on(neck, "top", "Body", 0.6, 0.4, 0.6, 0, 0, mid, nil, "Head")
		local cap = on(head, "top", "Body", 0.4, 0.06, 0.4, 0, 0, accent)
		crown, g = cap, 0.4
		local visor = on(head, "front", "Body", 0.3, 0.12, t, -0.08, 0.04, accent, NEON, "Eye")
		on(visor, "front", "Body", 0.3, 0.03, t / 2, 0, 0, dark)
		local scope = on(head, "front", "Body", 0.18, 0.18, 0.1, 0.17, 0.04, dark) -- monóculo
		on(scope, "front", "Body", 0.12, 0.12, t, 0, 0, RGB(255, 70, 70), NEON)
		local jaw = on(head, "front", "Jaw", 0.36, 0.1, t * 2, -0.02, -0.13, dark, nil, "Jaw")
		for i = -1, 1 do
			on(jaw, "front", "Jaw", 0.04, 0.07, t / 2, i * 0.08, 0, STEEL, METAL)
		end
		jawJoint(jaw, 0.05)
		local antenna = on(head, "right", "Body", 0.06, 0.5, 0.06, 0.15, 0.2, dark)
		on(antenna, "top", "Body", 0.1, 0.1, 0.1, 0, 0, RGB(255, 70, 70), NEON)
		on(head, "left", "Body", 0.06, 0.2, 0.2, 0, 0, accent) -- auricular
		local plate = on(torso, "front", "Body", 0.5, 0.4, t, 0, 0.08, light)
		on(plate, "front", "Body", 0.14, 0.14, t, 0, 0.05, accent, NEON)
		for i = -2, 1 do
			on(plate, "front", "Body", 0.06, 0.1, t, i * 0.1 + 0.05, -0.12, GOLD, METAL) -- cartuchera
		end
		local pack = on(torso, "back", "Body", 0.44, 0.5, 0.14, 0, 0.05, dark)
		for _, side in { -1, 1 } do
			local rocket = on(pack, "top", "Body", 0.1, 0.3, 0.1, side * 0.12, 0, STEEL, METAL)
			on(rocket, "top", "Body", 0.1, 0.08, 0.1, 0, 0, RGB(255, 70, 70), NEON)
		end
		on(pack, "back", "Body", 0.3, 0.06, t / 2, 0, 0, accent, NEON)
		sides(function(side)
			on(torso, side, "Body", 0.12, 0.16, 0.4, 0.27, 0, accent) -- hombrera
		end)
		armY, armW, cuffW, cuffH, cuffD, bitW, bitLen, fistW = 0, 0.22, 0.3, 0.28, 0.14, 0.28, 0.8, 0.2
		if elite then
			sideHorns(cap, 0.1, 0.3)
		end
	elseif kind == "Brute" then
		------------------------------------------------------------ BRUTO
		-- Gorila: barriga, pecho enorme con horno, cabeza hundida y puño gigante.
		hipY, legTop, legX, shinW, footW, footD = 0.34, 0.22, 0.26, 0.3, 0.4, 0.5
		makeTorso(1, 0.5, 0.9)
		pelvis(0.82, 0.6)
		local chest = on(torso, "top", "Body", 1.5, 0.6, 1, 0, 0, body, nil, "Chest")
		local belly = on(torso, "front", "Body", 0.6, 0.3, t, 0, 0, light)
		on(belly, "front", "Body", 0.2, 0.08, t / 2, 0, -0.06, dark)
		local head = on(chest, "top", "Body", 0.44, 0.3, 0.44, 0, -0.1, mid, nil, "Head")
		local cap = on(head, "top", "Body", 0.36, 0.06, 0.36, 0, 0, accent)
		crown, g = cap, 0.36
		on(head, "front", "Body", 0.4, 0.06, t * 1.5, 0, 0.1, BLACK) -- ceja única
		for _, side in { -1, 1 } do
			on(head, "front", "Body", 0.1, 0.06, t, side * 0.11, 0.03, accent, NEON, "Eye")
		end
		local jaw = on(head, "front", "Jaw", 0.36, 0.1, 0.1, 0, -0.1, dark, nil, "Jaw") -- mandíbula saliente
		for _, side in { -1, 1 } do
			on(jaw, "top", "Jaw", 0.05, 0.07, 0.05, side * 0.13, -0.025, BONE)
		end
		jawJoint(jaw, 0.05)
		local frame = on(chest, "front", "Body", 0.7, 0.36, t, 0, -0.02, dark) -- horno del pecho
		local fire = on(frame, "front", "Body", 0.56, 0.24, t / 2, 0, 0, accent, NEON)
		for i = -1, 1 do
			on(fire, "front", "Body", 0.05, 0.24, t / 2, i * 0.16, 0, dark)
		end
		for _, side in { -1, 1 } do
			for _, vertical in { -1, 1 } do
				on(chest, "front", "Body", 0.06, 0.06, t, side * 0.62, vertical * 0.2, STEEL, METAL)
			end
			local pad = on(chest, "top", "Body", 0.44, 0.2, 0.8, side * 0.53, 0, dark) -- hombros de roca
			for _, z in { -0.24, 0.24 } do
				on(pad, "top", "Body", 0.12, 0.16, 0.12, 0, z, BONE)
			end
			if elite then
				on(pad, "top", "Body", 0.14, 0.4, 0.14, 0, 0, GOLD, NEON)
			end
		end
		hornsDone = true
		local pack = on(chest, "back", "Body", 0.5, 0.4, 0.16, 0, 0, dark)
		for _, side in { -1, 1 } do
			local pipe = on(pack, "top", "Body", 0.12, 0.3, 0.12, side * 0.15, 0, STEEL, METAL)
			on(pipe, "top", "Body", 0.12, 0.05, 0.12, 0, 0, accent, NEON)
		end
		armBase, armLen, armZ, armY = chest, 0.5, -0.15, -0.05
		armW, cuffW, cuffH, cuffD, bitW, bitLen, fistW = 0.36, 0.5, 0.44, 0.2, 0.48, 1, 0.4
	elseif kind == "Burrower" then
		------------------------------------------------------------ EXCAVADOR
		-- Topo: hocico con nariz rosa, gafas, placas con púas en el lomo y zarpas.
		hipY, legTop, legX, shinW, footW, footD = 0.3, 0.2, 0.26, 0.26, 0.34, 0.46
		makeTorso(1, 0.7, 1.2)
		pelvis(0.8, 0.7)
		local snout = on(torso, "front", "Body", 0.5, 0.36, 0.3, 0, -0.08, light)
		local nose = on(snout, "front", "Body", 0.2, 0.16, 0.1, 0, 0.06, RGB(255, 130, 160), NEON)
		on(nose, "front", "Body", 0.06, 0.04, t / 2, 0.04, 0.03, WHITE, NEON)
		sides(function(side)
			for i = 0, 1 do
				on(snout, side, "Body", 0.14, 0.03, 0.03, -0.02 - i * 0.08, -0.08, dark) -- bigotes
			end
			on(torso, side, "Body", t / 2, 0.3, 0.08, 0, 0.3, accent, NEON)
			on(torso, side, "Body", t / 2, 0.3, 0.08, 0, 0.46, accent, NEON)
		end)
		local jaw = on(snout, "bottom", "Jaw", 0.4, 0.08, 0.26, 0, -0.02, dark, nil, "Jaw")
		for _, side in { -1, 1 } do
			on(jaw, "front", "Jaw", 0.07, 0.08, 0.05, side * 0.05, 0, BONE) -- paletas
		end
		groups.Jaw.joint = C(jaw.c + Vector3.new(0, 0.04 * s, 0.13 * s))
		for _, side in { -1, 1 } do
			local goggle = on(torso, "front", "Body", 0.3, 0.22, 0.08, side * 0.27, 0.22, dark) -- gafas
			local lens = on(goggle, "front", "Body", 0.22, 0.14, t, 0, 0, accent, NEON, "Eye")
			on(lens, "front", "Body", 0.05, 0.05, t / 2, side * 0.05, 0.03, WHITE, NEON)
		end
		on(torso, "front", "Body", 0.24, 0.06, t, 0, 0.22, mid) -- puente de las gafas
		local plates = {}
		for i = 1, 3 do
			plates[i] = on(torso, "top", "Body", 1.06, 0.12, 0.36, 0, (i - 2) * 0.4, i == 2 and accent:Lerp(BLACK, 0.2) or accent)
			if i > 1 then
				for _, x in { -0.3, 0, 0.3 } do
					on(plates[i], "top", "Body", 0.12, 0.14, 0.12, x, 0, BONE) -- púas
				end
			end
		end
		on(plates[1], "front", "Body", 0.24, 0.12, 0.1, 0, 0, RGB(255, 250, 200), NEON) -- lámpara
		local cap = on(plates[1], "top", "Body", 0.36, 0.05, 0.36, 0, 0, light)
		crown, g = cap, 0.36
		local tail = on(torso, "back", "Body", 0.12, 0.12, 0.3, 0, -0.15, RGB(255, 130, 160))
		on(tail, "back", "Body", 0.08, 0.08, 0.14, 0, 0, RGB(255, 130, 160))
		armY = -0.1
		bitW, bitLen = 0.4, 0.9
		if elite then
			sideHorns(cap, 0.1, 0.3)
		end
	elseif kind == "Shield" then
		------------------------------------------------------------ ESCUDERO
		-- Caballero: yelmo con visor en T, penacho, capa, peto con emblema y escudo torre.
		makeTorso(0.9, 0.7, 0.8)
		pelvis(0.66, 0.48)
		local head = on(torso, "top", "Body", 0.6, 0.5, 0.6, 0, 0, light, METAL, "Head")
		local cap = on(head, "top", "Body", 0.4, 0.06, 0.4, 0, 0, accent)
		crown, g = cap, 0.4
		on(head, "front", "Body", 0.44, 0.08, t, 0, 0.06, accent, NEON, "Eye") -- visor en T
		on(head, "front", "Body", 0.08, 0.2, t, 0, -0.08, accent, NEON)
		local jaw = on(head, "front", "Jaw", 0.5, 0.06, t * 2, 0, -0.21, dark, nil, "Jaw") -- babera
		for _, side in { -1, 1 } do
			on(jaw, "top", "Jaw", 0.14, 0.16, t * 2, side * 0.18, 0, mid)
			on(head, "front", "Body", 0.05, 0.05, t / 2, side * 0.24, 0.17, STEEL, METAL)
		end
		jawJoint(jaw, 0.03)
		local plume = on(head, "back", "Body", 0.12, 0.5, 0.14, 0, 0.15, accent) -- penacho
		on(plume, "back", "Body", 0.12, 0.3, 0.1, 0, 0.1, accent:Lerp(WHITE, 0.25))
		local plate = on(torso, "front", "Body", 0.7, 0.5, t, 0, 0.04, light)
		local cross = on(plate, "front", "Body", 0.08, 0.3, t / 2, 0, 0, accent, NEON)
		sides(function(side)
			on(cross, side, "Body", 0.1, 0.08, t / 2, 0.04, 0, accent, NEON)
		end)
		local belt = on(torso, "front", "Body", 0.9, 0.08, t, 0, -0.3, dark)
		on(belt, "front", "Body", 0.14, 0.08, t / 2, 0, 0, GOLD, METAL)
		sides(function(side)
			local pad = on(torso, side, "Body", 0.2, 0.24, 0.6, 0.23, 0, light, METAL)
			on(pad, "top", "Body", 0.2, 0.06, 0.6, 0, 0, accent)
			on(pad, side, "Body", t, 0.12, 0.3, 0, 0, dark)
		end)
		local cape = on(torso, "back", "Body", 0.8, 0.6, 0.06, 0, -0.02, accent:Lerp(BLACK, 0.3))
		on(cape, "bottom", "Body", 0.8, 0.2, 0.06, 0, 0, accent:Lerp(BLACK, 0.5))
		armY = -0.07
		if elite then
			sideHorns(cap, 0.1, 0.3)
		end
	else
		------------------------------------------------------------ JEFE
		-- Rey: fauces con fuego en el pecho, cabeza coronada, torres en los hombros y capa.
		legX, shinW, footW, footD = 0.3, 0.3, 0.44, 0.56
		makeTorso(1.2, 0.9, 1)
		pelvis(0.9, 0.6)
		local cavity = on(torso, "front", "Body", 0.8, 0.4, t, 0, -0.05, BLACK)
		on(cavity, "front", "Body", 0.6, 0.1, t / 2, 0, 0, accent, NEON) -- fuego
		for i = -2, 2 do
			on(cavity, "front", "Body", 0.1, 0.12, t, i * 0.16, 0.14, BONE)
		end
		local jaw = on(torso, "front", "Jaw", 0.9, 0.16, t * 2.5, 0, -0.35, mid, nil, "Jaw")
		for i = -2, 1 do
			on(jaw, "top", "Jaw", 0.1, 0.12, t, i * 0.16 + 0.08, -t / 2, BONE)
		end
		for _, side in { -1, 1 } do
			on(jaw, "front", "Jaw", 0.07, 0.07, t / 2, side * 0.37, 0, GOLD, METAL)
			on(torso, "front", "Body", 0.12, 0.12, t, side * 0.48, 0.3, GOLD, METAL) -- broches
		end
		jawJoint(jaw, 0.08)
		on(torso, "front", "Body", 0.6, 0.08, t, 0, 0.33, dark)
		local head = on(torso, "top", "Body", 0.5, 0.4, 0.5, 0, -0.1, light, nil, "Head")
		local band = on(head, "front", "Body", 0.44, 0.14, t, 0, 0.04, BLACK)
		for _, side in { -1, 1 } do
			on(band, "front", "Body", 0.14, 0.07, t / 2, side * 0.12, 0, accent, NEON, "Eye")
		end
		on(head, "front", "Body", 0.2, 0.1, t, 0, -0.12, dark)
		local base = on(head, "top", "Body", 0.5, 0.08, 0.5, 0, 0, GOLD, METAL) -- corona
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				on(base, "top", "Body", 0.1, 0.22, 0.1, sx * 0.2, sz * 0.2, GOLD, NEON)
			end
		end
		on(base, "top", "Body", 0.16, 0.3, 0.16, 0, 0, accent, NEON)
		on(base, "front", "Body", 0.1, 0.08, t, 0, 0, RGB(255, 70, 70), NEON)
		useTheme, hornsDone = false, true
		sides(function(side)
			local pad = on(torso, side, "Body", 0.4, 0.5, 0.7, 0.2, 0, dark) -- torres de los hombros
			local tier = on(pad, "top", "Body", 0.3, 0.14, 0.5, 0, 0, accent)
			on(tier, "top", "Body", 0.14, 0.3, 0.14, 0, 0, GOLD, NEON)
			on(pad, side, "Body", t, 0.3, 0.4, 0, 0, GOLD, METAL)
			on(torso, side, "Body", t / 2, 0.3, 0.2, -0.25, 0.33, accent, NEON)
		end)
		local cape = on(torso, "back", "Body", 1, 0.8, 0.06, 0, 0, accent:Lerp(BLACK, 0.4))
		on(cape, "bottom", "Body", 1, 0.16, 0.06, 0, 0, accent:Lerp(BLACK, 0.6))
		on(cape, "back", "Body", 0.3, 0.3, t / 2, 0, 0.1, GOLD, METAL)
		armY = -0.25
		armW, cuffW, cuffH, cuffD, bitW, bitLen, fistW = 0.32, 0.48, 0.42, 0.2, 0.5, 1.1, 0.3
	end

	---------------------------------------------------------------- TOCADO DE LA ZONA
	-- Todo el tocado cabe dentro de la pieza "crown" (lado g), así nunca toca
	-- lo que haya alrededor.
	local function hat(sx: number, sy: number, sz: number, u: number?, v: number?, color: Color3, material: Enum.Material?, base)
		return on(base or crown, "top", "Body", sx * g, sy * g, sz * g, (u or 0) * g, (v or 0) * g, color, material)
	end
	local function shards(color: Color3, scale: number)
		hat(0.14, 0.5 * scale, 0.14, 0, 0, color, NEON)
		hat(0.1, 0.3 * scale, 0.1, -0.16, 0.08, color, NEON)
		hat(0.1, 0.36 * scale, 0.1, 0.15, -0.06, color, NEON)
	end
	local function helmet(color: Color3, lamp: boolean)
		local dome = hat(0.5, 0.16, 0.6, 0, 0, color)
		hat(0.12, 0.06, 0.6, 0, 0, color:Lerp(WHITE, 0.3), nil, dome)
		if lamp then
			on(dome, "front", "Body", 0.16 * g, 0.1 * g, 0.08 * g, 0, 0.02 * g, RGB(255, 250, 200), NEON)
		else
			on(dome, "front", "Body", 0.5 * g, 0.05 * g, 0.12 * g, 0, -0.055 * g, color)
		end
	end
	-- Bichos del PvE (Config/Pve, campo decor): piezas propias en vez del tocado de zona.
	-- Todo va sobre la cabeza (crown) o la espalda, para no chocar con los brazos.
	local function species(decor: string)
		if decor == "crab" or decor == "crabKing" then
			for _, side in { -1, 1 } do
				local stalk = hat(0.08, 0.3, 0.08, side * 0.22, 0.1, dark)
				hat(0.16, 0.16, 0.16, 0, 0, WHITE, nil, stalk)
				on(crown, "front", "Body", 0.22 * g, 0.16 * g, 0.12 * g, side * 0.3 * g, -0.1 * g, accent) -- pinza
			end
			if decor == "crabKing" then
				local shell = on(torso, "back", "Body", 0.9, 0.6, 0.2, 0, 0.05, accent:Lerp(BLACK, 0.2))
				on(shell, "back", "Body", 0.4, 0.3, t, 0, 0, GOLD, METAL) -- tuerca gigante
			end
		elseif decor == "boar" then
			for _, side in { -1, 1 } do
				hat(0.14, 0.18, 0.1, side * 0.3, 0.2, dark) -- orejas
				on(crown, "front", "Body", 0.08 * g, 0.2 * g, 0.08 * g, side * 0.25 * g, -0.3 * g, BONE) -- colmillos
			end
			hat(0.1, 0.16, 0.6, 0, 0, dark:Lerp(BLACK, 0.3)) -- cresta de cerdas
			local toaster = on(torso, "back", "Body", 0.6, 0.4, 0.2, 0, 0.1, STEEL, METAL) -- tostadora a la espalda
			on(toaster, "top", "Body", 0.4, 0.06, 0.1, 0, 0, RGB(230, 170, 90)) -- tostada
		elseif decor == "bee" then
			for _, side in { -1, 1 } do
				local wing = hat(0.5, 0.06, 0.34, side * 0.28, 0.1, RGB(220, 245, 255), Enum.Material.Glass)
				wing.part.Transparency = 0.35
				local antenna = hat(0.05, 0.3, 0.05, side * 0.12, -0.2, BLACK)
				hat(0.1, 0.1, 0.1, 0, 0, accent, nil, antenna)
			end
			for i = -1, 1 do
				on(torso, "back", "Body", 1, 0.12, t, 0, i * 0.25, accent) -- rayas
			end
		elseif decor == "turtle" then
			local shell = on(torso, "back", "Body", 0.95, 0.75, 0.3, 0, 0, accent, METAL) -- yunque
			on(shell, "top", "Body", 1.15, 0.1, 0.4, 0, 0, accent:Lerp(WHITE, 0.2), METAL)
			hat(0.3, 0.1, 0.3, 0, 0, body:Lerp(WHITE, 0.15))
		elseif decor == "mole" then
			local lamp = hat(0.4, 0.12, 0.4, 0, 0, RGB(245, 200, 50))
			on(lamp, "front", "Body", 0.14 * g, 0.1 * g, 0.06 * g, 0, 0, accent, NEON) -- chispas
		elseif decor == "mushroom" then
			local stem = hat(0.3, 0.3, 0.3, 0, 0, RGB(240, 230, 210))
			local cap = hat(1, 0.3, 1, 0, 0, accent, nil, stem)
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					hat(0.18, 0.06, 0.18, sx * 0.25, sz * 0.25, WHITE, nil, cap)
				end
			end
			local fuse = hat(0.06, 0.2, 0.06, 0, 0, dark, nil, cap) -- mecha
			hat(0.1, 0.1, 0.1, 0, 0, RGB(255, 230, 90), NEON, fuse)
		elseif decor == "hen" then
			for i = -1, 1 do
				hat(0.1, 0.2 - math.abs(i) * 0.06, 0.12, i * 0.1, 0, RGB(255, 120, 110)) -- cresta
			end
			on(crown, "front", "Body", 0.2 * g, 0.12 * g, 0.16 * g, 0, -0.15 * g, RGB(255, 200, 60)) -- pico
			local coil = on(torso, "back", "Body", 0.3, 0.6, 0.3, 0, 0, STEEL, METAL) -- bobina
			on(coil, "top", "Body", 0.2, 0.2, 0.2, 0, 0, accent, NEON)
		end
	end

	local theme = look.theme
	if look.species then
		species(look.species)
		if look.king and look.species ~= "crabKing" then
			-- Jefe del PvE (Config/Pve.Bosses): corona dorada de cubos sobre sus piezas.
			local band = hat(0.7, 0.14, 0.7, 0, 0, GOLD, METAL)
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					hat(0.14, 0.2, 0.14, sx * 0.26, sz * 0.26, GOLD, METAL, band)
				end
			end
		end
	elseif not useTheme then
		-- el jefe lleva corona
	elseif theme == 1 then -- Pradera: mechón de hierba
		local green = RGB(110, 200, 80)
		hat(0.08, 0.2, 0.08, -0.12, 0, green)
		hat(0.08, 0.3, 0.08, 0, 0.05, green)
		hat(0.08, 0.16, 0.08, 0.12, -0.05, green)
	elseif theme == 2 then -- Bosque de Setas: una seta en la cabeza
		local stem = hat(0.24, 0.45, 0.24, 0, 0, RGB(240, 230, 210))
		local cap = hat(0.8, 0.2, 0.8, 0, 0, RGB(220, 60, 60), nil, stem)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				hat(0.14, 0.05, 0.14, sx * 0.2, sz * 0.2, WHITE, nil, cap)
			end
		end
	elseif theme == 3 then -- Playa de Coral: rama de coral
		local coral = RGB(255, 120, 150)
		local trunk = hat(0.14, 0.3, 0.14, 0, 0, coral)
		on(trunk, "left", "Body", 0.14 * g, 0.1 * g, 0.1 * g, 0.05 * g, 0, coral)
		on(trunk, "right", "Body", 0.14 * g, 0.1 * g, 0.1 * g, -0.05 * g, 0, coral)
		hat(0.1, 0.14, 0.1, 0, 0, RGB(255, 190, 210), NEON, trunk)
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
		local base = hat(0.5, 0.24, 0.5, 0, 0, GOLD)
		local stripe = hat(0.5, 0.06, 0.5, 0, 0, RGB(40, 90, 200), nil, base)
		hat(0.36, 0.06, 0.36, 0, 0, GOLD, nil, stripe)
		on(base, "front", "Body", 0.1 * g, 0.2 * g, 0.08 * g, 0, 0, RGB(60, 200, 255), NEON)
	elseif theme == 10 then -- Islas Flotantes: nubecilla
		local puff = hat(0.4, 0.16, 0.4, 0, 0, WHITE)
		hat(0.26, 0.12, 0.26, 0.03, 0, WHITE, nil, puff)
	elseif theme == 11 then -- Chatarrería: antena y engranaje
		local pole = hat(0.06, 0.5, 0.06, -0.12, 0, dark)
		hat(0.12, 0.12, 0.12, 0, 0, RGB(255, 70, 70), NEON, pole)
		local gear = hat(0.2, 0.1, 0.2, 0.12, 0.05, STEEL, METAL)
		hat(0.1, 0.08, 0.1, 0, 0, STEEL, METAL, gear)
	elseif theme == 12 then -- Cumbre de la Tormenta: pararrayos
		local rod = hat(0.08, 0.6, 0.08, 0, 0, STEEL, METAL)
		local cross = hat(0.3, 0.06, 0.08, 0, 0, STEEL, METAL, rod)
		hat(0.14, 0.14, 0.14, 0, 0, RGB(255, 240, 90), NEON, cross)
	else
		hat(0.1, 0.3, 0.5, 0, 0, accent) -- cresta
	end
	if elite and not hornsDone then
		sideHorns(crown, 0.1, 0.3)
	end

	---------------------------------------------------------------- PATAS
	local shinH = legTop - 0.12
	for _, side in { -1, 1 } do
		local name = side < 0 and "LegL" or "LegR"
		local shin = box(name, side * legX, 0.12 + shinH / 2, 0, shinW, shinH, shinW, dark, nil, name)
		local kneeH = math.min(0.12, shinH * 0.6)
		on(shin, "front", name, shinW * 0.8, kneeH, 0.06, 0, (shinH - kneeH) / 2, light) -- rodillera
		local foot = on(shin, "bottom", name, footW, 0.12, footD, 0, -0.08, kind == "Charger" and dark or accent)
		on(foot, "top", name, footW * 0.9, 0.03, 0.12, 0, -footD / 2 + 0.07, STEEL, METAL) -- puntera
		if kind == "Burrower" then
			for _, claw in { -1, 1 } do
				on(foot, "front", name, 0.08, 0.08, 0.16, claw * 0.1, 0, BONE) -- garras para cavar
			end
		elseif kind == "Charger" then
			on(foot, "front", name, footW, 0.12, 0.06, 0, 0, BONE) -- pezuña
		elseif kind == "Shooter" then
			on(shin, "back", name, shinW * 0.6, shinH * 0.5, 0.05, 0, 0, accent) -- pistón
		elseif kind == "Shield" or kind == "Boss" then
			on(shin, side < 0 and "left" or "right", name, 0.05, shinH * 0.8, shinW * 0.8, 0, 0, light, METAL) -- greba
		end
		groups[name].joint = C(side * legX * s, legTop * s, 0)
	end

	---------------------------------------------------------------- BRAZOS
	-- Salen del costado y llegan casi hasta el frente del cuerpo.
	-- Brazo derecho: cada tipo lleva una mano distinta.
	local fistArm = on(armBase, "right", "Fist", fistW, fistW, armLen, armY, armZ, dark, nil, "Fist")
	on(fistArm, "top", "Fist", fistW, 0.03, 0.12, 0, 0, accent) -- codera
	groups.Fist.joint = C(fistArm.c + Vector3.new(0, 0, armLen * s / 2))
	local function hand(w: number, h: number, d: number)
		local knuckle = on(fistArm, "front", "Fist", w, h, d, (w - fistW) / 2, 0, accent)
		for i = -1, 1 do
			on(knuckle, "front", "Fist", w * 0.22, h * 0.8, 0.08, i * w * 0.3, 0, dark) -- dedos
		end
		on(knuckle, "top", "Fist", w * 0.8, 0.03, d * 0.5, 0, 0, light) -- nudillera
		return knuckle
	end
	if kind == "Swarm" then
		-- Pinza de dos garras.
		local base = on(fistArm, "front", "Fist", 0.26, 0.26, 0.14, 0.04, 0, accent)
		for _, v in { -0.09, 0.09 } do
			on(base, "front", "Fist", 0.26, 0.08, 0.22, 0, v, BONE)
		end
	elseif kind == "Shooter" then
		-- Brazo-cañón con mira.
		local barrel = on(fistArm, "front", "Fist", 0.14, 0.14, 0.6, 0, 0, STEEL, METAL)
		local muzzle = on(barrel, "front", "Fist", 0.2, 0.2, 0.1, 0, 0, dark)
		on(muzzle, "front", "Fist", 0.1, 0.1, t, 0, 0, accent, NEON)
		on(barrel, "top", "Fist", 0.06, 0.06, 0.3, 0, 0.05, dark)
		on(barrel, "bottom", "Fist", 0.1, 0.1, 0.16, 0, 0.15, accent) -- cargador
	elseif kind == "Brute" then
		-- Puño gigante.
		local fist = on(fistArm, "front", "Fist", 0.56, 0.56, 0.5, 0.08, -0.08, accent)
		for i = -1, 1 do
			on(fist, "front", "Fist", 0.14, 0.44, 0.08, i * 0.18, 0, dark)
		end
		on(fist, "top", "Fist", 0.44, 0.04, 0.3, 0, 0, light)
		on(fist, "right", "Fist", 0.04, 0.3, 0.3, 0, 0, STEEL, METAL)
	elseif kind == "Burrower" then
		-- Zarpa de cavar.
		local paw = on(fistArm, "front", "Fist", 0.4, 0.4, 0.16, 0.09, 0, accent)
		for i = -1, 1 do
			on(paw, "front", "Fist", 0.08, 0.12, 0.26, i * 0.14, 0.08, BONE)
		end
	elseif kind == "Shield" then
		-- Escudo torre delante, sujeto con el puño.
		local knuckle = on(fistArm, "front", "Fist", 0.32, 0.32, 0.3, 0.05, 0, accent)
		local shield = raw(knuckle, "front", "Fist", 0.81 * s, 1.1 * s, 0.12 * s, 0.225 * s - knuckle.c.X, 0, RGB(150, 155, 170), METAL, "Shield")
		on(shield, "front", "Fist", 0.3, 0.3, 0.08, 0, 0, accent, NEON)
		for _, edge in { -1, 1 } do
			on(shield, "front", "Fist", 0.81, 0.08, 0.05, 0, edge * 0.51, dark)
			for _, x in { -1, 1 } do
				on(shield, "front", "Fist", 0.06, 0.06, 0.03, x * 0.33, edge * 0.4, GOLD, METAL) -- remaches
			end
		end
	elseif kind == "Boss" then
		hand(0.44, 0.36, 0.34)
	else
		hand(0.32, 0.32, 0.3)
	end

	-- Brazo izquierdo con el taladro (apunta a -Z). Va a la izquierda para que,
	-- cara a cara, quede enfrente de la mano derecha del jugador.
	local drillArm = on(armBase, "left", "Arm", armW, armW, armLen, armY, armZ, dark, nil, "Arm")
	local cuff = on(drillArm, "front", "Arm", cuffW, cuffH, cuffD, -(cuffW - armW) / 2, 0, accent)
	on(drillArm, "top", "Arm", armW, 0.03, 0.12, 0, 0, light) -- codera
	for _, face in { "top", "bottom" } do
		on(cuff, face, "Arm", cuffW, 0.03, 0.06, 0, 0, WHITE, NEON) -- aros de energía de la muñeca
	end
	groups.Arm.joint = C(drillArm.c + Vector3.new(0, 0, armLen * s / 2))
	local arm = drillArm.part

	-- Broca: cono escalonado de bloques (estética cubo). Cada tramo apoya en el
	-- anterior; los pares van girados 45° sobre su eje.
	local bit = Instance.new("Model")
	bit.Name = "Bit"
	bit.Parent = model
	local steps = 6
	local bitLength = s * bitLen
	local bitX, bitY = cuff.c.X, cuff.c.Y
	local z0 = cuff.c.Z - cuff.z.Z / 2
	local hub
	local bitParts = {}
	for i = 1, steps do
		local k = (i - 1) / steps
		local width = s * bitW * (1 - k * 0.85)
		local piece = P(bit, {
			Name = i == 1 and "Hub" or "Step",
			Size = Vector3.new(width, width, bitLength / steps),
			CFrame = C(bitX, bitY, z0 - bitLength * (k + 0.5 / steps)) * CFrame.Angles(0, 0, RAD(i % 2 == 0 and 45 or 0)),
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
	model:SetAttribute("Height", top)
	model:SetAttribute("TipAhead", -(z0 - bitLength))
	model:SetAttribute("TipSide", -bitX)
	return model
end

return EnemyModels
