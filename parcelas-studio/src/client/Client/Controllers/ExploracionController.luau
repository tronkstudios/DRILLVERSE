-- La exploración en este cliente. El servidor decide qué se descubre (ExploracionService); aquí solo se pinta:
--   * los gestos del hito y del secreto que tienes más cerca (ExploracionGestos);
--   * lo que hay detrás de cada cascada, que solo existe aquí y mientras estás al lado;
--   * los mojones: su cristal se enciende con lo que ya conoces y de cerca dicen la pista, si su zona está abierta;
--   * los miradores: el catalejo y los rótulos de lo que se ve desde allí;
--   * la luciérnaga que invita, guía y devuelve al camino (ExploracionLuciernaga).
-- Nada de esto sale con la guía de los primeros minutos (GuiaBujia «nueva», GuiaNino) ni durante un viaje.
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Exploracion = require(Shared.Config.Exploracion)
local Fields = require(Shared.Config.Fields)
local Firmas = require(Shared.Firmas)
local Piezas = require(Shared.ExploracionPiezas)
local Gestos = require(script.Parent.ExploracionGestos)
local Luciernaga = require(script.Parent.ExploracionLuciernaga)
local RockFeel = require(script.Parent.RockFeel)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)

local ExploracionController = {}

local V = Vector3.new
local player = Players.LocalPlayer
local GESTO, PONE, QUITA = 75, 70, 90 -- studs: gestos, montar lo de detrás de la cascada y retirarlo
local CARTEL, CATALEJO = 17, 130
local PERDIDO, LEJOS, LLEGA = 20, 45, 18 -- segundos lejos de todo; studs desde el centro de la avenida para perderse y para llegar
local VUELVE = 45 -- segundos que espera para acompañarte de vuelta
local CANTA = 40 -- segundos: quien se queda al lado no oye lo mismo para siempre
local GRADO = { mirador = 2, hito = 3, secreto = 4 }
-- Las voces de los hitos, con los instrumentos de Shared/Firmas: { instrumento, semitono, segundo, volumen }.
-- Si el lote de sonido trae uno con ese nombre, manda el suyo.
local VOCES = {
	piedra_canta = { { "madera", 0, 0, 0.8 }, { "cristal", 12, 0, 0.3 } },
	campana_trueno = { { "campana", -12, 0, 1 }, { "tambor", -5, 0.12, 0.7 } },
	mamut_hielo = { { "hielo", -7, 0, 0.9 }, { "hielo", 0, 0.16, 0.8 } },
	caracola_mar = { { "coro", -12, 0, 0.5 } },
	luz_guia = { { "destello", 7, 0, 0.5 } },
}

local hitos, mojones = {}, {} -- modelo -> { m, bioma }
local puesto, catalejo -- lo que hay montado: { bioma, m }, { bioma, model }
local texto, zona, pos = "", 1, nil :: Vector3?
local cercano -- el hito de los gestos
local plan, vuelve, regreso = nil, nil, nil
local fuera = 0
local velo = {}
local Fx = nil

local function lugar(clave: string): CFrame?
	local ficha = ReplicatedStorage:FindFirstChild("Exploracion")
	return ficha and ficha:GetAttribute(clave)
end
local function plano(a: Vector3, b: Vector3): number
	local d = a - b
	return math.sqrt(d.X * d.X + d.Z * d.Z)
end
local function suena(nombre: string, donde: Vector3, tono: number?, volumen: number?)
	SoundController.play(nombre, donde, tono, volumen)
end
local function fx(nombre: string, donde: Vector3, opciones: any?)
	if Fx then
		Fx.lanza(nombre, donde, opciones)
	end
end
local function tapado(): boolean
	return player:GetAttribute("GuiaBujia") == "nueva" or player:GetAttribute("GuiaNino") == true -- GuiaNino se apaga entre dos pasos
		or player:GetAttribute("Viajando") ~= nil or player:GetAttribute("Cinematic") == true
end

------------------------------------------------------------------ MOJONES Y CARTEL
local cartel, titulo, detalle
local function pintaMojon(model: Model, bioma: number)
	local cristal = model:FindFirstChild("Cristal")
	if cristal and cristal:IsA("BasePart") then
		local suyo = Exploracion.tiene(texto, bioma, "hito")
		cristal.Material = if suyo then Enum.Material.Neon else Enum.Material.SmoothPlastic
		cristal.Color = if suyo then Fields[bioma].accent else Fields[bioma].accent:Lerp(Color3.fromRGB(120, 126, 146), 0.6)
	end
end
local function creaCartel()
	cartel = Ui.make("BillboardGui", nil, {
		Name = "PistaExplora", Size = UDim2.fromOffset(250, 78), StudsOffsetWorldSpace = V(0, 5.2, 0), MaxDistance = 40, LightInfluence = 0,
		AlwaysOnTop = true, ResetOnSpawn = false, Enabled = false,
	})
	local caja = Ui.frame(cartel, { Name = "Caja", Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = Ui.COLORS.panel, BackgroundTransparency = 0.12 })
	titulo = Ui.text(caja, { Name = "Titulo", Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 5), TextColor3 = Color3.fromRGB(255, 214, 110), TextXAlignment = Enum.TextXAlignment.Center })
	detalle = Ui.text(caja, { Name = "Detalle", Size = UDim2.new(1, -16, 0, 38), Position = UDim2.fromOffset(8, 28), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 1 })
	cartel.Parent = player:WaitForChild("PlayerGui")
end
local function ponCartel(model: Model?, bioma: number?)
	if not model then
		if cartel then
			cartel.Enabled = false
		end
		return
	end
	if not cartel then
		creaCartel()
	end
	local sitio = Exploracion.sitio(bioma, "hito")
	if Exploracion.tiene(texto, bioma, "hito") then
		titulo.Text, detalle.Text = sitio.nombre, Fields[bioma].name .. ": " .. Exploracion.cuenta(texto, bioma) .. " de " .. #Exploracion.TIPOS
	else
		titulo.Text, detalle.Text = "¿Te desvías?", sitio.pista
	end
	cartel.Adornee = model:FindFirstChild("Cristal")
	cartel.Enabled = true
end

------------------------------------------------------------------ MIRADORES
-- Rótulos de los hitos que se ven desde arriba: su nombre si ya lo conoces, «¿?» si no.
local rotulos = {}
local function ponRotulos(bioma: number?)
	local list = {}
	if bioma and pos then
		for b = 1, #Fields do
			local cf = lugar("hito_" .. b)
			if cf and math.abs(cf.Position.Y - pos.Y) < 40 and plano(cf.Position, pos) < 380 then
				table.insert(list, { bioma = b, cf = cf, d = plano(cf.Position, pos) })
			end
		end
		table.sort(list, function(a, b)
			return a.d < b.d
		end)
	end
	for i = 1, math.max(#rotulos, math.min(#list, 4)) do
		local r, dato = rotulos[i], if i <= 4 then list[i] else nil
		if dato and not r then
			local punto = Ui.make("Part", workspace, { Name = "RotuloExplora", Size = V(0.2, 0.2, 0.2), Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false })
			local gui = Ui.make("BillboardGui", player:WaitForChild("PlayerGui"), { Name = "RotuloExplora", Size = UDim2.fromOffset(190, 30), AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false, Adornee = punto })
			r = { punto = punto, gui = gui, label = Ui.text(gui, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.2 }) }
			rotulos[i] = r
		end
		if r then
			r.gui.Enabled = dato ~= nil
			if dato then
				local suyo = Exploracion.tiene(texto, dato.bioma, "hito")
				r.punto.Position = dato.cf.Position + V(0, 17, 0)
				r.label.Text = if suyo then Exploracion.sitio(dato.bioma, "hito").nombre else "¿Qué será eso?"
				r.label.TextColor3 = if suyo then Fields[dato.bioma].accent:Lerp(Color3.new(1, 1, 1), 0.5) else Color3.new(1, 1, 1)
			end
		end
	end
end

------------------------------------------------------------------ LO QUE SOLO EXISTE AQUÍ
local function retira(cosa)
	if cosa then
		cosa.model:Destroy()
	end
end
-- Lo de detrás de la cascada y el catalejo se montan al acercarte y se retiran al alejarte.
local function monta(ya, tipo: string, cerca: number, lista)
	local mejor, d = nil, cerca
	for b = 1, #Fields do
		local cf = lugar(tipo .. "_" .. b)
		local lejos = if cf then (cf.Position - (pos :: Vector3)).Magnitude else math.huge
		if lejos < d then
			mejor, d = b, lejos
		end
	end
	if ya and (ya.bioma == mejor or not mejor and (lugar(tipo .. "_" .. ya.bioma).Position - (pos :: Vector3)).Magnitude < cerca + QUITA - PONE) then
		return ya
	end
	retira(ya)
	if not mejor then
		return nil
	end
	local cf = lugar(tipo .. "_" .. mejor)
	if tipo == "mirador" then
		cf *= CFrame.new(2.6, 0, -2.9)
	end
	local model = Piezas.monta(if tipo == "mirador" then "Catalejo" else "Secreto_" .. mejor, lista(mejor), cf)
	model.Parent = workspace
	return { bioma = mejor, model = model, m = Gestos.prepara(model), cf = cf }
end

-- Al arrimarte a la cascada que esconde algo, el agua clarea un poco y se adivina el hueco.
local function cortina()
	for _, part in velo do
		part.LocalTransparencyModifier = 0
	end
	velo = {}
	if puesto then
		for _, lamina in CollectionService:GetTagged("Cascada") do
			if lamina:IsA("BasePart") and plano(lamina.Position, puesto.cf.Position) < 24 then
				for _, part in (lamina.Parent :: Instance):GetChildren() do
					if part:IsA("BasePart") and part.Name == "Lamina" and plano(part.Position, puesto.cf.Position) < 24 then
						table.insert(velo, part)
					end
				end
			end
		end
	end
end
local function clarea()
	for _, part in velo do
		local d = plano(part.Position, pos :: Vector3)
		part.LocalTransparencyModifier = 0.5 * math.clamp((20 - d) / 12, 0, 1)
	end
end

------------------------------------------------------------------ VOLVER AL CAMINO
local calculando = false
local function buscaCamino(desde: Vector3)
	if calculando then
		return
	end
	calculando = true
	task.spawn(function()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character :: Instance }
		local x = if desde.X > 0 then 7 else -7
		local hit = workspace:Raycast(V(x, desde.Y + 24, desde.Z), V(0, -70, 0), params)
		local meta = if hit then hit.Position else V(x, desde.Y - 3, desde.Z)
		local puntos = { desde - V(0, 3, 0), meta }
		local ok, path = pcall(function()
			local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 8 })
			path:ComputeAsync(desde, meta)
			return path
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			puntos = {}
			for _, w in path:GetWaypoints() do
				table.insert(puntos, w.Position)
			end
		end
		regreso = if #puntos >= 2 then puntos else nil
		task.wait(4) -- como mucho, una cuenta cada cuatro segundos
		calculando = false
	end)
end

-- ¿Lleva un rato lejos de la avenida, de las parcelas y de los desvíos?
local function perdido(dt: number, quien: Model): boolean
	local p = pos :: Vector3
	local lejos = math.abs(p.X) > (if regreso then LLEGA else LEJOS) and math.abs(p.X) < 330 and p.Z < -70 and p.Z > -2070 and not quien:GetAttribute("Riding")
	if lejos then
		for b, field in Fields do
			if math.abs(p.X - field.center.X) < 82 and math.abs(p.Z - field.center.Z) < 82 then
				lejos = false
				break
			end
			local cf = lugar("hito_" .. b)
			if cf then
				local _, d = Luciernaga.proyecta(Luciernaga.camino(Exploracion.sitio(b, "hito"), cf), p)
				if d < 26 then
					lejos = false
					break
				end
			end
		end
	end
	fuera = if lejos then fuera + dt else 0
	return fuera > PERDIDO
end

------------------------------------------------------------------ VUELTA LENTA (cuatro por segundo)
local function cambia(nuevo: string)
	local antes = texto
	texto = nuevo
	for model, m in mojones do
		pintaMojon(model, m.bioma)
	end
	if antes == "" then
		return -- acaba de entrar: no es un descubrimiento
	end
	for _, sitio in Exploracion.sitios() do
		if Exploracion.tiene(nuevo, sitio.bioma, sitio.tipo) and not Exploracion.tiene(antes, sitio.bioma, sitio.tipo) then
			local cf = lugar(sitio.clave)
			if cf then
				if not tapado() then
					fx("hallazgo", cf.Position + V(0, 5, 0), { color = Fields[sitio.bioma].accent, grado = GRADO[sitio.tipo], talla = 1.3 })
				end
				if sitio.tipo ~= "mirador" then
					vuelve = { sitio = sitio, camino = Luciernaga.regreso(sitio, cf), hasta = os.clock() + VUELVE }
				end
			end
		end
	end
end

local function revisa(dt: number)
	local quien = player.Character
	local root = quien and quien:FindFirstChild("HumanoidRootPart")
	pos = root and root.Position
	local nuevo = player:GetAttribute("Exploracion")
	if type(nuevo) == "string" and nuevo ~= texto then
		cambia(nuevo)
	end
	zona = player:GetAttribute("ExploracionZona") or 1
	if not pos or tapado() or quien:GetAttribute("OnRails") then
		cercano, plan = nil, nil
		ponCartel(nil)
		ponRotulos(nil)
		return
	end
	-- Hito de los gestos
	local mejor, d = nil, GESTO
	for _, h in hitos do
		local lejos = (h.m.base.Position - pos).Magnitude
		if lejos < d then
			mejor, d = h, lejos
		end
	end
	if cercano and cercano ~= mejor then
		Gestos.reposo(cercano.m)
	end
	if mejor and mejor ~= cercano then
		mejor.m.desde, mejor.m.veces, mejor.m.toca = os.clock(), {}, nil
	end
	cercano = mejor
	-- Secreto y catalejo
	local antes = puesto
	puesto = monta(puesto, "secreto", PONE, Piezas.secreto)
	if puesto ~= antes then
		cortina()
	end
	catalejo = monta(catalejo, "mirador", CATALEJO, Piezas.catalejo)
	local sitio = player:GetAttribute("EnSitio")
	ponRotulos(type(sitio) == "string" and tonumber(sitio:match("^mirador_(%d+)$")) or nil)
	-- Mojón más cercano. El de una zona cerrada calla, salvo que ya conozcas su hito
	local mojon, md = nil, CARTEL
	for model, m in mojones do
		local lejos = (m.pos - pos).Magnitude
		if lejos < md and (m.bioma <= zona or Exploracion.tiene(texto, m.bioma, "hito")) then
			mojon, md = model, lejos
		end
	end
	ponCartel(if player:GetAttribute("OpenPanel") or player:GetAttribute("VentanaCentro") or player:GetAttribute("DialogoNpc") then nil else mojon, mojon and mojones[mojon].bioma)
	-- Luciérnaga
	if vuelve then
		local _, aparte = Luciernaga.proyecta(vuelve.camino, pos)
		if os.clock() > vuelve.hasta or aparte > 40 or plano(pos, vuelve.camino[#vuelve.camino]) < 9 then
			vuelve = nil -- ha llegado, o prefiere ir a su aire
		end
	end
	if perdido(dt, quien) then
		buscaCamino(pos)
	else
		regreso = nil
	end
	local guia = player:GetAttribute("GuiaRuta")
	local ahora = Luciernaga.elige({
		pos = pos, texto = texto, zona = zona, guia = if guia ~= sitio then guia else nil, vuelve = vuelve, perdido = regreso, lugar = lugar,
	}, plan)
	if ahora and (not plan or plan.clave ~= ahora.clave or plan.modo ~= ahora.modo) then
		ahora.nuevo = true
	end
	plan = ahora
end

------------------------------------------------------------------ FOTOGRAMA
local avisado: { [string]: number } = {}
local function contexto(m, cf: CFrame, aqui: string)
	local cerca = ((pos :: Vector3) - cf.Position).Magnitude
	local function cuenta(b: number): number
		return Exploracion.cuenta(texto, b)
	end
	local sigue = nil
	for b = 1, #Fields do
		if cuenta(b) < 3 then
			sigue = b
			break
		end
	end
	return {
		cerca = cerca, ojo = (pos :: Vector3) + V(0, 1.5, 0), cuenta = cuenta, sigue = sigue, quieto = RockFeel.reducedMotion(),
		aqui = player:GetAttribute("EnSitio") == aqui, fx = fx,
		acento = function(b: number): Color3
			return Fields[b].accent
		end,
		suena = function(nombre: string, donde: Vector3, tono: number?, volumen: number?)
			if cerca < 40 and os.clock() - m.desde < CANTA then
				suena(nombre, donde, tono, volumen)
			end
		end,
	}
end

local function fotograma(dt: number)
	if not pos then
		return
	end
	if cercano then
		Gestos.anima(cercano.m, "hito", cercano.bioma, contexto(cercano.m, cercano.m.base, "hito_" .. cercano.bioma))
	end
	if puesto then
		Gestos.anima(puesto.m, "secreto", puesto.bioma, contexto(puesto.m, puesto.cf, "secreto_" .. puesto.bioma))
		clarea()
	end
	if plan then
		local nueva = Luciernaga.mueve(plan, pos, dt, RockFeel.reducedMotion())
		if nueva and os.clock() - (avisado[plan.clave] or -math.huge) > 60 then -- «eh, por aquí», sin repetirse
			avisado[plan.clave] = os.clock()
			local at = Luciernaga.posicion()
			suena("luz_guia", at, 1.2, 0.4)
			fx("llamada", at, { color = Fields[plan.bioma].accent, talla = 0.8 })
		end
	else
		Luciernaga.esconde()
	end
end

------------------------------------------------------------------ ARRANQUE
local function escucha(etiqueta: string, entra: (Model) -> (), lista)
	for _, model in CollectionService:GetTagged(etiqueta) do
		entra(model)
	end
	CollectionService:GetInstanceAddedSignal(etiqueta):Connect(function(model)
		task.defer(entra, model)
	end)
	CollectionService:GetInstanceRemovedSignal(etiqueta):Connect(function(model)
		if cercano and lista[model] == cercano then
			cercano = nil
		end
		lista[model] = nil
	end)
end

local function afina()
	for nombre, notas in VOCES do
		if not SoundController.hasSample(nombre) then
			local layers = {}
			for _, nota in notas do
				local def = Firmas.INSTRUMENTS[nota[1]]
				table.insert(layers, {
					takes = { def[1] }, speed = Firmas.speedOf(def, nota[2]), volume = def[3] * nota[4], cut = def[4], vary = 0, voices = 5,
					delay = if nota[3] > 0 then nota[3] else nil,
				})
			end
			Assets.Sounds[nombre] = { layers = layers, gap = 0.1, priority = 1 }
		end
	end
end

function ExploracionController.start()
	local ok, why = pcall(afina)
	if not ok then
		warn("[Exploracion] sonidos:", why)
	end
	local modulo = script.Parent:FindFirstChild("Fx") -- lote de efectos: si no está, no hay chispas y ya
	if modulo then
		local bien, m = pcall(require, modulo)
		Fx = if bien then m else nil
	end
	escucha(Piezas.HITO, function(model)
		local bioma = model:GetAttribute("Bioma")
		if bioma and model:IsDescendantOf(workspace) then
			hitos[model] = { m = Gestos.prepara(model), bioma = bioma }
		end
	end, hitos)
	escucha(Piezas.MOJON, function(model)
		local bioma = model:GetAttribute("Bioma")
		if bioma and model:IsDescendantOf(workspace) then
			mojones[model] = { bioma = bioma, pos = model:GetPivot().Position }
			pintaMojon(model, bioma)
		end
	end, mojones)
	local lento, rapido = math.huge, 0
	RunService.RenderStepped:Connect(function(dt)
		lento += dt
		rapido += dt
		if lento > 0.25 then
			revisa(math.min(lento, 1))
			lento = 0
		end
		if rapido > 1 / 31 then
			fotograma(math.min(rapido, 0.1))
			rapido = 0
		end
	end)
end

return ExploracionController
