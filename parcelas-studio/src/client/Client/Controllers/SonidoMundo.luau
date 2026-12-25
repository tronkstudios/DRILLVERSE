-- EL MUNDO ALREDEDOR: lo que se oye aunque no toques nada. Solo en tu pantalla y muy por debajo de picar.
--   * Pasos según lo que pisas (Sonidos.PISO). Casi todo el mapa es plástico liso: ahí manda la zona (PISO_ZONA).
--   * Cascadas: las tres más cercanas con la etiqueta «Cascada», desde el punto de la caída más próximo a la cámara.
--     Usa los mismos atributos que FxAgua (Tipo, Ancho, Alto, Suelo), así que si el agua llega más abajo, baja con ella.
--   * Sonidos sueltos: un pájaro, una gota, un trueno, cada vez en un sitio y a una hora (Sonidos.SUELTOS). El fondo
--     continuo de cada zona lo pone MusicController.
-- Sin los archivos propios no hace nada: quedan los pasos de Roblox. Si a un suelo le faltan todas sus tomas, en ese suelo
-- vuelven también los de Roblox. Se calla con el ajuste de efectos.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Sonidos = require(ReplicatedStorage:WaitForChild("Shared").Config.Sonidos)
local MusicController = require(script.Parent.MusicController)
local SoundController = require(script.Parent.SoundController)

local SonidoMundo = {}
local player = Players.LocalPlayer
local random = Random.new()
local ZANCADA = 5.3 -- studs entre dos pasos andando; corriendo se alarga, para que no sea una ametralladora
local VIAJE = 90 -- studs por segundo: más es un viaje o un empujón, no andar
local CASCADAS = { 1, 0.7, 0.5 } -- cuánto suena la primera, la segunda y la tercera más cercana
local APARTE = { 3, 7 } -- s entre dos sonidos sueltos, sean los que sean
local PICANDO = 0.6 -- con tanta actividad (SoundController.actividad) los sueltos esperan: no se oirían

------------------------------------------------------------------ PASOS
local antes: Vector3? = nil
local camino = 0
local corre: any, suVolumen = nil, 0 -- los pasos de Roblox (un «plástico» en bucle) y su volumen de fábrica

local function montado(character: Instance): boolean
	return character:GetAttribute("Riding") == true or character:GetAttribute("OnRails") == true
		or player:GetAttribute("MecaMontado") ~= nil or player:GetAttribute("ConMecha") ~= nil or player:GetAttribute("Viajando") ~= nil
end

local function piso(material: Enum.Material): string
	local tipo = Sonidos.PISO[material.Name]
	if tipo then
		return tipo
	end
	local zona, capa = MusicController.lugar()
	if capa >= 2 and zona ~= "ice" and zona ~= "scrap" and zona ~= "mine" then
		zona = "cueva" -- dentro de la montaña se pisa roca
	end
	return Sonidos.PISO_ZONA[zona] or "piedra"
end

-- Con qué sonido se pisa aquí; nil si no hay ninguno que haya cargado. Suenan los nuestros o los de Roblox: ni los dos ni
-- ninguno.
local function pisada(humanoid: Humanoid): string?
	local nombre = "paso_" .. piso(humanoid.FloorMaterial)
	local nuestros = SoundController.propio(nombre) ~= nil
	if corre then
		corre.Volume = if nuestros then 0 else suVolumen
	end
	return if nuestros then nombre else nil
end

local function pasos(dt: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		antes = nil
		return
	end
	local p = root.Position
	local d = if antes then Vector3.new(p.X - antes.X, 0, p.Z - antes.Z).Magnitude else 0
	antes = p
	local velocidad = d / math.max(dt, 1e-3)
	if humanoid.FloorMaterial == Enum.Material.Air or velocidad > VIAJE or velocidad < 3 or montado(character) then
		camino = ZANCADA * 0.6 -- al echar a andar, el primer paso llega pronto
		return
	end
	local nombre = pisada(humanoid)
	if not nombre then
		return
	end
	camino += d
	local zancada = ZANCADA * (1 + math.clamp((velocidad - 18) / 40, 0, 0.6))
	if camino >= zancada then
		camino %= zancada
		SoundController.play(nombre, p - Vector3.new(0, 2.8, 0), 1, math.clamp(velocidad / 16, 0.6, 1), 1)
	end
end

local function buscaRoblox(character: Instance)
	corre = nil
	local root = character:WaitForChild("HumanoidRootPart", 20)
	local suyos: any = root and root:WaitForChild("Running", 20)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if suyos and humanoid and (suyos:IsA("Sound") or suyos:IsA("AudioPlayer")) and character == player.Character then
		corre, suVolumen = suyos, suyos.Volume
		pisada(humanoid)
	end
end

------------------------------------------------------------------ CASCADAS
local sonando: { [Instance]: { clave: string, nombre: string } } = {}
local cuantas = 0

local function cascadas()
	local camera = workspace.CurrentCamera
	local cerca = {}
	for _, p in if camera then CollectionService:GetTagged("Cascada") else {} do
		if not p:IsA("BasePart") or not p:IsDescendantOf(workspace) then
			continue
		end
		local nombre = "cascada_" .. tostring(p:GetAttribute("Tipo") or "agua")
		local dato = Sonidos.BUCLES[nombre]
		if dato then
			local aqui = camera.CFrame.Position
			local suelo = tonumber(p:GetAttribute("Suelo")) or p.Position.Y - p.Size.Y / 2
			local alto = tonumber(p:GetAttribute("Alto")) or p.Size.Y
			local en = Vector3.new(p.Position.X, math.clamp(aqui.Y, suelo, suelo + alto), p.Position.Z)
			-- Si toda la caída está bastante más arriba o más abajo que tú, hay roca en medio.
			local roca = 1 - math.clamp((math.abs(en.Y - aqui.Y) - 6) / 16, 0, 1)
			local lejos = (en - aqui).Magnitude
			if roca > 0 and lejos < dato[2] then
				table.insert(cerca, { p = p, nombre = nombre, en = en, lejos = lejos, roca = roca, alto = alto, ancho = tonumber(p:GetAttribute("Ancho")) or p.Size.X })
			end
		end
	end
	table.sort(cerca, function(a, b)
		return a.lejos < b.lejos
	end)
	local ahora = {}
	for i, parte in CASCADAS do
		local c = cerca[i]
		if c then
			local suya = sonando[c.p]
			if not suya or suya.nombre ~= c.nombre then
				cuantas += 1
				suya = { clave = "cascada " .. cuantas, nombre = c.nombre }
			end
			ahora[c.p] = suya
			local cuerpo = math.clamp(0.6 + c.ancho / 50 + c.alto / 200, 0.6, 1.2) -- una grande suena más y más grave
			SoundController.bucle(suya.clave, c.nombre, true, { en = c.en, volumen = parte * c.roca * cuerpo, tono = 1.1 - 0.25 * math.clamp(c.alto / 80, 0, 1) })
		end
	end
	for p, suya in sonando do
		if ahora[p] ~= suya then
			SoundController.bucle(suya.clave, suya.nombre, false)
		end
	end
	sonando = ahora
end

------------------------------------------------------------------ SONIDOS SUELTOS
local turno: { [any]: number } = {} -- cuándo le toca a cada uno
local sitio = "" -- zona y si estás bajo tierra: al cambiar se reparten los turnos de nuevo
local libre = 0 -- hasta cuándo no puede sonar otro

local function sueltos()
	local zona, capa = MusicController.lugar()
	local dentro = capa >= 2
	local lista = Sonidos.SUELTOS[zona] or {}
	if dentro then
		lista = table.clone(Sonidos.SUELTOS.cueva)
		for _, s in Sonidos.SUELTOS[zona] or {} do
			if Sonidos.BAJO_TIERRA[s[1]] then
				table.insert(lista, s)
			end
		end
	end
	local now = os.clock()
	local aqui = zona .. (if dentro then " cueva" else "")
	if aqui ~= sitio then
		sitio = aqui
		table.clear(turno)
	end
	local camera = workspace.CurrentCamera
	for _, s in lista do
		if not turno[s] then
			turno[s] = now + random:NextNumber(s[2] * 0.4, s[3]) -- el primero, algo antes
		elseif now >= turno[s] and now >= libre and camera and MusicController.scene() == nil then
			turno[s] = now + random:NextNumber(s[2], s[3])
			if #Sonidos.tomas(s[1]) == 0 or SoundController.actividad() >= PICANDO then
				continue
			end
			local donde: Vector3? = nil
			if s[4] then
				local giro, lejos = random:NextNumber(0, 2 * math.pi), random:NextNumber(18, 40)
				donde = camera.CFrame.Position + Vector3.new(math.cos(giro) * lejos, random:NextNumber(s[4], s[5]), math.sin(giro) * lejos)
			end
			if SoundController.play(s[1], donde, 1, random:NextNumber(0.6, 1), 1) then
				libre = now + random:NextNumber(APARTE[1], APARTE[2])
			end
		end
	end
end

------------------------------------------------------------------ ARRANQUE
function SonidoMundo.start()
	if #Sonidos.tomas("paso_piedra") == 0 or not SoundController.actividad then
		return -- sin los archivos propios
	end
	if player.Character then
		task.spawn(buscaRoblox, player.Character)
	end
	player.CharacterAdded:Connect(buscaRoblox)
	RunService.Heartbeat:Connect(pasos)
	task.spawn(function()
		while true do
			cascadas()
			sueltos()
			task.wait(0.25)
		end
	end)
end

return SonidoMundo
