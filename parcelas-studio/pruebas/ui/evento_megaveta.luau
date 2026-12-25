-- La Megaveta a la vista (EventoController): columna de luz, aro, cartel y raíces. Código real con el doble de interfaz.
-- josemi, 25-12: «visible desde el camino y jugable también a solas […] duración clara […] Evita spam». Y para todos los
-- lotes: control del coste en móvil y ningún botón fijo más sobre el HUD.
-- Qué NO comprueba: el dibujo real de la luz, el sonido, ni cómo queda el cartel sobre la roca de verdad.
IS.BillboardGui = { LayerCollector = true }
V3.__div = V3.__div or function(a, b) -- la usa GeodaModelo, que Minerales carga desde PicarEventos
	if type(b) == "number" then
		return Vector3.new(a.X / b, a.Y / b, a.Z / b)
	end
	return Vector3.new(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
C3.ToHex = function(c) return string.format("%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
local AHORA = 100000
workspace.GetServerTimeNow = function() return AHORA + clock end
os = setmetatable({ clock = function() return clock end }, { __index = os })
function I:RemoveTag(tag)
	self.__tags[tag] = nil
	if tagged[tag] then
		tagged[tag][self] = nil
	end
end

local fx = {}
local function ponFx() -- el módulo del lote 5, cuando está
	STUBS["client/Controllers/Fx"] = function()
		return {
			lanza = function(name, where, o) table.insert(fx, { name = name, where = where, o = o or {} }) return true end,
			aura = function(name, part)
				local a = { name = name, part = part, viva = true }
				table.insert(fx, a)
				return { quita = function() a.viva = false end, fuerza = function() end, color = function() end }
			end,
		}
	end
	moduleFor("client/Controllers/Fx")
end

local Enganche = load("shared/Config/Enganche")
local Fields = load("shared/Config/Fields")
local RockFeel = load("client/Controllers/RockFeel")
local M = Enganche.MEGAVETA
local calidad = 3
RockFeel.tier = function() return calidad end

local public, root
local function personaje(at)
	local character = make("Model")
	root = make("Part")
	root.Name, root.Position = "HumanoidRootPart", at
	root.Parent = character
	character.Parent = workspace
	player.Character = character
end
local PLAZA = M.POSITION + Vector3.new(0, 3, -17) -- al lado de la roca
local CAMINO = Vector3.new(0, 6, 62) -- donde se aparece, a 92 studs
local MINA = Fields[1].center + Vector3.new(0, 3, 0)

local Controller
local function arranca(o) -- un cliente recién entrado
	o = o or {}
	for _, c in workspace:GetChildren() do
		c.Parent = nil
	end
	for tag in tagged do
		tagged[tag] = nil
	end
	delayed, sounds, fx = {}, {}, {}
	rawset(player, "__attrChanged", {}) -- las conexiones del cliente anterior se van con él
	cache["client/Controllers/EventoController"] = nil
	local old = replicated:FindFirstChild("Megaveta")
	if old then
		old.Parent = nil
	end
	for _, name in { "MegavetaParte", "MegavetaYa", "MegavetaVolver", "MegavetaRaices", "ReducedMotion", "ReducedFlashes" } do
		player:SetAttribute(name, nil)
	end
	player:SetAttribute("PremiosListo", if o.nuevo then false else true)
	public = make("Folder")
	public.Name = "Megaveta"
	public:SetAttribute("Estado", o.estado or "espera")
	public:SetAttribute("Gente", 0)
	public:SetAttribute("Rotas", 0)
	public:SetAttribute("Proxima", AHORA + clock + (o.falta or 300))
	public.Parent = replicated
	personaje(o.at or PLAZA)
	player:SetAttribute("MegavetaRaices", o.raices)
	Controller = load("client/Controllers/EventoController")
	Controller.start()
end
local function aviso(falta)
	public:SetAttribute("Proxima", AHORA + clock + (falta or M.WARN))
	public:SetAttribute("Estado", "aviso")
end
local rock
local function sale()
	rock = make("Part")
	rock.Name, rock.Position, rock.Size = "Rock", M.POSITION + Vector3.new(0, 13, 0), Vector3.new(12, 26, 12)
	rock:SetAttribute("Megaveta", true)
	rock:SetAttribute("Radius", 11.5)
	rock:SetAttribute("Height", 33)
	local health = make("BillboardGui")
	health.Name, health.Parent = "Health", rock
	rock.Parent = workspace
	public:SetAttribute("Gente", 0)
	public:SetAttribute("HP", 100)
	public:SetAttribute("MaxHP", 100)
	public:SetAttribute("Fin", AHORA + clock + M.LIMIT)
	public:SetAttribute("Estado", "activa")
end
local function acaba(rota) -- todo cambia en el mismo instante: «rota» puede llegar con tu parte ya borrada
	player:SetAttribute("MegavetaParte", nil)
	player:SetAttribute("MegavetaRaices", nil)
	if rota then
		public:SetAttribute("Rotas", public:GetAttribute("Rotas") + 1)
	end
	rock.Parent = nil
	public:SetAttribute("Proxima", AHORA + clock + M.EVERY)
	public:SetAttribute("Estado", "espera")
end
local function roca(zona, at, alto)
	local part = make("Part")
	part.Name, part.Position, part.Size = "Rock", at, Vector3.new(3, 2, 3)
	part:SetAttribute("FieldId", zona)
	part:SetAttribute("Height", alto or 4)
	part.Parent = workspace
	part:AddTag("Rock")
	return part
end
local function raiz(zona, at)
	local part = roca(zona, at)
	part:SetAttribute("Raiz", true)
	part:AddTag("RaizMegaveta")
	return part
end

------------------------------------------------------------------ LO QUE SE VE
local function mia() return workspace:FindFirstChild("EventoMegaveta") end
local function todo(className)
	local list = {}
	for _, d in mia() and mia():GetDescendants() or {} do
		if d.ClassName == className then
			table.insert(list, d)
		end
	end
	return list
end
local function luces(name) -- haces encendidos con ese nombre
	local list = {}
	for _, d in todo("Beam") do
		if d.Enabled and d.Name == name then
			table.insert(list, d)
		end
	end
	return list
end
local function cartel(name)
	for _, d in todo("BillboardGui") do
		if d.Name == name then
			return d.Enabled and d or nil
		end
	end
	return nil
end
local function textos(gui)
	local list = {}
	for _, d in gui and gui:GetDescendants() or {} do
		if d.ClassName == "TextLabel" and d.Text ~= "" and shown(d) then
			table.insert(list, d.Text)
		end
	end
	return table.concat(list, " | ")
end
local function dice(gui, texto)
	return string.find(textos(gui), texto, 1, true) ~= nil
end
local function suena(name)
	local n = 0
	for _, s in sounds do
		if s == name then n += 1 end
	end
	return n
end
local function efecto(name)
	local n, last = 0, nil
	for _, e in fx do
		if e.name == name then
			n += 1
			last = e
		end
	end
	return n, last
end
local function encendido() -- algo mío a la vista
	return #luces("Columna") + #luces("Raiz") > 0 or cartel("Cartel") ~= nil or cartel("Lejos") ~= nil or cartel("Raiz") ~= nil or (mia() and mia():FindFirstChild("Aro") ~= nil) or false
end

print("Sin suceso")
arranca()
advance(5)
check("no crea nada hasta el primer aviso", mia() == nil)
check("ni deja nada repasando", #delayed == 0, tostring(#delayed))

print("Aviso")
aviso()
advance(0.5)
local columna = luces("Columna")[1]
check("sale la columna de luz", columna ~= nil)
local abajo, arriba = columna.Attachment0.WorldPosition, columna.Attachment1.WorldPosition
check("nace en el sitio de la Megaveta", abajo.X == M.POSITION.X and abajo.Z == M.POSITION.Z and arriba.X == abajo.X and arriba.Z == abajo.Z)
check("y pasa de largo la roca (35) y el árbol (42)", arriba.Y >= 100 and abajo.Y <= 35, tostring(arriba.Y))
local aro = mia():FindFirstChild("Aro")
check("un aro en el suelo enseña dónde va a salir", aro ~= nil and aro.Size.Y / 2 >= 11.5 and aro.Size.Y / 2 <= 16, aro and tostring(aro.Size.Y / 2))
for _, part in { mia(), aro } do
	check(part.Name .. ": no choca, no se toca y no estorba al apuntar", part.Anchored == true and part.CanCollide == false and part.CanTouch == false and part.CanQuery == false)
end
check("el cartel dice cuánto falta", dice(cartel("Cartel"), "0:4"), textos(cartel("Cartel")))
check("suena el aviso, una vez", suena("megaveta_aviso") == 1)
advance(20)
check("la cuenta baja", dice(cartel("Cartel"), "0:2"), textos(cartel("Cartel")))
check("y no vuelve a sonar", suena("megaveta_aviso") == 1)

print("Activa, al lado")
sale()
advance(0.5)
check("la columna sigue y el aro se va", #luces("Columna") >= 1 and mia():FindFirstChild("Aro") == nil)
local c = cartel("Cartel")
check("dice el tiempo que queda", dice(c, "2:29"), textos(c))
check("y la vida", dice(c, "Vida 100 %"), textos(c))
check("sin aportar todavía, dice qué hacer", dice(c, "Pica para ganar premio"), textos(c))
check("no repite la etiqueta de vida de la roca", rock.Health.Enabled == false)
player:SetAttribute("MegavetaParte", 60)
public:SetAttribute("HP", 73)
public:SetAttribute("Gente", 4)
advance(0.3)
check("tu premio", dice(c, "Tu premio 60 %"), textos(c))
check("la vida y cuántos sois", dice(c, "Vida 73 %") and dice(c, "sois 4"), textos(c))
public:SetAttribute("Gente", 1)
player:SetAttribute("MegavetaParte", 100)
advance(0.3)
check("a solas no dice «sois 1»", not dice(c, "sois"), textos(c))
check("premio completo", dice(c, "¡Premio completo!"), textos(c))
player:SetAttribute("MegavetaParte", nil)
player:SetAttribute("MegavetaYa", true)
advance(0.3)
check("si ya la cobraste en otro servidor, lo dice", dice(c, "Ya cobraste esta"), textos(c))
local pie = c.Parent.WorldPosition
check("el cartel queda a la altura de los ojos y se ve a través de la roca", pie.X == 0 and pie.Z == -30 and pie.Y > 5 and pie.Y < 14 and c.AlwaysOnTop == true, tostring(pie.Y))
check("no se adelanta hacia la cámara: en primera persona quedaría detrás de ella", c.StudsOffset == nil or c.StudsOffset.Z == 0)

print("Desde el camino")
player:SetAttribute("MegavetaYa", nil)
root.Position = CAMINO
advance(0.3)
check("de lejos, un cartel corto con el tiempo", cartel("Cartel") == nil and dice(cartel("Lejos"), "MEGAVETA") and dice(cartel("Lejos"), "2:2"), textos(cartel("Lejos")))
check("en un móvil se pisaría con la etiqueta de la roca: sigue apagada", rock.Health.Enabled == false)
root.Position = MINA
advance(0.3)
check("dentro de una mina no se ve a través de la montaña", cartel("Lejos") == nil and cartel("Cartel") == nil)
check("sin cartel mío, la roca recupera su etiqueta", rock.Health.Enabled == true)
root.Position = CAMINO
advance(0.3)
player.Character.Parent = nil
player.Character = nil
advance(0.3)
check("sin personaje no falla", #luces("Columna") >= 1 and cartel("Lejos") == nil)
personaje(PLAZA)
acaba(true)
advance(0.5)
check("al acabar no queda nada a la vista", not encendido())
check("ni nada repasando", #delayed == 0, tostring(#delayed))
check("suena al romperse, una vez", suena("megaveta_rota") == 1)

print("Quien empieza a jugar")
arranca({ nuevo = true, at = CAMINO })
aviso()
advance(0.5)
check("ve la columna, pero ni cartel ni sonido hasta tener su primer taladro", #luces("Columna") >= 1 and cartel("Lejos") == nil and suena("megaveta_aviso") == 0)
sale()
root.Position = PLAZA
advance(0.3)
check("si va a la plaza, el cartel sí", cartel("Cartel") ~= nil)
root.Position = MINA
raiz(1, MINA + Vector3.new(10, 0, 0))
advance(0.3)
check("en su mina no se le cruza una raíz con la guía", #luces("Raiz") == 0 and cartel("Raiz") == nil)

print("Raíces")
arranca({ at = MINA })
aviso()
sale()
advance(0.3)
check("sin raíces no hay marcas", #luces("Raiz") == 0)
local cerca = raiz(1, MINA + Vector3.new(12, 0, 0))
local media = raiz(1, MINA + Vector3.new(0, -12, 30))
local otra = raiz(2, MINA + Vector3.new(0, 0, -20)) -- de la mina de al lado, aunque esté cerca
advance(0.3)
check("se señalan las de mi mina, no las de otra", #luces("Raiz") == 2, tostring(#luces("Raiz")))
local lejos = raiz(1, MINA + Vector3.new(0, 0, 130))
advance(0.3)
check("ni una de mi mina que esté lejísimos", #luces("Raiz") == 2, tostring(#luces("Raiz")))
lejos:RemoveTag("RaizMegaveta")
local r = cartel("Raiz")
check("el cartel va en la más cercana", r ~= nil and r.Parent.WorldPosition.X == cerca.Position.X and r.Parent.WorldPosition.Y > cerca.Position.Y + 4, textos(r))
check("y dice para qué sirve", dice(r, "RAÍZ") and dice(r, "Rómpela"), textos(r))
player:SetAttribute("MegavetaParte", 45)
advance(0.3)
check("con premio ganado, lo enseña", dice(r, "Tu premio 45 %"), textos(r))
for _, haz in luces("Raiz") do
	local alto = haz.Attachment1.WorldPosition.Y - haz.Attachment0.WorldPosition.Y
	check("la luz de la raíz cabe en la cueva", alto > 4 and alto <= 10, tostring(alto))
end
for _, part in { cerca, media, otra, rock } do
	local mios = 0
	for _, d in part:GetDescendants() do
		if d.Name ~= "Health" then mios += 1 end
	end
	check("no cuelga nada de la roca", mios == 0, tostring(mios))
end
raiz(1, MINA + Vector3.new(-20, 0, 0))
raiz(1, MINA + Vector3.new(-25, 0, 0))
advance(0.3)
check("tres a la vez, como mucho", #luces("Raiz") == 3, tostring(#luces("Raiz")))
calidad = 1
advance(0.3)
check("en un móvil justo, solo la más cercana", #luces("Raiz") == 1 and cartel("Raiz") ~= nil, tostring(#luces("Raiz")))
calidad = 3
root.Position = MINA - Vector3.new(0, 72, 0) -- capa 6: más honda de lo que mira Zonas.at
advance(0.3)
check("en la capa más honda también se señalan, y no sale el cartel lejano", #luces("Raiz") == 3 and cartel("Lejos") == nil, tostring(#luces("Raiz")))
root.Position = MINA
cerca:RemoveTag("RaizMegaveta")
advance(0.3)
check("al romperla, la marca pasa a otra", cartel("Raiz") ~= nil and cartel("Raiz").Parent.WorldPosition.X ~= cerca.Position.X)
player:SetAttribute("MegavetaRaices", 1)
check("romper una raíz tuya suena", suena("megaveta_raiz") == 1)
player:SetAttribute("MegavetaRaices", 2)
check("y la siguiente también", suena("megaveta_raiz") == 2)
root.Position = CAMINO
advance(0.3)
check("fuera de la mina no se señalan", #luces("Raiz") == 0 and cartel("Raiz") == nil)
acaba(false)
advance(0.5)
check("si se va sin romperse, no suena a rota y no queda nada", suena("megaveta_rota") == 0 and not encendido())

print("Efectos del lote 5")
check("sin su módulo no pasa nada", #fx == 0)
ponFx()
arranca()
aviso()
sale()
advance(0.5)
local _, aura = efecto("cristal")
check("al salir, una onda en el suelo", efecto("onda") == 1)
check("y destellos alrededor, en una pieza mía y no en la roca", aura ~= nil and aura.viva and aura.part == mia())
check("suena al salir", suena("megaveta_sale") == 1)
player:SetAttribute("MegavetaParte", 50)
advance(0.3)
acaba(true)
advance(0.5)
local fiestas, fiesta = efecto("fiesta")
check("al romperse, fiesta, y es tuya si has ayudado", fiestas == 1 and fiesta.o.mio == true)
check("los destellos se apagan", aura.viva == false)

print("Entrar a mitad")
arranca({ estado = "aviso", falta = 20, at = PLAZA })
advance(0.5)
check("lo ve sin que le suene un aviso que ya pasó", #luces("Columna") >= 1 and suena("megaveta_aviso") == 0)
sale()
arranca({ estado = "activa" })
advance(0.5)
check("con ella fuera, tampoco suena ni hace efectos", suena("megaveta_sale") == 0 and efecto("onda") == 0)

player:SetAttribute("MegavetaRaices", 2) -- vuelve a entrar y el servidor le recuerda las que rompió
check("ni celebra las raíces que ya había roto", suena("megaveta_raiz") == 0 and efecto("rastro") == 0)
player:SetAttribute("MegavetaRaices", 3)
check("la que rompa ahora sí, con luces que suben", suena("megaveta_raiz") == 1 and efecto("rastro") == 1)
arranca({ estado = "activa", raices = 1 }) -- o la cuenta ya estaba puesta cuando arranca su pantalla
player:SetAttribute("MegavetaRaices", 2)
check("y si la cuenta llegó antes que el cliente, tampoco se pierde", suena("megaveta_raiz") == 1)

print("Memoria: diez sucesos seguidos")
arranca()
local tras = nil
for i = 1, 10 do
	aviso()
	advance(1)
	sale()
	raiz(1, MINA)
	root.Position = if i % 2 == 0 then MINA else PLAZA
	advance(2)
	acaba(true)
	advance(1)
	for _, part in workspace:GetChildren() do
		if part:HasTag("RaizMegaveta") then
			part:RemoveTag("RaizMegaveta")
			part.Parent = nil
		end
	end
	local n = 0 -- todo lo mío que haya en el mundo, no solo la primera pieza
	for _, item in workspace:GetChildren() do
		if item.Name == "EventoMegaveta" then
			n += 1 + #item:GetDescendants()
		end
	end
	if i == 2 then
		tras = n
	elseif i > 2 and n ~= tras then
		check("no crece", false, i .. ": " .. n .. " y eran " .. tras)
	end
end
check("todo se crea una vez y se reutiliza", tras ~= nil and tras < 90, tostring(tras))
check("cinco haces y tres carteles en total", #todo("Beam") <= 5 and #todo("BillboardGui") <= 3, #todo("Beam") .. " y " .. #todo("BillboardGui"))

print("Mundo sin Megaveta")
replicated:FindFirstChild("Megaveta").Parent = nil
cache["client/Controllers/EventoController"] = nil
local espera = replicated.WaitForChild
rawset(replicated, "WaitForChild", function(self, name) return self:FindFirstChild(name) end)
check("no falla", pcall(function() load("client/Controllers/EventoController").start() end))
rawset(replicated, "WaitForChild", nil)

------------------------------------------------------------------ PANTALLAS
for _, size in { { "móvil pequeño", 640, 360 }, { "móvil", 812, 375 }, { "tableta", 1180, 820 }, { "PC", 1920, 1080 } } do
	print("Pantalla: " .. size[1])
	arranca()
	setScreen(Vector2.new(size[2], size[3]))
	local vistos = {}
	local function mira(gui, nombre)
		if not gui then
			check(nombre .. ": está", false)
			return
		end
		local card = gui:FindFirstChildWhichIsA("GuiObject")
		local hoja = make("ScreenGui") -- se mide suelta: las medidas del doble acaban en un ScreenGui
		card.Parent = hoja
		local scale = card:FindFirstChildOfClass("UIScale").Scale
		check(nombre .. ": el lienzo mide lo que la caja", math.abs(gui.Size.X.Offset - card.Size.X.Offset * scale) <= 1 and math.abs(gui.Size.Y.Offset - card.Size.Y.Offset * scale) <= 1)
		check(nombre .. ": no tapa media pantalla", gui.Size.X.Offset <= size[2] * 0.31 and gui.Size.Y.Offset <= size[3] * 0.24, gui.Size.X.Offset .. "x" .. gui.Size.Y.Offset)
		check(nombre .. ": nada se pisa ni se sale", #overlapsIn(card) == 0 and #outside(card) == 0, table.concat(overlapsIn(card), ", ") .. table.concat(outside(card), ", "))
		for _, d in card:GetDescendants() do
			if d.ClassName == "TextLabel" and d.Text ~= "" and shown(d) then
				local limit = d:FindFirstChildOfClass("UITextSizeConstraint")
				local _, _, w, h = rect(d)
				local letras = (utf8.len(d.Text) or #d.Text) * 0.56 -- ancho medio de una letra
				-- TextScaled encoge hasta caber: ahí lo que puede fallar es que quede pequeño.
				local px = if d.TextScaled then math.min(limit.MaxTextSize, h, w / letras) else d.TextSize
				if px * scale < 12 then
					check(nombre .. ": «" .. d.Text .. "» se lee", false, string.format("%.1f px", px * scale))
				end
				if letras * px > w + 1 then
					check(nombre .. ": «" .. d.Text .. "» cabe", false, string.format("%.0f en %.0f", letras * px, w))
				end
				vistos[d.Text] = true
			end
		end
		card.Parent = gui
	end
	aviso()
	advance(0.3)
	mira(cartel("Cartel"), "aviso")
	root.Position = CAMINO
	advance(0.3)
	mira(cartel("Lejos"), "aviso de lejos")
	root.Position = PLAZA
	sale()
	public:SetAttribute("Gente", 12)
	for _, parte in { 0, 40, 100 } do
		player:SetAttribute("MegavetaParte", parte)
		advance(0.3)
		mira(cartel("Cartel"), "activa " .. parte)
	end
	player:SetAttribute("MegavetaYa", true)
	advance(0.3)
	mira(cartel("Cartel"), "ya cobrada")
	root.Position = CAMINO
	advance(0.3)
	mira(cartel("Lejos"), "de lejos")
	root.Position = MINA
	raiz(1, MINA + Vector3.new(8, 0, 0))
	for _, parte in { false, 100 } do
		player:SetAttribute("MegavetaYa", nil)
		player:SetAttribute("MegavetaParte", parte or nil)
		advance(0.3)
		mira(cartel("Raiz"), "raíz")
	end
	player:SetAttribute("MegavetaYa", true)
	advance(0.3)
	mira(cartel("Raiz"), "raíz ya cobrada")
	check("textos vistos", next(vistos) ~= nil)
end

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
