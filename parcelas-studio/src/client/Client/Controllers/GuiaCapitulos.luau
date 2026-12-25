-- Los capítulos de la guía, en marcha (reglas y textos en Config/GuiaCapitulos): viaje, cuevas, ayudantes, minas
-- privadas y mecas, y los básicos cuando se repiten desde Ayuda. Mira lo que ya ha confirmado el servidor, decide en
-- qué paso va y da a la tarjeta (GuideController.capitulo) la meta, lo que falta y la acción.
-- Lo mueve BujiaGuia cada cuarto de segundo con el State y el QuestState que ella ya escucha: aquí nadie se conecta a
-- State. No da premios ni cambia la partida; el servidor solo guarda qué capítulos se han visto (GuiaService).
-- Uno cada vez, con descanso entre medias, y nunca mientras Bujía habla o se está picando. Si el jugador no le hace
-- caso, se aparta solo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.GuiaCapitulos)
local Tutorial = require(Shared.Config.Tutorial)
local Niveles = require(Shared.Config.Niveles)
local Fields = require(Shared.Config.Fields)
local Drills = require(Shared.Config.Drills)
local Formulas = require(Shared.Formulas)
local Zonas = require(Shared.Zonas)
local BujiaDialogue = require(script.Parent.BujiaDialogue)
local Controls = require(script.Parent.Controles)
local SoundController = require(script.Parent.SoundController)
local Spotlight = require(script.Parent.Spotlight)

local player = Players.LocalPlayer

local Capitulos = {}
Capitulos.PAUSA = 20 -- segundos entre un capítulo y el siguiente (y desde que acaba la guía básica)
Capitulos.PARADO = 240 -- segundos sin avanzar nada: se aparta
Capitulos.APARCA = 600 -- y no se vuelve a ofrecer hasta pasado este rato
Capitulos.ARO = 45 -- segundos que late el botón de un paso
Capitulos.BASICOS = Config.BASICOS
Capitulos.usa = nil -- lo que presta BujiaGuia: decir(clave), senalar(clave, s), soltar(), enviar(accion)

local state, quest = nil, nil
local vistos = {}
local aparcados = {} -- id -> hasta cuándo
local cuenta = { picadas = 0, ventas = 0, bajadas = 0, hondas = 0, robotVentas = 0, picadasMeca = 0, abiertas = {} }
local antes = nil -- la foto de la vuelta anterior, para contar lo que cambia
local bajadaAt = 0
local ahora, base, vista = nil, nil, nil -- capítulo en marcha, foto al empezar y paso ya resuelto
local paso, foco, medida, avance = 0, nil, nil, 0
local dicho = {} -- frases ya dichas en este capítulo
local fin = os.clock() -- cuándo acabó el último
local mirar = 0 -- parado, se mira una vez por segundo
local porMinuto = nil

------------------------------------------------------------------ LO QUE HAY
local VENTANAS = { DrillShop = "Drills", Miners = "Miners", Minas = "Minas" }
local function seVe(object): boolean
	while object and object:IsA("GuiObject") do
		if not object.Visible then
			return false
		end
		object = object.Parent
	end
	return object ~= nil
end
local function ventana(): string?
	local gui = player:FindFirstChild("PlayerGui")
	local hud = gui and gui:FindFirstChild("DrillverseHUD")
	for nombre, clave in VENTANAS do
		local frame = hud and hud:FindFirstChild(nombre)
		if frame and frame.Visible then
			if clave == "Miners" and player:GetAttribute("MinaPrivada") ~= nil and seVe(Spotlight.find("minaEnviar")) then
				return "MinaPrivada" -- la pestaña de la mina, dentro de ROBOTS
			end
			return clave
		end
	end
	local hangar = gui and gui:FindFirstChild("HangarDeMecas")
	local frame = hangar and hangar:FindFirstChild("Mecas")
	if frame and frame.Visible then
		return "Mecas"
	end
	return if player:GetAttribute("VentanaCentro") then "otra" else nil
end

-- Sin la página de la mina en ROBOTS no habría qué tocar y ese capítulo no existe. Se mira su módulo y no su botón: la
-- ventana no lo marca hasta que se abre por primera vez.
local function minaPrivada(): boolean?
	return if script.Parent:FindFirstChild("RobotMina") then player:GetAttribute("MinaPrivada") else nil
end
-- Lo que pone el botón que se ve en lo señalado: el de la mina dice ENVIAR, LOS MEJORES… y el de recoger se acorta.
local function rotulo(clave: string): string?
	local marco = Spotlight.find(clave)
	local boton = if marco and marco:IsA("GuiButton") then marco else nil
	for _, d in if marco and not boton then marco:GetDescendants() else {} do
		if d:IsA("GuiButton") and seVe(d) then
			boton = d
			break
		end
	end
	local texto = boton and boton:FindFirstChildWhichIsA("TextLabel") -- el suyo, no el de su dibujo
	return if texto and texto.Text ~= "" then texto.Text else nil
end

local function raiz()
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

-- Foto de la partida ahora mismo, con los nombres que usan las reglas. nil si aún no ha llegado nada.
function Capitulos.hechos()
	if not state then
		return nil
	end
	local root = raiz()
	local zona = root and Zonas.at(root.Position) or nil
	local mapa = workspace:FindFirstChild("Map")
	local mina = zona and Fields[zona] and mapa and mapa:FindFirstChild(Fields[zona].name)
	local mejoras, guardados = 0, 0
	for _, n in if type(state.upgrades) == "table" then state.upgrades else {} do
		mejoras += tonumber(n) or 0
	end
	for _, robot in if quest and type(quest.robots) == "table" then quest.robots else {} do
		guardados += tonumber(robot.stored) or 0
	end
	local carga = if type(state.cargaRobots) == "table" then state.cargaRobots else {}
	local regiones = Shared.Config:FindFirstChild("Regiones")
	local siguiente = Tutorial.parcela(state, Fields, Drills, Formulas.SHINY_MULTIPLIER, regiones and require(regiones))
	local h = {
		zona = zona, zonas = state.zones or 1,
		monedas = state.coins or 0, con = (state.coins or 0) + Tutorial.valorMochila(state, Formulas.SHINY_MULTIPLIER),
		mochila = state.backpackCount or 0, cabe = state.backpackCapacity or 0,
		drill = state.drill or 1, mejoras = mejoras, taladroPrecio = if type(state.nextDrillPrice) == "number" then state.nextDrillPrice else nil,
		abrir = siguiente and "Abre " .. siguiente.nombre or nil,
		nivel = mina and mina:GetAttribute("Nivel"), quedan = mina and mina:GetAttribute("Quedan"), total = mina and mina:GetAttribute("Total"),
		cueva = mina and mina:GetAttribute("Cueva") ~= nil, capas = Niveles.MAX,
		trabajando = state.minerCount or 0, robots = (state.minerCount or 0) + guardados, robotPrecio = state.robotPrice, porMinuto = porMinuto,
		vendido = tonumber(carga.sold) or 0,
		minaPrivada = minaPrivada(), minaRobots = player:GetAttribute("MinaRobots"), minaBotin = player:GetAttribute("MinaBotin"),
		minaViajes = tonumber(player:GetAttribute("MinaViajes")) or 0,
		mecaNivel = player:GetAttribute("MecaNivel"), mecaPrecio = player:GetAttribute("MecaPrecio"),
		mecaPuesto = (player:GetAttribute("MecaEquipado") or 0) ~= 0, mecaMontado = player:GetAttribute("MecaMontado"), mecaObra = player:GetAttribute("MecaObra"),
		ventana = ventana(),
	}
	if h.ventana == "MinaPrivada" then
		h.minaEnviar, h.minaRecoger = rotulo("minaEnviar"), rotulo("minaRecoger")
	end
	for clave, n in cuenta do
		h[clave] = if type(n) == "table" then table.clone(n) else n
	end
	return h
end

-- Apunta lo que ha pasado desde la vuelta anterior: el servidor manda cuánto hay, no qué se ha hecho.
local function apunta(h)
	local a = antes
	antes = h
	if not a then
		return
	end
	if h.mochila > a.mochila then
		local n = h.mochila - a.mochila
		cuenta.picadas += n
		if os.clock() - bajadaAt > 1.5 then -- la última roca de arriba llega a la vez que la capa nueva
			cuenta.hondas += n
		end
		if h.mecaMontado ~= nil then
			cuenta.picadasMeca += n
		end
	elseif h.mochila < a.mochila and h.monedas > a.monedas then
		cuenta.ventas += 1
	end
	if h.zona and h.zona == a.zona and h.nivel and a.nivel and h.nivel ~= a.nivel then
		cuenta.bajadas += 1
		cuenta.hondas = 0
		bajadaAt = os.clock()
	end
	if h.vendido > a.vendido then
		cuenta.robotVentas += 1
	end
	if h.ventana and h.ventana ~= a.ventana then
		cuenta.abiertas[h.ventana] = (cuenta.abiertas[h.ventana] or 0) + 1
	end
	for clave, n in cuenta do
		h[clave] = if type(n) == "table" then table.clone(n) else n
	end
end

------------------------------------------------------------------ EMPEZAR Y ACABAR
local function suena(nombre)
	if not SoundController.play(nombre) then
		SoundController.play("buy", nil, 1.25)
	end
end

local function marca(clave)
	if clave and not vistos[clave] then
		vistos[clave] = true
		Capitulos.usa.enviar("visto:" .. clave)
	end
end

local function senala(clave)
	if clave ~= foco then
		foco = clave
		if clave then
			Capitulos.usa.senalar(clave, Capitulos.ARO)
		else
			Capitulos.usa.soltar()
		end
	end
end

local function termina(como: string) -- "fin", "saltado" o "parado"
	local capitulo = ahora
	senala(nil)
	ahora, base, vista, paso, medida = nil, nil, nil, 0, nil
	fin = os.clock()
	BujiaDialogue.allowSkip(false)
	player:SetAttribute("GuiaCapitulo", nil)
	if como == "parado" then
		aparcados[capitulo.id] = os.clock() + Capitulos.APARCA
		return
	end
	marca(capitulo.clave)
	if como == "fin" then
		suena("guia_fin")
		Capitulos.usa.decir(capitulo.fin)
	end
end

local function avanza(h)
	local n = Config.paso(ahora, h, base)
	if n > #ahora.pasos then
		termina("fin")
		return
	end
	vista = Config.vista(ahora, n, h, base)
	if n ~= paso then
		if n > paso and paso > 0 then
			suena("guia_paso")
		end
		paso, medida, avance = n, nil, os.clock()
		if vista.linea and not dicho[vista.linea] then
			dicho[vista.linea] = true
			Capitulos.usa.decir(vista.linea)
		end
	end
	if vista.progreso ~= medida or vista.espera then
		medida, avance = vista.progreso, os.clock()
	end
	senala(vista.foco)
	if os.clock() - avance > Capitulos.PARADO then
		termina("parado")
	end
end

local function empieza(capitulo, h)
	antes, base = nil, nil
	apunta(h)
	base = table.clone(h)
	ahora, paso, foco, medida, avance = capitulo, 0, nil, nil, os.clock()
	dicho = {}
	aparcados[capitulo.id] = nil
	BujiaDialogue.allowSkip(true)
	player:SetAttribute("GuiaCapitulo", capitulo.id)
	avanza(h)
end

-- Quita el que esté a medias, sin darlo por visto: empieza otro, o la guía básica. Una guía cada vez.
function Capitulos.aparta()
	if ahora then
		termina("parado")
	end
end

-- Empezar uno a petición del jugador (ventana Ayuda). Devuelve false si ahora no se puede.
function Capitulos.empezar(id: string): boolean
	local capitulo = Config.POR_ID[id]
	local h = Capitulos.hechos()
	if not capitulo or not h or not Config.puedePedir(capitulo, h) then
		return false
	end
	Capitulos.aparta()
	empieza(capitulo, h)
	return true
end

function Capitulos.saltar(): boolean
	if not ahora then
		return false
	end
	termina("saltado")
	return true
end

function Capitulos.activo(): string?
	return ahora and ahora.id
end

function Capitulos.visto(clave: string)
	vistos[clave] = true
end

-- Lo último que ha mandado el servidor (lo escucha BujiaGuia).
function Capitulos.pon(nuevo, mision)
	state, quest = nuevo, mision
end

-- Una vuelta. libre = la guía básica está acabada: puede salir uno solo. Devuelve true si hay uno en marcha.
function Capitulos.tick(libre: boolean): boolean
	if ahora then
		local h = Capitulos.hechos()
		if h then
			apunta(h)
			avanza(h)
		end
		return ahora ~= nil
	end
	local t = os.clock()
	if not libre or t < mirar or t - fin < Capitulos.PAUSA then
		return false
	end
	if BujiaDialogue.talking() or BujiaDialogue.busy() or player:GetAttribute("Taladrando") or not raiz() then
		return false
	end
	mirar = t + 1
	local h = Capitulos.hechos()
	if not h or h.ventana then
		return false
	end
	local no = table.clone(vistos)
	for id, hasta in aparcados do -- al vencer se quita el aplazamiento, no lo que ya se había visto
		if t < hasta then
			no[Config.POR_ID[id].clave or id] = true
		else
			aparcados[id] = nil
		end
	end
	local capitulo, sabidos = Config.siguiente(h, no)
	for _, clave in sabidos do
		marca(clave)
	end
	if capitulo then
		empieza(capitulo, h)
	end
	return ahora ~= nil
end

-- La guía básica acaba de terminar: que respire antes del primer capítulo.
function Capitulos.descansa()
	fin = os.clock()
end

------------------------------------------------------------------ LA TARJETA
local HANGAR_CERCA = 110 -- studs: más lejos, basta el botón MECAS
local function cercano(tag: string, acepta): Instance?
	local root = raiz()
	local mejor, distancia = nil, HANGAR_CERCA
	for _, pieza in if root then CollectionService:GetTagged(tag) else {} do
		if pieza:IsDescendantOf(workspace) and (not acepta or acepta(pieza)) then
			local at = if pieza:IsA("Model") then pieza:GetPivot().Position else pieza.Position
			local d = (at - root.Position).Magnitude
			if d < distancia then
				mejor, distancia = pieza, d
			end
		end
	end
	return mejor
end

-- Gancho de GuideController: clave, título, detalle, progreso, destino, lugar, cuenta, acción y dibujo.
-- El destino puede ser "Roca", "Vender" o "Robot" (el primer ayudante): esos los resuelve la tarjeta con sus reglas.
function Capitulos.tarjeta()
	local v = vista
	if not ahora or not v then
		return nil
	end
	local destino = v.destino
	if v.robot then
		destino = "Robot"
	elseif destino == "hangar" then
		destino = cercano("MecaCatalogo")
	elseif destino == "minaPrivada" then
		destino = cercano("PuntoGuia", function(pieza)
			return pieza:GetAttribute("Punto") == "minaPrivada" and (pieza:GetAttribute("Dueno") == nil or pieza:GetAttribute("Dueno") == player.UserId)
		end)
	end
	return v.clave, v.titulo, Controls.texto(v.detalle or ""), v.progreso, destino, v.lugar, v.cuenta, v.accion, v.icono
end

------------------------------------------------------------------ LA LISTA DE AYUDA
-- curso = paso de la cadena de Bujía (5 = acabada); cadena = está enseñando ahora mismo.
-- Cada fila: id, icono, titulo, como ("hecho", "marcha", "listo", "cerrado"), texto y boton (nil = sin botón).
function Capitulos.lista(curso: number, cadena: boolean)
	local h = Capitulos.hechos()
	local filas = {}
	if not h then
		return filas
	end
	local suyo = Config.LISTA[math.clamp(curso, 1, Config.BASICOS)].id
	for _, capitulo in Config.LISTA do
		if Config.existe(capitulo, h) then
			local como, por = Config.estado(capitulo, h, vistos, curso, if ahora then ahora.id elseif cadena then suyo else nil, cadena)
			local boton = nil
			if como == "marcha" then
				boton = "SALTAR"
			elseif cadena then
				boton = nil -- un maestro cada vez: primero acaba (o salta) lo básico
			elseif como == "listo" then
				boton = if capitulo.basico then "SEGUIR" else "EMPEZAR"
			elseif como == "hecho" and Config.puedePedir(capitulo, h) then
				boton = "OTRA VEZ"
			end
			local texto = por or capitulo.frase
			if como == "marcha" and ahora and vista then
				texto = "Ahora: " .. vista.titulo
			end
			table.insert(filas, { id = capitulo.id, icono = Config.icono(capitulo), titulo = capitulo.titulo, como = como, texto = texto, boton = boton })
		end
	end
	return filas
end

-- Lo que venden tus ayudantes, en monedas por minuto (el mismo dato que enseña su ventana).
task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local function hook(child)
		if child.Name == "RobotState" and child:IsA("RemoteEvent") then
			child.OnClientEvent:Connect(function(packet)
				if type(packet) == "table" and type(packet.total) == "number" then
					porMinuto = packet.total -- con los de la mina privada, que no están en places
				end
			end)
		end
	end
	for _, child in remotes:GetChildren() do
		hook(child)
	end
	remotes.ChildAdded:Connect(hook)
end)

return Capitulos
