-- Las puertas de las zonas se abren solo para ti (en tu pantalla) cuando tienes la
-- potencia y los encargos que piden. El servidor también lo comprueba al taladrar.
local CollectionService = game:GetService("CollectionService")

local CLOSED_TRANSPARENCY = 0.4

local BarrierController = {}
local zones = 1 -- última zona abierta

local function refresh(barrier)
	local open = zones >= (barrier:GetAttribute("FieldId") or math.huge)
	barrier.CanCollide = not open
	barrier.Transparency = open and 1 or CLOSED_TRANSPARENCY
	for _, child in barrier:GetDescendants() do
		if child:IsA("SurfaceGui") then
			child.Enabled = not open
		elseif child:IsA("BasePart") then
			child.LocalTransparencyModifier = open and 1 or 0 -- la placa con el requisito
		end
	end
end

function BarrierController.setZones(value)
	zones = value
	for _, barrier in CollectionService:GetTagged("FieldBarrier") do
		refresh(barrier)
	end
end

function BarrierController.start()
	CollectionService:GetInstanceAddedSignal("FieldBarrier"):Connect(refresh)
end

return BarrierController
