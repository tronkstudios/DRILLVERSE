-- «Combate de práctica» (lote 12): una sala aparte, opcional y solo para pruebas internas, mientras el juego normal
-- sigue sin enemigos. Todo está detrás de Config/Combate.PRACTICA: con false, start() no crea ni escucha nada.
--   PracticaController.start()    PracticaController.entra()    PracticaController.sale()
-- Se entra por la puerta del mapa (Combat/PracticaPuerta): E, X o cuadrado, tocar o hacer clic en «Entrar». Atajos: la
-- tecla P y, con mando, dejar pulsado el stick derecho (R3; el izquierdo llama al meca). Si en el mapa no hay puerta,
-- sale el botón PRACTICAR. Se sale con SALIR, P o la cruceta hacia abajo, y vuelves a donde estabas. También se entra
-- poniendo el atributo PracticaCombate = true en el jugador. Dentro no hay daño, premios ni música: el rival solo
-- existe en tu pantalla.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combate = require(Shared.Config.Combate)

local player = Players.LocalPlayer
local PracticaController = {}

local K, U = Enum.KeyCode, Enum.UserInputType
local MANDOS = {
	[K.F] = "golpe", [K.ButtonX] = "golpe", [K.ButtonR2] = "golpe", [K.C] = "guardia", [K.ButtonL2] = "guardia",
	[K.Q] = "esquiva", [K.ButtonB] = "esquiva", [K.R] = "habilidad", [K.ButtonY] = "habilidad",
}
local ACCIONES = {
	[K.DPadDown] = "salir", [K.H] = "tienda", [K.DPadLeft] = "tienda", [K.T] = "rival", [K.DPadRight] = "rival",
	[K.V] = "ritmo", [K.DPadUp] = "ritmo", [K.K] = "saltar", [K.ButtonL3] = "saltar",
}
local REPASO = 0.05 -- s entre dos repasos de la pantalla
local MANTENER = 0.6 -- s con R3 pulsado para entrar

local M = nil -- los módulos, solo si hay práctica
local entrada = nil -- el botón de la pantalla, si no hay puerta en el mapa
local s = nil -- la sesión: { sala, tu, rival, hud, ... } mientras estás dentro
local aprendido = false -- los pasos guiados salen una vez por partida

local function carga()
	local Combat, Controllers = script.Parent.Parent:WaitForChild("Combat"), script.Parent
	M = {
		Combat = require(Shared.Config.Combat), Practica = require(Shared.Config.Practica), Eventos = require(Shared.PracticaEventos),
		Aviso = require(Combat.AvisoAtaque), Camara = require(Combat.PracticaCamara), Efectos = require(Combat.PracticaEfectos),
		Jugador = require(Combat.PracticaJugador), Poses = require(Combat.Poses), Puerta = require(Combat.PracticaPuerta), Rival = require(Combat.PracticaRival), Sala = require(Combat.PracticaSala),
		Controles = require(Controllers.Controles), Hud = require(Controllers.PracticaHud), Toasts = require(Controllers.Toasts), UiKit = require(Controllers.UiKit),
	}
	-- Elegir, comprar y equipar habilidades va aparte: sin ese módulo o sin su servidor, usas la de tu taladro.
	local tienda = Controllers:FindFirstChild("PracticaTienda")
	M.Tienda = if tienda then require(tienda) else nil
end

local function busca(lista, id: string)
	for i, item in lista do
		if item.id == id then
			return item, i
		end
	end
	return lista[1], 1
end

------------------------------------------------------------------ PASOS
local function pantalla()
	local paso = s.paso and M.Practica.PASOS[s.paso]
	local ahora = paso or (if s.fin then M.Practica.FIN else nil)
	s.hud:pon({ modo = s.modo, ritmo = s.ritmo, paso = ahora, cuenta = s.cuenta, racha = s.tu.racha, mejor = s.mejor })
end
local function rival()
	s.rival:pon(s.modo, s.ritmo)
end
local function alPaso(i: number?)
	local paso = i and M.Practica.PASOS[i]
	s.paso, s.cuenta = if paso then i else nil, 0
	if paso then
		s.modo, s.ritmo = busca(M.Practica.MODOS, paso.modo), busca(M.Practica.RITMOS, paso.ritmo)
	else
		aprendido = true
		s.modo, s.ritmo = busca(M.Practica.MODOS, "todo"), busca(M.Practica.RITMOS, "normal")
	end
	rival()
	pantalla()
end
-- ¿Esto cuenta para el paso en el que estás?
local CUENTA = {
	golpe = function(evento) return evento == "golpe" end,
	carga = function(evento, info) return evento == "carga" and info.fase == "suelta" and info.carga >= 0.95 end,
	guardia = function(evento) return evento == "parada" end,
	parada = function(evento, info) return evento == "parada" and info.perfecta end,
	esquiva = function(evento, info) return evento == "esquiva" and info.amenaza end,
	habilidad = function(evento) return evento == "habilidad" end,
}
local function mira(evento: string, info)
	if not s then
		return
	end
	s.mejor = math.max(s.mejor, s.tu.racha)
	local paso = s.paso and M.Practica.PASOS[s.paso]
	if paso and not s.salta and CUENTA[paso.id](evento, info) then
		s.cuenta += 1
		if s.cuenta >= paso.veces then
			-- Un respiro para ver el último acierto antes de cambiar la tarjeta.
			s.salta = os.clock() + 0.7
		end
	end
	pantalla()
end

------------------------------------------------------------------ BOTONES Y TECLAS
-- El chat va aparte: GetFocusedTextBox no lo cuenta.
local function chat(): any
	return TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
end
local function escribiendo(): boolean
	local barra = chat()
	return GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil or (barra ~= nil and barra.IsFocused)
end
local function parado(): boolean
	return escribiendo() or (M.Tienda ~= nil and M.Tienda.abierta())
end
-- Un viaje te ha movido o está a punto: la sala se cierra en el fotograma siguiente, y hasta entonces nada cuenta.
local function fuera(): boolean
	return not s.sala:contigo() or player:GetAttribute("Viajando") == true
end
local function vale(): boolean
	return s ~= nil and not parado() and not fuera()
end
-- Lo que corta lo que tengas pulsado: el menú, escribir, el chat, perder la ventana o quedarse sin mando.
local function cortes(fn: () -> ()): { RBXScriptConnection }
	local cables = {}
	for _, senal in { UserInputService.WindowFocusReleased, UserInputService.TextBoxFocused, GuiService.MenuOpened, UserInputService.GamepadDisconnected } do
		table.insert(cables, senal:Connect(fn))
	end
	local barra = chat()
	if barra then
		table.insert(cables, barra:GetPropertyChangedSignal("IsFocused"):Connect(function()
			if barra.IsFocused then
				fn()
			end
		end))
	end
	return cables
end
-- Cada mando recuerda quién lo pulsó: soltar otro dedo u otra tecla no lo suelta.
local function mismo(a, b): boolean
	return a == b or (a.UserInputType ~= U.Touch and a.UserInputType == b.UserInputType and a.KeyCode == b.KeyCode)
end
local function pulsa(que: string, input, raton: boolean?)
	if vale() and not s.manos[que] then
		s.manos[que] = input
		s.tu:pulsa(que, raton)
	end
end
local function mantener(button: GuiButton, down, up)
	button.InputBegan:Connect(function(input)
		if (input.UserInputType == U.Touch or input.UserInputType == U.MouseButton1) and vale() and not s.dedos[button] then
			s.dedos[button] = { input = input, up = up }
			down()
		end
	end)
end
-- Interrumpir no es soltar: primero se cancela lo que estaba a medias y después se olvida quién pulsaba, sin hacer
-- lo que hace cada botón al soltarlo (soltar Golpe lanza la carga).
local function suelta_todo()
	if s then
		s.tu:suelta_todo()
		table.clear(s.manos)
		table.clear(s.dedos)
	end
end

local function acciones()
	local function siguiente(lista, actual)
		return lista[(table.find(lista, actual) or 0) % #lista + 1]
	end
	return {
		salir = PracticaController.sale,
		tienda = if M.Tienda and M.Tienda.hay() then function()
			suelta_todo()
			M.Tienda.alterna()
		end else nil,
		rival = function()
			s.modo = siguiente(M.Practica.MODOS, s.modo)
			rival()
			pantalla()
		end,
		ritmo = function()
			s.ritmo = siguiente(M.Practica.RITMOS, s.ritmo)
			rival()
			pantalla()
		end,
		saltar = function()
			if s.paso then
				s.salta = nil
				alPaso(nil)
			end
		end,
	}
end
local function teclas()
	table.insert(s.cables, UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not s then
			return
		end
		local que, accion = MANDOS[input.KeyCode], ACCIONES[input.KeyCode]
		if que then
			pulsa(que, input)
		elseif input.UserInputType == U.MouseButton1 then
			pulsa("golpe", input, true)
		elseif accion and s.acciones[accion] and (not parado() or (input.KeyCode == K.H and not escribiendo())) then
			-- Con las habilidades abiertas, H las cierra. La cruceta no: con mando sirve para moverse por ellas (y cierra B).
			s.acciones[accion]()
		end
	end))
	table.insert(s.cables, UserInputService.InputEnded:Connect(function(input)
		if not s then
			return
		end
		-- Si lo corta el sistema (una llamada, un gesto del móvil) o te llevan de viaje, tampoco es soltar.
		local corte = input.UserInputState == Enum.UserInputState.Cancel or fuera()
		for que, dueno in table.clone(s.manos) do
			if mismo(dueno, input) then
				if corte then
					suelta_todo()
					return
				end
				s.manos[que] = nil
				s.tu:suelta(que)
			end
		end
		for button, dedo in table.clone(s.dedos) do
			if mismo(dedo.input, input) then
				if corte then
					suelta_todo()
					return
				end
				s.dedos[button] = nil
				dedo.up()
			end
		end
	end))
	for _, cable in cortes(suelta_todo) do
		table.insert(s.cables, cable)
	end
end

------------------------------------------------------------------ PANTALLA DE COMBATE
local function consejo(tu, now: number, amenaza, cerca: boolean): string
	if now < tu.consejoHasta then
		return tu.consejo
	elseif tu.carga then
		return if tu.llena then "¡SUELTA! Potencia máxima" else "Sigue pulsando…"
	elseif amenaza then
		return if amenaza.unblockable then "¡Esquiva!" elseif tu.guardia then "¡Aguanta!" else "¡Guardia!"
	elseif now <= tu.contraHasta then
		return "¡Contraataca!"
	elseif tu.guardia then
		return "Golpea sin soltar: barrido"
	elseif not cerca then
		return "Acércate al muñeco"
	end
	return "Mantén golpe para cargar"
end
local function repaso(now: number)
	local tu, G = s.tu, M.Practica.GOLPE
	local amenaza = s.rival:amenaza(tu:sitio(), now, 2)
	M.Aviso.mira(tu.root, tu.guardia, if amenaza then { hit = amenaza.hit, unblockable = amenaza.unblockable, tecla = s.hud:textos() } else false)
	local otro = s.rival:objetivos()[1]
	-- A tiro = el próximo golpe llega, contando lo que te adelanta el que menos avanza.
	local cerca = otro ~= nil and (otro.pos - tu:sitio()).Magnitude - otro.size / 2 <= G.tope + math.min(table.unpack(G.avance))
	M.Poses.setCombat(tu.personaje, otro ~= nil and not tu.guardia, if otro then tu:mundo(otro.pos, 3) else nil)
	local def = M.Combat.Abilities[tu.id]
	local carga = tu.carga and math.clamp((now - tu.carga) / M.Practica.CARGA.llena, 0, 1)
	local contra = now <= tu.contraHasta
	local paso = s.paso and M.Practica.PASOS[s.paso]
	s.hud.barra.render({
		-- En una pantalla enana no hay sitio para «Objetivo»: basta el cartel que lleva encima.
		target = if otro and not s.hud.enana then s.rival.model else nil, count = 1, inReach = cerca,
		combo = if now - tu.ultimo <= M.Combat.COMBO_RESET then tu.golpe else 0,
		tip = consejo(tu, now, amenaza, cerca),
		names = { if tu.guardia then "BARRIDO" elseif tu.carga then (if tu.llena then "SUELTA" else "CARGA") elseif contra then "CONTRA" else "GOLPE", if tu.guardia then "CUBIERTO" else "GUARDIA", "ESQUIVA", def.icon },
		lesson = paso and paso.boton, danger = if amenaza and not tu.carga then (if amenaza.unblockable then 3 else 2) else nil,
		pending = false, blocking = tu.guardia, charge = carga, charged = tu.llena and tu.carga ~= nil,
		left = { math.max(0, tu.listo - now), 0, math.max(0, tu.esquivaLista - now), math.max(0, tu.habilidadLista - now) },
		duration = { G.espera[3], 1, M.Practica.ESQUIVA.espera, def.cooldown },
	})
end

local function fotograma(dt: number)
	local now = os.clock()
	if not s.sala:sigue() then
		PracticaController.cierra(false)
		return
	elseif player:GetAttribute("Viajando") then -- te llevan de viaje: se sale antes
		PracticaController.cierra(true)
		return
	end
	dt = math.min(dt, 1 / 12)
	s.tu:paso(dt, now)
	s.rival:paso(dt, now, s.tu:sitio(), s.tu:libre(now) and (M.Tienda == nil or not M.Tienda.abierta()))
	if s.salta and now >= s.salta then
		s.salta = nil
		local sigue = s.paso + 1
		if M.Practica.PASOS[sigue] then
			alPaso(sigue)
		else
			s.fin = now + 3.5
			alPaso(nil)
		end
	elseif s.fin and now >= s.fin then
		s.fin = nil
		pantalla()
	end
	if now >= s.siguiente then
		s.siguiente = now + REPASO
		repaso(now)
	end
end

------------------------------------------------------------------ ENTRAR Y SALIR
local function taladro(character: Model): (Tool?, boolean)
	for i, sitio in { character, player:FindFirstChildOfClass("Backpack") } do
		for _, item in sitio:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("DrillId") then
				return item, i == 1
			end
		end
	end
	return nil, false
end

function PracticaController.dentro(): boolean
	return s ~= nil
end
-- La habilidad que llevas en la sala. Con id, la cambia.
function PracticaController.habilidad(id: string?): string?
	if s and id then
		s.tu:lleva(id)
	end
	return s and s.tu.id
end

function PracticaController.entra(): boolean
	if s or not M then
		return false
	end
	if not M.Controles.foot() then
		if player:GetAttribute("ConMecha") then
			M.Toasts.show("Baja antes de lo que estés montando")
		end
		return false
	end
	local character = player.Character
	local tool, enMano = nil, false
	if character then
		tool, enMano = taladro(character)
	end
	if not character or not tool then
		M.Toasts.show("Coge antes un taladro")
		return false
	end
	local sala, motivo = M.Sala.entra(character)
	if not sala then
		M.Toasts.show(motivo)
		return false
	end
	-- Pase lo que pase a partir de aquí, se puede salir y todo vuelve a su sitio.
	s = { sala = sala, cables = {}, manos = {}, dedos = {}, cuenta = 0, mejor = 0, siguiente = 0, tool = tool, enMano = enMano }
	local ok, err = pcall(function()
		if not enMano then
			sala.humanoid:EquipTool(tool)
		end
		s.poses, s.aviso = M.Poses.start(), M.Aviso.start()
		M.Efectos.start()
		s.rival = M.Rival.nuevo(sala, function(...)
			return s.tu:recibe(...)
		end)
		s.tu = M.Jugador.nuevo(sala, s.rival)
		local estilo = M.Combat.DrillStyles[tool:GetAttribute("DrillId")]
		s.tu.id = (M.Tienda and M.Tienda.equipada()) or (estilo and estilo.ability) or "Quake"
		s.acciones = acciones()
		s.acciones.mantener = mantener
		s.acciones.barra = {
			begin = function() s.tu:pulsa("golpe") end, stop = function() s.tu:suelta("golpe") end,
			guard = function() s.tu:pulsa("guardia") end, lower = function() s.tu:suelta("guardia") end,
			dodge = function() s.tu:pulsa("esquiva") end, special = function() s.tu:pulsa("habilidad") end, cycle = function() end,
		}
		s.hud = M.Hud.nuevo(s.acciones)
		if M.Tienda then
			M.Tienda.start(s.tu)
		end
		for _, evento in { "golpe", "carga", "parada", "esquiva", "recibe", "habilidad" } do
			table.insert(s.cables, { Disconnect = M.Eventos.conectar(evento, function(info)
				mira(evento, info)
			end) })
		end
		teclas()
		M.Camara.start(function()
			local otro = s and s.rival:objetivos()[1]
			return if otro then s.tu:mundo(otro.pos, 2) else nil
		end, sala)
		alPaso(if aprendido then nil else 1)
		table.insert(s.cables, RunService.RenderStepped:Connect(function(dt)
			local bien, problema = pcall(fotograma, dt)
			if not bien then
				warn("[Practica]", problema)
				PracticaController.cierra(true)
			end
		end))
	end)
	if not ok then
		warn("[Practica]", err)
		PracticaController.cierra(true)
		return false
	end
	M.Eventos.emite("entra", {})
	return true
end

-- Quita todo lo de la sala, en orden, aunque algo falle por el camino. volver = devolverte a donde estabas.
function PracticaController.cierra(volver: boolean)
	local sesion = s
	if not sesion then
		return
	end
	s = nil
	local function hace(fn)
		local ok, err = pcall(fn)
		if not ok then
			warn("[Practica] al salir:", err)
		end
	end
	for _, cable in sesion.cables do
		cable.Disconnect(cable)
	end
	if M.Tienda then
		hace(M.Tienda.stop)
	end
	if sesion.tu then
		hace(function() sesion.tu:quita() end)
	end
	if sesion.rival then
		hace(function() sesion.rival:quita() end)
	end
	hace(M.Efectos.stop)
	if sesion.aviso then
		hace(M.Aviso.stop)
	end
	if sesion.poses then
		hace(M.Poses.stop)
	end
	if sesion.hud then
		hace(function() sesion.hud:quita() end)
	end
	-- La cámara, después de moverte: así lo primero que se ve ya es lo de antes.
	local vuelto = false
	hace(function() vuelto = sesion.sala:sale(volver) end)
	hace(function() M.Camara.stop(vuelto) end)
	if not sesion.enMano and sesion.tool.Parent == sesion.sala.personaje and sesion.sala.humanoid.Health > 0 then
		hace(function() sesion.sala.humanoid:UnequipTools() end)
	end
	M.Eventos.emite("sale", { posicion = sesion.sala.origen.Position })
end
function PracticaController.sale()
	PracticaController.cierra(true)
end
local function alterna()
	if escribiendo() then
		return
	elseif s then
		PracticaController.sale()
	else
		PracticaController.entra()
	end
end

-- El botón de entrar si en el mapa no hay puerta, donde el combate normal tenía sus mandos: ese hueco está libre.
function PracticaController.sitioBoton(w: number, h: number): (number, number, number)
	local enana = w > h and w < 540 -- cabe justo entre las herramientas y saltar
	return w - (if enana then 98 else 126), math.min(math.floor(h / 2) + 128, h - 30), if enana then 108 else 124
end
local function boton()
	local gui = M.UiKit.new("ScreenGui", { Name = "PracticaEntrada", ResetOnSpawn = false, DisplayOrder = 1 })
	local b = M.UiKit.button(gui, { Name = "Practicar", Size = UDim2.fromOffset(124, 44), AnchorPoint = Vector2.new(1, 0.5) }, "PRACTICAR", M.UiKit.COLORS.blue, nil, PracticaController.entra)
	b.frame.Selectable = false
	-- Con mando no se puede pulsar en la pantalla: el letrero dice cómo se entra.
	local tecla = M.Hud.chapa(b.frame, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 5, 0, -9) })
	local function letrero()
		local device = M.Controles.device()
		tecla.Visible = device ~= "Touch"
		tecla.Text = if device == "Gamepad" then "MANTÉN " .. M.Controles.label(K.ButtonR3) else "P"
		tecla.Size = UDim2.fromOffset(if device == "Gamepad" then 104 else 24, 22)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(letrero)
	letrero()
	local function coloca()
		local x, y, ancho = PracticaController.sitioBoton(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		b.frame.Position, b.frame.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(ancho, 44)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(coloca)
	coloca()
	return gui
end

local arrancado = false
function PracticaController.start()
	if arrancado or not Combate.PRACTICA or not require(Shared.Config.Practica).esProbador(player) then
		return
	end
	arrancado = true
	carga()
	M.Puerta.start(PracticaController.entra, function()
		if entrada then
			entrada:Destroy()
			entrada = nil
		end
	end)
	task.delay(M.Practica.ENTRADA.espera, function()
		if not M.Puerta.vista() then
			entrada = boton()
		end
	end)
	M.Controles.bind("PracticaCombate", K.P, alterna)
	local vez = 0
	UserInputService.InputBegan:Connect(function(input)
		if s or input.KeyCode ~= K.ButtonR3 then
			return
		end
		vez += 1
		local esta = vez
		-- Sigue pulsado mientras no llegue ni soltarlo ni un corte. No se pregunta a IsGamepadButtonDown: con un mando
		-- simulado dice que no.
		task.delay(MANTENER, function()
			if esta == vez and not s and not parado() then
				PracticaController.entra()
			end
		end)
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == K.ButtonR3 then
			vez += 1 -- soltar y volver a pulsar empieza de cero
		end
	end)
	cortes(function()
		vez += 1 -- y si algo lo corta, aunque sea un momento, también
	end)
	player:GetAttributeChangedSignal("PracticaCombate"):Connect(function()
		if player:GetAttribute("PracticaCombate") then
			player:SetAttribute("PracticaCombate", nil)
			PracticaController.entra()
		end
	end)
	-- Al morir o reaparecer se cierra en el acto, sin esperar al siguiente fotograma.
	player.CharacterRemoving:Connect(function()
		PracticaController.cierra(false)
	end)
end

return PracticaController
