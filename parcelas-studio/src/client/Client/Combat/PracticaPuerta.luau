-- La entrada a la sala desde el mapa. Quien hace el mapa pone una pieza con la etiqueta «PracticaEntrada» (Part, Model
-- o Attachment), con la cara de abajo en el suelo y mirando hacia quien llega, y nada más. Aquí, solo en la pantalla
-- de quien puede probar, se le añade la acción «Entrar» (E, X o cuadrado, tocar o hacer clic) y el cartel; si la pieza
-- es invisible, también el pórtico. Para los demás, en ese sitio no hay nada.
--   Puerta.start(alEntrar, alVerla)   alVerla se llama la primera vez que aparece una
--   Puerta.vista() -> true si en esta partida ya ha aparecido alguna
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Practica = require(Shared.Config.Practica)
local Icons = require(Shared.Icons)
local UiKit = require(script.Parent.Parent.Controllers.UiKit)

local player = Players.LocalPlayer
local Puerta = {}

local V, RGB = Vector3.new, Color3.fromRGB
local OSCURO, LINEA, LUZ, SUELO = RGB(48, 56, 84), RGB(235, 165, 30), RGB(150, 214, 255), RGB(66, 76, 104)
local puestas: { [Instance]: Folder } = {}
local vista = false

local function pieza(parent: Instance, props): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

-- Dónde está el suelo de la pieza y hacia dónde mira, siempre de pie; si se ve; lo que mide de alto y de ancho.
local function mide(o: Instance): (CFrame, boolean, number, number)
	local cf, size, seVe = CFrame.identity, Vector3.zero, false
	if o:IsA("Attachment") then
		cf = o.WorldCFrame
	elseif o:IsA("BasePart") then
		cf, size, seVe = o.CFrame, o.Size, o.Transparency < 1
	elseif o:IsA("Model") then
		cf, size = o:GetBoundingBox()
		for _, d in o:GetDescendants() do
			seVe = seVe or (d:IsA("BasePart") and d.Transparency < 1)
		end
	end
	-- De pie cuenta su cara de abajo, aunque esté algo inclinada (puesta con lookAt hacia un punto más bajo). Tumbada, el punto más bajo.
	local alto = if cf.UpVector.Y > 0.9
		then cf.UpVector.Y * size.Y
		else math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z
	local mira = cf.LookVector
	mira = if math.abs(mira.X) + math.abs(mira.Z) > 0.01 then V(mira.X, 0, mira.Z).Unit else V(0, 0, -1)
	local suelo = cf.Position - V(0, alto / 2, 0)
	return CFrame.lookAt(suelo, suelo + mira), seVe, alto, math.max(size.X, size.Z)
end

local function rotulo(gui: Instance, letra: number)
	local icono = Icons.new(gui, "attack", { Name = "Dibujo", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.02, 0.5), Size = UDim2.fromScale(0.2, 0.8) })
	Instance.new("UIAspectRatioConstraint").Parent = icono
	local label = UiKit.label(gui, {
		Name = "Texto", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.97, 0.5), Size = UDim2.fromScale(0.74, 0.8), Text = "SALA DE PRÁCTICA",
	})
	local limite = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limite then
		limite.MaxTextSize = letra
	end
end

-- Diez piezas: peana, dos columnas con su luz y el dintel con el cartel por las dos caras.
local function portico(carpeta: Folder, base: CFrame)
	local tumba = CFrame.Angles(0, 0, math.pi / 2)
	local function tubo(name: string, at: Vector3, alto: number, ancho: number, color: Color3, props)
		local part = pieza(carpeta, { Name = name, Shape = Enum.PartType.Cylinder, Size = V(alto, ancho, ancho), CFrame = base * CFrame.new(at) * tumba, Color = color })
		for key, value in props or {} do
			(part :: any)[key] = value
		end
	end
	tubo("Peana", V(0, -0.1, 0), 0.5, 11, LINEA)
	tubo("Peana", V(0, -0.05, 0), 0.5, 10.2, SUELO, { Material = Enum.Material.Slate })
	for _, lado in { -1, 1 } do
		tubo("Pie", V(lado * 4.3, 0.6, 0), 0.9, 2, OSCURO)
		tubo("Columna", V(lado * 4.3, 4.6, 0), 8, 1.2, OSCURO, { CanCollide = true })
		tubo("Luz", V(lado * 4.3, 6.1, 0), 0.5, 1.4, LUZ, { Material = Enum.Material.Neon })
	end
	pieza(carpeta, { Name = "Marco", Size = V(11, 3, 0.7), CFrame = base * CFrame.new(0, 8.45, 0), Color = LINEA })
	local dintel = pieza(carpeta, { Name = "Cartel", Size = V(10.4, 2.4, 1), CFrame = base * CFrame.new(0, 8.45, 0), Color = UiKit.COLORS.panel })
	for _, cara in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name, gui.Face, gui.LightInfluence, gui.MaxDistance = "Rotulo", cara, 0, 160
		gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 50
		rotulo(gui, 62)
		gui.Parent = dintel
	end
end

local function pon(o: Instance, alEntrar: () -> ())
	if puestas[o] or not o:IsDescendantOf(workspace) then
		return
	end
	local base, seVe, alto, ancho = mide(o)
	local carpeta = Instance.new("Folder")
	carpeta.Name = "PracticaPuerta"
	puestas[o], vista = carpeta, true
	local centro = pieza(carpeta, { Name = "Accion", Size = Vector3.one, CFrame = base * CFrame.new(0, 3.2, 0), Transparency = 1 })
	if seVe then
		local cartel = Instance.new("BillboardGui")
		cartel.Name, cartel.Size, cartel.StudsOffsetWorldSpace, cartel.MaxDistance = "Cartel", UDim2.fromOffset(230, 44), V(0, math.max(alto - 3.2, 2) + 1.6, 0), 90
		rotulo(cartel, 22)
		cartel.Parent = centro
	else
		portico(carpeta, base)
	end
	local accion = Instance.new("ProximityPrompt")
	accion.Name, accion.ObjectText, accion.ActionText = "PracticaEntrar", "Sala de práctica", "Entrar"
	accion.KeyboardKeyCode, accion.GamepadKeyCode, accion.ClickablePrompt = Enum.KeyCode.E, Enum.KeyCode.ButtonX, true
	accion.HoldDuration, accion.RequiresLineOfSight = 0, false
	accion.MaxActivationDistance = math.max(Practica.ENTRADA.distancia, ancho / 2 + 6)
	accion.Triggered:Connect(function(quien)
		if quien == player then
			alEntrar()
		end
	end)
	accion.Parent = centro
	carpeta.Parent = workspace
end

local function quita(o: Instance)
	local carpeta = puestas[o]
	if carpeta then
		puestas[o] = nil
		carpeta:Destroy()
	end
end

function Puerta.vista(): boolean
	return vista
end

-- El mapa llega a trozos: la pieza puede aparecer tarde, irse y volver.
function Puerta.start(alEntrar: () -> (), alVerla: () -> ())
	local etiqueta = Practica.ENTRADA.etiqueta
	local llega
	function llega(o: Instance)
		if not o:HasTag(etiqueta) then -- se la han quitado mientras llegaban sus piezas
			return
		elseif o:IsA("Model") and not o:FindFirstChildWhichIsA("BasePart", true) then -- sus piezas llegan después
			o.DescendantAdded:Once(function()
				task.delay(0.5, llega, o)
			end)
			return
		end
		local antes = vista
		pon(o, alEntrar)
		if vista and not antes then
			alVerla()
		end
	end
	CollectionService:GetInstanceAddedSignal(etiqueta):Connect(llega)
	CollectionService:GetInstanceRemovedSignal(etiqueta):Connect(quita)
	for _, o in CollectionService:GetTagged(etiqueta) do
		llega(o)
	end
end

return Puerta
