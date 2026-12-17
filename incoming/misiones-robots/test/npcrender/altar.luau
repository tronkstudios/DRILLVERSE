-- CFrame mínimo
local CF = {}
CF.__index = function(self, k)
	if k == "Position" then return self.p end
	if k == "Rotation" then return setmetatable({ p = { X = 0, Y = 0, Z = 0 }, R = self.R }, CF) end
	return rawget(CF, k)
end
local function mm(a, b)
	local r = {}
	for i = 1, 3 do r[i] = {} for j = 1, 3 do r[i][j] = a[i][1]*b[1][j] + a[i][2]*b[2][j] + a[i][3]*b[3][j] end end
	return r
end
local I3 = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
function CF:GetComponents()
	local R, p = self.R, self.p
	return p.X, p.Y, p.Z, R[1][1], R[1][2], R[1][3], R[2][1], R[2][2], R[2][3], R[3][1], R[3][2], R[3][3]
end
CF.__add = function(a, v)
	return setmetatable({ p = { X = a.p.X + v.X, Y = a.p.Y + v.Y, Z = a.p.Z + v.Z }, R = a.R }, CF)
end
CF.__mul = function(a, b)
	local R = a.R
	local q = b.p
	return setmetatable({ p = { X = a.p.X + R[1][1]*q.X + R[1][2]*q.Y + R[1][3]*q.Z, Y = a.p.Y + R[2][1]*q.X + R[2][2]*q.Y + R[2][3]*q.Z, Z = a.p.Z + R[3][1]*q.X + R[3][2]*q.Y + R[3][3]*q.Z }, R = mm(a.R, b.R) }, CF)
end
CFrame = {
	new = function(x, y, z)
		if type(x) == "table" then return setmetatable({ p = { X = x.X, Y = x.Y, Z = x.Z }, R = I3 }, CF) end
		return setmetatable({ p = { X = x or 0, Y = y or 0, Z = z or 0 }, R = I3 }, CF)
	end,
	Angles = function(rx, ry, rz)
		local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
		local Rx = { { 1, 0, 0 }, { 0, cx, -sx }, { 0, sx, cx } }
		local Ry = { { cy, 0, sy }, { 0, 1, 0 }, { -sy, 0, cy } }
		local Rz = { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } }
		return setmetatable({ p = { X = 0, Y = 0, Z = 0 }, R = mm(mm(Rx, Ry), Rz) }, CF)
	end,
}
local C3 = {}
C3.__index = C3
function C3:Lerp(o, t) return setmetatable({ r = self.r + (o.r - self.r) * t, g = self.g + (o.g - self.g) * t, b = self.b + (o.b - self.b) * t }, C3) end
Color3 = { fromRGB = function(r, g, b) return setmetatable({ r = r / 255, g = g / 255, b = b / 255 }, C3) end, new = function(r, g, b) return setmetatable({ r = r, g = g, b = b }, C3) end }
Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
UDim2 = { fromOffset = function() return {} end, new = function() return {} end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
PARTS = {}
local Inst = {}
Inst.__index = Inst
function Inst:SetAttribute() end
function Inst:IsA(c) return c == "BasePart" and self.Size ~= nil end
function Inst:GetDescendants() return PARTS end
Instance = { new = function(class) return setmetatable({ ClassName = class }, Inst) end }
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local Models = {}
function Models.box(parent, sx, sy, sz, cf, color, extra)
	local p = { Size = { X = sx, Y = sy, Z = sz }, CFrame = cf, Color = color, Transparency = 0 }
	for k, v in extra or {} do p[k] = v end
	table.insert(PARTS, p)
	return setmetatable(p, Inst)
end
Models.writeOn = function() end
Models.dark = function(c, a) return c:Lerp(BLACK, a or 0.25) end
Models.light = function(c, a) return c:Lerp(WHITE, a or 0.25) end
local COLS={Bujia={255,140,40},Azadon={120,170,70},Trufa={230,80,100},Percebe={50,170,220},Barreno={240,120,40},Lumi={190,110,255},Candil={255,180,60},Nilo={80,170,250},Fragua={255,90,30},Duna={226,160,50},Brisa={255,130,200},Chatarron={90,220,110},Voltio={255,230,70},Chispa={90,230,255}}
local Quests = { byId = setmetatable({}, { __index = function(_, k) local c = COLS[k] return { name = k, color = Color3.fromRGB(c[1], c[2], c[3]) } end }) }
local node = setmetatable({}, { __index = function(t, k) return t end })
function node:WaitForChild() return node end
local CS = { AddTag = function() end, GetTagged = function() return {} end }
game = { GetService = function(_, n) if n == "CollectionService" then return CS end return node end }
local realRequire = require
function require(x)
	if x == "Models" then return Models end
	if x == "Quests" then return Quests end
	if x == "Tidy" then return TIDY end
	return {}
end

UDim = { new = function() return {} end }
Random = { new = function(seed) local s = seed or 1 local r = {} function r:NextInteger(a, b) s = (s * 1103515245 + 12345) % 2147483648 return a + s % (b - a + 1) end function r:NextNumber() return 0.5 end return r end }
local MODS = {}
local oldRequire = require
function require(x)
	if MODS[x] then return MODS[x] end
	return oldRequire(x)
end
function DEFINE(name, fn) MODS[name] = fn() end
DEFINE("Tidy", function()
-- Quita el parpadeo de caras (z-fighting) de un modelo recién construido moviendo lo
-- mínimo: si dos bloques tienen caras en el mismo plano, mirando al mismo lado y
-- solapadas, la pequeña sobresale lo justo (0,07) para dejar de coincidir.
-- Usa el mismo criterio que Shared.Settle (mismo plano = menos de 0,05; solape de 0,08),
-- así que después de Tidy.fix, Settle.check da 0 y Settle.fix no deforma nada.
--   Tidy.fix(modelo) -> pares que quedan (debe ser 0). Llamar antes de soldar o animar.
local Tidy = {}

local SAME_PLANE = 0.056 -- un poco más estricto que Settle (0,05) para no quedar en el límite
local MIN_OVERLAP = 0.07 -- Settle usa 0,08
local MARGIN = 0.08
local PASSES = 30

local function dot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

local function read(part)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = part.CFrame:GetComponents()
	local size = part.Size
	return {
		part = part, p = { x, y, z }, h = { size.X / 2, size.Y / 2, size.Z / 2 },
		axes = { { r00, r10, r20 }, { r01, r11, r21 }, { r02, r12, r22 } },
	}
end

local function facesOf(objects)
	local faces = {}
	for index, o in objects do
		for a = 1, 3 do
			local u, v = a % 3 + 1, (a + 1) % 3 + 1
			for sign = -1, 1, 2 do
				local n = { o.axes[a][1] * sign, o.axes[a][2] * sign, o.axes[a][3] * sign }
				local c = { o.p[1] + n[1] * o.h[a], o.p[2] + n[2] * o.h[a], o.p[3] + n[3] * o.h[a] }
				table.insert(faces, {
					index = index, axis = a, sign = sign, n = n, d = dot(n, c), c = c,
					u = o.axes[u], v = o.axes[v], hu = o.h[u], hv = o.h[v], area = o.h[u] * o.h[v],
				})
			end
		end
	end
	return faces
end

local function overlap(a, b)
	local diff = { b.c[1] - a.c[1], b.c[2] - a.c[2], b.c[3] - a.c[3] }
	for _, axis in { a.u, a.v, b.u, b.v } do
		local reach = a.hu * math.abs(dot(a.u, axis)) + a.hv * math.abs(dot(a.v, axis)) + b.hu * math.abs(dot(b.u, axis)) + b.hv * math.abs(dot(b.v, axis))
		if reach - math.abs(dot(diff, axis)) < MIN_OVERLAP then
			return false
		end
	end
	return true
end

local function findPairs(objects)
	local buckets = {}
	for _, f in facesOf(objects) do
		local key = string.format("%.2f,%.2f,%.2f", f.n[1] + 0.0001, f.n[2] + 0.0001, f.n[3] + 0.0001)
		buckets[key] = buckets[key] or {}
		table.insert(buckets[key], f)
	end
	local found = {}
	for _, list in buckets do
		table.sort(list, function(a, b)
			return a.d < b.d
		end)
		for i = 1, #list do
			local a = list[i]
			for j = i + 1, #list do
				local b = list[j]
				if b.d - a.d >= SAME_PLANE then
					break
				end
				if a.index ~= b.index and overlap(a, b) then
					table.insert(found, { a, b })
				end
			end
		end
	end
	return found
end

function Tidy.fix(model)
	local objects = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(objects, read(part))
		end
	end
	local touched = {}
	local left = 0
	for pass = 1, PASSES + 1 do
		local found = findPairs(objects)
		left = #found
		if left == 0 or pass > PASSES then
			break
		end
		local moves = {}
		for _, pair in found do
			local a, b = pair[1], pair[2]
			local small, other = a, b
			if b.area < a.area - 0.001 or (math.abs(a.area - b.area) <= 0.001 and b.index > a.index) then
				small, other = b, a
			end
			local key = small.index * 10 + small.axis * 2 + (small.sign > 0 and 1 or 0)
			local grow = MARGIN - (small.d - other.d)
			if not moves[key] or moves[key].grow < grow then
				moves[key] = { face = small, grow = grow }
			end
		end
		for _, move in moves do
			local f, grow = move.face, move.grow
			local o = objects[f.index]
			o.h[f.axis] += grow / 2
			for k = 1, 3 do
				o.p[k] += f.n[k] * grow / 2
			end
			touched[o] = true
		end
	end
	for o in touched do
		local old = o.part.CFrame
		o.part.Size = Vector3.new(o.h[1] * 2, o.h[2] * 2, o.h[3] * 2)
		o.part.CFrame = old.Rotation + Vector3.new(o.p[1], o.p[2], o.p[3])
	end
	return left
end

return Tidy

end)
DEFINE("Miners", function()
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

end)
DEFINE("Gacha", function()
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

end)
DEFINE("GM", function()
-- Altar de la Estirpe: donde se da el relevo del taladro (ver Config/Legacy y LegacyService).
--   LegacyAltar.build(padre, cf) -> modelo. cf: en el suelo, mirando a quien llega (-Z).
--     Ocupa 14 x 12,4 x 9. Va en la plaza, con sitio libre delante.
-- A la izquierda hay una peana vacía ("MentorSpot"): cada jugador ve ahí, solo en su
-- pantalla, la estatua de su último antepasado (la pone el cliente, LegacyController).
-- El ProximityPrompt lo escucha el cliente, que abre la pantalla del relevo.
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require("Models")
local Tidy = require("Tidy")

local box, dark = Models.box, Models.dark
local C, RGB = CFrame.new, Color3.fromRGB
local STONE, STONE2, MOSS = RGB(128, 126, 138), RGB(98, 96, 110), RGB(96, 150, 84)
local INK, GOLD, STEEL, FIRE = RGB(30, 24, 40), RGB(255, 200, 50), RGB(170, 176, 188), RGB(255, 150, 40)
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local METAL = { Material = Enum.Material.Metal }
local SOLID = { CanCollide = true }

local LegacyAltar = {}

function LegacyAltar.build(parent, cf)
	local m = Instance.new("Model")
	m.Name = "AltarEstirpe"

	-- Escalinata de tres peldaños
	box(m, 14, 0.5, 9, cf * C(0, 0.25, 0), STONE2, SOLID)
	box(m, 12.4, 0.5, 7.6, cf * C(0, 0.75, 0.3), STONE, SOLID)
	local top = box(m, 10.8, 0.5, 6.2, cf * C(0, 1.25, 0.6), STONE2, { CanCollide = true, Name = "Top" })
	for _, x in { -6.6, 6.6 } do -- musgo en las esquinas
		box(m, 0.8, 0.3, 1.4, cf * C(x, 0.65, -3.4), MOSS)
		box(m, 1.2, 0.3, 0.7, cf * C(x * 0.92, 0.65, 4.0), MOSS)
	end

	-- Yunque central con el taladro reliquia clavado
	box(m, 3.4, 0.6, 2.6, cf * C(0, 1.8, 0.6), INK, SOLID)
	box(m, 2.2, 1.0, 1.8, cf * C(0, 2.6, 0.6), dark(STEEL, 0.4), { CanCollide = true, Material = Enum.Material.Metal })
	local anvil = box(m, 4.0, 0.7, 2.4, cf * C(0, 3.45, 0.6), STEEL, { CanCollide = true, Material = Enum.Material.Metal, Name = "Anvil" })
	box(m, 1.2, 0.5, 1.6, cf * C(-2.6, 3.45, 0.6), STEEL, METAL) -- cuerno del yunque
	box(m, 0.6, 0.3, 1.0, cf * C(-3.5, 3.45, 0.6), STEEL, METAL)
	-- Taladro de pie, punta hacia abajo: punta escalonada, cuerpo, motor y mango
	box(m, 0.5, 0.5, 0.5, cf * C(0.4, 4.05, 0.6), GOLD, METAL)
	box(m, 0.9, 0.5, 0.9, cf * C(0.4, 4.55, 0.6), STEEL, METAL)
	box(m, 1.3, 0.5, 1.3, cf * C(0.4, 5.05, 0.6), GOLD, METAL)
	box(m, 1.7, 0.5, 1.7, cf * C(0.4, 5.55, 0.6), STEEL, METAL)
	box(m, 2.0, 1.6, 2.0, cf * C(0.4, 6.6, 0.6), RGB(214, 70, 60))
	box(m, 2.2, 0.3, 2.2, cf * C(0.4, 6.0, 0.6), INK)
	box(m, 2.2, 0.3, 2.2, cf * C(0.4, 7.2, 0.6), INK)
	box(m, 0.6, 0.6, 0.3, cf * C(0.4, 6.6, -0.5), RGB(120, 230, 255), NEON) -- luz del motor
	box(m, 1.4, 0.8, 1.4, cf * C(0.4, 7.8, 0.6), dark(STEEL, 0.3), METAL)
	box(m, 0.5, 1.0, 0.5, cf * C(0.4, 8.7, 0.6), INK)
	box(m, 2.6, 0.5, 0.6, cf * C(0.4, 9.45, 0.6), INK) -- mango en T
	box(m, 0.5, 0.6, 0.7, cf * C(-0.75, 9.45, 0.6), GOLD)
	box(m, 0.5, 0.6, 0.7, cf * C(1.55, 9.45, 0.6), GOLD)

	-- Arco de piedra detrás, con el rótulo
	for _, x in { -4.6, 4.6 } do
		box(m, 1.4, 0.6, 1.4, cf * C(x, 1.8, 2.9), STONE, SOLID)
		box(m, 1.0, 7.8, 1.0, cf * C(x, 6.0, 2.9), STONE2, SOLID)
		box(m, 1.4, 0.5, 1.4, cf * C(x, 10.15, 2.9), STONE)
		box(m, 0.3, 1.6, 0.3, cf * C(x, 4.0, 2.25), MOSS) -- enredadera
		box(m, 0.3, 1.0, 0.3, cf * C(x + 0.3, 5.3, 2.25), MOSS)
	end
	local sign = box(m, 10.6, 1.6, 1.0, cf * C(0, 11.2, 2.9), INK, { Name = "Sign" })
	box(m, 11.0, 0.4, 1.4, cf * C(0, 12.2, 2.9), GOLD, METAL)
	Models.writeOn(sign, "LA ESTIRPE", GOLD)

	-- Braseros a los lados
	for _, x in { -3.6, 3.6 } do
		box(m, 0.6, 1.6, 0.6, cf * C(x, 2.3, -1.6), INK, SOLID)
		box(m, 1.3, 0.4, 1.3, cf * C(x, 3.3, -1.6), dark(STEEL, 0.4), METAL)
		local flame = box(m, 0.8, 0.7, 0.8, cf * C(x, 3.85, -1.6), FIRE, NEON)
		box(m, 0.4, 0.5, 0.4, cf * C(x, 4.45, -1.6), RGB(255, 220, 110), NEON)
		local glow = Instance.new("PointLight")
		glow.Color = FIRE
		glow.Range = 14
		glow.Brightness = 1.2
		glow.Parent = flame
	end

	-- Peana del mentor (la estatua la pone cada cliente)
	local spot = box(m, 2.6, 0.5, 2.6, cf * C(-3.6, 1.75, 1.2), STONE, { CanCollide = true, Name = "MentorSpot" })
	box(m, 2.0, 0.5, 0.2, cf * C(-3.6, 1.75, -0.2), GOLD, { Material = Enum.Material.Metal, Name = "MentorPlate" })

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Dar el relevo"
	prompt.ObjectText = "Altar de la Estirpe"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = anvil

	Tidy.fix(m)
	m.PrimaryPart = top
	m:SetAttribute("MentorCF", spot.CFrame * C(0, 0.25, 0)) -- pies de la estatua
	m:SetAttribute("Objeto", true)
	CollectionService:AddTag(m, "LegacyAltar")
	m.Parent = parent
	return m
end

return LegacyAltar

end)

local A = require("GM")
table.clear(PARTS)
A.build(nil, CFrame.new(0,0,0))
local rows = {}
for _, p in PARTS do
	local R = p.CFrame.R
	local q = p.CFrame.p
	local neon = p.Material == "Material.Neon" and 1 or 0
	table.insert(rows, string.format("[%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%d,%g]", p.Size.X,p.Size.Y,p.Size.Z,q.X,q.Y,q.Z,R[1][1],R[1][2],R[1][3],R[2][1],R[2][2],R[2][3],R[3][1],R[3][2],R[3][3],p.Color.r,p.Color.g,p.Color.b,neon,p.Transparency or 0))
end
print('{"Altar":[' .. table.concat(rows, ",") .. ']}')
