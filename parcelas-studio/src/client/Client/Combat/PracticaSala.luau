-- La sala del combate de práctica: un disco a gran altura que solo existe en este cliente. Al entrar guarda cómo
-- estaba todo (sitio, andar, pantallas) y al salir lo deja igual, también si te vas de viaje o algo falla.
--   Sala.entra(personaje) -> sala | nil, motivo
--   sala.centro (el suelo), sala.frente (hacia el rival), sala.origen, sala.carpeta, sala.root, sala.humanoid
--   sala:sigue() -> true mientras estés dentro (si te caes, te devuelve al centro)
--   sala:sale(volver) -> true si te ha devuelto   volver = false: te has ido por otro lado y no hay que moverte. Con true
--   tampoco te mueve si un viaje ya te ha puesto en otro sitio.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Practica = require(ReplicatedStorage:WaitForChild("Shared").Config.Practica)

local player = Players.LocalPlayer
local Sala = {}
Sala.__index = Sala

local V, RGB = Vector3.new, Color3.fromRGB
local LADOS = 12
local LLEVADO = V(8, 40, 8) -- studs de un fotograma a otro: más que esto no es caerse, es que algo te ha llevado a otro sitio
local ABAJO = 14 -- studs bajo la raíz en los que se busca suelo
local sujecion: RBXScriptConnection? = nil -- al volver, lo que te sujeta hasta que haya suelo
-- Las pantallas que siguen: mandos táctiles, efectos del combate y las de la práctica.
local SIGUEN = { TouchGui = true, CombatFxGui = true, CombatHerido = true, PracticaCombate = true, PracticaHabilidades = true }

local function pieza(parent: Instance, props): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanTouch, part.CanQuery, part.CastShadow, part.CanCollide = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

-- 52 piezas ancladas y sin sombras. Suelo oscuro y liso: las marcas rojas y naranjas mandan.
local function construye(centro: Vector3): Folder
	local S = Practica.SALA
	local carpeta = Instance.new("Folder")
	carpeta.Name = "PracticaCombate"
	local suelo, linea = RGB(66, 76, 104), RGB(122, 142, 188)
	local function disco(radio: number, alto: number, arriba: number, color: Color3, props)
		local at = CFrame.new(centro + V(0, arriba - alto / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		local part = pieza(carpeta, { Name = "Disco", Shape = Enum.PartType.Cylinder, Size = V(alto, radio * 2, radio * 2), CFrame = at, Color = color })
		for key, value in props or {} do
			(part :: any)[key] = value
		end
	end
	disco(S.radio, 2, 0, suelo, { Name = "Suelo", CanCollide = true, CanQuery = true, Material = Enum.Material.Slate })
	disco(14.4, 0.06, 0.06, linea)
	disco(14, 0.06, 0.12, suelo, { Material = Enum.Material.Slate })
	local ancho = 2 * (S.limite + 1.5) * math.tan(math.pi / LADOS)
	for i = 1, LADOS do
		local giro = CFrame.new(centro) * CFrame.Angles(0, i / LADOS * math.pi * 2, 0)
		pieza(carpeta, { Name = "Muro", Size = V(ancho + 1, 44, 1), CFrame = giro * CFrame.new(0, 22, -(S.limite + 1.5)), Transparency = 1, CanCollide = true })
		local poste = giro * CFrame.Angles(0, math.pi / LADOS, 0) * CFrame.new(0, 0, -(S.limite + 2.6))
		pieza(carpeta, { Name = "Poste", Size = V(1.3, 3.6, 1.3), CFrame = poste * CFrame.new(0, 1.8, 0), Color = RGB(48, 56, 84) })
		pieza(carpeta, { Name = "Luz", Size = V(0.9, 0.7, 0.9), CFrame = poste * CFrame.new(0, 3.95, 0), Color = RGB(150, 214, 255), Material = Enum.Material.Neon })
		pieza(carpeta, {
			Name = "Baranda", Size = V(2 * (S.limite + 2.6) * math.sin(math.pi / LADOS) - 1.3, 0.5, 0.5),
			CFrame = giro * CFrame.new(0, 2.7, -(S.limite + 2.6) * math.cos(math.pi / LADOS)), Color = linea,
		})
	end
	local foco = pieza(carpeta, { Name = "Foco", Size = V(1, 1, 1), CFrame = CFrame.new(centro + V(0, 18, 0)), Transparency = 1 })
	local luz = Instance.new("PointLight")
	luz.Range, luz.Brightness, luz.Shadows, luz.Color = 60, 1.1, false, RGB(236, 240, 255)
	luz.Parent = foco
	return carpeta
end

-- El personaje se lleva por su raíz, sea cual sea su pivote.
local function coloca(character: Model, root: BasePart, destino: CFrame)
	character:PivotTo(destino * root.CFrame:ToObjectSpace(character:GetPivot()))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end
Sala.coloca = coloca

-- Sin nada del mapa en medio: si a esa altura hay algo, más arriba.
local function hueco(sitio: Vector3): Vector3
	local S = Practica.SALA
	local params = OverlapParams.new()
	params.MaxParts = 1
	for i = 0, 3 do
		local centro = sitio + V(0, S.altura + i * 120, 0)
		if #workspace:GetPartBoundsInBox(CFrame.new(centro + V(0, 14, 0)), V(S.radio * 2, 36, S.radio * 2), params) == 0 then
			return centro
		end
	end
	return sitio + V(0, S.altura, 0)
end

local function pantallas(self)
	local function mira(gui: Instance)
		if not gui:IsA("ScreenGui") or SIGUEN[gui.Name] then
			return
		end
		local function apaga()
			if gui.Enabled then
				self.apagadas[gui] = true
				gui.Enabled = false
			end
		end
		table.insert(self.cables, gui:GetPropertyChangedSignal("Enabled"):Connect(apaga))
		apaga()
	end
	local todas = player:WaitForChild("PlayerGui")
	table.insert(self.cables, todas.ChildAdded:Connect(mira))
	for _, gui in todas:GetChildren() do
		mira(gui)
	end
end

-- A cuántos studs de `at` hay suelo. Suelo es lo que choca: ni zonas invisibles, ni hierba, ni agua.
local function suelo(character: Model, at: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local toca = workspace:Raycast(at, V(0, -ABAJO, 0), params)
	return toca and toca.Distance
end

function Sala.entra(character: Model?): (any, string?)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or not root or not root:IsA("BasePart") or humanoid.Health <= 0 then
		return nil, "Espera a que salga tu personaje"
	elseif player:GetAttribute("Viajando") then
		return nil, "Espera a llegar"
	elseif humanoid.Sit or root.Anchored or character:GetAttribute("OnRails") or character:GetAttribute("Riding") or player:GetAttribute("MecaMontado") then
		return nil, "Baja antes de lo que estés montando"
	elseif sujecion or humanoid.FloorMaterial == Enum.Material.Air then
		return nil, "Primero, los pies en el suelo"
	end
	local self = setmetatable({
		personaje = character, root = root, humanoid = humanoid, origen = root.CFrame, cables = {}, apagadas = {},
		antes = { andar = humanoid.WalkSpeed, girar = humanoid.AutoRotate, giro = player:GetAttribute("Spin") }, abierta = true,
	}, Sala)
	self.pisas = suelo(character, root.Position) or ABAJO
	self.centro = hueco(root.Position)
	self.carpeta = construye(self.centro)
	self.carpeta.Parent = workspace
	self.alto = humanoid.HipHeight + root.Size.Y / 2
	player:SetAttribute("Cinematic", true) -- el resto del juego se aparta solo (como en las escenas)
	player:SetAttribute("EnPractica", true)
	pantallas(self)
	-- La sala se orienta como tu cámara: el rival te espera justo delante y no hay que girarla al entrar.
	local mira = workspace.CurrentCamera.CFrame.LookVector
	self.frente = if math.abs(mira.X) + math.abs(mira.Z) > 0.05 then V(mira.X, 0, mira.Z).Unit else V(0, 0, -1)
	self:pon(self.frente * (-Practica.SALA.rival / 2), self.frente)
	return self, nil
end

-- Sitio (respecto al centro) y hacia dónde miras.
function Sala:pon(sitio: Vector3, mira: Vector3)
	local at = self.centro + V(sitio.X, self.alto + 0.1, sitio.Z)
	coloca(self.personaje, self.root, CFrame.lookAt(at, at + mira))
end

-- Tu personaje sigue vivo y en la sala: ni ha reaparecido ni un viaje lo ha llevado ya a otro sitio.
function Sala:contigo(): boolean
	local root = self.root
	if not root.Parent or self.personaje ~= player.Character or self.humanoid.Health <= 0 then
		return false
	end
	local lejos = root.Position - self.centro
	return V(lejos.X, 0, lejos.Z).Magnitude <= Practica.SALA.radio + 60 and math.abs(lejos.Y) <= 150
end

function Sala:sigue(): boolean
	local root = self.root
	if not self.abierta or not self:contigo() then
		return false
	elseif root.Position.Y < self.centro.Y - 6 then
		self:pon(Vector3.zero, root.CFrame.LookVector)
	end
	return true
end

-- De vuelta a donde estabas. Con el mapa cargando a trozos, te sujeta hasta que haya suelo (4 s como mucho) y hasta
-- entonces no se puede volver a entrar. Si te vas a otro sitio (un viaje, un rescate), te suelta en el acto.
local function vuelve(self)
	local character, root, humanoid, destino = self.personaje, self.root, self.humanoid, self.origen
	local cargado = false
	-- El suelo que pisabas, no otro que haya más abajo; salvo que ya esté todo cargado y sea lo que hay.
	local function listo(): boolean
		local d = suelo(character, destino.Position)
		return d ~= nil and (cargado or d <= self.pisas + 1)
	end
	coloca(character, root, destino)
	if listo() then
		return
	end
	local limite = os.clock() + 4
	local cable: RBXScriptConnection
	cable = RunService.Heartbeat:Connect(function()
		local d = root.Position - destino.Position
		local fin = os.clock() > limite or not root.Parent or player.Character ~= character or humanoid.Health <= 0
			or player:GetAttribute("Viajando") ~= nil or math.abs(d.Y) > LLEVADO.Y or V(d.X, 0, d.Z).Magnitude > LLEVADO.X
		if not fin then
			coloca(character, root, destino)
			fin = listo()
		end
		if fin then
			cable:Disconnect()
			if sujecion == cable then
				sujecion = nil
			end
		end
	end)
	sujecion = cable
	task.spawn(function()
		cargado = pcall(function()
			player:RequestStreamAroundAsync(destino.Position, 3)
		end)
	end)
end

function Sala:sale(volver: boolean): boolean
	if not self.abierta then
		return false
	end
	self.abierta = false
	for _, cable in self.cables do
		cable:Disconnect()
	end
	for gui in self.apagadas do
		if gui.Parent then
			gui.Enabled = true
		end
	end
	player:SetAttribute("Cinematic", nil)
	player:SetAttribute("EnPractica", nil)
	player:SetAttribute("Spin", self.antes.giro)
	if self.humanoid.Parent then
		self.humanoid.WalkSpeed = self.antes.andar
		self.humanoid.AutoRotate = self.antes.girar
	end
	local vuelto = volver and self:contigo()
	if vuelto then
		vuelve(self)
	end
	self.carpeta:Destroy()
	return vuelto
end

return Sala
