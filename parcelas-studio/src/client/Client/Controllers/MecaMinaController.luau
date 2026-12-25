-- MECA DE MINA, LO TUYO: subir y guardarlo, y picar con él las rocas de siempre. El cliente solo pide («Call» y
-- «Picar»); el servidor (MecaMina) decide. Lo arranca MechaController, que le pasa el estado y le deja mover el
-- brazo al final de su animación (stepRigs).
--
-- Cómo se pica, igual que a pie (DrillController):
--   · Ratón y dedo: la roca señalada y ninguna otra (DrillPuntero). Se conserva aunque se mueva la cámara.
--   · Mando (R2) y botón PICAR de la pantalla: la roca de delante, la que ya lleva el contorno.
--   · Mientras se mantiene, al romperse una se sigue con la de delante. Un dedo que se arrastra mira, no pica.
--   · Una ventana, un viaje o bajarse lo cortan, y no se reanuda hasta otra pulsación.
-- La broca solo golpea cuando la punta toca la roca: si no llega, el meca anda o se gira hacia ella.
--
-- Quién pinta y quién suena en cada golpe tuyo (contratos de Minerales, Sonido y Efectos, 25-12): PicarEventos.golpe
-- mueve la roca, pinta, suena y pone el número, igual que a mano. «meca_golpe» va además, y solo es la capa del motor
-- del meca. Nunca suenan dos golpes de roca a la vez.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalogo = require(Shared.Mecha.MecaCatalogo)
local Config = require(Shared.Mecha.MechaConfig)
local DrillReach = require(Shared.DrillReach)
local Eventos = require(Shared.Mecha.MecaEventos)
local PicarEventos = require(Shared.PicarEventos)

local AvisoCentral = require(script.Parent.AvisoCentral)
local Camara = require(script.Parent.MecaMinaCamara)
local Contacto = require(script.Parent.MecaMinaContacto)
local Controls = require(script.Parent.Controles)
local Cuerpo = require(script.Parent.MecaMinaCuerpo)
local DrillPuntero = require(script.Parent.DrillPuntero)
local Effects = require(script.Parent.Effects)
local FloatingNumbers = require(script.Parent.FloatingNumbers)
local HudLayout = require(script.Parent.HudLayout)
local Piloto = require(script.Parent.MecaMinaPiloto)
local RockFeel = require(script.Parent.RockFeel)
local RockWearController = require(script.Parent.RockWearController)
local Rocas = require(script.Parent.MecaMinaRocas)
local SoundController = require(script.Parent.SoundController)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local PLANO = Vector3.new(1, 0, 1)
local TECLA, BOTON = Enum.KeyCode.H, Enum.KeyCode.ButtonL3 -- subir y guardar
local LEJOS = 45 -- studs: a una roca más lejana no se va solo
local ARRASTRE = 20 -- px que hay que mover el ratón para pasar a otra roca sin soltar
local QUIETO, MIRAR = 14, 0.25 -- px y s: un dedo que se mueve nada más tocar viene a mirar, no a picar
local DEDO = 0.12 -- s que espera el primer golpe del dedo, por si era para mirar
local REMATE = 0.5 -- s: una pulsación corta también da su golpe
local PREGUNTA = 2.5 -- s entre avisos de mochila llena
local ENTRE = 0.12 -- s entre miradas a la roca de delante
local REPASO = 0.4 -- s entre repasos de los botones (el estado puede llegar antes que el personaje)

local MecaMina = {}

local accion: RemoteEvent
local estado: any = { mounted = false }
local dentro = false -- montado en un meca de mina
local modelo: Model?
local gui, boton, picar, etiqueta
local llena, llenaDe = false, nil

-- La pulsación en curso.
local pulsa: { fuente: string, input: InputObject?, desde: number, golpes: number, punto: Vector2, mirando: boolean, remate: number? }?
local sel: any -- la roca que se pica: { roca, debil, punto }
local marcada, proxima, proximaMirada = nil, nil, 0
local punto, normal, puntoDe, miraPunto, seVe = Vector3.zero, Vector3.yAxis, nil, 0, true
local siguiente = 0 -- cuándo toca el próximo golpe
local andar: Vector3? = nil -- el meca va solo hacia la roca
local aMano = false -- lo mueve el jugador
local girado = false
local atasco = DrillReach.tracker()
local ultimoNo, negada = -math.huge, nil
local ultimaRoca, ultimaDonde, ultimoGolpe = nil, Vector3.zero, -10
local avisado = false
local poder, ritmo = 0, 1 -- los de tu taladro, para enseñar ya lo que baja la roca
local proximoRepaso = 0

local function raiz(): (BasePart?, Humanoid?)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function miMeca(): Model?
	if modelo and modelo.Parent and modelo:GetAttribute("OwnerUserId") == player.UserId then
		return modelo
	end
	modelo = nil
	for _, m in game:GetService("CollectionService"):GetTagged("Mecha") do
		if m:GetAttribute("Modo") == "mina" and m:GetAttribute("OwnerUserId") == player.UserId and m:IsDescendantOf(workspace) then
			modelo = m
			break
		end
	end
	return modelo
end

-- Con una ventana abierta o de viaje no se pica.
local function libre(): boolean
	local char = player.Character
	return not Controls.busy() and not player:GetAttribute("Viajando") and not (char and char:GetAttribute("Riding"))
end

local function pies(m: Model): number
	local base = m.PrimaryPart :: BasePart
	return base.Position.Y - base.Size.Y / 2
end

------------------------------------------------------------------ mochila
local function mirarMochila()
	local m = miMeca()
	if llenaDe == nil and m then
		llena = (m:GetAttribute("Carga") or 0) >= 1
	end
end

-- Opcional: quien tenga la instantánea del jugador la pasa aquí y la mochila del meca no espera al servidor.
function MecaMina.mochila(lleva: number, caben: number)
	llenaDe = lleva / math.max(caben, 1)
	llena = lleva >= caben
	local m = dentro and miMeca()
	if m then
		Cuerpo.carga(m, llenaDe)
	end
end

------------------------------------------------------------------ soltar
local function contorno(roca: BasePart?)
	local ve = roca and RockWearController.visual(roca) or nil
	if ve ~= marcada then
		marcada = ve
		Effects.setTarget(ve)
	end
end

-- El brazo vuelve a su sitio y el meca deja de andar y girarse solo.
local function descansar()
	andar = nil
	sel, puntoDe = nil, nil
	DrillReach.reset(atasco)
	local m = dentro and miMeca()
	if m then
		Cuerpo.apuntar(m, nil)
	end
	if girado then
		girado = false
		local _, humanoid = raiz()
		if humanoid then
			humanoid.AutoRotate = true
		end
	end
end

-- Taladrando = la broca está tocando roca, o lo hacía hace un momento (entre una y la siguiente). Con él, el HUD pliega
-- lo secundario: ni mirar, ni andar hacia una roca, ni pulsar sin roca lo encienden.
local botonAbajo = false -- hay un dedo en PICAR, aunque ahora mande otro
local tocaba = -math.huge
local function taladrando(si: boolean)
	if dentro and (player:GetAttribute("Taladrando") == true) ~= si then
		player:SetAttribute("Taladrando", si or nil)
	end
end

local function soltar()
	pulsa, tocaba = nil, -math.huge
	descansar()
	contorno(nil)
	proxima = nil
	taladrando(false)
end

------------------------------------------------------------------ pulsar
local function empieza(fuente: string, input: InputObject?, x: number, y: number)
	pulsa = { fuente = fuente, input = input, desde = os.clock(), golpes = 0, punto = Vector2.new(x, y), mirando = false }
end

-- La roca señalada, si se puede ir hasta ella.
local function bajoCursor(root: BasePart, m: Model): any
	local p = pulsa :: any
	local b = Rocas.apuntada(p.punto.X, p.punto.Y, p.fuente == "dedo", if os.clock() - ultimoGolpe < 2 then ultimaRoca else nil)
	return if b and Rocas.vale(b.roca, pies(m)) and Rocas.hueco(b.roca, root.Position) <= LEJOS then b else nil
end

local function pulsar(input: InputObject)
	local tipos = Enum.UserInputType
	local tipo = input.UserInputType
	local root = raiz()
	local m = miMeca()
	if not dentro or not root or not m or not m.PrimaryPart or not libre() or (pulsa and not (pulsa :: any).mirando) then
		return -- un dedo que mira o mueve el mando de andar no impide picar con el otro
	end
	if input.KeyCode == Enum.KeyCode.ButtonR2 then
		empieza("mando", input, 0, 0)
	elseif tipo == tipos.MouseButton1 or tipo == tipos.Touch then
		if DrillPuntero.ajeno(input) then
			return
		end
		empieza(if tipo == tipos.Touch then "dedo" else "raton", input, input.Position.X, input.Position.Y)
		sel = bajoCursor(root, m)
		if not sel then
			-- Ni suelo, ni aire, ni pared: no se pica nada. El ratón puede arrastrarse hasta una roca.
			(pulsa :: any).mirando = tipo == tipos.Touch
		end
	end
end

local function levantar(input: InputObject)
	local p = pulsa
	if not p or not p.input or not Controls.same(p.input, input) then
		return
	end
	-- Un toque corto y quieto sobre una roca da un golpe, aunque se suelte antes de que llegue el brazo.
	if sel and p.golpes == 0 and not p.mirando and not p.remate and os.clock() - p.desde < 0.35 then
		p.remate = os.clock() + REMATE
		return
	end
	soltar()
end

local function mueve(input: InputObject)
	local p = pulsa
	if not p then
		return
	end
	local dedo = p.fuente == "dedo" and input == p.input
	if not dedo and not (p.fuente == "raton" and input.UserInputType == Enum.UserInputType.MouseMovement) then
		return
	end
	local va = Vector2.new(input.Position.X, input.Position.Y)
	if dedo and not p.mirando and p.golpes == 0 and os.clock() - p.desde < MIRAR and (va - p.punto).Magnitude > QUIETO then
		p.mirando = true
		descansar()
		taladrando(false)
	end
	if not dedo then
		p.punto = va
	end
end

------------------------------------------------------------------ elegir roca
local anclaRaton = Vector2.zero
local function elegir(root: BasePart, m: Model, ahora: number): any
	local p = pulsa :: any
	if p.fuente == "raton" then
		p.punto = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	end
	local suelo = pies(m)
	local vale = sel and Rocas.vale(sel.roca, suelo) and Rocas.hueco(sel.roca, root.Position) <= LEJOS
	if vale and aMano and Rocas.hueco(sel.roca, root.Position) > Catalogo.ALCANCE + 3 then
		vale = false -- el jugador se ha ido a otra parte
	end
	if vale then
		-- Arrastrar el ratón hasta otra roca la cambia sin soltar.
		if p.fuente == "raton" and (p.punto - anclaRaton).Magnitude > ARRASTRE and ahora >= proximaMirada then
			proximaMirada = ahora + ENTRE
			local otra = bajoCursor(root, m)
			if otra and otra.roca ~= sel.roca then
				sel, anclaRaton = otra, p.punto
			end
		end
		return sel
	end
	if sel then
		descansar()
	end
	if ahora < proximaMirada then
		return nil
	end
	proximaMirada = ahora + ENTRE
	if p.fuente == "raton" then
		sel, anclaRaton = bajoCursor(root, m), p.punto
	end
	-- Sin señalar ninguna: la de delante. Con ratón y dedo, solo para seguir después de haber picado ya.
	if not sel and (p.fuente == "mando" or p.fuente == "boton" or p.golpes > 0) then
		sel = Rocas.delante(root.Position, root.CFrame.LookVector, suelo, proxima, llena)
	end
	proxima = sel and sel.roca
	return sel
end

------------------------------------------------------------------ el golpe
local function responder(m: Model, b: any, at: Vector3, hacia: Vector3)
	local roca: BasePart = b.roca
	local id = m:GetAttribute("Meca") or 1
	local nivel = Catalogo.fuerza(id, player:GetAttribute("MecaNivel") or 1)
	local golpe = Catalogo.golpe(nivel, poder, ritmo)
	RockFeel.work()
	contorno(roca)
	local info = PicarEventos.golpe(roca, at, hacia, { fuente = "meca", mio = true, debil = b.debil, potencia = golpe, fuerza = 1.35 })
	Eventos.emitir("meca_golpe", {
		jugador = player, mio = true, id = id, roca = roca, posicion = at, normal = hacia,
		mineral = info.mineral, color = info.color, rareza = info.rareza, vida = info.vida,
	})
	local cuantas = Catalogo.LISTA[nivel].rocas - 1
	local root = raiz()
	local cerca = if root and roca:GetAttribute("Lucky") ~= true then Rocas.vecinas(roca, cuantas, root.Position) else {}
	if #cerca > 0 then
		local sitios = {}
		for i, otra in cerca do
			sitios[i] = otra.Position
			-- Solo se apunta que es tuyo, por si se rompe: el golpe de estas lo pinta la onda.
			PicarEventos.fichaGolpe(otra, otra.Position, hacia, { fuente = "meca", mio = true, potencia = golpe * Catalogo.VECINAS })
		end
		Eventos.emitir("meca_onda", { jugador = player, mio = true, id = id, posicion = at, radio = Catalogo.RADIO_VECINAS, rocas = sitios })
	end
	RockFeel.haptic("hit")
	Camara.golpe(0.07)
end

local function golpear(m: Model, b: any, ahora: number)
	siguiente = Contacto.siguiente(siguiente, ahora, Catalogo.RITMO)
	local p = pulsa :: any
	p.golpes += 1
	ultimaRoca, ultimaDonde, ultimoGolpe = b.roca, b.roca.Position, ahora
	-- Primero el golpe: si falla algún efecto, ya ha llegado al servidor.
	accion:FireServer("Picar", { roca = b.roca, debil = b.debil })
	Cuerpo.golpe(m, ahora)
	local bien, fallo = pcall(responder, m, b, punto, normal)
	if not bien and not avisado then
		avisado = true
		warn("[MecaMina] fallo en los efectos del golpe (el golpe sí cuenta):", fallo)
	end
	b.debil = false -- el punto débil se vuelve a señalar en cada golpe
	if p.remate then
		soltar()
	end
end

-- Mochila llena, como a pie: el «no» suena al momento en cada pulsación nueva y luego cada PREGUNTA segundos; el
-- servidor manda el aviso de texto.
local function negar(b: any, ahora: number)
	if negada ~= pulsa or ahora - ultimoNo >= PREGUNTA then
		negada = pulsa
		if not AvisoCentral.mochila() then
			SoundController.play("bag_full")
		end
		Eventos.emitir("meca_mochila_llena", {})
		if ahora - ultimoNo >= PREGUNTA then
			ultimoNo = ahora
			accion:FireServer("Picar", { roca = b.roca, debil = false })
		end
	end
	descansar()
end

------------------------------------------------------------------ cada fotograma
local refrescar: () -> ()
local function sinPulsar(root: BasePart, m: Model, ahora: number)
	-- Con mando, el contorno enseña qué roca se va a picar antes de apretar.
	if ahora < proximaMirada then
		return
	end
	proximaMirada = ahora + ENTRE
	local b = if Controls.pad() and libre() then Rocas.delante(root.Position, root.CFrame.LookVector, pies(m), proxima, llena) else nil
	local roca = if b and not (llena and Rocas.carga(b.roca)) then b.roca else nil
	if roca == proxima then -- dos miradas seguidas a la misma: cambiar el contorno cuesta un fotograma
		contorno(roca)
	end
	proxima = roca
end

local function paso(dt: number)
	local ahora = os.clock()
	if ahora >= proximoRepaso then
		proximoRepaso = ahora + REPASO
		refrescar()
	end
	local root, humanoid = raiz()
	local m = dentro and miMeca() or nil
	if not root or not humanoid or not m or not m.PrimaryPart then
		if pulsa then
			soltar()
		end
		return
	end
	mirarMochila()
	if pulsa and (not libre() or (pulsa.remate and ahora > pulsa.remate)) then
		soltar() -- ventana, viaje: para seguir hay que volver a pulsar
	end
	if botonAbajo and (not pulsa or pulsa.mirando) and libre() then
		empieza("boton", nil, 0, 0) -- el dedo de PICAR toma el relevo en cuanto el otro suelta o solo mira
	end
	if not pulsa then
		sinPulsar(root, m, ahora)
		return
	end
	if pulsa.mirando then
		return
	end
	taladrando(ahora - tocaba < 0.6)
	-- Cayendo a la capa de abajo no se pica; al llegar se busca otra vez.
	if root.AssemblyLinearVelocity.Y < -25 then
		descansar()
		return
	end
	local b = elegir(root, m, ahora)
	if not b then
		descansar()
		return
	end
	if llena and Rocas.carga(b.roca) and not Rocas.ajena(b.roca) then
		negar(b, ahora)
		return
	end
	local base = (m.PrimaryPart :: BasePart).CFrame
	local suelo = pies(m)
	if puntoDe ~= b.roca or ahora >= miraPunto then
		puntoDe, miraPunto = b.roca, ahora + 0.15
		local codo = Cuerpo.codo(m) or root.Position
		punto, normal = Rocas.contacto(b.roca, codo, math.clamp(b.punto.Y, suelo + 1, suelo + 11))
		seVe = Rocas.despejada(root.Position, b.roca)
	end
	local medidas = Cuerpo.medidas(m)
	if not seVe or not medidas then
		if not seVe and pulsa.fuente ~= "raton" then
			descansar()
		end
		return
	end

	-- ¿Llega el brazo desde aquí, puesto de frente a la roca?
	-- El cuerpo mira al centro de la roca; en las muy anchas (una Megaveta), al punto que toca.
	local plano = ((if DrillReach.radiusOf(b.roca) < 6 then b.roca.Position else punto) - root.Position) * PLANO
	local plan = if plano.Magnitude > 0.3 then Contacto.plan(CFrame.lookAt(base.Position, base.Position + plano), medidas, punto) else Contacto.plan(base, medidas, punto)
	local atascado = false
	if plan.falta > (if andar then 0.02 else 0.3) and not aMano then
		atascado = andar ~= nil and DrillReach.stalled(atasco, b.roca, plano.Magnitude, ahora)
		andar = if atascado then nil else plano.Unit
	else
		andar = nil
		DrillReach.reset(atasco)
	end
	Cuerpo.apuntar(m, if plan.falta < 5 then punto else nil)

	-- Parado, el meca se gira hacia la roca sin mover la cámara. Con la cámara fijada al cuerpo manda ella.
	local mira = base.LookVector * PLANO
	local angulo = if plano.Magnitude > 0.3 and mira.Magnitude > 0.1 then math.acos(math.clamp(plano.Unit:Dot(mira.Unit), -1, 1)) else 0
	local fijada = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	if not aMano and not andar and not fijada and angulo > (if girado then 0.04 else 0.3) then
		girado = true
		humanoid.AutoRotate = false
		root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + plano), 1 - math.exp(-dt * 9))
	elseif girado and (aMano or andar) then
		girado = false
		humanoid.AutoRotate = true
	end

	-- La punta toca: golpe al ritmo del meca.
	local puede = Cuerpo.toca(m) or (atascado and plan.falta < 3)
	if puede and Rocas.ajena(b.roca) then
		-- La ha señalado, pero es de otro: ni un golpe fingido. Se pide una vez, para que el servidor diga de quién es.
		accion:FireServer("Picar", { roca = b.roca, debil = false })
		soltar()
	elseif puede then
		tocaba = ahora
		if ahora >= siguiente and (pulsa.fuente ~= "dedo" or ahora - pulsa.desde >= DEDO) then
			golpear(m, b, ahora)
		end
	end
end

-- Va justo después del mando del jugador: si él no se mueve, el meca anda solo hacia la roca.
local function caminar()
	local _, humanoid = raiz()
	aMano = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
	if humanoid and dentro and pulsa and andar and not aMano then
		humanoid:Move(andar)
	end
end

------------------------------------------------------------------ botones de la pantalla
local function tienePuesto(): boolean
	local puesto = player:GetAttribute("MecaEquipado")
	return puesto ~= nil and puesto ~= 0 and puesto ~= "" and puesto ~= false
end

-- ¿Manda este módulo sobre la tecla de subir y guardar? En el mundo gigante sigue mandando el de siempre.
function MecaMina.manda(): boolean
	if dentro then
		return true
	end
	local root = raiz()
	return not estado.mounted and tienePuesto() and root ~= nil and not Config.inSpace(root.Position) and player:GetAttribute("OpenWorld") ~= true
end

local ultimaLlamada = -10
function MecaMina.llamar()
	local ahora = os.clock()
	if not MecaMina.manda() or not libre() or ahora - ultimaLlamada < 0.6 then
		return
	end
	ultimaLlamada = ahora
	soltar()
	accion:FireServer("Call")
end

function refrescar()
	if not gui then
		return
	end
	local tactil = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local se = MecaMina.manda() and not HudLayout.windowOpen() and not HudLayout.menuOpen() and not player:GetAttribute("Viajando")
		and not player:GetAttribute("Cinematic") and not player:GetAttribute("DialogoNpc")
	boton.frame.Visible = se
	boton.setColor(if dentro then UiKit.COLORS.grey else UiKit.COLORS.purple)
	etiqueta.Visible = not tactil
	etiqueta.Text = Controls.label(if Controls.pad() then BOTON else TECLA)
	picar.frame.Visible = se and dentro and tactil
	-- Abajo a la derecha. En táctil, PICAR va a la izquierda del botón de saltar, que Roblox hace de 70 px en pantallas
	-- pequeñas y de 120 en las demás. MI MECA, encima de los dos; en el móvil tumbado, a la izquierda de PICAR, porque
	-- encima está la tarjeta del objetivo (solo con el dibujo si entre la barra de herramientas y PICAR no cabe el texto).
	-- Con menos de 568 px de ancho, el HUD baja esa tarjeta y lo libre es la esquina de arriba. Nada se cuenta desde
	-- abajo más de lo que mide una pantalla de 220 px. En ordenador, encima de la etiqueta de versión.
	local compacto = HudLayout.compact()
	local hueco = gui.AbsoluteSize
	local chico = math.min(hueco.X, hueco.Y) <= 500
	local tumbado = chico and hueco.X > hueco.Y
	local estrecho = tumbado and hueco.X < 568
	local soloDibujo = tactil and chico and (if tumbado then hueco.X / 2 - 236 < 132 else hueco.X < 360)
	boton.setText(if soloDibujo then "" elseif dentro then "GUARDAR" else "MI MECA")
	boton.frame.Size = UDim2.fromOffset(if soloDibujo then 48 elseif compacto then 132 else 176, if compacto or soloDibujo then 48 else 56)
	boton.frame.Position = if not tactil then UDim2.new(1, -18, 1, -44) elseif estrecho then UDim2.new(1, -14, 0, 60) elseif tumbado then UDim2.new(1, -198, 1, -30) elseif chico then UDim2.new(1, -14, 1, -120) else UDim2.new(1, -14, 1, -236)
	local lado = if chico then 78 else 92
	picar.frame.Size = UDim2.fromOffset(lado, lado)
	picar.frame.Position = if chico then UDim2.new(1, -112, 1, if estrecho then -4 else -30) else UDim2.new(1, -184, 1, -104)
end

local function construirBotones()
	gui = Instance.new("ScreenGui")
	gui.Name = "MecaMinaHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	boton = UiKit.button(gui, { Name = "MiMeca", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(176, 56), Selectable = false, Visible = false },
		"MI MECA", UiKit.COLORS.purple, "robot", MecaMina.llamar)
	etiqueta = Instance.new("TextLabel")
	etiqueta.Name = "Tecla"
	etiqueta.AnchorPoint = Vector2.new(1, 0.5)
	etiqueta.Position = UDim2.new(0, 6, 0, 4)
	etiqueta.AutomaticSize = Enum.AutomaticSize.X
	etiqueta.Size = UDim2.fromOffset(28, 26)
	etiqueta.BackgroundColor3 = UiKit.COLORS.ink
	etiqueta.TextColor3 = Color3.new(1, 1, 1)
	etiqueta.Font = Enum.Font.FredokaOne
	etiqueta.TextSize = 16
	etiqueta.ZIndex = 4
	etiqueta.Parent = boton.frame
	Instance.new("UICorner", etiqueta).CornerRadius = UDim.new(0, 8)
	picar = UiKit.button(gui, { Name = "Picar", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(92, 92), Selectable = false, Visible = false },
		"PICAR", UiKit.COLORS.orange, nil, function() end)
	Controls.hold(picar.frame, function()
		botonAbajo = true
		if dentro and (not pulsa or pulsa.mirando) and libre() then
			empieza("boton", nil, 0, 0) -- con otro dedo moviendo la cámara también pica
		end
	end, function()
		botonAbajo = false
		if pulsa and pulsa.fuente == "boton" then
			if sel and pulsa.golpes == 0 and os.clock() - pulsa.desde < 0.35 then
				pulsa.remate = os.clock() + REMATE
			else
				soltar()
			end
		end
	end)
end

------------------------------------------------------------------ subir y bajar
local function cambia(ahora: boolean)
	if ahora == dentro then
		return
	end
	soltar()
	dentro = ahora
	llenaDe = nil
	if dentro then
		siguiente = os.clock()
		Camara.entrar()
	else
		modelo = nil
		Camara.salir()
	end
	Piloto.sentar(dentro)
	refrescar()
end

-- Lo llama MechaController con cada estado del servidor.
function MecaMina.estado(nuevo: any)
	estado = nuevo
	cambia(nuevo.mounted == true and (nuevo.modo or player:GetAttribute("MecaModo")) == "mina")
	refrescar()
end

function MecaMina.activo(): boolean
	return dentro
end

function MecaMina.esMina(m: Model): boolean
	return m:GetAttribute("Modo") == "mina"
end

------------------------------------------------------------------ lo que le presta stepRigs
-- Al final de cada meca de mina: brazo, pistón, broca y mochila por encima del andar.
MecaMina.animar = Cuerpo.paso

-- Tiempo que hay que animar en este fotograma, o nil si no le toca: a más de 120 studs, uno de cada tres; fuera de
-- la cámara, nada. El tuyo va siempre.
local pendiente = setmetatable({}, { __mode = "k" })
function MecaMina.turno(m: Model, base: BasePart, dt: number): number?
	local camara = workspace.CurrentCamera
	local lejos = (base.Position - camara.CFrame.Position).Magnitude
	if m == modelo or lejos < 25 then
		return dt
	end
	local suma = math.min((pendiente[m] or 0) + dt, 0.1)
	local v = camara:WorldToViewportPoint(base.Position + Vector3.new(0, 5, 0))
	local borde = camara.ViewportSize * 0.35
	local fuera = v.Z < 0 or v.X < -borde.X or v.Y < -borde.Y or v.X > camara.ViewportSize.X + borde.X or v.Y > camara.ViewportSize.Y + borde.Y
	if fuera or (lejos > 120 and suma < dt * 2.5) then
		pendiente[m] = suma
		return nil
	end
	pendiente[m] = 0
	return suma
end

function MecaMina.pisada(m: Model, pie: number)
	local dueno = m:GetAttribute("OwnerUserId")
	local base = m.PrimaryPart
	if base then
		Eventos.emitir("meca_paso", {
			jugador = Players:GetPlayerByUserId(dueno or 0), mio = dueno == player.UserId, id = m:GetAttribute("Meca"),
			posicion = base.Position + base.CFrame.RightVector * (1.6 * pie), escala = (m:GetAttribute("Scale") or 0.5) * 2, pie = if pie > 0 then "R" else "L",
		})
	end
end

-- Llegada y despedida, tuyas y de los demás: aparece por partes en menos de un segundo, sin quitar el mando.
local ORDEN = { "piernas", "cuerpo", "espalda", "brazos", "taladro", "cabeza" }
local vistos = setmetatable({}, { __mode = "k" })
function MecaMina.llega(m: Model)
	if vistos[m] or not MecaMina.esMina(m) then
		return
	end
	vistos[m] = true
	local dueno = m:GetAttribute("OwnerUserId")
	local info = {
		jugador = Players:GetPlayerByUserId(dueno or 0), mio = dueno == player.UserId, id = m:GetAttribute("Meca"), modo = "mina",
		posicion = m:GetPivot().Position, escala = (m:GetAttribute("Scale") or 0.5) * 2,
	}
	Eventos.emitir("meca_llegada", info)
	local grupos = {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local g = p:GetAttribute("Grupo") or "cuerpo"
			grupos[g] = grupos[g] or {}
			table.insert(grupos[g], p)
			p.LocalTransparencyModifier = 1
		end
	end
	task.spawn(function()
		for _, g in ORDEN do
			for _, p in grupos[g] or {} do
				p.LocalTransparencyModifier = 0
			end
			task.wait(0.07)
		end
		for _, lista in grupos do
			for _, p in lista do
				p.LocalTransparencyModifier = 0
			end
		end
		if m.Parent then
			info.posicion = m:GetPivot().Position
			Eventos.emitir("meca_arranque", info)
		end
	end)
end

function MecaMina.seVa(m: Model)
	if vistos[m] then
		vistos[m] = nil
		local dueno = m:GetAttribute("OwnerUserId")
		Eventos.emitir("meca_guardar", {
			jugador = Players:GetPlayerByUserId(dueno or 0), mio = dueno == player.UserId, id = m:GetAttribute("Meca"), posicion = m:GetPivot().Position,
		})
	end
end

-- Teclas: devuelve true si la pulsación es de este módulo.
function MecaMina.tecla(input: InputObject): boolean
	if input.KeyCode == TECLA or input.KeyCode == BOTON then
		if MecaMina.manda() then
			MecaMina.llamar()
			return true
		end
	end
	return false
end

function MecaMina.start(remoto: RemoteEvent)
	accion = remoto
	Rocas.start()
	construirBotones()
	UserInputService.InputBegan:Connect(function(input, procesado)
		if not procesado then
			pulsar(input)
		end
	end)
	UserInputService.InputChanged:Connect(mueve)
	UserInputService.InputEnded:Connect(levantar)
	Controls.onCancel(function()
		if pulsa then
			soltar()
		end
	end)
	for _, atributo in { "MecaEquipado", "MecaModo", "Viajando", "Cinematic", "DialogoNpc", "OpenWorld" } do
		player:GetAttributeChangedSignal(atributo):Connect(refrescar)
	end
	HudLayout.Changed:Connect(refrescar)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refrescar)
	RunService:BindToRenderStep("MecaMinaAndar", Enum.RenderPriority.Character.Value, caminar)
	RunService:BindToRenderStep("MecaMinaCamara", Enum.RenderPriority.Camera.Value - 5, function(dt)
		local root, humanoid = raiz()
		Camara.paso(dt, root, humanoid)
	end)
	RunService.RenderStepped:Connect(paso)
	local remotos = ReplicatedStorage:FindFirstChild("Remotes")
	local rota = remotos and remotos:FindFirstChild("RockBroken")
	if rota then
		rota.OnClientEvent:Connect(function(donde)
			-- La rotura la pinta, la suena y la cuenta DrillController, también las tuyas con el meca (PicarEventos.autor).
			if dentro and os.clock() - ultimoGolpe < 1.5 and typeof(donde) == "Vector3" and (ultimaDonde - donde).Magnitude < 1 then
				FloatingNumbers.finish()
				Camara.golpe(0.12)
			end
		end)
	end
	local tuyo = remotos and remotos:FindFirstChild("State")
	if tuyo then
		tuyo.OnClientEvent:Connect(function(datos)
			poder, ritmo = tonumber(datos.power) or poder, tonumber(datos.hitsPerSecond) or ritmo
			if type(datos.backpackCount) == "number" and type(datos.backpackCapacity) == "number" then
				MecaMina.mochila(datos.backpackCount, datos.backpackCapacity)
			end
		end)
	end
	refrescar()
end

return MecaMina
