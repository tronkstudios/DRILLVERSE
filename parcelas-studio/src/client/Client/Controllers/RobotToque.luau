-- Tocar a UNO DE TUS ROBOTS abre su ventana (josemi, 25-12: «dos clics al rostro del bot picando no abren
-- Robots»). Un toque o un clic corto encima de él; ni arrastrar ni mantener pulsado cuentan.
--
-- No le roba el toque a la roca:
--   · si la roca queda delante del robot, manda la roca;
--   · mientras vas picando seguido, un ayudante que se cruza no corta la racha.
-- Y al revés: una pulsación que empieza sobre el robot no pica nada. DrillController lo pregunta con bajo().
--
--   RobotToque.start(function(modelo) ... end)   -- lo arranca RobotShop; se llama al soltar
--   RobotToque.bajo(input.Position) -> modelo?, distancia?   -- tu robot bajo el dedo o el ratón, o nil
--   Etiqueta «ToqueRobot»: caja invisible alrededor de cada robot tuyo, solo en tu cliente, para rayos.
--     Su ObjectValue «Robot» dice de quién es.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Controls = require(script.Parent.Controles)

local player = Players.LocalPlayer
local RobotToque = {}

RobotToque.TAG = "ToqueRobot"
local REACH = 160 -- studs desde la cámara
local TAP, DRAG = 0.4, 18 -- segundos y píxeles de un toque corto
local STREAK = 0.45 -- con toques más seguidos que esto estás picando, no eligiendo
local MARGIN = Vector3.new(1, 0.8, 1) -- el dedo tapa lo que toca
local LEAST = Vector3.new(4.4, 4.6, 4.4) -- hasta el robot más pequeño se acierta a la primera

local zones: { [Model]: any } = {}
local lastDrill = -math.huge

------------------------------------------------------------------ LA CAJA
local function forget(model)
	local zone = zones[model]
	if zone then
		zones[model] = nil
		if zone.part then
			zone.part:Destroy()
		end
	end
end

local function adopt(model)
	if zones[model] or not model:IsA("Model") or model:GetAttribute("OwnerId") ~= player.UserId then
		return
	end
	local root = model.PrimaryPart or model:FindFirstChild("Root")
	if not root then
		return
	end
	local cf, size = model:GetBoundingBox()
	size = Vector3.new(math.max(size.X + MARGIN.X, LEAST.X), math.max(size.Y + MARGIN.Y, LEAST.Y), math.max(size.Z + MARGIN.Z, LEAST.Z))
	local zone = { root = root, offset = root.CFrame:ToObjectSpace(cf), size = size }
	zones[model] = zone
	local part = Instance.new("Part")
	part.Name = "Toque"
	part.Size, part.CFrame = size, cf
	part.Transparency = 1
	part.CanCollide, part.CanTouch, part.CastShadow, part.Massless = false, false, false, true
	part.CanQuery = true
	local owner = Instance.new("ObjectValue")
	owner.Name, owner.Value, owner.Parent = "Robot", model, part
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, part, part
	part:AddTag(RobotToque.TAG)
	part.Parent = workspace
	zone.part = part
end

------------------------------------------------------------------ QUÉ HAY BAJO EL DEDO
-- Distancia a la que un rayo entra en una caja girada (nil si no la toca).
function RobotToque.entra(origin: Vector3, direction: Vector3, box: CFrame, size: Vector3): number?
	local o, d = box:PointToObjectSpace(origin), box:VectorToObjectSpace(direction)
	local near, far = 0, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local from, step, half = (o :: any)[axis], (d :: any)[axis], (size :: any)[axis] / 2
		if math.abs(step) < 1e-6 then
			if math.abs(from) > half then
				return nil
			end
		else
			local a, b = (-half - from) / step, (half - from) / step
			near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
			if near > far then
				return nil
			end
		end
	end
	return near
end

local function mining(): boolean
	return player:GetAttribute("Taladrando") == true or os.clock() - lastDrill < STREAK
end

function RobotToque.bajo(at: Vector3 | Vector2): (Model?, number?)
	local camera = workspace.CurrentCamera
	if not camera or next(zones) == nil or mining() then
		return nil
	end
	local ray = camera:ScreenPointToRay((at :: any).X, (at :: any).Y)
	local direction = ray.Direction.Unit
	local best, gap = nil, REACH
	for model, zone in zones do
		if model:IsDescendantOf(workspace) and zone.root.Parent then
			local distance = RobotToque.entra(ray.Origin, direction, zone.root.CFrame * zone.offset, zone.size)
			if distance and distance < gap then
				best, gap = model, distance
			end
		end
	end
	if not best then
		return nil
	end
	-- Una roca delante del robot es una roca.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = CollectionService:GetTagged("Rock")
	if workspace:Raycast(ray.Origin, direction * gap, params) then
		return nil
	end
	return best, gap
end

------------------------------------------------------------------ EL TOQUE
local started = false
function RobotToque.start(open: (Model) -> ())
	if started then
		return
	end
	started = true
	player:GetAttributeChangedSignal("Taladrando"):Connect(function()
		lastDrill = os.clock()
	end)
	task.spawn(function()
		local folder = workspace:WaitForChild("Miners", 120) -- la crea MinerService al arrancar
		if not folder then
			return
		end
		folder.ChildAdded:Connect(function(model)
			task.defer(adopt, model)
		end)
		folder.ChildRemoved:Connect(forget)
		for _, model in folder:GetChildren() do
			adopt(model)
		end
	end)

	local press: any = nil
	UserInputService.InputBegan:Connect(function(input, processed)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		elseif press or processed or not Controls.foot() then
			press = nil -- un segundo dedo: es otra cosa (mover la cámara, el joystick)
			return
		end
		local model = RobotToque.bajo(input.Position)
		press = if model then { input = input, model = model, at = input.Position, since = os.clock() } else nil
	end)
	UserInputService.InputEnded:Connect(function(input)
		local p = press
		if not p or (input ~= p.input and not (input.UserInputType == p.input.UserInputType and p.input.UserInputType == Enum.UserInputType.MouseButton1)) then
			return
		end
		press = nil
		local moved = Vector2.new(input.Position.X - p.at.X, input.Position.Y - p.at.Y).Magnitude
		if os.clock() - p.since < TAP and moved <= DRAG and p.model:IsDescendantOf(workspace) and Controls.foot() then
			open(p.model)
		end
	end)
end

return RobotToque
