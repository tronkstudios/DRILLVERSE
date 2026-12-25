-- LA PLATAFORMA DEL HANGAR. Enseña a tamaño real el meca que miras en la ventana, el que llevas puesto o el siguiente
-- que puedes conseguir, y monta a la vista el que acabas de comprar, con los dos brazos trabajando. Cada jugador ve el
-- suyo: es un solo modelo, solo de este cliente, y solo existe mientras estás cerca.
-- La obra de verdad la lleva el servidor (MecaObra y MecaObraFin). Aquí solo se ve: si te vas, sigue.
--   Plataforma.start(leer, repasar)  leer() -> HangarEstado.leer; repasar() al llegar y con cada paso de la cuenta atrás
--   Plataforma.cambio()              algo ha cambiado: meca, pintura, obra...
--   Plataforma.elegir(id?)           el que se mira en la ventana; nil = el de siempre
--   Plataforma.listo(id)             el servidor dice que ya está montado
--   Plataforma.cerca() -> boolean
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MecaEventos = require(Shared.Mecha.MecaEventos)
local MecaModelos = require(Shared.Mecha.MecaModelos)
local Estado = require(script.Parent.HangarEstado)
local Modelo = require(script.Parent.HangarModelo)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Theme)

local CERCA, LEJOS = 140, 155 -- studs: aparece al acercarse y se quita algo más lejos, para no repetirlo en el borde
local GIRO = 0.35 -- radianes por segundo
local RESPIRA = { Waist = 0.022, ShoulderL = 0.035, ShoulderR = -0.03 } -- lo que se mueve al respirar
local POSE = 0.6 -- segundos en pasar de recién montado a en guardia

local Plataforma = {}
local leer: any, repasar: any = nil, nil
local centro: Attachment? = nil -- en la cara de arriba de la losa, mirando al frente
local vivo: RBXScriptConnection? = nil -- solo cerca
local quieto = false -- «reducir movimiento»
local elegido: any = nil

local modelo: Model? = nil
local clave, actual = "", nil :: any -- qué se está viendo
local asiento = CFrame.new() -- la Base respecto al centro de la plataforma
local obra: any = nil
local cambioPose: any = nil
local respira: { any } = {}
local angulo, reloj, tic = 0, 0, 0

------------------------------------------------------------------ BRAZOS
-- Vienen anclados. Al empezar la obra se suelta aquí todo menos su Base y se mueven los motores Hombro y Codo.
local brazos: { any } = {}
local reposo = setmetatable({}, { __mode = "k" }) :: any -- C0 de cada motor antes de tocarlo
local fuerza, golpe = 0, 0
local function prepararBrazos()
	brazos = {}
	if quieto then
		return
	end
	for _, brazo in CollectionService:GetTagged("MecaBrazo") do
		local hombro, codo = brazo:FindFirstChild("Hombro", true), brazo:FindFirstChild("Codo", true)
		if hombro and codo and brazo:IsDescendantOf(workspace) then
			for _, p in brazo:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = p.Name == "Base"
				end
			end
			for _, m in { hombro, codo } do
				reposo[m] = reposo[m] or m.C0
			end
			table.insert(brazos, { hombro = hombro, codo = codo, lado = brazo:GetAttribute("Lado") or 1 })
		end
	end
end
local function moverBrazos(dt: number)
	if #brazos == 0 then
		return
	end
	local meta = if obra then 1 else 0
	fuerza += math.clamp(meta - fuerza, -dt * 1.6, dt * 1.6)
	golpe = math.max(golpe - dt * 3, 0)
	for _, b in brazos do
		local t = reloj + b.lado * 0.9 -- cada uno a su aire
		b.hombro.C0 = reposo[b.hombro] * CFrame.Angles((math.sin(t * 1.7) * 0.09 - golpe * 0.1) * fuerza, 0, 0)
		b.codo.C0 = reposo[b.codo] * CFrame.Angles((math.sin(t * 2.6) * 0.12 + golpe * 0.2) * fuerza, 0, 0)
	end
	if fuerza == 0 and meta == 0 then
		brazos = {} -- en su sitio: ya no se tocan
	end
end
local function recogerBrazos()
	for _, b in brazos do
		b.hombro.C0, b.codo.C0 = reposo[b.hombro], reposo[b.codo]
	end
	brazos, fuerza, golpe = {}, 0, 0
end

------------------------------------------------------------------ CHISPA
-- Reserva, hasta que el lote de efectos se ocupe de «montaje_pieza»: una sola bola que se reaprovecha.
local chispa: BasePart? = nil
local function chispazo(donde: Vector3)
	if quieto or player:GetAttribute("ReducedFlashes") then
		return
	end
	local p = chispa
	if not p or not p.Parent then
		p = Instance.new("Part")
		p.Name, p.Shape, p.Material, p.Color = "ChispaHangar", Enum.PartType.Ball, Enum.Material.Neon, Color3.fromRGB(255, 226, 140)
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = workspace
		chispa = p
	end
	p.Position, p.Size, p.Transparency = donde, Vector3.one * 1.5, 0.15
	TweenService:Create(p, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 0.1, Transparency = 1 }):Play()
end

------------------------------------------------------------------ EL MODELO
local function quitar()
	if modelo then
		modelo:Destroy()
	end
	modelo, obra, cambioPose, respira, clave, actual = nil, nil, nil, {}, "", nil
end
local function motores(): { Motor6D }
	local lista = {}
	for _, m in (modelo :: Model):GetDescendants() do
		if m:IsA("Motor6D") then
			table.insert(lista, m)
		end
	end
	return lista
end
local function respirar() -- desde la postura que tenga ahora
	respira = {}
	for _, m in motores() do
		if RESPIRA[m.Name] then
			table.insert(respira, { motor = m, desde = m.C0, cuanto = RESPIRA[m.Name] })
		end
	end
end
local function poner(id: any, pintura: number)
	quitar()
	local nuevo = Modelo.construir(id, pintura)
	local base = nuevo and nuevo.PrimaryPart
	if not nuevo or not base then
		return
	end
	modelo = nuevo
	asiento = base.CFrame -- sale del origen, de pie sobre y = 0
	MecaModelos.postura(nuevo, "guardia", 0, true)
	for _, p in nuevo:GetDescendants() do
		if p:IsA("BasePart") then -- se mira, no se toca
			p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		end
	end
	MecaModelos.soltar(nuevo, true) -- solo la Base queda anclada: con moverla a ella va todo
	base.CFrame = (centro :: Attachment).WorldCFrame * CFrame.Angles(0, angulo, 0) * asiento
	nuevo.Name = "MecaDeMuestra" -- sin la etiqueta «Mecha»: no es uno de verdad
	nuevo.Parent = workspace
	respirar()
end

------------------------------------------------------------------ LA OBRA
local function avanzar(parte: number, avisando: boolean)
	for _, nueva in obra.poner(parte, avisando) do
		if avisando then
			golpe = 1
			MecaEventos.emitir("montaje_pieza", { id = actual, grupo = nueva.grupo, indice = nueva.indice, total = obra.total, posicion = nueva.centro })
			if not MecaEventos.atendido("sonido", "montaje_pieza") then
				SoundController.play("hit_metal", nueva.centro, 1, 0.5)
			end
			if nueva.centro and not MecaEventos.atendido("efectos", "montaje_pieza") then
				chispazo(nueva.centro)
			end
		end
	end
end
local function empezar(s)
	MecaModelos.postura(modelo :: Model, "reposo", 0) -- derecho mientras se monta
	respira, cambioPose = {}, nil
	obra = Modelo.montaje(modelo :: Model)
	avanzar(Estado.hecho(s), false) -- si llegas a media obra, lo ya puesto sale puesto
	prepararBrazos()
end
local function terminar()
	avanzar(1, false)
	obra = nil
	-- Se pone en guardia poco a poco.
	local lista = {}
	for _, m in motores() do
		table.insert(lista, { motor = m, de = m.C0, a = m.C0 })
	end
	MecaModelos.postura(modelo :: Model, "guardia", 0)
	if quieto then
		return
	end
	for _, q in lista do
		q.a, q.motor.C0 = q.motor.C0, q.de
	end
	cambioPose = { t = 0, lista = lista }
end

------------------------------------------------------------------ CADA FOTOGRAMA (solo cerca)
local function cuadro(dt: number)
	local base = modelo and modelo.PrimaryPart
	if not base or not centro then
		return
	end
	reloj += dt
	tic += dt
	if obra and tic >= 0.1 then
		tic = 0
		local s = leer()
		if s.obra == actual then
			avanzar(Estado.hecho(s), true)
			repasar()
		end
	end
	if cambioPose then
		cambioPose.t = math.min(cambioPose.t + dt / POSE, 1)
		local k = cambioPose.t * cambioPose.t * (3 - 2 * cambioPose.t)
		for _, q in cambioPose.lista do
			q.motor.C0 = q.de:Lerp(q.a, k)
		end
		if cambioPose.t == 1 then
			cambioPose = nil
			respirar()
		end
	end
	moverBrazos(dt)
	if quieto then
		return
	end
	if obra then -- de frente, para que los brazos le lleguen
		angulo = (angulo + math.pi) % (2 * math.pi) - math.pi
		angulo -= angulo * math.min(dt * 4, 1)
	else
		angulo += dt * GIRO
	end
	base.CFrame = centro.WorldCFrame * CFrame.Angles(0, angulo, 0) * asiento
	for _, q in respira do
		q.motor.C0 = q.desde * CFrame.Angles(math.sin(reloj * 1.7) * q.cuanto, 0, 0)
	end
end

------------------------------------------------------------------ LO QUE SE ENSEÑA
function Plataforma.cambio()
	if not vivo then
		return
	end
	local s = leer()
	if obra and s.obra ~= actual then
		elegido = actual -- acaba de terminar: se queda a la vista el recién montado
		terminar()
	end
	local id = s.obra or elegido or s.puesto or s.siguiente or s.mios[#s.mios] or 1
	local pintura = Estado.tono(id, s)
	local nueva = tostring(id) .. ":" .. pintura
	if nueva ~= clave then
		poner(id, pintura)
		clave, actual = nueva, id
	end
	if modelo and s.obra == id and not obra then
		empezar(s)
	end
end
function Plataforma.elegir(id: any?)
	elegido = id
	Plataforma.cambio()
end
function Plataforma.listo(id: any)
	Plataforma.cambio()
	local alto = if modelo and actual == id then modelo:GetAttribute("Height") else nil
	MecaEventos.emitir("montaje_listo", { id = id, posicion = centro and centro.WorldPosition, escala = (alto or 11.5) / 11.5 })
	if not MecaEventos.atendido("sonido", "montaje_listo") then
		SoundController.play("level_up")
	end
end
function Plataforma.cerca(): boolean
	return vivo ~= nil
end

------------------------------------------------------------------ LLEGAR E IRSE
local function distancia(punto: Vector3): number
	local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local camara = workspace.CurrentCamera
	local desde = if raiz then raiz.Position elseif camara then camara.CFrame.Position else nil
	return if desde then (desde - punto).Magnitude else math.huge
end
local function revisar()
	quieto = Theme.reducedMotion()
	local losa = CollectionService:GetTagged("MecaPlataforma")[1]
	local sitio = losa and losa:FindFirstChild("Centro")
	local lejos = if sitio then distancia(sitio.WorldPosition) else math.huge
	if vivo and (lejos > LEJOS or sitio ~= centro) then
		vivo:Disconnect()
		vivo, elegido, angulo = nil, nil, 0
		recogerBrazos()
		quitar()
		centro = nil
	elseif not vivo and lejos < CERCA then
		centro = sitio
		vivo = RunService.PreRender:Connect(cuadro)
		Plataforma.cambio()
		repasar()
	end
end
function Plataforma.start(comoLeer: () -> any, alRepasar: () -> ())
	leer, repasar = comoLeer, alRepasar
	task.spawn(function()
		while true do -- lejos del hangar, esto es lo único que corre: una resta por segundo
			revisar()
			task.wait(1)
		end
	end)
end

return Plataforma
