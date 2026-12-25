-- Geodas: abre la ventana (GeodaPanel), compra (remoto Gacha) y enseña lo que sale (GeodaEscena).
--
-- Compra segura, del lado del jugador:
--   * Una sola compra a la vez. Cada una lleva un número único (`op`): repetirla con el mismo número
--     devuelve el mismo premio y no cobra otra vez.
--   * Sin respuesta se repite sola con el MISMO número y los mismos datos. Si aun así no se sabe, se guarda
--     (`dudosa`) y antes de comprar otra se pregunta al servidor qué pasó.
--   * Si el almacén no contesta (`incierto`), lo pagado queda apartado: no se deja comprar otra y se vuelve a
--     pedir la misma hasta que conste.
--   * Nunca se paga un precio distinto del que se ve: si cambia, se pinta el nuevo y hace falta otra pulsación.
--   * Un premio pagado que quedó sin ver sale solo al entrar en la partida o al abrir la ventana.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GeodaMecas = require(Shared.Config.GeodaMecas)
local Miners = require(Shared.Config.Miners)
local Controles = require(script.Parent.Controles)
local GeodaPanel = require(script.Parent.GeodaPanel)
local Motion = require(script.Parent.Motion)
local Toasts = require(script.Parent.Toasts)
local Ui = require(script.Parent.Ui)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local GachaController = {}

local LIMITE = 12 -- segundos que se espera a cada llamada: el guardado más lento tarda unos 10
local PAUSAS = { 0.5, 1, 2, 4 } -- entre un intento y el siguiente, siempre con el mismo número
local AVISAR = 3 -- a partir de aquí la escena dice que se está guardando
local SIN_RESPUESTA = "No hay respuesta. Si se pagó, tu premio te espera aquí"
local GUARDANDO = "Tu geoda se está guardando. Tu premio aparecerá aquí"
local INSISTIR = 5 -- segundos entre una pregunta y otra con la ventana abierta

local remoto
local ventana, capa
local estado = nil -- lo último que ha contado el servidor (INTERFAZ, apartado 2)
local mochila = 0 -- piezas en la mochila: con algo dentro se puede vender
local coleccion, elegida = 1, false -- la que se mira, y si la ha escogido el jugador
local compra = nil -- compra en marcha
local escena = nil -- { arte } de lo que se está enseñando
local dudosa = nil -- compra de la que no se sabe si llegó a cobrarse
local incierta = nil -- compra mandada a guardar sin que conste aún: ya está pagada o a punto
local repetir = nil -- compra que no se pudo guardar: no se cobró, y la siguiente usa su mismo número
local vistos = {} -- premios ya enseñados en esta sesión
local libre = 0 -- tras cerrar la escena, un toque de antes no compra otra
local entera = false -- ya ha visto una apertura completa: las siguientes van más ligeras
local aviso, avisos = nil, 0

------------------------------------------------------------------ PINTAR
local function guardando(): boolean
	return incierta ~= nil or estado ~= nil and estado.guardando ~= nil
end

local function pintar()
	if ventana then
		ventana.pintar({ estado = estado, coleccion = coleccion, comprando = compra ~= nil, guardando = guardando(), mochila = mochila, aviso = aviso })
	end
end

local function decir(texto: string?, malo: boolean?, segundos: number?)
	avisos += 1
	local mio = avisos
	aviso = if texto and texto ~= "" then { texto = texto, malo = malo == true } else nil
	pintar()
	if aviso then
		task.delay(segundos or 6, function()
			if avisos == mio then
				aviso = nil
				pintar()
			end
		end)
	end
end

local function mejor(): number
	for i = 3, 1, -1 do
		if estado and estado.unlocked[i] then
			return i
		end
	end
	return 1
end

local function poner(nuevo)
	if type(nuevo) ~= "table" or type(nuevo.geodes) ~= "table" then
		return
	end
	if estado and (nuevo.serial or 0) < (estado.serial or 0) then
		return -- una respuesta vieja que llega tarde no pisa a la buena
	end
	estado = nuevo
	if incierta and nuevo.pending and nuevo.pending.op == incierta.op then
		incierta = nil -- ya consta: es un premio pendiente como otro cualquiera
	end
	if not elegida then
		coleccion = mejor()
	end
	pintar()
end

------------------------------------------------------------------ HABLAR CON EL SERVIDOR
-- Llamada con límite de tiempo: InvokeServer puede no volver nunca. Lo que llegue después va a `tarde`.
local function pedir(tarde, ...)
	local args = table.pack(...)
	local respuesta, vencida = nil, false
	task.spawn(function()
		local r = table.pack(pcall(function()
			return remoto:InvokeServer(table.unpack(args, 1, args.n))
		end))
		if vencida then
			if tarde then
				tarde(table.unpack(r, 1, r.n))
			end
		else
			respuesta = r
		end
	end)
	local fin = os.clock() + LIMITE
	while not respuesta and os.clock() < fin do
		task.wait(0.05)
	end
	if not respuesta then
		vencida = true
		return false
	end
	return table.unpack(respuesta, 1, respuesta.n)
end

local function preguntar(): boolean
	local llamada, bien, _, info = pedir(nil, "Info")
	if llamada and bien == true and type(info) == "table" then
		poner(info.estado)
		return true
	end
	return false
end

-- El servidor contesta false si está con otra petición: se insiste un poco. Si no hay manera, el premio
-- sigue siendo del jugador y se volverá a marcar la próxima vez que el servidor lo mencione.
local function marcarVisto(op: string?)
	if not op then
		return
	end
	vistos[op] = true
	if estado and estado.pending and estado.pending.op == op then
		estado.pending = nil
	end
	task.spawn(function()
		for intento = 1, 4 do
			local llamada, bien = pedir(nil, "Seen", op)
			if llamada and bien then
				return
			end
			task.wait(0.5 * intento)
		end
	end)
end

------------------------------------------------------------------ ESCENA
local mostrar -- más abajo

local function nombrePremio(recibo): string?
	local r = recibo and recibo.results and recibo.results[1]
	if not r then
		return nil
	end
	local meca = GeodaMecas.porId[r.id]
	local robot = Miners.byId[r.id]
	return meca and meca.nombre or robot and robot.name or nil
end

-- Si la escena falla, el premio ya está guardado: se dice cuál es y no se queda la pantalla tapada.
local function sinEscena(recibo)
	if recibo then
		local nombre = nombrePremio(recibo)
		local texto = if nombre then "¡Te ha tocado " .. nombre .. "! Ya es tuyo" else "Tu premio está guardado"
		marcarVisto(recibo.op)
		decir(texto)
		if not ventana.visible() then
			Toasts.show(texto)
		end
	end
end

local function recoger()
	escena = nil
	capa.Visible = false
	ventana.frame:SetAttribute("Revelando", nil)
	libre = os.clock() + 0.4
end

local function cortar()
	local arte = escena and escena.arte
	if escena then
		recoger()
	end
	if arte then
		pcall(arte.destruir)
	end
	capa:ClearAllChildren()
end

local function alHangar()
	local modulo = script.Parent:FindFirstChild("HangarController")
	if modulo then
		GachaController.close()
		for _ = 1, 15 do -- el hangar no se abre encima de otra ventana, y esta tarda un momento en irse
			local ok, abierto = pcall(function()
				return require(modulo).abrir("geoda", 2) -- MIS MECAS: ahí se equipa
			end)
			if ok and abierto then
				return
			elseif not ok then
				warn("[Geodas] hangar:", abierto)
				break
			end
			task.wait(0.1)
		end
	end
	Toasts.show("Tu meca te espera en el hangar")
end

local function aTrabajar(id: string?)
	if not id then
		return
	end
	local llamada, ok, texto = pcall(function()
		return remotes.RobotWork:InvokeServer("Relevo", id)
	end)
	if llamada and ok then
		decir("¡Ya trabaja en tu mina!")
	else
		decir(if llamada and type(texto) == "string" and texto ~= "" then texto else "Está en tu almacén. Ponlo a trabajar en ROBOTS", true)
	end
end

local function abrirEscena(col: number, recuperado: boolean)
	local mia: any = {}
	escena = mia
	capa.Visible = true
	ventana.frame:SetAttribute("Revelando", true)
	local ok, arte = pcall(function()
		return require(script.Parent.GeodaEscena).abrir(capa, {
			coleccion = col,
			corta = entera,
			recuperado = recuperado,
			alVer = function(recibo)
				if escena == mia then
					entera = true
				end
				marcarVisto(recibo and recibo.op or mia.recibo and mia.recibo.op)
			end,
			alCerrar = function(accion)
				if escena ~= mia then
					return
				end
				recoger()
				pintar()
				local premio = mia.recibo and mia.recibo.results and mia.recibo.results[1]
				if accion == "trabajar" then
					task.spawn(aTrabajar, premio and premio.id)
				elseif accion == "hangar" then
					task.spawn(alHangar)
				end
				task.spawn(preguntar)
			end,
		})
	end)
	if not ok or type(arte) ~= "table" then
		warn("[Geodas] escena:", arte)
		capa.Visible = false
		return mia
	end
	mia.arte = arte
	return mia
end

local function contar(mia, metodo: string, ...)
	if escena ~= mia or not mia.arte then
		return false
	end
	local ok, err = pcall(mia.arte[metodo], ...)
	if not ok then
		warn("[Geodas] escena:", err)
	end
	return ok
end

-- El premio llega a la escena; si no hay escena que valga, se dice con palabras.
local function entregar(mia, recibo)
	mia.recibo = recibo
	if escena ~= mia then -- cerró la ventana, viajó…: queda pendiente y saldrá la próxima vez
		if estado and not vistos[recibo.op] then
			estado.pending = recibo
		end
		return
	end
	if not contar(mia, "resultado", recibo, estado) then
		cortar()
		sinEscena(recibo)
	end
end

-- Premio ya pagado que quedó sin ver.
function mostrar()
	local recibo = estado and estado.pending
	if not recibo or escena or compra then
		return
	end
	if vistos[recibo.op] then
		marcarVisto(recibo.op)
		return
	end
	dudosa, repetir, incierta = nil, nil, nil
	entregar(abrirEscena(recibo.capsule or coleccion, true), recibo)
end

------------------------------------------------------------------ COMPRAR
-- Respuesta buena que llega cuando ya se había dejado de esperar: el premio no se pierde.
local function llegoTarde(op: string)
	return function(llamada, bien, _, info)
		if not llamada or bien ~= true or type(info) ~= "table" or type(info.recibo) ~= "table" or vistos[op] then
			return
		end
		if dudosa and dudosa.op == op then
			dudosa = nil
		end
		if incierta and incierta.op == op then
			incierta = nil
		end
		poner(info.estado)
		if compra or escena then
			return -- el intento que sigue en marcha recibe este mismo premio
		end
		if estado then
			estado.pending = info.recibo
		end
		if ventana.visible() then
			mostrar()
		else
			Toasts.show("El premio de tu geoda te espera en la ventana de geodas")
		end
	end
end

-- Pide la geoda hasta saber qué ha pasado: "bien", "no" (rechazo claro: no se ha cobrado) o "nada".
local function tirar(arg)
	for intento = 0, #PAUSAS do
		if intento > 0 then
			task.wait(PAUSAS[intento])
		end
		local llamada, bien, texto, info = pedir(llegoTarde(arg.op), "Roll", arg)
		info = if type(info) == "table" then info else {}
		if llamada and bien == true and type(info.recibo) == "table" then
			return "bien", info
		end
		if llamada and bien == false and type(texto) == "string" and texto ~= "" and info.motivo ~= "ocupado" then
			return "no", info, texto
		end
	end
	return "nada", {}
end

-- Con una compra a medio guardar se vuelve a pedir LA MISMA; sin ella, solo se pregunta. El premio que
-- aparezca se enseña si la ventana está abierta; si no, lo hará `vigilar` cuando la pantalla quede libre.
local insistiendo = false
local function insistir()
	if insistiendo or compra or escena then
		return
	end
	insistiendo = true
	local arg = incierta
	if arg then
		local llamada, bien, texto, info = pedir(llegoTarde(arg.op), "Roll", arg)
		info = if type(info) == "table" then info else {}
		if llamada and bien == true and type(info.recibo) == "table" then
			incierta = nil
			poner(info.estado)
			if estado and not vistos[arg.op] then
				estado.pending = info.recibo
			end
		elseif llamada and bien == false and type(texto) == "string" and texto ~= "" then
			if info.motivo ~= "incierto" and info.motivo ~= "ocupado" then -- al final no se cobró
				incierta = nil
				repetir = if info.motivo == "guardado" then arg else nil
				decir(texto, true, 8)
			end
			poner(info.estado)
		end
	else
		preguntar()
	end
	insistiendo = false
	pintar()
	if ventana.visible() then
		mostrar()
	end
end

local function mismosDatos(a, b): boolean
	return a.capsule == b.capsule and a.tickets == b.tickets and a.precio == b.precio and a.firma == b.firma
end

local function proceso(mia, arg)
	-- Antes de estrenar número: ¿qué pasó con la compra que se quedó sin respuesta?
	if dudosa then
		if not preguntar() then
			compra = nil
			decir("Sigue sin haber conexión. Prueba dentro de un momento", true)
			return
		end
		local vieja = dudosa
		dudosa = nil
		if estado.pending or estado.guardando then
			compra = nil
			incierta = if estado.guardando then vieja else nil
			pintar()
			mostrar()
			return
		end
		if vieja and mismosDatos(vieja, arg) then
			arg.op = vieja.op
		end
		if arg.precio ~= estado.precio or arg.firma ~= estado.firmas[arg.capsule] then
			compra = nil
			decir("El precio o las probabilidades han cambiado. Mira y vuelve a pulsar", true)
			return
		end
	end
	if not ventana.visible() then -- cerró mientras se preguntaba: no se compra nada
		compra = nil
		return
	end
	local vista = abrirEscena(arg.capsule, false)
	task.delay(AVISAR, function()
		if compra == mia then
			contar(vista, "espera", "Guardando tu geoda…")
		end
	end)
	local fin, info, texto = tirar(arg)
	repetir = nil
	poner(info.estado)
	compra = nil
	if fin == "bien" then
		if vistos[info.recibo.op] then -- ya se enseñó por otro lado
			cortar()
		else
			entregar(vista, info.recibo)
		end
		pintar()
		return
	end
	if fin == "nada" then
		dudosa = arg
		texto = SIN_RESPUESTA
	elseif info.motivo == "incierto" then
		incierta = arg
		texto = GUARDANDO
	elseif info.motivo == "guardado" or info.motivo == "error" then
		repetir = arg
	elseif info.motivo == "pendiente" and estado and estado.pending then
		if escena == vista then
			cortar()
		end
		mostrar()
		return
	end
	if escena == vista and not contar(vista, "fallo", texto) then
		cortar()
	end
	decir(texto, info.motivo ~= "incierto", if fin == "nada" then 12 else 8)
end

local function comprar(conVale: boolean)
	if compra or escena or not estado or guardando() or not ventana.visible() or os.clock() < libre then
		return
	end
	if estado.pending and not vistos[estado.pending.op] then
		mostrar()
		return
	end
	if not estado.unlocked[coleccion] or conVale and estado.tickets < 1 or not conVale and estado.coins < estado.precio then
		return
	end
	local arg = {
		op = HttpService:GenerateGUID(false), capsule = coleccion, count = 1, tickets = conVale,
		precio = estado.precio, firma = estado.firmas[coleccion],
	}
	if repetir and mismosDatos(repetir, arg) then
		arg.op = repetir.op
	end
	local mia = {}
	compra = mia
	decir(nil)
	task.spawn(function()
		local ok, err = pcall(proceso, mia, arg)
		if not ok then
			warn("[Geodas] compra:", err)
			compra = nil
			dudosa = dudosa or arg
			cortar()
			decir(SIN_RESPUESTA, true, 12)
		end
	end)
end

------------------------------------------------------------------ ABRIR Y CERRAR
-- Una ventana grande cada vez: abrir Geodas quita la que hubiera (Misiones, la mochila, una tienda). Con un premio o
-- una caja abriéndose delante, no se abre nada: devuelve false.
local function hacerSitio(): boolean
	local otras = {}
	for _, panel in CollectionService:GetTagged("PanelGrande") do
		if panel ~= ventana.frame and Controles.visible(panel) then
			if panel:GetAttribute("SinFondo") then
				return false
			end
			table.insert(otras, panel)
		end
	end
	for _, panel in otras do
		if not Controles.close(panel) then
			Motion.exit(panel)
		end
	end
	player:SetAttribute("OpenPanel", nil) -- lo pone Misiones; con él puesto no se puede picar
	return true
end

-- Sin número, la mejor colección abierta. dex = true: directo a la colección (mecas y Robodéx).
function GachaController.open(capsuleId: number?, dex: boolean?)
	if not hacerSitio() then
		return
	end
	elegida = capsuleId ~= nil
	coleccion = capsuleId or mejor()
	ventana.abrir(if dex == true then "coleccion" else "geoda")
	pintar()
	task.spawn(insistir)
end

function GachaController.close()
	cortar()
	ventana.cerrar()
end

local function arreglar()
	local destino = if mochila > 0 then "Sell" else "Mine"
	GachaController.close()
	local ok, err = pcall(function()
		require(script.Parent.HudController).goFromGuide(destino) -- el mismo viaje que los botones del HUD
	end)
	if not ok then
		warn("[Geodas] viaje:", err)
	end
end

------------------------------------------------------------------ PREMIO PENDIENTE AL ENTRAR
local TAPAN = { "VentanaCentro", "OpenPanel", "PanelDeJuego", "MenuAbierto", "DialogoNpc", "Cinematic", "DescubrimientoHUD", "Viajando", "BujiaHabla", "EnCombate" }

local function pantallaLibre(): boolean
	local modulo = script.Parent:FindFirstChild("IntroController")
	if modulo then
		local ok, Intro = pcall(require, modulo)
		if ok and type(Intro) == "table" and Intro.isRunning and Intro.isRunning() then
			return false -- logos o menú principal
		end
	end
	for _, nombre in TAPAN do
		if player:GetAttribute(nombre) then
			return false
		end
	end
	return player.Character ~= nil
end

local function vigilar()
	while not estado do
		if not preguntar() then
			task.wait(2)
		end
	end
	local tranquilo, vueltas = 0, 0
	while true do
		task.wait(1)
		vueltas += 1
		if estado.guardando and vueltas % INSISTIR == 0 and not ventana.visible() then
			insistir() -- entró en la partida con una geoda a medio guardar
		end
		local recibo = estado.pending
		if recibo and not vistos[recibo.op] and not escena and not compra and pantallaLibre() then
			tranquilo += 1
			if tranquilo >= 3 then -- tres segundos seguidos sin nada delante
				tranquilo = 0
				mostrar()
			end
		else
			tranquilo = 0
		end
	end
end

------------------------------------------------------------------ AVISO A TODO EL SERVIDOR
local function cartel(gui)
	-- Oculto de verdad mientras no hay aviso (escondido solo por posición asomaba por arriba).
	local banner = Ui.frame(gui, { Name = "Aviso", Size = UDim2.fromOffset(560, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), BackgroundColor3 = Ui.COLORS.ink, Visible = false })
	Ui.scaled(banner)
	local texto = Ui.text(banner, { Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5), TextXAlignment = Enum.TextXAlignment.Center })
	local turno = 0
	remotes:WaitForChild("GachaAnnounce").OnClientEvent:Connect(function(nombre, id)
		local robot, meca = Miners.byId[id], GeodaMecas.porId[id]
		if not robot and not meca then
			return
		end
		if nombre == player.DisplayName then -- el tuyo no se adelanta a tu propia apertura
			task.wait(0.5)
			while escena or compra do
				task.wait(0.2)
			end
		end
		if meca then
			texto.Text = string.format("¡%s ha sacado el meca %s!", nombre, meca.nombre)
			texto.TextColor3 = Color3.fromRGB(255, 214, 92)
		else
			local rareza = Miners.RARITY[robot.rarity]
			texto.Text = string.format("¡%s ha sacado %s (%s)!", nombre, robot.name, rareza.name)
			texto.TextColor3 = robot.mutation and Miners.MUTATIONS[robot.mutation].color or rareza.color
		end
		turno += 1
		local mio = turno
		banner.Visible = true
		local quieto = Ui.reducedMotion()
		TweenService:Create(banner, TweenInfo.new(if quieto then 0 else 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
		task.delay(5, function()
			if turno ~= mio then
				return -- ha llegado otro aviso: se queda ese
			end
			local salida = TweenService:Create(banner, TweenInfo.new(if quieto then 0 else 0.3), { Position = UDim2.new(0.5, 0, 0, -60) })
			salida:Play()
			salida.Completed:Once(function()
				if turno == mio then
					banner.Visible = false
				end
			end)
		end)
	end)
end

------------------------------------------------------------------ ARRANQUE
function GachaController.start()
	remoto = remotes:WaitForChild("Gacha")
	local gui = Ui.make("ScreenGui", nil, { Name = "DrillverseCapsulas", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50 })
	gui.Parent = player:WaitForChild("PlayerGui")

	ventana = GeodaPanel.crear(gui, {
		coleccion = function(i)
			if not compra and not escena then
				coleccion, elegida = i, true
				pintar()
			end
		end,
		taladrar = function()
			comprar(false)
		end,
		vale = function()
			comprar(true)
		end,
		arreglar = arreglar,
		cerrar = GachaController.close,
	})
	capa = Ui.make("Frame", gui, { Name = "Apertura", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 10 })
	-- Con la escena delante, B o ○ salta; no cierra la ventana de detrás.
	Controles.modal(capa, function()
		if escena and escena.arte then
			contar(escena, "saltar")
		else
			cortar()
		end
	end)
	cartel(gui)

	ProximityPromptService.PromptTriggered:Connect(function(prompt, quien)
		if quien ~= player then
			return
		end
		local puesto = prompt:FindFirstAncestorWhichIsA("Model")
		while puesto and not CollectionService:HasTag(puesto, "GachaMachine") do
			puesto = puesto:FindFirstAncestorWhichIsA("Model")
		end
		if puesto then
			GachaController.open(puesto:GetAttribute("CapsuleId"))
		end
	end)

	-- Monedas, vales y mochila, al momento: vender o picar con la ventana abierta se nota.
	remotes:WaitForChild("State").OnClientEvent:Connect(function(todo)
		if type(todo) ~= "table" then
			return
		end
		mochila = todo.backpackCount or mochila
		if estado and not compra and not escena then
			estado.coins = todo.coins or estado.coins
		end
		if ventana.visible() then
			pintar()
		end
	end)
	-- Otra zona abierta u otro mutador: precio nuevo.
	player:GetAttributeChangedSignal("GeodaPrecio"):Connect(function()
		if ventana.visible() and not compra and not escena then
			task.spawn(preguntar)
		end
	end)
	-- Sube cuando la compra ya consta: la que estaba a medio guardar tiene premio.
	player:GetAttributeChangedSignal("GeodasAbiertas"):Connect(function()
		if guardando() then
			task.spawn(insistir)
		end
	end)
	-- Y si se abre Misiones o Mis robots por encima, la que se quita es esta. Con una geoda en marcha, no.
	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if player:GetAttribute("OpenPanel") and ventana.visible() and not compra and not escena then
			GachaController.close()
		end
	end)
	-- De viaje no se queda nada en pantalla: lo que estuviera pagado sale después.
	player:GetAttributeChangedSignal("Viajando"):Connect(function()
		if player:GetAttribute("Viajando") and (escena or ventana.visible()) then
			GachaController.close()
		end
	end)

	task.spawn(vigilar)
	task.spawn(function()
		while true do
			task.wait(INSISTIR)
			if ventana.visible() then
				insistir()
			end
		end
	end)
end

return GachaController
