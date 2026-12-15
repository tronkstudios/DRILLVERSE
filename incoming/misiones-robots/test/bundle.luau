MODULES = {}
local cache = {}
-- Árbol falso: cada nodo sabe su ruta.
local Node = {}
NODE_MT = Node
Node.__index = function(self, key)
	local m = rawget(Node, key)
	if m then return m end
	local path = rawget(self, "path")
	local child = path and (path == "" and key or path .. "/" .. key) or key
	if key == "Parent" then
		local parent = string.match(path, "^(.*)/[^/]+$") or ""
		return setmetatable({ path = parent }, Node)
	end
	return setmetatable({ path = child }, Node)
end
function Node:WaitForChild(name) return self[name] end
function Node:Connect() end
function Node:GetPlayers() return {} end
task = { delay = function() end, spawn = function() end, wait = function() end, defer = function() end }
function Node:FindFirstChild(name) return self[name] end
local fakeGame = setmetatable({}, { __index = function(_, k)
	if k == "GetService" then
		return function(_, name)
			if name == "ReplicatedStorage" then return setmetatable({ path = "" }, Node) end
			return setmetatable({ path = "@" .. name }, Node)
		end
	end
end })
local realRequire = require
function require(node)
	local path = node.path
	if cache[path] ~= nil then return cache[path] end
	local fn = MODULES[path]
	assert(fn, "módulo no encontrado: " .. tostring(path))
	cache[path] = fn(setmetatable({ path = path }, Node), fakeGame)
	return cache[path]
end
local function rgb(r, g, b) return { r = r, g = g, b = b } end
Color3 = { fromRGB = rgb, new = rgb }
Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
local remoteLog = {}
REMOTE_LOG = remoteLog
INSTANCES = {}
Instance = { new = function(class)
	local o = { ClassName = class }
	table.insert(INSTANCES, o)
	function o:FireClient(_, ...) table.insert(remoteLog, { self.Name, ... }) end
	return o
end }
Random = { new = function(seed)
	local r = { s = seed }
	local function step() -- con semilla: generador propio y repetible; sin semilla: math.random
		r.s = (r.s * 1103515245 + 12345) % 2147483648
		return (r.s // 65536) % 32768 / 32768
	end
	function r:NextNumber(a, b) a = a or 0 b = b or 1 return a + (seed and step() or math.random()) * (b - a) end
	function r:NextInteger(a, b) if seed then return a + math.floor(step() * (b - a + 1)) end return math.random(a, b) end
	return r
end }
MODULES["Shared/Figures"] = function() return {} end -- solo modelos: no se prueban aquí
math.randomseed(42)
-- DataService falso
local DATA = {}
MODULES["Services/DataService"] = function()
	return { get = function(p) return DATA[p] end }
end
SET_DATA = function(p, d) DATA[p] = d end

MODULES["Shared/Config/Fields"] = function(script, game)
-- Las 12 zonas a pie, en tres regiones unidas por una gran avenida.
--   center = centro de la zona (Y = altura del suelo). entry = lado de la puerta
--   (W = -X, E = +X). tier = potencia de referencia: los minerales salen de ella.
--   mechanic = qué tiene de especial la zona (ver MechanicsService).
--   missions = tres encargos; al terminarlos (y con la potencia) se abre la siguiente.
--
-- Cada mineral tiene su forma de roca (shape), su forma de mineral (ore) y sus colores:
--   shape: mound (montón), pillar (pilar), geode (geoda abierta), slab (losas),
--          cluster (racimo de cristales), stack (torre de cubos), arch (arco)
--   ore:   nuggets (pepitas), vein (vetas), shards (cristales), blocks (bloques), rings (anillos)
--   rare = true: brilla, suelta partículas y cuenta para el álbum.
-- Vida = potencia de la zona x { 4, 8, 14, 30, 80 }. Valor = vida / 4 (algo más el raro).
local RGB = Color3.fromRGB
local V = Vector3.new

local HP = { 4, 8, 14, 30, 80 }
local WEIGHT = { 42, 24, 18, 12, 4 }

local Fields = {
	-------------------------------------------------------------- Región 1: Superficie
	{
		name = "Pradera Pedrusca", region = 1, requiredPower = 1, theme = "meadow", center = V(-160, 8, -350), entry = "E",
		ground = RGB(98, 204, 66), accent = RGB(255, 190, 40), soil = RGB(156, 104, 62), stone = RGB(150, 152, 162),
		mechanic = "streak", hint = "Rompe la roca marcada antes de 8 segundos para subir la racha",
		rocks = {
			{ id = "Piedra",  shape = "mound",  ore = "nuggets", color = RGB(225, 228, 232), stone = RGB(150, 154, 162) },
			{ id = "Arcilla", shape = "slab",   ore = "vein",    color = RGB(255, 190, 140), stone = RGB(202, 112, 74) },
			{ id = "Carbón",  shape = "stack",  ore = "blocks",  color = RGB(38, 38, 46),    stone = RGB(98, 98, 108) },
			{ id = "Cobre",   shape = "pillar", ore = "vein",    color = RGB(255, 132, 52),  stone = RGB(112, 142, 128) },
			{ id = "Oro",     shape = "geode",  ore = "nuggets", color = RGB(255, 208, 40),  stone = RGB(122, 92, 66) },
		},
		missions = { { kind = "break", goal = 12 }, { kind = "ore", ore = "Cobre", goal = 4 }, { kind = "mechanic", goal = 4, text = "Rompe rocas marcadas" } },
	},
	{
		name = "Bosque de Setas", region = 1, requiredPower = 3, theme = "mushroom", center = V(160, 2, -350), entry = "W",
		ground = RGB(64, 168, 108), accent = RGB(240, 70, 90), soil = RGB(118, 80, 62), stone = RGB(120, 112, 128),
		mechanic = "spores", hint = "Algunas rocas sueltan esporas: brotan mini rocas muy fáciles",
		rocks = {
			{ id = "Musgorita",   shape = "mound",   ore = "nuggets", color = RGB(140, 240, 90),  stone = RGB(76, 110, 76) },
			{ id = "Corteza",     shape = "stack",   ore = "vein",    color = RGB(230, 170, 100), stone = RGB(122, 80, 52) },
			{ id = "Esporita",    shape = "slab",    ore = "nuggets", color = RGB(255, 110, 150), stone = RGB(230, 214, 196) },
			{ id = "Jade",        shape = "pillar",  ore = "blocks",  color = RGB(40, 210, 140),  stone = RGB(58, 88, 84) },
			{ id = "Seta lunar",  shape = "cluster", ore = "shards",  color = RGB(120, 235, 255), stone = RGB(70, 60, 120) },
		},
		missions = { { kind = "break", goal = 20 }, { kind = "ore", ore = "Jade", goal = 8 }, { kind = "mechanic", goal = 6, text = "Rompe mini rocas de esporas" } },
	},
	{
		name = "Playa de Coral", region = 1, requiredPower = 8, theme = "coral", center = V(-160, 2, -610), entry = "E",
		ground = RGB(255, 222, 150), accent = RGB(50, 190, 215), soil = RGB(226, 180, 112), stone = RGB(214, 188, 150),
		mechanic = "tide", hint = "Cada minuto sube la marea y deja perlas que duran poco",
		rocks = {
			{ id = "Concha",       shape = "slab",    ore = "nuggets", color = RGB(255, 236, 214), stone = RGB(236, 170, 130) },
			{ id = "Coral rosa",   shape = "cluster", ore = "shards",  color = RGB(255, 120, 150), stone = RGB(196, 150, 130) },
			{ id = "Aguamarina",   shape = "geode",   ore = "shards",  color = RGB(80, 230, 220),  stone = RGB(86, 120, 140) },
			{ id = "Ámbar",        shape = "mound",   ore = "blocks",  color = RGB(255, 168, 30),  stone = RGB(150, 108, 74) },
			{ id = "Perla gigante", shape = "geode",  ore = "nuggets", color = RGB(250, 244, 255), stone = RGB(240, 150, 190) },
		},
		missions = { { kind = "break", goal = 30 }, { kind = "ore", ore = "Ámbar", goal = 10 }, { kind = "mechanic", goal = 5, text = "Recoge perlas de la marea" } },
	},
	{
		name = "Cantera Vieja", region = 1, requiredPower = 20, theme = "quarry", center = V(160, 2, -610), entry = "W",
		ground = RGB(200, 178, 142), accent = RGB(240, 120, 40), soil = RGB(160, 132, 102), stone = RGB(132, 122, 114),
		mechanic = "explosive", hint = "Las rocas con dinamita dañan a todas las de su alrededor",
		rocks = {
			{ id = "Granito",   shape = "stack",  ore = "nuggets", color = RGB(236, 200, 196), stone = RGB(172, 128, 124) },
			{ id = "Hierro",    shape = "mound",  ore = "vein",    color = RGB(226, 150, 110), stone = RGB(104, 96, 98) },
			{ id = "Plata",     shape = "pillar", ore = "blocks",  color = RGB(226, 236, 246), stone = RGB(92, 102, 122) },
			{ id = "Malaquita", shape = "slab",   ore = "rings",   color = RGB(30, 200, 130),  stone = RGB(50, 80, 72) },
			{ id = "Diamante",  shape = "geode",  ore = "shards",  color = RGB(150, 240, 255), stone = RGB(62, 60, 76) },
		},
		missions = { { kind = "break", goal = 40 }, { kind = "ore", ore = "Malaquita", goal = 12 }, { kind = "mechanic", goal = 6, text = "Explota rocas con dinamita" } },
	},
	-------------------------------------------------------------- Región 2: Subsuelo
	{
		name = "Cueva de Cristal", region = 2, requiredPower = 50, theme = "crystal", center = V(-160, -38, -1030), entry = "E",
		ground = RGB(146, 112, 214), accent = RGB(196, 110, 255), soil = RGB(104, 76, 160), stone = RGB(84, 64, 132),
		mechanic = "weakpoint", hint = "Apunta al cubo brillante de la roca: hace el triple de daño",
		rocks = {
			{ id = "Amatista", shape = "cluster", ore = "shards",  color = RGB(176, 72, 255),  stone = RGB(92, 70, 140) },
			{ id = "Fluorita", shape = "stack",   ore = "blocks",  color = RGB(110, 255, 170), stone = RGB(78, 66, 120) },
			{ id = "Cuarzo",   shape = "pillar",  ore = "shards",  color = RGB(255, 190, 232), stone = RGB(236, 232, 244) },
			{ id = "Zafiro",   shape = "geode",   ore = "shards",  color = RGB(40, 112, 255),  stone = RGB(58, 66, 104) },
			{ id = "Ópalo",    shape = "arch",    ore = "rings",   color = RGB(120, 255, 226), stone = RGB(240, 224, 255) },
		},
		missions = { { kind = "break", goal = 45 }, { kind = "ore", ore = "Zafiro", goal = 15 }, { kind = "mechanic", goal = 30, text = "Acierta en puntos débiles" } },
	},
	{
		name = "Mina Abandonada", region = 2, requiredPower = 130, theme = "mine", center = V(160, -38, -1030), entry = "W",
		ground = RGB(146, 108, 76), accent = RGB(255, 176, 50), soil = RGB(102, 74, 54), stone = RGB(82, 68, 62),
		mechanic = "cart", hint = "Una vagoneta cargada da vueltas: tócala para llevarte mineral",
		rocks = {
			{ id = "Estaño",      shape = "mound",  ore = "blocks",  color = RGB(206, 214, 220), stone = RGB(116, 92, 76) },
			{ id = "Plomo",       shape = "stack",  ore = "nuggets", color = RGB(124, 136, 176), stone = RGB(58, 58, 70) },
			{ id = "Pirita",      shape = "slab",   ore = "blocks",  color = RGB(246, 220, 100), stone = RGB(110, 88, 58) },
			{ id = "Granate",     shape = "geode",  ore = "nuggets", color = RGB(220, 30, 60),   stone = RGB(90, 66, 60) },
			{ id = "Oro antiguo", shape = "arch",   ore = "nuggets", color = RGB(255, 190, 30),  stone = RGB(86, 58, 40) },
		},
		missions = { { kind = "break", goal = 50 }, { kind = "ore", ore = "Granate", goal = 15 }, { kind = "mechanic", goal = 5, text = "Asalta la vagoneta" } },
	},
	{
		name = "Gruta Helada", region = 2, requiredPower = 330, theme = "ice", center = V(-160, -38, -1270), entry = "E",
		ground = RGB(214, 238, 250), accent = RGB(70, 170, 250), soil = RGB(150, 196, 226), stone = RGB(110, 150, 190),
		mechanic = "frozen", hint = "Primero rompe el hielo. El mineral congelado vale un 50 % más",
		rocks = {
			{ id = "Escarcha",      shape = "mound",   ore = "shards",  color = RGB(190, 240, 255), stone = RGB(150, 180, 206) },
			{ id = "Cobalto",       shape = "stack",   ore = "vein",    color = RGB(40, 90, 240),   stone = RGB(84, 100, 136) },
			{ id = "Topacio azul",  shape = "pillar",  ore = "shards",  color = RGB(60, 200, 255),  stone = RGB(228, 240, 250) },
			{ id = "Platino",       shape = "slab",    ore = "blocks",  color = RGB(236, 240, 250), stone = RGB(96, 112, 146) },
			{ id = "Corazón helado", shape = "cluster", ore = "shards", color = RGB(90, 255, 250),  stone = RGB(200, 226, 255) },
		},
		missions = { { kind = "break", goal = 55 }, { kind = "ore", ore = "Platino", goal = 16 }, { kind = "mechanic", goal = 25, text = "Descongela rocas" } },
	},
	{
		name = "Volcán Burbujeante", region = 2, requiredPower = 850, theme = "volcano", center = V(160, -38, -1270), entry = "W",
		ground = RGB(122, 78, 70), accent = RGB(255, 100, 34), soil = RGB(86, 52, 50), stone = RGB(64, 46, 50),
		mechanic = "geyser", hint = "Los géiseres lanzan mineral por los aires: cógelo antes de que se enfríe",
		rocks = {
			{ id = "Obsidiana",       shape = "stack",  ore = "vein",    color = RGB(150, 84, 255), stone = RGB(38, 30, 52) },
			{ id = "Azufre",          shape = "mound",  ore = "nuggets", color = RGB(240, 255, 60), stone = RGB(150, 140, 70) },
			{ id = "Rubí",            shape = "geode",  ore = "shards",  color = RGB(255, 30, 70),  stone = RGB(84, 58, 62) },
			{ id = "Magmita",         shape = "slab",   ore = "vein",    color = RGB(255, 140, 0),  stone = RGB(48, 34, 38), glow = true },
			{ id = "Corazón de lava", shape = "pillar", ore = "rings",   color = RGB(255, 76, 20),  stone = RGB(30, 22, 28) },
		},
		missions = { { kind = "break", goal = 60 }, { kind = "ore", ore = "Magmita", goal = 18 }, { kind = "mechanic", goal = 12, text = "Recoge mineral de los géiseres" } },
	},
	-------------------------------------------------------------- Región 3: Alturas
	{
		name = "Desierto de Ruinas", region = 3, requiredPower = 2200, theme = "ruins", center = V(-160, 42, -1690), entry = "E",
		ground = RGB(244, 206, 124), accent = RGB(226, 150, 40), soil = RGB(208, 160, 90), stone = RGB(190, 150, 96),
		mechanic = "sandstorm", hint = "Durante la tormenta de arena todo el mineral vale el doble",
		rocks = {
			{ id = "Arenisca",      shape = "slab",   ore = "vein",    color = RGB(255, 232, 170), stone = RGB(214, 160, 94) },
			{ id = "Turquesa",      shape = "mound",  ore = "nuggets", color = RGB(40, 214, 206),  stone = RGB(190, 140, 90) },
			{ id = "Lapislázuli",   shape = "stack",  ore = "blocks",  color = RGB(36, 84, 220),   stone = RGB(226, 196, 130) },
			{ id = "Cornalina",     shape = "pillar", ore = "rings",   color = RGB(255, 90, 40),   stone = RGB(236, 210, 150) },
			{ id = "Ojo del faraón", shape = "arch",  ore = "rings",   color = RGB(255, 216, 60),  stone = RGB(36, 60, 130) },
		},
		missions = { { kind = "break", goal = 65 }, { kind = "ore", ore = "Cornalina", goal = 20 }, { kind = "mechanic", goal = 10, text = "Rompe rocas en plena tormenta" } },
	},
	{
		name = "Islas Flotantes", region = 3, requiredPower = 5600, theme = "islands", center = V(160, 42, -1690), entry = "W",
		ground = RGB(120, 220, 120), accent = RGB(255, 130, 200), soil = RGB(170, 120, 90), stone = RGB(150, 140, 170),
		mechanic = "giant", hint = "En la isla del centro hay una roca gigante para todos a la vez",
		rocks = {
			{ id = "Nubita",       shape = "mound",   ore = "blocks",  color = RGB(255, 255, 255), stone = RGB(170, 206, 240) },
			{ id = "Peridoto",     shape = "pillar",  ore = "shards",  color = RGB(180, 250, 60),  stone = RGB(120, 110, 140) },
			{ id = "Cuarzo rosa",  shape = "cluster", ore = "shards",  color = RGB(255, 150, 200), stone = RGB(196, 170, 210) },
			{ id = "Celestita",    shape = "geode",   ore = "blocks",  color = RGB(110, 170, 255), stone = RGB(230, 220, 244) },
			{ id = "Pluma solar",  shape = "arch",    ore = "rings",   color = RGB(255, 236, 120), stone = RGB(255, 200, 220) },
		},
		missions = { { kind = "break", goal = 70 }, { kind = "ore", ore = "Celestita", goal = 20 }, { kind = "mechanic", goal = 1, text = "Ayuda a romper la roca gigante" } },
	},
	{
		name = "Chatarrería de Robots", region = 3, requiredPower = 14500, theme = "scrap", center = V(-160, 42, -1930), entry = "E",
		ground = RGB(150, 140, 136), accent = RGB(90, 220, 110), soil = RGB(116, 96, 88), stone = RGB(96, 100, 116),
		mechanic = "combo", hint = "Rompe tres rocas seguidas del mismo mineral: premio triple",
		rocks = {
			{ id = "Chatarra",     shape = "mound",  ore = "blocks",  color = RGB(230, 120, 70),  stone = RGB(124, 104, 98) },
			{ id = "Circuitos",    shape = "slab",   ore = "vein",    color = RGB(90, 255, 120),  stone = RGB(30, 92, 62) },
			{ id = "Acero negro",  shape = "stack",  ore = "rings",   color = RGB(170, 184, 206), stone = RGB(44, 48, 60) },
			{ id = "Titanio",      shape = "pillar", ore = "blocks",  color = RGB(216, 230, 244), stone = RGB(110, 124, 150) },
			{ id = "Chip cuántico", shape = "geode", ore = "blocks",  color = RGB(60, 255, 220),  stone = RGB(50, 54, 80) },
		},
		missions = { { kind = "break", goal = 75 }, { kind = "ore", ore = "Titanio", goal = 22 }, { kind = "mechanic", goal = 5, text = "Haz combos de tres iguales" } },
	},
	{
		name = "Cumbre de la Tormenta", region = 3, requiredPower = 37000, theme = "storm", center = V(160, 42, -1930), entry = "W",
		ground = RGB(128, 140, 184), accent = RGB(255, 232, 70), soil = RGB(84, 90, 130), stone = RGB(66, 70, 108),
		mechanic = "lightning", hint = "Cae un rayo cada poco y deja una roca cargada de energía",
		rocks = {
			{ id = "Pizarra",         shape = "slab",    ore = "vein",   color = RGB(170, 190, 236), stone = RGB(70, 78, 112) },
			{ id = "Galvanita",       shape = "stack",   ore = "rings",  color = RGB(255, 240, 90),  stone = RGB(60, 64, 100) },
			{ id = "Electrum",        shape = "mound",   ore = "blocks", color = RGB(240, 220, 130), stone = RGB(96, 104, 150), glow = true },
			{ id = "Cristal de rayo", shape = "cluster", ore = "shards", color = RGB(130, 170, 255), stone = RGB(52, 54, 92), glow = true },
			{ id = "Ojo del huracán", shape = "pillar",  ore = "rings",  color = RGB(190, 120, 255), stone = RGB(236, 240, 255) },
		},
		missions = { { kind = "break", goal = 80 }, { kind = "ore", ore = "Cristal de rayo", goal = 24 }, { kind = "mechanic", goal = 8, text = "Rompe rocas cargadas por rayos" } },
	},
}

for id, field in Fields do
	field.id = id
	field.exit = nil
	for i, rock in field.rocks do
		rock.hp = field.requiredPower * HP[i]
		rock.value = rock.hp / 4 * (i == 5 and 1.1 or 1)
		rock.weight = WEIGHT[i]
		rock.rare = i == 5 or nil
	end
end

return Fields

end

MODULES["Shared/Config/Drills"] = function(script, game)
-- Taladros a pie: uno nuevo por zona. Potencia ~x2,6 y precio ~x3 a x6 cada vez.
-- style = aspecto (ver DRILL_STYLES en Models). El penúltimo desbloquea los mechas.
return {
	{ id = 1,  name = "Pico de madera",      power = 1,      price = 0 },
	{ id = 2,  name = "Taladro de mano",     power = 3,      price = 60 },
	{ id = 3,  name = "Taladro eléctrico",   power = 8,      price = 500 },
	{ id = 4,  name = "Taladro marino",      power = 20,     price = 3000 },
	{ id = 5,  name = "Perforadora",         power = 50,     price = 15000 },
	{ id = 6,  name = "Taladro de cuarzo",   power = 130,    price = 60000 },
	{ id = 7,  name = "Taladro de vapor",    power = 330,    price = 220000 },
	{ id = 8,  name = "Rompehielos",         power = 850,    price = 750000 },
	{ id = 9,  name = "Taladro de magma",    power = 2200,   price = 2400000 },
	{ id = 10, name = "Barrena del faraón",  power = 5600,   price = 7500000 },
	{ id = 11, name = "Taladro láser",       power = 14500,  price = 22000000 },
	{ id = 12, name = "Barrena Titán",       power = 37000,  price = 70000000 },
	{ id = 13, name = "Taladro de tormenta", power = 95000,  price = 200000000 },
	{ id = 14, name = "Barrena Infinita",    power = 240000, price = 600000000 },
}

end

MODULES["Shared/Config/Upgrades"] = function(script, game)
-- Mejoras del taladro actual. Se reinician al comprar un taladro nuevo.
-- coste(n) = max(precioTaladro, 20) * costPct * 1.15^n
return {
	Power    = { name = "Potencia",  costPct = 0.10, maxLevel = 20, perLevel = 0.10,  order = 1 },
	Speed    = { name = "Velocidad", costPct = 0.08, maxLevel = 20, perLevel = 0.10,  order = 2 },
	Backpack = { name = "Mochila",   costPct = 0.05, maxLevel = 20, perLevel = 10,    order = 3 },
	Luck     = { name = "Suerte",    costPct = 0.12, maxLevel = 20, perLevel = 0.004, order = 4 },
}

end

MODULES["Shared/Config/Miners"] = function(script, game)
-- Robots mineros. Hay dos familias:
--   * Robots de misión: se ganan con misiones y cajas; los comunes también se compran.
--   * Robotillos de cápsula (currency = "gacha"): salen de las máquinas de cápsulas
--     (ver Config/Gacha). 15 por cápsula: 4 comunes, 4 poco comunes, 3 raros, 2 épicos,
--     1 legendario y 1 mítico.
-- Su potencia sigue a tu zona más alta, así nunca se quedan viejos:
--   potencia = potencia de tu zona más alta x rareza x función x mutación x (1 + 0,1 x nivel)
-- Los niveles no tienen tope y se suben con tuercas (ver Formulas.minerUpgradeCost).
--
-- zone   = zona de la que es el robot (paleta, tienda y especialidad)
-- rarity = C común, PC poco común, R raro, E épico, L legendario, M mítico
-- role   = picador, acarreador, buscador, mecanico, especialista, guardian
-- currency: "coins" = la tienda lo vende cuando abres su zona; "quest" = solo misiones y
--           cajas; "gacha" = cápsulas; "robux" = producto de desarrollador.
-- interval = segundos entre golpes. El modelo está en RobotModels.
--
-- Mutaciones: cualquier robot puede salir Dorado o Arcoíris. Se guardan como un robot
-- aparte con el id "Robot+G" o "Robot+A"; Miners.byId los entiende solo.
local Miners = {}

Miners.MAX_LEVEL = math.huge -- sin tope
Miners.LEVEL_BONUS = 0.1     -- +10 % de potencia por nivel
Miners.UPGRADE_BASE = 20     -- tuercas del nivel 1; el nivel n cuesta 20 x n^1,6
Miners.UPGRADE_POWER = 1.6
Miners.SHOP_PRICE = 0.4      -- precio en tienda = precio del taladro de su zona x 0,4 + 40

Miners.RARITY_ORDER = { "C", "PC", "R", "E", "L", "M" }
Miners.RARITY = {
	C  = { name = "Común",      mult = 0.04,  color = Color3.fromRGB(190, 196, 206), order = 1, scrap = 10 },
	PC = { name = "Poco común", mult = 0.056, color = Color3.fromRGB(110, 210, 120), order = 2, scrap = 15 },
	R  = { name = "Raro",       mult = 0.08,  color = Color3.fromRGB(70, 160, 255),  order = 3, scrap = 20 },
	E  = { name = "Épico",      mult = 0.12,  color = Color3.fromRGB(190, 90, 255),  order = 4, scrap = 35 },
	L  = { name = "Legendario", mult = 0.20,  color = Color3.fromRGB(255, 180, 40),  order = 5, scrap = 80 },
	M  = { name = "Mítico",     mult = 0.40,  color = Color3.fromRGB(255, 70, 120),  order = 6, scrap = 200 },
}

Miners.MUTATIONS = {
	G = { name = "Dorado",   mult = 2, chance = 1 / 50,  color = Color3.fromRGB(255, 200, 50), scrap = 3 },
	A = { name = "Arcoíris", mult = 5, chance = 1 / 500, color = Color3.fromRGB(255, 120, 220), scrap = 10 },
}

-- bonus = lo que hace aparte, de común a mítico.
Miners.ROLES = {
	picador      = { name = "Picador",      power = 1.0, text = "Pica más que nadie" },
	acarreador   = { name = "Acarreador",   power = 0.7, text = "+%d %% de valor en tu mina", bonus = { C = 2, PC = 3, R = 4, E = 6, L = 10, M = 15 } },
	buscador     = { name = "Buscador",     power = 0.7, text = "+%.1f de suerte de brillo si te acompaña", bonus = { C = 0.2, PC = 0.3, R = 0.4, E = 0.7, L = 1.0, M = 1.5 } },
	mecanico     = { name = "Mecánico",     power = 0.6, text = "+%d %% a tu taladro si te acompaña", bonus = { C = 3, PC = 4, R = 5, E = 8, L = 12, M = 18 } },
	especialista = { name = "Especialista", power = 0.8, text = "Triple daño en la mecánica de su zona" },
	guardian     = { name = "Guardián",     power = 0.7, text = "Doble daño en combate" },
}

local list = {
	-- Pradera
	{ id = "Minibot",      name = "Minibot",          zone = 1,  rarity = "C", role = "picador",      currency = "coins", interval = 1.2 },
	{ id = "Topo",         name = "Topo Mecánico",    zone = 1,  rarity = "R", role = "picador",      currency = "quest", interval = 1.0 },
	{ id = "Espantabot",   name = "Espantabot",       zone = 1,  rarity = "E", role = "especialista", currency = "quest", interval = 1.0 },
	-- Bosque de Setas
	{ id = "Champibot",    name = "Champibot",        zone = 2,  rarity = "C", role = "picador",      currency = "coins", interval = 1.1 },
	{ id = "Esporatron",   name = "Esporatrón",       zone = 2,  rarity = "R", role = "buscador",     currency = "quest", interval = 1.0 },
	{ id = "Micelia",      name = "Micelia",          zone = 2,  rarity = "E", role = "mecanico",     currency = "quest", interval = 1.0 },
	-- Playa de Coral
	{ id = "Cangrebot",    name = "Cangrebot",        zone = 3,  rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Buzo",         name = "Buzo de Latón",    zone = 3,  rarity = "R", role = "acarreador",   currency = "quest", interval = 1.0 },
	{ id = "Pulpotron",    name = "Pulpotrón",        zone = 3,  rarity = "E", role = "picador",      currency = "quest", interval = 0.8 },
	-- Cantera Vieja
	{ id = "Dron",         name = "Dron Perforador",  zone = 4,  rarity = "C", role = "picador",      currency = "coins", interval = 0.8 },
	{ id = "Excavadora",   name = "Mini Excavadora",  zone = 4,  rarity = "R", role = "picador",      currency = "quest", interval = 1.0 },
	{ id = "Dinamitero",   name = "Dinamitero",       zone = 4,  rarity = "E", role = "especialista", currency = "quest", interval = 1.0 },
	-- Cueva de Cristal
	{ id = "Prismabot",    name = "Prismabot",        zone = 5,  rarity = "C", role = "buscador",     currency = "coins", interval = 1.0 },
	{ id = "Geodron",      name = "Geodrón",          zone = 5,  rarity = "R", role = "buscador",     currency = "quest", interval = 0.9 },
	{ id = "LaserAmatista", name = "Láser Amatista",  zone = 5,  rarity = "E", role = "especialista", currency = "quest", interval = 0.9 },
	-- Mina Abandonada
	{ id = "Vagonetin",    name = "Vagonetín",        zone = 6,  rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Farolillo",    name = "Farolillo",        zone = 6,  rarity = "R", role = "mecanico",     currency = "quest", interval = 1.0 },
	{ id = "TopoJefe",     name = "Topo Jefe",        zone = 6,  rarity = "E", role = "picador",      currency = "quest", interval = 0.9 },
	-- Gruta Helada
	{ id = "Pinguibot",    name = "Pingüibot",        zone = 7,  rarity = "C", role = "picador",      currency = "coins", interval = 1.0 },
	{ id = "Quitanieves",  name = "Quitanieves",      zone = 7,  rarity = "R", role = "especialista", currency = "quest", interval = 1.0 },
	{ id = "Yeti",         name = "Yeti Mecánico",    zone = 7,  rarity = "E", role = "guardian",     currency = "quest", interval = 1.1 },
	-- Volcán Burbujeante
	{ id = "Salamandron",  name = "Salamandrón",      zone = 8,  rarity = "C", role = "picador",      currency = "coins", interval = 0.9 },
	{ id = "Termobot",     name = "Termobot",         zone = 8,  rarity = "R", role = "acarreador",   currency = "quest", interval = 1.0 },
	{ id = "Forjador",     name = "Forjador",         zone = 8,  rarity = "E", role = "mecanico",     currency = "quest", interval = 1.0 },
	-- Desierto de Ruinas
	{ id = "Escarabot",    name = "Escarabot",        zone = 9,  rarity = "C", role = "buscador",     currency = "coins", interval = 1.0 },
	{ id = "Momitron",     name = "Momitrón",         zone = 9,  rarity = "R", role = "guardian",     currency = "quest", interval = 1.1 },
	{ id = "Esfinge",      name = "Esfinge de Cobre", zone = 9,  rarity = "E", role = "buscador",     currency = "quest", interval = 1.0 },
	-- Islas Flotantes
	{ id = "Globot",       name = "Globot",           zone = 10, rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Colibri",      name = "Colibrí-dron",     zone = 10, rarity = "R", role = "buscador",     currency = "quest", interval = 0.7 },
	{ id = "Ballena",      name = "Ballena Celeste",  zone = 10, rarity = "E", role = "acarreador",   currency = "quest", interval = 1.2 },
	-- Chatarrería de Robots
	{ id = "Chatarrin",    name = "Chatarrín",        zone = 11, rarity = "C", role = "picador",      currency = "coins", interval = 1.0 },
	{ id = "Recicladora",  name = "Recicladora",      zone = 11, rarity = "R", role = "acarreador",   currency = "quest", interval = 1.0 },
	{ id = "MechaChatarra", name = "Mecha Chatarrero", zone = 11, rarity = "E", role = "picador",     currency = "quest", interval = 0.9 },
	-- Cumbre de la Tormenta
	{ id = "Pararrayos",   name = "Pararrayos",       zone = 12, rarity = "C", role = "especialista", currency = "coins", interval = 1.0 },
	{ id = "Nubetron",     name = "Nubetrón",         zone = 12, rarity = "R", role = "mecanico",     currency = "quest", interval = 1.0 },
	{ id = "Titan",        name = "Titán de Tormenta", zone = 12, rarity = "E", role = "guardian",    currency = "quest", interval = 1.1 },
	-- Legendarios (cadenas completas de las zonas 4, 8 y 12)
	{ id = "Golem",        name = "Gólem de Cantera", zone = 4,  rarity = "L", role = "picador",      currency = "quest", interval = 1.2 },
	{ id = "Dragon",       name = "Dragón de Magma",  zone = 8,  rarity = "L", role = "guardian",     currency = "quest", interval = 1.0 },
	{ id = "Coloso",       name = "Coloso Eléctrico", zone = 12, rarity = "L", role = "mecanico",     currency = "quest", interval = 1.0 },
	-- Míticos
	{ id = "Nucleo",       name = "Núcleo Infinito",  zone = 12, rarity = "M", role = "picador",      currency = "quest", interval = 0.8 },
	{ id = "Viviente",     name = "Taladro Viviente", zone = 12, rarity = "M", role = "mecanico",     currency = "quest", interval = 0.9 },
	-- Cápsula Superficie
	{ id = "Tornillin", name = "Tornillín", zone = 1, rarity = "C", role = "picador", currency = "gacha", capsule = 1, interval = 1.2 },
	{ id = "Latabot", name = "Latabot", zone = 1, rarity = "C", role = "acarreador", currency = "gacha", capsule = 1, interval = 1.2 },
	{ id = "Abejorro", name = "Abejorro", zone = 2, rarity = "C", role = "buscador", currency = "gacha", capsule = 1, interval = 1.1 },
	{ id = "Cubito", name = "Cubito", zone = 3, rarity = "C", role = "picador", currency = "gacha", capsule = 1, interval = 1.2 },
	{ id = "Regadera", name = "Regadera", zone = 1, rarity = "PC", role = "mecanico", currency = "gacha", capsule = 1, interval = 1.1 },
	{ id = "Caracolix", name = "Caracolix", zone = 3, rarity = "PC", role = "acarreador", currency = "gacha", capsule = 1, interval = 1.2 },
	{ id = "Girasolar", name = "Girasolar", zone = 1, rarity = "PC", role = "buscador", currency = "gacha", capsule = 1, interval = 1.1 },
	{ id = "Ardillon", name = "Ardillón", zone = 2, rarity = "PC", role = "picador", currency = "gacha", capsule = 1, interval = 1.0 },
	{ id = "Segadora", name = "Segadora", zone = 1, rarity = "R", role = "picador", currency = "gacha", capsule = 1, interval = 0.9 },
	{ id = "Almejatron", name = "Almejatrón", zone = 3, rarity = "R", role = "acarreador", currency = "gacha", capsule = 1, interval = 1.0 },
	{ id = "Setabomba", name = "Setabomba", zone = 2, rarity = "R", role = "especialista", currency = "gacha", capsule = 1, interval = 1.0 },
	{ id = "Tractoron", name = "Tractorón", zone = 4, rarity = "E", role = "picador", currency = "gacha", capsule = 1, interval = 0.9 },
	{ id = "Mareabot", name = "Mareabot", zone = 3, rarity = "E", role = "mecanico", currency = "gacha", capsule = 1, interval = 1.0 },
	{ id = "ReyTopo", name = "Rey Topo", zone = 4, rarity = "L", role = "picador", currency = "gacha", capsule = 1, interval = 0.8 },
	{ id = "Semilla", name = "Semilla Primigenia", zone = 1, rarity = "M", role = "mecanico", currency = "gacha", capsule = 1, interval = 0.8 },
	-- Cápsula Subsuelo
	{ id = "Pedrusco", name = "Pedrusco", zone = 5, rarity = "C", role = "picador", currency = "gacha", capsule = 2, interval = 1.2 },
	{ id = "Linternin", name = "Linternín", zone = 6, rarity = "C", role = "buscador", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Copito", name = "Copito", zone = 7, rarity = "C", role = "acarreador", currency = "gacha", capsule = 2, interval = 1.2 },
	{ id = "Brasita", name = "Brasita", zone = 8, rarity = "C", role = "picador", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Estalactin", name = "Estalactín", zone = 5, rarity = "PC", role = "buscador", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Railbot", name = "Railbot", zone = 6, rarity = "PC", role = "acarreador", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Morsabot", name = "Morsabot", zone = 7, rarity = "PC", role = "guardian", currency = "gacha", capsule = 2, interval = 1.2 },
	{ id = "Fuelle", name = "Fuelle", zone = 8, rarity = "PC", role = "mecanico", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Geoda", name = "Geoda Andante", zone = 5, rarity = "R", role = "especialista", currency = "gacha", capsule = 2, interval = 1.0 },
	{ id = "Barrenador", name = "Barrenador", zone = 6, rarity = "R", role = "picador", currency = "gacha", capsule = 2, interval = 0.9 },
	{ id = "Glaciar", name = "Glaciar", zone = 7, rarity = "R", role = "acarreador", currency = "gacha", capsule = 2, interval = 1.0 },
	{ id = "Obsidiana", name = "Obsidiana", zone = 8, rarity = "E", role = "guardian", currency = "gacha", capsule = 2, interval = 1.0 },
	{ id = "Luciernaga", name = "Luciérnaga Prisma", zone = 5, rarity = "E", role = "buscador", currency = "gacha", capsule = 2, interval = 0.8 },
	{ id = "Magmadon", name = "Magmadón", zone = 8, rarity = "L", role = "picador", currency = "gacha", capsule = 2, interval = 0.8 },
	{ id = "Corazon", name = "Corazón de la Tierra", zone = 6, rarity = "M", role = "picador", currency = "gacha", capsule = 2, interval = 0.7 },
	-- Cápsula Alturas
	{ id = "Arenito", name = "Arenito", zone = 9, rarity = "C", role = "picador", currency = "gacha", capsule = 3, interval = 1.2 },
	{ id = "Cometin", name = "Cometín", zone = 10, rarity = "C", role = "buscador", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Tuerquita", name = "Tuerquita", zone = 11, rarity = "C", role = "mecanico", currency = "gacha", capsule = 3, interval = 1.2 },
	{ id = "Chispin", name = "Chispín", zone = 12, rarity = "C", role = "picador", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Anubot", name = "Anubot", zone = 9, rarity = "PC", role = "guardian", currency = "gacha", capsule = 3, interval = 1.1 },
	{ id = "Veleta", name = "Veleta", zone = 10, rarity = "PC", role = "buscador", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Prensa", name = "Prensa", zone = 11, rarity = "PC", role = "acarreador", currency = "gacha", capsule = 3, interval = 1.2 },
	{ id = "Trueno", name = "Truenito", zone = 12, rarity = "PC", role = "picador", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Obelisco", name = "Obelisco", zone = 9, rarity = "R", role = "especialista", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Zepelin", name = "Zepelín", zone = 10, rarity = "R", role = "acarreador", currency = "gacha", capsule = 3, interval = 1.1 },
	{ id = "Iman", name = "Imán Mayor", zone = 11, rarity = "R", role = "mecanico", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Faraon", name = "Faraón de Latón", zone = 9, rarity = "E", role = "buscador", currency = "gacha", capsule = 3, interval = 0.9 },
	{ id = "Ciclon", name = "Ciclón", zone = 12, rarity = "E", role = "picador", currency = "gacha", capsule = 3, interval = 0.8 },
	{ id = "Leviatan", name = "Leviatán del Cielo", zone = 10, rarity = "L", role = "acarreador", currency = "gacha", capsule = 3, interval = 0.9 },
	{ id = "Estrella", name = "Estrella Taladro", zone = 12, rarity = "M", role = "picador", currency = "gacha", capsule = 3, interval = 0.6 },
	-- Robux
	{ id = "MechaDorado",  name = "Robot Dorado",     zone = 1,  rarity = "E", role = "picador",      currency = "robux", interval = 0.7 },
}

Miners.list = list

-- Parte "Robot+G" en "Robot", "G". Sin mutación devuelve el id tal cual y nil.
function Miners.split(id)
	local base, mutation = string.match(id, "^(.-)%+([GA])$")
	if base then
		return base, mutation
	end
	return id, nil
end

function Miners.withMutation(id, mutation)
	local base = Miners.split(id)
	return mutation and (base .. "+" .. mutation) or base
end

-- byId["Robot+A"] crea (una vez) la ficha del robot mutado a partir de la normal.
Miners.byId = setmetatable({}, {
	__index = function(self, id)
		if type(id) ~= "string" then
			return nil
		end
		local base, mutation = Miners.split(id)
		local def = mutation and rawget(self, base)
		if not def then
			return nil
		end
		local variant = table.clone(def)
		variant.id = id
		variant.base = base
		variant.mutation = mutation
		variant.name = def.name .. " " .. Miners.MUTATIONS[mutation].name
		variant.currency = "mutation"
		rawset(self, id, variant)
		return variant
	end,
})
for i, def in list do
	def.order = i
	rawset(Miners.byId, def.id, def)
end

-- Robotillos de cada cápsula por rareza: Miners.capsulePool[cápsula][rareza] = { ids }
Miners.capsulePool = {}
for _, def in list do
	if def.capsule then
		local pool = Miners.capsulePool[def.capsule] or {}
		Miners.capsulePool[def.capsule] = pool
		pool[def.rarity] = pool[def.rarity] or {}
		table.insert(pool[def.rarity], def.id)
	end
end

return Miners

end

MODULES["Shared/Config/Mine"] = function(script, game)
-- Mina privada de cada jugador. Se mejora en el puesto de su parcela.
-- coste(nivel) = price * growth^nivel
return {
	PLOTS = 8,           -- parcelas del mapa: pon el máximo de jugadores por servidor en 8
	BASE_ROCKS = 5,      -- rocas en el nivel 1 (+1 por nivel)
	MAX_ROCKS = 14,      -- sitios que hay en la parcela
	BASE_SLOTS = 3,      -- huecos de robots al empezar
	MAX_EXTRA_SLOTS = 4, -- huecos extra que se pueden comprar con Robux
	BASE_RESPAWN = 6,    -- segundos que tarda en volver una roca
	LEVELS_PER_TIER = 2, -- cada 2 niveles llegan los minerales del campo siguiente
	VALUE_BONUS = 0.10,  -- +10 % de valor por nivel de mina

	-- Los minerales son los de las zonas que ya has abierto. Tienen una cuarta parte de
	-- la vida y una quinta parte del valor (80 % por golpe) de su zona. Así cada robot
	-- mejor se nota: la mina ya no se queda sin rocas que romper.
	ROCK_HP = 0.25,
	ROCK_VALUE = 0.2,
	MAX_ROLE_BONUS = 1.0, -- tope del valor extra de los acarreadores (+100 %)
	BASE_ESCORTS = 3,   -- robots que pueden acompañarte a la vez

	upgrades = {
		Level   = { name = "Nivel de mina",     price = 100, growth = 1.9, maxLevel = 23, order = 1 },
		Slots   = { name = "Huecos de robots",  price = 150, growth = 2.0, maxLevel = 5,  order = 2 },
		Respawn = { name = "Rocas más rápidas", price = 80,  growth = 1.6, maxLevel = 10, order = 3, perLevel = 0.45 },
		Escort  = { name = "Acompañantes",      price = 2000, growth = 6, maxLevel = 3,  order = 4 },
	},
}

end

MODULES["Shared/Config/Quests"] = function(script, game)
-- Misiones: tablones de encargos por niveles, personajes con su cadena, Chispa y cajas.
--
-- Tipos de misión (kind) y qué cuentan:
--   break     rocas que rompes tú (zone = solo en esa zona)       ore    rocas de ese mineral
--   mechanic  acciones de la mecánica de la zona                  shiny  minerales brillantes
--   sell      monedas ganadas vendiendo                           mine   rocas que rompen tus robots en tu mina
--   enemies   enemigos derrotados
--   De estado (se miran, no se cuentan): drill (taladro n), zone (zonas abiertas),
--   robots (robots que tienes), mineLevel (nivel de mina), album (raros del álbum).
-- Premios (reward): coins = n x potencia de la zona del personaje, tuercas, robot = id,
--   crate = id de caja, slot = huecos de robot.
local Fields = require(script.Parent.Fields)

local Quests = {}

------------------------------------------------------------------ CAJAS
Quests.CRATES = {
	Chatarra   = { name = "Caja de Chatarra",   region = 1, color = Color3.fromRGB(200, 120, 70),  odds = { C = 55, R = 35, E = 10 } },
	Engranajes = { name = "Caja de Engranajes", region = 2, color = Color3.fromRGB(150, 160, 190), odds = { C = 35, R = 45, E = 17, L = 3 } },
	Estelar    = { name = "Caja Estelar",       region = 3, color = Color3.fromRGB(120, 90, 255),  odds = { R = 50, E = 38, L = 11, M = 1 } },
}
Quests.REGION_CRATE = { "Chatarra", "Engranajes", "Estelar" }

------------------------------------------------------------------ TABLONES
-- Los 3 encargos de cada zona son siempre los de Fields[zona].missions. Nivel n:
--   meta   = meta base x GOAL_GROWTH^(n-1)
--   premio = potencia de la zona x REWARD_BASE x REWARD_GROWTH^(n-1) monedas + TUERCAS x n
-- Cada CRATE_EVERY niveles de un mismo encargo, una caja de su región.
-- El nivel 1 de los tres abre la zona siguiente.
Quests.BOARD = { GOAL_GROWTH = 1.5, REWARD_BASE = 120, REWARD_GROWTH = 1.3, TUERCAS = 5, CRATE_EVERY = 3 }

------------------------------------------------------------------ CHISPA (sin fin)
-- Desde que abres la zona 3. Cada misión sale al azar de estas, con tu zona más alta.
Quests.CHISPA = {
	unlockZone = 3,
	crateEvery = 4,
	templates = {
		{ kind = "break", goal = 60, text = "Rompe %d rocas en %s" },
		{ kind = "ore", goal = 12, text = "Consigue %d %s" },
		{ kind = "mine", goal = 80, text = "Que tus robots rompan %d rocas en tu mina" },
		{ kind = "shiny", goal = 6, text = "Consigue %d minerales brillantes" },
		{ kind = "sell", goal = 900, text = "Gana %s monedas vendiendo" }, -- goal x potencia de la zona
	},
	reward = { tuercas = 15, tuercasPerZone = 5, coins = 200 },
}

------------------------------------------------------------------ PERSONAJES
local function q(kind, goal, text, reward, extra)
	local quest = { kind = kind, goal = goal, text = text, reward = reward }
	for k, v in extra or {} do
		quest[k] = v
	end
	return quest
end

local NPCS = {}

-- Jefa Bujía: la historia principal, en la plaza. Va guiando el juego de principio a fin.
table.insert(NPCS, {
	id = "Bujia", name = "Jefa Bujía", place = "plaza", color = Color3.fromRGB(255, 140, 40),
	hello = "¡Bienvenida a Drillverse! Aquí cada roca esconde algo. Ayúdame y te doy robots.",
	chain = {
		q("break", 5, "Rompe 5 rocas", { robot = "Minibot", tuercas = 10 }),
		q("sell", 40, "Vende tus minerales en un puesto de VENDER", { coins = 60 }),
		q("drill", 2, "Compra el Taladro de mano", { crate = "Chatarra" }),
		q("zone", 2, "Abre el Bosque de Setas", { slot = 1 }),
		q("robots", 3, "Ten 3 robots", { tuercas = 30 }),
		q("zone", 3, "Abre la Playa de Coral", { crate = "Chatarra" }),
		q("mineLevel", 3, "Sube tu mina al nivel 3", { tuercas = 50 }),
		q("zone", 5, "Abre la Cueva de Cristal", { crate = "Engranajes" }),
		q("zone", 7, "Abre la Gruta Helada", { crate = "Engranajes", tuercas = 80 }),
		q("zone", 9, "Abre el Desierto de Ruinas", { crate = "Estelar" }),
		q("zone", 11, "Abre la Chatarrería de Robots", { crate = "Estelar", tuercas = 150 }),
		q("zone", 12, "Llega a la Cumbre de la Tormenta", { crate = "Estelar", tuercas = 250 }),
	},
})

-- Personaje de cada zona: nombre, color, saludo y los robots que da.
local ZONE_NPCS = {
	{ id = "Azadon",   name = "Abuelo Azadón",   color = Color3.fromRGB(120, 170, 70),  rare = "Topo",        epic = "Espantabot",    hello = "Esta pradera la he picado yo entera, piedra a piedra." },
	{ id = "Trufa",    name = "Doña Trufa",      color = Color3.fromRGB(230, 80, 100),  rare = "Esporatron",  epic = "Micelia",       hello = "Cuidado con las esporas, que donde caen brota piedra." },
	{ id = "Percebe",  name = "Capitán Percebe", color = Color3.fromRGB(50, 170, 220),  rare = "Buzo",        epic = "Pulpotron",     hello = "¡Ah del taladro! La marea trae perlas, y yo las quiero." },
	{ id = "Barreno",  name = "Barreno",         color = Color3.fromRGB(240, 120, 40),  rare = "Excavadora",  epic = "Dinamitero",    hello = "Aquí se pica con cabeza... y con un poco de dinamita.", legendary = "Golem" },
	{ id = "Lumi",     name = "Lumi",            color = Color3.fromRGB(190, 110, 255), rare = "Geodron",     epic = "LaserAmatista", hello = "Los cristales cantan si les das en el punto justo." },
	{ id = "Candil",   name = "Tío Candil",      color = Color3.fromRGB(255, 180, 60),  rare = "Farolillo",   epic = "TopoJefe",      hello = "Esa vagoneta lleva años dando vueltas sola. Ni preguntes." },
	{ id = "Nilo",     name = "Nilo",            color = Color3.fromRGB(80, 170, 250),  rare = "Quitanieves", epic = "Yeti",          hello = "Brrr. Lo bueno de esta cueva está debajo del hielo." },
	{ id = "Fragua",   name = "Fragua",          color = Color3.fromRGB(255, 90, 30),   rare = "Termobot",    epic = "Forjador",      hello = "Con este calor se forjan los mejores robots.", legendary = "Dragon" },
	{ id = "Duna",     name = "Arqueóloga Duna", color = Color3.fromRGB(226, 160, 50),  rare = "Momitron",    epic = "Esfinge",       hello = "Estas ruinas eran una mina. ¡Una mina de faraones!" },
	{ id = "Brisa",    name = "Pilota Brisa",    color = Color3.fromRGB(255, 130, 200), rare = "Colibri",     epic = "Ballena",       hello = "Desde aquí arriba se ve todo Drillverse. ¿A que sí?" },
	{ id = "Chatarron", name = "Chatarrón",      color = Color3.fromRGB(90, 220, 110),  rare = "Recicladora", epic = "MechaChatarra", hello = "Todo lo que ves aquí era un robot. Y lo volverá a ser." },
	{ id = "Voltio",   name = "Voltio",          color = Color3.fromRGB(255, 230, 70),  rare = "Nubetron",    epic = "Titan",         hello = "Cada rayo que cae deja energía para picar.", legendary = "Coloso" },
}
local EXTRA_SLOT = { [3] = true, [6] = true, [9] = true } -- +1 hueco al acabar el camino

for zoneId, info in ZONE_NPCS do
	local field = Fields[zoneId]
	local base = field.missions
	local oreQuest = base[2].ore
	local rare = field.rocks[5].id
	local region = Quests.REGION_CRATE[field.region]
	local npc = {
		id = info.id, name = info.name, place = zoneId, color = info.color, hello = info.hello,
		chain = {
			-- Camino: se hace al llegar.
			q("break", math.ceil(base[1].goal * 1.6), "Rompe %d rocas en " .. field.name, { coins = 400, tuercas = 10 }, { zone = zoneId }),
			q("ore", math.ceil(base[2].goal * 1.5), "Consigue %d " .. oreQuest, { crate = region }, { ore = oreQuest }),
			q("mechanic", math.ceil(base[3].goal * 2), base[3].text .. " (%d)", { robot = info.rare, slot = EXTRA_SLOT[zoneId] and 1 or nil }, { zone = zoneId }),
			-- Maestría: se abre cuando ya tienes dos zonas más.
			q("break", base[1].goal * 8, "Rompe %d rocas en " .. field.name, { crate = region, tuercas = 40 }, { zone = zoneId, mastery = true }),
			q("ore", 3 + math.floor(zoneId / 2), "Consigue %d " .. rare, { robot = info.epic, tuercas = 60 }, { ore = rare, mastery = true }),
		},
	}
	if info.legendary then -- la cadena de la última zona de cada región remata con un legendario
		npc.chain[5].reward.robot2 = info.legendary
	end
	table.insert(NPCS, npc)
end

-- Chispa: misiones sin fin en la plaza (ver Quests.CHISPA).
table.insert(NPCS, {
	id = "Chispa", name = "Chispa", place = "plaza", color = Color3.fromRGB(90, 230, 255), repeatable = true,
	hello = "¿Te aburres? ¡Yo nunca! Toma, siempre tengo algo que hacer.",
})

Quests.MASTERY_GAP = 2 -- las de maestría se abren al tener zona del personaje + 2
Quests.NPCS = NPCS
Quests.byId = {}
for _, npc in NPCS do
	Quests.byId[npc.id] = npc
end

-- Míticos: se dan solos al cumplir esto.
Quests.MYTHICS = {
	{ robot = "Nucleo", text = "Completa el álbum de raros" },
	{ robot = "Viviente", text = "Acaba las cadenas de los 12 personajes de zona" },
}

return Quests

end

MODULES["Shared/Config/Gacha"] = function(script, game)
-- Cápsulas de robotillos (gacha).
-- Cada región tiene su máquina. Una tirada cuesta monedas (o un vale de cápsula) y da
-- un robotillo de esa cápsula: primero se sortea la rareza y luego uno de esa rareza.
--
-- NORMAS DE ROBLOX (objetos aleatorios de pago): los vales se pueden comprar con Robux,
-- así que la máquina SIEMPRE enseña todas las rarezas con su % exacto antes de tirar,
-- y esos % cambian en vivo con tu suerte. A los jugadores de países con restricción
-- (PolicyService.ArePaidRandomItemsRestricted) no se les venden vales ni pociones.
-- No vender nunca monedas por Robux: las tiradas con monedas pasarían a ser de pago.
local Gacha = {}

-- % de cada rareza con suerte x1. Suman 100.
Gacha.ODDS = { C = 50, PC = 30, R = 14, E = 4.9, L = 1, M = 0.1 }
Gacha.ORDER = { "C", "PC", "R", "E", "L", "M" }
-- La suerte multiplica estas rarezas (y las mutaciones); lo que suben se quita de las comunes.
Gacha.LUCKY = { E = true, L = true, M = true }

-- Garantías: épico o mejor cada 50 tiradas sin ninguno; legendario a las 400 sin ninguno.
Gacha.PITY = { E = 50, L = 400 }

-- Precio = precio del taladro de tu zona más alta dentro de la región x PRICE + PRICE_BASE.
Gacha.PRICE = 0.3
Gacha.PRICE_BASE = 30
Gacha.MULTI = { 1, 3, 10 } -- tiradas de golpe (x3 pide el pase "Abrir x3")

Gacha.CAPSULES = {
	{ id = 1, name = "Cápsula Superficie", firstZone = 1, lastZone = 4, color = Color3.fromRGB(110, 200, 90) },
	{ id = 2, name = "Cápsula Subsuelo", firstZone = 5, lastZone = 8, color = Color3.fromRGB(170, 110, 255) },
	{ id = 3, name = "Cápsula Alturas", firstZone = 9, lastZone = 12, color = Color3.fromRGB(90, 190, 255) },
}

-- Suerte: se multiplican entre sí. La máquina enseña el desglose.
Gacha.LUCK = {
	potion = 2,        -- poción de suerte activa
	pass = 1.5,        -- pase "Suerte permanente"
	club = 1.1,        -- suscripción Club del Taladro
	dexStep = 0.01,    -- +1 % por cada 10 entradas del Robodéx
}
Gacha.LUCK_CAP = 8 -- por si se juntan todas

Gacha.XP_PER_ROLL = 4
Gacha.DAILY_HOURS = 20 -- cápsula gratis cada 20 horas
Gacha.PLAYTIME_MINUTES = 30 -- y un vale por cada 30 minutos jugados

-- Robodéx: cada DEX_STEP entradas nuevas hay premio.
Gacha.DEX_STEP = 10
function Gacha.dexReward(milestone)
	if milestone % 4 == 0 then
		return { slot = 1, tuercas = 50 * milestone }
	end
	return { tuercas = 40 * milestone, tickets = milestone % 2 == 0 and 2 or 1 }
end

-- Tabla de % reales con una suerte dada. Siempre suma 100.
function Gacha.odds(luck)
	luck = math.clamp(luck or 1, 1, Gacha.LUCK_CAP)
	local odds, lucky = {}, 0
	for key, base in Gacha.ODDS do
		if Gacha.LUCKY[key] then
			odds[key] = base * luck
			lucky += odds[key]
		end
	end
	if lucky > 90 then -- no dejar nunca a cero las normales
		for key in Gacha.LUCKY do
			odds[key] = odds[key] * 90 / lucky
		end
		lucky = 90
	end
	local normal = 0
	for key, base in Gacha.ODDS do
		if not Gacha.LUCKY[key] then
			normal += base
		end
	end
	for key, base in Gacha.ODDS do
		if not Gacha.LUCKY[key] then
			odds[key] = base * (100 - lucky) / normal
		end
	end
	return odds
end

function Gacha.capsule(id)
	return Gacha.CAPSULES[id]
end

return Gacha

end

MODULES["Shared/Config/Legacy"] = function(script, game)
-- La Estirpe: el relevo del taladro (el "renacer" de Drillverse).
-- Cuando tienes el último taladro puedes pasárselo a tu heredero. No es "reinicia y +10 %":
--   * Tu héroe se queda en el mundo como mentor (estatua en la plaza con su nombre).
--   * Eliges heredero entre 3: cada uno tiene un RASGO que cambia cómo juegas.
--   * El taladro es una reliquia: en cada relevo eliges una PIEZA nueva entre 3. Cada
--     pieza es una habilidad, no un número suelto. Repetir pieza la sube de nivel.
--   * Te llevas UN robot como reliquia (con su nivel). Los robots de Robux nunca se pierden.
--   * El mundo pasa de ERA: las rocas aguantan más, las menas valen más y hay 2
--     MUTADORES que cambian las reglas de esa Era.
--   * La SOMBRA DEL MENTOR: el juego recuerda en qué minuto abrió cada zona tu antepasado.
--     Cada zona que abres antes que él da premio. Corres contra tu propia partida anterior.
--   * LECCIONES DEL MENTOR: tu antepasado te da 7 encargos por generación, con sus frases.
--   * ECOS DE LA ERA: menas que solo salen desde la Era 1; suben de nivel tus piezas.
--   * Los demás jugadores ven tu linaje en un rótulo sobre tu cabeza.
--   * No se pierden: nivel de jugador, Robodéx, vales, tuercas, pases y huecos comprados.
--   * Se reinician: monedas, taladro, mejoras, zonas, encargos, misiones, mina y robots.
-- Las Eras no se acaban.
local Legacy = {}

Legacy.REQUIRED_DRILL = 14 -- taladro que hay que tener para dar el relevo
Legacy.ERA_HARDNESS = 0.2  -- cada Era tus golpes rinden 1 / (1 + 0,2 x Era)
Legacy.ERA_VALUE = 0.15    -- y las menas valen +15 % por Era

-- Ecos de la Era: a partir de la Era 1, 1 de cada 120 rocas suelta un eco. Con ecos se
-- sube de nivel una pieza que ya tienes sin esperar al siguiente relevo.
Legacy.ECHO_CHANCE = 1 / 120
function Legacy.echoCost(level) -- ecos para pasar de `level` a `level + 1`
	return 5 * level
end

-- La sombra del mentor: cada zona que abres antes (en tiempo jugado) que tu antepasado
-- da este premio. Si llegas después no pasa nada.
function Legacy.raceReward(zone)
	return { tuercas = 25 * zone, echoes = 1 }
end

-- Piezas del taladro. value(nivel) es el número que usa el juego y el que sale en el texto.
Legacy.PIECES = {
	{ id = "GolpeDoble", name = "Broca Gemela", text = "%d %% de los golpes pegan doble",
		value = function(level) return 10 + 5 * level end },
	{ id = "Cadena", name = "Eslabón Saltarín", text = "Al romper una roca, el %d %% del golpe salta a la más cercana",
		value = function(level) return 30 + 15 * level end },
	{ id = "Onda", name = "Núcleo Sísmico", text = "Cada 12 golpes, una onda hace el %d %% de tu daño a las rocas de alrededor",
		value = function(level) return 40 + 20 * level end },
	{ id = "Iman", name = "Imán de Menas", text = "Cada roca suelta %d mena(s) más",
		value = function(level) return level end },
	{ id = "Turbo", name = "Motor Turbo", text = "+%d %% de golpes por segundo",
		value = function(level) return 10 * level end },
	{ id = "Brujula", name = "Brújula de la Suerte", text = "+%d %% de suerte en las cápsulas",
		value = function(level) return 10 * level end },
	{ id = "TuercaOro", name = "Tuerca de Oro", text = "+%d %% de tuercas en encargos y misiones",
		value = function(level) return 25 * level end },
	{ id = "Critico", name = "Punta de Diamante", text = "%d %% de golpes críticos (x3)",
		value = function(level) return 4 + 3 * level end },
}

-- Rasgos del heredero (uno a la vez: el del heredero actual).
Legacy.TRAITS = {
	{ id = "Fuerte", name = "Brazo de Hierro", text = "+15 % de potencia", power = 0.15 },
	{ id = "Veloz", name = "Manos Rápidas", text = "+15 % de golpes por segundo", speed = 0.15 },
	{ id = "Suertudo", name = "Nacido con Estrella", text = "+25 % de suerte en cápsulas y el doble de brillantes", luck = 0.25, shiny = 2 },
	{ id = "Capataz", name = "Jefe de Cuadrilla", text = "+3 huecos de robot y +1 robot que te acompaña", slots = 3, escorts = 1 },
	{ id = "Mercader", name = "Ojo de Mercader", text = "+20 % de monedas al vender", coins = 0.2 },
	{ id = "Sabio", name = "Aprendiz Aplicado", text = "+30 % de experiencia", xp = 0.3 },
	{ id = "Mochilero", name = "Espalda de Mula", text = "Mochila el doble de grande", backpack = 2 },
}

-- Mutadores de Era: salen 2 por Era.
Legacy.MUTATORS = {
	{ id = "Gigantes", name = "Menas gigantes", text = "1 de cada 25 rocas paga x12" },
	{ id = "Dorada", name = "Niebla dorada", text = "El doble de minerales brillantes" },
	{ id = "Dura", name = "Roca vieja", text = "Las rocas aguantan un 25 % más y pagan un 50 % más" },
	{ id = "Fiebre", name = "Fiebre de cápsulas", text = "Las cápsulas cuestan un 25 % menos" },
	{ id = "Eco", name = "Eco de los antepasados", text = "+50 % de experiencia" },
	{ id = "Lluvia", name = "Lluvia de meteoritos", text = "Cada 4 minutos, 30 segundos de monedas x2" },
	{ id = "Cosecha", name = "Buena cosecha", text = "+1 mena por roca" },
	{ id = "Ingravidez", name = "Gravedad baja", text = "Saltas el triple de alto y caes despacio" },
}

Legacy.HEIR_NAMES = {
	"Brasa", "Pizarra", "Cuarzo", "Tizón", "Ámbar", "Granito", "Chispa", "Veta", "Cobalto", "Ónice",
	"Jade", "Basalto", "Topacio", "Sílex", "Coral", "Níquel", "Ópalo", "Berilo", "Estaño", "Mica",
}

-- Lecciones del mentor: una cadena por generación (desde la 2), en orden. Las da tu antepasado.
-- kind = aviso que cuenta ("break", "enemies", "boss", "roll", "sell") o "zone" (llegar a esa zona).
-- goal(era) = cuánto hay que hacer. say = lo que dice el mentor al darla (%s = su nombre no hace falta).
Legacy.LESSONS = {
	{ kind = "break", goal = function(era) return 150 + 50 * era end, text = "Rompe %d rocas con el taladro reliquia",
		say = "Ese taladro pesa más de lo que parece. Caliéntalo antes de pedirle nada." },
	{ kind = "zone", goal = function() return 3 end, text = "Llega a la zona %d",
		say = "Yo tardé lo mío en salir de la pradera. Tú no tienes excusa." },
	{ kind = "roll", goal = function(era) return 10 + 2 * era end, text = "Abre %d cápsulas",
		say = "Nadie llega hondo solo. Búscate una buena cuadrilla." },
	{ kind = "enemies", goal = function(era) return 15 + 5 * era end, text = "Derrota %d enemigos",
		say = "Lo de ahí abajo muerde. Que no te pille mirando las menas." },
	{ kind = "zone", goal = function() return 8 end, text = "Llega a la zona %d",
		say = "A partir de aquí el mapa lo dibujé yo. Fíjate en mis marcas." },
	{ kind = "boss", goal = function() return 1 end, text = "Derrota a %d jefe de región",
		say = "A mí ese grandullón me rompió dos brocas. Devuélveselas." },
	{ kind = "zone", goal = function() return 12 end, text = "Llega a la zona %d, la cumbre",
		say = "Arriba dejé de taladrar yo. Tú empieza donde yo paré." },
}
-- Premio de la lección n (1..7). La última da además vales.
function Legacy.lessonReward(n, era)
	return { echoes = n, tuercas = 40 * n * (1 + era), tickets = n == #Legacy.LESSONS and 3 or 0 }
end

-- Descendientes: en cada Era, los personajes de misión son los nietos de los anteriores.
-- Llevan el mismo nombre con número ("Bujía III"), saludan distinto y sus cadenas piden más
-- (los objetivos que se cuentan suben un 25 % por Era) y pagan más tuercas (+50 % por Era).
Legacy.QUEST_GOAL = 0.25
Legacy.QUEST_TUERCAS = 0.5
local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
function Legacy.descendant(name, era)
	if era <= 0 then
		return name
	end
	return name .. " " .. (ROMAN[era + 1] or tostring(era + 1))
end
function Legacy.questGoal(goal, era)
	return math.floor(goal * (1 + Legacy.QUEST_GOAL * era))
end
Legacy.DESCENDANT_HELLO = {
	"Tú eres de la estirpe de %s, ¿no? Mi familia lleva una Era entera contando sus historias.",
	"¡Ese taladro lo conozco! Lo llevaba %s cuando ayudó a los míos. A ver si estás a la altura.",
	"Los míos trabajaron con %s. Ahora me toca a mí pedirte favores.",
}

Legacy.pieceById, Legacy.traitById, Legacy.mutatorById = {}, {}, {}
for _, piece in Legacy.PIECES do
	Legacy.pieceById[piece.id] = piece
end
for _, trait in Legacy.TRAITS do
	Legacy.traitById[trait.id] = trait
end
for _, mutator in Legacy.MUTATORS do
	Legacy.mutatorById[mutator.id] = mutator
end

-- Elige n distintos de una lista con una semilla (así la oferta no cambia al reabrir el menú).
local function pick(list, n, seed)
	local random = Random.new(seed)
	local pool = table.clone(list)
	local out = {}
	for _ = 1, math.min(n, #pool) do
		table.insert(out, table.remove(pool, random:NextInteger(1, #pool)))
	end
	return out
end

-- Lo que se ofrece al dar el relevo desde la generación `generation` (1 = el primer héroe).
function Legacy.offer(userId, generation)
	local seed = userId % 100000 + generation * 7919
	local heirs = {}
	local names = pick(Legacy.HEIR_NAMES, 3, seed + 1)
	for i, trait in pick(Legacy.TRAITS, 3, seed + 2) do
		heirs[i] = { name = names[i], trait = trait.id }
	end
	local pieces = {}
	for i, piece in pick(Legacy.PIECES, 3, seed + 3) do
		pieces[i] = piece.id
	end
	return { heirs = heirs, pieces = pieces, mutators = Legacy.eraMutators(userId, generation) }
end

-- Mutadores de la Era `era` (la Era 0, la primera partida, no tiene).
function Legacy.eraMutators(userId, era)
	if era <= 0 then
		return {}
	end
	local out = {}
	for i, mutator in pick(Legacy.MUTATORS, 2, userId % 100000 + era * 104729) do
		out[i] = mutator.id
	end
	return out
end

-- Suma todo lo que afecta al juego: rasgo del heredero, piezas del taladro y mutadores.
function Legacy.effects(data)
	local legacy = data.legacy
	local e = {
		era = 0, power = 1, speed = 1, coins = 1, luck = 1, shiny = 1, xp = 1, backpack = 1, tuercas = 1,
		slots = 0, escorts = 0, extraOres = 0, capsulePrice = 1, hardness = 1, value = 1,
		double = 0, chain = 0, wave = 0, crit = 0, giants = false, rain = false,
	}
	if not legacy then
		return e
	end
	e.era = legacy.era or 0
	e.hardness = 1 + Legacy.ERA_HARDNESS * e.era
	e.value = 1 + Legacy.ERA_VALUE * e.era
	local trait = legacy.trait and Legacy.traitById[legacy.trait]
	if trait then
		e.power += trait.power or 0
		e.speed += trait.speed or 0
		e.coins += trait.coins or 0
		e.luck += trait.luck or 0
		e.xp += trait.xp or 0
		e.shiny *= trait.shiny or 1
		e.backpack *= trait.backpack or 1
		e.slots += trait.slots or 0
		e.escorts += trait.escorts or 0
	end
	for id, level in legacy.pieces or {} do
		local piece = Legacy.pieceById[id]
		if piece and level > 0 then
			local v = piece.value(level)
			if id == "GolpeDoble" then
				e.double = v / 100
			elseif id == "Cadena" then
				e.chain = v / 100
			elseif id == "Onda" then
				e.wave = v / 100
			elseif id == "Iman" then
				e.extraOres += v
			elseif id == "Turbo" then
				e.speed += v / 100
			elseif id == "Brujula" then
				e.luck += v / 100
			elseif id == "TuercaOro" then
				e.tuercas += v / 100
			elseif id == "Critico" then
				e.crit = v / 100
			end
		end
	end
	for _, id in legacy.mutators or {} do
		if id == "Gigantes" then
			e.giants = true
		elseif id == "Dorada" then
			e.shiny *= 2
		elseif id == "Dura" then
			e.hardness *= 1.25
			e.value *= 1.5
		elseif id == "Fiebre" then
			e.capsulePrice *= 0.75
		elseif id == "Eco" then
			e.xp += 0.5
		elseif id == "Lluvia" then
			e.rain = true
		elseif id == "Cosecha" then
			e.extraOres += 1
		elseif id == "Ingravidez" then
			e.lowGravity = true
		end
	end
	return e
end

function Legacy.canPass(data)
	return data.drill >= Legacy.REQUIRED_DRILL
end

return Legacy

end

MODULES["Shared/Config/Products"] = function(script, game)
-- IDs de Robux. Créalos en el Creator Dashboard (Monetización) y pega aquí los números.
-- Mientras valgan 0, los botones de Robux avisan de que falta configurar el ID.
--
-- NORMAS DE ROBLOX. Los vales de cápsula y las pociones de suerte cuentan como "objetos
-- aleatorios de pago": la máquina enseña siempre los % exactos y a los jugadores con
-- restricción (PolicyService.ArePaidRandomItemsRestricted) no se les ofrecen ni entregan.
-- Hay que marcarlo también en el cuestionario de Madurez de la experiencia.
-- No añadir nunca un producto que dé monedas: las tiradas con monedas pasarían a ser de pago.
local Products = {
	DevProducts = {
		MechaDorado = 0, -- 1 robot Mecha Dorado
		MineLevel = 0,   -- +1 nivel de mina
		MineSlot = 0,    -- +1 hueco extra de robot
		Tickets3 = 0,    -- 3 vales de cápsula (99 R$)
		Tickets10 = 0,   -- 10 vales de cápsula (279 R$)
		Tickets30 = 0,   -- 30 vales de cápsula (749 R$)
		Luck15 = 0,      -- poción de suerte, 15 minutos (79 R$)
		Luck60 = 0,      -- poción de suerte, 1 hora (199 R$)
		Starter = 0,     -- pack de inicio, una sola vez (99 R$): 10 vales + poción 15 min + robot épico fijo
	},
	GamePasses = {
		DoubleCoins = 0, -- x2 monedas para siempre
		Luck = 0,        -- suerte x1,5 para siempre (349 R$)
		TripleOpen = 0,  -- abrir 3 cápsulas de golpe (199 R$)
		AutoOpen = 0,    -- abrir cápsulas sin parar (149 R$)
		Vip = 0,         -- VIP: +2 huecos de robot, +1 vale diario y etiqueta (299 R$)
	},
	-- Suscripción (Creator Dashboard > Monetización > Suscripciones). Id tipo "EXP-123...".
	Subscriptions = {
		Club = "", -- Club del Taladro (4,99 $ al mes): vale diario extra, suerte x1,1 y skin mensual
	},
}

-- Lo que entrega cada producto de cápsulas (lo usa MonetizationService y lo enseña la tienda).
Products.GACHA = {
	Tickets3 = { tickets = 3, price = 99, random = true },
	Tickets10 = { tickets = 10, price = 279, random = true },
	Tickets30 = { tickets = 30, price = 749, random = true },
	Luck15 = { luckMinutes = 15, price = 79, random = true },
	Luck60 = { luckMinutes = 60, price = 199, random = true },
	-- El pack de inicio lleva vales, así que también es aleatorio de pago.
	Starter = { tickets = 10, luckMinutes = 15, robot = "Tractoron", price = 99, random = true, once = true },
}
Products.PASS_PRICES = { DoubleCoins = 0, Luck = 349, TripleOpen = 199, AutoOpen = 149, Vip = 299 }
Products.VIP_SLOTS = 2

return Products

end

MODULES["Shared/Formulas"] = function(script, game)
-- Todas las fórmulas del juego, compartidas por servidor y cliente.
local Shared = script.Parent
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)
local Mine = require(Shared.Config.Mine)
local Quests = require(Shared.Config.Quests)
local Gacha = require(Shared.Config.Gacha)
local Legacy = require(Shared.Config.Legacy)

local Formulas = {}

Formulas.BASE_HITS_PER_SECOND = 3
Formulas.BASE_BACKPACK = 25
Formulas.BASE_SHINY_CHANCE = 0.01
Formulas.SHINY_MULTIPLIER = 5
Formulas.UPGRADE_GROWTH = 1.15
Formulas.ALBUM_BONUS = 0.05 -- +5 % de monedas por cada mineral raro del álbum

-- Potencia del taladro sin ayudas: es la que pide cada puerta.
function Formulas.basePower(data)
	return Drills[data.drill].power * (1 + Upgrades.Power.perLevel * data.upgrades.Power)
end

-- Potencia con la que golpeas: la del taladro más lo que suman tus robots mecánicos.
function Formulas.power(data)
	local legacy = Legacy.effects(data)
	return Formulas.basePower(data) * (1 + Formulas.roleBonus(data, "mecanico", true) / 100) * Formulas.levelBonus(data) * legacy.power / legacy.hardness
end

------------------------------------------------------------------ NIVEL DE JUGADOR
-- Sin tope. Cada nivel da +2 % de potencia y pide 100 x nivel de experiencia.
-- La experiencia sale de las misiones, los encargos y las cápsulas.
Formulas.LEVEL_BONUS = 0.02
Formulas.XP_PER_LEVEL = 100
Formulas.FRIEND_XP = 0.10 -- +10 % de experiencia si hay un amigo tuyo en el servidor

function Formulas.xpNeed(level)
	return Formulas.XP_PER_LEVEL * level
end

function Formulas.levelBonus(data)
	return 1 + Formulas.LEVEL_BONUS * ((data.level or 1) - 1)
end

-- Suma experiencia y devuelve cuántos niveles se han subido.
function Formulas.addXp(data, amount)
	data.xp = (data.xp or 0) + math.max(0, math.floor(amount))
	data.level = data.level or 1
	local gained = 0
	while data.xp >= Formulas.xpNeed(data.level) do
		data.xp -= Formulas.xpNeed(data.level)
		data.level += 1
		gained += 1
	end
	return gained
end

function Formulas.hitsPerSecond(data)
	return (Formulas.BASE_HITS_PER_SECOND + Upgrades.Speed.perLevel * data.upgrades.Speed) * Legacy.effects(data).speed
end

function Formulas.backpackCapacity(data)
	return math.floor((Formulas.BASE_BACKPACK + Upgrades.Backpack.perLevel * data.upgrades.Backpack) * Legacy.effects(data).backpack)
end

function Formulas.shinyChance(data)
	return (Formulas.BASE_SHINY_CHANCE + Upgrades.Luck.perLevel * data.upgrades.Luck + Formulas.roleBonus(data, "buscador", true) / 100) * Legacy.effects(data).shiny
end

function Formulas.coinMultiplier(data)
	local found = 0
	for _ in data.album do
		found += 1
	end
	local legacy = Legacy.effects(data)
	local rain = legacy.rain and (data.legacy.rainUntil or 0) > os.time() and 2 or 1
	return (1 + Formulas.ALBUM_BONUS * found) * (data.doubleCoins and 2 or 1) * legacy.coins * legacy.value * rain
end

function Formulas.upgradeCost(data, kind)
	local up = Upgrades[kind]
	local level = data.upgrades[kind]
	if level >= up.maxLevel then
		return nil
	end
	local base = math.max(Drills[data.drill].price, 20)
	return math.floor(base * up.costPct * Formulas.UPGRADE_GROWTH ^ level)
end

------------------------------------------------------------------ ZONAS Y ENCARGOS
-- Los tres encargos de cada zona se repiten por niveles (Quests.BOARD).
-- data.missions[zona][i] = progreso del nivel actual; data.boardLevels[zona][i] = niveles hechos.
function Formulas.missionProgress(data, fieldId, index)
	local progress = data.missions[tostring(fieldId)]
	return progress and progress[index] or 0
end

function Formulas.boardLevel(data, fieldId, index)
	local levels = data.boardLevels[tostring(fieldId)]
	return levels and levels[index] or 0
end

-- Meta del nivel level (1 = el primero) del encargo index de la zona.
function Formulas.boardGoal(fieldId, index, level)
	local base = Fields[fieldId].missions[index].goal
	return math.max(math.floor(base * Quests.BOARD.GOAL_GROWTH ^ (level - 1) + 0.5), base)
end

-- Premio del nivel level: monedas (antes del multiplicador) y tuercas.
function Formulas.boardReward(fieldId, level)
	local B = Quests.BOARD
	return math.floor(Fields[fieldId].requiredPower * B.REWARD_BASE * B.REWARD_GROWTH ^ (level - 1)), B.TUERCAS * level
end

-- El nivel que toca ahora del encargo (el siguiente sin hacer).
function Formulas.boardCurrent(data, fieldId, index)
	return Formulas.boardLevel(data, fieldId, index) + 1
end

-- La zona siguiente se abre con el nivel 1 de los tres encargos.
function Formulas.missionsDone(data, fieldId)
	for i in Fields[fieldId].missions do
		if Formulas.boardLevel(data, fieldId, i) < 1 then
			return false
		end
	end
	return true
end

-- Una zona se abre con la potencia y con los encargos de la anterior. Una vez
-- abierta, se queda abierta.
function Formulas.fieldUnlocked(data, fieldId)
	local field = Fields[fieldId]
	if not field then
		return false
	end
	return data.zones >= fieldId or (data.zones == fieldId - 1 and Formulas.basePower(data) >= field.requiredPower and Formulas.missionsDone(data, fieldId - 1))
end

------------------------------------------------------------------ CÁPSULAS
function Formulas.dexCount(data)
	local total = 0
	for _ in data.dex or {} do
		total += 1
	end
	return total
end

-- Suerte de las cápsulas y su desglose (para enseñarlo en la máquina). now = os.time().
function Formulas.gachaLuck(data, now)
	local parts = {}
	local luck = 1
	if (data.luckUntil or 0) > now then
		luck *= Gacha.LUCK.potion
		table.insert(parts, { name = "Poción de suerte", mult = Gacha.LUCK.potion, left = data.luckUntil - now })
	end
	local passes = data.passes or {}
	if passes.Luck then
		luck *= Gacha.LUCK.pass
		table.insert(parts, { name = "Pase de suerte", mult = Gacha.LUCK.pass })
	end
	if passes.Club then
		luck *= Gacha.LUCK.club
		table.insert(parts, { name = "Club del Taladro", mult = Gacha.LUCK.club })
	end
	local estirpe = Legacy.effects(data).luck
	if estirpe > 1 then
		luck *= estirpe
		table.insert(parts, { name = "Estirpe", mult = estirpe })
	end
	local steps = math.floor(Formulas.dexCount(data) / Gacha.DEX_STEP)
	if steps > 0 then
		local mult = 1 + Gacha.LUCK.dexStep * steps
		luck *= mult
		table.insert(parts, { name = "Robodéx", mult = mult })
	end
	return math.min(luck, Gacha.LUCK_CAP), parts
end

-- Precio en monedas de una tirada: según tu zona más alta dentro de la región de la cápsula.
function Formulas.capsulePrice(data, capsuleId)
	local capsule = Gacha.CAPSULES[capsuleId]
	local zone = math.clamp(data.zones, capsule.firstZone, capsule.lastZone)
	return math.floor((Drills[zone].price * Gacha.PRICE + Gacha.PRICE_BASE) * Legacy.effects(data).capsulePrice)
end

function Formulas.capsuleUnlocked(data, capsuleId)
	local capsule = Gacha.CAPSULES[capsuleId]
	return capsule ~= nil and data.zones >= capsule.firstZone
end

------------------------------------------------------------------ ROBOTS
function Formulas.minerDef(minerId)
	return Miners.byId[minerId]
end

-- Potencia base de los robots: la de tu zona más alta.
function Formulas.robotBase(data)
	return Fields[math.clamp(data.zones, 1, #Fields)].requiredPower
end

-- Suma lo que dan los robots de una función: escorts = solo los que te acompañan;
-- false = solo los que están en la mina. En puntos (5 = +5 %).
function Formulas.roleBonus(data, role, escorts)
	local total = 0
	for id, count in data.miners do
		local def = Miners.byId[id]
		local bonus = def and def.role == role and Miners.ROLES[role].bonus
		if bonus then
			local following = math.min(data.followers[id] or 0, count)
			total += bonus[def.rarity] * (escorts and following or count - following)
		end
	end
	return total
end

-- Precio en monedas de un robot de tienda: según el taladro de su zona.
function Formulas.minerPrice(def)
	return math.floor(Drills[def.zone].price * Miners.SHOP_PRICE + 40)
end

-- Los comunes salen en la tienda cuando abres su zona.
function Formulas.minerForSale(data, def)
	return def.currency == "coins" and def.zone <= data.zones
end

-- Fichas de todos los robots que tiene el jugador (mina y almacén), mutados incluidos,
-- ordenadas como en Miners.list. Úsalo en vez de recorrer Miners.list.
function Formulas.ownedDefs(data)
	local seen, defs = {}, {}
	for _, list in { data.miners, data.stored or {} } do
		for id, count in list do
			local def = Miners.byId[id]
			if def and count > 0 and not seen[id] then
				seen[id] = true
				table.insert(defs, def)
			end
		end
	end
	table.sort(defs, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.id < b.id
	end)
	return defs
end

function Formulas.minerCount(data)
	local total = 0
	for _, count in data.miners do
		total += count
	end
	return total
end

function Formulas.minerPower(data, minerId)
	local def = Formulas.minerDef(minerId)
	local level = data.minerLevels[minerId] or 0
	local mutation = def.mutation and Miners.MUTATIONS[def.mutation].mult or 1
	return Formulas.robotBase(data) * Miners.RARITY[def.rarity].mult * Miners.ROLES[def.role].power * mutation * (1 + Miners.LEVEL_BONUS * level) / Legacy.effects(data).hardness
end

-- Daño en combate: los guardianes pegan el doble.
function Formulas.minerCombatPower(data, minerId)
	local def = Formulas.minerDef(minerId)
	return Formulas.minerPower(data, minerId) * (def.role == "guardian" and 2 or 1)
end

-- Coste en tuercas del siguiente nivel (todos los robots de ese tipo suben juntos).
-- Sin tope: el nivel n cuesta 20 x n^1,6 (nivel 10: unas 800; nivel 50: unas 10.000).
function Formulas.minerUpgradeCost(data, minerId)
	local level = data.minerLevels[minerId] or 0
	return math.floor(Miners.UPGRADE_BASE * (level + 1) ^ Miners.UPGRADE_POWER)
end

-- Tuercas que da desguazar un robot.
function Formulas.minerScrap(minerId)
	local def = Formulas.minerDef(minerId)
	local mutation = def.mutation and Miners.MUTATIONS[def.mutation].scrap or 1
	return Miners.RARITY[def.rarity].scrap * mutation
end

------------------------------------------------------------------ MINA PRIVADA
function Formulas.mineRocks(data)
	return math.min(Mine.BASE_ROCKS + data.mine.Level, Mine.MAX_ROCKS)
end

function Formulas.mineTier(data)
	return math.min(math.floor(data.mine.Level / Mine.LEVELS_PER_TIER) + 1, data.zones, #Fields)
end

function Formulas.mineSlots(data)
	return Mine.BASE_SLOTS + data.mine.Slots + data.mine.ExtraSlots + (data.questSlots or 0) + Legacy.effects(data).slots
end

-- Robots guardados en el almacén (los que no caben en la mina).
function Formulas.storedCount(data)
	local total = 0
	for _, count in data.stored do
		total += count
	end
	return total
end

-- Cuántos robots pueden acompañar al jugador a la vez.
function Formulas.maxEscorts(data)
	return Mine.BASE_ESCORTS + data.mine.Escort + Legacy.effects(data).escorts
end

function Formulas.escortCount(data)
	local total = 0
	for _, count in data.followers do
		total += count
	end
	return total
end

function Formulas.mineRespawn(data)
	return Mine.BASE_RESPAWN - Mine.upgrades.Respawn.perLevel * data.mine.Respawn
end

function Formulas.mineUpgradeCost(data, kind)
	local up = Mine.upgrades[kind]
	local level = data.mine[kind]
	if level >= up.maxLevel then
		return nil
	end
	return math.floor(up.price * up.growth ^ level)
end

-- Vida y valor de una roca dentro de la mina privada.
-- Los acarreadores que trabajan en la mina suben el valor de todo lo que se pica allí.
function Formulas.mineRock(data, def)
	local carry = math.min(Formulas.roleBonus(data, "acarreador", false) / 100, Mine.MAX_ROLE_BONUS)
	return math.ceil(def.hp * Mine.ROCK_HP), def.value * Mine.ROCK_VALUE * (1 + Mine.VALUE_BONUS * data.mine.Level) * (1 + carry)
end

return Formulas

end

MODULES["Shared/NumberFormat"] = function(script, game)
-- 1234567 -> "1.23M". Con decimals = true, los números pequeños enseñan un decimal (1.1).
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

return function(n: number, decimals: boolean?): string
	if n ~= n then
		return "0"
	end
	if math.abs(n) < 1000 then
		if decimals and math.abs(n) < 100 and n % 1 > 0.04 then
			return (string.format("%.1f", n):gsub("%.0$", ""))
		end
		return tostring(math.floor(n))
	end
	local i = math.min(math.floor(math.log10(math.abs(n)) / 3), #SUFFIXES - 1)
	local scaled = n / 10 ^ (i * 3)
	local text = string.format("%.2f", scaled)
	text = text:gsub("0+$", "")
	text = text:gsub("%.$", "")
	return text .. SUFFIXES[i + 1]
end

end

MODULES["Services/MissionService"] = function(script, game)
-- Misiones de Drillverse:
--   * Tablones de encargos: los 3 encargos de cada zona se repiten por niveles; cada nivel
--     pide más y paga más (Quests.BOARD). El nivel 1 de los tres abre la zona siguiente.
--   * Personajes (Quests.NPCS): cada uno tiene una cadena de misiones. Se habla con ellos
--     (ProximityPrompt de QuestNpcs) para recibir la misión y para cobrar el premio.
--   * Chispa: misiones sin fin, al azar según tu zona más alta.
--   * Cajas de robot, tuercas, almacén de robots y míticos.
--
-- Avisos que tiene que recibir (los llaman otros servicios):
--   progress(player, data, zona, "break" | "ore" | "mechanic", mineral, cantidad)
--   event(player, data, "shiny" | "sell" | "mine" | "enemies" | "boss", { zone, amount })
--     "boss" (lo llama CombatService al caer un jefe): da vales de cápsula, una caja y experiencia.
--   playerLoaded(player, data)  al cargar sus datos (convierte datos viejos y envía el estado)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Miners = require(Shared.Config.Miners)
local Quests = require(Shared.Config.Quests)
local Gacha = require(Shared.Config.Gacha)
local Legacy = require(Shared.Config.Legacy)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)

local MissionService = {}
local GameService -- se enlaza en start para no requerirse en círculo
local remotes = {}
local rng = Random.new()

local function notify(player, text)
	GameService.notify(player, text)
end

------------------------------------------------------------------ EXPERIENCIA
-- Con un amigo en el servidor se gana un 10 % más (Formulas.FRIEND_XP).
local withFriend = {}

local function refreshFriends()
	local players = game:GetService("Players"):GetPlayers()
	for _, player in players do
		local found = false
		for _, other in players do
			if other ~= player then
				local ok, isFriend = pcall(player.IsFriendsWith, player, other.UserId)
				if ok and isFriend then
					found = true
					break
				end
			end
		end
		withFriend[player] = found or nil
	end
end

function MissionService.hasFriend(player)
	return withFriend[player] == true
end

function MissionService.addXp(player, data, amount)
	if withFriend[player] then
		amount *= 1 + Formulas.FRIEND_XP
	end
	amount *= Legacy.effects(data).xp
	local gained = Formulas.addXp(data, amount)
	if gained > 0 then
		notify(player, string.format("¡Nivel %d! Tu taladro pega un %d %% más", data.level, math.floor((Formulas.levelBonus(data) - 1) * 100 + 0.5)))
		if remotes.LevelUp then
			remotes.LevelUp:FireClient(player, data.level)
		end
	end
	return gained
end

------------------------------------------------------------------ ROBODÉX
-- Apunta el robot y da el premio de cada 10 entradas nuevas.
local function addToDex(player, data, robotId)
	if data.dex[robotId] then
		return
	end
	data.dex[robotId] = true
	local milestones = math.floor(Formulas.dexCount(data) / Gacha.DEX_STEP)
	while data.dexClaimed < milestones do
		data.dexClaimed += 1
		local reward = Gacha.dexReward(data.dexClaimed)
		local parts = {}
		if reward.tuercas then
			data.tuercas += reward.tuercas
			table.insert(parts, reward.tuercas .. " tuercas")
		end
		if reward.tickets then
			data.tickets += reward.tickets
			table.insert(parts, reward.tickets .. " vales de cápsula")
		end
		if reward.slot then
			data.questSlots += reward.slot
			table.insert(parts, "+1 hueco de robot")
		end
		notify(player, string.format("Robodéx: %d robots. Premio: %s y +1 %% de suerte", data.dexClaimed * Gacha.DEX_STEP, table.concat(parts, ", ")))
	end
end

------------------------------------------------------------------ ROBOTS Y CAJAS
-- Da un robot: a la mina si cabe, si no al almacén. quiet = sin avisos (tiradas múltiples).
function MissionService.grantRobot(player, data, robotId, from, quiet)
	local def = Miners.byId[robotId]
	if not def then
		warn("[MissionService] Robot desconocido:", robotId)
		return
	end
	addToDex(player, data, robotId)
	local where
	if Formulas.minerCount(data) < Formulas.mineSlots(data) then
		data.miners[robotId] = (data.miners[robotId] or 0) + 1
		where = "ya trabaja en tu mina"
	else
		data.stored[robotId] = (data.stored[robotId] or 0) + 1
		where = "está en tu almacén (no caben más en la mina)"
	end
	if not quiet then
		remotes.RobotGot:FireClient(player, robotId, from)
		notify(player, string.format("¡%s %s! %s", def.name, Miners.RARITY[def.rarity].name:lower(), where))
		GameService.MinersChangedFire(player)
	end
	return where
end

-- Saca un robot de una caja: primero la rareza y luego uno de esa rareza de las zonas
-- abiertas de la región de la caja. Si no hay ninguno de esa rareza, baja una.
function MissionService.rollCrate(data, crateId)
	local crate = Quests.CRATES[crateId]
	local total = 0
	for _, weight in crate.odds do
		total += weight
	end
	local roll, rarity = rng:NextNumber(0, total), nil
	for _, key in { "C", "PC", "R", "E", "L", "M" } do
		local weight = crate.odds[key]
		if weight then
			roll -= weight
			if roll <= 0 then
				rarity = key
				break
			end
		end
	end
	rarity = rarity or "C"
	local order = { "M", "L", "E", "R", "C" }
	local start = table.find(order, rarity)
	for i = start, #order do
		local pool = {}
		for _, def in Miners.list do
			local region = Fields[def.zone].region
			local inRegion = region == crate.region or (def.rarity == "M")
			if def.rarity == order[i] and def.currency ~= "robux" and def.currency ~= "gacha" and inRegion and def.zone <= data.zones then
				table.insert(pool, def.id)
			end
		end
		if #pool > 0 then
			return pool[rng:NextInteger(1, #pool)]
		end
	end
	return "Minibot"
end

function MissionService.openCrate(player, data, crateId)
	local robotId = MissionService.rollCrate(data, crateId)
	remotes.CrateOpened:FireClient(player, crateId, robotId)
	MissionService.grantRobot(player, data, robotId, crateId)
end

-- Premio de una misión. power = potencia de la zona del personaje (para las monedas).
local function giveReward(player, data, reward, power, xp)
	local parts = {}
	if xp then
		MissionService.addXp(player, data, xp)
	end
	if reward.tickets then
		data.tickets += reward.tickets
		table.insert(parts, reward.tickets .. (reward.tickets == 1 and " vale de cápsula" or " vales de cápsula"))
	end
	if reward.coins then
		local coins = GameService.addCoins(player, data, reward.coins * power)
		table.insert(parts, NumberFormat(coins) .. " monedas")
	end
	if reward.tuercas then
		local era = data.legacy and data.legacy.era or 0 -- los descendientes pagan más
		local tuercas = math.floor(reward.tuercas * Legacy.effects(data).tuercas * (1 + Legacy.QUEST_TUERCAS * era))
		data.tuercas += tuercas
		table.insert(parts, tuercas .. " tuercas")
	end
	if reward.slot then
		data.questSlots += reward.slot
		table.insert(parts, "+" .. reward.slot .. " hueco de robot")
	end
	for _, key in { "robot", "robot2" } do
		if reward[key] then
			MissionService.grantRobot(player, data, reward[key], "quest")
		end
	end
	if reward.crate then
		MissionService.openCrate(player, data, reward.crate)
	end
	if #parts > 0 then
		notify(player, "Premio: " .. table.concat(parts, ", "))
	end
end

-- Míticos: se dan solos una vez.
local function checkMythics(player, data)
	local rares = 0
	for _, field in Fields do
		if data.album[field.rocks[5].id] then
			rares += 1
		end
	end
	if rares >= #Fields and not data.mythics.Nucleo then
		data.mythics.Nucleo = true
		MissionService.grantRobot(player, data, "Nucleo", "mythic")
	end
	local chains = 0
	for _, npc in Quests.NPCS do
		if npc.chain and type(npc.place) == "number" and (data.quests[npc.id] and data.quests[npc.id].step or 0) > #npc.chain then
			chains += 1
		end
	end
	if chains >= #Fields and not data.mythics.Viviente then
		data.mythics.Viviente = true
		MissionService.grantRobot(player, data, "Viviente", "mythic")
	end
end

------------------------------------------------------------------ TEXTO DE UNA MISIÓN
function MissionService.questText(quest, goal)
	goal = goal or quest.goal
	if quest.text:find("%%s") then
		return string.format(quest.text, NumberFormat(goal))
	elseif quest.text:find("%%d") then
		return string.format(quest.text, goal)
	end
	return quest.text
end

-- Progreso de una misión: las "de estado" se miran en los datos; el resto, contador.
local function stateValue(data, kind)
	if kind == "drill" then
		return data.drill
	elseif kind == "zone" then
		return data.zones
	elseif kind == "robots" then
		return Formulas.minerCount(data) + Formulas.storedCount(data)
	elseif kind == "mineLevel" then
		return data.mine.Level + 1
	elseif kind == "album" then
		local n = 0
		for _ in data.album do
			n += 1
		end
		return n
	end
	return nil
end

-- Objetivo de una misión de personaje en la Era del jugador: lo que se cuenta sube con la
-- Era; lo que se mira en los datos (llegar a una zona, tener un taladro) no.
local function goalOf(data, quest)
	local era = data.legacy and data.legacy.era or 0
	if era <= 0 or stateValue(data, quest.kind) then
		return quest.goal
	end
	return Legacy.questGoal(quest.goal, era)
end
MissionService.goalOf = goalOf

local function questProgress(data, quest, counter)
	return math.min(stateValue(data, quest.kind) or counter or 0, goalOf(data, quest))
end

-- ¿Cuenta este aviso para esta misión?
local function matches(quest, kind, info)
	if quest.kind ~= kind then
		return false
	end
	if quest.zone and quest.zone ~= info.zone then
		return false
	end
	if quest.ore and quest.ore ~= info.ore then
		return false
	end
	return true
end

------------------------------------------------------------------ PERSONAJES
local function npcPower(npc, data)
	local zone = type(npc.place) == "number" and npc.place or math.max(data.zones, 1)
	return Fields[zone].requiredPower
end

-- Estado de la misión actual de un personaje:
--   "new" (aún no has hablado), "active", "ready" (cobrar), "locked" (maestría), "done".
function MissionService.npcStatus(data, npc)
	local entry = data.quests[npc.id]
	if npc.repeatable then
		if data.zones < Quests.CHISPA.unlockZone then
			return "locked"
		end
		local current = data.chispa.kind and data.chispa
		if not current then
			return "new"
		end
		return (current.progress or 0) >= current.goal and "ready" or "active"
	end
	if not entry then
		return "new"
	end
	local quest = npc.chain[entry.step]
	if not quest then
		return "done"
	end
	if quest.mastery and data.zones < npc.place + Quests.MASTERY_GAP then
		return "locked"
	end
	return questProgress(data, quest, entry.progress) >= goalOf(data, quest) and "ready" or "active"
end

-- Nueva misión de Chispa al azar, con tu zona más alta.
local function newChispa(data)
	local templates = Quests.CHISPA.templates
	local template = templates[rng:NextInteger(1, #templates)]
	local zone = math.max(data.zones - rng:NextInteger(0, 1), 1)
	local field = Fields[zone]
	local scale = 1 + data.zones * 0.08
	local quest = { kind = template.kind, zone = nil, progress = 0 }
	if template.kind == "break" then
		quest.zone, quest.goal = zone, math.floor(template.goal * scale)
		quest.text = string.format(template.text, quest.goal, field.name)
	elseif template.kind == "ore" then
		local rock = field.rocks[rng:NextInteger(1, 4)]
		quest.ore, quest.goal = rock.id, math.floor(template.goal * scale)
		quest.text = string.format(template.text, quest.goal, rock.id)
	elseif template.kind == "sell" then
		quest.goal = math.floor(template.goal * field.requiredPower * scale)
		quest.text = string.format(template.text, NumberFormat(quest.goal))
	else
		quest.goal = math.floor(template.goal * scale)
		quest.text = string.format(template.text, quest.goal)
	end
	local done = data.chispa.done or 0
	quest.done = done
	data.chispa = quest
end

local function chispaReward(data)
	local R = Quests.CHISPA.reward
	local reward = { tuercas = R.tuercas + R.tuercasPerZone * data.zones, coins = R.coins }
	if ((data.chispa.done or 0) + 1) % Quests.CHISPA.crateEvery == 0 then
		reward.crate = Quests.REGION_CRATE[Fields[data.zones].region]
	end
	return reward
end

-- Hablar con un personaje: saludo, cobrar y recibir la siguiente misión.
-- Devuelve lo que enseña el diálogo del cliente.
function MissionService.talk(player, npcId)
	local data = DataService.get(player)
	local npc = Quests.byId[npcId]
	if not data or not npc then
		return
	end
	local status = MissionService.npcStatus(data, npc)
	local lines = {}
	if npc.repeatable then
		if status == "locked" then
			table.insert(lines, "Vuelve cuando hayas abierto " .. Fields[Quests.CHISPA.unlockZone].name .. ".")
		else
			if status == "ready" then
				giveReward(player, data, chispaReward(data), Fields[data.zones].requiredPower, 40 + 10 * data.zones)
				data.chispa.done = (data.chispa.done or 0) + 1
				data.chispa.kind = nil
				table.insert(lines, "¡Genial! Aquí tienes. ¿Otra?")
			elseif status == "new" then
				table.insert(lines, npc.hello)
			end
			if not data.chispa.kind then
				newChispa(data)
			end
			table.insert(lines, "Misión: " .. data.chispa.text)
		end
	else
		local entry = data.quests[npc.id]
		if status == "new" then
			data.quests[npc.id] = { step = 1, progress = 0 }
			entry = data.quests[npc.id]
			local era = data.legacy and data.legacy.era or 0
			local mentor = data.legacy and data.legacy.lineage[#data.legacy.lineage]
			if era > 0 and mentor then -- en otra Era te recibe un descendiente
				local hello = Legacy.DESCENDANT_HELLO[(#npc.id + era) % #Legacy.DESCENDANT_HELLO + 1]
				table.insert(lines, "Soy " .. Legacy.descendant(npc.name, era) .. ". " .. string.format(hello, mentor.name))
			else
				table.insert(lines, npc.hello)
			end
		elseif status == "ready" then
			local quest = npc.chain[entry.step]
			local zone = type(npc.place) == "number" and npc.place or data.zones
			giveReward(player, data, quest.reward, npcPower(npc, data), 60 + 20 * zone)
			entry.step += 1
			entry.progress = 0
			table.insert(lines, "¡Lo has conseguido! Toma tu premio.")
			checkMythics(player, data)
		end
		status = MissionService.npcStatus(data, npc)
		local quest = npc.chain[entry.step]
		if status == "done" then
			table.insert(lines, "Ya has hecho todo lo que te podía pedir. ¡Gracias!")
		elseif status == "locked" then
			table.insert(lines, "Tengo algo difícil para ti. Vuelve cuando hayas abierto " .. Fields[npc.place + Quests.MASTERY_GAP].name .. ".")
		else
			table.insert(lines, string.format("Misión %d de %d: %s", entry.step, #npc.chain, MissionService.questText(quest, goalOf(data, quest))))
		end
	end
	MissionService.tryUnlock(player, data)
	GameService.sync(player)
	MissionService.sync(player)
	remotes.QuestDialog:FireClient(player, npc.id, lines)
end

------------------------------------------------------------------ TABLONES
local function advanceBoard(player, data, fieldId, index, amount)
	local key = tostring(fieldId)
	data.missions[key] = data.missions[key] or { 0, 0, 0 }
	data.boardLevels[key] = data.boardLevels[key] or { 0, 0, 0 }
	local progress = data.missions[key][index] + amount
	while true do
		local level = data.boardLevels[key][index] + 1
		local goal = Formulas.boardGoal(fieldId, index, level)
		if progress < goal then
			break
		end
		progress -= goal
		data.boardLevels[key][index] = level
		local coins, tuercas = Formulas.boardReward(fieldId, level)
		coins = GameService.addCoins(player, data, coins)
		tuercas = math.floor(tuercas * Legacy.effects(data).tuercas)
		data.tuercas += tuercas
		MissionService.addXp(player, data, 30 + 10 * fieldId)
		notify(player, string.format("¡Encargo nivel %d! +%s monedas y %d tuercas", level, NumberFormat(coins), tuercas))
		if level % Quests.BOARD.CRATE_EVERY == 0 then
			MissionService.openCrate(player, data, Quests.REGION_CRATE[Fields[fieldId].region])
		end
	end
	data.missions[key][index] = progress
end

-- Los especialistas que te acompañan cuentan doble en la mecánica de su zona.
local function specialistBoost(data, fieldId)
	for id, count in data.followers do
		local def = Miners.byId[id]
		if count > 0 and def and def.role == "especialista" and def.zone == fieldId then
			return 2
		end
	end
	return 1
end

------------------------------------------------------------------ AVISOS
local function feed(player, data, kind, info)
	local amount = info.amount or 1
	if MissionService.onFeed then -- lo usa LegacyService (lecciones del mentor)
		MissionService.onFeed(player, data, kind, amount)
	end
	local changed = false
	-- Personajes
	for _, npc in Quests.NPCS do
		local entry = data.quests[npc.id]
		local quest = entry and npc.chain and npc.chain[entry.step]
		if quest and not stateValue(data, quest.kind) and MissionService.npcStatus(data, npc) == "active" and matches(quest, kind, info) then
			local goal = goalOf(data, quest)
			entry.progress = math.min((entry.progress or 0) + amount, goal)
			changed = true
			if entry.progress >= goal then
				notify(player, Legacy.descendant(npc.name, data.legacy and data.legacy.era or 0) .. ": ¡misión cumplida! Ven a por tu premio")
			end
		end
	end
	-- Chispa
	local chispa = data.chispa
	if chispa.kind and (chispa.progress or 0) < chispa.goal and matches(chispa, kind, info) then
		chispa.progress = math.min(chispa.progress + amount, chispa.goal)
		changed = true
		if chispa.progress >= chispa.goal then
			notify(player, "Chispa: ¡misión cumplida! Ven a por tu premio")
		end
	end
	return changed
end

-- kind: "break" (romper rocas), "ore" (conseguir un mineral) o "mechanic".
function MissionService.progress(player, data, fieldId, kind, ore, amount)
	local field = Fields[fieldId]
	if not field or fieldId > data.zones then
		return
	end
	amount = amount or 1
	if kind == "mechanic" then
		amount *= specialistBoost(data, fieldId)
	end
	for i, mission in field.missions do
		if mission.kind == kind and (kind ~= "ore" or mission.ore == ore) then
			advanceBoard(player, data, fieldId, i, amount)
		end
	end
	feed(player, data, kind, { zone = fieldId, ore = ore, amount = amount })
	MissionService.tryUnlock(player, data)
	MissionService.sync(player)
end

-- Avisos que no son de los tablones: shiny, sell, mine, enemies.
function MissionService.event(player, data, kind, info)
	info = info or {}
	if kind == "boss" then
		-- Jefe de región derrotado: 2 vales, la caja de su región y experiencia.
		local zone = math.clamp(tonumber(info.zone) or data.zones, 1, #Fields)
		data.tickets += 2
		MissionService.addXp(player, data, 100 + 30 * zone)
		notify(player, "¡Jefe derrotado! +2 vales de cápsula")
		MissionService.openCrate(player, data, Quests.REGION_CRATE[Fields[zone].region])
		feed(player, data, kind, info)
		GameService.sync(player)
		MissionService.sync(player)
		return
	end
	if feed(player, data, kind, info) then
		MissionService.sync(player)
	end
end

-- Abre la zona siguiente si ya se cumple todo.
function MissionService.tryUnlock(player, data)
	local nextId = data.zones + 1
	if Fields[nextId] and Formulas.fieldUnlocked(data, nextId) then
		data.zones = nextId
		notify(player, "¡Zona abierta: " .. Fields[nextId].name .. "!")
		if MissionService.onZoneOpened then -- lo usa LegacyService (la sombra del mentor)
			MissionService.onZoneOpened(player, data, nextId)
		end
		MissionService.sync(player)
	end
end

------------------------------------------------------------------ ROBOTS: TUERCAS Y ALMACÉN
local actions = {}

function actions.Upgrade(player, data, id)
	local def = Miners.byId[id]
	if not def or ((data.miners[id] or 0) + (data.stored[id] or 0)) == 0 then
		return false, "Primero consigue ese robot"
	end
	local cost = Formulas.minerUpgradeCost(data, id)
	if not cost then
		return false, "Nivel máximo"
	end
	if data.tuercas < cost then
		return false, "Te faltan tuercas"
	end
	data.tuercas -= cost
	data.minerLevels[id] = (data.minerLevels[id] or 0) + 1
	GameService.MinersChangedFire(player)
	return true, def.name .. " sube a nivel " .. data.minerLevels[id]
end

-- De la mina al almacén.
function actions.Store(player, data, id)
	if (data.miners[id] or 0) == 0 then
		return false
	end
	data.miners[id] -= 1
	data.followers[id] = math.min(data.followers[id] or 0, data.miners[id])
	data.stored[id] = (data.stored[id] or 0) + 1
	GameService.MinersChangedFire(player)
	return true
end

-- Del almacén a la mina.
function actions.Deploy(player, data, id)
	if (data.stored[id] or 0) == 0 then
		return false
	end
	if Formulas.minerCount(data) >= Formulas.mineSlots(data) then
		return false, "No caben más robots: guarda uno o amplía los huecos"
	end
	data.stored[id] -= 1
	data.miners[id] = (data.miners[id] or 0) + 1
	GameService.MinersChangedFire(player)
	return true
end

-- Desguazar un robot del almacén: da tuercas según su rareza.
function actions.Scrap(player, data, id)
	local def = Miners.byId[id]
	if not def or (data.stored[id] or 0) == 0 then
		return false
	end
	data.stored[id] -= 1
	local tuercas = Formulas.minerScrap(id)
	data.tuercas += tuercas
	return true, string.format("%s desguazado: +%d tuercas", def.name, tuercas)
end

local function onRobotRequest(player, action, id)
	local data = DataService.get(player)
	local handler = actions[action]
	if not data or not handler or type(id) ~= "string" then
		return false
	end
	local ok, message = handler(player, data, id)
	if ok then
		GameService.sync(player)
		MissionService.sync(player)
	end
	return ok, message
end

------------------------------------------------------------------ ESTADO PARA EL CLIENTE
function MissionService.snapshot(data)
	local npcs = {}
	for _, npc in Quests.NPCS do
		local status = MissionService.npcStatus(data, npc)
		local info = { status = status }
		if npc.repeatable then
			if data.chispa.kind then
				info.text, info.progress, info.goal = data.chispa.text, data.chispa.progress or 0, data.chispa.goal
				info.done = data.chispa.done or 0
			end
		else
			local entry = data.quests[npc.id]
			local quest = entry and npc.chain[entry.step]
			info.step, info.total = entry and entry.step or 0, #npc.chain
			if quest then
				info.text = MissionService.questText(quest, goalOf(data, quest))
				info.progress, info.goal = questProgress(data, quest, entry.progress), goalOf(data, quest)
				info.reward = quest.reward
			end
		end
		npcs[npc.id] = info
	end
	local robots = {}
	for _, def in Formulas.ownedDefs(data) do
		local active, stored = data.miners[def.id] or 0, data.stored[def.id] or 0
		if active + stored > 0 then
			robots[def.id] = {
				active = active, stored = stored, followers = data.followers[def.id] or 0,
				level = data.minerLevels[def.id] or 0,
				power = Formulas.minerPower(data, def.id),
				upgradeCost = Formulas.minerUpgradeCost(data, def.id) or false,
			}
		end
	end
	return {
		tuercas = data.tuercas,
		tickets = data.tickets,
		level = data.level,
		xp = data.xp,
		xpNeed = Formulas.xpNeed(data.level),
		friendBonus = false,
		dex = data.dex,
		boardLevels = data.boardLevels,
		missions = data.missions,
		zones = data.zones,
		npcs = npcs,
		robots = robots,
		slots = Formulas.mineSlots(data),
		used = Formulas.minerCount(data),
	}
end

function MissionService.sync(player)
	local data = DataService.get(player)
	if data and remotes.QuestState then
		local snap = MissionService.snapshot(data)
		snap.era = data.legacy and data.legacy.era or 0
		snap.friendBonus = withFriend[player] == true
		remotes.QuestState:FireClient(player, snap)
	end
end

------------------------------------------------------------------ DATOS VIEJOS
-- Los encargos que ya tenías hechos cuentan como nivel 1.
function MissionService.migrate(data)
	for key, list in data.missions do
		local fieldId = tonumber(key)
		local field = fieldId and Fields[fieldId]
		if field and not data.boardLevels[key] then
			data.boardLevels[key] = { 0, 0, 0 }
			for i, mission in field.missions do
				if (list[i] or 0) >= mission.goal then
					data.boardLevels[key][i] = 1
					list[i] = 0
				end
			end
		end
	end
	-- Las zonas ya abiertas tienen hecho el nivel 1 aunque no quede apuntado.
	for fieldId = 1, data.zones - 1 do
		local key = tostring(fieldId)
		data.boardLevels[key] = data.boardLevels[key] or { 0, 0, 0 }
		data.missions[key] = data.missions[key] or { 0, 0, 0 }
		for i = 1, 3 do
			data.boardLevels[key][i] = math.max(data.boardLevels[key][i], 1)
		end
	end
	-- Robodéx de quien ya tenía robots: se apuntan sin dar premios dos veces.
	for _, list in { data.miners, data.stored } do
		for id, count in list do
			if count > 0 and Miners.byId[id] then
				data.dex[id] = true
			end
		end
	end
	data.dexClaimed = math.max(data.dexClaimed, 0)
	-- Robots que ya no existen: se quitan.
	for _, list in { data.miners, data.stored, data.followers } do
		for id in list do
			if not Miners.byId[id] then
				list[id] = nil
			end
		end
	end
end

function MissionService.playerLoaded(player, data)
	MissionService.migrate(data)
	checkMythics(player, data)
	MissionService.sync(player)
end

------------------------------------------------------------------ ARRANQUE
function MissionService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local Players = game:GetService("Players")
	Players.PlayerAdded:Connect(function()
		task.delay(3, refreshFriends)
	end)
	Players.PlayerRemoving:Connect(function(player)
		withFriend[player] = nil
		task.delay(1, refreshFriends)
	end)
	task.delay(3, refreshFriends)
	for _, name in { "QuestState", "QuestDialog", "CrateOpened", "RobotGot", "LevelUp" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local robots = Instance.new("RemoteFunction")
	robots.Name = "Robots"
	robots.OnServerInvoke = onRobotRequest
	robots.Parent = folder
	remotes.Robots = robots
end

-- Para los personajes del mapa (QuestNpcs).
function MissionService.bindNpc(prompt, npcId)
	prompt.Triggered:Connect(function(player)
		MissionService.talk(player, npcId)
	end)
end

return MissionService

end

MODULES["Services/GachaService"] = function(script, game)
-- Máquinas de cápsulas (gacha de robotillos). Reglas en Config/Gacha.
--   * Tirar con monedas o con vales; x1, x3 (pase) o x10.
--   * Suerte: sube épicos, legendarios, míticos y mutaciones. Se enseña en números.
--   * Garantías: épico cada 50 sin épico, legendario a las 400 sin legendario.
--   * Mutaciones: Dorado 1/50 (x2) y Arcoíris 1/500 (x5).
--   * Legendarios, míticos y arcoíris se anuncian a todo el servidor.
--   * Gratis: cápsula diaria y un vale cada 30 minutos jugados.
--   * Países con restricción de objetos aleatorios de pago: `restricted` = true y el
--     cliente esconde las compras de vales y pociones (MonetizationService tampoco las entrega).
--
-- Remotes: RemoteFunction "Gacha" (acciones Info, Roll, Daily), RemoteEvent "GachaResult"
-- (lista de robots que han salido) y "GachaAnnounce" (nombre, robot) para todo el servidor.
--
-- GachaService.roll(data, capsuleId, luck, rng) es la tirada pura: la usan las pruebas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gacha = require(Shared.Config.Gacha)
local Miners = require(Shared.Config.Miners)
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)

local GachaService = {}
local GameService
local remotes = {}
local rng = Random.new()
local restricted = {} -- [player] = true si no puede comprar objetos aleatorios
local busy = {}

------------------------------------------------------------------ TIRADA
local function pickRarity(odds, random)
	local roll = random:NextNumber(0, 100)
	for _, key in Gacha.ORDER do
		roll -= odds[key]
		if roll <= 0 then
			return key
		end
	end
	return "C"
end

-- Una tirada: devuelve el id del robot (con mutación si toca) y su rareza.
-- Actualiza los contadores de garantía de data.gacha.
function GachaService.roll(data, capsuleId, luck, random)
	random = random or rng
	local state = data.gacha
	local rarity = pickRarity(Gacha.odds(luck), random)
	local order = Miners.RARITY[rarity].order
	state.sinceE += 1
	state.sinceL += 1
	state.rolls += 1
	if state.sinceL >= Gacha.PITY.L and order < Miners.RARITY.L.order then
		rarity = "L"
	elseif state.sinceE >= Gacha.PITY.E and order < Miners.RARITY.E.order then
		rarity = "E"
	end
	order = Miners.RARITY[rarity].order
	if order >= Miners.RARITY.E.order then
		state.sinceE = 0
	end
	if order >= Miners.RARITY.L.order then
		state.sinceL = 0
	end
	local pool = Miners.capsulePool[capsuleId][rarity]
	local id = pool[random:NextInteger(1, #pool)]
	-- Mutación: primero la más rara.
	local chance = random:NextNumber()
	if chance < Miners.MUTATIONS.A.chance * luck then
		id = Miners.withMutation(id, "A")
	elseif chance < (Miners.MUTATIONS.A.chance + Miners.MUTATIONS.G.chance) * luck then
		id = Miners.withMutation(id, "G")
	end
	return id, rarity
end

local function announce(player, robotId)
	local def = Miners.byId[robotId]
	if def.mutation == "A" or Miners.RARITY[def.rarity].order >= Miners.RARITY.L.order then
		remotes.GachaAnnounce:FireAllClients(player.DisplayName, robotId)
	end
end

------------------------------------------------------------------ ESTADO PARA LA MÁQUINA
local function info(player, data)
	local now = os.time()
	local luck, parts = Formulas.gachaLuck(data, now)
	local prices, unlocked = {}, {}
	for _, capsule in Gacha.CAPSULES do
		prices[capsule.id] = Formulas.capsulePrice(data, capsule.id)
		unlocked[capsule.id] = Formulas.capsuleUnlocked(data, capsule.id)
	end
	return {
		odds = Gacha.odds(luck), -- % exactos con tu suerte de ahora mismo
		baseOdds = Gacha.ODDS,
		luck = luck,
		luckParts = parts,
		mutations = {
			G = math.min(Miners.MUTATIONS.G.chance * luck, 1) * 100,
			A = math.min(Miners.MUTATIONS.A.chance * luck, 1) * 100,
		},
		pity = { E = Gacha.PITY.E - data.gacha.sinceE, L = Gacha.PITY.L - data.gacha.sinceL },
		prices = prices,
		unlocked = unlocked,
		tickets = data.tickets,
		coins = data.coins,
		dailyIn = math.max(0, data.daily + Gacha.DAILY_HOURS * 3600 - now),
		passes = data.passes,
		restricted = restricted[player] == true,
		dex = Formulas.dexCount(data),
		dexOwned = data.dex,
	}
end

------------------------------------------------------------------ ACCIONES
local actions = {}

function actions.Info(player, data)
	return true, info(player, data)
end

-- arg = { capsule = id, count = 1 | 3 | 10, tickets = true para pagar con vales }
function actions.Roll(player, data, arg)
	if type(arg) ~= "table" then
		return false, "Tirada no válida"
	end
	local capsuleId, count = arg.capsule, arg.count
	if not Gacha.CAPSULES[capsuleId] or not table.find(Gacha.MULTI, count) then
		return false, "Tirada no válida"
	end
	if not Formulas.capsuleUnlocked(data, capsuleId) then
		return false, "Aún no has llegado a esta región"
	end
	if count == 3 and not data.passes.TripleOpen then
		return false, "Necesitas el pase Abrir x3"
	end
	if arg.tickets then
		if data.tickets < count then
			return false, "No tienes vales suficientes"
		end
		data.tickets -= count
	else
		local price = Formulas.capsulePrice(data, capsuleId) * count
		if data.coins < price then
			return false, "No tienes monedas suficientes"
		end
		data.coins -= price
	end
	local luck = Formulas.gachaLuck(data, os.time())
	local results = {}
	for _ = 1, count do
		local robotId, rarity = GachaService.roll(data, capsuleId, luck)
		local isNew = not data.dex[robotId]
		MissionService.grantRobot(player, data, robotId, "gacha", true)
		table.insert(results, { id = robotId, rarity = rarity, new = isNew })
		announce(player, robotId)
	end
	MissionService.addXp(player, data, Gacha.XP_PER_ROLL * count)
	MissionService.event(player, data, "roll", { amount = count })
	remotes.GachaResult:FireClient(player, capsuleId, results)
	GameService.MinersChangedFire(player)
	return true, info(player, data)
end

function actions.Daily(player, data)
	local now = os.time()
	if now < data.daily + Gacha.DAILY_HOURS * 3600 then
		return false, "Tu cápsula diaria aún no está lista"
	end
	data.daily = now
	data.tickets += 1
	GameService.notify(player, "¡Vale de cápsula diario conseguido!")
	return true, info(player, data)
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = actions[action]
	if not data or not handler or busy[player] then
		return false
	end
	busy[player] = true
	local ok, success, result = pcall(handler, player, data, arg)
	busy[player] = nil
	if not ok then
		warn("[GachaService]", success)
		return false
	end
	if success and action ~= "Info" then
		GameService.sync(player)
		MissionService.sync(player)
	end
	return success, result
end

------------------------------------------------------------------ COMPRAS (las entrega MonetizationService)
function GachaService.isRestricted(player)
	return restricted[player] == true
end

function GachaService.addTickets(player, data, amount)
	data.tickets += amount
	GameService.notify(player, string.format("+%d vales de cápsula", amount))
end

function GachaService.addLuck(player, data, minutes)
	local now = os.time()
	data.luckUntil = math.max(data.luckUntil, now) + minutes * 60
	GameService.notify(player, string.format("Poción de suerte: x%d en épicos, legendarios y míticos durante %d min", Gacha.LUCK.potion, math.ceil((data.luckUntil - now) / 60)))
end

------------------------------------------------------------------ ARRANQUE
local function checkPolicy(player)
	local ok, policy = pcall(function()
		return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(player)
	end)
	-- Si no se puede saber, se trata como restringido: es lo seguro.
	restricted[player] = not ok or policy.ArePaidRandomItemsRestricted == true or nil
end

function GachaService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in { "GachaResult", "GachaAnnounce" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Gacha"
	fn.OnServerInvoke = onRequest
	fn.Parent = folder

	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkPolicy, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPolicy, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		restricted[player] = nil
		busy[player] = nil
	end)

	-- Un vale por cada 30 minutos jugados.
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					data.playSeconds += 60
					if data.playSeconds >= Gacha.PLAYTIME_MINUTES * 60 then
						data.playSeconds -= Gacha.PLAYTIME_MINUTES * 60
						data.tickets += 1
						GameService.notify(player, "¡Vale de cápsula por jugar! Úsalo en cualquier máquina")
						MissionService.sync(player)
					end
				end
			end
		end
	end)
end

return GachaService

end

MODULES["Services/LegacyService"] = function(script, game)
-- La Estirpe: dar el relevo del taladro al heredero (reglas en Config/Legacy).
--   RemoteFunction "Legacy": Info -> lo que se ofrece y tu linaje; Pass { heir, piece, relic };
--     Forge(pieza) -> gasta ecos de la Era en subir una pieza.
--   LegacyService.zoneOpened: la sombra del mentor (premio por abrir una zona antes que tu antepasado).
--   RemoteEvent "LegacyPassed" -> el cliente pone la escena del relevo (LegacyScene).
--   RemoteEvent "LegacyReady" <- el cliente avisa cuando la pantalla está en negro: toca reaparecer.
--   LegacyService.mentor(parent, cf, player) coloca la estatua del último antepasado
--   (la llama quien construya la plaza o la parcela; opcional).
-- También lleva la "lluvia de meteoritos" (mutador de Era): 30 s de monedas x2 cada 4 min.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Legacy = require(Shared.Config.Legacy)
local Miners = require(Shared.Config.Miners)
local Products = require(Shared.Config.Products)
local Figures = require(Shared.Figures)
local CollectionService = game:GetService("CollectionService")
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)

local LegacyService = {}
local GameService
local remotes = {}

local pending = {} -- jugadores cuya escena del relevo está en marcha

local function respawn(player)
	if pending[player] then
		pending[player] = nil
		if player.Parent then
			player:LoadCharacter()
		end
	end
end

local function heroName(player, data)
	return data.legacy.name ~= "" and data.legacy.name or player.DisplayName
end

local function info(player, data)
	local legacy = data.legacy
	local offer = Legacy.offer(player.UserId, legacy.gen)
	local relics = {}
	for _, def in Formulas.ownedDefs(data) do
		if def.currency ~= "robux" then
			table.insert(relics, { id = def.id, level = data.minerLevels[def.id] or 0 })
		end
	end
	return {
		can = Legacy.canPass(data),
		requiredDrill = Legacy.REQUIRED_DRILL,
		drill = data.drill,
		gen = legacy.gen,
		era = legacy.era,
		name = heroName(player, data),
		trait = legacy.trait,
		pieces = legacy.pieces,
		mutators = legacy.mutators,
		lineage = legacy.lineage,
		echoes = legacy.echoes or 0,
		marks = legacy.marks or {},
		seconds = legacy.seconds or 0,
		wins = legacy.wins or 0,
		lesson = LegacyService.lessonInfo(data),
		offer = offer,
		relics = relics,
	}
end

-- Deja la partida como nueva, conservando lo que la Estirpe no toca.
-- relic = id del robot que se lleva el heredero (o nil).
function LegacyService.reset(data, relic)
	local relicLevel = relic and data.minerLevels[relic] or 0
	local kept, keptLevels = {}, {}
	for id, count in data.miners do -- los robots de Robux no se pierden nunca
		local def = Miners.byId[id]
		if def and def.currency == "robux" then
			kept[id] = count
			keptLevels[id] = data.minerLevels[id]
		end
	end
	for id, count in data.stored do
		local def = Miners.byId[id]
		if def and def.currency == "robux" then
			kept[id] = (kept[id] or 0) + count
			keptLevels[id] = data.minerLevels[id]
		end
	end
	-- El robot del lote de bienvenida (comprado con Robux) también se queda.
	local starter = Products.GACHA and Products.GACHA.Starter and Products.GACHA.Starter.robot
	if data.starterBought and starter and (data.miners[starter] or 0) + (data.stored[starter] or 0) > 0 then
		kept[starter] = 1
		keptLevels[starter] = data.minerLevels[starter]
	end
	if relic and Miners.byId[relic] and not kept[relic] then
		kept[relic] = 1
		keptLevels[relic] = relicLevel
	end
	data.coins = 0
	data.runEarned = 0
	data.drill = 1
	data.upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 }
	data.backpack = {}
	data.backpackCount = 0
	data.miners = kept
	data.minerLevels = keptLevels
	data.followers = {}
	data.stored = {}
	data.mine = { Level = 0, Slots = 0, Respawn = 0, ExtraSlots = data.mine.ExtraSlots, Escort = 0 }
	data.zones = 1
	-- Los huecos de misiones se vuelven a ganar; los del pase VIP se quedan.
	data.questSlots = data.passes.Vip and Products.VIP_SLOTS or 0
	data.missions = {}
	data.boardLevels = {}
	data.quests = {}
	data.chispa = { done = 0 }
	data.mythics = {}
	data.album = {}
	data.chests = {}
	-- Si lo guardado no cabe en la mina nueva, el resto va al almacén.
	local room = Formulas.mineSlots(data)
	for id, count in kept do
		local fits = math.max(0, math.min(count, room))
		room -= fits
		data.miners[id] = fits > 0 and fits or nil
		if count - fits > 0 then
			data.stored[id] = count - fits
		end
	end
end

local actions = {}

function actions.Info(player, data)
	return true, info(player, data)
end

-- arg = { heir = 1..3, piece = 1..3, relic = id de robot o nil }
function actions.Pass(player, data, arg)
	if type(arg) ~= "table" then
		return false, "Relevo no válido"
	end
	if not Legacy.canPass(data) then
		return false, "Necesitas el último taladro para dar el relevo"
	end
	local legacy = data.legacy
	local offer = Legacy.offer(player.UserId, legacy.gen)
	local heir, pieceId = offer.heirs[arg.heir], offer.pieces[arg.piece]
	if not heir or not pieceId then
		return false, "Elige heredero y pieza"
	end
	local relic = nil
	if type(arg.relic) == "string" then
		local def = Miners.byId[arg.relic]
		local owned = (data.miners[arg.relic] or 0) + (data.stored[arg.relic] or 0)
		if not def or owned <= 0 or def.currency == "robux" then
			return false, "Ese robot no puede ser tu reliquia"
		end
		relic = arg.relic
	end
	-- El héroe que se retira entra en el linaje.
	local now = os.time()
	table.insert(legacy.lineage, {
		name = heroName(player, data), trait = legacy.trait, piece = pieceId, gen = legacy.gen,
		rocks = data.rocksBroken, minutes = math.floor((legacy.seconds or 0) / 60),
		marks = legacy.marks or {}, -- en qué segundo abrió cada zona: la sombra contra la que corre el heredero
	})
	if #legacy.lineage > 60 then -- el árbol guarda las últimas 60 generaciones
		table.remove(legacy.lineage, 1)
	end
	local oldName = heroName(player, data)
	-- Lo que la escena enseña que se queda atrás (hay que apuntarlo antes de reiniciar).
	local robots = 0
	for _, count in data.miners do
		robots += count
	end
	for _, count in data.stored do
		robots += count
	end
	local lost = { coins = data.coins, drill = data.drill, zones = data.zones, robots = robots }
	local relicLevel = relic and data.minerLevels[relic] or 0
	LegacyService.reset(data, relic)
	legacy.gen += 1
	legacy.era += 1
	legacy.name = heir.name
	legacy.trait = heir.trait
	legacy.pieces[pieceId] = (legacy.pieces[pieceId] or 0) + 1
	legacy.mutators = Legacy.eraMutators(player.UserId, legacy.era)
	legacy.relic = relic or ""
	legacy.started = now
	legacy.hits = 0
	legacy.rainUntil = 0
	legacy.seconds = 0
	legacy.marks = {}
	legacy.wins = 0
	legacy.lesson = { step = 1, progress = 0 }
	data.tickets += 3 -- regalo de despedida del mentor
	MissionService.addXp(player, data, 500 * legacy.era)
	remotes.LegacyPassed:FireClient(player, {
		from = oldName, to = heir.name, trait = heir.trait, piece = pieceId, pieceLevel = legacy.pieces[pieceId],
		gen = legacy.gen, era = legacy.era, mutators = legacy.mutators, relic = relic, relicLevel = relicLevel,
		lost = lost,
		kept = { level = data.level, tickets = data.tickets, tuercas = data.tuercas, dex = Formulas.dexCount(data) },
	})
	remotes.LegacyAnnounce:FireAllClients(player.DisplayName, legacy.gen, legacy.era)
	-- El heredero aparece en la plaza cuando el cliente avisa de que la escena está en negro
	-- (LegacyReady), o a los 30 s si no avisa.
	pending[player] = true
	task.delay(30, function()
		respawn(player)
	end)
	if LegacyService.onPassed then
		LegacyService.onPassed(player, data) -- p. ej. PlotService.refresh y recolocar al jugador
	end
	DataService.save(player)
	return true, info(player, data)
end

-- Lecciones del mentor. Devuelve la lección en curso para la pantalla, o nil si no hay.
function LegacyService.lessonInfo(data)
	local legacy = data.legacy
	local mentor = legacy.lineage[#legacy.lineage]
	local state = legacy.lesson or { step = 1, progress = 0 }
	local lesson = Legacy.LESSONS[state.step]
	if not mentor then
		return nil
	end
	if not lesson then
		return { done = true, mentor = mentor.name, total = #Legacy.LESSONS }
	end
	local goal = lesson.goal(legacy.era)
	return {
		step = state.step, total = #Legacy.LESSONS, mentor = mentor.name, say = lesson.say,
		text = string.format(lesson.text, goal), goal = lesson.kind == "zone" and 1 or goal,
		progress = lesson.kind == "zone" and (data.zones >= goal and 1 or 0) or math.min(state.progress, goal),
		reward = Legacy.lessonReward(state.step, legacy.era),
	}
end

-- Avanza la lección en curso. kind = aviso de MissionService o "zone" (se mira data.zones).
function LegacyService.lessonFeed(player, data, kind, amount)
	local legacy = data.legacy
	local mentor = legacy.lineage[#legacy.lineage]
	if not mentor then
		return false
	end
	legacy.lesson = legacy.lesson or { step = 1, progress = 0 }
	local changed = false
	while true do -- puede cumplir varias seguidas (p. ej. dos de "llegar a zona")
		local state = legacy.lesson
		local lesson = Legacy.LESSONS[state.step]
		if not lesson then
			break
		end
		local goal = lesson.goal(legacy.era)
		local done
		if lesson.kind == "zone" then
			done = data.zones >= goal
		else
			if lesson.kind == kind then
				state.progress += amount or 1
				kind = nil -- lo que sobra no pasa a la lección siguiente
				changed = true
			end
			done = state.progress >= goal
		end
		if not done then
			break
		end
		local reward = Legacy.lessonReward(state.step, legacy.era)
		legacy.echoes = (legacy.echoes or 0) + reward.echoes
		data.tuercas += reward.tuercas
		data.tickets += reward.tickets
		legacy.lesson = { step = state.step + 1, progress = 0 }
		changed = true
		local nextLesson = Legacy.LESSONS[state.step + 1]
		if GameService then
			GameService.notify(player, string.format("%s: «Bien hecho.» Lección %d de %d superada: +%d ecos y +%d tuercas%s",
				mentor.name, state.step, #Legacy.LESSONS, reward.echoes, reward.tuercas, reward.tickets > 0 and (" y +" .. reward.tickets .. " vales") or ""))
			if nextLesson then
				GameService.notify(player, string.format("%s: «%s»", mentor.name, nextLesson.say))
			else
				GameService.notify(player, string.format("%s: «Ya no tengo nada que enseñarte. Ahora te toca a ti dejar marca.»", mentor.name))
			end
		end
	end
	return changed
end

-- Gasta ecos de la Era en subir de nivel una pieza que ya tienes. arg = id de la pieza.
function actions.Forge(player, data, arg)
	local legacy = data.legacy
	local level = type(arg) == "string" and legacy.pieces[arg] or 0
	if not Legacy.pieceById[arg] or level <= 0 then
		return false, "Aún no tienes esa pieza"
	end
	local cost = Legacy.echoCost(level)
	if (legacy.echoes or 0) < cost then
		return false, "Te faltan ecos"
	end
	legacy.echoes -= cost
	legacy.pieces[arg] = level + 1
	return true, info(player, data)
end

-- La sombra del mentor: al abrir una zona se compara tu tiempo jugado con el de tu antepasado.
function LegacyService.zoneOpened(player, data, zone)
	local legacy = data.legacy
	legacy.marks = legacy.marks or {}
	local key = tostring(zone)
	if legacy.marks[key] then
		return nil
	end
	local mine = legacy.seconds or 0
	legacy.marks[key] = mine
	LegacyService.lessonFeed(player, data, "zone")
	local mentor = legacy.lineage[#legacy.lineage]
	local theirs = mentor and mentor.marks and mentor.marks[key]
	if not theirs then
		return nil
	end
	local minutes = math.max(1, math.floor(math.abs(theirs - mine) / 60 + 0.5))
	if mine < theirs then
		local reward = Legacy.raceReward(zone)
		data.tuercas += reward.tuercas
		legacy.echoes = (legacy.echoes or 0) + reward.echoes
		legacy.wins = (legacy.wins or 0) + 1
		if GameService then
			GameService.notify(player, string.format("¡Le sacas %d min a %s! +%d tuercas y %d eco", minutes, mentor.name, reward.tuercas, reward.echoes))
		end
		return true
	end
	if GameService then
		GameService.notify(player, string.format("%s llegó aquí %d min antes que tú. ¡A por la siguiente zona!", mentor.name, minutes))
	end
	return false
end

-- Rótulo sobre la cabeza para que los demás vean tu linaje (desde la generación 2).
local function nameplate(player, character)
	local data = DataService.get(player)
	local head = character:FindFirstChild("Head")
	if not data or not head or data.legacy.gen <= 1 then
		return
	end
	local old = head:FindFirstChild("Linaje")
	if old then
		old:Destroy()
	end
	local mentor = data.legacy.lineage[#data.legacy.lineage]
	local gui = Instance.new("BillboardGui")
	gui.Name = "Linaje"
	gui.Size = UDim2.fromOffset(220, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	gui.MaxDistance = 60
	local function line(text, y, height, color)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, height)
		label.Position = UDim2.fromScale(0, y)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.3
		label.Parent = gui
	end
	line(string.format("%s · Generación %d", data.legacy.name, data.legacy.gen), 0, 0.58, Color3.fromRGB(255, 214, 90))
	if mentor then
		line("Heredero de " .. mentor.name, 0.58, 0.42, Color3.fromRGB(200, 195, 220))
	end
	gui.Parent = head
end

-- Paseo de los mentores: junto al altar, una estatua por cada jugador conectado que ya ha
-- dado algún relevo, con el nombre de su último antepasado. La ven todos.
function LegacyService.refreshMentors()
	local folder = workspace:FindFirstChild("Mentores")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Mentores"
		folder.Parent = workspace
	end
	folder:ClearAllChildren()
	local altar = CollectionService:GetTagged("LegacyAltar")[1]
	local top = altar and altar.PrimaryPart
	if not top then
		return
	end
	local ground = top.CFrame * CFrame.new(0, -1.5, 0)
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	local slot = 0
	for _, player in list do
		local data = DataService.get(player)
		local mentor = data and data.legacy.lineage[#data.legacy.lineage]
		if mentor and slot < 16 then
			slot += 1
			local side = slot % 2 == 1 and -1 or 1
			local x = side * (9.5 + 3.4 * ((slot - 1) // 2)) -- alternan a izquierda y derecha del altar
			local statue = Figures.statue(folder, ground * CFrame.new(x, 0, -1), mentor.name,
				string.format("Mentor de %s · Gen. %d", player.DisplayName, mentor.gen))
			statue.Name = tostring(player.UserId)
		end
	end
end

-- Mutador "Gravedad baja": el personaje salta más y cae despacio.
local function applyGravity(player, character)
	local data = DataService.get(player)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not data or not root or not humanoid or not Legacy.effects(data).lowGravity then
		return
	end
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 7.2 * 1.5
	local attachment = Instance.new("Attachment")
	attachment.Name = "Ingravidez"
	attachment.Parent = root
	local force = Instance.new("VectorForce")
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * 0.5, 0)
	force.Parent = attachment
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = actions[action]
	if not data or not handler then
		return false
	end
	local ok, success, result = pcall(handler, player, data, arg)
	if not ok then
		warn("[LegacyService]", success)
		return false
	end
	if success and action ~= "Info" then
		GameService.MinersChangedFire(player)
		GameService.sync(player)
		MissionService.sync(player)
	end
	return success, result
end

function LegacyService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in { "LegacyPassed", "LegacyAnnounce" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local ready = Instance.new("RemoteEvent")
	ready.Name = "LegacyReady"
	ready.OnServerEvent:Connect(respawn)
	ready.Parent = folder
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		task.defer(LegacyService.refreshMentors)
	end)
	CollectionService:GetInstanceAddedSignal("LegacyAltar"):Connect(function()
		task.defer(LegacyService.refreshMentors)
	end)
	MissionService.onZoneOpened = LegacyService.zoneOpened
	MissionService.onFeed = LegacyService.lessonFeed
	local function watch(player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			for _ = 1, 20 do -- los datos pueden tardar un momento en cargar
				if DataService.get(player) then
					break
				end
				task.wait(0.5)
			end
			if character.Parent then
				nameplate(player, character)
				character:WaitForChild("HumanoidRootPart", 5)
				task.wait(0.5) -- que el personaje esté montado para medir su masa
				applyGravity(player, character)
				LegacyService.refreshMentors()
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	-- Tiempo jugado de cada generación (no cuenta el tiempo desconectado).
	task.spawn(function()
		while true do
			task.wait(10)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					data.legacy.seconds = (data.legacy.seconds or 0) + 10
				end
			end
		end
	end)
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Legacy"
	fn.OnServerInvoke = onRequest
	fn.Parent = folder

	-- Lluvia de meteoritos: 30 s de monedas x2 cada 4 minutos para quien tenga ese mutador.
	task.spawn(function()
		while true do
			task.wait(240)
			local now = os.time()
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data and Legacy.effects(data).rain then
					data.legacy.rainUntil = now + 30
					GameService.notify(player, "¡Lluvia de meteoritos! Monedas x2 durante 30 segundos")
					GameService.sync(player)
					task.delay(31, function()
						if player.Parent then
							GameService.sync(player)
						end
					end)
				end
			end
		end
	end)
end

return LegacyService

end

local function mod(path)
	return require(setmetatable({ path = path }, NODE_MT))
end
local Fields = mod("Shared/Config/Fields")
local Miners = mod("Shared/Config/Miners")
local Quests = mod("Shared/Config/Quests")
local Formulas = mod("Shared/Formulas")
local MissionService = mod("Services/MissionService")

local fails = 0
local function check(cond, msg)
	if cond then
		print("OK    " .. msg)
	else
		fails += 1
		print("FALLO " .. msg)
	end
end

local notes = {}
local GS = {
	notify = function(_, text) table.insert(notes, text) end,
	addCoins = function(_, data, amount)
		amount = math.max(math.floor(amount * Formulas.coinMultiplier(data)), 1)
		data.coins += amount
		return amount
	end,
	sync = function() end,
	MinersChangedFire = function() end,
}
MissionService.start(GS)
local robotsRemote
for _, o in INSTANCES do
	if o.Name == "Robots" then
		robotsRemote = o
	end
end

local function newData()
	return {
		coins = 0, runEarned = 0, lifetimeEarned = 0, drill = 1,
		upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 },
		backpack = {}, backpackCount = 0, miners = {}, minerLevels = {}, followers = {},
		mine = { Level = 0, Slots = 0, Respawn = 0, ExtraSlots = 0, Escort = 0 },
		zones = 1, missions = {}, boardLevels = {}, tuercas = 0, stored = {}, questSlots = 0,
		quests = {}, chispa = { done = 0 }, mythics = {}, album = {}, chests = {},
		rocksBroken = 0, enemiesBeaten = 0, doubleCoins = false, receipts = {},
		level = 1, xp = 0, gacha = { sinceE = 0, sinceL = 0, rolls = 0 }, tickets = 0, dex = {}, dexClaimed = 0,
		luckUntil = 0, daily = 0, playSeconds = 0, passes = {}, starterBought = false,
		legacy = { gen = 1, era = 0, name = "", trait = "", pieces = {}, mutators = {}, relic = "", lineage = {}, rainUntil = 0, started = 0, hits = 0 },
	}
end

local P = {}
local data = newData()
SET_DATA(P, data)
MissionService.playerLoaded(P, data)

-- Jefa Bujía
MissionService.talk(P, "Bujia")
check(data.quests.Bujia and data.quests.Bujia.step == 1, "hablar con Bujía empieza la misión 1")
for _ = 1, 5 do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
check(MissionService.npcStatus(data, Quests.byId.Bujia) == "ready", "5 rocas: misión lista para cobrar")
MissionService.talk(P, "Bujia")
check((data.miners.Minibot or 0) == 1, "cobrar da un Minibot")
check(data.quests.Bujia.step == 2, "pasa a la misión 2")
MissionService.event(P, data, "sell", { amount = 50 })
check(MissionService.npcStatus(data, Quests.byId.Bujia) == "ready", "vender 50 cumple la misión 2")
MissionService.talk(P, "Bujia")
check(MissionService.npcStatus(data, Quests.byId.Bujia) == "active", "misión 3 (taladro 2) en curso")

-- Tablón
for _ = 1, 7 do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
for _ = 1, 4 do
	MissionService.progress(P, data, 1, "ore", "Cobre", 1)
end
MissionService.progress(P, data, 1, "mechanic", nil, 4)
check(Formulas.boardLevel(data, 1, 1) == 1, "tablón: rompe 12 -> nivel 1")
check(Formulas.boardLevel(data, 1, 2) == 1 and Formulas.boardLevel(data, 1, 3) == 1, "tablón: Cobre y mecánica, nivel 1")
check(data.zones == 1, "sin taladro 2 no se abre la zona 2")
data.drill = 2
MissionService.tryUnlock(P, data)
check(data.zones == 2, "con taladro 2 se abre la zona 2")
check(MissionService.npcStatus(data, Quests.byId.Bujia) == "ready", "misión de estado (taladro 2) lista sola")
check(Formulas.boardGoal(1, 1, 2) == 18 and Formulas.boardGoal(1, 1, 3) == 27, "metas 12 -> 18 -> 27")
local c1, t1 = Formulas.boardReward(1, 1)
local c2, t2 = Formulas.boardReward(1, 2)
check(c1 == 120 and c2 == 156 and t1 == 5 and t2 == 10, "premios 120+5 -> 156+10")
local before = Formulas.minerCount(data) + Formulas.storedCount(data)
for _ = 1, 18 + 27 do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
check(Formulas.boardLevel(data, 1, 1) == 3, "tablón llega a nivel 3")
check(Formulas.minerCount(data) + Formulas.storedCount(data) == before + 1, "el nivel 3 da una caja (un robot más)")

-- Abuelo Azadón
local az = Quests.byId.Azadon
MissionService.talk(P, "Azadon")
check(data.quests.Azadon.step == 1, "Azadón 1: " .. MissionService.questText(az.chain[1]))
for _ = 1, az.chain[1].goal do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
MissionService.talk(P, "Azadon")
check(data.quests.Azadon.step == 2, "Azadón 2: " .. MissionService.questText(az.chain[2]))
for _ = 1, az.chain[2].goal do
	MissionService.progress(P, data, 1, "ore", "Cobre", 1)
end
MissionService.talk(P, "Azadon")
for _ = 1, az.chain[3].goal do
	MissionService.progress(P, data, 1, "mechanic", nil, 1)
end
MissionService.talk(P, "Azadon")
check((data.miners.Topo or 0) + (data.stored.Topo or 0) == 1, "la misión 3 da el Topo Mecánico")
check(MissionService.npcStatus(data, az) == "locked", "la 4 (maestría) cerrada con zona 2")
data.zones = 3
check(MissionService.npcStatus(data, az) == "active", "con zona 3 se abre la maestría")
local p0 = data.quests.Azadon.progress
MissionService.progress(P, data, 2, "break", nil, 5)
check(data.quests.Azadon.progress == p0, "romper en otra zona no cuenta para Azadón")
for _ = 1, az.chain[4].goal do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
MissionService.talk(P, "Azadon")
for _ = 1, az.chain[5].goal do
	MissionService.progress(P, data, 1, "ore", "Oro", 1)
end
MissionService.talk(P, "Azadon")
check((data.miners.Espantabot or 0) + (data.stored.Espantabot or 0) == 1, "la 5 da el Espantabot épico")
check(MissionService.npcStatus(data, az) == "done", "cadena de Azadón terminada")

-- Legendario al acabar la cadena de Barreno (zona 4)
check(Quests.byId.Barreno.chain[5].reward.robot2 == "Golem", "Barreno remata con el Gólem")

-- Chispa
check(MissionService.npcStatus(data, Quests.byId.Chispa) == "new", "Chispa disponible en zona 3")
MissionService.talk(P, "Chispa")
check(data.chispa.kind ~= nil, "Chispa da misión: " .. tostring(data.chispa.text))
data.chispa.progress = data.chispa.goal
local tBefore = data.tuercas
MissionService.talk(P, "Chispa")
check(data.tuercas > tBefore and data.chispa.done == 1 and data.chispa.kind ~= nil, "cobrar Chispa da tuercas y otra misión")

-- Potencia relativa
data.zones = 5
check(math.abs(Formulas.minerPower(data, "Minibot") - 50 * 0.04) < 1e-6, "Minibot en zona 5 = 2")
data.minerLevels.Minibot = 2
check(math.abs(Formulas.minerPower(data, "Minibot") - 50 * 0.04 * 1.2) < 1e-6, "Minibot nivel 2 = x1,2")
check(math.abs(Formulas.minerPower(data, "Minibot+A") - 50 * 0.04 * 5) < 1e-6, "Minibot arcoíris pega x5")
check(Miners.byId["Minibot+G"].name == "Minibot Dorado" and Miners.byId["Nada+G"] == nil, "las mutaciones salen del robot normal")
data.miners.Micelia = 1
data.followers.Micelia = 1
check(math.abs(Formulas.power(data) / Formulas.basePower(data) / Formulas.levelBonus(data) - 1.08) < 1e-6, "Micelia acompañando: +8 % de potencia")
check(data.level > 1, "las misiones dan experiencia: nivel " .. data.level)
check(Formulas.fieldUnlocked(data, 1), "las puertas miran la potencia base")
data.followers.Micelia = 0
local hp, value = Formulas.mineRock(data, Fields[1].rocks[1])
check(hp == math.ceil(Fields[1].rocks[1].hp * 0.25), "roca de mina: 1/4 de vida")

-- Almacén y tuercas
data.tuercas = 100
data.stored.Champibot = 1
local used = Formulas.minerCount(data)
local okUp = robotsRemote.OnServerInvoke(P, "Upgrade", "Champibot")
check(okUp and data.minerLevels.Champibot == 1 and data.tuercas == 80, "subir Champibot cuesta 20 tuercas")
local okScrap = robotsRemote.OnServerInvoke(P, "Scrap", "Champibot")
check(okScrap and (data.stored.Champibot or 0) == 0 and data.tuercas == 90, "desguazar común da 10 tuercas")
robotsRemote.OnServerInvoke(P, "Store", "Minibot")
check(Formulas.minerCount(data) == used - 1 and data.stored.Minibot == 1, "guardar en el almacén")
data.questSlots += 5
robotsRemote.OnServerInvoke(P, "Deploy", "Minibot")
check(Formulas.minerCount(data) == used and (data.stored.Minibot or 0) == 0, "sacar del almacén")

-- Cajas: reparto
local counts = {}
local d2 = newData()
d2.zones = 12
for _ = 1, 4000 do
	local id = MissionService.rollCrate(d2, "Estelar")
	local r = Miners.byId[id].rarity
	counts[r] = (counts[r] or 0) + 1
	assert(Fields[Miners.byId[id].zone].region == 3 or r == "M", "caja estelar con robot de otra región: " .. id)
end
print(string.format("      Caja Estelar x4000: R %d, E %d, L %d, M %d", counts.R or 0, counts.E or 0, counts.L or 0, counts.M or 0))
check((counts.C or 0) == 0 and (counts.L or 0) > 300, "la Caja Estelar no da comunes y da legendarios")
local d3 = newData()
d3.zones = 5
for _ = 1, 500 do
	local id = MissionService.rollCrate(d3, "Engranajes")
	assert(Miners.byId[id].zone <= 5, "caja con robot de zona cerrada: " .. id)
end
check(true, "Caja de Engranajes con zona 5: solo robots de zonas abiertas")

-- Datos viejos
local old = newData()
old.zones = 4
old.missions = { ["1"] = { 12, 4, 4 }, ["4"] = { 10, 2, 0 } }
old.miners = { Minibot = 2, Dron = 1 }
MissionService.migrate(old)
check(Formulas.boardLevel(old, 1, 1) == 1 and Formulas.boardLevel(old, 3, 2) == 1, "datos viejos: encargos hechos = nivel 1")
check(Formulas.boardLevel(old, 4, 1) == 0 and Formulas.missionProgress(old, 4, 1) == 10, "zona actual conserva su progreso")

-- Todos los robots de premios existen
for _, npc in Quests.NPCS do
	for _, q in npc.chain or {} do
		for _, key in { "robot", "robot2" } do
			if q.reward[key] then
				assert(Miners.byId[q.reward[key]], "robot que no existe: " .. q.reward[key])
			end
		end
		if q.reward.crate then
			assert(Quests.CRATES[q.reward.crate], "caja que no existe")
		end
	end
end
check(true, "todos los premios apuntan a robots y cajas que existen")
check(#Miners.list == 87, "87 robots")

------------------------------------------------------------------ GACHA
local Gacha = mod("Shared/Config/Gacha")
local GachaService = mod("Services/GachaService")
for _, luck in { 1, 1.5, 2, 3.3, 8, 50 } do
	local total = 0
	for _, p in Gacha.odds(luck) do
		total += p
	end
	check(math.abs(total - 100) < 1e-6, "los % suman 100 con suerte x" .. luck)
end
check(math.abs(Gacha.odds(2).M - 0.2) < 1e-9 and math.abs(Gacha.odds(2).L - 2) < 1e-9, "suerte x2 dobla mítico y legendario")
for c = 1, 3 do
	local n = 0
	for _, pool in Miners.capsulePool[c] do
		n += #pool
	end
	check(n == 15, "la cápsula " .. c .. " tiene 15 robotillos")
end
do
	local d = newData()
	local counts, muts, N = {}, { G = 0, A = 0 }, 200000
	local worstE, worstL = 0, 0
	for _ = 1, N do
		local id, rarity = GachaService.roll(d, 1, 1)
		counts[rarity] = (counts[rarity] or 0) + 1
		local _, m = Miners.split(id)
		if m then
			muts[m] += 1
		end
		worstE = math.max(worstE, d.gacha.sinceE)
		worstL = math.max(worstL, d.gacha.sinceL)
	end
	print(string.format("      %d tiradas: C %.2f%%  PC %.2f%%  R %.2f%%  E %.2f%%  L %.2f%%  M %.3f%% | dorado 1/%.0f  arcoíris 1/%.0f",
		N, counts.C / N * 100, counts.PC / N * 100, counts.R / N * 100, counts.E / N * 100, counts.L / N * 100, (counts.M or 0) / N * 100, N / muts.G, N / math.max(muts.A, 1)))
	check(worstE < Gacha.PITY.E and worstL < Gacha.PITY.L, "las garantías se cumplen: nunca " .. Gacha.PITY.E .. " sin épico ni " .. Gacha.PITY.L .. " sin legendario")
	check(math.abs(counts.L / N * 100 - 1) < 0.4 and (counts.M or 0) > 0, "legendario cerca del 1 % (algo más por la garantía)")
end
do
	local d = newData()
	d.zones = 6
	check(Formulas.capsuleUnlocked(d, 2) and not Formulas.capsuleUnlocked(d, 3), "cápsulas por región")
	d.dex = {}
	for i = 1, 20 do
		d.dex["x" .. i] = true
	end
	d.passes.Luck = true
	local luck = Formulas.gachaLuck(d, 0)
	check(math.abs(luck - 1.5 * 1.02) < 1e-9, "suerte = pase x1,5 y Robodéx +2 %")
	check(Formulas.minerUpgradeCost(d, "Minibot") == 20, "nivel 1 de robot: 20 tuercas")
	d.minerLevels.Minibot = 49
	check(Formulas.minerUpgradeCost(d, "Minibot") > 10000, "nivel 50 de robot: más de 10.000 tuercas, sin tope")
	local e = newData()
	check(Formulas.addXp(e, 100 + 200 + 50) == 2 and e.level == 3 and e.xp == 50, "experiencia: 100 x nivel")
end

------------------------------------------------------------------ LA ESTIRPE
local Legacy = mod("Shared/Config/Legacy")
local LegacyService = mod("Services/LegacyService")
do
	local d = newData()
	check(not Legacy.canPass(d), "sin el último taladro no hay relevo")
	local base = Legacy.effects(d)
	check(base.power == 1 and base.hardness == 1 and base.value == 1 and base.crit == 0, "primera partida: la Estirpe no cambia nada")
	local o1, o2 = Legacy.offer(1234, 1), Legacy.offer(1234, 1)
	check(#o1.heirs == 3 and #o1.pieces == 3 and #o1.mutators == 2, "se ofrecen 3 herederos, 3 piezas y 2 mutadores")
	check(o1.heirs[1].name == o2.heirs[1].name and o1.pieces[2] == o2.pieces[2], "la oferta no cambia al reabrir el menú")
	check(o1.heirs[1].trait ~= o1.heirs[2].trait and o1.pieces[1] ~= o1.pieces[2], "herederos y piezas distintos entre sí")
	-- Partida avanzada
	d.drill, d.coins, d.zones, d.level, d.xp, d.tickets, d.tuercas = 14, 5e9, 12, 40, 7, 9, 321
	d.upgrades.Power = 30
	d.miners = { Minibot = 2, Tractoron = 1, MechaDorado = 1, Champibot = 3 }
	d.starterBought = true
	d.minerLevels = { Minibot = 7, Tractoron = 2 }
	d.stored = { Minibot = 1 }
	d.dex = { Minibot = true }
	d.mine.ExtraSlots = 2
	d.mine.Slots = 5
	d.questSlots = 4
	d.passes.Vip = true
	check(Legacy.canPass(d), "con el taladro 14 se puede dar el relevo")
	local powerBefore = Formulas.power(d)
	LegacyService.reset(d, "Minibot")
	check(d.drill == 1 and d.coins == 0 and d.zones == 1 and d.upgrades.Power == 0, "el relevo reinicia taladro, monedas, zonas y mejoras")
	check(d.level == 40 and d.tickets == 9 and d.tuercas == 321 and d.dex.Minibot, "conserva nivel, vales, tuercas y Robodéx")
	check((d.miners.Minibot or 0) + (d.stored.Minibot or 0) == 1 and d.minerLevels.Minibot == 7, "te llevas un robot reliquia con su nivel")
	check((d.miners.MechaDorado or 0) + (d.stored.MechaDorado or 0) == 1, "los robots de Robux no se pierden")
	check((d.miners.Tractoron or 0) + (d.stored.Tractoron or 0) == 1, "el robot del lote de bienvenida tampoco")
	check(d.miners.Champibot == nil and d.stored.Champibot == nil, "el resto de robots se quedan con el mentor")
	check(d.mine.ExtraSlots == 2 and d.mine.Slots == 0 and d.questSlots == 2, "conserva los huecos comprados y los del VIP")
	d.legacy.era, d.legacy.gen, d.legacy.trait = 1, 2, "Fuerte"
	d.legacy.pieces = { Critico = 2, Iman = 1 }
	d.legacy.mutators = { "Dura", "Cosecha" }
	local e = Legacy.effects(d)
	check(math.abs(e.hardness - 1.2 * 1.25) < 1e-9 and math.abs(e.value - 1.15 * 1.5) < 1e-9, "Era 1 con Roca vieja: rocas x1,5 y menas x1,725")
	check(math.abs(e.crit - 0.10) < 1e-9 and e.extraOres == 2 and math.abs(e.power - 1.15) < 1e-9, "piezas y rasgo se suman")
	check(Formulas.power(d) < powerBefore, "el heredero empieza más flojo que el héroe que se retira")
	-- Mil Eras seguidas: nada se rompe y cada Era da 2 mutadores
	local okAll = true
	for era = 1, 1000 do
		local m = Legacy.eraMutators(99, era)
		local o = Legacy.offer(99, era)
		if #m ~= 2 or m[1] == m[2] or #o.heirs ~= 3 then
			okAll = false
		end
	end
	check(okAll, "1.000 Eras seguidas con oferta válida")
	d.legacy.era = 1000
	local far = Legacy.effects(d)
	check(far.hardness > 200 and far.value > 150 and far.value == far.value, "la Era 1.000 sigue dando números válidos")
end

do -- La sombra del mentor y los ecos de la Era
	local d = newData()
	d.legacy.gen, d.legacy.era, d.legacy.name = 2, 1, "Cuarzo"
	d.legacy.lineage = { { name = "Brasa", trait = "", piece = "Onda", gen = 1, rocks = 10, minutes = 300, marks = { ["2"] = 600, ["3"] = 1800 } } }
	d.legacy.seconds = 240
	local before = d.tuercas
	check(LegacyService.zoneOpened({}, d, 2) == true and d.tuercas == before + 50 and d.legacy.echoes == 1 and d.legacy.wins == 1, "abrir la zona 2 antes que el mentor da 50 tuercas y 1 eco")
	check(LegacyService.zoneOpened({}, d, 2) == nil and d.tuercas == before + 50, "la misma zona no premia dos veces")
	d.legacy.seconds = 2400
	check(LegacyService.zoneOpened({}, d, 3) == false and d.legacy.wins == 1, "llegar después que el mentor no da premio")
	check(LegacyService.zoneOpened({}, d, 4) == nil and d.legacy.marks["4"] == 2400, "zona que el mentor no abrió: solo se apunta tu marca")
	check(Legacy.echoCost(1) == 5 and Legacy.echoCost(4) == 20, "forjar con ecos cuesta 5 x nivel")
	local first = newData()
	check(LegacyService.zoneOpened({}, first, 2) == nil and first.legacy.marks["2"] == 0, "el primer héroe no corre contra nadie, pero deja sus marcas")
end

do -- Lecciones del mentor
	local first = newData()
	check(LegacyService.lessonInfo(first) == nil and LegacyService.lessonFeed({}, first, "break", 500) == false, "el primer héroe no tiene mentor ni lecciones")
	local d = newData()
	d.legacy.gen, d.legacy.era, d.legacy.name = 2, 1, "Cuarzo"
	d.legacy.lineage = { { name = "Brasa", trait = "", piece = "Onda", gen = 1, rocks = 10, minutes = 300, marks = {} } }
	local i = LegacyService.lessonInfo(d)
	check(i.step == 1 and i.goal == 200 and i.mentor == "Brasa", "lección 1 en la Era 1: romper 200 rocas")
	LegacyService.lessonFeed({}, d, "enemies", 50)
	check(d.legacy.lesson.step == 1 and d.legacy.lesson.progress == 0, "lo que no toca no cuenta")
	LegacyService.lessonFeed({}, d, "break", 199)
	check(d.legacy.lesson.step == 1, "199 de 200: aún no")
	d.zones = 3
	LegacyService.lessonFeed({}, d, "break", 1)
	check(d.legacy.lesson.step == 3 and d.legacy.echoes == 3 and d.tuercas == 80 + 160, "al cumplir la 1 con la zona 3 ya abierta, pasa también la 2")
	LegacyService.lessonFeed({}, d, "roll", 12)
	LegacyService.lessonFeed({}, d, "enemies", 20)
	d.zones = 12
	LegacyService.lessonFeed({}, d, "zone")
	check(d.legacy.lesson.step == 6, "llegar a la zona 8 pasa la lección 5 y espera al jefe")
	local tickets = d.tickets
	LegacyService.lessonFeed({}, d, "boss", 1)
	check(d.legacy.lesson.step == 8 and d.tickets == tickets + 3 and LegacyService.lessonInfo(d).done, "con el jefe y la cumbre acaban las 7 lecciones y dan 3 vales")
	check(d.legacy.echoes == 1 + 2 + 3 + 4 + 5 + 6 + 7, "las 7 lecciones dan 28 ecos")
end

do -- Descendientes y gravedad baja
	check(Legacy.descendant("Bujía", 0) == "Bujía" and Legacy.descendant("Bujía", 2) == "Bujía III", "en la Era 2 te atiende Bujía III")
	local d = newData()
	d.legacy.era = 2
	check(MissionService.goalOf(d, { kind = "break", goal = 100 }) == 150, "en la Era 2 las misiones que se cuentan piden un 50 % más")
	check(MissionService.goalOf(d, { kind = "zone", goal = 5 }) == 5, "llegar a una zona no cambia con la Era")
	check(MissionService.goalOf(newData(), { kind = "break", goal = 100 }) == 100, "en la primera partida no cambia nada")
	d.legacy.mutators = { "Ingravidez" }
	check(Legacy.effects(d).lowGravity == true and not Legacy.effects(newData()).lowGravity, "mutador de gravedad baja")
	check(#Legacy.MUTATORS == 8, "8 mutadores de Era")
end

print(fails == 0 and "\nTODO BIEN" or ("\nFALLOS: " .. fails))
