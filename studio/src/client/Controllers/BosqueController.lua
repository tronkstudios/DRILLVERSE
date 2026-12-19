-- Bosque Pedrusco (cliente): candado sobre la boca de cada mina que aún no tienes abierta, y
-- su aviso dice «Ver qué falta» en vez de «Entrar». Solo pinta: el servidor (BosqueService)
-- decide si se entra y dice lo que falta.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))

local BosqueController = {}
local zones = 1 -- última zona abierta (estado del servidor)

local function badge(mouth)
	local gui = mouth:FindFirstChild("Candado")
	if gui then
		return gui
	end
	gui = Instance.new("BillboardGui")
	gui.Name = "Candado"
	gui.Size = UDim2.fromOffset(150, 110)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	gui.MaxDistance = 220
	gui.LightInfluence = 0
	gui.Parent = mouth
	Icons.new(gui, "lock", { Name = "Icono", Size = UDim2.fromOffset(70, 70), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
	local text = Instance.new("TextLabel")
	text.Name = "Texto"
	text.Size = UDim2.new(1, 0, 0, 34)
	text.Position = UDim2.fromOffset(0, 72)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.2
	text.Text = "CERRADA"
	text.Parent = gui
	return gui
end

local function refresh(mouth)
	if not mouth:IsA("BasePart") then
		return
	end
	local id = mouth:GetAttribute("Mina") or math.huge
	local open = zones >= id
	badge(mouth).Enabled = not open
	local prompt = mouth:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = if open then "Entrar" else "Ver qué falta"
		prompt.Enabled = not (open and mouth:GetAttribute("Cueva") == true) -- a las cuevas se entra andando
	end
end

function BosqueController.setZones(value)
	zones = value or 1
	for _, mouth in CollectionService:GetTagged("BocaMina") do
		refresh(mouth)
	end
end

function BosqueController.start()
	CollectionService:GetInstanceAddedSignal("BocaMina"):Connect(refresh)
	for _, mouth in CollectionService:GetTagged("BocaMina") do
		refresh(mouth)
	end
end

return BosqueController
