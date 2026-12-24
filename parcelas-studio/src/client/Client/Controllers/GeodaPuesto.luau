-- Vida de los puestos de la Geoda Mecánica (etiqueta GeodaMecanica, los monta GachaMachines): el taladro
-- sube, baja y gira despacio, y la luz de dentro respira. Solo dibujo local, solo cerca de la cámara
-- y siempre igual en los tres: no dice nada de lo que hay dentro. Con movimiento reducido, quietos.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Geo = require(Shared.GeodaModelo)
local Ui = require(script.Parent.Ui)

local GeodaPuesto = {}

local NEAR = 70 -- studs
local PERIOD = 3.2 -- s entre mordisco y mordisco
local LIFT = 0.45 -- studs que sube; por encima está el puente

local stands = {}

local function add(model)
	-- Con el mundo por partes (StreamingEnabled) el taladro puede llegar después: se busca al dibujar.
	stands[model] = {}
end

local function draw(model, stand, clock, dt, still)
	local drill = stand.drill
	if not drill or not drill.Parent then
		drill = model:FindFirstChild("Taladro")
		if not drill then
			return
		end
		stand.drill, stand.rest, stand.turn = drill, stand.rest or drill:GetPivot(), stand.turn or 0
	end
	local u = (clock / PERIOD) % 1
	-- Sube con calma, espera y baja de golpe hasta apoyar la punta.
	local up = if still then 0 elseif u < 0.55 then math.sin(u / 0.55 * math.pi / 2) elseif u < 0.8 then 1 elseif u < 0.88 then 1 - ((u - 0.8) / 0.08) ^ 2 else 0
	stand.turn += if still then 0 else dt * (if u > 0.8 then 16 else 3)
	if still and stand.still then
		return
	end
	stand.still = still
	Geo.spin(drill, stand.rest * CFrame.new(0, LIFT * up, 0), stand.turn)
	local core = model:FindFirstChild("GeodaMecanica") and model.GeodaMecanica:FindFirstChild("Nucleo")
	local glow = core and core:FindFirstChild("Brillo")
	if glow then
		glow.Brightness = if still then 1.1 else 1.1 + 0.35 * math.sin(clock * 1.7)
	end
end

function GeodaPuesto.start()
	for _, model in CollectionService:GetTagged("GeodaMecanica") do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal("GeodaMecanica"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("GeodaMecanica"):Connect(function(model)
		stands[model] = nil
	end)
	local clock = 0
	RunService.PreRender:Connect(function(dt)
		clock += dt
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local still = Ui.reducedMotion()
		for model, stand in stands do
			if (model:GetPivot().Position - camera.CFrame.Position).Magnitude < NEAR then
				draw(model, stand, clock, dt, still)
			end
		end
	end)
end

return GeodaPuesto
