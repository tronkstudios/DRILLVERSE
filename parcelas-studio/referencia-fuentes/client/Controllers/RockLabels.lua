-- Barra de vida de las rocas, pintada en este cliente a partir de los atributos HP, MaxHP e Ice.
-- El servidor ya no toca la barra en cada golpe (ver MapService.updateRockLabel): menos tráfico
-- y, sobre todo, aquí solo se repintan las rocas que tienes cerca. Las lejanas se apuntan como
-- pendientes y se ponen al día cuando te acercas.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage:WaitForChild("Shared").NumberFormat)

local NEAR = 70 -- la barra se ve hasta 34 studs; con margen para llegar ya pintada
local CHECK_EVERY = 0.35
local GREEN, ICE = Color3.fromRGB(84, 214, 104), Color3.fromRGB(120, 210, 255)

local RockLabels = {}
local stale: { [Instance]: boolean } = {}

local function paint(rock: Instance)
	local gui = rock:FindFirstChild("Health")
	local bar = gui and gui:FindFirstChild("Bar")
	local fill, label = bar and bar:FindFirstChild("Fill"), bar and bar:FindFirstChild("Text")
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	if not fill or not label or type(hp) ~= "number" or type(maxHp) ~= "number" then
		return
	end
	local ice = rock:GetAttribute("Ice") or 0
	local frozen = ice > 0
	fill.Size = UDim2.fromScale(math.clamp(if frozen then 1 else hp / math.max(maxHp, 1), 0, 1), 1)
	fill.BackgroundColor3 = if frozen then ICE else GREEN
	label.Text = if frozen
		then "Hielo  " .. NumberFormat(math.ceil(ice))
		else string.format("%s  %s", tostring(rock:GetAttribute("RockId")), NumberFormat(math.ceil(hp)))
end

local function isNear(rock: Instance): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and rock:IsA("BasePart") and (rock.Position - camera.CFrame.Position).Magnitude < NEAR
end

local function changed(rock: Instance)
	if isNear(rock) then
		stale[rock] = nil
		paint(rock)
	else
		stale[rock] = true
	end
end

local function watch(rock: Instance)
	for _, name in { "HP", "MaxHP", "Ice" } do
		rock:GetAttributeChangedSignal(name):Connect(function()
			changed(rock)
		end)
	end
	changed(rock)
end

function RockLabels.start()
	CollectionService:GetInstanceAddedSignal("Rock"):Connect(watch)
	CollectionService:GetInstanceRemovedSignal("Rock"):Connect(function(rock)
		stale[rock] = nil
	end)
	for _, rock in CollectionService:GetTagged("Rock") do
		watch(rock)
	end
	task.spawn(function()
		while true do
			task.wait(CHECK_EVERY)
			for rock in stale do
				if not rock.Parent then
					stale[rock] = nil
				elseif isNear(rock) then
					stale[rock] = nil
					paint(rock)
				end
			end
		end
	end)
end

return RockLabels
