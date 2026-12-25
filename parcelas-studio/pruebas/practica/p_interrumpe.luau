-- @con sala_comun.luau
-- Interrumpir no es soltar (josemi, 25-12, 06:50): con Golpe, Guardia o los dos pulsados, nada de lo que corta la
-- práctica lanza un golpe, ni en ese momento ni al levantar el dedo después. En táctil, teclado, ratón y mando, a
-- medio pulsar y con la carga llena, y con cada habilidad puesta.
local V, K, U = Vector3.new, Enum.KeyCode, Enum.UserInputType
local UIS, GuiService = game:GetService("UserInputService"), game:GetService("GuiService")
local Eventos, Combat = CARGA("shared/PracticaEventos"), CARGA("shared/Config/Combat")
local gui = JUGADOR.PlayerGui
PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode.UserChoice)
local chat = Instance.new("ChatInputBarConfiguration")
chat.IsFocused, chat.Parent = false, game:GetService("TextChatService")
-- La ventana de habilidades: lo justo para abrirla y cerrarla.
local abierta, equipada = false, "Quake"
SUSTITUTOS["client/Controllers/PracticaTienda"] = {
	hay = function() return true end, equipada = function() return equipada end, start = function() end, stop = function() abierta = false end,
	abierta = function() return abierta end, alterna = function() abierta = not abierta end,
}
PERSONAJE("Motor6D", CFrame.new(10, 3, 20))
TALADRO(3)
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(0.2)

local cuenta, fase = { golpes = 0, perfora = 0, habilidad = 0 }, nil
Eventos.conectar("golpe", function() cuenta.golpes += 1 end)
Eventos.conectar("fallo", function() cuenta.golpes += 1 end)
Eventos.conectar("habilidad", function() cuenta.habilidad += 1 end)
Eventos.conectar("carga", function(info)
	fase = info.fase
	if info.fase == "suelta" then cuenta.perfora += 1 end
end)
local cubierto = false
Eventos.conectar("guardia", function(info) cubierto = info.activa end)

local function dedo() return { UserInputType = U.Touch, KeyCode = K.Unknown, Position = Vector3.zero, UserInputState = Enum.UserInputState.Begin } end
-- Cada aparato: pulsar Golpe y Guardia como llegan de verdad. Devuelve cómo se suelta.
local function tecla(key)
	return function()
		PULSADOS[key] = true
		TECLA(key, true)
		return function() PULSADOS[key] = nil TECLA(key, false) end
	end
end
local function toque(boton)
	return function()
		local d = dedo()
		gui.PracticaCombate.Mandos.Acciones[boton].InputBegan:Fire(d)
		return function(corte)
			d.UserInputState = if corte then Enum.UserInputState.Cancel else Enum.UserInputState.End
			UIS.InputEnded:Fire(d, false)
		end
	end
end
local function clic()
	local input = { UserInputType = U.MouseButton1, KeyCode = K.Unknown, Position = V(640, 400, 0) }
	UIS.InputBegan:Fire(input, false)
	return function() UIS.InputEnded:Fire(input, false) end
end
local P = Enum.PreferredInput
local APARATOS = {
	{ "tactil", P.Touch, toque("Golpe"), toque("Guardia") },
	{ "teclado", P.KeyboardAndMouse, tecla(K.F), tecla(K.C) },
	{ "raton", P.KeyboardAndMouse, clic, tecla(K.C) },
	{ "mando", P.Gamepad, tecla(K.ButtonR2), tecla(K.ButtonL2) },
}
local CORTES = {
	{ "menu de Roblox", function() GuiService.MenuIsOpen = true GuiService.MenuOpened:Fire() end, function() GuiService.MenuIsOpen = false GuiService.MenuClosed:Fire() end },
	{ "escribir", function() UIS.TextBoxFocused:Fire() end, function() UIS.TextBoxFocusReleased:Fire() end },
	{ "chat", function() chat.IsFocused = true end, function() chat.IsFocused = false end },
	{ "perder la ventana", function() UIS.WindowFocusReleased:Fire() end, function() UIS.WindowFocused:Fire() end },
	{ "desconectar el mando", function() UIS.GamepadDisconnected:Fire(U.Gamepad1) end, function() end },
	{ "ventana de habilidades", function() TECLA(K.H, true) TECLA(K.H, false) end, function() abierta = false end },
}
local function quieto()
	for _ = 1, 8 do
		if gui.PracticaCombate.rival.Letra.Text == "RIVAL: QUIETO" then return true end
		TECLA(K.T, true) TECLA(K.T, false)
		CORRE(0.06)
	end
	return false
end
local function letra(b) for _, o in b:GetDescendants() do if o:IsA("TextLabel") and string.find(o.Text, "RIVAL") then o.Name = "Letra" end end end

local HABILIDADES = { "Quake", "Charge", "Chain", "Whirl", "Laser", "Giga" }
for _, id in HABILIDADES do assert(Combat.Abilities[id], id) end
local vueltas = 0
for _, a in APARATOS do
	local nombre, golpe, guardia = a[1], a[3], a[4]
	UIS.PreferredInput = a[2]
	ES(nombre .. ": se entra", Practicar.entra(), DICHO[#DICHO])
	CENTRO = workspace.PracticaCombate.Suelo.Position + V(0, 1, 0)
	CORRE(0.3)
	TECLA(K.K, true) TECLA(K.K, false)
	CORRE(0.1)
	letra(gui.PracticaCombate.rival)
	ES(nombre .. ": con el rival quieto", quieto())
	CORRE(1)
	for i, id in HABILIDADES do
		Practicar.habilidad(id)
		equipada = id
		ES(nombre .. ": lleva " .. id, Practicar.habilidad() == id)
		for _, c in CORTES do
			-- Con la primera habilidad, todos los casos; con las demás, el que fallaba.
			for _, pulsado in if i == 1 then { "golpe", "guardia", "los dos" } else { "golpe" } do
				for _, tiempo in if pulsado ~= "golpe" then { 0.7 } elseif i == 1 then { 0.2, 0.5, 1.7 } else { 1.7 } do
					CORRE(0.8)
					vueltas += 1
					fase = nil
					local antes, sueltas = table.clone(cuenta), {}
					if pulsado ~= "golpe" then
						table.insert(sueltas, guardia())
						CORRE(0.2)
					end
					if pulsado ~= "guardia" then table.insert(sueltas, golpe()) end
					CORRE(tiempo)
					local caso = nombre .. ", " .. id .. ", " .. pulsado .. " " .. tiempo .. " s, " .. c[1]
					if pulsado == "golpe" and tiempo == 1.7 and fase ~= "lista" then ES(caso .. ": llega a cargar", false, fase) end
					if pulsado == "guardia" and not cubierto then ES(caso .. ": se cubre", false) end
					local cargaba = fase ~= nil
					c[2]()
					CORRE(0.4)
					if cubierto then ES(caso .. ": la guardia baja", false) end
					c[3]()
					CORRE(0.1)
					for _, suelta in sueltas do suelta() end
					CORRE(0.5)
					-- Solo cuenta el golpe que se dio al pulsar.
					local dados = if pulsado == "guardia" then 0 else 1
					if cuenta.golpes - antes.golpes > dados then ES(caso .. ": ni un golpe de más", false, cuenta.golpes - antes.golpes) end
					if cuenta.perfora ~= antes.perfora then ES(caso .. ": no perfora", false) end
					if cuenta.habilidad ~= antes.habilidad then ES(caso .. ": no sale la habilidad", false) end
					if cargaba and fase ~= "cancela" then ES(caso .. ": la carga se cancela", false, fase) end
				end
			end
		end
	end
	-- Un dedo que corta el sistema no es un dedo que se levanta. Y soltar de verdad sigue lanzando la carga.
	if nombre == "tactil" then
		for _, corte in { true, false } do
			CORRE(1.2)
			local antes = cuenta.perfora
			local suelta = golpe()
			CORRE(1.7)
			suelta(corte)
			CORRE(0.6)
			ES(if corte then "tactil: si el sistema corta el dedo, no perfora" else "tactil: al levantarlo tú, sí", cuenta.perfora - antes == (if corte then 0 else 1), cuenta.perfora - antes)
		end
		-- Dos dedos en el mismo botón: manda el primero.
		CORRE(1.2)
		local antes = cuenta.golpes
		local uno = golpe()
		CORRE(0.1)
		local dos = golpe()
		CORRE(0.05)
		dos()
		CORRE(0.8)
		ES("tactil: un segundo dedo en Golpe ni pega ni suelta", cuenta.golpes - antes == 1 and fase == "empieza", (cuenta.golpes - antes) .. " " .. tostring(fase))
		UIS.WindowFocusReleased:Fire()
		uno()
		CORRE(0.5)
	end
	CORRE(1)
	local antes = cuenta.golpes
	local suelta = golpe()
	CORRE(0.05)
	suelta()
	CORRE(0.6)
	ES(nombre .. ": después se puede golpear", cuenta.golpes == antes + 1, cuenta.golpes - antes)
	Practicar.sale()
	CORRE(0.5)
end
ES("todas las vueltas hechas", vueltas == 4 * 6 * (5 + 5), vueltas)
-- Escribir una P en el chat no te mete en la sala.
chat.IsFocused = true
TECLA(K.P, true) TECLA(K.P, false)
CORRE(0.2)
ES("escribir una P en el chat no abre la sala", not Practicar.dentro())
chat.IsFocused = false
ES("sin avisos", #AVISOS == 0, AVISOS[1])
RESUMEN()
