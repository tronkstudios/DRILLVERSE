-- @con sala_comun.luau
-- El mismo fotograma en que un viaje te lleva (josemi, 25-12, 07:27): entre que llega «Viajando», o ya estás en el
-- destino, y el siguiente RenderStepped aún se puede soltar o pulsar un botón. Nada de eso pega, ni carga, ni gasta nada.
-- Y los tres cabos sueltos del mismo mensaje: movimiento reducido con el empujón a medias, R3 tras un corte breve y la
-- puerta de un modelo al que le quitan la etiqueta antes de tener piezas.
local V, K, U = Vector3.new, Enum.KeyCode, Enum.UserInputType
local UIS, GuiService = game:GetService("UserInputService"), game:GetService("GuiService")
local Eventos = CARGA("shared/PracticaEventos")
local gui = JUGADOR.PlayerGui
local chat = Instance.new("ChatInputBarConfiguration")
chat.IsFocused, chat.Parent = false, game:GetService("TextChatService")
local character, humanoid, root = PERSONAJE("Motor6D", CFrame.new(10, 3, 20))
TALADRO(3)
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(0.2)

local fases, dados = {}, 0
Eventos.conectar("carga", function(info) table.insert(fases, info.fase) end)
for _, que in { "golpe", "fallo", "habilidad", "esquiva" } do Eventos.conectar(que, function() dados += 1 end) end
local ORIGEN, DESTINO = CFrame.new(10, 3, 20), CFrame.new(104, 3, -92)

-- Cómo se pulsa cada botón y cómo llega el soltarlo.
local function toque(boton)
	return function()
		local d = { UserInputType = U.Touch, KeyCode = K.Unknown, Position = Vector3.zero, UserInputState = Enum.UserInputState.Begin }
		gui.PracticaCombate.Mandos.Acciones[boton].InputBegan:Fire(d)
		return function() d.UserInputState = Enum.UserInputState.End UIS.InputEnded:Fire(d, false) end
	end
end
local function tecla(key)
	return function()
		TECLA(key, true)
		return function() TECLA(key, false) end
	end
end
local function clic()
	local input = { UserInputType = U.MouseButton1, KeyCode = K.Unknown, Position = V(640, 400, 0) }
	UIS.InputBegan:Fire(input, false)
	return function() UIS.InputEnded:Fire(input, false) end
end
local GOLPES = { { "Golpe táctil", toque("Golpe") }, { "F", tecla(K.F) }, { "clic", clic }, { "R2", tecla(K.ButtonR2) } }
local VIAJES = {
	{ "llega Viajando", function() JUGADOR:SetAttribute("Viajando", true) end },
	{ "ya en el destino", function() character:PivotTo(DESTINO) end },
	{ "las dos cosas", function() JUGADOR:SetAttribute("Viajando", true) character:PivotTo(DESTINO) end },
}
local function letra()
	for _, o in gui.PracticaCombate.rival:GetDescendants() do
		if o:IsA("TextLabel") and string.find(o.Text, "RIVAL", 1, true) then return o.Text end
	end
end
local function prepara(n)
	JUGADOR:SetAttribute("Viajando", nil)
	character:PivotTo(ORIGEN)
	CORRE(4.3)
	ES(n .. ": se entra", Practicar.entra(), DICHO[#DICHO])
	CENTRO = workspace.PracticaCombate.Suelo.Position + V(0, 1, 0)
	CORRE(0.3)
	TOCA(K.K, 0.05)
	CORRE(0.1)
	-- Con el rival quieto: si no, un golpe suyo cortaría la carga antes que el viaje.
	for _ = 1, 8 do
		if letra() == "RIVAL: QUIETO" then break end
		TOCA(K.T, 0.05)
		CORRE(0.06)
	end
	ES(n .. ": con el rival quieto", letra() == "RIVAL: QUIETO", letra())
	CORRE(1)
	fases, dados = {}, 0
end
for _, g in GOLPES do
	for _, v in VIAJES do
		local n = g[1] .. ", " .. v[1]
		prepara(n)
		local suelta = g[2]()
		CORRE(1.7)
		ES(n .. ": llega a cargar", table.concat(fases, ",") == "empieza,lista", table.concat(fases, ","))
		local antes, giro = dados, JUGADOR:GetAttribute("Spin")
		v[2]()
		suelta() -- en el mismo fotograma, antes de RenderStepped
		ES(n .. ": al soltar en ese fotograma, cancela y no perfora", table.concat(fases, ",") == "empieza,lista,cancela", table.concat(fases, ","))
		CORRE(0.6)
		ES(n .. ": ni después sale nada", table.concat(fases, ",") == "empieza,lista,cancela" and dados == antes, table.concat(fases, ",") .. " " .. (dados - antes))
		ES(n .. ": y la sala se cierra", not Practicar.dentro())
	end
	-- Sin viaje, soltar sigue lanzando la carga.
	prepara(g[1] .. ", sin viaje")
	local suelta = g[2]()
	CORRE(1.7)
	suelta()
	ES(g[1] .. ", sin viaje: al soltar, perfora", table.concat(fases, ",") == "empieza,lista,suelta", table.concat(fases, ","))
	CORRE(1)
	-- Pulsar en ese fotograma tampoco empieza nada.
	for _, v in VIAJES do
		local n = g[1] .. " pulsado cuando " .. v[1]
		if not Practicar.dentro() then prepara(n) end
		fases, dados = {}, 0
		local tajos = SONIDOS
		SONIDOS = {}
		v[2]()
		local fin = g[2]()
		CORRE(0.05)
		fin()
		CORRE(0.8)
		ES(n .. ": no pega", dados == 0 and #fases == 0 and next(SONIDOS) == nil, dados .. " " .. #fases .. " " .. tostring(next(SONIDOS)))
		SONIDOS = tajos
	end
end
-- Guardia, esquiva y habilidad en ese mismo fotograma.
for _, b in { { "guardia", K.C }, { "esquiva", K.Q }, { "habilidad", K.R } } do
	for _, v in VIAJES do
		local n = b[1] .. " cuando " .. v[1]
		prepara(n)
		local cubierto = false
		local quita = Eventos.conectar("guardia", function(info) cubierto = cubierto or info.activa end)
		v[2]()
		TECLA(b[2], true)
		CORRE(0.05)
		TECLA(b[2], false)
		CORRE(0.5)
		quita()
		ES(n .. ": no hace nada", dados == 0 and not cubierto and not Practicar.dentro(), dados)
	end
end
JUGADOR:SetAttribute("Viajando", nil)
character:PivotTo(ORIGEN)
CORRE(4.5)

------------------------------------------------------------------ MOVIMIENTO REDUCIDO CON EL EMPUJÓN A MEDIAS
do
	local Camara, VFX = CARGA("client/Combat/PracticaCamara"), CARGA("client/Combat/VFX")
	local camera = workspace.CurrentCamera
	-- Cuánto se aparta la cámara de donde la deja el guion de Roblox.
	local function fuera()
		return (camera.CFrame.Position - (camera.Focus.Position - camera.CFrame.LookVector * JUGADOR.CameraMinZoomDistance)).Magnitude
	end
	for _, modo in { "el ajuste del juego", "VFX.quiet" } do
		prepara("empujón, " .. modo)
		ZOOM = 0.5
		CORRE(3)
		local antes = fuera()
		Camara.golpe(0.3)
		CORRE(1 / 60)
		ES("empujón, " .. modo .. ": al dar, empuja", fuera() - antes > 0.1, fuera() - antes)
		CORRE(1)
		Camara.golpe(0.3)
		local quiet = VFX.quiet
		if modo == "VFX.quiet" then VFX.quiet = function() return true end else JUGADOR:SetAttribute("ReducirMovimiento", true) end
		local peor = 0
		CORRE(0.3, nil, function() peor = math.max(peor, math.abs(fuera() - antes)) end)
		ES("empujón, " .. modo .. ": con movimiento reducido se corta en ese fotograma", peor < 0.01, peor)
		VFX.quiet = quiet
		JUGADOR:SetAttribute("ReducirMovimiento", nil)
		peor = 0
		CORRE(0.3, nil, function() peor = math.max(peor, math.abs(fuera() - antes)) end)
		ES("empujón, " .. modo .. ": y no vuelve al quitarlo", peor < 0.01, peor)
		Practicar.sale()
		CORRE(1)
	end
end

------------------------------------------------------------------ R3 TRAS UN CORTE BREVE
local function r3(si) PULSADOS[K.ButtonR3] = si or nil TECLA(K.ButtonR3, si) end
r3(true) CORRE(0.8)
ES("mantener R3 entra", Practicar.dentro())
r3(false)
Practicar.sale()
CORRE(4.5)
-- Un mando simulado manda InputBegan e InputEnded, pero IsGamepadButtonDown dice que no (josemi, 25-12, 07:42).
for _, ms in { 850, 1450 } do
	TECLA(K.ButtonR3, true) CORRE(ms / 1000) TECLA(K.ButtonR3, false)
	ES("R3 simulado " .. ms .. " ms: entra", Practicar.dentro())
	CORRE(0.5)
	ES("y al soltarlo sigue dentro", Practicar.dentro())
	Practicar.sale()
	CORRE(4.5)
end
TECLA(K.ButtonR3, true) CORRE(0.4) TECLA(K.ButtonR3, false) CORRE(1)
ES("R3 simulado 400 ms: no entra", not Practicar.dentro())
for _, c in {
	{ "el menú de Roblox", function() GuiService.MenuIsOpen = true GuiService.MenuOpened:Fire() end, function() GuiService.MenuIsOpen = false GuiService.MenuClosed:Fire() end },
	{ "escribir", function() UIS.TextBoxFocused:Fire() end, function() UIS.TextBoxFocusReleased:Fire() end },
	{ "el chat", function() chat.IsFocused = true end, function() chat.IsFocused = false end },
	{ "perder la ventana", function() UIS.WindowFocusReleased:Fire() end, function() UIS.WindowFocused:Fire() end },
	{ "desconectar el mando", function() UIS.GamepadDisconnected:Fire(U.Gamepad1) end, function() end },
} do
	r3(true) CORRE(0.2) c[2]() CORRE(0.1) c[3]() CORRE(1)
	ES("R3 y un corte breve por " .. c[1] .. ": no entra", not Practicar.dentro())
	if Practicar.dentro() then Practicar.sale() CORRE(4.5) end
	r3(false) CORRE(0.1)
	r3(true) CORRE(0.8)
	ES("y al volver a mantenerlo, sí", Practicar.dentro())
	r3(false)
	Practicar.sale()
	CORRE(4.5)
end

------------------------------------------------------------------ ETIQUETA QUITADA ANTES DE TENER PIEZAS
local function puertas()
	local n = 0
	for _, o in workspace:GetChildren() do if o.Name == "PracticaPuerta" then n += 1 end end
	return n
end
local function modelo()
	local m = Instance.new("Model")
	m.Name, m.Parent = "Arco", workspace
	m:AddTag("PracticaEntrada")
	return m
end
local function bloque(m)
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.CFrame, p.Transparency, p.Parent = true, V(4, 6, 1), CFrame.new(-60, 3, 40), 1, m
end
local base = puertas()
local a = modelo()
CORRE(0.3)
a:RemoveTag("PracticaEntrada")
bloque(a)
CORRE(1.5)
ES("sin etiqueta antes de tener piezas: no hay puerta", puertas() == base, puertas() - base)
local b = modelo()
CORRE(0.3)
bloque(b)
CORRE(0.2)
b:RemoveTag("PracticaEntrada")
CORRE(1.5)
ES("quitada mientras llegan las piezas: tampoco", puertas() == base, puertas() - base)
b:AddTag("PracticaEntrada")
CORRE(1)
ES("al volver a ponerla, sale una", puertas() == base + 1, puertas() - base)
b:RemoveTag("PracticaEntrada")
CORRE(0.2)
ES("y se va al quitarla", puertas() == base, puertas() - base)
local c = modelo()
CORRE(0.1)
c:RemoveTag("PracticaEntrada")
c:AddTag("PracticaEntrada")
bloque(c)
CORRE(1.5)
ES("quitada y puesta antes de tener piezas: una sola", puertas() == base + 1, puertas() - base)
c:Destroy()
CORRE(0.3)
ES("ni rastro al destruirlo", puertas() == base, puertas() - base)
ES("sin avisos", #AVISOS == 0, AVISOS[1])
RESUMEN()
