-- HANGAR DE MECAS en el cliente. Abre y cierra la ventana (HangarVentana), mueve lo que hay en el edificio
-- (HangarPlataforma y HangarTablon) y le pide al servidor comprar, equipar y pintar. Aquí no se decide nada de dinero: la
-- compra lleva el precio que enseñaba el botón y, si no vale, el servidor no cobra y contesta por qué (Shared.Compra).
--   HangarController.abrir(origen, pestaña?) -> boolean  origen: "consola", "hud" o "guia"; pestaña: 1 catálogo, 2 (o
--     "pintura") mis mecas. Es falso si hay otra ventana, un diálogo o una cinemática.
--   HangarController.cerrar()
-- Lo que tienes lo dicen los atributos que pone el servidor (MecaNivel, MecaEquipado, MecaObra...) y el saldo,
-- leaderstats.Monedas.
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MecaEventos = require(Shared.Mecha.MecaEventos)
local Controles = require(script.Parent.Controles)
local Estado = require(script.Parent.HangarEstado)
local Motion = require(script.Parent.Motion)
local Plataforma = require(script.Parent.HangarPlataforma)
local SoundController = require(script.Parent.SoundController)
local Tablon = require(script.Parent.HangarTablon)
local Ventana = require(script.Parent.HangarVentana)

local SEGURO = 4 -- segundos que espera el segundo toque de una compra
local PRONTO = 0.35 -- un doble toque no cuenta como «sí, seguro»
local RESPUESTA = 5 -- si el servidor no contesta en esto, el botón vuelve a valer
local TAPAN = { "DialogoNpc", "Cinematic", "DescubrimientoHUD", "Viajando" }
local ATRIBUTOS = { "MecaNivel", "MecaEquipado", "MecaObra", "MecaObraFin", "MecaSiguiente", "MecaPrecio", "MecasGeoda" }
local FALLO = "No ha llegado la respuesta. Prueba otra vez."

local HangarController = {}
local ventana: any = nil -- se crea la primera vez que se abre
local origen = "hud"
local extra: { [string]: any } = {} -- lo que el servidor ya ha contestado y sus atributos aún no dicen (Estado.leer)
-- Dos carriles, para que pintar no estorbe a una compra. espera = lo que se le ha pedido al servidor; seguro = id que
-- espera el segundo toque.
local tramite: { [string]: any } = { serie = 0 } -- comprar y equipar
local brocha: { [string]: any } = { serie = 0 } -- pintar

local function leer(): any
	return Estado.leer(extra)
end
local function repintar()
	if ventana then
		ventana.pintar()
	end
	Plataforma.cambio()
	Tablon.pintar()
end
-- Sonido de reserva, hasta que el lote de sonido se ocupe de ese aviso.
local function sonar(aviso: string, nombre: string)
	if not MecaEventos.atendido("sonido", aviso) then
		SoundController.play(nombre)
	end
end
local function sitio(): Vector3?
	local losa = CollectionService:GetTagged("MecaPlataforma")[1]
	if losa and losa:IsA("BasePart") then
		return losa.Position
	end
	local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return raiz and raiz.Position
end

------------------------------------------------------------------ PEDIR AL SERVIDOR
local function remoto(nombre: string): any
	local carpeta = ReplicatedStorage:FindFirstChild("MechaRemotes")
	return carpeta and carpeta:FindFirstChild(nombre)
end
local function sincronizar()
	local accion = remoto("Action")
	if accion and not extra.duda then -- con una compra en duda se espera al estado que manda él al aclararla
		accion:FireServer("Sync")
	end
end
-- Una petición a la vez por carril. que = lo que queda «en espera» (el id del meca, o "pintura"). Conteste lo que
-- conteste, falle la red o no conteste nadie, el botón vuelve a poder usarse. listo(ok, texto, info).
-- Si la respuesta llega cuando ya se ha pedido otra cosa, no toca ni el botón ni el texto: se pregunta cómo está todo y,
-- si era buena, tarde(info).
local function pedir(carril: any, que: any, accion: string, dato: any, visto: any?, listo: (boolean, string, any) -> (), tarde: ((any) -> ())?)
	carril.serie += 1
	local mia = carril.serie
	carril.espera, carril.seguro = que, nil
	task.spawn(function()
		local red, ok, texto, info = pcall(function()
			return remoto("Request"):InvokeServer(accion, dato, visto)
		end)
		ok, info = red and ok == true, if red and type(info) == "table" then info else {}
		if carril.serie ~= mia then
			sincronizar()
			if ok and tarde then
				tarde(info)
			end
			return
		end
		carril.espera = nil
		listo(ok, if red and type(texto) == "string" and texto ~= "" then texto else FALLO, info)
		repintar()
	end)
	task.delay(RESPUESTA, function()
		if carril.serie == mia and carril.espera ~= nil then
			carril.espera = nil
			sincronizar() -- por si se hizo y lo que se perdió fue la respuesta
			ventana.decir("El hangar no contesta. Prueba otra vez.")
		end
	end)
	repintar()
end
local function negar(texto: string)
	ventana.negar()
	ventana.decir(texto)
end

-- Cuándo acaba la obra, en hora del servidor. Si no lo dice, nunca más tarde de lo que ya se enseñaba.
local function acaba(id: number, info: any): number
	if type(info.fin) == "number" then
		return info.fin
	end
	local s, fin = leer(), workspace:GetServerTimeNow() + (info.segundos or 0)
	return if s.obra == id then math.min(s.fin, fin) else fin
end
-- Que está pagado se puede saber por la respuesta, por una que llega tarde, por la «repetida» o por el estado que aclara
-- una duda. Venga por donde venga, cada meca comprado se celebra una sola vez.
local celebrados: { [number]: boolean } = {}
local function celebrar(id: number, precio: number, fin: number)
	if celebrados[id] then
		return
	end
	celebrados[id] = true
	if not MecaEventos.atendido("sonido", "hangar_compra") then
		SoundController.purchased()
	end
	local segundos = math.max(math.floor(fin - workspace:GetServerTimeNow() + 0.5), 0)
	MecaEventos.emitir("hangar_compra", { id = id, precio = precio, segundos = segundos, posicion = sitio() })
end
local function comprar(id: number, precio: number)
	pedir(tramite, id, "Buy", id, { precio = precio }, function(ok, texto, info)
		if ok then -- también «repetida»: ya estaba pagado y se perdió la respuesta
			extra.obra, extra.fin = id, acaba(id, info)
			celebrar(id, info.precio or precio, extra.fin)
			return
		elseif info.motivo == "comprobando" then -- el almacén no contesta: aún no se sabe si está cobrado
			extra.duda = { id = id, texto = texto, precio = precio }
			ventana.decir(nil)
			return
		elseif info.motivo == "precio" and type(info.precio) == "number" then
			Estado.corregir(id, info.precio) -- el botón enseña el de verdad y vuelve a preguntar
		elseif info.motivo ~= "monedas" then
			sincronizar() -- «ya», «orden», «obra»...: lo que se enseñaba estaba atrasado
		end
		negar(texto)
	end, function(info)
		celebrar(id, info.precio or precio, acaba(id, info))
	end)
end
local function equipar(id: any)
	pedir(tramite, id, "Equip", id, nil, function(ok, texto)
		if not ok then
			negar(texto)
			return
		end
		extra.puesto = id
		Plataforma.elegir(nil) -- la plataforma pasa a enseñar el que llevas
		sonar("meca_equipar", "upgrade")
		MecaEventos.emitir("meca_equipar", { id = id })
	end)
end
-- La pintura se ve al momento, en el meca que se está mirando. Si se tocan varios botes seguidos, al servidor le llega el
-- último de cada uno (los ocho del hangar cuentan como uno: comparten la suya).
local porPintar: { [any]: any } = {}
local function mandarPintura()
	local cual, p = next(porPintar)
	if cual == nil or brocha.espera ~= nil then
		return
	end
	porPintar[cual] = nil
	pedir(brocha, "pintura", "Paint", p.n, p.id, function(ok, texto, info)
		if porPintar[cual] == nil then -- si ya se ha tocado otro bote para el mismo, cuenta ese
			if ok then
				MecaEventos.emitir("meca_pintar", { id = info.id or p.id, pintura = info.pintura or p.n })
			else
				ventana.decir(texto)
			end
		end
		if next(porPintar) ~= nil then
			mandarPintura()
		elseif not ok then
			sincronizar() -- el estado trae la pintura de verdad
		end
	end)
end
local function pintura(n: number)
	local id = ventana.elegido[2]
	local suya = type(id) == "string" -- de geoda
	if suya then
		extra.pinturas = extra.pinturas or {}
		extra.pinturas[id] = n
	else
		extra.pintura = n
	end
	porPintar[if suya then id else "hangar"] = { id = id, n = n }
	mandarPintura()
	repintar()
end

------------------------------------------------------------------ LA VENTANA
-- El botón principal: hace lo que pone.
local function principal(id: any)
	local b = ventana.boton
	if tramite.espera ~= nil or b.caso == "duda" then
		return
	elseif b.hacer == "comprar" then
		if tramite.seguro == id then
			if os.clock() - tramite.desde >= PRONTO then
				comprar(id, b.precio)
			end
			return
		end
		tramite.seguro, tramite.desde = id, os.clock()
		local desde = tramite.desde
		task.delay(SEGURO, function()
			if tramite.seguro == id and tramite.desde == desde then
				tramite.seguro = nil
				repintar()
			end
		end)
		repintar()
	elseif b.hacer == "equipar" then
		equipar(id)
	elseif b.hacer == "falta" then
		negar(b.ayuda)
		MecaEventos.emitir("hangar_sin_saldo", { id = id, falta = b.falta })
	elseif b.hacer == "anterior" then
		ventana.elegir(leer().siguiente, true)
	elseif b.caso == "vacio" then
		ventana.window.setTab(1)
	else
		ventana.negar()
	end
end

local acciones = {
	leer = leer,
	tramite = tramite,
	principal = principal,
	pintar = pintura,
	elegir = function(id: any)
		tramite.seguro = nil
		local s = leer()
		local tuyo = Estado.tuyo(id, s)
		Plataforma.elegir(id)
		MecaEventos.emitir("hangar_elegir", { id = id, tuyo = tuyo, alcanza = tuyo or (type(id) == "number" and s.monedas >= Estado.precio(id)) })
	end,
	abierta = function()
		MecaEventos.emitir("hangar_abrir", { origen = origen })
	end,
	cerrada = function()
		tramite.seguro = nil
		MecaEventos.emitir("hangar_cerrar", { origen = origen })
	end,
}

function HangarController.abrir(desde: string?, pestana: any?): boolean
	local marco = ventana and ventana.window.frame
	local abierta = marco ~= nil and marco.Visible
	if not abierta then
		for _, nombre in TAPAN do
			if player:GetAttribute(nombre) then
				return false
			end
		end
		if desde ~= "consola" and player:GetAttribute("VentanaCentro") then
			return false
		end
		-- La consola (tecla E) se puede usar con otra ventana abierta: se cierra esa, menos las cajas y las geodas.
		for _, panel in CollectionService:GetTagged("PanelGrande") do
			if panel ~= marco and panel.Visible and not panel:GetAttribute("SinFondo") and not Controles.close(panel) then
				Motion.exit(panel)
			end
		end
		player:SetAttribute("OpenPanel", nil) -- la X de «Misiones» lo deja puesto
	end
	Controles.cancel() -- suelta lo que estuviera apretado: R2 no se queda picando detrás
	origen = desde or "hud"
	ventana = ventana or Ventana.crear(acciones)
	if not abierta then
		ventana.elegido = {} -- cada vez se empieza por tu siguiente meca, o por el que llevas puesto
	end
	ventana.window.open(if pestana == 2 or pestana == "pintura" then 2 else 1) -- si se estaba cerrando, anula el cierre
	sincronizar()
	return true
end
function HangarController.cerrar()
	if ventana and ventana.window.frame.Visible then
		ventana.window.close()
	end
end

------------------------------------------------------------------ ARRANQUE
local function recibir(que: string, datos: any)
	if type(datos) ~= "table" then
		return
	elseif que == "State" then
		local duda, build = extra.duda, datos.build
		extra.duda = nil -- ya está aclarado: o hay obra, o se puede volver a comprar
		if duda and type(build) == "table" and build.id == duda.id then
			celebrar(duda.id, duda.precio, workspace:GetServerTimeNow() + (build.left or 0))
		end
		if brocha.espera == nil then -- mientras contesta, vale lo que se acaba de tocar
			extra.pintura = datos.paint or extra.pintura
			extra.pinturas = if type(datos.pinturas) == "table" then table.clone(datos.pinturas) else nil
			table.clear(porPintar)
		end
		repintar()
	elseif que == "MontajeListo" then
		extra.obra = nil
		repintar()
		if ventana and ventana.visible() then
			ventana.elegir(datos.id)
		end
		Plataforma.listo(datos.id)
	end
end
function HangarController.start()
	Tablon.start(leer, Plataforma.cerca)
	Plataforma.start(leer, Tablon.pintar)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, quien: Player)
		if quien ~= player then
			return
		end
		local pieza: Instance? = prompt.Parent
		while pieza and pieza ~= workspace do
			if pieza:HasTag("MecaCatalogo") then
				HangarController.abrir("consola", 1)
				return
			elseif pieza:HasTag("MecaPintura") then
				HangarController.abrir("consola", "pintura")
				return
			end
			pieza = pieza.Parent
		end
	end)
	for _, nombre in ATRIBUTOS do
		player:GetAttributeChangedSignal(nombre):Connect(function()
			if nombre == "MecaObra" or nombre == "MecaObraFin" then
				extra.obra = nil
			elseif nombre == "MecaEquipado" then
				extra.puesto = nil
			elseif nombre == "MecaPrecio" or nombre == "MecaSiguiente" then
				tramite.seguro = nil -- lo que se iba a confirmar ya no cuesta lo mismo
				Estado.olvidar()
			end
			repintar()
		end)
	end
	task.spawn(function()
		local monedas = player:WaitForChild("leaderstats"):WaitForChild("Monedas")
		monedas.Changed:Connect(function(valor)
			Estado.apuntar(valor, os.clock())
			repintar()
		end)
	end)
	task.spawn(function()
		ReplicatedStorage:WaitForChild("MechaRemotes"):WaitForChild("Event").OnClientEvent:Connect(recibir)
		sincronizar()
	end)
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("OpenShop").OnClientEvent:Connect(function(tienda)
		if tienda == "Mecas" then
			HangarController.abrir("consola")
		else
			HangarController.cerrar() -- se ha abierto otra tienda
		end
	end)
end

return HangarController
