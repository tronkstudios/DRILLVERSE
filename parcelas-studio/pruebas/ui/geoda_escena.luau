-- La apertura de la geoda (GeodaEscena, GeodaLuz, GeodaCarta y GeodaSound) con el código real, sin Studio:
-- cuándo llega el premio, saltar y cerrar en cualquier momento, una sola celebración y nada vivo al acabar.
-- node pruebas/correr_ui.js mio geoda_escena · El dibujo se mira aparte, con pruebas/visor/apertura.js.
os = setmetatable({ clock = function() return clock end }, { __index = os })
warn = function(...) table.insert(AVISOS, table.concat({ tostring((...)), tostring((select(2, ...))) }, " ")) end
AVISOS = {}

------------------------------------------------------------------ GEOMETRÍA DE VERDAD
-- La del doble no gira nada y la escena se coloca con CFrame: se usa la misma cuenta que el visor.
do
local realType = type
------------------------------------------------------------------ Vector3 / Vector2
local V3mt = {}
Vector3 = {}
local function V(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __kind = "Vector3" }, V3mt) end
V3mt.__index = function(s, k)
	if k == "Magnitude" then return math.sqrt(s.X * s.X + s.Y * s.Y + s.Z * s.Z) end
	if k == "Unit" then local m = math.sqrt(s.X * s.X + s.Y * s.Y + s.Z * s.Z) return V(s.X / m, s.Y / m, s.Z / m) end
	return V3mt[k]
end
V3mt.__add = function(a, b) return V(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3mt.__sub = function(a, b) return V(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3mt.__unm = function(a) return V(-a.X, -a.Y, -a.Z) end
V3mt.__mul = function(a, b)
	if realType(a) == "number" then return V(a * b.X, a * b.Y, a * b.Z) end
	if realType(b) == "number" then return V(a.X * b, a.Y * b, a.Z * b) end
	return V(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3mt.__div = function(a, b)
	if realType(b) == "number" then return V(a.X / b, a.Y / b, a.Z / b) end
	return V(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
V3mt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3mt.__tostring = function(a) return string.format("%.3f, %.3f, %.3f", a.X, a.Y, a.Z) end
function V3mt:Dot(b) return self.X * b.X + self.Y * b.Y + self.Z * b.Z end
function V3mt:Cross(b) return V(self.Y * b.Z - self.Z * b.Y, self.Z * b.X - self.X * b.Z, self.X * b.Y - self.Y * b.X) end
function V3mt:Lerp(b, t) return self + (b - self) * t end
function V3mt:Abs() return V(math.abs(self.X), math.abs(self.Y), math.abs(self.Z)) end
function V3mt:Max(b) return V(math.max(self.X, b.X), math.max(self.Y, b.Y), math.max(self.Z, b.Z)) end
function V3mt:Min(b) return V(math.min(self.X, b.X), math.min(self.Y, b.Y), math.min(self.Z, b.Z)) end
function V3mt:FuzzyEq(b, e) return (self - b).Magnitude <= (e or 1e-5) end
Vector3.new = V
Vector3.zero, Vector3.one = V(0, 0, 0), V(1, 1, 1)
Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)
------------------------------------------------------------------ CFrame (posición + matriz 3x3 por filas)
local CFmt = {}
CFrame = {}
local function CF(x, y, z, a, b, c, d, e, f, g, h, i)
	return setmetatable({ X = x, Y = y, Z = z, a = a, b = b, c = c, d = d, e = e, f = f, g = g, h = h, i = i, __kind = "CFrame" }, CFmt)
end
CFmt.__index = function(s, k)
	if k == "Position" or k == "p" then return V(s.X, s.Y, s.Z) end
	if k == "LookVector" then return V(-s.c, -s.f, -s.i) end
	if k == "RightVector" or k == "XVector" then return V(s.a, s.d, s.g) end
	if k == "UpVector" or k == "YVector" then return V(s.b, s.e, s.h) end
	if k == "ZVector" then return V(s.c, s.f, s.i) end
	if k == "Rotation" then return CF(0, 0, 0, s.a, s.b, s.c, s.d, s.e, s.f, s.g, s.h, s.i) end
	return CFmt[k]
end
local function rotate(s, v) return V(s.a * v.X + s.b * v.Y + s.c * v.Z, s.d * v.X + s.e * v.Y + s.f * v.Z, s.g * v.X + s.h * v.Y + s.i * v.Z) end
CFmt.__mul = function(s, o)
	if o.__kind == "Vector3" then local r = rotate(s, o) return V(r.X + s.X, r.Y + s.Y, r.Z + s.Z) end
	local p = rotate(s, V(o.X, o.Y, o.Z))
	return CF(p.X + s.X, p.Y + s.Y, p.Z + s.Z,
		s.a * o.a + s.b * o.d + s.c * o.g, s.a * o.b + s.b * o.e + s.c * o.h, s.a * o.c + s.b * o.f + s.c * o.i,
		s.d * o.a + s.e * o.d + s.f * o.g, s.d * o.b + s.e * o.e + s.f * o.h, s.d * o.c + s.e * o.f + s.f * o.i,
		s.g * o.a + s.h * o.d + s.i * o.g, s.g * o.b + s.h * o.e + s.i * o.h, s.g * o.c + s.h * o.f + s.i * o.i)
end
CFmt.__add = function(s, v) return CF(s.X + v.X, s.Y + v.Y, s.Z + v.Z, s.a, s.b, s.c, s.d, s.e, s.f, s.g, s.h, s.i) end
CFmt.__sub = function(s, v) return CF(s.X - v.X, s.Y - v.Y, s.Z - v.Z, s.a, s.b, s.c, s.d, s.e, s.f, s.g, s.h, s.i) end
CFmt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z and a.a == b.a and a.e == b.e and a.i == b.i and a.b == b.b and a.c == b.c end
function CFmt:Inverse()
	local r = CF(0, 0, 0, self.a, self.d, self.g, self.b, self.e, self.h, self.c, self.f, self.i)
	local p = rotate(r, V(-self.X, -self.Y, -self.Z))
	r.X, r.Y, r.Z = p.X, p.Y, p.Z
	return r
end
function CFmt:ToWorldSpace(o) return self * o end
function CFmt:ToObjectSpace(o) return self:Inverse() * o end
function CFmt:PointToWorldSpace(v) return self * v end
function CFmt:PointToObjectSpace(v) return self:Inverse() * v end
function CFmt:VectorToWorldSpace(v) return rotate(self, v) end
function CFmt:VectorToObjectSpace(v) return rotate(self:Inverse(), v) end
function CFmt:GetComponents() return self.X, self.Y, self.Z, self.a, self.b, self.c, self.d, self.e, self.f, self.g, self.h, self.i end
CFmt.components = CFmt.GetComponents
function CFmt:ToEulerAnglesXYZ() return math.atan2(-self.f, self.i), math.asin(math.clamp(self.c, -1, 1)), math.atan2(-self.b, self.a) end
function CFmt:ToOrientation() return math.asin(math.clamp(-self.f, -1, 1)), math.atan2(self.c, self.i), math.atan2(self.d, self.e) end
CFmt.ToEulerAnglesYXZ = CFmt.ToOrientation
function CFmt:Lerp(o, t)
	local p = V(self.X, self.Y, self.Z):Lerp(V(o.X, o.Y, o.Z), t)
	local z = V(self.c, self.f, self.i):Lerp(V(o.c, o.f, o.i), t)
	local y = V(self.b, self.e, self.h):Lerp(V(o.b, o.e, o.h), t)
	z = z.Magnitude > 1e-6 and z.Unit or V(0, 0, 1)
	local x = y:Cross(z) x = x.Magnitude > 1e-6 and x.Unit or V(1, 0, 0)
	y = z:Cross(x)
	return CF(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end
function CFrame.new(x, y, z, ...)
	if realType(x) == "table" and x.__kind == "Vector3" then
		if y then return CFrame.lookAt(x, y) end
		return CF(x.X, x.Y, x.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
	end
	if select("#", ...) == 9 then return CF(x, y, z, ...) end
	return CF(x or 0, y or 0, z or 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
end
CFrame.identity = CFrame.new(0, 0, 0)
function CFrame.fromMatrix(p, x, y, z) z = z or x:Cross(y).Unit return CF(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z) end
function CFrame.lookAt(at, target, up)
	local z = (at - target).Unit
	local x = (up or V(0, 1, 0)):Cross(z)
	if x.Magnitude < 1e-5 then x = V(1, 0, 0):Cross(z) if x.Magnitude < 1e-5 then x = V(0, 0, 1):Cross(z) end end
	x = x.Unit
	return CFrame.fromMatrix(at, x, z:Cross(x), z)
end
function CFrame.lookAlong(at, dir, up) return CFrame.lookAt(at, at + dir, up) end
local function RX(r) local c, s = math.cos(r), math.sin(r) return CF(0, 0, 0, 1, 0, 0, 0, c, -s, 0, s, c) end
local function RY(r) local c, s = math.cos(r), math.sin(r) return CF(0, 0, 0, c, 0, s, 0, 1, 0, -s, 0, c) end
local function RZ(r) local c, s = math.cos(r), math.sin(r) return CF(0, 0, 0, c, -s, 0, s, c, 0, 0, 0, 1) end
function CFrame.Angles(x, y, z) return RX(x or 0) * RY(y or 0) * RZ(z or 0) end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromOrientation(x, y, z) return RY(y or 0) * RX(x or 0) * RZ(z or 0) end
CFrame.fromEulerAnglesYXZ = CFrame.fromOrientation
end

------------------------------------------------------------------ DOBLES
local V, C = Vector3.new, CFrame.new
local quitar = I.Destroy
function I:Destroy() -- como Roblox: avisa a lo de dentro y a lo suyo antes de irse
	for _, d in self:GetDescendants() do d.Destroying:Fire() end
	self.Destroying:Fire()
	quitar(self)
end
function I:GetPivot() return self.__props.Pivote or C() end
function I:PivotTo(cf) self.__props.Pivote = cf end
local function pieza(nombre, padre, talla, cf)
	local p = make("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Transparency = nombre, talla or V(1, 1, 1), cf or C(), Color3.new(1, 1, 1), 0
	p.Parent = padre
	return p
end
STUBS["shared/Talla"] = function()
	return { shape = function(padre, nombre, _, talla, cf, color)
		local p = pieza(nombre, padre, talla, cf)
		p.Color = color
		return p
	end }
end
local geodas = {}
STUBS["shared/GeodaModelo"] = function()
	local Geo = { RADIUS = 2.25, CRACKS = 6, LIGHT = Color3.fromRGB(120, 240, 255), ALTO_PEDESTAL = 1.62, ASIENTO = 2.55, BOCA = C(-0.75, 0.05, -0.95) }
	function Geo.part(padre, nombre, talla, cf, color) local p = pieza(nombre, padre, talla, cf) p.Color = color return p end
	function Geo.geoda(coleccion)
		local m = make("Model")
		m.Name = "Geoda"
		for _, n in { "Izquierda", "Derecha", "Dentro" } do
			local h = make("Model")
			h.Name, h.Parent = n, m
			for i = 1, 4 do pieza(if n == "Dentro" then "Nucleo" else "Roca", h, V(2, 2, 2), C(if n == "Izquierda" then 1 else -1, i - 2, 0)) end
		end
		m.__props.Coleccion, m.__props.Grietas, m.__props.Abierta = coleccion, 0, 0
		table.insert(geodas, m)
		return m
	end
	function Geo.pedestal() local m = make("Model") m.Name = "Pedestal" pieza("Tapa", m) return m end
	function Geo.broca(estilo) local m = make("Model") m.Name = "Broca_" .. estilo pieza("Hoja", m) return m end
	function Geo.girar(m, cf) m:PivotTo(cf) end
	function Geo.poner(g, cf) g:PivotTo(cf) end
	function Geo.grietas(g, n, k) g.__props.Grietas = math.max(g.__props.Grietas, n + (if (k or 0) > 0 then 1 else 0)) end
	function Geo.brillo() end
	function Geo.girarDentro() end
	function Geo.abrir(g, t) g.__props.Abierta = t end
	function Geo.esquirlas(_, n) local l = {} for i = 1, n do l[i] = pieza("Esquirla") end return l end
	return Geo
end
local actores, roto = {}, nil
STUBS["client/Controllers/EscenaRobot"] = function()
	return { new = function(id)
		assert(id ~= roto, "modelo roto a propósito")
		local a = { id = id, model = if type(id) == "table" and id.__props then id else make("Model"), flyer = false, posturas = 0 }
		pieza("Cuerpo", a.model)
		function a:place(cf, p) self.cf, self.p, self.posturas = cf, p, self.posturas + 1 end
		function a:light(k) self.luz = k end
		function a:eyes(m) self.ojos = m end
		table.insert(actores, a)
		return a
	end }
end
local mecas = {}
STUBS["shared/Mecha/MecaModelos"] = function()
	return {
		construir = function(def) local m = make("Model") m.Name = "Meca" pieza("Base", m) table.insert(mecas, { def = def, m = m, t = 0 }) return m end,
		postura = function(m, nombre, t) for _, x in mecas do if x.m == m then x.nombre, x.t = nombre, t end end end,
	}
end
STUBS["shared/BrainbotModels"] = function() return { build = function() return make("Model") end } end

-- Todo lo que suena, con su hora. CON_SESION = la versión nueva de SoundController; sin ella actúa el respaldo de GeodaSound.
CON_SESION = true
local sonado, motor, bajadas, sesiones, bucleMusica = {}, false, {}, {}, 1
local MUESTRAS = {}
STUBS["client/Controllers/SoundController"] = function()
	local Assets = load("shared/Config/Assets")
	local S = {}
	S.sfxOutput, S.musicOutput = make("SoundGroup"), make("SoundGroup")
	S.musicOutput.Volume = 1
	function S.hasSample(n) return MUESTRAS[n] == true or Assets.Sounds[n] ~= nil end
	function S.play(n)
		local def = Assets.Sounds[n]
		if not def and not MUESTRAS[n] then return false end
		table.insert(sonado, { n = n, t = clock })
		for _, capa in if def then def.layers else {} do -- como el de verdad: las capas con retraso ya no se pueden parar
			if capa.delay then task.delay(capa.delay, function() table.insert(sonado, { n = n .. "+", t = clock }) end) end
		end
		return true
	end
	function S.duck(s, nivel) table.insert(bajadas, { t = clock, hasta = clock + s, nivel = nivel or 0.35 }) end
	function S.setDrilling(on, _, quien) assert(quien == "geode", "el motor es el de la geoda") motor = on end
	S.nueva = function()
		local s = { viva = true }
		function s.play(n)
			if not s.viva then return false end
			table.insert(sonado, { n = n, t = clock, s = s })
			return true
		end
		function s.duck(seg, nivel) if s.viva then table.insert(bajadas, { t = clock, hasta = clock + seg, nivel = nivel, s = s }) end end
		function s.cortar() s.viva = false for i = #bajadas, 1, -1 do if bajadas[i].s == s then bajadas[i].hasta = clock end end end
		table.insert(sesiones, s)
		return s
	end
	S.sesion = S.nueva
	return S
end
local fogonazos, reducido, vibra = {}, false, 0
STUBS["client/Controllers/RockFeel"] = function()
	return {
		reducedMotion = function() return reducido end, reducedFlashes = function() return reducido end,
		tryFlash = function() if reducido then return false end table.insert(fogonazos, clock) return true end,
		haptic = function() vibra += 1 end,
	}
end
local teclas = {}
STUBS["client/Controllers/Controles"] = function()
	return {
		bind = function(nombre, _, hacer) local a = make("Folder") a.Name = nombre a.Parent = workspace teclas[a] = hacer return a end,
		pad = function() return MANDO == true end, label = function(k) return k.Name end, visible = function() return true end,
		busy = function() return false end, modal = function() end, window = function() end,
	}
end
for _, r in { "shared/Talla", "shared/GeodaModelo", "client/Controllers/EscenaRobot", "shared/Mecha/MecaModelos", "shared/BrainbotModels", "client/Controllers/SoundController", "client/Controllers/RockFeel", "client/Controllers/Controles" } do
	moduleFor(r)
end

local Sound = load("client/Controllers/SoundController")
local GeodaSound = load("client/Controllers/GeodaSound")
local Escena = load("client/Controllers/GeodaEscena")
local Carta = load("client/Controllers/GeodaCarta")
local Miners = load("shared/Config/Miners")
setScreen(Vector2.new(1280, 720))
local gui = newGui()

------------------------------------------------------------------ AYUDAS
local FPS = 1 / 30
local function pasar(s)
	local hasta = clock + s
	while clock < hasta - 1e-6 do
		advance(math.min(FPS, hasta - clock))
		services.RunService.PreRender:Fire(FPS)
		flush()
	end
end
local function recibo(r, extra)
	local x = { op = "a", capsule = 1, seen = false, pagado = 420, vale = false, plaza = false, results = { r } }
	for k, v in extra or {} do x[k] = v end
	return x
end
local COMUN = { kind = "miner", id = "Minibot", rarity = "C", chance = 12.4, new = true, where = "miners", cuantos = 1, minuto = 120 }
local RARO = { kind = "miner", id = "Topo", rarity = "R", chance = 1.2, new = false, where = "stored", cuantos = 3, swap = "Minibot", minuto = 1500 }
local LEYENDA = { kind = "miner", id = "ReyTopo", rarity = "L", chance = 0.33, forced = "L", new = true, where = "stored", cuantos = 1 }
local MECA = { kind = "meca", id = "geo_granate", chance = 0.33, seguro = false, new = true }
local VIEJOS = {
	{ kind = "boost", id = "speed", seconds = 60 }, { kind = "boost", id = "ores", nuts = 5 }, { kind = "combat", id = next(load("shared/Config/Brainbots").byId) },
	{ kind = "miner", id = "NoExiste", rarity = "C" }, { kind = "cosa_rara" },
}
local antesTeclas = #workspace.__children
local function abrir(o)
	o = o or {}
	table.clear(sonado) table.clear(bajadas) table.clear(sesiones) table.clear(fogonazos) table.clear(AVISOS) table.clear(actores) table.clear(mecas) table.clear(geodas)
	vibra = 0
	local capa = make("Frame")
	capa.Name, capa.Size = "Resultado", UDim2.fromScale(1, 1)
	capa.AbsoluteSize = SCREEN
	capa.Parent = gui
	local x = { capa = capa, visto = {}, cierre = {} }
	x.e = Escena.abrir(capa, {
		coleccion = o.coleccion or 1, corta = o.corta, recuperado = o.recuperado,
		alVer = function(r) table.insert(x.visto, { r = r, t = clock }) end,
		alCerrar = function(a) table.insert(x.cierre, a) end,
	})
	x.t0 = clock
	x.marco = capa:FindFirstChild("Escena")
	if x.marco then x.marco.AbsoluteSize = SCREEN end
	return x
end
local function cuantas(nombre)
	local n = 0
	for _, s in sonado do if string.find(s.n, nombre) then n += 1 end end
	return n
end
local function remates() -- cuántas veces ha cantado un premio
	local n = 0
	for _, s in sonado do if string.find(s.n, "^robot_") or s.n == "geoda_robot" or s.n == "geoda_meca" or s.n == "geoda_pose" or s.n == "geoda_mejora_1" then n += 1 end end
	return n
end
local function musicaBaja()
	for _, b in bajadas do if b.hasta > clock + 0.45 then return true end end
	return false
end
-- Nada vivo: ni bucle, ni teclas, ni piezas, ni motor, ni notas que lleguen después, ni música baja.
local function limpio(x, nombre)
	local antes = #sonado
	local fallos = {}
	if #services.RunService.PreRender.handlers > 0 then table.insert(fallos, "bucle") end
	if #x.capa.__children > 0 then table.insert(fallos, "piezas") end
	if #workspace.__children > antesTeclas then table.insert(fallos, "teclas") end
	if motor then table.insert(fallos, "motor") end
	if musicaBaja() then table.insert(fallos, "música baja") end
	for _, s in sesiones do if s.viva then table.insert(fallos, "sesión de sonido") end end
	if x.e.viva() then table.insert(fallos, "se cree viva") end
	pasar(9)
	if #sonado > antes then table.insert(fallos, (#sonado - antes) .. " notas tarde") end
	if motor then table.insert(fallos, "motor al rato") end
	check(nombre .. ": no queda nada vivo ni sonando", #fallos == 0, table.concat(fallos, ", "))
	x.capa:Destroy()
end
local function carta(x) return x.marco:FindFirstChild("GeodaCarta") end
local function textos(m)
	local l = {}
	for _, d in m:GetDescendants() do if (d:IsA("TextLabel")) and d.Text ~= "" and shown(d) then table.insert(l, d.Text) end end
	return table.concat(l, " | ")
end
local function boton(x, nombre) local c = carta(x) return c and c:FindFirstChild(nombre) end

------------------------------------------------------------------ ROBOT, PRIMERA VEZ
do
	local x = abrir()
	check("empieza taladrando, sin premio y sin tarjeta", x.e.viva() and #x.visto == 0 and not carta(x))
	pasar(0.3)
	check("la broca aún no toca: no suena la roca", cuantas("geoda_grieta") == 0 and not motor)
	x.e.resultado(recibo(COMUN), {}) -- llega antes del contacto
	pasar(0.25)
	check("al clavarse, arranca el motor", motor)
	pasar(1.05)
	check("común: 3 grietas, las de su rareza", cuantas("geoda_grieta") == 3 and geodas[1].__props.Grietas == 3, cuantas("geoda_grieta") .. "/" .. geodas[1].__props.Grietas)
	check("después contesta desde dentro y calla el motor", not motor and (cuantas("geoda_golpe") > 0 or cuantas("geoda_dentro") > 0))
	check("todavía no se ha cantado el premio", remates() == 0)
	while not carta(x) and clock - x.t0 < 12 do pasar(FPS) end
	local total = clock - x.t0
	check("la tarjeta sale en 3,5 a 5 s la primera vez", total > 3.4 and total < 5, string.format("%.2f s", total))
	check("el robot está en el pedestal", actores[1] and actores[1].id == "Minibot" and actores[1].cf.Position.Y > -3 and actores[1].cf.Position.Y < -1.5)
	check("la roca acaba abierta", geodas[1].__props.Abierta == 1)
	check("visto, una vez y con su recibo", #x.visto == 1 and x.visto[1].r.op == "a")
	check("una sola celebración y un solo fogonazo", remates() == 1 and #fogonazos == 1, remates() .. "/" .. #fogonazos)
	local t = textos(carta(x))
	check("la tarjeta dice qué es, qué gana y dónde está", string.find(t, "Minibot") and string.find(t, "COMÚN") and string.find(t, "¡NUEVO!") and string.find(t, "120 monedas por minuto") and string.find(t, "Ya trabaja en tu mina") and string.find(t, "Probabilidad: 12"), t)
	check("sin relevo hay un solo botón", boton(x, "Seguir") and not boton(x, "Segundo"))
	boton(x, "Seguir").Activated:Fire()
	check("el toque que venía de antes no cierra la tarjeta", #x.cierre == 0 and carta(x))
	pasar(0.5)
	boton(x, "Seguir").Activated:Fire()
	flush()
	check("SEGUIR cierra una vez", #x.cierre == 1 and x.cierre[1] == "seguir")
	limpio(x, "robot común")
end

------------------------------------------------------------------ EL RESULTADO TARDA
do
	local x = abrir()
	pasar(2)
	x.e.espera("Guardando tu geoda…")
	pasar(6)
	local a = x.marco:FindFirstChild("Aviso")
	check("8 s sin respuesta: sigue taladrando y lo explica", motor and a.Visible and a.Text == "Guardando tu geoda…" and cuantas("geoda_grieta") == 0 and not carta(x))
	x.e.resultado(recibo(RARO), {})
	check("al llegar se quita el aviso", not a.Visible)
	pasar(4)
	check("raro: 3 grietas, ni una de más, y tarjeta", Miners.byId.Topo.rarity == "R" and cuantas("geoda_grieta") == 3 and carta(x) ~= nil, string.format("rareza %s, grietas %d, tarjeta %s", Miners.byId.Topo.rarity, cuantas("geoda_grieta"), tostring(carta(x) ~= nil)))
	local t = textos(carta(x))
	check("repetido en el almacén: cuántos tiene y poner a trabajar", string.find(t, "Ya tienes 3") and string.find(t, "Te espera en el almacén") and string.find(t, "PONER A TRABAJAR") and not string.find(t, "NUEVO"), t)
	x.e.resultado(recibo(COMUN), {})
	pasar(0.5)
	check("un segundo resultado no hace nada", #x.visto == 1 and remates() == 1)
	boton(x, "Segundo").Activated:Fire()
	flush()
	check("PONER A TRABAJAR", #x.cierre == 1 and x.cierre[1] == "trabajar")
	limpio(x, "respuesta lenta")
end

------------------------------------------------------------------ NO SE HA COMPRADO
do
	local x = abrir()
	pasar(1)
	x.e.fallo("No se ha guardado. No has gastado nada.")
	local a = x.marco:FindFirstChild("Aviso")
	check("fallo: se lee el motivo y para el motor", a.Visible and string.find(a.Text, "No has gastado nada") and not motor)
	pasar(1)
	check("da tiempo a leerlo", #x.cierre == 0)
	pasar(3.5)
	check("y se cierra sola", #x.cierre == 1 and x.cierre[1] == "fallo" and #x.visto == 0 and remates() == 0)
	limpio(x, "fallo")
	x = abrir()
	pasar(1)
	x.e.fallo("No llega")
	pasar(0.5)
	x.e.saltar()
	flush()
	check("saltar el fallo lo cierra ya, una vez", #x.cierre == 1 and x.cierre[1] == "fallo")
	limpio(x, "fallo saltado")
end

------------------------------------------------------------------ SALTAR Y CORTAR EN CUALQUIER MOMENTO
for _, caso in { { "robot", COMUN, 5 }, { "legendario", LEYENDA, 5.6 }, { "meca", MECA, 7.6 } } do
	local saltos, cortes, malos = 0, 0, {}
	local t = 0.4
	while t < caso[3] do
		local x = abrir()
		x.e.resultado(recibo(caso[2]), {})
		pasar(t)
		local habia = carta(x) ~= nil
		x.e.saltar()
		pasar(0.05)
		local ya = carta(x) ~= nil
		pasar(0.5) -- lo que tarda en cantar la reserva (0,45 s el meca)
		if not habia and not (ya and carta(x) and #x.visto == 1 and remates() == 1 and not motor) then
			table.insert(malos, string.format("saltar a %.1f s: tarjeta %s, visto %d, remates %d", t, tostring(carta(x) ~= nil), #x.visto, remates()))
		end
		pasar(1)
		if remates() ~= 1 or #x.visto ~= 1 then table.insert(malos, string.format("a %.1f s celebra %d", t, remates())) end
		x.e.destruir()
		local antes = #sonado
		pasar(3)
		if #sonado > antes or motor or musicaBaja() or #services.RunService.PreRender.handlers > 0 or #x.capa.__children > 0 then
			table.insert(malos, string.format("tras saltar a %.1f s queda algo", t))
		end
		x.capa:Destroy()
		saltos += 1
		-- y lo mismo, pero cerrando de golpe sin saltar
		x = abrir()
		x.e.resultado(recibo(caso[2]), {})
		pasar(t)
		x.e.destruir()
		antes = #sonado
		local baja = musicaBaja()
		pasar(3)
		if #sonado > antes or motor or baja or #services.RunService.PreRender.handlers > 0 or #x.capa.__children > 0 or #x.cierre > 0 or #workspace.__children > antesTeclas then
			table.insert(malos, string.format("al destruir a %.1f s: %d notas tarde, baja %s, cierres %d", t, #sonado - antes, tostring(baja), #x.cierre))
		end
		x.capa:Destroy()
		cortes += 1
		t += 0.3
	end
	check(string.format("%s: %d saltos y %d cortes, una celebración y nada vivo", caso[1], saltos, cortes), #malos == 0, table.concat(malos, " / "))
end
do
	local x = abrir()
	pasar(0.1)
	x.e.saltar()
	check("el toque que abrió la geoda no la salta", x.marco:FindFirstChild("Saltar").Visible)
	pasar(0.6)
	x.e.saltar()
	local a = x.marco:FindFirstChild("Aviso")
	check("saltar sin respuesta: espera tranquila, sin inventar premio", not motor and a.Visible and not carta(x) and #x.visto == 0)
	pasar(3)
	check("sigue esperando", x.e.viva() and not carta(x) and remates() == 0)
	x.e.resultado(recibo(RARO), {})
	pasar(0.1)
	check("y al llegar sale directo el premio", carta(x) ~= nil and #x.visto == 1 and remates() == 1)
	pasar(1)
	x.e.saltar()
	flush()
	check("B con la tarjeta delante es SEGUIR", #x.cierre == 1 and x.cierre[1] == "seguir")
	limpio(x, "saltar antes de la respuesta")
	x = abrir()
	x.e.resultado(recibo(COMUN), {})
	pasar(1)
	x.marco:FindFirstChild("Tapa").Activated:Fire()
	pasar(0.1)
	check("un toque suelto no salta", not carta(x))
	x.marco:FindFirstChild("Tapa").Activated:Fire()
	pasar(0.1)
	check("tocar dos veces, sí", carta(x) ~= nil)
	x.e.destruir()
	x.capa:Destroy()
	x = abrir()
	x.e.resultado(recibo(COMUN), {})
	pasar(1)
	for accion, hacer in teclas do if accion.Parent then hacer() end end
	pasar(0.1)
	check("Espacio también salta", carta(x) ~= nil)
	x.capa:Destroy() -- la ventana entera desaparece
	flush()
	check("si se destruye la capa, la escena se apaga sola", not x.e.viva() and #services.RunService.PreRender.handlers == 0 and #x.cierre == 0)
end

------------------------------------------------------------------ RECUPERADO Y VERSIÓN CORTA
do
	local x = abrir({ recuperado = true })
	pasar(0.2)
	check("premio pendiente: no se taladra", not motor and cuantas("geoda_grieta") == 0 and cuantas("geoda_muerde") == 0)
	x.e.resultado(recibo(LEYENDA), {})
	pasar(0.1)
	check("premio pendiente: directo a la tarjeta, celebrado una vez", carta(x) ~= nil and #x.visto == 1 and remates() == 1 and cuantas("geoda_grieta") == 0)
	check("la garantía se dice", string.find(textos(carta(x)), "por garantía") ~= nil)
	pasar(1)
	x.e.destruir()
	check("destruir no llama a alCerrar", #x.cierre == 0)
	limpio(x, "recuperado")
	for _, caso in { { "robot", COMUN, 1.6, 2.7 }, { "legendario", LEYENDA, 1.6, 3 }, { "meca", MECA, 3.4, 4.9 } } do
		x = abrir({ corta = true })
		x.e.resultado(recibo(caso[2]), {})
		while not carta(x) and clock - x.t0 < 12 do pasar(FPS) end
		local s = clock - x.t0
		check(string.format("versión corta de %s: %.2f s", caso[1], s), s >= caso[3] and s <= caso[4] and remates() == 1 and #x.visto == 1)
		x.e.destruir()
		x.capa:Destroy()
	end
end

------------------------------------------------------------------ MECA
do
	local x = abrir({ coleccion = 1 })
	x.e.resultado(recibo(MECA), {})
	pasar(0.6)
	check("hasta la última grieta, nada distingue al meca", cuantas("geoda_ojos") == 0 and x.marco:FindFirstChild("Titulo").Text == "TALADRANDO")
	pasar(2.2)
	check("6 grietas y luego los ojos", cuantas("geoda_grieta") == 6 and cuantas("geoda_ojos") == 1, cuantas("geoda_grieta") .. "/" .. cuantas("geoda_ojos"))
	while not carta(x) and clock - x.t0 < 14 do pasar(FPS) end
	local s = clock - x.t0
	check(string.format("el meca dura unos 7 s (%.2f)", s), s > 6.3 and s < 7.8)
	check("tres golpes, un estallido y su música una vez", cuantas("geoda_golpe") == 3 and remates() == 1 and #fogonazos == 1, cuantas("geoda_golpe") .. "/" .. remates() .. "/" .. #fogonazos)
	check("se levanta con «revienta» hasta la guardia", #mecas == 1 and mecas[1].nombre == "revienta" and mecas[1].t > 0.99)
	check("la roca revienta: no se abre en mitades", geodas[1].__props.Abierta == 0)
	local t = textos(carta(x))
	check("la tarjeta del meca", string.find(t, "Puño Granate") and string.find(t, "MECA") and string.find(t, "Te espera en el hangar") and string.find(t, "IR AL HANGAR") and string.find(t, "Móntalo para picar"), t)
	pasar(0.5)
	boton(x, "Segundo").Activated:Fire()
	flush()
	check("IR AL HANGAR", x.cierre[1] == "hangar" and #x.cierre == 1)
	limpio(x, "meca")
end

------------------------------------------------------------------ RECIBOS ANTIGUOS Y MODELOS ROTOS
for i, r in VIEJOS do
	local x = abrir()
	x.e.resultado(recibo(r), {})
	pasar(5)
	if r.kind == "combat" then pasar(2) end
	local c = carta(x)
	check("recibo antiguo o desconocido " .. i .. ": " .. (c and c:FindFirstChild("Nombre").Text or "nada"), c ~= nil and #x.visto == 1 and remates() == 1 and #AVISOS == 0, table.concat(AVISOS, " / "))
	x.e.saltar()
	flush()
	check("  y se cierra", #x.cierre == 1)
	x.capa:Destroy()
end
do
	roto = "Minibot"
	local x = abrir()
	x.e.resultado(recibo(COMUN), {})
	pasar(0.2)
	check("si el modelo falla, el premio se enseña igual", carta(x) ~= nil and #x.visto == 1 and #AVISOS == 1)
	x.e.destruir()
	roto = nil
	limpio(x, "modelo roto")
end

------------------------------------------------------------------ MOVIMIENTO Y DESTELLOS REDUCIDOS
do
	reducido = true
	for _, caso in { { "robot", COMUN, 3 }, { "meca", MECA, 6 } } do
		local x = abrir()
		x.e.resultado(recibo(caso[2]), {})
		local vista = x.marco:FindFirstChild("Vista")
		local camaras, salto, peor = {}, 0, 0
		local antes = nil
		while not carta(x) and clock - x.t0 < 14 do
			pasar(FPS)
			local cf = vista.CurrentCamera.CFrame
			camaras[string.format("%.2f %.2f %.2f", cf.X, cf.Y, cf.Z)] = true
			local f = vista.ImageTransparency
			if antes then peor = math.max(peor, math.abs(f - antes)) end
			antes = f
		end
		local n = 0
		for _ in camaras do n += 1 end
		check(caso[1] .. " en calma: las mismas grietas y el mismo premio", cuantas("geoda_grieta") == caso[3] and carta(x) ~= nil and remates() == 1, string.format("grietas %d, tarjeta %s, remates %d", cuantas("geoda_grieta"), tostring(carta(x) ~= nil), remates()))
		check(caso[1] .. " en calma: sin fogonazo y con la cámara quieta (2 encuadres)", #fogonazos == 0 and n <= 2, #fogonazos .. "/" .. n)
		check(caso[1] .. " en calma: el cambio es un fundido", peor < 0.2, tostring(peor))
		x.e.destruir()
		limpio(x, caso[1] .. " en calma")
	end
	reducido = false
end

------------------------------------------------------------------ LA TARJETA EN LAS CINCO PANTALLAS
local function altoTexto(l)
	local _, _, w, h = rect(l)
	local t = l:FindFirstChildOfClass("UITextSizeConstraint")
	local max = if l.TextScaled then (t and t.MaxTextSize or 100) else l.TextSize
	local n = utf8.len(l.Text) or #l.Text
	local mejor = 0
	for filas = 1, if l.TextWrapped then 3 else 1 do
		mejor = math.max(mejor, math.min(max, h / filas / 1.05, w * filas * (if filas > 1 then 0.88 else 1) / (n * 0.56)))
	end
	return mejor
end
local function fuera(m) -- la luz de la sala (GeodaLuz) se sale a propósito para tapar toda la pantalla
	local l = {}
	for _, o in outside(m) do if not string.find(o, "^Noche") and not string.find(o, "^Suelo") and not string.find(o, "^Rueda") then table.insert(l, o) end end
	return l
end
for _, p in { { 1920, 1080 }, { 1280, 720 }, { 705, 338 }, { 568, 320 }, { 360, 696 }, { 480, 270 }, { 568, 244 }, { 360, 640 }, { 320, 480 } } do
	setScreen(Vector2.new(p[1], p[2]))
	local malos = {}
	for nombre, r in { raro = recibo(RARO, { plaza = true }), leyenda = recibo(LEYENDA), meca = recibo(MECA), arcoiris = recibo({ kind = "miner", id = "Corazon+A", rarity = "M", chance = 0.0002, forced = "L", new = true, where = "stored", swap = "Topo", minuto = 123456 }, { plaza = true }) } do
		local x = abrir()
		x.e.resultado(r, {})
		pasar(0.5)
		local s = x.marco:FindFirstChild("Saltar")
		local _, _, sw, sh = rect(s)
		if sh < 44 or sw < 100 then table.insert(malos, "SALTAR " .. sw .. "x" .. sh) end
		for _, o in fuera(x.marco) do table.insert(malos, nombre .. " taladrando se sale: " .. o) end
		x.e.saltar()
		pasar(0.5)
		local c = carta(x)
		for _, o in outside(c) do table.insert(malos, nombre .. " fuera: " .. o) end
		for _, o in overlapsIn(c) do table.insert(malos, nombre .. " pisa: " .. o) end
		for _, o in fuera(x.marco) do table.insert(malos, nombre .. " se sale: " .. o) end
		for _, d in c:GetDescendants() do
			if d:IsA("TextLabel") and d.Text ~= "" and shown(d) and altoTexto(d) < 12 then
				table.insert(malos, string.format("%s letra de %.1f en «%s»", nombre, altoTexto(d), d.Text))
			end
			if d:IsA("GuiButton") then
				local _, _, w, h = rect(d)
				if h < 44 or w < 120 then table.insert(malos, nombre .. " botón " .. w .. "x" .. h) end
			end
		end
		-- El premio cabe entero en el hueco: se proyectan sus esquinas con la cámara de verdad.
		pasar(1.2)
		local cf, vh = x.marco:FindFirstChild("Vista").CurrentCamera.CFrame, math.tan(math.rad(18))
		local cx, cy, cw, ch = rect(c)
		local ancho, alto = if nombre == "meca" then 3.6 else 1.9, if nombre == "meca" then 7.6 else 4
		for _, e in { { -ancho, 0 }, { ancho, 0 }, { -ancho, alto }, { ancho, alto } } do
			local q = cf:PointToObjectSpace(V(e[1], -2.55 + e[2], -0.5))
			local px = (0.5 + q.X / (-q.Z * vh * p[1] / p[2]) / 2) * p[1]
			local py = (0.5 - q.Y / (-q.Z * vh) / 2) * p[2]
			if px < -2 or py < -2 or px > p[1] + 2 or py > p[2] + 2 or (px > cx and px < cx + cw and py > cy and py < cy + ch) then
				table.insert(malos, string.format("%s tapado o fuera en %d,%d", nombre, px, py))
			end
		end
		x.e.destruir()
		x.capa:Destroy()
	end
	check(string.format("%dx%d: tarjeta entera, legible y sin tapar el premio", p[1], p[2]), #malos == 0, table.concat(malos, " / "))
end
setScreen(Vector2.new(1280, 720))
do
	MANDO = true
	local x = abrir()
	x.e.resultado(recibo(RARO), {})
	pasar(1)
	check("con mando, SALTAR ya está elegido y dice el botón de volver", services.GuiService.SelectedObject == x.marco:FindFirstChild("Saltar") and textOf(x.marco:FindFirstChild("Saltar")) == "SALTAR  ButtonB", textOf(x.marco:FindFirstChild("Saltar")))
	x.e.saltar()
	pasar(0.2)
	check("con mando empieza elegido SEGUIR", services.GuiService.SelectedObject == boton(x, "Seguir"))
	x.e.destruir()
	check("y al cerrar no queda nada elegido", services.GuiService.SelectedObject == nil)
	x.capa:Destroy()
	MANDO = false
end

------------------------------------------------------------------ SONIDO: GRABACIONES Y RESPALDO
do
	for _, n in { "geoda_contacto", "geoda_dentro", "geoda_punta", "geoda_robot", "geoda_meca" } do MUESTRAS[n] = true end
	local x = abrir()
	x.e.resultado(recibo(COMUN), {})
	pasar(5)
	local plan = Escena.tiempos(Carta.datos(recibo(COMUN)), false)
	local t = nil
	for _, s in sonado do if s.n == "geoda_robot" then t = s.t - x.t0 end end
	local abre = plan.contacto + plan.abre
	check("geoda_robot: su golpe (0,20 s) cae al abrirse la roca", t and math.abs(t + 0.2 - abre) < 0.09, tostring(t) .. " / " .. abre)
	check("y sustituye a la firma: un remate", remates() == 1 and cuantas("^robot_") == 0 and cuantas("geoda_dentro") == 1 and cuantas("geoda_punta") == 1)
	x.e.destruir() x.capa:Destroy()
	x = abrir()
	x.e.resultado(recibo(MECA), {})
	pasar(8)
	plan = Escena.tiempos(Carta.datos(recibo(MECA)), false)
	for _, s in sonado do if s.n == "geoda_meca" then t = s.t - x.t0 end end
	check("geoda_meca revienta con la roca, sin geoda_estallido encima", math.abs(t - plan.contacto - plan.abre) < 0.09 and cuantas("geoda_estallido") == 0 and remates() == 1, tostring(t))
	x.e.destruir() x.capa:Destroy()
	table.clear(MUESTRAS)

	-- El fallo de Codex: cerrar 45 ms después de la pose. Sin SoundController.sesion() actúa el respaldo.
	Sound.sesion = nil
	table.clear(sonado) table.clear(bajadas)
	local s = GeodaSound.nueva(false)
	s.motor(true)
	s.golpe(3)
	s.meca()
	advance(0.5)
	advance(0.045)
	local antes = #sonado
	s.parar()
	local baja = musicaBaja()
	for _ = 1, 40 do advance(0.1) end
	check("respaldo: al cerrar no llega ni una nota más", #sonado == antes and antes > 3, (#sonado - antes) .. " de " .. antes)
	check("respaldo: la música vuelve y el motor calla", not baja and not musicaBaja() and not motor and Sound.musicOutput.Volume == 1)
	table.clear(sonado)
	s = GeodaSound.nueva(false)
	s.robot("ReyTopo", 0.2)
	advance(0.3)
	s.callar()
	antes = #sonado
	s.robot("ReyTopo")
	for _ = 1, 40 do advance(0.1) end
	local firmas = {}
	for i = antes + 1, #sonado do firmas[sonado[i].n] = (firmas[sonado[i].n] or 0) + 1 end
	local doble = false
	for _, n in firmas do doble = doble or n > 1 end
	check("respaldo: saltar corta la firma y la canta entera una vez", #sonado > antes and not doble)
	s.parar()
	Sound.sesion = Sound.nueva
	s = GeodaSound.nueva(false)
	s.motor(true)
	for _ = 1, 125 do advance(0.1) end
	check("el motor olvidado se para solo", not motor)
	s.motor(true)
	local otra = GeodaSound.nueva(false)
	otra.motor(true)
	s.parar()
	check("cerrar una apertura vieja no apaga la nueva", motor)
	otra.parar()
	check("y la nueva se apaga al cerrar", not motor)
end

print(string.format("%d bien, %d mal", passed, failed))
if failed > 0 then error("hay pruebas en rojo") end
