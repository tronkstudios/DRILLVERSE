-- Barra de vida de las rocas, pintada en este cliente a partir de los atributos HP, MaxHP e Ice.
-- El servidor ya no toca la barra en cada golpe (ver MapService.updateRockLabel): menos tráfico
-- y, sobre todo, aquí solo se repintan las rocas que tienes cerca. Las lejanas se apuntan como
-- pendientes y se ponen al día cuando te acercas.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage:WaitForChild("Shared").NumberFormat)
local PicarEventos = require(ReplicatedStorage.Shared.PicarEventos)

local NEAR = 70 -- la barra se ve hasta 34 studs; con margen para llegar ya pintada
local CHECK_EVERY = 0.35
local FORESEEN = 0.6 -- s que vale la vida prevista de un golpe tuyo si el servidor no la confirma
local GREEN, ICE = Color3.fromRGB(29, 151, 158), Color3.fromRGB(120, 210, 255)
local EDGE, CHOSEN = Color3.fromRGB(100, 185, 210), Color3.fromRGB(255, 214, 92) -- borde normal y el de la roca elegida

local RockLabels = {}
local stale: { [Instance]: boolean } = {}
local chosen: Instance? = nil -- la que se pica o se picaría (RocaElegida, de DrillController)

local function style(gui,bar,fill,label)
	if bar:GetAttribute("Enamel") then return end
	bar:SetAttribute("Enamel",true)
	local rounded=Instance.new("UICorner")
	rounded.CornerRadius=UDim.new(0,12)
	rounded.Parent=bar
	rounded:Clone().Parent=fill
	local border=bar:FindFirstChildOfClass("UIStroke")
	if border then
		border.Color=EDGE
		border.Thickness=1.6
	end
	bar.BackgroundColor3=Color3.fromRGB(12,21,48)
	local shade=Instance.new("UIGradient")
	shade.Rotation=90
	shade.Color=ColorSequence.new(Color3.fromRGB(222,255,255),Color3.fromRGB(83,147,189))
	shade.Parent=fill
	label.Size=UDim2.new(1,-12,1,-4)
	label.Position=UDim2.fromOffset(6,1)
	label.TextStrokeTransparency=.12
	label.TextStrokeColor3=Color3.fromRGB(5,16,34)
	gui.Size=UDim2.fromOffset(126,26)
end

local function paint(rock: Instance)
	local gui = rock:FindFirstChild("Health")
	local bar = gui and gui:FindFirstChild("Bar")
	local fill, label = bar and bar:FindFirstChild("Fill"), bar and bar:FindFirstChild("Text")
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	if not fill or not label or type(hp) ~= "number" or type(maxHp) ~= "number" then
		return
	end
	style(gui,bar,fill,label)
	local starter=rock:GetAttribute("Bienvenida")
	if starter then
		-- En la aparición solo destaca la roca indicada. La vida y el mineral
		-- aparecen al golpear, sin mostrar seis barras solapadas.
		gui.Enabled=hp<maxHp
		gui.StudsOffset=Vector3.new(0,math.max(2.42,(rock:GetAttribute("Height") or 4)-rock.Size.Y/2+.63),0)
	end
	local border = bar:FindFirstChildOfClass("UIStroke")
	if border then
		border.Color, border.Thickness = if rock == chosen then CHOSEN else EDGE, if rock == chosen then 3 else 1.6
	end
	local ice = rock:GetAttribute("Ice") or 0
	local frozen = ice > 0
	-- Tu golpe se ve en la barra al darlo, no cuando contesta el servidor.
	local author = not frozen and PicarEventos.autor(rock, FORESEEN)
	if author and author.mio then
		hp = math.min(hp, author.vida)
	end
	fill.Size = UDim2.fromScale(math.clamp(if frozen then 1 else hp / math.max(maxHp, 1), 0, 1), 1)
	fill.BackgroundColor3 = if frozen then ICE else GREEN
	label.Text = if frozen
		then "Hielo  " .. NumberFormat(math.ceil(ice))
		else string.format("%s  ·  %s", tostring(rock:GetAttribute("RockId")), NumberFormat(math.ceil(hp)))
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

local waiting: { [Instance]: boolean } = {}
-- Tras un golpe tuyo: se pinta ya y, al caducar la previsión, se repasa con lo que diga el servidor.
local function struck(info: any)
	local rock = info.roca
	if not info.mio or not rock or not rock.Parent then
		return
	end
	changed(rock)
	if waiting[rock] then
		return
	end
	waiting[rock] = true
	local function review()
		if not rock.Parent then
			waiting[rock] = nil
		elseif PicarEventos.autor(rock, FORESEEN) then -- se sigue picando
			task.delay(FORESEEN, review)
		else
			waiting[rock] = nil
			changed(rock)
		end
	end
	task.delay(FORESEEN + 0.05, review)
end

local function watch(rock: Instance)
	for _, name in { "HP", "MaxHP", "Ice" } do
		rock:GetAttributeChangedSignal(name):Connect(function()
			changed(rock)
		end)
	end
	changed(rock)
end

-- La roca elegida lleva el borde dorado: en calidad baja no hay contorno y con mando no hay cursor.
local function follow(value: any)
	local function update()
		local before = chosen
		chosen = value.Value
		for _, rock in { before, chosen } do
			if rock.Parent then
				changed(rock)
			end
		end
	end
	value.Changed:Connect(update)
	update()
end

function RockLabels.start()
	PicarEventos.conectar("impacto", struck)
	task.spawn(function()
		follow(Players.LocalPlayer:WaitForChild("RocaElegida"))
	end)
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
