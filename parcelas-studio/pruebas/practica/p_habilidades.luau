-- @con sala_comun.luau
-- Comprar y equipar habilidades dentro de la sala, con la ventana y el servicio del servidor de verdad (la partida es de
-- mentira: qa_practica_habilidades la prueba con el DataService real). Táctil, teclado y mando, con red lenta y a la primera.
local K, U = Enum.KeyCode, Enum.UserInputType
local UIS, RS = game:GetService("UserInputService"), game:GetService("ReplicatedStorage")
local gui = JUGADOR.PlayerGui
local Combat, Lista = CARGA("shared/Config/Combat"), CARGA("shared/Config/PracticaHabilidades")
CARGA("shared/Config/Practica").esProbador = function() return true end

------------------------------------------------------------------ EL SERVIDOR
local remotes = RS:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name, remotes.Parent = "Remotes", RS
end
local datos = Instance.new("Folder")
local dinero = Instance.new("NumberValue")
datos.Name, dinero.Name, dinero.Parent, datos.Parent = "leaderstats", "Monedas", datos, JUGADOR
local partida = { coins = 0 }
local guarda, resultado, cobros = 0, "bien", 0
local function copia(t) if type(t) ~= "table" then return t end local o = {} for k, v in t do o[k] = copia(v) end return o end
local enCurso, alGuardar, viajando = false, nil, false
local Datos = {
	get = function() return partida end, abierta = function() return not viajando end,
	confirmar = function(_, cambio, cuando)
		if enCurso then return false, "ocupado" end
		local d = copia(partida)
		local ok, motivo = cambio(d)
		if ok == false then return false, motivo end
		enCurso = true
		if guarda > 0 then task.wait(guarda) end
		enCurso = false
		if resultado == "mal" then return false, "guardado" end
		cobros += 1
		if resultado == "incierto" then
			partida.coins = d.coins
			alGuardar = function() partida.habilidades = d.habilidades cuando() end
			enCurso = true
			return false, "incierto"
		end
		partida.coins, partida.habilidades = d.coins, d.habilidades
		return true
	end,
}
local Juego = { sync = function() dinero.Value = partida.coins end }
-- Con las mismas líneas que van en init.server.
local arranca = assert(loadstring("local Services, GameService, DataService = ... ; " .. ARRANQUES.servidor))
arranca(MODULES["server/Services/PracticaHabilidadesService"].Parent, Juego, Datos)
CORRE(0.7)
local remoto = remotes.PracticaHabilidades
-- La red: ida y vuelta. Con `corta`, la petición se pierde.
local ida, vuelta, corta, llegan = 0, 0, false, 0
local atiende = remoto.OnServerInvoke
remoto.OnServerInvoke = function(_, ...)
	llegan += 1
	if ida > 0 then task.wait(ida) end
	if corta then task.wait(1) error("se ha cortado") end
	local r = table.pack(atiende(JUGADOR, ...))
	if vuelta > 0 then task.wait(vuelta) end
	return table.unpack(r, 1, r.n)
end

local function rico(n) partida.coins = n Juego.sync() end
local function limpia(n)
	partida.habilidades, enCurso, alGuardar = nil, false, nil
	guarda, resultado, ida, vuelta, corta = 0, "bien", 0, 0, false
	rico(n)
	atiende(JUGADOR, "Equipar", "Quake") -- repinta sus atributos
end

------------------------------------------------------------------ LA SALA
PERSONAJE("Motor6D", CFrame.new(10, 3, 20))
TALADRO(3) -- el suyo trae Cadena Eléctrica
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(0.2)
ES("se entra", Practicar.entra(), DICHO[#DICHO])
CENTRO = workspace.PracticaCombate.Suelo.Position + Vector3.new(0, 1, 0)
CORRE(0.3)
TECLA(K.K, true) TECLA(K.K, false)
ES("se empieza con la gratis, no con la del taladro", Practicar.habilidad() == "Quake", Practicar.habilidad())
local Tienda = CARGA("client/Controllers/PracticaTienda")
local function v(nombre) return gui.PracticaHabilidades.Ventana:FindFirstChild(nombre) end
local function toca(nombre) task.spawn(function() v(nombre).Activated:Fire() end) end
local function dice(nombre)
	for _, o in v(nombre):GetDescendants() do if o:IsA("TextLabel") and o.Text ~= "" then return o.Text end end
	return ""
end
local function estado(id) return v(id).Estado.Text end
local function tecla(k) TECLA(k, true) TECLA(k, false) CORRE(0.05) end
local function abre() if not Tienda.abierta() then tecla(K.H) end end

limpia(1000)
abre()
ES("H abre la ventana", Tienda.abierta() and v("Titulo").Text == "HABILIDADES")
ES("sale elegida la que llevas", estado("Quake") == "LA LLEVAS" and dice("Comprar") == "LA LLEVAS" and not v("Probar").Visible, dice("Comprar"))
local todas = true
for _, def in Lista.LISTA do todas = todas and v(def.id) ~= nil and v(def.id).Nombre.Text == Combat.Abilities[def.id].name end
ES("están las seis, con su nombre", todas)
toca("Comprar")
CORRE(0.1)
ES("tocar «LA LLEVAS» no pide nada", llegan == 0, llegan)

-- Elegir y probar no cuesta.
toca("Whirl")
CORRE(0.05)
ES("al elegir otra: su precio y su frase", string.find(dice("Comprar"), "COMPRAR", 1, true) ~= nil and v("Frase").Text == Lista.porId.Whirl.frase and v("Probar").Visible, dice("Comprar"))
toca("Probar")
CORRE(0.6)
ES("PROBAR cierra la ventana y te la pone", not Tienda.abierta() and Practicar.habilidad() == "Whirl", Practicar.habilidad())
local usada = nil
CARGA("shared/PracticaEventos").conectar("habilidad", function(info) usada = info.id end)
tecla(K.R)
CORRE(0.3)
ES("y se puede usar", usada == "Whirl", usada)
ES("sin cobrar ni pedir nada", partida.coins == 1000 and llegan == 0 and partida.habilidades == nil)
abre()
ES("al volver sigue elegida, como PROBANDO", estado("Whirl") == "PROBANDO" and string.find(dice("Comprar"), "COMPRAR", 1, true) ~= nil, estado("Whirl"))
toca("Comprar")
CORRE(0.1)
ES("sin monedas, dice cuántas faltan y no cobra", v("Frase").Text == "Te faltan " .. CARGA("shared/NumberFormat")(4500) .. " monedas" and partida.coins == 1000 and cobros == 0, v("Frase").Text)
toca("Quake")
CORRE(0.05)
ES("volver a la tuya: EQUIPAR", dice("Comprar") == "EQUIPAR", dice("Comprar"))
toca("Comprar")
CORRE(0.1)
ES("y vuelves a llevarla", Practicar.habilidad() == "Quake" and dice("Comprar") == "LA LLEVAS", Practicar.habilidad())

------------------------------------------------------------------ UN TOQUE, UN COBRO
local P = Enum.PreferredInput
for _, aparato in { "Touch", "KeyboardAndMouse", "Gamepad" } do
	UIS.PreferredInput = P[aparato]
	for _, red in { { 0, 0, 0 }, { 0.05, 0.1, 0.05 }, { 0.2, 0.6, 0.3 }, { 0.1, 2.5, 0.1 } } do
		for _, separa in { 0, 0.05, 0.18, 0.4, 1 } do
			limpia(1000000)
			ida, guarda, vuelta = red[1], red[2], red[3]
			abre()
			toca("Charge")
			CORRE(0.05)
			cobros = 0
			for _ = 1, 4 do
				toca("Comprar")
				if separa > 0 then CORRE(separa) end
			end
			CORRE(6)
			local caso = string.format("%s, red %.2f/%.2f/%.2f, cada %.2f s", aparato, red[1], red[2], red[3], separa)
			if cobros ~= 1 or partida.coins ~= 1000000 - 450 then ES(caso .. ": un solo cobro", false, cobros .. " " .. partida.coins) end
			if Practicar.habilidad() ~= "Charge" or estado("Charge") ~= "LA LLEVAS" or dice("Comprar") ~= "LA LLEVAS" then ES(caso .. ": ya la llevas", false, dice("Comprar")) end
		end
	end
	ES(aparato .. ": 20 rachas de cuatro toques, un cobro en cada una", true)
end
limpia(1000000)
ida, guarda, vuelta = 0.2, 0.5, 0.2
abre()
toca("Chain")
CORRE(0.05)
toca("Comprar")
CORRE(0.1)
ES("mientras espera dice «Comprando…»", dice("Comprar") == "Comprando…", dice("Comprar"))
toca("Whirl")
CORRE(0.05)
toca("Comprar")
CORRE(0.5)
ES("otra a la vez no se cobra: espera", v("Frase").Text == "Espera: se está guardando otra compra", v("Frase").Text)
CORRE(3)
ES("al final, solo la primera", partida.coins == 1000000 - 27000 and partida.habilidades.propias.Chain and not partida.habilidades.propias.Whirl)
ES("la recién comprada queda puesta", Practicar.habilidad() == "Chain" and JUGADOR:GetAttribute("HabilidadPuesta") == "Chain")

-- El guardado falla, la red se corta o la respuesta se pierde.
limpia(1000000)
cobros, resultado = 0, "mal"
toca("Laser")
toca("Comprar")
CORRE(0.5)
ES("si no se guarda: no cobra y lo dice", partida.coins == 1000000 and v("Frase").Text == "No se ha podido guardar. No has pagado nada: prueba otra vez", v("Frase").Text)
resultado, corta = "bien", true
toca("Comprar")
CORRE(2)
ES("si se corta la red: no dice que esté pagado ni que no", string.find(v("Frase").Text, "No la pagues otra vez", 1, true) ~= nil, v("Frase").Text)
corta, resultado = false, "incierto"
toca("Comprar")
CORRE(0.5)
ES("si queda en duda, lo dice", string.find(v("Frase").Text, "se está guardando", 1, true) ~= nil, v("Frase").Text)
CORRE(1)
toca("Comprar")
CORRE(0.5)
ES("insistir no cobra otra vez", cobros == 1 and partida.coins == 1000000 - 110000, cobros .. " " .. partida.coins)
Tienda.alterna()
enCurso, resultado = false, "bien"
alGuardar()
CORRE(0.2)
ES("al confirmarse entra sola, con la ventana cerrada", Practicar.habilidad() == "Laser" and JUGADOR:GetAttribute("HabilidadesMias") == "Quake,Laser", Practicar.habilidad())

------------------------------------------------------------------ LA ÚLTIMA ELECCIÓN (josemi, 25-12, 08:26)
local EQUIPA = "Espera: se está guardando tu compra. Después podrás cambiar"
local function enMano() -- las tarjetas que dicen que la llevas: tiene que ser una, y la de verdad
	local n, cual = 0, nil
	for _, def in Lista.LISTA do
		if estado(def.id) == "LA LLEVAS" or estado(def.id) == "PROBANDO" then n, cual = n + 1, def.id end
	end
	return n == 1 and cual == Practicar.habilidad()
end
for _, aparato in { "Touch", "KeyboardAndMouse", "Gamepad" } do
	UIS.PreferredInput = P[aparato]
	limpia(1000000)
	CORRE(5) -- el freno recuerda unos segundos lo último cobrado
	if not Tienda.abierta() then abre() end
	toca("Charge") toca("Comprar") CORRE(0.3)
	-- De viaje, el servidor dice que no: nada cambia en la mano ni en la ventana.
	viajando = true
	toca("Quake") toca("Comprar") CORRE(0.3)
	ES(aparato .. ": equipar de viaje se rechaza y sigues con la tuya", Practicar.habilidad() == "Charge" and JUGADOR:GetAttribute("HabilidadPuesta") == "Charge" and dice("Comprar") == "EQUIPAR" and enMano() and v("Frase").Text == "Ahora no se puede: espera a llegar", Practicar.habilidad() .. " " .. v("Frase").Text)
	viajando = false
	-- Con la red lenta, hasta que contesta no la llevas.
	ida, vuelta = 0.4, 0.4
	local antes = llegan
	toca("Comprar") CORRE(0.2) toca("Comprar") CORRE(0.1)
	ES(aparato .. ": mientras espera, «EQUIPANDO…» y la de antes en la mano", dice("Comprar") == "EQUIPANDO…" and Practicar.habilidad() == "Charge" and enMano() and llegan == antes + 1, dice("Comprar") .. " " .. Practicar.habilidad())
	CORRE(1)
	ES(aparato .. ": al contestar, la llevas", dice("Comprar") == "LA LLEVAS" and Practicar.habilidad() == "Quake" and enMano(), Practicar.habilidad())
	ida, vuelta = 0, 0
	-- Compra de seis segundos y, a medias, equipar otra: se espera, y al acabar se puede.
	guarda = 6
	toca("Giga") toca("Comprar") CORRE(0.5)
	antes = llegan
	toca("Charge") toca("Comprar") CORRE(0.2)
	ES(aparato .. ": con una compra a medias no se equipa, y lo dice", llegan == antes and Practicar.habilidad() == "Quake" and v("Frase").Text == EQUIPA and dice("Comprar") == "EQUIPAR", v("Frase").Text)
	toca("Giga") CORRE(4) toca("Comprar") CORRE(0.1) -- pasado el freno: la petición de más no da por acabada la primera
	toca("Charge") toca("Comprar") CORRE(0.1)
	ES(aparato .. ": tampoco tras insistir en la compra", Practicar.habilidad() == "Quake" and v("Frase").Text == EQUIPA, v("Frase").Text)
	CORRE(3)
	guarda = 0
	ES(aparato .. ": acaba puesta la comprada, aquí y en la partida", Practicar.habilidad() == "Giga" and partida.habilidades.puesta == "Giga" and enMano(), Practicar.habilidad())
	toca("Comprar") CORRE(0.2)
	ES(aparato .. ": y ya se puede cambiar", Practicar.habilidad() == "Charge" and partida.habilidades.puesta == "Charge" and enMano(), Practicar.habilidad())
	-- PROBAR otra: solo esa sale como la que tienes en la mano, y equipar la tuya no pide nada.
	toca("Whirl") toca("Probar") CORRE(0.2) abre()
	antes = llegan
	ES(aparato .. ": tras PROBAR, la tuya no dice «LA LLEVAS»", estado("Whirl") == "PROBANDO" and estado("Charge") == "TUYA" and enMano(), estado("Charge"))
	toca("Charge") CORRE(0.05)
	local boton = dice("Comprar")
	toca("Comprar") CORRE(0.1)
	ES(aparato .. ": y se vuelve a ella sin pedir nada", boton == "EQUIPAR" and dice("Comprar") == "LA LLEVAS" and Practicar.habilidad() == "Charge" and llegan == antes and enMano(), boton)
	-- PROBAR con una compra a medias: al confirmarse no te quita la que pruebas.
	guarda = 2
	toca("Laser") toca("Comprar") CORRE(0.3)
	toca("Whirl") toca("Probar") CORRE(3)
	guarda = 0
	abre()
	ES(aparato .. ": lo que se confirma no te quita la que pruebas", Practicar.habilidad() == "Whirl" and partida.habilidades.puesta == "Laser" and estado("Laser") == "TUYA" and enMano(), Practicar.habilidad())
	Tienda.alterna()
	Practicar.sale() CORRE(0.5) Practicar.entra() CORRE(0.3)
	ES(aparato .. ": al volver a entrar, la equipada", Practicar.habilidad() == "Laser", Practicar.habilidad())
	abre()
	-- En duda, tampoco se equipa hasta que consta. Rechazada, sí.
	resultado = "incierto"
	toca("Chain") toca("Comprar") CORRE(0.3)
	toca("Charge") toca("Comprar") CORRE(0.2)
	ES(aparato .. ": en duda, se espera", Practicar.habilidad() == "Laser" and v("Frase").Text == EQUIPA, v("Frase").Text)
	enCurso, resultado = false, "bien"
	alGuardar() CORRE(0.2)
	toca("Comprar") CORRE(0.2)
	ES(aparato .. ": cuando consta, ya se puede", partida.habilidades.propias.Chain and Practicar.habilidad() == "Charge" and enMano(), Practicar.habilidad())
	limpia(1000000)
	CORRE(5)
	toca("Charge") toca("Comprar") CORRE(0.3)
	resultado = "mal"
	toca("Giga") toca("Comprar") CORRE(0.3)
	resultado = "bien"
	toca("Quake") toca("Comprar") CORRE(0.2)
	ES(aparato .. ": tras una compra rechazada se equipa igual", Practicar.habilidad() == "Quake" and partida.coins == 1000000 - 450 and enMano(), Practicar.habilidad())
end
limpia(1000000)
CORRE(5)
toca("Laser") toca("Comprar") CORRE(0.3) Tienda.alterna()

------------------------------------------------------------------ CON LA VENTANA ABIERTA
abre()
usada = nil
for _, k in { K.R, K.F, K.Q, K.C, K.ButtonX, K.ButtonY, K.ButtonB, K.ButtonL2, K.T, K.V } do tecla(k) end
UIS.InputBegan:Fire({ UserInputType = U.MouseButton1, KeyCode = K.Unknown, Position = Vector3.zero }, false)
UIS.InputEnded:Fire({ UserInputType = U.MouseButton1, KeyCode = K.Unknown, Position = Vector3.zero }, false)
CORRE(0.3)
ES("con ella abierta, los mandos no luchan", usada == nil and Tienda.abierta())
tecla(K.DPadLeft)
ES("la cruceta no la cierra: con mando sirve para moverse", Tienda.abierta())
game:GetService("GuiService").MenuIsOpen = true
tecla(K.H)
ES("con el menú de Roblox abierto, H no hace nada", Tienda.abierta())
game:GetService("GuiService").MenuIsOpen = false
tecla(K.H)
ES("H la cierra", not Tienda.abierta() and not v("Titulo").Parent.Visible)
tecla(K.DPadLeft)
ES("y con mando se abre con la cruceta a la izquierda", Tienda.abierta())
toca("Cerrar")
CORRE(0.05)
ES("la X la cierra", not Tienda.abierta())
abre()
local nave = CARGA("client/Controllers/Controles")
ES("y B, por el camino de todas las ventanas", nave.close(v("Titulo").Parent) and not Tienda.abierta())
abre()
Practicar.sale()
CORRE(0.5)
ES("al salir de la sala se cierra", not Tienda.abierta() and not gui.PracticaHabilidades.Ventana.Visible)
Tienda.alterna()
ES("fuera de la sala no se abre", not Tienda.abierta())
ES("se vuelve a entrar", Practicar.entra(), DICHO[#DICHO])
ES("y llevas la que compraste", Practicar.habilidad() == "Laser", Practicar.habilidad())
local n = 0
for _, o in gui:GetChildren() do if o.Name == "PracticaHabilidades" then n += 1 end end
ES("una sola ventana, por muchas veces que entres", n == 1, n)
Practicar.sale()
CORRE(0.5)

-- Sin la parte del servidor: como hasta ahora, la del taladro y sin botón.
remoto.Parent = nil
JUGADOR:SetAttribute("HabilidadPuesta", nil)
ES("sin servidor se entra igual", Practicar.entra(), DICHO[#DICHO])
CORRE(0.2)
ES("con la habilidad de tu taladro", Practicar.habilidad() == Combat.DrillStyles[3].ability, Practicar.habilidad())
ES("y sin el botón HABILIDADES", gui.PracticaCombate:FindFirstChild("tienda", true) == nil)
tecla(K.H)
ES("ni H hace nada", not Tienda.abierta())
Practicar.sale()
CORRE(0.3)
ES("sin avisos", #AVISOS == 0, AVISOS[1])
RESUMEN()
