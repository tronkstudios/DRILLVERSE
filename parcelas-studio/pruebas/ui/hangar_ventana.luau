-- Hangar de mecas (HangarController, HangarVentana, HangarEstado, HangarMini) con el código real: qué pone el botón en
-- cada caso, compra con el precio a la vista, doble toque, servidor que tarda, no contesta o dice que no, saldo que
-- cambia con la ventana abierta, pintura, mecas de geoda, mando y táctil, y que nada se pise, se salga ni quede pequeño.
--   node pruebas/correr_ui.js mio hangar_ventana
-- No comprueba el dibujo real, el 3D (aquí el modelo es un doble) ni el ancho exacto de los textos.
os = setmetatable({ clock = function() return clock end }, { __index = os })
function I:GetServerTimeNow() return 5000 + clock end
local creaDeSiempre = Instance.new
Instance.new = function(clase, padre) -- en Roblox SelectionOrder nace en 0; en el doble, sin valor
	local o = creaDeSiempre(clase)
	if o:IsA("GuiObject") then o.SelectionOrder = 0 end
	if padre then o.Parent = padre end
	return o
end
local TOUCH_PX = 44
local construidos, montajes = 0, 0
local CON_GEODAS = true

STUBS["shared/Mecha/MecaForja"] = function() return {} end -- las piezas talladas y la broca: aquí no se construye nada de verdad
STUBS["shared/BrocaHelicoidal"] = function() return {} end
STUBS["shared/Mecha/MecaModelos"] = function()
	local real = loadstring("local script = ... " .. SOURCES["shared/Mecha/MecaModelos"], "=MecaModelos")(moduleFor("shared/Mecha/MecaModelos"))
	real.construir = function(id, o)
		construidos += 1
		local m = make("Model")
		m.Name = "Meca" .. tostring(id)
		m:SetAttribute("Pintura", o and o.pintura)
		for i, grupo in real.GRUPOS do
			for n = 1, 4 do
				local p = make("Part")
				p.Transparency, p.Size, p.Color, p.Position = 0, Vector3.new(1, 1, 1), Color3.new(1, 0, 0), Vector3.new(0, i + n / 5, 0)
				p:SetAttribute("Grupo", grupo)
				p.Parent = m
			end
		end
		make("ParticleEmitter").Parent = m
		local base = make("Part")
		base.Name, base.Transparency, base.Size, base.CFrame = "Base", 1, Vector3.new(4, 1, 4), CFrame.new()
		base.Parent, m.PrimaryPart = m, base
		local cintura = make("Motor6D")
		cintura.Name, cintura.C0, cintura.Parent = "Waist", CFrame.new(0, 4, 0), base
		return m
	end
	real.postura = function() end
	return real
end
STUBS["client/Controllers/SoundController"] = function()
	return { play = function(name) table.insert(sounds, name) return true end, purchased = function() table.insert(sounds, "buy") end }
end
local GEODAS = {
	LISTA = { { id = "geo_granate", nombre = "Puño Granate", base = 1 }, { id = "geo_aurora", nombre = "Aurora Taladrante", base = 6 } },
	def = function(id)
		local c = Color3.fromRGB
		if id == "geo_granate" then return { id = id, base = 1, name = "Puño Granate", main = c(150, 20, 50), accent = c(40, 40, 60), glow = c(255, 90, 120), geoda = true } end
		if id == "geo_aurora" then return { id = id, base = 6, name = "Aurora Taladrante", main = c(80, 220, 200), accent = c(90, 60, 200), glow = c(255, 200, 255), geoda = true } end
		return nil
	end,
}
STUBS["shared/Config/GeodaMecas"] = function() return GEODAS end
moduleFor("shared/Config/GeodaMecas")
services.ProximityPromptService = { PromptTriggered = newSignal() }
-- Los iconos, con el nombre que llevan en el juego.
local iconosDeSiempre = STUBS["shared/Icons"]
STUBS["shared/Icons"] = function()
	local Icons = iconosDeSiempre()
	local nuevo = Icons.new
	Icons.new = function(parent, name, props)
		local f = nuevo(parent, name, props)
		f.Name = if props and props.Name then props.Name else "Icon"
		f:SetAttribute("Kind", name)
		return f
	end
	return Icons
end

------------------------------------------------------------------ SERVIDOR DE MENTIRA
local carpeta = make("Folder") carpeta.Name = "MechaRemotes" carpeta.Parent = replicated
local request, accion, evento = make("RemoteFunction"), make("RemoteEvent"), make("RemoteEvent")
request.Name, accion.Name, evento.Name = "Request", "Action", "Event"
request.Parent, accion.Parent, evento.Parent = carpeta, carpeta, carpeta
local pedidas, syncs, responde, dormido = {}, 0, nil, nil
function accion:FireServer(que) if que == "Sync" then syncs += 1 end end
function request:InvokeServer(que, dato, visto)
	table.insert(pedidas, { que, dato, visto })
	if responde == "error" then error("sin red") end
	if responde == "tarda" then
		dormido = coroutine.running()
		return coroutine.yield()
	end
	if type(responde) == "function" then return responde(que, dato, visto) end
	return true, "", {}
end
local stats = make("Folder") stats.Name = "leaderstats" stats.Parent = player
local monedas = make("NumberValue") monedas.Name = "Monedas" monedas.Value = 0 monedas.Parent = stats
local openShop = remotesFolder:FindFirstChild("OpenShop")
if not openShop then openShop = make("RemoteEvent") openShop.Name = "OpenShop" openShop.Parent = remotesFolder end
local function cobra(n) monedas.Value = n monedas.Changed:Fire(n) flush() end
local function pon(nombre, valor) player:SetAttribute(nombre, valor) flush() end

setScreen(Vector2.new(1280, 720))
services.UserInputService.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
local PanelNav = load("client/Controllers/PanelNav")
PanelNav.start()
flush()
local Hangar = load("client/Controllers/HangarController")
local Catalogo = load("shared/Mecha/MecaCatalogo")
local Eventos = load("shared/Mecha/MecaEventos")
local C = load("client/Controllers/UiKit").COLORS
local oidos = {}
for _, nombre in { "hangar_abrir", "hangar_cerrar", "hangar_elegir", "hangar_sin_saldo", "hangar_compra", "meca_equipar", "meca_pintar" } do
	Eventos.conectar(nombre, function(info) table.insert(oidos, { nombre, info }) end)
end
local function oido(nombre)
	for i = #oidos, 1, -1 do if oidos[i][1] == nombre then return oidos[i][2] end end
	return nil
end
local soltadas = 0
load("client/Controllers/Controles").onCancel(function() soltadas += 1 end)
Hangar.start()
flush()
local P1, P2 = Catalogo.LISTA[1].precio, Catalogo.LISTA[2].precio

------------------------------------------------------------------ ABRIR Y CERRAR
print("Abrir y cerrar")
check("sin abrir no crea nada", playerGui:FindFirstChild("HangarDeMecas") == nil)
for _, tapa in { "DialogoNpc", "Cinematic", "DescubrimientoHUD", "Viajando" } do
	pon(tapa, true)
	check("con " .. tapa .. " devuelve false", Hangar.abrir("hud") == false and Hangar.abrir("consola") == false)
	pon(tapa, nil)
end
check("abre y devuelve true", Hangar.abrir("hud") == true)
flush() advance(0.5)
local gui = playerGui:FindFirstChild("HangarDeMecas")
local window = gui:FindFirstChild("Mecas")
local compacta = window:FindFirstChild("Compacta")
local function pieza(nombre) return window:FindFirstChild(nombre, true) end
local function abre(origen, pestana) Hangar.abrir(origen or "hud", pestana) flush() advance(0.5) end
local function cierra() Hangar.cerrar() flush() advance(0.5) end
check("visible, en grande y con Sibling", window.Visible and not compacta.Visible and gui.ZIndexBehavior.Name == "Sibling")
check("pide el estado al abrir", syncs >= 1)
check("suelta lo que estuviera pulsado (R2)", soltadas >= 1)
check("avisa: hangar_abrir con su origen", oido("hangar_abrir") and oido("hangar_abrir").origen == "hud")
check("VentanaCentro puesto", player:GetAttribute("VentanaCentro") == true)
check("con ella abierta, volver a abrir vale", Hangar.abrir("hud") == true)
gui:FindFirstChild("FondoCerrarVentana").Activated:Fire() flush() advance(0.5)
check("tocar fuera la cierra y avisa", not window.Visible and oido("hangar_cerrar") ~= nil and player:GetAttribute("VentanaCentro") == nil)
abre("guia")
window.Cerrar.Activated:Fire() flush()
check("abrir durante el cierre la deja abierta", Hangar.abrir("hud") == true)
flush() advance(0.5)
check("  y sigue abierta", window.Visible)
openShop.OnClientEvent:Fire("Drills") flush() advance(0.5)
check("otra tienda la cierra", not window.Visible)
check("cerrada no queda nada girando", #services.RunService.PreRender.handlers == 0)
pon("OpenPanel", "Misiones")
check("un OpenPanel viejo no la bloquea", Hangar.abrir("hud") == true and player:GetAttribute("OpenPanel") == nil)
flush() advance(0.5) cierra()

print("Consolas")
local function consola(etiqueta)
	local base = make("Part") base.Name = etiqueta base:AddTag(etiqueta)
	local prompt = make("ProximityPrompt") prompt.Parent = base
	return prompt
end
local ver, pintar = consola("MecaCatalogo"), consola("MecaPintura")
services.ProximityPromptService.PromptTriggered:Fire(ver, make("Player")) flush() advance(0.5)
check("la consola de otro jugador no me abre nada", not window.Visible)
services.ProximityPromptService.PromptTriggered:Fire(ver, player) flush() advance(0.5)
check("«Ver mecas» abre el catálogo", window.Visible and shown(pieza("Ventaja1")) and oido("hangar_abrir").origen == "consola")
cierra()
services.ProximityPromptService.PromptTriggered:Fire(pintar, player) flush() advance(0.5)
check("«Pintar» abre mis mecas", window.Visible and not shown(pieza("Ventaja1")))
cierra()

------------------------------------------------------------------ EL BOTÓN
print("El botón")
local comprar, equipar
local function boton()
	comprar, equipar = pieza("Comprar"), pieza("Equipar")
	local b = if shown(comprar) then comprar else equipar
	return textOf(b), b.BackgroundColor3, b
end
local function pulsa() local _, _, b = boton() b.Activated:Fire() flush() end
local function toca(i) pieza("Meca" .. i).Activated:Fire() flush() end
local function ayuda() return pieza("Ayuda").Text end
abre()
local texto, color = boton()
check("sin monedas, FALTAN en gris", texto == "FALTAN " .. load("shared/NumberFormat")(P1) and color == C.grey, texto)
check("un solo botón principal a la vista", shown(comprar) ~= shown(equipar))
check("marcas de la guía", comprar:GetAttribute("Tutorial") == "mecaComprar" and equipar:GetAttribute("Tutorial") == "mecaEquipar"
	and pieza("Precio"):GetAttribute("Tutorial") == "mecaPrecio" and pieza("Tira"):GetAttribute("Tutorial") == "mecaCatalogo")
pulsa() advance(0.3)
check("pulsarlo no pide nada, avisa y dice cómo", #pedidas == 0 and oido("hangar_sin_saldo").falta == P1 and ayuda():find("Pica y vende") ~= nil, ayuda())
check("sin datos de ritmo no promete minutos", ayuda():find("ritmo") == nil)
local n = construidos
cobra(P1 / 2)
texto = boton()
check("el saldo cambia con la ventana abierta", texto == "FALTAN " .. load("shared/NumberFormat")(P1 / 2), texto)
check("  y la barra va por la mitad", math.abs(pieza("Ahorro").Fill.Size.X.Scale - 0.5) < 0.01)
check("  sin rehacer el 3D", construidos == n)
toca(3)
texto, color = boton()
check("uno de más adelante: PRIMERO EL ANTERIOR", texto == "PRIMERO EL ANTERIOR" and color == C.grey, texto)
check("  avisa de lo elegido", oido("hangar_elegir").id == 3 and oido("hangar_elegir").tuyo == false and oido("hangar_elegir").alcanza == false)
check("  y tiene un solo modelo vivo", #pieza("Visor"):GetChildren() == 4, tostring(#pieza("Visor"):GetChildren()))
pulsa()
check("  al pulsarlo lleva al que toca", pieza("Nombre").Text == "Chatarrero", pieza("Nombre").Text)
cobra(P1)
texto, color = boton()
check("si llega: COMPRAR y el precio, en verde", texto == "COMPRAR " .. load("shared/NumberFormat")(P1) and color == C.green, texto)

print("Comprar")
pulsa()
check("primer toque: ¿SEGURO?, sin pedir nada", boton() == "¿SEGURO?" and #pedidas == 0)
pulsa()
check("un doble toque no compra", #pedidas == 0 and boton() == "¿SEGURO?")
advance(4.5)
check("a los 4 s se olvida", boton() == "COMPRAR " .. load("shared/NumberFormat")(P1))
responde = "tarda"
pulsa() advance(0.6) pulsa()
check("segundo toque: pide comprar con el precio que se veía", #pedidas == 1 and pedidas[1][1] == "Buy" and pedidas[1][2] == 1 and pedidas[1][3].precio == P1)
check("  y mientras contesta, gris y sin repetir", boton() == "COMPRANDO…")
pulsa() pulsa()
check("  no se puede pulsar dos veces", #pedidas == 1)
local antes = syncs
advance(5.2)
check("si no contesta en 5 s, vuelve y pide Sync", boton() == "COMPRAR " .. load("shared/NumberFormat")(P1) and syncs == antes + 1 and ayuda():find("no contesta") ~= nil, boton() .. " / " .. ayuda())
coroutine.resume(dormido, false, "Te faltan 5 monedas", { motivo = "monedas", falta = 5 }) flush()
check("una respuesta tardía no rompe nada", boton():find("COMPRAR") ~= nil)
advance(5)
responde = "error"
pulsa() advance(0.6) pulsa() flush()
check("un fallo de red deja el botón usable y lo dice", boton():find("COMPRAR") ~= nil and ayuda():find("Prueba otra vez") ~= nil, ayuda())
advance(5)
responde = function() return false, "El precio ha cambiado: ahora son 150K. Pulsa otra vez si lo quieres", { motivo = "precio", precio = 150000 } end
cobra(200000)
pulsa() advance(0.6) pulsa() flush()
check("si el precio cambió, enseña el nuevo y vuelve a preguntar", boton() == "COMPRAR 150K" and pieza("Precio").Text == "150K", boton())
advance(5)
responde = function(que, id, visto) return visto.precio == 150000, "", { id = id, precio = 150000, segundos = 12 } end
pulsa() advance(0.6) pulsa() flush()
check("con el precio nuevo, sí", pedidas[#pedidas][3].precio == 150000 and oido("hangar_compra") ~= nil and oido("hangar_compra").segundos == 12 and sounds[#sounds] == "buy")
check("y empieza la obra, con cuenta atrás", boton() == "MONTANDO 0:12", boton())
pon("MecaObraFin", 5000 + clock + 12) pon("MecaObra", 1) pon("MecaNivel", 1) pon("MecaSiguiente", 2) pon("MecaPrecio", P2)
advance(5)
for _ = 1, 3 do services.RunService.PreRender:Fire(0.2) end
check("la cuenta baja sola", boton() == "MONTANDO 0:07", boton())
pulsa()
check("en obra no hace nada", pedidas[#pedidas][1] == "Buy")
toca(2)
check("y el siguiente espera a que acabe", boton() == "ESPERA LA OBRA", boton())
advance(8)
pon("MecaObra", nil) pon("MecaObraFin", nil)
evento.OnClientEvent:Fire("MontajeListo", { id = 1 }) flush()
check("al acabar, enseña el nuevo para equiparlo", pieza("Nombre").Text == "Chatarrero" and boton() == "EQUIPAR", boton())

print("Compra que ya estaba pagada (se perdió la respuesta)")
cobra(P2)
antes = #oidos
responde = function(_, id) return true, "Tu Rompepiedras ya está en obra", { motivo = "repetida", id = id, precio = P2, segundos = 9 } end
toca(2) pulsa() advance(0.6) pulsa() flush()
check("«repetida» vale como compra buena, con lo que falta de obra", boton() == "MONTANDO 0:09" and oido("hangar_compra").id == 2 and oido("hangar_compra").segundos == 9 and #oidos > antes, boton())
advance(13)
evento.OnClientEvent:Fire("MontajeListo", { id = 2 }) flush()
responde = function() return false, "Ya tienes el Rompepiedras", { motivo = "ya" } end
antes = syncs
toca(2)
if boton():find("COMPRAR") then pulsa() advance(0.6) pulsa() flush() end
check("«ya»: lo dice y pide el estado de verdad", ayuda() == "Ya tienes el Rompepiedras" and syncs == antes + 1, ayuda() .. " " .. boton())
advance(5)
toca(1)

print("Equipar")
responde = function() return true, "", {} end
pulsa()
check("pide equipar y queda EQUIPADO", pedidas[#pedidas][1] == "Equip" and pedidas[#pedidas][2] == 1 and boton() == "EQUIPADO" and oido("meca_equipar").id == 1)
pon("MecaEquipado", 1)
check("  igual con el atributo del servidor", boton() == "EQUIPADO")
cierra()
local vistas = #pedidas
cobra(7)
check("cerrada no se repinta", pieza("Monedas"):FindFirstChildWhichIsA("TextLabel").Text ~= "7")

print("Ritmo")
advance(70)
cobra(1000) advance(20) cobra(3000)
abre()
check("con datos dice cuánto a tu ritmo", ayuda():find("a tu ritmo") ~= nil, ayuda())
cierra()

print("Mis mecas y pintura")
pon("MecaNivel", 2) pon("MecaSiguiente", 3) pon("MecasGeoda", "geo_granate")
abre("hud", 2)
check("salen los tuyos y los de geoda", shown(pieza("Meca3")) and not shown(pieza("Meca4") or make("Frame")) and pieza("Meca3").Pie.Text == "GEODA")
check("y al final, que algunos salen de las geodas", shown(pieza("Nota")))
toca(3)
check("de geoda: dice de quién saca la fuerza", pieza("Resumen").Text:find("tu mejor meca: Rompepiedras") ~= nil, pieza("Resumen").Text)
check("  y se equipa por su nombre", boton() == "EQUIPAR")
pulsa()
check("  con el id de texto", pedidas[#pedidas][1] == "Equip" and pedidas[#pedidas][2] == "geo_granate" and boton() == "EQUIPADO")
pon("MecaEquipado", "geo_granate")
pieza("Bote4").Activated:Fire() flush()
check("pintar pide Paint y lo enseña ya", pedidas[#pedidas][1] == "Paint" and pedidas[#pedidas][2] == 4 and pieza("Pintura").Text == "Pintura: Verde tóxico" and oido("meca_pintar").pintura == 4)
responde = "tarda"
pieza("Bote2").Activated:Fire() flush()
local van = #pedidas
pieza("Bote3").Activated:Fire() pieza("Bote5").Activated:Fire() flush()
check("varias seguidas: una petición a la vez", #pedidas == van and pieza("Pintura").Text == "Pintura: Blanco polar")
responde = function() return true, "", {} end
coroutine.resume(dormido, true, "", {}) flush()
check("  y al servidor le llega la última", #pedidas == van + 1 and pedidas[#pedidas][2] == 5, tostring(#pedidas - van))
evento.OnClientEvent:Fire("State", { paint = 2, pinturas = { geo_granate = 7 } }) flush()
check("manda la pintura del servidor", pieza("Pintura").Text == "Pintura: Oro", pieza("Pintura").Text)
responde = function() return false, "Ahora no se puede pintar", { motivo = "ocupado" } end
antes = syncs
pieza("Bote2").Activated:Fire() flush()
check("si no se puede, lo dice y pide el estado", ayuda() == "Ahora no se puede pintar" and syncs == antes + 1, ayuda())
responde = nil
cierra()
pon("MecaNivel", nil) pon("MecaEquipado", nil) pon("MecasGeoda", nil) pon("MecaSiguiente", 1) pon("MecaPrecio", P1)
abre("hud", 2)
check("sin ninguno: explica cómo y lleva al catálogo", boton() == "VER CATÁLOGO" and not shown(pieza("Bote1")) and ayuda():find("Chatarrero") ~= nil, boton() .. " / " .. ayuda())
pulsa()
check("  de verdad", shown(pieza("Ventaja1")))
cierra()

------------------------------------------------------------------ RESPUESTA TARDÍA, COMPRA EN DUDA Y PINTURA DE CADA UNO
local function veces(id) local n = 0 for _, o in oidos do if o[1] == "hangar_compra" and o[2].id == id then n += 1 end end return n end
local function cajas() local n = 0 for _, s in sounds do if s == "buy" then n += 1 end end return n end
local function toca2() pulsa() advance(0.6) pulsa() flush() end
-- Pone el juego justo antes de comprar el meca id, con el dinero exacto y la ventana abierta en él.
local function antesDe(id)
	cierra()
	pon("MecaObra", 1) -- que el atributo cambie: con eso se olvida la obra anterior
	pon("MecaObra", nil) pon("MecaObraFin", nil) pon("MecaNivel", if id > 1 then id - 1 else nil)
	pon("MecaSiguiente", id) pon("MecaPrecio", Catalogo.LISTA[id].precio) cobra(Catalogo.LISTA[id].precio)
	abre() toca(id)
end
local function cuadro() services.RunService.PreRender:Fire(0.2) services.RunService.PreRender:Fire(0.2) end -- la cuenta atrás se repinta sola
print("Respuesta que llega tarde")
antesDe(3)
local suenan = cajas()
responde = "tarda"
toca2()
local primera, fin = dormido, 5000 + clock + 12 -- el servidor cobra ahora: la obra acaba en 12 s
advance(5.1)
check("a los 5 s se puede repetir", boton():find("COMPRAR") ~= nil and veces(3) == 0, boton())
advance(0.3)
responde = function() return true, "Tu meca ya está en obra", { motivo = "repetida", id = 3, precio = P1, segundos = 6, fin = fin } end
toca2() -- a los 6 s
check("a los 6 s, la repetida: en obra y celebrada", boton() == "MONTANDO 0:06" and veces(3) == 1 and oido("hangar_compra").segundos == 6 and cajas() == suenan + 1, boton())
advance(1)
antes = syncs
coroutine.resume(primera, true, "¡Comprado!", { id = 3, precio = P1, segundos = 12, fin = fin }) flush() cuadro()
check("a los 7 s llega la primera: ni se repite la fiesta ni sube la obra", veces(3) == 1 and cajas() == suenan + 1 and boton() == "MONTANDO 0:05" and syncs == antes + 1, boton() .. " " .. veces(3))
antesDe(4)
responde = "tarda"
toca2()
primera, fin = dormido, 5000 + clock + 12
advance(5.4) toca2()
local segunda = dormido
advance(1)
coroutine.resume(primera, true, "¡Comprado!", { id = 4, precio = P1, segundos = 12, fin = fin }) flush()
check("si la primera llega con la segunda en el aire: se celebra y el botón sigue esperando", veces(4) == 1 and boton() == "COMPRANDO…", boton())
coroutine.resume(segunda, true, "", { motivo = "repetida", id = 4, precio = P1, segundos = 5, fin = fin }) flush()
check("  y la repetida ya no celebra", veces(4) == 1 and boton() == "MONTANDO 0:05", boton())
antesDe(5)
responde = "tarda"
toca2()
fin = 5000 + clock + 12
advance(6)
pon("MecaObraFin", fin) pon("MecaObra", 5) -- el Sync de los 5 s ya lo ha contado
coroutine.resume(dormido, true, "¡Comprado!", { id = 5, precio = P1, segundos = 12 }) flush()
cuadro()
check("sin hora de fin en la respuesta, vale lo que ya se enseñaba", veces(5) == 1 and boton() == "MONTANDO 0:06" and oido("hangar_compra").segundos == 6, boton())

print("Compra en duda")
local DUDA = "El guardado está tardando: estamos comprobando tu compra. No se cobra dos veces"
local function dudar() responde = function() return false, DUDA, { motivo = "comprobando" } end end
antesDe(6)
dudar()
pulsa() advance(0.6)
antes = syncs
local ruidos, van2 = #sounds, #pedidas + 1
pulsa() flush()
texto, color = boton()
check("COMPROBANDO… en gris, con el texto del servidor", texto == "COMPROBANDO…" and color == C.grey and ayuda() == DUDA, texto .. " / " .. ayuda())
local soloClic = true
for i = ruidos + 1, #sounds do if sounds[i] ~= "click" then soloClic = false end end
check("  sin sonido de «no», sin pedir el estado y sin celebrar", soloClic and syncs == antes and veces(6) == 0)
check("  sin precio, saldo ni barra: aún no se sabe qué hay cobrado", not shown(pieza("Precio")) and not shown(pieza("Saldo")) and not shown(pieza("Ahorro")))
pulsa() pulsa() advance(1) pulsa()
check("  no se puede pulsar", #pedidas == van2 and boton() == "COMPROBANDO…")
cobra(0) advance(20)
check("  y aguanta aunque cambie el saldo o pase el tiempo", boton() == "COMPROBANDO…" and ayuda() == DUDA, boton())
cierra() abre() toca(6)
check("  y al cerrar y volver a abrir", boton() == "COMPROBANDO…" and syncs == antes, boton())
toca(2)
check("  los demás mecas siguen a lo suyo", boton() == "EQUIPAR", boton())
toca(6)
evento.OnClientEvent:Fire("State", { paint = 1, build = false }) flush()
check("el estado lo aclara: si no se hizo, se puede volver a comprar", boton():find("FALTAN") ~= nil and veces(6) == 0, boton())
cobra(Catalogo.LISTA[6].precio)
suenan = cajas()
toca2()
check("  y otra duda vuelve a esperar", boton() == "COMPROBANDO…")
pon("MecaObraFin", 5000 + clock + 9) pon("MecaObra", 6)
evento.OnClientEvent:Fire("State", { paint = 1, build = { id = 6, left = 9, total = 20 } }) flush()
check("si se hizo: en obra y celebrada una vez", boton() == "MONTANDO 0:09" and veces(6) == 1 and cajas() == suenan + 1 and oido("hangar_compra").segundos == 9, boton())
evento.OnClientEvent:Fire("State", { paint = 1, build = { id = 6, left = 8, total = 20 } }) flush()
check("  y no más", veces(6) == 1)
cierra()
pon("MecaObra", nil) pon("MecaObraFin", nil)

print("Pintura de cada meca de geoda")
local function rotulo() return pieza("Pintura").Text end
local function pintura3D() for _, o in pieza("Visor"):GetDescendants() do local p = o:GetAttribute("Pintura") if p then return p end end return nil end
local Paints = load("shared/Mecha/MechaConfig").Paints
local function llama(n) return "Pintura: " .. Paints[n].name end
pon("MecaNivel", nil) pon("MecaEquipado", nil) pon("MecaSiguiente", 1) pon("MecaPrecio", P1) pon("MecasGeoda", "geo_granate,geo_aurora")
responde = function(_, n, id) return true, "", { id = id, pintura = n } end
abre("hud", "pintura")
evento.OnClientEvent:Fire("State", { paint = 3, pinturas = { geo_aurora = 5 } }) flush()
toca(1)
check("solo con mecas de geoda, los botes están", shown(pieza("Bote1")) and shown(pieza("Bote8")))
check("cada uno lleva la suya: esta, de fábrica", rotulo() == llama(1) and pintura3D() == 1, rotulo())
toca(2)
check("  y esta, la que dice el servidor", rotulo() == llama(5) and pintura3D() == 5, rotulo())
pieza("Bote4").Activated:Fire() flush()
local ultima = pedidas[#pedidas]
check("pinta el que se está viendo", ultima[1] == "Paint" and ultima[2] == 4 and ultima[3] == "geo_aurora" and rotulo() == llama(4) and pintura3D() == 4)
check("  y lo cuenta con su id", oido("meca_pintar").id == "geo_aurora" and oido("meca_pintar").pintura == 4)
toca(1)
check("  el otro no cambia", rotulo() == llama(1))
evento.OnClientEvent:Fire("State", { paint = 3 }) flush()
toca(2)
check("sin `pinturas` en el estado, todas de fábrica", rotulo() == llama(1), rotulo())
pon("MecaNivel", 2) pon("MecaSiguiente", 3)
evento.OnClientEvent:Fire("State", { paint = 3, pinturas = { geo_granate = 6 } }) flush()
toca(1)
check("los del hangar comparten la suya", rotulo() == llama(3))
pieza("Bote7").Activated:Fire() flush()
ultima = pedidas[#pedidas]
toca(2)
check("  se pide con su número y vale para todos", ultima[2] == 7 and ultima[3] == 1 and rotulo() == llama(7), rotulo())
toca(3)
check("  menos para los de geoda", rotulo() == llama(6), rotulo())
-- Dos mecas distintos con la primera petición en el aire: no se pierde ninguna.
responde = "tarda"
pieza("Bote2").Activated:Fire() flush()
local desde = #pedidas
pieza("Bote8").Activated:Fire() toca(1) pieza("Bote4").Activated:Fire() pieza("Bote5").Activated:Fire() flush()
check("varios botes seguidos: una petición a la vez", #pedidas == desde)
responde = function(_, n, id) return true, "", { id = id, pintura = n } end
coroutine.resume(dormido, true, "", { id = "geo_granate", pintura = 2 }) flush()
local mandadas = {}
for i = desde + 1, #pedidas do mandadas[tostring(pedidas[i][3])] = pedidas[i][2] end
check("  y al servidor le llega la última de cada uno", #pedidas == desde + 2 and mandadas["geo_granate"] == 8 and mandadas["1"] == 5)
-- Pintar no espera a una compra, ni la estorba.
window:FindFirstChild("Pestana1", true).Activated:Fire() flush()
cierra() pon("MecaSiguiente", 3) pon("MecaPrecio", P1) cobra(P1) abre() toca(3)
responde = "tarda"
toca2()
local compra = dormido
responde = function(_, n, id) return true, "", { id = id, pintura = n } end
Hangar.abrir("hud", 2) flush()
toca(1) pieza("Bote6").Activated:Fire() flush()
check("se puede pintar con una compra en el aire", pedidas[#pedidas][1] == "Paint" and rotulo() == llama(6))
Hangar.abrir("hud", 1) flush() toca(3)
check("  y la compra sigue esperando", boton() == "COMPRANDO…", boton())
coroutine.resume(compra, false, "No te llega", { motivo = "monedas" }) flush()
check("  hasta que contestan", boton():find("COMPRAR") ~= nil, boton())
cierra()
evento.OnClientEvent:Fire("State", { paint = 1 }) flush()
pon("MecaNivel", nil) pon("MecaEquipado", nil) pon("MecasGeoda", nil) pon("MecaSiguiente", 1) pon("MecaPrecio", P1)
responde = nil
advance(6)

------------------------------------------------------------------ MANDO
print("Mando")
local GuiService, UIS = services.GuiService, services.UserInputService
UIS.PreferredInput = Enum.PreferredInput.Gamepad
local function late() for _ = 1, 20 do services.RunService.Heartbeat:Fire(0.05) end flush() end
local function nombreDe(o) return o and o.Name or "nada" end
cobra(P1)
abre()
GuiService.SelectedObject = nil late()
check("empieza en el botón principal", nombreDe(GuiService.SelectedObject) == "Comprar", nombreDe(GuiService.SelectedObject))
pon("MecaNivel", 1) pon("MecaEquipado", nil)
Hangar.cerrar() flush() advance(0.5) abre() toca(1)
GuiService.SelectedObject = nil late()
check("si cambia de botón, el foco va al que se ve", nombreDe(GuiService.SelectedObject) == "Equipar", nombreDe(GuiService.SelectedObject))
toca(2)
check("  en el momento", nombreDe(GuiService.SelectedObject) == "Comprar", nombreDe(GuiService.SelectedObject))
check("el tirador del 3D no se puede elegir con mando", pieza("Girar").Selectable == false)
services.ContextActionService.bound.DrillverseCerrarVentana("DrillverseCerrarVentana", Enum.UserInputState.Begin) flush() advance(0.5)
check("B la cierra", not window.Visible)
abre()
UIS.PreferredInput = Enum.PreferredInput.Touch
check("de mando a dedo sigue abierta", window.Visible)
services.GuiService.ReducedMotionEnabled = true
cierra() abre()
check("con «reducir movimiento» abre igual", window.Visible)
services.GuiService.ReducedMotionEnabled = false
cierra()
UIS.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
pon("MecaNivel", nil)

------------------------------------------------------------------ PLATAFORMA, TABLÓN, ESTANDARTES Y BRAZOS
print("Plataforma")
CF.Lerp = function(a, b, k) return if k >= 1 then b else a end
local PreRender = services.RunService.PreRender
local function cuadros(segundos) for _ = 1, math.ceil(segundos / 0.1) do advance(0.1) for _, h in table.clone(PreRender.handlers) do h(0.1) end end flush() end
local function deMuestra()
	local n, m = 0, nil
	for _, c in workspace:GetChildren() do if c.Name == "MecaDeMuestra" then n += 1 m = c end end
	return n, m
end
pon("MecaNivel", nil) pon("MecaEquipado", nil) pon("MecasGeoda", nil) pon("MecaSiguiente", 1) pon("MecaPrecio", P1)
cobra(P1 / 4)
responde = nil
local cuerpoJugador = make("Model") cuerpoJugador.Name = "Yo"
local raizJugador = make("Part") raizJugador.Name = "HumanoidRootPart" raizJugador.Position = Vector3.new(400, 0, 0) raizJugador.Parent = cuerpoJugador
player.Character = cuerpoJugador
local losa = make("Part") losa.Name = "Losa" losa.Position = Vector3.new(0, 1, 0)
local centro = make("Attachment") centro.Name = "Centro" centro.WorldPosition = Vector3.new(0, 1, 0) centro.WorldCFrame = CFrame.new(0, 1, 0) centro.Parent = losa
losa.Parent = workspace losa:AddTag("MecaPlataforma")
local tablon = make("Part") tablon.Name = "Tablon" tablon.Parent = workspace tablon:AddTag("MecaTablon")
local telas = {}
for i = 1, 8 do local q = make("Part") q:SetAttribute("Meca", i) q.Parent = workspace q:AddTag("MecaEstandarte") telas[i] = q end
local brazos = {}
for _, s in { 1, -1 } do
	local b = make("Model") b:SetAttribute("Lado", s)
	local base = make("Part") base.Name = "Base" base.Anchored = true base.Parent = b
	local alto = make("Part") alto.Name = "Brazo" alto.Anchored = true alto.Parent = b
	local h = make("Motor6D") h.Name = "Hombro" h.C0 = CFrame.new(s, 2, 3) h.Parent = base
	local c = make("Motor6D") c.Name = "Codo" c.C0 = CFrame.new(s, 5, 6) c.Parent = alto
	b.Parent = workspace b:AddTag("MecaBrazo")
	table.insert(brazos, { modelo = b, base = base, alto = alto, h = h, c = c, h0 = h.C0, c0 = c.C0 })
end
cuadros(2.5)
check("lejos del hangar no hay modelo, ni tablón, ni nada por fotograma", deMuestra() == 0 and playerGui:FindFirstChild("TablonDeMecas") == nil and #PreRender.handlers == 0)
raizJugador.Position = Vector3.new(60, 0, 0)
cuadros(1.5)
local cuantos, muestra = deMuestra()
check("al acercarte sale uno solo: el siguiente, como meta", cuantos == 1 and #PreRender.handlers == 1, cuantos .. " " .. #PreRender.handlers)
local hechos = construidos
cobra(P1 / 2) cuadros(3)
check("ganar monedas no lo rehace", construidos == hechos and select(2, deMuestra()) == muestra)
local cartel = playerGui:FindFirstChild("TablonDeMecas")
local function dice(nombre) return cartel:FindFirstChild(nombre).Text end
check("el tablón: meca, precio y lo que falta", cartel ~= nil and dice("Nombre") == "Chatarrero" and dice("Precio") == load("shared/NumberFormat")(P1) and dice("Falta") == "TE FALTAN " .. load("shared/NumberFormat")(P1 / 2) and math.abs(cartel.Ahorro.Fill.Size.X.Scale - 0.5) < 0.01, dice("Falta"))
check("  está pegado a su pieza y se lee sin luz", cartel.Adornee == tablon and cartel.LightInfluence == 0)
local gris = telas[1].Color
check("sin mecas, los ocho estandartes en gris", gris == telas[8].Color)
cobra(P1)
check("cuando te llega, lo dice", dice("Falta") == "¡YA TE LLEGA!", dice("Falta"))
abre() toca(3) cuadros(0.3)
check("al mirar otro en la ventana, la plataforma enseña ese", construidos >= hechos + 2 and deMuestra() == 1)
toca(1)
responde = function(_, id) return true, "", { id = id, precio = P1, segundos = 12 } end
local piezas, listos = {}, {}
Eventos.conectar("montaje_pieza", function(i) table.insert(piezas, i) end)
Eventos.conectar("montaje_listo", function(i) table.insert(listos, i) end)
pulsa() advance(0.6) pulsa() flush()
pon("MecaObraFin", 5000 + clock + 12) pon("MecaObra", 1)
cierra()
cuadros(0.5)
check("al comprar, la plataforma lo monta aunque cierres la ventana", dice("Rotulo") == "EN OBRA" and string.find(dice("Falta"), "LISTO EN 0:1") ~= nil and deMuestra() == 1, dice("Falta"))
check("  los brazos se sueltan (menos su Base) y se mueven", brazos[1].alto.Anchored == false and brazos[1].base.Anchored == true)
cuadros(6)
local mitad = #piezas
local ordenadas = true
for i = 2, #piezas do if piezas[i].indice ~= piezas[i - 1].indice + 1 then ordenadas = false end end
check("a media obra, media lista de piezas, en orden", mitad >= 6 and mitad <= 12 and ordenadas and piezas[1].total == 18 and piezas[1].grupo == "piernas" and piezas[1].id == 1, mitad .. " de " .. (piezas[1] and piezas[1].total or 0))
cuadros(6)
pon("MecaNivel", 1) pon("MecaObra", nil) pon("MecaObraFin", nil) pon("MecaSiguiente", 2) pon("MecaPrecio", P2)
evento.OnClientEvent:Fire("MontajeListo", { id = 1 }) flush()
cuadros(2)
check("al terminar avisa una sola vez, con su sitio", #listos == 1 and listos[1].id == 1 and listos[1].posicion ~= nil)
check("  y se queda a la vista el recién montado, sin rehacerlo", deMuestra() == 1 and dice("Nombre") == "Rompepiedras")
check("  los brazos vuelven a su sitio exacto", brazos[1].h.C0.Position == brazos[1].h0.Position and brazos[2].c.C0.Position == brazos[2].c0.Position)
check("  y se enciende su estandarte, solo ese", telas[1].Color ~= gris and telas[2].Color == gris)
raizJugador.Position = Vector3.new(148, 0, 0) cuadros(1.5)
check("en el borde (148) no se quita", deMuestra() == 1)
raizJugador.Position = Vector3.new(400, 0, 0) cuadros(1.5)
check("al irte se quita todo lo suyo", deMuestra() == 0 and #PreRender.handlers == 0)
-- Llegar a media obra: lo ya puesto sale puesto y sin avisos.
piezas = {}
pon("MecaObraFin", 5000 + clock + Catalogo.LISTA[2].obra / 2) pon("MecaObra", 2)
raizJugador.Position = Vector3.new(60, 0, 0) cuadros(1.2)
check("si llegas a media obra no suenan todas las piezas de golpe", #piezas <= 3 and deMuestra() == 1 and dice("Nombre") == "Rompepiedras", tostring(#piezas))
services.GuiService.ReducedMotionEnabled = true
cuadros(1.2)
pon("MecaNivel", 2) pon("MecaObra", nil) pon("MecaObraFin", nil) pon("MecaSiguiente", 3)
evento.OnClientEvent:Fire("MontajeListo", { id = 2 }) flush() cuadros(1)
check("con «reducir movimiento» acaba igual", #listos == 2 and deMuestra() == 1)
services.GuiService.ReducedMotionEnabled = false
pon("MecaNivel", 8) pon("MecaSiguiente", nil) cuadros(0.3)
check("con los ocho, el tablón lo celebra", dice("Nombre") == "¡Tienes los ocho!" and telas[8].Color ~= gris)
local anchos = {}
for _, nombre in { "Rotulo", "Precio", "Nombre", "Falta" } do
	local l = cartel:FindFirstChild(nombre)
	if l.Size.Y.Offset < 40 then table.insert(anchos, nombre) end
end
check("letras del tablón de 40 puntos o más (0,8 studs)", #anchos == 0, table.concat(anchos, " "))
raizJugador.Position = Vector3.new(400, 0, 0) cuadros(1.5)
pon("MecaNivel", nil) pon("MecaEquipado", nil) pon("MecaSiguiente", 1) pon("MecaPrecio", P1)
responde = nil

------------------------------------------------------------------ PANTALLAS
print("Pantallas")
-- Lo que mide cada letra (milésimas de em) en las fuentes del juego: Montserrat (Gotham) y Fredoka One. En Studio, el
-- em es el TextSize entre 1,21: comprobado con capturas de la ventana de robots. Se añade un 4 % de margen.
local LETRAS = "ABCDEFGHIJKLMNÑOPQRSTUVWXYZabcdefghijklmnñopqrstuvwxyzáéíóúüÁÉÍÓÚ0123456789 .,:;…·×+-%¿?¡!«»()/"
local ANCHOS = { bold = "766 765 733 826 671 639 771 808 328 541 740 604 955 808 808 844 732 844 735 638 618 788 746 1163 714 676 671 617 690 591 692 631 387 700 691 301 307 660 301 1049 691 691 655 690 690 431 531 435 687 598 937 595 598 543 617 631 301 655 687 687 766 671 328 844 788 679 392 590 592 689 595 637 620 660 637 283 262 262 262 262 798 302 599 599 386 877 589 589 289 289 568 568 357 358 392", medium = "732 757 723 826 670 635 772 812 310 513 719 594 955 812 812 840 722 840 727 621 587 791 712 1126 673 647 657 598 682 571 682 612 353 690 681 279 284 616 279 1057 681 681 635 682 682 410 501 414 677 559 899 552 559 521 598 612 279 635 677 677 732 670 310 840 791 667 370 574 572 669 574 617 598 644 617 269 227 227 227 227 691 267 582 582 383 843 573 573 268 268 504 504 337 338 352", fredoka = "765 646 679 704 638 637 714 699 257 549 639 587 870 720 720 775 632 830 631 583 731 726 783 999 741 686 643 596 592 517 598 573 450 585 605 255 252 536 327 851 606 606 600 582 582 457 489 449 606 638 793 567 604 586 596 573 255 600 606 606 765 638 269 775 726 608 407 609 608 592 530 560 561 582 560 253 237 238 238 237 911 237 521 527 433 838 511 512 268 267 668 669 384 384 526" }
for fuente, lista in ANCHOS do
	local t, i = {}, 0
	local numeros = string.split(lista, " ")
	for _, c in utf8.codes(LETRAS) do i += 1 t[c] = tonumber(numeros[i]) / 1000 end
	ANCHOS[fuente] = t
end
local function largoDe(l, tam)
	local fuente = if type(l.FontFace) == "table" then (if string.find(l.FontFace[1], "Gotham") then (if l.FontFace[2] and l.FontFace[2].Name == "Bold" then "bold" else "medium") else "fredoka") else "fredoka"
	local suma = 0
	for _, c in utf8.codes(l.Text) do suma += ANCHOS[fuente][c] or 0.7 end
	return suma * tam / 1.21 * 1.04
end
local PANTALLAS = {
	{ 1920, 1080 }, { 1734, 762 }, { 1366, 768 }, { 1280, 720 }, { 1024, 768 }, { 1280, 620 }, { 932, 430 }, { 844, 390 }, { 812, 375 }, { 705, 338 }, { 667, 375 }, { 568, 320 }, { 480, 320 }, { 360, 696 }, { 390, 844 }, { 320, 568 },
}
-- En el juego la barra de Roblox se queda con 36 px de alto (Studio) o 58 (la de los móviles): se prueban las tres alturas.
for _, tam in table.clone(PANTALLAS) do
	table.insert(PANTALLAS, { tam[1], tam[2] - 36 })
	table.insert(PANTALLAS, { tam[1], tam[2] - 58 })
end
table.insert(PANTALLAS, { 480, 270 }) -- ya sin la barra: el móvil más pequeño del QA
local function letra(l)
	local _, _, w, h = rect(l)
	local limite = l:FindFirstChildOfClass("UITextSizeConstraint")
	local letras = math.max(1, utf8.len(l.Text) or #l.Text)
	if not l.TextScaled then return l.TextSize end
	return math.min(if limite then limite.MaxTextSize else 100, h, w / (letras * 0.6))
end
local DECORADO = { Retrato = true, Visor = true, Girar = true, Franja = true, Luz = true, Pieza = true, Fill = true }
local function mira(raiz)
	local mal = {}
	local function ver(c)
		for _, o in overlapsIn(c) do if not o:find("Cerco") and not o:find("Icon") then table.insert(mal, c.Name .. ": " .. o) end end
		for _, o in outside(c) do if not o:find("^Cerco") and not o:find("^Icon") and c.Name ~= "Cuerpo" then table.insert(mal, "fuera de " .. c.Name .. ": " .. o) end end
	end
	ver(raiz)
	for _, d in raiz:GetDescendants() do
		local clase = d.__props.ClassName
		if (clase == "Frame" or clase == "TextButton" or clase == "ScrollingFrame") and shown(d) and not DECORADO[d.Name] and not (d.__props.Parent and DECORADO[d.__props.Parent.Name]) then
			if clase ~= "ScrollingFrame" then ver(d) else for _, o in overlapsIn(d) do table.insert(mal, d.Name .. ": " .. o) end end
		end
	end
	return mal
end
-- La mina con el nombre más largo: es lo que más ocupa en la ayuda.
local Fields, larga = load("shared/Config/Fields"), 1
for i, campo in Fields do if type(i) == "number" and #campo.name > #Fields[larga].name then larga = i end end
pon("UltimaMina", larga)
print("  la mina de nombre más largo: " .. Fields[larga].name)
local CASOS = {
	{ "falta", 1, function() cobra(1234) end }, { "compra", 1, function() cobra(1e9) end }, { "bloqueado", 1, function() cobra(1234) end, 5 },
	{ "todos", 1, function() pon("MecaNivel", 8) pon("MecaSiguiente", nil) pon("MecaEquipado", 8) end }, { "ninguno", 2, function() end },
	{ "tres", 2, function() pon("MecaNivel", 3) pon("MecaEquipado", 2) end }, { "lleno", 2, function() pon("MecaNivel", 8) pon("MecaEquipado", 8) pon("MecasGeoda", "geo_granate,geo_aurora") end },
	{ "geoda", 2, function() pon("MecaNivel", 2) pon("MecasGeoda", "geo_granate") end, 3 },
	{ "duda", 1, function() cobra(1e9) dudar() end, nil, toca2 },
}
local modos = {}
for _, tam in PANTALLAS do
	setScreen(Vector2.new(tam[1], tam[2]))
	for _, caso in CASOS do
		pon("MecaNivel", nil) pon("MecaEquipado", nil) pon("MecasGeoda", nil) pon("MecaSiguiente", 1)
		evento.OnClientEvent:Fire("State", { paint = 1 }) flush()
		responde = nil
		caso[3]()
		abre("hud", caso[2])
		if caso[4] then toca(caso[4]) end
		if caso[5] then caso[5]() advance(5) end
		local k = scaleOf(window)
		local mal = mira(window)
		local fx, fy, fw, fh = rect(window)
		if compacta.Visible and (k ~= 1 or fx - 5 < 0 or fy - 5 < 0 or fx + fw + 5 > tam[1] or fy + fh + 5 > tam[2]) then table.insert(mal, "se sale de la pantalla") end
		if not compacta.Visible then
			local cy = fy + fh / 2
			if cy + (fh / 2 + 11) * k > tam[2] + 3 or cy - (fh / 2 + 11) * k < -3 or (fw + 22) * k > tam[1] + 2 then table.insert(mal, "grande fuera de la pantalla") end
		end
		for _, d in window:GetDescendants() do
			if d:IsA("GuiObject") and shown(d) and not DECORADO[d.Name] then
				local _, _, w, h = rect(d)
				if d:IsA("GuiButton") and math.min(w, h) * k < TOUCH_PX - 0.5 then table.insert(mal, string.format("botón pequeño %s %.0fx%.0f", d.Name, w * k, h * k)) end
				if d.__props.ClassName == "TextLabel" and d.Text ~= "" then
					if letra(d) * k < 11.9 then table.insert(mal, string.format("letra %.1f «%s»", letra(d) * k, d.Text)) end
					-- ¿Cabe? Con lo que mide de verdad cada letra.
					local enBoton = d.__props.Parent:IsA("GuiButton") and d.Name ~= "Pie" -- UiKit.button ya ajusta su letra al ancho
					if not d.TextScaled and d.AutomaticSize == nil and not enBoton then
						local largo = largoDe(d, d.TextSize)
						local lineas = if d.TextWrapped then math.max(1, math.floor(h / (d.TextSize * 1.18) + 0.1)) else 1
						if largo > w * lineas * (if lineas > 1 then 0.93 else 1) + 1 then table.insert(mal, string.format("no cabe «%s» (%.0f en %.0fx%d)", d.Text, largo, w, lineas)) end
						if h < d.TextSize * 1.05 then table.insert(mal, string.format("línea baja «%s» %.0f", d.Text, h)) end
					end
				end
			end
		end
		local _, _, ancho, alto = rect(pieza("Cuerpo"))
		for _, nombre in { "Foto", "Ficha", "Tira" } do -- la tira sobresale 4 px: ahí van los bordes de las casillas
			local x, y, w, h = rect(pieza(nombre))
			local ox, oy = rect(pieza("Cuerpo"))
			if x < ox - 4 or y < oy - 4 or x + w > ox + ancho + 4 or y + h > oy + alto + 4 then table.insert(mal, nombre .. " se sale de la página") end
		end
		-- Lo que hay que ver sin desplazar nada: el botón, la ayuda y el precio.
		local px, py, pw, ph = rect(if compacta.Visible then compacta:FindFirstChild("Pagina") else window)
		for _, nombre in { "Comprar", "Equipar", "Ayuda", "Precio", "Saldo", "Nombre" } do
			local o = pieza(nombre)
			if shown(o) then
				local x, y, w, h = rect(o)
				if x < px - 1 or x + w > px + pw + 1 or y < py - 1 or y + h > py + ph + 1 then table.insert(mal, string.format("%s queda %d px fuera de la vista", nombre, y + h - py - ph)) end
			end
		end
		local _, ty, _, th = rect(pieza("Tira"))
		if compacta.Visible and tam[1] > 340 and ty + th > py + ph + 6 then table.insert(mal, string.format("la tira queda %d px por debajo", ty + th - py - ph)) end
		local _, _, w, h = rect(pieza("Foto"))
		if math.min(w, h) < 105 then table.insert(mal, string.format("vista previa pequeña %dx%d", w, h)) end
		local modo = string.format("%dx%d %s x%.2f vista %dx%d", tam[1], tam[2], if compacta.Visible then "móvil" else "grande", k, w, h)
		if not table.find(modos, modo) then table.insert(modos, modo) end
		check(string.format("%dx%d · %s", tam[1], tam[2], caso[1]), #mal == 0, table.concat(mal, " | "):sub(1, 600))
		cierra()
	end
end
print(table.concat(modos, "\n"))
print(string.format("\n%d bien, %d mal", passed, failed))
