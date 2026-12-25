-- Ventana de geodas (GeodaPanel + GachaController) con el código real: qué se lee antes de pagar, que nada se
-- pise, se salga ni quede pequeño en ninguna pantalla, y la compra segura contra un servidor de mentira que
-- pierde respuestas, se cuelga, cambia el precio o no puede guardar.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local esperaCruda = task.wait
task.wait = function(t) -- task.wait() sin número es «un fotograma»
	esperaCruda(t or 0.1)
	return t or 0.1
end
local avisosDeFallo = {}
warn = function(...) table.insert(avisosDeFallo, table.concat({ tostring((...)), tostring(select(2, ...)) }, " ")) end

------------------------------------------------------------------ DOBLES QUE FALTAN
local numero = 0
services.HttpService = { GenerateGUID = function() numero += 1 return "op-" .. numero end }
services.ProximityPromptService = { PromptTriggered = newSignal() }
local intro, viajes, toasts, hangar = false, {}, {}, 0
STUBS["client/Controllers/IntroController"] = function() return { isRunning = function() return intro end } end
STUBS["client/Controllers/HangarController"] = function() return { abrir = function(desde, pestana) hangar += 1 toasts.hangar = tostring(desde) .. "/" .. tostring(pestana) return hangar >= 3 end } end
STUBS["client/Controllers/HudController"] = function() return { goFromGuide = function(a) table.insert(viajes, a) end } end
STUBS["client/Controllers/Toasts"] = function() return { show = function(t) table.insert(toasts, t) end } end
STUBS["shared/GeodaModelo"] = function() return { geoda = function() local m = make("Model") make("Part").Parent = m return m end } end
STUBS["shared/Mecha/MecaModelos"] = function() return { construir = function() local m = make("Model") make("Part").Parent = m return m end } end

-- La escena de mentira: apunta lo que le cuentan. `rota` = falla al abrirse o al recibir el premio.
local escenas, rota = {}, nil
STUBS["client/Controllers/GeodaEscena"] = function()
	return { abrir = function(capa, o)
		assert(rota ~= "abrir", "escena rota a propósito")
		local e = { o = o, capa = capa, viva = true, esperas = {}, orden = {} }
		table.insert(escenas, e)
		return {
			resultado = function(recibo, estado)
				assert(rota ~= "resultado", "escena rota a propósito")
				e.recibo, e.estado = recibo, estado
				table.insert(e.orden, "resultado")
				o.alVer(recibo)
			end,
			fallo = function(texto) e.fallo = texto table.insert(e.orden, "fallo") e.viva = false o.alCerrar("fallo") end,
			espera = function(texto) table.insert(e.esperas, texto) end,
			saltar = function() e.saltos = (e.saltos or 0) + 1 end,
			viva = function() return e.viva end,
			destruir = function() e.viva, e.destruida = false, true end,
		}
	end }
end
for _, ruta in { "IntroController", "HudController", "Toasts", "GeodaEscena" } do moduleFor("client/Controllers/" .. ruta) end
moduleFor("shared/GeodaModelo")
moduleFor("shared/Mecha/MecaModelos")

local Gacha = load("shared/Config/Gacha")
local GeodaMecas = load("shared/Config/GeodaMecas")
local Miners = load("shared/Config/Miners")

------------------------------------------------------------------ SERVIDOR DE MENTIRA (INTERFAZ, apartado 2)
local srv
local function nuevoServidor(o)
	srv = {
		coins = 1000, tickets = 0, serial = 4, etapa = 1, precio = 420, abiertas = { true, false, false }, mecas = {}, sinMeca = 13,
		recibos = {}, pendiente = nil, cobros = 0, firma = "f1", premio = nil, plaza = false, dentro = 0, huecos = 1, cargado = true,
		llamadas = {}, vistas = {}, fallos = {}, -- fallos: qué hace cada Roll que llega, en orden
	}
	for k, v in o or {} do srv[k] = v end
	return srv
end
local function estadoDe()
	local s = srv
	local geodes = {}
	for i = 1, 3 do
		local quedan, total = {}, 0
		for _, def in GeodaMecas.LISTA do
			if def.coleccion == i then
				total += 1
				if not s.mecas[def.id] then table.insert(quedan, def.id) end
			end
		end
		local elegible = #quedan > 0 and not s.forced -- como Gacha.geode: con robot seguro no puede salir un meca
		local seguro = elegible and s.sinMeca >= 49
		local meca = if not elegible then 0 elseif seguro then 100 else 1
		local miner = 100 - meca
		local odds = {}
		for clave, n in if s.forced == "E" then { C = 0, PC = 0, R = 0, E = 98.9, L = 1, M = 0.1 } else { C = 50, PC = 30, R = 14, E = 4.9, L = 1, M = 0.1 } do odds[clave] = n * miner / 100 end
		geodes[i] = { miner = miner, meca = meca, odds = odds, forced = s.forced, seguro = seguro, elegible = elegible, faltan = 50 - s.sinMeca, mecas = quedan, total = total, propios = total - #quedan }
	end
	return {
		coins = s.coins, tickets = s.tickets, serial = s.serial, etapa = s.etapa, precio = s.precio, precioNormal = s.precio, descuento = s.descuento,
		precioSiguiente = s.siguiente, unlocked = table.clone(s.abiertas), geodes = geodes, firmas = { s.firma .. 1, s.firma .. 2, s.firma .. 3 },
		luck = 1.2, luckParts = { { name = "Taladro", mult = 1.2 } }, usualOdds = {}, mutations = { [""] = 98, G = 1.8, A = 0.2 }, sinceE = 3, sinceL = 20,
		sinMeca = s.sinMeca, pity = { E = if s.forced then 1 else 47, L = 380, meca = math.max(1, 50 - s.sinMeca) }, mecas = table.clone(s.mecas), plaza = s.plaza,
		equipo = { dentro = s.dentro, huecos = s.huecos, almacen = 0 }, pending = s.pendiente, guardando = s.guardando, guarda = true, dex = 2, dexOwned = { Minibot = true, ["Topo+G"] = true },
	}
end
local function atender(accion, arg)
	local s = srv
	if not s.cargado then return false end
	if accion == "Info" then return true, "", { estado = estadoDe() } end
	if accion == "Seen" then
		table.insert(s.vistas, arg)
		if s.pendiente and s.pendiente.op == arg then s.pendiente = nil end
		return true
	end
	local function no(motivo, texto, extra)
		local info = { motivo = motivo, estado = estadoDe() }
		for k, v in extra or {} do info[k] = v end
		return false, texto, info
	end
	if s.recibos[arg.op] then return true, "", { estado = estadoDe(), recibo = s.recibos[arg.op] } end
	if s.pendiente then return no("pendiente", "Tienes un premio sin ver") end
	if not s.abiertas[arg.capsule] then return no("region", "Esa geoda aún está cerrada") end
	if s.guardando and s.guardando.op ~= arg.op then return no("incierto", "Tu geoda se está guardando") end
	if s.guardando and not s.lento then s.coins += s.precio end -- el saldo ya estaba apartado: que no estorbe a las cuentas de abajo
	if arg.precio ~= s.precio then return no("precio", "El precio ha cambiado", { precio = s.precio }) end
	if arg.firma ~= s.firma .. arg.capsule then return no("oferta", "Las probabilidades han cambiado") end
	if arg.tickets and s.tickets < 1 then return no("vales", "No tienes vales") end
	if not arg.tickets and s.coins < s.precio then return no("monedas", "Te faltan monedas", { falta = s.precio - s.coins }) end
	if s.lento then -- el almacén no contesta: apartado, sin entregar
		if not s.guardando then
			s.guardando = { op = arg.op, capsule = arg.capsule }
			if arg.tickets then s.tickets -= 1 else s.coins -= s.precio end
			s.cobros += 1
		end
		return no("incierto", "Tu geoda se está guardando")
	end
	if s.noGuarda then return no("guardado", "No se ha podido guardar. No se ha cobrado nada") end
	if s.guardando then
		s.coins -= s.precio
		s.guardando = nil
	else
		if arg.tickets then s.tickets -= 1 else s.coins -= s.precio end
		s.cobros += 1
	end
	s.serial += 1
	local premio = s.premio or { kind = "miner", id = "Topo", rarity = "R", chance = 1.2, new = true, where = "miners", cuantos = 1, minuto = 120 }
	local recibo = { op = arg.op, capsule = arg.capsule, seen = false, pagado = if arg.tickets then 0 else s.precio, vale = arg.tickets, plaza = false, results = { premio } }
	s.recibos[arg.op], s.pendiente = recibo, recibo
	return true, "", { estado = estadoDe(), recibo = recibo }
end
local remoto = make("RemoteFunction")
remoto.Name = "Gacha"
function remoto:InvokeServer(accion, arg)
	table.insert(srv.llamadas, { accion = accion, arg = if type(arg) == "table" then table.clone(arg) else arg, cuando = clock })
	if accion ~= "Roll" then
		if srv.sinRed then error("sin red") end
		return atender(accion, arg)
	end
	local fallo = table.remove(srv.fallos, 1)
	if fallo == "perdida" then atender(accion, arg) error("respuesta perdida") -- cobró, pero no se supo
	elseif fallo == "caida" then error("sin red") -- ni llegó
	elseif fallo == "nada" then return false
	elseif fallo == "ocupado" then return false, "Espera un momento", { motivo = "ocupado", estado = estadoDe() }
	elseif type(fallo) == "number" then
		local r = table.pack(atender(accion, arg))
		task.wait(fallo)
		return table.unpack(r, 1, r.n)
	end
	return atender(accion, arg)
end
remoto.Parent = remotesFolder
local function evento(nombre)
	local r = remotesFolder:FindFirstChild(nombre)
	if not r then
		r = make("RemoteEvent")
		r.Name = nombre
		r.Parent = remotesFolder
	end
	return r
end
local anuncio, estadoVivo = evento("GachaAnnounce"), evento("State")
local relevos = {}
local trabajo = make("RemoteFunction")
trabajo.Name = "RobotWork"
function trabajo:InvokeServer(accion, id) table.insert(relevos, { accion, id }) return true end
trabajo.Parent = remotesFolder

------------------------------------------------------------------ ARRANQUE
setScreen(Vector2.new(1280, 720))
nuevoServidor({ cargado = false })
intro = true
player.Character = make("Model")
player.DisplayName = "Josemi"
local Controlador = load("client/Controllers/GachaController")
local Panel = load("client/Controllers/GeodaPanel")
local UiKit = load("client/Controllers/UiKit")
Controlador.start()
advance(0.5)
local gui = playerGui:FindFirstChild("DrillverseCapsulas")
gui.AbsoluteSize = SCREEN
local window = gui:FindFirstChild("Geodas")

local function piece(name, root)
	for _, d in (root or window):GetDescendants() do
		if d.Name == name and shown(d) then return d end
	end
	return nil
end
local function textIn(name, root)
	local object = piece(name, root)
	if not object then return nil end
	if object.__props.ClassName == "TextLabel" then return object.Text end
	for _, d in object:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and d.Text ~= "" then return d.Text end
	end
	return nil
end
local function press(object, veces)
	assert(object, "no hay botón que pulsar")
	for _ = 1, veces or 1 do object.Activated:Fire() end
	flush()
	advance(0.3)
end
local function rolls()
	local out = {}
	for _, c in srv.llamadas do if c.accion == "Roll" then table.insert(out, c) end end
	return out
end
local function ultima() return escenas[#escenas] end
-- Cierra la escena como lo haría el jugador.
local function cierra(accion)
	local e = ultima()
	e.viva = false
	e.o.alCerrar(accion or "seguir")
	flush()
	advance(0.6)
end
-- Partida nueva con la ventana recién abierta.
local function partida(o, col)
	Controlador.close()
	flush()
	advance(0.5)
	local antes = srv.serial
	nuevoServidor(o)
	srv.serial = antes + 10
	escenas, toasts, viajes, relevos = {}, {}, {}, {}
	Controlador.open(col)
	flush()
	advance(0.6)
end
local function verde(boton) return boton and boton.BackgroundColor3 == UiKit.COLORS.green end

------------------------------------------------------------------ AL ENTRAR EN LA PARTIDA
print("Al entrar")
check("sin datos del servidor no enseña nada", #escenas == 0 and not window.Visible)
srv.cargado = true
srv.pendiente = { op = "vieja", capsule = 1, results = { { kind = "meca", id = "geo_granate", chance = 0.33, new = true } } }
srv.recibos.vieja = srv.pendiente
advance(8)
check("un premio pendiente espera a que acabe la intro", #escenas == 0, tostring(#escenas))
intro = false
player:SetAttribute("Cinematic", true)
advance(6)
check("y a que acabe una cinemática", #escenas == 0)
player:SetAttribute("Cinematic", nil)
advance(6)
check("después sale solo, como recuperado", #escenas == 1 and ultima().o.recuperado == true and ultima().recibo.op == "vieja", tostring(#escenas))
check("y se marca como visto", srv.vistas[1] == "vieja" and srv.pendiente == nil)
cierra()
advance(8)
check("una sola vez", #escenas == 1 and #rolls() == 0)

------------------------------------------------------------------ LO QUE SE LEE
print("Lo que se lee antes de pagar")
partida({ coins = 250, siguiente = 4000, etapa = 4 })
check("abre la mejor colección abierta", textIn("Rotulo") == "GEODA DE SUPERFICIE", tostring(textIn("Rotulo")))
check("precio, saldo y lo que falta", textIn("Cuesta") == "Cuesta 420" and textIn("Tienes") == "Tienes 250" and textIn("Saldo") == "Te faltan 170", tostring(textIn("Saldo")))
check("el botón lo dice y está en gris", textIn("Taladrar") == "FALTAN 170" and not verde(piece("Taladrar")), tostring(textIn("Taladrar")))
check("y no compra", (function() press(piece("Taladrar")) return #rolls() == 0 and #escenas == 0 end)())
check("lo que costará al abrir la zona siguiente", textIn("Luego") == "Al abrir Cueva de Cristal: 4.000", tostring(textIn("Luego")))
check("robot 99 % y meca 1 %", textIn("Cuanto", piece("Robot")) == "99 %" and textIn("Cuanto", piece("Meca")) == "1 %")
check("mecas que quedan y garantía", textIn("Quedan") == "Quedan 3 de 3" and textIn("Garantia") == "Seguro en 37 intentos o antes", tostring(textIn("Garantia")))
check("las cerradas dicen qué zona las abre", textIn("Zona", piece("Coleccion2")) == "En Cueva de Cristal" and textIn("Zona", piece("Coleccion3")) == "En Desierto de Ruinas", tostring(textIn("Zona", piece("Coleccion2"))))
check("mochila vacía: IR A PICAR", textIn("Arreglar") == "IR A PICAR", tostring(textIn("Arreglar")))
estadoVivo.OnClientEvent:Fire({ coins = 260, backpackCount = 5, backpackCapacity = 25 })
flush()
check("con algo en la mochila: VENDER, y el saldo al momento", textIn("Arreglar") == "VENDER" and textIn("Tienes") == "Tienes 260", tostring(textIn("Arreglar")))
press(piece("Arreglar"))
advance(0.5)
check("VENDER cierra y viaja al puesto", viajes[1] == "Sell" and not window.Visible, tostring(viajes[1]))
estadoVivo.OnClientEvent:Fire({ coins = 260, backpackCount = 0, backpackCapacity = 25 })
partida({ coins = 250 })
press(piece("Arreglar"))
check("IR A PICAR lleva a la mina", viajes[1] == "Mine")
-- Codex (25-12, 06:19): con 254.999 de 255.000 se leía «255K» en los dos sitios y «FALTAN 1».
local function monedas(n) estadoVivo.OnClientEvent:Fire({ coins = n, backpackCount = 0, backpackCapacity = 25 }) flush() end
local function cifras() return table.concat({ textIn("Cuesta"), textIn("Tienes"), textIn("Saldo"), textIn("Taladrar") }, " | ") end
partida({ coins = 254999, precio = 255000 })
check("a una moneda: cifras enteras y en singular", cifras() == "Cuesta 255.000 | Tienes 254.999 | Te falta 1 | FALTA 1" and not verde(piece("Taladrar")), cifras())
monedas(255000)
check("al ganarla, se puede", cifras() == "Cuesta 255K | Tienes 255K | Te quedarán 0 | TALADRAR 255K" and verde(piece("Taladrar")), cifras())
monedas(255001)
check("con una de sobra, también exacto", cifras() == "Cuesta 255.000 | Tienes 255.001 | Te quedará 1 | TALADRAR 255.000", cifras())
monedas(254999.6)
check("un pico de moneda no cuenta como una entera", cifras() == "Cuesta 255.000 | Tienes 254.999 | Te falta 1 | FALTA 1", cifras())
monedas(1000)
check("lejos del precio, cifras cortas", cifras() == "Cuesta 255K | Tienes 1.000 | Te faltan 254K | FALTAN 254K", cifras())
local engana, comprobadas = nil, 0
for _, precio in Gacha.PRECIOS do
	for _, resta in { 1, 2, 9, 10, 99, 500, 999, 4999, 5000, 49999, 499999, 549999 } do
		for _, signo in { -1, 1 } do
			local e = estadoDe()
			e.precio, e.coins = precio, precio + signo * resta
			if e.coins >= 0 then
				local x = Panel.textos(e, 1, 0)
				local cuesta, tienes = x.cuesta:sub(8), x.tienes:sub(8)
				local falta = if signo < 0 then resta else 0
				comprobadas += 1
				if cuesta == tienes or x.falta ~= falta or (resta == 1) ~= (x.saldo:find("n ", 1, true) == nil) then engana = x.cuesta .. " | " .. x.tienes .. " | " .. x.saldo end
				for _, par in { { cuesta, precio }, { tienes, e.coins } } do -- sin letra al final, la cifra es la de verdad
					if not par[1]:find("%a") and tonumber((par[1]:gsub("%.", ""))) ~= par[2] then engana = par[1] .. " por " .. par[2] end
				end
			end
		end
	end
end
check("en los 12 precios, precio y saldo distintos nunca se leen iguales", engana == nil and comprobadas > 200, tostring(engana) .. " en " .. comprobadas)
partida({ plaza = true })
check("primera geoda: promete la plaza", (textIn("Frase") or ""):find("+1 plaza", 1, true) ~= nil)
-- josemi, 25-12, 07:37: con 0 monedas y un vale decía «Trae +1 plaza de robot», y con el vale no la da.
partida({ plaza = true, coins = 0, tickets = 1 })
local corta = Panel.textos(estadoDe(), 1, 0)
check("la plaza es de la primera con monedas, también en corto", corta.fraseCorta == "1.ª con monedas: +1 plaza" and corta.fraseRobot:find("primera geoda con monedas", 1, true) ~= nil, tostring(corta.fraseCorta))
partida({ dentro = 0, huecos = 1 })
check("con sitio: entra a trabajar", textIn("Frase") == "Entra a trabajar en tu mina")
partida({ dentro = 1, huecos = 1 })
check("equipo lleno: al almacén", textIn("Frase") == "Tu equipo está lleno: te espera en el almacén")
partida({ descuento = 0.25, precio = 315 })
check("el descuento se ve", (textIn("Luego") or ""):find("Fiebre: -25 %", 1, true) ~= nil, tostring(textIn("Luego")))
check("sin vales no hay botón de vale", piece("UsarVale") == nil)
partida({ mecas = { geo_granate = true, geo_cobalto = true, geo_ambar = true } })
check("mecas completos: 100 % robot y se explica", textIn("Cuanto", piece("Robot")) == "100 %" and textIn("Cuanto", piece("Meca")) == "0 %" and textIn("Quedan") == "¡Ya tienes los 3!" and (textIn("Aviso") or ""):find("siempre sale un robot") ~= nil, tostring(textIn("Aviso")))
partida({ sinMeca = 49 })
check("meca seguro: 100 % y se explica antes de pagar", textIn("Cuanto", piece("Meca")) == "100 %" and textIn("Garantia") == "¡Sale seguro en esta geoda!" and (textIn("Aviso") or ""):find("sale uno seguro") ~= nil, tostring(textIn("Aviso")))
-- Lo que encontró Codex (25-12, 06:15): 49 intentos sin nada y toca Épico seguro. El meca no sale en esta, sino en la siguiente.
partida({ sinMeca = 49, forced = "E" })
check("geoda reservada: 100 % robot, 0 % meca y dicho antes de pagar", textIn("Cuanto", piece("Robot")) == "100 %" and textIn("Cuanto", piece("Meca")) == "0 %" and textIn("Aviso") == "Reservada para un robot Épico o mejor. No gasta intento de meca" and textIn("Frase") == "Seguro: Épico o mejor", tostring(textIn("Aviso")))
check("y no promete el meca en esta", textIn("Garantia") == "Esta no cuenta: el meca, después", tostring(textIn("Garantia")))
local function garantias()
	press(piece("VerTodo"))
	local out = {}
	for _, d in window:GetDescendants() do
		if d.Name == "Fila" and shown(d) then
			local nombre, cifraFila = d:FindFirstChild("Nombre"), d:FindFirstChild("Cifra")
			out[nombre.Text] = cifraFila and cifraFila.Text or ""
		end
	end
	press(piece("Volver"))
	return out
end
local g = garantias()
check("VER TODO cuenta lo suyo: robots para Épico y Legendario, intentos para el meca", g["Robot Épico o mejor"] == "en esta" and g["Robot Legendario o mejor"] == "380 robots" and g["Meca seguro, como mucho"] == "1 intento" and g["Con robot seguro no se gasta intento"] and g["Un meca no cuenta como robot"] ~= nil, tostring(g["Meca seguro, como mucho"]))
partida({ sinMeca = 49, forced = "L" })
check("si después toca Legendario, tampoco lo promete en esa", textIn("Garantia") == "Esta no cuenta: el meca, después" and textIn("Aviso") == "Reservada para un robot Legendario o mejor. No gasta intento de meca", tostring(textIn("Aviso")))
g = garantias()
local porRareza = { L = 0, M = 0 }
for _, item in Gacha.outcomes(1, 1.2, 3, 399) do porRareza[item.rarity] = (porRareza[item.rarity] or 0) + item.chance end
check("a la 400 puede salir Mítico, y la lista dice «Legendario o mejor»", porRareza.M > 0 and porRareza.L < 100 and g["Robot Legendario o mejor"] == "en esta" and g["Robot Legendario"] == nil, tostring(g["Robot Legendario o mejor"]))
partida({ sinMeca = 49 })
g = garantias()
check("en la siguiente ya sale seguro", g["Meca seguro, como mucho"] == "en esta" and g["Robot Épico o mejor"] == "47 robots", tostring(g["Meca seguro, como mucho"]))
partida({ mecas = { geo_granate = true, geo_cobalto = true, geo_ambar = true } })
g = garantias()
check("sin mecas por salir, no habla de intentos", g["Meca seguro, como mucho"] == nil and g["Con robot seguro no se gasta intento"] == nil and g["Robot Épico o mejor"] == "47 robots")
partida({})
local promete = nil
for faltan = 1, 50 do
	local e = estadoDe()
	e.geodes[1].faltan, e.geodes[1].meca, e.geodes[1].miner, e.geodes[1].seguro = faltan, 1, 99, false
	for _, forzada in { false, "E", "L" } do
		e.geodes[1].forced = forzada or nil
		local t = Panel.textos(e, 1, 0)
		local todoJunto = table.concat({ t.garantia, t.garantiaCorta, t.linea, t.fraseRobot, t.fraseCorta or "", t.faltaMeca or "", t.faltaE or "", t.faltaL or "" }, " ")
		if todoJunto:find("%d+ geodas") or (forzada and t.garantia:find("%d")) then promete = todoJunto end
	end
end
check("ningún texto promete un número de geodas en total", promete == nil, promete)
partida({ tickets = 2 })
check("los % de rareza son los de esta geoda", textIn("Cuanto", piece("RarezaE")) == "4,851 %", tostring(textIn("Cuanto", piece("RarezaE"))))
check("la guía encuentra el botón", piece("Taladrar"):GetAttribute("Tutorial") == "geodaTaladrar")
local todo = {}
for _, d in window:GetDescendants() do
	if d.__props.ClassName == "TextLabel" then table.insert(todo, d.Text) end
end
check("nada de vale diario ni por minutos", not table.concat(todo, " "):lower():find("diario") and not table.concat(todo, " "):lower():find("minuto"))

print("Ver todo y colección")
press(piece("VerTodo"))
local filas, suma = 0, 0
for _, d in window:GetDescendants() do
	if d.Name == "Fila" and shown(d) then filas += 1 end
end
check("la lista trae robots, mutaciones, suerte y garantías", filas >= 25, tostring(filas))
for _, item in Gacha.outcomes(1, 1.2, 3, 20) do suma += item.chance end
check("y sus % salen de la misma cuenta que el servidor", math.abs(suma - 100) < 0.001, tostring(suma))
press(piece("Volver"))
check("VOLVER regresa a la geoda", piece("Taladrar") ~= nil)
press(piece("AbrirColeccion"))
check("mecas conseguidos, x de 8", textIn("Seccion1") == "MECAS 0 de 8", tostring(textIn("Seccion1")))
press(piece("Seccion2"))
check("y el Robodéx", textIn("Seccion2") == "ROBODÉX 2 de " .. #Miners.list * 3, tostring(textIn("Seccion2")))
local carta = piece("Minibot")
check("los que ya tienes salen con su nombre", carta and textIn("Name", carta) ~= "Común" and textOf(carta) ~= "")
press(piece("Volver"))
press(piece("Coleccion2"))
check("colección cerrada: lo dice y no se puede pulsar", textIn("Taladrar") == "CERRADA" and (textIn("Aviso") or ""):find("Cueva de Cristal") ~= nil)
press(piece("Taladrar"))
check("cerrada: no pide nada ni abre la escena", #rolls() == 0 and #escenas == 0)

------------------------------------------------------------------ UNA VENTANA CADA VEZ (Codex, 25-12, 06:19)
print("Una ventana cada vez")
local otras = make("ScreenGui")
otras.Name = "OtrasVentanas"
otras.Parent = playerGui
local function otra(nombre, cerrar)
	local w = make("Frame")
	w.Name, w.Visible, w.Parent = nombre, false, otras
	w:AddTag("PanelGrande")
	if cerrar then load("client/Controllers/Controles").window(w, cerrar) end
	return w
end
local misiones, cerradas = otra("Misiones"), 0
local tienda
tienda = otra("Tienda", function() cerradas += 1 tienda.Visible = false end)
-- El puesto, como en el mapa: el botón E de un modelo con su etiqueta.
local puesto, prompt = make("Model"), make("ProximityPrompt")
puesto:AddTag("GachaMachine")
puesto:SetAttribute("CapsuleId", 1)
prompt.Parent = puesto
local function laE() services.ProximityPromptService.PromptTriggered:Fire(prompt, player) flush() advance(0.5) end
partida({})
Controlador.close()
advance(0.5)
misiones.Visible = true
player:SetAttribute("OpenPanel", "Misiones")
laE()
check("con Misiones abierta, la E abre Geodas y cierra Misiones", window.Visible and not misiones.Visible and player:GetAttribute("OpenPanel") == nil)
misiones.Visible = true
player:SetAttribute("OpenPanel", "Misiones")
advance(0.5)
check("y al abrir Misiones, se quita Geodas", misiones.Visible and not window.Visible)
misiones.Visible = false
player:SetAttribute("OpenPanel", nil)
tienda.Visible = true
laE()
check("una tienda se cierra con su propio botón, una vez", window.Visible and not tienda.Visible and cerradas == 1, tostring(cerradas))
laE()
check("con Geodas ya abierta, la E no la quita", window.Visible)
Controlador.close()
advance(0.5)
local caja = otra("CajaAbriendose")
caja:SetAttribute("SinFondo", true)
caja.Visible = true
laE()
check("con una caja abriéndose, no se pone encima", not window.Visible and caja.Visible)
caja.Visible = false
partida({ coins = 1000 })
press(piece("Taladrar"))
player:SetAttribute("OpenPanel", "Misiones")
advance(0.3)
check("con una geoda en marcha no se corta la apertura", window.Visible and #escenas == 1 and not ultima().destruida)
player:SetAttribute("OpenPanel", nil)
cierra()

------------------------------------------------------------------ COMPRA
print("Compra buena")
partida({ coins = 1000 })
check("verde y con el precio", verde(piece("Taladrar")) and textIn("Taladrar") == "TALADRAR 420", tostring(textIn("Taladrar")))
srv.fallos = { 1 }
press(piece("Taladrar"))
check("la escena se abre al momento, antes de saber el premio", #escenas == 1 and escenas[1].recibo == nil and gui:FindFirstChild("Apertura").Visible)
check("el panel avisa de que hay algo delante", window:GetAttribute("Revelando") == true)
press(piece("Taladrar"), 3)
advance(1.5)
check("doble pulsación: una sola compra", #rolls() == 1 and srv.cobros == 1 and #escenas == 1, #rolls() .. " peticiones")
local a = rolls()[1].arg
check("pide lo que manda el contrato", a.capsule == 1 and a.count == 1 and a.tickets == false and a.precio == 420 and a.firma == "f11" and type(a.op) == "string")
load("client/Controllers/Controles").close(gui:FindFirstChild("Apertura"))
check("B con la escena delante salta, no cierra la ventana", ultima().saltos == 1 and window.Visible)
check("el premio llega a la escena", ultima().recibo and ultima().recibo.results[1].id == "Topo" and ultima().estado ~= nil)
check("y se marca como visto", srv.vistas[1] == a.op)
press(piece("Taladrar"))
check("con la escena delante no se compra otra", #rolls() == 1)
ultima().o.alCerrar("trabajar")
ultima().o.alCerrar("trabajar")
flush()
piece("Taladrar").Activated:Fire()
flush()
check("un toque justo al cerrar no compra", #rolls() == 1)
advance(0.8)
check("PONER A TRABAJAR lo pide una vez", #relevos == 1 and relevos[1][1] == "Relevo" and relevos[1][2] == "Topo")
check("la ventana sigue y el saldo está al día", window.Visible and textIn("Tienes") == "Tienes 580" and window:GetAttribute("Revelando") == nil, tostring(textIn("Tienes")))
press(piece("Taladrar"))
check("la segunda va con otro número y en corto", #rolls() == 2 and rolls()[2].arg.op ~= a.op and ultima().o.corta == true)
cierra()

print("Vale")
partida({ coins = 0, tickets = 2 })
check("USAR VALE (2), aunque no haya monedas", textIn("UsarVale") == "USAR VALE (2)", tostring(textIn("UsarVale")))
press(piece("UsarVale"))
check("paga con el vale", #rolls() == 1 and rolls()[1].arg.tickets == true and srv.tickets == 1 and srv.coins == 0)
cierra("hangar")
if SOURCES["client/Controllers/HangarController"] then
	advance(1)
	check("IR AL HANGAR cierra esta ventana y lo abre por MIS MECAS en cuanto puede, una vez", hangar == 3 and #toasts == 0 and toasts.hangar == "geoda/2" and not window.Visible, tostring(toasts.hangar))
else
	check("IR AL HANGAR sin hangar todavía: aviso corto", #toasts == 1 and toasts[1]:find("hangar") ~= nil, tostring(toasts[1]))
end

print("Respuestas que se pierden")
partida({ coins = 1000 })
srv.fallos = { "perdida", "caida" }
press(piece("Taladrar"))
advance(4)
local r = rolls()
check("se repite con la misma op y los mismos datos", #r == 3 and r[1].arg.op == r[2].arg.op and r[2].arg.op == r[3].arg.op and r[3].arg.precio == 420 and r[3].arg.firma == r[1].arg.firma, tostring(#r))
check("cobrado una vez y el premio se ve una vez", srv.cobros == 1 and #escenas == 1 and #ultima().orden == 1 and ultima().recibo.op == r[1].arg.op)
check("con pausas que crecen", r[3].cuando - r[2].cuando > r[2].cuando - r[1].cuando)
cierra()
partida({ coins = 1000 })
srv.fallos = { "nada", "ocupado" }
press(piece("Taladrar"))
advance(4)
check("«false» a secas y «ocupado» también se repiten igual", #rolls() == 3 and rolls()[1].arg.op == rolls()[3].arg.op and srv.cobros == 1)
cierra()
partida({ coins = 1000 })
srv.fallos = { 5 }
press(piece("Taladrar"))
advance(2)
check("antes de 3 s no dice nada", #ultima().esperas == 0)
advance(1.5)
check("a los 3 s: guardando", ultima().esperas[1] == "Guardando tu geoda…")
advance(3)
check("y al llegar, el premio", ultima().recibo ~= nil and srv.cobros == 1)
cierra()

partida({ coins = 1000 })
srv.fallos = { "perdida", "caida", "caida", "caida", "caida" }
srv.sinRed = true
press(piece("Taladrar"))
advance(12)
check("cinco intentos y ni uno más", #rolls() == 5, tostring(#rolls()))
check("no dice que se haya perdido nada", ultima().fallo == "No hay respuesta. Si se pagó, tu premio te espera aquí", tostring(ultima().fallo))
local primera = rolls()[1].arg.op
advance(0.6)
press(piece("Taladrar"))
advance(1)
check("sin red, la siguiente pulsación pregunta y no compra", #rolls() == 5 and #escenas == 1, tostring(#rolls()))
srv.sinRed = false
advance(6)
check("con red, enseña el premio que sí se pagó", #escenas == 2 and ultima().o.recuperado == true and ultima().recibo.op == primera and srv.cobros == 1)
cierra()

partida({ coins = 1000 })
srv.fallos = { "caida", "caida", "caida", "caida", "caida" }
press(piece("Taladrar"))
advance(13)
primera = rolls()[1].arg.op
press(piece("Taladrar"))
advance(1)
check("si no llegó a pagarse, se compra con el mismo número", #rolls() == 6 and rolls()[6].arg.op == primera and srv.cobros == 1, tostring(#rolls()))
cierra()

partida({ coins = 1000 })
srv.fallos = { 20, "caida", "caida", "caida", "caida" }
press(piece("Taladrar"))
advance(32)
check("la respuesta que llega tardísimo también se enseña", srv.cobros == 1 and ultima().recibo ~= nil and ultima().recibo.op == rolls()[1].arg.op, tostring(#escenas))
cierra()

print("Rechazos")
partida({ coins = 1000 })
srv.precio = 700
press(piece("Taladrar"))
advance(0.6)
check("precio cambiado: no compra, pinta el nuevo", #rolls() == 1 and srv.cobros == 0 and textIn("Taladrar") == "TALADRAR 700" and ultima().fallo ~= nil, tostring(textIn("Taladrar")))
advance(3)
check("y no reintenta por su cuenta", #rolls() == 1)
press(piece("Taladrar"))
check("hace falta otra pulsación, ya con el nuevo", #rolls() == 2 and rolls()[2].arg.precio == 700 and srv.cobros == 1)
cierra()
partida({ coins = 1000 })
srv.firma = "g"
press(piece("Taladrar"))
advance(3)
check("probabilidades cambiadas: lo mismo", #rolls() == 1 and srv.cobros == 0)
press(piece("Taladrar"))
check("y con la oferta nueva, sí", #rolls() == 2 and rolls()[2].arg.firma == "g1" and srv.cobros == 1)
cierra()
partida({ coins = 1000 })
srv.coins = 100
press(piece("Taladrar"))
advance(0.6)
check("sin monedas en el servidor: texto y saldo de verdad", ultima().fallo == "Te faltan monedas" and textIn("Taladrar") == "FALTAN 320", tostring(textIn("Taladrar")))
partida({ coins = 1000 })
srv.noGuarda = true
press(piece("Taladrar"))
advance(0.6)
check("no se pudo guardar: no cobra y lo dice", srv.cobros == 0 and (ultima().fallo or ""):find("No se ha cobrado") ~= nil)
check("el aviso se queda en la ventana", (textIn("Aviso") or ""):find("No se ha cobrado") ~= nil, tostring(textIn("Aviso")))
srv.noGuarda = false
press(piece("Taladrar"))
check("la siguiente pulsación usa la misma op", #rolls() == 2 and rolls()[1].arg.op == rolls()[2].arg.op and srv.cobros == 1)
cierra()
partida({ coins = 1000 })
srv.pendiente = { op = "otra", capsule = 1, results = { { kind = "miner", id = "Minibot", rarity = "C", chance = 9, where = "stored" } } }
press(piece("Taladrar"))
advance(0.6)
check("premio pendiente: se enseña primero, sin cobrar otra", srv.cobros == 0 and ultima().o.recuperado == true and ultima().recibo.op == "otra" and escenas[1].destruida == true)
cierra()
partida({ coins = 1000, pendiente = { op = "al abrir", capsule = 1, results = { { kind = "boost", id = "ores", nuts = 5 } } } })
check("premio pendiente al abrir la ventana", #escenas == 1 and ultima().o.recuperado == true and ultima().recibo.op == "al abrir")
cierra()

print("A medio guardar")
partida({ coins = 1000, tickets = 3 })
srv.lento = true
press(piece("Taladrar"))
advance(0.6)
primera = rolls()[1].arg.op
check("incierto: la escena se retira y lo dice", ultima().fallo == "Tu geoda se está guardando. Tu premio aparecerá aquí", tostring(ultima().fallo))
check("«Guardando» en el sitio del botón, sin vales ni otra compra", textIn("Taladrar") == "GUARDANDO…" and not verde(piece("Taladrar")) and piece("UsarVale") == nil and (textIn("Aviso") or ""):find("Guardando tu geoda") ~= nil, tostring(textIn("Taladrar")))
press(piece("Taladrar"), 4)
local mismas = true -- la insistencia va a su ritmo: puede haber caído ya una repetición, siempre de la misma
for _, uno in rolls() do mismas = mismas and uno.arg.op == primera end
check("pulsar no compra otra", mismas and #rolls() <= 2, tostring(#rolls()))
advance(11)
check("insiste sola cada 5 s, siempre con la misma op y los mismos datos", #rolls() >= 3 and #rolls() <= 5 and rolls()[3].arg.op == primera and rolls()[3].arg.precio == 420 and rolls()[3].arg.firma == rolls()[1].arg.firma, tostring(#rolls()))
srv.lento = false
player:SetAttribute("GeodasAbiertas", 77)
flush()
advance(0.5)
check("en cuanto consta, enseña el premio como recuperado", #escenas == 2 and ultima().o.recuperado == true and ultima().recibo.op == primera and srv.cobros == 1, tostring(#escenas))
cierra()
check("y se puede volver a comprar", textIn("Taladrar") == "TALADRAR 420" and textIn("Tienes") == "Tienes 580", tostring(textIn("Taladrar")))
local antes = #rolls()
advance(12)
check("sin pedir nada más", #rolls() == antes, tostring(#rolls()))
partida({ coins = 1000 })
srv.lento = true
press(piece("Taladrar"))
advance(0.6)
Controlador.close()
advance(1)
srv.lento = false
player:SetAttribute("GeodasAbiertas", 78)
advance(6)
check("con la ventana cerrada sale cuando la pantalla queda libre", #escenas == 2 and ultima().o.recuperado == true and srv.cobros == 1, tostring(#escenas))
cierra()
partida({ coins = 580, guardando = { op = "de antes", capsule = 1 }, lento = true })
check("si entra con una a medio guardar, tampoco deja comprar", textIn("Taladrar") == "GUARDANDO…" and #rolls() == 0, tostring(textIn("Taladrar")))
srv.guardando, srv.lento = nil, false
srv.pendiente = { op = "de antes", capsule = 1, results = { { kind = "miner", id = "Topo", rarity = "R", chance = 1, where = "miners" } } }
advance(6)
check("y su premio sale solo, sin comprar otra", #rolls() == 0 and #escenas == 1 and ultima().recibo.op == "de antes")
cierra()

print("Cerrar a mitad")
partida({ coins = 1000 })
srv.fallos = { 2 }
press(piece("Taladrar"))
Controlador.close()
flush()
advance(0.4)
check("cierra la ventana y la escena", not window.Visible and ultima().destruida == true and not gui:FindFirstChild("Apertura").Visible and window:GetAttribute("Revelando") == nil)
player:SetAttribute("Viajando", "Playa")
advance(8)
check("de viaje no aparece nada", #escenas == 1)
player:SetAttribute("Viajando", nil)
advance(5)
check("al llegar, sale el premio que se pagó", #escenas == 2 and ultima().o.recuperado == true and ultima().recibo.op == rolls()[1].arg.op and srv.cobros == 1, tostring(#escenas))
cierra()
partida({ coins = 1000 })
srv.fallos = { 2 }
press(piece("Taladrar"))
player:SetAttribute("Viajando", "Playa")
flush()
advance(0.5)
check("viajar a mitad lo recoge todo", not window.Visible and ultima().destruida == true)
player:SetAttribute("Viajando", nil)
advance(8)
cierra()

print("Escena rota")
partida({ coins = 1000 })
rota = "abrir"
press(piece("Taladrar"))
advance(0.5)
check("si la escena no abre, el premio se dice con palabras", srv.cobros == 1 and (textIn("Aviso") or ""):find("¡Te ha tocado Topo") ~= nil and srv.vistas[1] ~= nil and not gui:FindFirstChild("Apertura").Visible, tostring(textIn("Aviso")))
rota = "resultado"
press(piece("Taladrar"))
advance(0.5)
check("y si falla al recibirlo, también", srv.cobros == 2 and #srv.vistas == 2 and not gui:FindFirstChild("Apertura").Visible)
rota = nil
press(piece("Taladrar"))
check("se puede seguir comprando", #rolls() == 2 and textIn("Taladrar") == "FALTAN 260" or #rolls() == 3, tostring(textIn("Taladrar")))

print("Aviso a todos")
anuncio.OnClientEvent:Fire("Lucía", "geo_rubi")
flush()
advance(0.2)
check("anuncia un meca de geoda", textIn("Aviso", gui) ~= nil and (function()
	for _, d in gui:FindFirstChild("Aviso"):GetDescendants() do
		if d.__props.ClassName == "TextLabel" then return d.Text == "¡Lucía ha sacado el meca Corona Rubí!" end
	end
	return false
end)())
anuncio.OnClientEvent:Fire("Lucía", "no existe")
flush()
advance(6)

------------------------------------------------------------------ TODAS LAS PANTALLAS
print("Pantallas")
local SCREENS = {
	{ "PC 1920x1080", 1920, 1080 }, { "PC 1280x720", 1280, 720 }, { "tableta 1024x768", 1024, 768 }, { "móvil 812x375", 812, 375 },
	{ "móvil 705x338", 705, 338 }, { "móvil 568x320", 568, 320 }, { "vertical 360x696", 360, 696 }, { "vertical 390x780", 390, 780 },
	{ "bajo 480x270", 480, 270 }, { "bajo 568x244", 568, 244 }, { "corto 360x640", 360, 640 }, { "corto 320x560", 320, 560 }, { "corto 320x480", 320, 480 }, -- Codex, 25-12, 06:15
}
local function textSize(labelObject)
	local _, _, w, h = rect(labelObject)
	local limit = labelObject:FindFirstChildOfClass("UITextSizeConstraint")
	local max = if limit then limit.MaxTextSize else 100
	local chars = math.max(1, utf8.len(labelObject.Text) or #labelObject.Text)
	if labelObject.TextWrapped then
		return math.min(max, h, math.sqrt(h * w / (chars * 0.55 * 1.2)))
	end
	return math.min(max, h, w / (chars * 0.53))
end
-- Lo que se lee y lo que se pulsa: nada encima de otra cosa ni fuera de su caja. Los fondos no cuentan.
local FONDOS = { Brillo = true, Piedra = true, Modelo = true, Color = true, Icono_coin = true }
local function dentroDe(object, clase)
	local n = object.__props.Parent
	while n and n ~= window do
		if n.__props.ClassName == clase then return n end
		n = n.__props.Parent
	end
	return nil
end
local function revisar(root, s)
	local bad = {}
	local botones, textos, cajas = {}, {}, {}
	for _, d in root:GetDescendants() do
		if shown(d) and not dentroDe(d, "ScrollingFrame") then
			local clase = d.__props.ClassName
			if d:IsA("GuiButton") then table.insert(botones, d)
			elseif clase == "TextLabel" and d.Text ~= "" and not dentroDe(d, "TextButton") then table.insert(textos, d) end
			if d:IsA("GuiObject") and d.Parent and (d.Parent.Name == "Principal" or d.Parent.Name == "Detalle" or d.Parent.Name == "Contenido") and d.Name ~= "Principal" and d.Name ~= "Detalle" then
				table.insert(cajas, d)
			end
		end
	end
	local function cruce(a, b, lista)
		for i, x in a do
			for k, y in b do
				if (a ~= b or k > i) and x ~= y and not x:IsDescendantOf(y) and not y:IsDescendantOf(x) and overlap(x, y) then
					table.insert(bad, lista .. ": " .. x.Name .. " / " .. y.Name)
				end
			end
		end
	end
	cruce(botones, botones, "botones")
	cruce(textos, botones, "texto y botón")
	cruce(textos, textos, "textos")
	cruce(cajas, cajas, "cajas")
	local fx, fy, fw, fh = rect(root)
	for _, grupo in { cajas, botones, textos } do
		for _, d in grupo do
			local x, y, w, h = rect(d)
			local px, py, pw, ph = rect(d.Parent)
			if d.Name ~= "Cerrar" and d.Name ~= "Cabecera" and (x < px - 1 or y < py - 1 or x + w > px + pw + 1 or y + h > py + ph + 1) then
				table.insert(bad, string.format("fuera: %s (%d,%d %dx%d en %d,%d %dx%d)", d.Name, x, y, w, h, px, py, pw, ph))
			end
		end
	end
	return bad
end
local CASOS = {
	{ "con dinero", { coins = 1000 } },
	{ "sin dinero, con vales y cambio de precio", { coins = 250, tickets = 12, siguiente = 4000, etapa = 4 } },
	{ "todo enorme", { coins = 123456789, precio = 98765432, siguiente = 987654321, etapa = 8, descuento = 0.25, tickets = 99, abiertas = { true, true, true } } },
	{ "meca seguro y plaza", { coins = 10, sinMeca = 49, plaza = true } },
	{ "mecas completos, equipo lleno", { coins = 1000, dentro = 3, huecos = 3, mecas = { geo_granate = true, geo_cobalto = true, geo_ambar = true } } },
	{ "colección cerrada", { coins = 1000 }, 3 },
	{ "robot seguro con el meca a punto", { coins = 1000, sinMeca = 49, forced = "E" } },
	{ "un solo botón de más", { coins = 1000, tickets = 3 } },
	{ "0 monedas, un vale y la plaza por dar", { coins = 0, tickets = 1, plaza = true } },
	{ "falta una moneda", { coins = 109999999, precio = 110000000, tickets = 3, etapa = 12, abiertas = { true, true, true } } },
	{ "a medio guardar", { coins = 1000, tickets = 2, guardando = { op = "x", capsule = 1 } } },
}
for _, pantalla in SCREENS do
	setScreen(Vector2.new(pantalla[2], pantalla[3]))
	gui.AbsoluteSize = SCREEN
	for _, caso in CASOS do
		partida(caso[2], caso[3])
		for _, vista in if caso[1] == "con dinero" then { "geoda", "todo", "mecas", "robots" } else { "geoda" } do
			if vista == "todo" then press(piece("VerTodo"))
			elseif vista == "mecas" then press(piece("Volver")) press(piece("AbrirColeccion"))
			elseif vista == "robots" then press(piece("Seccion2")) end
			local s = scaleOf(window)
			local bad = revisar(window, s)
			for _, d in window:GetDescendants() do
				if shown(d) then
					local _, _, w, h = rect(d)
					if d:IsA("GuiObject") and d.Name ~= "Frame" and (w < 0 or h < 0) then -- «Frame»: el brillo de una barra casi vacía
						table.insert(bad, string.format("medida negativa %s %.0fx%.0f", d.Name, w, h))
					elseif d:IsA("GuiButton") and d.Selectable ~= false and math.min(w, h) * s < 43.5 then
						table.insert(bad, string.format("botón pequeño %s %.0fx%.0f", d.Name, w * s, h * s))
					elseif d.__props.ClassName == "TextLabel" and d.TextScaled and d.Text ~= "" and textSize(d) * s < 11.5 then
						table.insert(bad, string.format("letra de %.1f px «%s»", textSize(d) * s, d.Text))
					elseif d.__props.ClassName == "TextLabel" and d.Text:find("plaza") and not d.Text:find("con monedas") then
						table.insert(bad, "promete la plaza sin decir que es con monedas: " .. d.Text)
					end
				end
			end
			check(pantalla[1] .. " · " .. caso[1] .. " · " .. vista, #bad == 0, table.concat(bad, " | "):sub(1, 700))
			if vista == "geoda" then
				check("   la decisión cabe sin desplazarse", (function()
					local _, cy, _, ch = rect(window:FindFirstChild("Contenido"))
					for _, dato in { piece("Taladrar"), piece("Cuesta"), piece("Tienes"), piece("Cuanto", piece("Robot")), piece("Cuanto", piece("Meca")), piece("Garantia"), piece("RarezaL"), piece("Aviso") } do
						local _, y, _, h = rect(dato)
						if h < 14 or y < cy or y + h > cy + ch then return false end
					end
					return piece("Taladrar") and piece("Cuesta") and piece("Tienes") and piece("Garantia") and piece("RarezaL") and piece("Aviso") and true or false
				end)())
			elseif vista == "robots" then
				press(piece("Volver"))
			end
		end
	end
end

-- Más pequeñas todavía (una ventana de PC encogida): todo se encoge a la vez y nada se queda sin medida.
for _, p in { { 400, 200 }, { 300, 300 }, { 420, 420 }, { 240, 400 }, { 480, 244 } } do
	setScreen(Vector2.new(p[1], p[2]))
	gui.AbsoluteSize = SCREEN
	partida({ coins = 250, tickets = 12, siguiente = 4000, etapa = 4 })
	local contenido = window:FindFirstChild("Contenido")
	local e = contenido:FindFirstChildOfClass("UIScale").Scale
	local malas = {}
	if contenido.Size.X.Offset * e > p[1] - 16 or contenido.Size.Y.Offset * e > p[2] - 16 then table.insert(malas, "no cabe") end
	for _, d in window:GetDescendants() do
		if d:IsA("GuiObject") and shown(d) then
			local _, _, w, h = rect(d)
			if (d.Name ~= "Frame" and (w < 0 or h < 0)) or (d.__props.ClassName == "TextLabel" and d.Text ~= "" and math.min(w, h) < 9) then table.insert(malas, string.format("%s %.0fx%.0f", d.Name, w, h)) end
		end
	end
	check(string.format("diminuta %dx%d: entera y sin medidas negativas (escala %.2f)", p[1], p[2], e), #malas == 0, table.concat(malas, " | "):sub(1, 400))
end

------------------------------------------------------------------ MANDO (con PanelNav de verdad)
print("Mando")
setScreen(Vector2.new(1280, 720))
gui.AbsoluteSize = SCREEN
services.UserInputService.PreferredInput = Enum.PreferredInput.Gamepad
local GuiService = services.GuiService
local function cuadros(segundos) -- como advance, pero dibujando: PanelNav y la palanca van por fotogramas
	for _ = 1, math.ceil(segundos / 0.05) do
		advance(0.05)
		services.RunService.PreRender:Fire(0.05)
		services.RunService.Heartbeat:Fire(0.05)
	end
end
load("client/Controllers/PanelNav").start()
local atras = services.ContextActionService.bound.DrillverseCerrarVentana
local function tecla(nombre)
	for _, d in replicated:GetDescendants() do
		if d.Name == nombre and d:IsA("InputAction") then d.Pressed:Fire() return true end
	end
	return false
end
local function elegido() local o = GuiService.SelectedObject return o and o.Name or "nada" end
for _, pantalla in { { 1280, 720 }, { 480, 270 }, { 568, 244 }, { 360, 640 }, { 320, 480 } } do
	setScreen(Vector2.new(pantalla[1], pantalla[2]))
	gui.AbsoluteSize = SCREEN
	local cual = pantalla[1] .. "x" .. pantalla[2] .. ": "
	GuiService.SelectedObject = nil
	partida({ coins = 1000, tickets = 2 })
	cuadros(0.5)
	check(cual .. "con dinero, el mando empieza en TALADRAR", elegido() == "Taladrar", elegido())
	GuiService.SelectedObject = nil
	partida({ coins = 100, tickets = 2 })
	cuadros(0.5)
	check(cual .. "sin dinero, en lo que lo arregla", elegido() == "Arreglar" and shown(GuiService.SelectedObject), elegido())
	-- RB recorre todos los botones a la vista y vuelve al primero.
	local vistos, primero, vueltas = {}, GuiService.SelectedObject, 0
	repeat
		vistos[GuiService.SelectedObject] = true
		tecla("Siguiente")
		vueltas += 1
	until GuiService.SelectedObject == primero or vueltas > 30
	local faltan = {}
	for _, d in window:GetDescendants() do
		if d:IsA("GuiButton") and d.Selectable and shown(d) and not vistos[d] then table.insert(faltan, d.Name) end
	end
	check(cual .. "RB llega a todos los botones", #faltan == 0 and vueltas >= 7 and vueltas <= 12, table.concat(faltan, ", ") .. " en " .. vueltas)
	GuiService.SelectedObject = piece("VerTodo")
	press(piece("VerTodo"))
	cuadros(0.5)
	check(cual .. "en VER TODO, el foco va a VOLVER", elegido() == "Volver", elegido())
	local lista = piece("Lista")
	lista.CanvasPosition = Vector2.zero
	services.UserInputService.InputChanged:Fire({ KeyCode = Enum.KeyCode.Thumbstick2, Position = Vector3.new(0, -1, 0) })
	cuadros(0.5)
	services.UserInputService.InputChanged:Fire({ KeyCode = Enum.KeyCode.Thumbstick2, Position = Vector3.new(0, 0.05, 0) })
	local baja = lista.CanvasPosition.Y
	cuadros(0.3)
	check(cual .. "la palanca derecha baja la lista y se para", baja > 100 and lista.CanvasPosition.Y == baja, tostring(baja))
	-- Lo natural con un mando es empujar hacia abajo: la cruceta y la palanca izquierda también valen.
	local Entrada = services.UserInputService
	lista.CanvasPosition = Vector2.zero
	Entrada.InputBegan:Fire({ KeyCode = Enum.KeyCode.DPadDown })
	cuadros(0.5)
	Entrada.InputEnded:Fire({ KeyCode = Enum.KeyCode.DPadDown })
	baja = lista.CanvasPosition.Y
	cuadros(0.3)
	check(cual .. "la cruceta también, y al soltarla se para", baja > 100 and lista.CanvasPosition.Y == baja and elegido() == "Volver", baja .. " " .. elegido())
	Entrada.InputBegan:Fire({ KeyCode = Enum.KeyCode.DPadUp })
	cuadros(1)
	Entrada.InputEnded:Fire({ KeyCode = Enum.KeyCode.DPadUp })
	check(cual .. "y hacia arriba vuelve al principio", lista.CanvasPosition.Y == 0, tostring(lista.CanvasPosition.Y))
	atras(nil, Enum.UserInputState.Begin)
	cuadros(0.3)
	GuiService.SelectedObject = piece("AbrirColeccion")
	press(piece("AbrirColeccion"))
	cuadros(0.3)
	press(piece("Seccion2"))
	cuadros(0.5)
	local rejilla = piece("Rejilla")
	rejilla.CanvasPosition = Vector2.zero
	Entrada.InputChanged:Fire({ KeyCode = Enum.KeyCode.Thumbstick1, Position = Vector3.new(0, -1, 0) })
	Entrada.InputChanged:Fire({ KeyCode = Enum.KeyCode.Thumbstick2, Position = Vector3.new(0, 0.1, 0) }) -- el temblor de la otra no la para
	cuadros(0.5)
	Entrada.InputChanged:Fire({ KeyCode = Enum.KeyCode.Thumbstick1, Position = Vector3.new(0, 0, 0) })
	baja = rejilla.CanvasPosition.Y
	cuadros(0.3)
	check(cual .. "en el ROBODÉX la palanca izquierda mueve la rejilla, con el foco en un botón a la vista", baja > 100 and rejilla.CanvasPosition.Y == baja and elegido() ~= "nada" and shown(GuiService.SelectedObject) and GuiService.SelectedObject:IsDescendantOf(window), baja .. " " .. elegido())
	atras(nil, Enum.UserInputState.Begin)
	cuadros(0.5)
	check(cual .. "volver regresa a la geoda, sin cerrar", window.Visible and piece("Taladrar") ~= nil and elegido() ~= "nada" and shown(GuiService.SelectedObject), elegido())
	atras(nil, Enum.UserInputState.Begin)
	cuadros(0.5)
	check(cual .. "y otra vez, cierra", not window.Visible)
end
setScreen(Vector2.new(1280, 720))
gui.AbsoluteSize = SCREEN
partida({ coins = 600 })
cuadros(0.5)
press(piece("Taladrar"))
cuadros(1)
check("con la apertura delante, el mando no toca la ventana de detrás", not (GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window)), elegido())
tecla("Siguiente")
check("ni con RB", not (GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window)), elegido())
cierra()
cuadros(0.5)
check("al cerrarla vuelve a lo que se puede hacer (ya no llega para otra)", elegido() == "Arreglar", elegido())
Controlador.close()
advance(0.5)
services.UserInputService.PreferredInput = Enum.PreferredInput.Touch

local sobran = {}
for _, t in avisosDeFallo do
	if not t:find("a propósito") and not t:find("escena:") then table.insert(sobran, t) end
end
check("ningún fallo escondido", #sobran == 0, table.concat(sobran, " | "):sub(1, 500))
print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
