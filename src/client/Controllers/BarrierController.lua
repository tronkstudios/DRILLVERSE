-- Las puertas de los campos se abren solo para ti (en tu pantalla) cuando
-- tienes potencia suficiente. El servidor también lo comprueba al taladrar.
local CollectionService = game:GetService("CollectionService")

local BarrierController = {}
local power = 0

local function refresh(barrier)
	local open = power >= (barrier:GetAttribute("RequiredPower") or math.huge)
	barrier.CanCollide = not open
	barrier.Transparency = open and 1 or 0
end

function BarrierController.setPower(value)
	power = value
	for _, barrier in CollectionService:GetTagged("FieldBarrier") do
		refresh(barrier)
	end
end

function BarrierController.start()
	CollectionService:GetInstanceAddedSignal("FieldBarrier"):Connect(refresh)
end

return BarrierController
