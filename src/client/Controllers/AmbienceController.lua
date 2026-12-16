-- Da vida al decorado, solo en tu pantalla: taladros y monedas que giran (etiqueta
-- "Spin"), flechas que flotan ("Bob") y banderas que ondean ("Flag").
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local VIEW_DISTANCE = 260

local AmbienceController = {}
local tracked = { Spin = {}, Bob = {}, Flag = {} } -- [pieza] = posición de partida

local function track(tag)
	local list = tracked[tag]
	local function add(object)
		list[object] = object:GetPivot()
	end
	for _, object in CollectionService:GetTagged(tag) do
		add(object)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(object)
		list[object] = nil
	end)
end

function AmbienceController.start()
	for tag in tracked do
		track(tag)
	end
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local eye = workspace.CurrentCamera.CFrame.Position
		local function near(base)
			return (base.Position - eye).Magnitude < VIEW_DISTANCE
		end
		for model, base in tracked.Spin do
			if near(base) then
				model:PivotTo(base * CFrame.Angles(0, now * model:GetAttribute("Speed") % (math.pi * 2), 0))
			end
		end
		for model, base in tracked.Bob do
			if near(base) then
				model:PivotTo(base + Vector3.new(0, math.sin(now * model:GetAttribute("Speed")) * 0.7, 0))
			end
		end
		for flag, base in tracked.Flag do
			if near(base) then
				local phase = flag:GetAttribute("Phase")
				flag.CFrame = base + Vector3.new(0, 0, math.sin(now * 4 - phase * 0.9) * 0.28 * (phase + 1))
			end
		end
	end)
end

return AmbienceController
