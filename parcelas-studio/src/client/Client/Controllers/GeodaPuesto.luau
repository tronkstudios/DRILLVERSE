-- Los puestos de la Geoda Mecánica (etiqueta GeodaMecanica, los monta GachaMachines), en la pantalla de cada uno:
--   · Vida: la broca de dentro gira, las vetas laten y la luz respira. Se despierta al acercarse y es igual en los
--     tres puestos y para cualquier premio: no dice nada de lo que hay dentro. Con movimiento reducido, quieto.
--   · Precio: el letrero enseña lo que le cuesta a ESTE jugador (atributos GeodaPrecio y GeodaVales, del servidor).
--   · Toque: un clic o un toque corto sobre el puesto abre la ventana, igual que la tecla y el mando. No le roba
--     el toque a lo que haya delante, ni cuenta arrastrar la cámara.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Geo = require(Shared.GeodaModelo)
local NumberFormat = require(Shared.NumberFormat)
local Controls = require(script.Parent.Controles)
local RobotToque = require(script.Parent.RobotToque)
local RockFeel = require(script.Parent.RockFeel)

local player = Players.LocalPlayer
local GeodaPuesto = {}

local NEAR = 70 -- studs de la cámara: más lejos no se mueve nada
local WAKE, ASLEEP = 12, 34 -- a esta distancia está despierta del todo / dormida
local BEAT = 0.1 -- s entre pinceladas de las vetas: a ojo, continuo; para el móvil, seis veces menos trabajo
local TAP, DRAG = 0.4, 18 -- segundos y píxeles de un toque corto, como en RobotToque
local REACH, CLOSE = 160, 16 -- studs del rayo desde la cámara y del personaje al puesto
local BOX, BOX_AT = Vector3.new(6.8, 10.2, 6.4), CFrame.new(0, 2.1, 0) -- el puesto entero, medido desde Body

local stands: { [Model]: any } = {}

local function add(model)
	stands[model] = { turn = 0, beat = 0, near = 0 }
end

------------------------------------------------------------------ EL PRECIO
-- «420 monedas», y si tiene vales, también «1 vale». Sin dato aún, no se inventa ninguno.
function GeodaPuesto.precio(): string?
	local price, tickets = player:GetAttribute("GeodaPrecio"), player:GetAttribute("GeodaVales")
	if type(price) ~= "number" then
		return nil
	end
	local text = NumberFormat(price) .. " monedas"
	if type(tickets) == "number" and tickets > 0 then
		text ..= "  ·  " .. NumberFormat(tickets) .. (if tickets == 1 then " vale" else " vales")
	end
	return text
end

local function paintPrice(model, stand)
	local label = stand.label
	if not label or not label.Parent then
		label = model:FindFirstChild("Precio", true)
		stand.label = label
	end
	local text = GeodaPuesto.precio()
	if label and text and label.Text ~= text then
		label.Text = text
	end
end

------------------------------------------------------------------ LA VIDA
local function draw(model, stand, clock, dt, still, far)
	local rock = stand.rock
	if not rock or not rock.Parent then
		rock = model:FindFirstChild("Geoda")
		if not rock then
			return -- puesto de antes, o aún llegando
		end
		stand.rock = rock
	end
	if still then
		if not stand.still then
			stand.still = true
			Geo.girarDentro(rock, 0)
			Geo.latir(rock, 0.6)
			Geo.brillo(rock, 1)
		end
		return
	end
	stand.still = false
	local wake = math.clamp((ASLEEP - far) / (ASLEEP - WAKE), 0, 1)
	stand.near += (wake - stand.near) * math.min(1, dt * 3)
	stand.turn = (stand.turn + dt * (1.1 + 3.6 * stand.near)) % (math.pi * 2)
	Geo.girarDentro(rock, stand.turn)
	if clock >= stand.beat then
		stand.beat = clock + BEAT
		local breath = 0.5 + 0.5 * math.sin(clock * 1.7)
		Geo.latir(rock, 0.2 + 0.2 * stand.near + (0.2 + 0.4 * stand.near) * breath)
		Geo.brillo(rock, 0.75 + 0.35 * stand.near + 0.3 * breath)
	end
end

------------------------------------------------------------------ EL TOQUE
-- El puesto que hay bajo el dedo, si nada lo tapa y el personaje está cerca.
function GeodaPuesto.bajo(at: Vector3 | Vector2): Model?
	local camera, character = workspace.CurrentCamera, player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not camera or not root then
		return nil
	end
	local ray = camera:ScreenPointToRay((at :: any).X, (at :: any).Y) -- esta posición ya descuenta la barra de arriba
	local direction = ray.Direction.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true -- ni efectos ni zonas invisibles tapan el puesto
	local hit = workspace:Raycast(ray.Origin, direction * REACH, params)
	local best, gap = nil, if hit then hit.Distance + 0.05 else REACH
	for model in stands do
		local body = model:FindFirstChild("Body") :: BasePart?
		if body and model:IsDescendantOf(workspace) and (body.Position - root.Position).Magnitude < CLOSE then
			if hit and hit.Instance:IsDescendantOf(model) then
				return model
			end
			-- Solo Body nota los rayos: la caja entera (piedra, letrero y pedestal) se mira aquí.
			local distance = RobotToque.entra(ray.Origin, direction, body.CFrame * BOX_AT, BOX)
			if distance and distance < gap then
				best, gap = model, distance
			end
		end
	end
	return best
end

local function touch()
	local press: any = nil
	UserInputService.InputBegan:Connect(function(input, processed)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		elseif press or processed or not Controls.foot() then
			press = nil -- un segundo dedo: es otra cosa (la cámara, el joystick)
			return
		end
		local model = GeodaPuesto.bajo(input.Position)
		press = if model then { input = input, model = model, at = input.Position, since = os.clock() } else nil
	end)
	UserInputService.InputEnded:Connect(function(input)
		local p = press
		if not p or not Controls.same(p.input, input) then
			return
		end
		press = nil
		local moved = Vector2.new(input.Position.X - p.at.X, input.Position.Y - p.at.Y).Magnitude
		if os.clock() - p.since < TAP and moved <= DRAG and p.model:IsDescendantOf(workspace) and Controls.foot() then
			require(script.Parent.GachaController).open(p.model:GetAttribute("CapsuleId"))
		end
	end)
end

------------------------------------------------------------------ ARRANQUE
function GeodaPuesto.start()
	for _, model in CollectionService:GetTagged("GeodaMecanica") do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal("GeodaMecanica"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("GeodaMecanica"):Connect(function(model)
		stands[model] = nil
	end)
	touch()
	local clock = 0
	RunService.PreRender:Connect(function(dt)
		clock += dt
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local still = RockFeel.reducedMotion()
		for model, stand in stands do
			local far = (model:GetPivot().Position - camera.CFrame.Position).Magnitude
			if far < NEAR then
				draw(model, stand, clock, dt, still, far)
				paintPrice(model, stand)
			end
		end
	end)
end

return GeodaPuesto
