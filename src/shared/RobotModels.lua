-- Modelos de los robots nuevos (los 5 de siempre siguen en Models.lua).
--   RobotModels.build(m, root, id): construye el robot alrededor de root (en el origen,
--     mirando a -Z), igual que MINER_BUILDERS de Models.
--   RobotModels.HEIGHT[id]: altura del centro sobre el suelo.
-- Cada robot sale de un cuerpo base (kind) con su paleta y un detalle propio (extra).
local Models = require(script.Parent.Models)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, RGB, RAD = CFrame.new, CFrame.Angles, Color3.fromRGB, math.rad
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local GLASS = { Material = Enum.Material.Glass, Transparency = 0.3 }
local EYE = RGB(25, 25, 35)
local STEEL = RGB(212, 218, 232)
local WHITE = RGB(250, 250, 255)

-- Todos los robots pican con una broca. "kind" solo cambia el adorno fijo de la base
-- (pinzas, cabeza de martillo, emisor láser, pala), para que no sean todos iguales.
-- La broca es un grupo "Bit" (gira); el collar y el adorno van pegados al brazo.
local function tool(m, kind, cf, size, color)
	local s = size
	box(m, 0.7 * s, 0.7 * s, 0.35 * s, cf * C(0, 0, 0.1 * s), dark(color, 0.35))
	Models.bit(m, cf, 1.3 * s, 0.6 * s, STEEL, color)
	if kind == "claw" then
		for _, side in { -1, 1 } do
			box(m, 0.15 * s, 0.3 * s, 0.7 * s, cf * C(side * 0.4 * s, 0, -0.3 * s), color)
		end
	elseif kind == "hammer" then
		box(m, 1 * s, 0.5 * s, 0.45 * s, cf * C(0, 0.45 * s, 0.1 * s), color)
	elseif kind == "laser" then
		box(m, 0.8 * s, 0.8 * s, 0.12 * s, cf * C(0, 0, -0.02 * s), color, NEON)
		box(m, 0.25 * s, 0.25 * s, 0.5 * s, cf * C(0, 0.42 * s, -0.1 * s), color, NEON)
	elseif kind == "scoop" then
		box(m, 0.9 * s, 0.12 * s, 0.9 * s, cf * C(0, -0.38 * s, -0.3 * s), color)
		box(m, 0.9 * s, 0.3 * s, 0.12 * s, cf * C(0, -0.3 * s, -0.75 * s), color)
	end
end

local function eyes(m, cf, color, gap, size)
	box(m, gap * 2 + size * 1.6, size * 1.6, 0.1, cf, EYE)
	for _, s in { -1, 1 } do
		box(m, size, size, 0.1, cf * C(s * gap, 0, -0.05), color, NEON)
	end
end

------------------------------------------------------------------ CUERPOS
local KINDS = {}

-- Cada cuerpo devuelve la altura de su punto más alto (t), donde se apoyan los detalles.

-- Robot pequeño con orugas. height 1.1
function KINDS.tracked(m, root, o)
	root.Size = Vector3.new(1.8, 1.2, 1.6)
	root.Color = o.body
	box(m, 1.6, 1.2, 1.4, C(0, 1.2, 0), o.top or light(o.body, 0.3))
	eyes(m, C(0, 1.25, -0.72), o.eye, 0.32, 0.28)
	for _, s in { -1, 1 } do
		box(m, 0.5, 0.55, 1.8, C(s * 0.75, -0.8, 0), RGB(45, 45, 60))
		box(m, 0.55, 0.2, 1.3, C(s * 0.75, -0.8, 0), RGB(120, 125, 140))
	end
	tool(m, o.tool, C(1.1, -0.1, -0.3), 1, o.accent)
	return 1.8
end

-- Robot de dos patas. height 2
function KINDS.walker(m, root, o)
	root.Size = Vector3.new(2, 1.8, 1.5)
	root.Color = o.body
	box(m, 1.6, 1.3, 1.4, C(0, 1.55, 0), o.top or light(o.body, 0.2))
	eyes(m, C(0, 1.6, -0.72), o.eye, 0.35, 0.3)
	for _, s in { -1, 1 } do
		box(m, 0.6, 1.4, 0.7, C(s * 0.55, -1.4, 0), dark(o.body, 0.35))
		box(m, 0.8, 0.35, 1.1, C(s * 0.55, -2, -0.15), o.accent)
		-- Brazo con el codo doblado: brazo hacia abajo y antebrazo hacia delante.
		box(m, 0.6, 0.8, 0.6, C(s * 1.3, 0.35, 0), dark(o.body, 0.15))
		box(m, 0.5, 0.5, 0.9, C(s * 1.3, -0.05, -0.45), dark(o.body, 0.3))
	end
	box(m, 0.6, 0.6, 0.35, C(-1.3, -0.05, -0.95), o.accent) -- puño izquierdo
	tool(m, o.tool, C(1.3, -0.05, -0.9), 1.1, o.accent)
	return 2.2
end

-- Bicho bajo de seis patas (cangrejo, escarabajo, salamandra). height 0.9
function KINDS.crawler(m, root, o)
	root.Size = Vector3.new(2.4, 0.9, 2.2)
	root.Color = o.body
	box(m, 2, 0.5, 1.8, C(0, 0.65, 0), o.top or light(o.body, 0.15))
	eyes(m, C(0, 0.3, -1.12), o.eye, 0.4, 0.26)
	for _, s in { -1, 1 } do
		for i = -1, 1 do
			box(m, 0.9, 0.25, 0.25, C(s * 1.5, -0.3, i * 0.7), dark(o.body, 0.3))
			box(m, 0.25, 0.6, 0.25, C(s * 1.85, -0.6, i * 0.7), dark(o.body, 0.4))
		end
		tool(m, o.tool, C(s * 0.8, 0, -1.05), 0.8, o.accent)
	end
	return 0.9
end

-- Robot volador con hélices o globo. height 4
function KINDS.flyer(m, root, o)
	root.Size = Vector3.new(1.6, 1.1, 1.6)
	root.Color = o.body
	box(m, 1.2, 0.4, 1.2, C(0, 0.75, 0), o.top or dark(o.body, 0.3))
	eyes(m, C(0, 0.05, -0.82), o.eye, 0.3, 0.26)
	for _, x in { -1, 1 } do
		box(m, 1.5, 0.15, 0.25, C(x * 1.1, 0.5, 0), WHITE)
		box(m, 0.25, 0.15, 1.5, C(x * 1.1, 0.5, 0), WHITE)
	end
	tool(m, o.tool, C(0, -0.5, 0) * A(RAD(-90), 0, 0), 1, o.accent)
	return 0.95
end

-- Robot grande de dos patas (legendarios y guardianes). height 3
function KINDS.big(m, root, o)
	root.Size = Vector3.new(2.6, 2.4, 1.8)
	root.Color = o.body
	box(m, 1.8, 1.4, 1.6, C(0, 1.9, 0), o.top or light(o.body, 0.15))
	eyes(m, C(0, 1.95, -0.82), o.eye, 0.4, 0.34)
	box(m, 1.2, 0.8, 0.1, C(0, 0.1, -0.92), o.accent, NEON)
	for _, s in { -1, 1 } do
		box(m, 0.9, 1.8, 1, C(s * 0.7, -2.1, 0), dark(o.body, 0.3))
		box(m, 1.1, 0.5, 1.5, C(s * 0.7, -2.9, -0.2), o.accent)
		box(m, 1.1, 1.1, 1.2, C(s * 1.85, 0.8, 0), light(o.body, 0.1))
		-- Brazo con el codo doblado: brazo hacia abajo y antebrazo hacia delante.
		box(m, 0.9, 1, 0.9, C(s * 1.85, -0.1, 0), dark(o.body, 0.15))
		box(m, 0.8, 0.8, 1.3, C(s * 1.85, -0.3, -0.75), dark(o.body, 0.3))
	end
	box(m, 1, 1, 0.5, C(-1.85, -0.3, -1.5), o.accent) -- puño izquierdo
	tool(m, o.tool, C(1.85, -0.3, -1.4), 1.5, o.accent)
	return 2.6
end

------------------------------------------------------------------ DETALLES
-- Cada detalle recibe t = altura del punto más alto del cuerpo, y se apoya ahí:
-- ninguna pieza queda en el aire.
local EXTRA = {}
function EXTRA.hat(m, o, t) -- sombrero de espantapájaros
	box(m, 2.6, 0.2, 2.6, C(0, t + 0.1, 0), RGB(214, 180, 100))
	box(m, 1.4, 0.9, 1.4, C(0, t + 0.6, 0), RGB(200, 166, 90))
	box(m, 1.5, 0.25, 1.5, C(0, t + 0.25, 0), RGB(200, 60, 50))
end
function EXTRA.cap(m, o, t) -- sombrero de seta
	box(m, 2.4, 0.6, 2.4, C(0, t + 0.3, 0), o.accent)
	box(m, 1.6, 0.5, 1.6, C(0, t + 0.75, 0), o.accent)
	box(m, 0.4, 0.3, 0.1, C(-0.6, t + 0.3, -1.21), WHITE)
	box(m, 0.4, 0.3, 0.1, C(0.5, t + 0.4, -1.21), WHITE)
end
function EXTRA.spores(m, o, t) -- esporas sobre tallos
	for i = 0, 2 do
		local h = 0.35 + (i % 2) * 0.4
		box(m, 0.12, h, 0.12, C(-0.6 + i * 0.6, t + h / 2, 0), WHITE)
		box(m, 0.35, 0.35, 0.35, C(-0.6 + i * 0.6, t + h + 0.1, 0), o.eye, NEON)
	end
end
function EXTRA.leaves(m, o, t)
	box(m, 0.25, 0.8, 0.25, C(0, t + 0.4, 0), RGB(80, 160, 70))
	box(m, 0.9, 0.2, 0.5, C(0.4, t + 0.8, 0), RGB(110, 210, 90))
	box(m, 0.9, 0.2, 0.5, C(-0.4, t + 0.7, 0), RGB(90, 190, 80))
end
function EXTRA.helmet(m, o, t) -- escafandra de buzo
	box(m, 2, 1.6, 2, C(0, t - 0.6, 0), RGB(214, 160, 60), { Material = Enum.Material.Metal })
	box(m, 1.1, 1, 0.2, C(0, t - 0.6, -1), RGB(140, 220, 255), GLASS)
end
function EXTRA.tentacles(m, o, t)
	for i = 0, 5 do
		local a = i * math.pi / 3
		box(m, 0.35, 1.2, 0.35, C(math.cos(a) * 0.8, -0.9, math.sin(a) * 0.8), o.accent)
	end
end
function EXTRA.dynamite(m, o, t)
	for i = -1, 1 do
		box(m, 0.35, 1, 0.35, C(i * 0.4, 0.4, 0.9), RGB(214, 52, 40))
	end
	box(m, 0.1, 0.5, 0.1, C(0, 1.1, 0.9), RGB(255, 200, 80), NEON)
end
function EXTRA.prism(m, o, t)
	box(m, 0.9, 1.4, 0.9, C(0, t + 0.65, 0) * A(0, RAD(45), 0), o.accent, { Material = Enum.Material.Glass, Transparency = 0.15 })
end
function EXTRA.geode(m, o, t)
	box(m, 1.4, 0.4, 1.4, C(0, t + 0.05, 0), RGB(120, 110, 130))
	for i = 0, 3 do
		box(m, 0.35, 0.8, 0.35, C(-0.45 + i * 0.3, t + 0.45, (i % 2) * 0.3), o.accent, NEON)
	end
end
function EXTRA.lantern(m, o, t)
	box(m, 0.25, 0.8, 0.25, C(0, t + 0.4, 0), RGB(60, 60, 70))
	box(m, 0.8, 0.9, 0.8, C(0, t + 1.1, 0), RGB(255, 200, 90), NEON)
	box(m, 1, 0.2, 1, C(0, t + 1.65, 0), RGB(60, 60, 70))
end
function EXTRA.minerHat(m, o, t)
	box(m, 2, 0.3, 2, C(0, t + 0.1, 0), RGB(255, 205, 40))
	box(m, 1.4, 0.6, 1.4, C(0, t + 0.5, 0), RGB(255, 205, 40))
	box(m, 0.5, 0.5, 0.3, C(0, t + 0.4, -0.8), RGB(255, 255, 200), NEON)
end
function EXTRA.cart(m, o, t) -- vagoneta enganchada detrás, con mineral
	box(m, 1.8, 1, 1.3, C(0, 0.1, 1.4), RGB(110, 80, 56))
	box(m, 1.9, 0.15, 1.4, C(0, 0.55, 1.4), RGB(70, 50, 36))
	for i = 0, 2 do
		box(m, 0.5, 0.5, 0.5, C(-0.55 + i * 0.55, 0.8, 1.4), ({ RGB(255, 190, 30), RGB(220, 30, 60), RGB(206, 214, 220) })[i + 1])
	end
end
function EXTRA.belly(m, o, t)
	box(m, 1.2, 1, 0.2, C(0, 0.2, -0.75), WHITE)
	box(m, 0.4, 0.3, 0.4, C(0, t - 0.95, -0.9), RGB(255, 170, 40)) -- pico
end
function EXTRA.plow(m, o, t)
	box(m, 2.4, 1, 0.3, C(0, -0.5, -1.25), RGB(255, 200, 40))
	for _, s in { -1, 1 } do
		box(m, 0.25, 0.25, 0.6, C(s * 0.6, -0.5, -0.95), RGB(70, 70, 80)) -- brazos de la pala
	end
	box(m, 0.3, 0.6, 0.3, C(0, t + 0.2, 0), RGB(255, 120, 30), NEON)
end
function EXTRA.fur(m, o, t)
	box(m, 2, 0.6, 1.9, C(0, t + 0.2, 0), WHITE)
	box(m, 0.4, 0.6, 0.4, C(-0.7, t + 0.6, 0), WHITE)
	box(m, 0.4, 0.6, 0.4, C(0.7, t + 0.6, 0), WHITE)
end
function EXTRA.flames(m, o, t) -- cresta de fuego sobre el lomo
	for i = 0, 2 do
		box(m, 0.35, 0.6 + i * 0.2, 0.35, C(0, t + 0.2 + i * 0.1, -0.2 + i * 0.45), RGB(255, 120 + i * 40, 30), NEON)
	end
end
function EXTRA.gauge(m, o, t)
	box(m, 0.8, 0.8, 0.2, C(0, t - 0.5, 0.75), WHITE)
	box(m, 0.1, 0.4, 0.06, C(0.1, t - 0.45, 0.87), RGB(220, 40, 40))
	box(m, 0.4, 1.2, 0.4, C(-0.6, t + 0.2, 0.3), RGB(70, 70, 80))
end
function EXTRA.anvil(m, o, t)
	box(m, 0.8, 0.6, 0.2, C(0, t - 0.75, -0.75), o.accent, NEON)
	box(m, 2.2, 0.3, 1.8, C(0, t - 0.2, 0), dark(o.body, 0.3))
end
function EXTRA.scarab(m, o, t)
	box(m, 2.2, 0.2, 1.9, C(0, t + 0.05, 0), RGB(255, 206, 60))
	box(m, 0.2, 0.25, 1.9, C(0, t + 0.15, 0), dark(o.body, 0.3))
end
function EXTRA.wraps(m, o, t)
	for i = 0, 3 do
		box(m, 1.7, 0.2, 1.5, C(0, t - 1.1 + i * 0.35, 0) * A(0, 0, RAD(i % 2 == 0 and 6 or -6)), RGB(236, 226, 196))
	end
end
function EXTRA.nemes(m, o, t) -- tocado de esfinge
	box(m, 2, 1, 1.6, C(0, t, 0.1), RGB(36, 84, 220))
	for i = 0, 2 do
		box(m, 2.05, 0.15, 1.65, C(0, t - 0.35 + i * 0.3, 0.1), RGB(255, 206, 60))
	end
	box(m, 0.5, 1.4, 0.5, C(0, t - 1.2, 0.9), RGB(36, 84, 220))
end
function EXTRA.balloon(m, o, t)
	box(m, 0.08, 1.6, 0.08, C(0, t + 0.75, 0), WHITE)
	box(m, 1.8, 2, 1.8, C(0, t + 2.45, 0), o.accent)
	box(m, 1.3, 0.4, 1.3, C(0, t + 3.55, 0), light(o.accent, 0.3))
end
function EXTRA.wings(m, o, t)
	for _, s in { -1, 1 } do
		box(m, 1.6, 0.15, 0.8, C(s * 1.4, 0.6, 0.2) * A(0, 0, RAD(s * 20)), o.accent)
	end
	box(m, 0.2, 0.2, 1, C(0, 0, -1.25), RGB(60, 60, 70)) -- pico largo
end
function EXTRA.whale(m, o, t)
	box(m, 3, 1.6, 4, C(0, 0.6, 0.6), o.body)
	box(m, 2.6, 0.5, 3.4, C(0, -0.3, 0.6), WHITE)
	box(m, 2.4, 0.3, 0.8, C(0, 0.8, 2.95), o.accent)
	box(m, 0.3, 1, 0.3, C(0, 1.8, 0), RGB(150, 210, 255), NEON)
end
function EXTRA.scrap(m, o, t) -- chatarra medio hundida en la cabeza
	box(m, 0.6, 0.6, 0.6, C(0.5, t + 0.1, 0.2) * A(0, RAD(30), RAD(20)), RGB(190, 100, 60))
	box(m, 0.5, 0.8, 0.4, C(-0.45, t + 0.2, -0.1) * A(RAD(15), 0, 0), RGB(140, 146, 160))
end
function EXTRA.recycle(m, o, t)
	box(m, 1.4, 1.2, 1.2, C(0, t + 0.6, 0.1), RGB(60, 140, 70))
	box(m, 1.5, 0.2, 1.3, C(0, t + 1.3, 0.1), RGB(40, 100, 50))
	box(m, 0.6, 0.6, 0.1, C(0, t + 0.6, -0.51), o.eye, NEON)
end
function EXTRA.coil(m, o, t)
	for i = 0, 3 do
		box(m, 0.9 - (i % 2) * 0.2, 0.26, 0.9 - (i % 2) * 0.2, C(0, t + 0.125 + i * 0.25, 0), RGB(214, 130, 70))
	end
	box(m, 0.7, 0.7, 0.7, C(0, t + 1.3, 0), RGB(130, 170, 255), NEON)
end
function EXTRA.cloud(m, o, t)
	box(m, 2.4, 1, 1.8, C(0, t + 0.45, 0), WHITE)
	box(m, 1.4, 0.8, 1.2, C(0.5, t + 1.05, 0), RGB(230, 236, 250))
	box(m, 0.2, 0.8, 0.2, C(-0.4, -0.5, 0), RGB(255, 236, 90), NEON)
end
function EXTRA.horns(m, o, t) -- cuernos apoyados en la cabeza
	for _, s in { -1, 1 } do
		box(m, 0.4, 1, 0.4, C(s * 0.7, t + 0.4, 0) * A(0, 0, RAD(-s * 25)), o.accent, NEON)
	end
end
function EXTRA.golem(m, o, t)
	box(m, 0.8, 0.8, 0.8, C(-0.6, t + 0.3, 0.3), RGB(120, 116, 110))
	box(m, 0.6, 0.6, 0.6, C(0.6, t + 0.2, -0.2), RGB(140, 132, 124))
	box(m, 0.5, 0.5, 0.1, C(0, 0.8, -0.92), RGB(80, 255, 140), NEON)
end
function EXTRA.dragon(m, o, t)
	for _, s in { -1, 1 } do
		box(m, 2.6, 0.2, 1.4, C(s * 2.4, 1.6, 0.5) * A(0, 0, RAD(s * 25)), dark(o.body, 0.2))
	end
	box(m, 1.2, 0.8, 1.4, C(0, t - 0.4, -1.1), o.body) -- hocico
	box(m, 0.8, 0.3, 0.1, C(0, t - 0.5, -1.84), o.accent, NEON)
	for i = 0, 3 do -- cola: cada tramo se mete en el anterior
		local w = 0.8 - i * 0.12
		box(m, w, w, 0.7, C(0, 0.6 - i * 0.2, 1.15 + i * 0.55), dark(o.body, 0.1 * i))
	end
end
function EXTRA.titan(m, o, t)
	box(m, 3, 0.4, 1.6, C(0, t + 0.2, 0), dark(o.body, 0.3))
	box(m, 0.3, 1.2, 0.3, C(0, t + 0.9, 0), STEEL)
	box(m, 0.5, 0.5, 0.5, C(0, t + 1.6, 0), RGB(255, 236, 90), NEON)
end
function EXTRA.colossus(m, o, t)
	for _, s in { -1, 1 } do
		box(m, 0.4, 1.4, 0.4, C(s * 1.85, 2, 0), RGB(214, 130, 70))
		box(m, 0.6, 0.6, 0.6, C(s * 1.85, 2.9, 0), RGB(130, 170, 255), NEON)
	end
end
function EXTRA.core(m, o, t)
	box(m, 0.5, 0.5, 0.5, C(0, t + 0.2, 0), dark(o.body, 0.2))
	box(m, 1.2, 1.2, 1.2, C(0, t + 0.9, 0) * A(RAD(45), RAD(45), 0), o.accent, NEON)
	local fire = Instance.new("Sparkles")
	fire.SparkleColor = o.accent
	fire.Parent = m:FindFirstChild("Root")
end
function EXTRA.living(m, o, t) -- broca gigante en la cabeza
	Models.bit(m, C(0, t, 0) * A(RAD(90), 0, 0), 2, 1.2, o.accent, o.eye)
	box(m, 0.4, 0.4, 0.4, C(0, t + 2.35, 0), o.eye, NEON)
end

------------------------------------------------------------------ CATÁLOGO
local SPECS = {
	Espantabot = { kind = "walker", body = RGB(190, 150, 90), accent = RGB(200, 60, 50), eye = RGB(255, 210, 60), tool = "scoop", extra = "hat" },
	Champibot = { kind = "tracked", body = RGB(240, 230, 210), accent = RGB(230, 70, 90), eye = RGB(255, 150, 190), tool = "drill", extra = "cap" },
	Esporatron = { kind = "walker", body = RGB(250, 140, 170), accent = RGB(120, 235, 255), eye = RGB(120, 235, 255), tool = "laser", extra = "spores" },
	Micelia = { kind = "walker", body = RGB(64, 168, 108), accent = RGB(140, 240, 90), eye = RGB(140, 240, 90), tool = "hammer", extra = "leaves" },
	Cangrebot = { kind = "crawler", body = RGB(240, 90, 60), accent = RGB(255, 150, 110), eye = RGB(255, 255, 200), tool = "claw" },
	Buzo = { kind = "walker", body = RGB(80, 110, 150), accent = RGB(214, 160, 60), eye = RGB(140, 220, 255), tool = "drill", extra = "helmet" },
	Pulpotron = { kind = "flyer", body = RGB(190, 90, 220), accent = RGB(230, 130, 255), eye = RGB(255, 255, 255), tool = "drill", extra = "tentacles" },
	Dinamitero = { kind = "walker", body = RGB(240, 120, 40), accent = RGB(255, 200, 40), eye = RGB(255, 80, 60), tool = "hammer", extra = "dynamite" },
	Prismabot = { kind = "tracked", body = RGB(146, 112, 214), accent = RGB(255, 190, 232), eye = RGB(196, 110, 255), tool = "laser", extra = "prism" },
	Geodron = { kind = "flyer", body = RGB(84, 64, 132), accent = RGB(176, 72, 255), eye = RGB(110, 255, 170), tool = "drill", extra = "geode" },
	LaserAmatista = { kind = "walker", body = RGB(120, 60, 200), accent = RGB(200, 120, 255), eye = RGB(255, 120, 255), tool = "laser", extra = "prism" },
	Vagonetin = { kind = "tracked", body = RGB(110, 80, 56), accent = RGB(255, 176, 50), eye = RGB(255, 200, 90), tool = "scoop", extra = "cart" },
	Farolillo = { kind = "walker", body = RGB(82, 68, 62), accent = RGB(255, 200, 90), eye = RGB(255, 200, 90), tool = "hammer", extra = "lantern" },
	TopoJefe = { kind = "walker", body = RGB(120, 80, 54), accent = RGB(255, 205, 40), eye = RGB(255, 255, 200), tool = "drill", extra = "minerHat" },
	Pinguibot = { kind = "walker", body = RGB(40, 44, 60), accent = RGB(255, 170, 40), eye = RGB(120, 220, 255), tool = "drill", extra = "belly" },
	Quitanieves = { kind = "tracked", body = RGB(70, 170, 250), accent = RGB(255, 200, 40), eye = RGB(255, 255, 255), tool = "scoop", extra = "plow" },
	Yeti = { kind = "big", body = RGB(200, 226, 255), accent = RGB(70, 170, 250), eye = RGB(70, 220, 255), tool = "hammer", extra = "fur" },
	Salamandron = { kind = "crawler", body = RGB(200, 60, 30), accent = RGB(255, 140, 0), eye = RGB(255, 230, 60), tool = "drill", extra = "flames" },
	Termobot = { kind = "walker", body = RGB(150, 150, 160), accent = RGB(255, 100, 34), eye = RGB(255, 120, 40), tool = "scoop", extra = "gauge" },
	Forjador = { kind = "big", body = RGB(64, 46, 50), accent = RGB(255, 140, 0), eye = RGB(255, 180, 40), tool = "hammer", extra = "anvil" },
	Escarabot = { kind = "crawler", body = RGB(36, 84, 220), accent = RGB(255, 206, 60), eye = RGB(40, 214, 206), tool = "claw", extra = "scarab" },
	Momitron = { kind = "walker", body = RGB(200, 186, 150), accent = RGB(255, 206, 60), eye = RGB(110, 255, 140), tool = "hammer", extra = "wraps" },
	Esfinge = { kind = "big", body = RGB(214, 150, 80), accent = RGB(255, 206, 60), eye = RGB(40, 214, 206), tool = "laser", extra = "nemes" },
	Globot = { kind = "flyer", body = RGB(250, 250, 255), accent = RGB(255, 130, 200), eye = RGB(110, 170, 255), tool = "scoop", extra = "balloon" },
	Colibri = { kind = "flyer", body = RGB(60, 200, 140), accent = RGB(180, 250, 60), eye = RGB(255, 255, 255), tool = "laser", extra = "wings" },
	Ballena = { kind = "flyer", body = RGB(110, 170, 255), accent = RGB(70, 120, 220), eye = RGB(255, 255, 255), tool = "scoop", extra = "whale" },
	Chatarrin = { kind = "tracked", body = RGB(190, 100, 60), accent = RGB(90, 220, 110), eye = RGB(90, 255, 120), tool = "drill", extra = "scrap" },
	Recicladora = { kind = "tracked", body = RGB(60, 140, 70), accent = RGB(216, 230, 244), eye = RGB(90, 255, 120), tool = "claw", extra = "recycle" },
	MechaChatarra = { kind = "big", body = RGB(140, 146, 160), accent = RGB(90, 220, 110), eye = RGB(60, 255, 220), tool = "drill", extra = "scrap" },
	Pararrayos = { kind = "tracked", body = RGB(70, 74, 110), accent = RGB(255, 236, 90), eye = RGB(130, 170, 255), tool = "drill", extra = "coil" },
	Nubetron = { kind = "flyer", body = RGB(170, 190, 236), accent = RGB(255, 236, 90), eye = RGB(60, 70, 120), tool = "laser", extra = "cloud" },
	Titan = { kind = "big", body = RGB(66, 70, 108), accent = RGB(255, 232, 70), eye = RGB(190, 120, 255), tool = "hammer", extra = "titan" },
	Golem = { kind = "big", body = RGB(150, 144, 132), accent = RGB(80, 255, 140), eye = RGB(80, 255, 140), tool = "hammer", extra = "golem" },
	Dragon = { kind = "big", body = RGB(150, 40, 30), accent = RGB(255, 120, 20), eye = RGB(255, 230, 60), tool = "claw", extra = "dragon" },
	Coloso = { kind = "big", body = RGB(80, 84, 130), accent = RGB(130, 170, 255), eye = RGB(255, 236, 90), tool = "laser", extra = "colossus" },
	Nucleo = { kind = "big", body = RGB(30, 30, 46), accent = RGB(255, 70, 120), eye = RGB(255, 70, 120), tool = "drill", extra = "core" },
	Viviente = { kind = "walker", body = RGB(212, 218, 232), accent = RGB(255, 196, 40), eye = RGB(0, 240, 255), tool = "drill", extra = "living" },
	-- Robotillos de cápsula (máquinas de la plaza)
	Tornillin = { kind = "tracked", body = RGB(150, 160, 175), accent = RGB(255, 140, 40), eye = RGB(255, 230, 90), tool = "drill" },
	Latabot = { kind = "walker", body = RGB(200, 70, 60), accent = RGB(235, 235, 240), eye = RGB(255, 255, 255), tool = "scoop" },
	Abejorro = { kind = "flyer", body = RGB(255, 200, 40), accent = RGB(40, 40, 50), eye = RGB(255, 255, 255), tool = "drill", extra = "wings" },
	Cubito = { kind = "crawler", body = RGB(90, 190, 230), accent = RGB(255, 255, 255), eye = RGB(255, 240, 120), tool = "claw" },
	Regadera = { kind = "walker", body = RGB(70, 170, 110), accent = RGB(200, 220, 230), eye = RGB(140, 230, 255), tool = "scoop", extra = "leaves" },
	Caracolix = { kind = "crawler", body = RGB(230, 170, 110), accent = RGB(150, 100, 70), eye = RGB(255, 255, 200), tool = "claw", extra = "cart" },
	Girasolar = { kind = "walker", body = RGB(90, 160, 70), accent = RGB(255, 205, 40), eye = RGB(255, 160, 40), tool = "laser", extra = "hat" },
	Ardillon = { kind = "walker", body = RGB(190, 110, 60), accent = RGB(250, 230, 200), eye = RGB(40, 40, 50), tool = "drill", extra = "fur" },
	Segadora = { kind = "tracked", body = RGB(220, 60, 50), accent = RGB(255, 210, 60), eye = RGB(255, 255, 255), tool = "claw", extra = "plow" },
	Almejatron = { kind = "crawler", body = RGB(120, 200, 220), accent = RGB(255, 170, 200), eye = RGB(255, 255, 255), tool = "scoop", extra = "helmet" },
	Setabomba = { kind = "walker", body = RGB(240, 230, 210), accent = RGB(170, 80, 220), eye = RGB(255, 120, 255), tool = "hammer", extra = "cap" },
	Tractoron = { kind = "big", body = RGB(60, 150, 80), accent = RGB(255, 205, 40), eye = RGB(255, 240, 120), tool = "drill", extra = "minerHat" },
	Mareabot = { kind = "flyer", body = RGB(50, 120, 210), accent = RGB(120, 235, 255), eye = RGB(255, 255, 255), tool = "laser", extra = "tentacles" },
	ReyTopo = { kind = "big", body = RGB(110, 76, 54), accent = RGB(255, 200, 50), eye = RGB(255, 60, 60), tool = "drill", extra = "horns" },
	Semilla = { kind = "flyer", body = RGB(80, 220, 120), accent = RGB(255, 240, 140), eye = RGB(255, 255, 255), tool = "laser", extra = "core" },
	Pedrusco = { kind = "crawler", body = RGB(130, 126, 140), accent = RGB(90, 86, 100), eye = RGB(255, 200, 90), tool = "hammer" },
	Linternin = { kind = "walker", body = RGB(90, 80, 70), accent = RGB(255, 210, 90), eye = RGB(255, 230, 140), tool = "drill", extra = "lantern" },
	Copito = { kind = "tracked", body = RGB(230, 240, 255), accent = RGB(120, 200, 255), eye = RGB(60, 160, 255), tool = "scoop" },
	Brasita = { kind = "walker", body = RGB(90, 50, 40), accent = RGB(255, 120, 30), eye = RGB(255, 220, 60), tool = "drill", extra = "flames" },
	Estalactin = { kind = "flyer", body = RGB(120, 90, 190), accent = RGB(200, 160, 255), eye = RGB(130, 255, 200), tool = "laser", extra = "prism" },
	Railbot = { kind = "tracked", body = RGB(140, 100, 60), accent = RGB(200, 200, 210), eye = RGB(255, 200, 90), tool = "scoop", extra = "cart" },
	Morsabot = { kind = "walker", body = RGB(110, 130, 160), accent = RGB(250, 250, 255), eye = RGB(120, 220, 255), tool = "hammer", extra = "belly" },
	Fuelle = { kind = "walker", body = RGB(150, 80, 50), accent = RGB(255, 170, 60), eye = RGB(255, 120, 40), tool = "hammer", extra = "gauge" },
	Geoda = { kind = "walker", body = RGB(80, 70, 100), accent = RGB(190, 90, 255), eye = RGB(255, 150, 255), tool = "laser", extra = "geode" },
	Barrenador = { kind = "tracked", body = RGB(200, 150, 40), accent = RGB(60, 60, 70), eye = RGB(255, 80, 60), tool = "drill", extra = "dynamite" },
	Glaciar = { kind = "big", body = RGB(170, 220, 255), accent = RGB(255, 255, 255), eye = RGB(60, 200, 255), tool = "scoop", extra = "fur" },
	Obsidiana = { kind = "big", body = RGB(40, 36, 48), accent = RGB(255, 90, 30), eye = RGB(255, 160, 40), tool = "hammer", extra = "anvil" },
	Luciernaga = { kind = "flyer", body = RGB(60, 50, 90), accent = RGB(160, 255, 120), eye = RGB(220, 255, 140), tool = "laser", extra = "spores" },
	Magmadon = { kind = "big", body = RGB(120, 40, 30), accent = RGB(255, 140, 0), eye = RGB(255, 230, 60), tool = "drill", extra = "dragon" },
	Corazon = { kind = "big", body = RGB(60, 40, 60), accent = RGB(255, 80, 120), eye = RGB(255, 220, 120), tool = "drill", extra = "core" },
	Arenito = { kind = "crawler", body = RGB(226, 190, 120), accent = RGB(170, 120, 70), eye = RGB(40, 214, 206), tool = "claw" },
	Cometin = { kind = "flyer", body = RGB(255, 130, 200), accent = RGB(255, 255, 255), eye = RGB(120, 220, 255), tool = "drill", extra = "balloon" },
	Tuerquita = { kind = "tracked", body = RGB(120, 126, 140), accent = RGB(90, 220, 110), eye = RGB(90, 255, 140), tool = "claw", extra = "scrap" },
	Chispin = { kind = "walker", body = RGB(70, 74, 120), accent = RGB(255, 230, 70), eye = RGB(255, 255, 160), tool = "drill" },
	Anubot = { kind = "walker", body = RGB(40, 44, 60), accent = RGB(255, 206, 60), eye = RGB(110, 255, 140), tool = "hammer", extra = "nemes" },
	Veleta = { kind = "flyer", body = RGB(240, 245, 255), accent = RGB(255, 120, 120), eye = RGB(70, 170, 250), tool = "laser", extra = "wings" },
	Prensa = { kind = "tracked", body = RGB(200, 120, 40), accent = RGB(60, 60, 70), eye = RGB(255, 230, 90), tool = "hammer", extra = "recycle" },
	Trueno = { kind = "walker", body = RGB(90, 96, 150), accent = RGB(140, 220, 255), eye = RGB(255, 255, 255), tool = "drill", extra = "cloud" },
	Obelisco = { kind = "big", body = RGB(214, 180, 110), accent = RGB(36, 84, 220), eye = RGB(40, 214, 206), tool = "laser", extra = "wraps" },
	Zepelin = { kind = "flyer", body = RGB(200, 90, 70), accent = RGB(250, 230, 190), eye = RGB(255, 230, 120), tool = "scoop", extra = "whale" },
	Iman = { kind = "walker", body = RGB(210, 50, 60), accent = RGB(200, 206, 220), eye = RGB(120, 220, 255), tool = "claw", extra = "coil" },
	Faraon = { kind = "big", body = RGB(214, 168, 70), accent = RGB(36, 84, 220), eye = RGB(110, 255, 200), tool = "laser", extra = "nemes" },
	Ciclon = { kind = "flyer", body = RGB(70, 80, 130), accent = RGB(160, 230, 255), eye = RGB(255, 255, 255), tool = "drill", extra = "cloud" },
	Leviatan = { kind = "flyer", body = RGB(40, 70, 140), accent = RGB(255, 206, 60), eye = RGB(255, 255, 255), tool = "scoop", extra = "whale" },
	Estrella = { kind = "flyer", body = RGB(255, 230, 120), accent = RGB(255, 120, 200), eye = RGB(255, 255, 255), tool = "drill", extra = "living" },
}

local RobotModels = {}
RobotModels.SPECS = SPECS
RobotModels.HEIGHT = {}
local HEIGHTS = { tracked = 1.1, walker = 2.15, crawler = 0.9, flyer = 4, big = 3.15 }
for id, spec in SPECS do
	RobotModels.HEIGHT[id] = HEIGHTS[spec.kind]
end

function RobotModels.has(id)
	return SPECS[id] ~= nil
end

function RobotModels.build(m, root, id)
	local spec = SPECS[id]
	local top = KINDS[spec.kind](m, root, spec)
	if spec.extra then
		EXTRA[spec.extra](m, spec, top)
	end
end

return RobotModels
