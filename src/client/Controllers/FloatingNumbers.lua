-- Números flotantes (solo visuales, en el cliente):
--   · Daño a las rocas: "-12" encima de la roca cada vez que pierde vida. En amarillo y más
--     grande si el golpe es tuyo; en gris y pequeño si es de otro jugador o de un robot.
--   · Daño a jugadores: "-8" en rojo encima de cualquier personaje que pierde vida.
--   · Lo que consigues: "+1 Oro" con el color del mineral cuando rompes una roca.
-- No hace falta tocar el servidor: el daño sale de los cambios de vida que ya se replican.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local random = Random.new()

local FloatingNumbers = {}

local MAX_DISTANCE = 90 -- studs: más lejos no se enseñan números
local MERGE_TIME = 0.12 -- s: los golpes muy seguidos sobre la misma roca se suman en un número
local INK = Color3.fromRGB(30, 24, 40)
local YELLOW = Color3.fromRGB(255, 220, 70)
local GREY = Color3.fromRGB(205, 205, 215)
local RED = Color3.fromRGB(255, 80, 80)
local GREEN = Color3.fromRGB(110, 235, 120)

local myRock: Instance? = nil -- última roca que has golpeado tú
local myHitTime = -10
local pending: { position: Vector3, name: string, color: Color3 }? = nil
local lastBackpack: number? = nil
local recentGain = 0
local recentGainTime = -10

-- 1234 -> "1.2K", 2500000 -> "2.5M"
local function short(value: number): string
	local v = math.abs(value)
	for _, unit in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		if v >= unit[1] then
			return (string.format("%.1f", value / unit[1]):gsub("%.0$", "")) .. unit[2]
		end
	end
	if v < 10 and v % 1 ~= 0 then
		return string.format("%.1f", value)
	end
	return tostring(math.floor(value + 0.5))
end

local function near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < MAX_DISTANCE
end

-- Enseña un texto que sube y se desvanece. size = alto del texto en studs.
function FloatingNumbers.show(position: Vector3, text: string, color: Color3, size: number?, life: number?)
	local height = size or 1.4
	local time = life or 0.9
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position + Vector3.new(random:NextNumber(-0.8, 0.8), 0, random:NextNumber(-0.8, 0.8))
	anchor.Parent = workspace.Terrain

	local gui = Instance.new("BillboardGui")
	gui.Name = "FloatingNumber"
	gui.Size = UDim2.fromScale(height * 6, height)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = MAX_DISTANCE
	gui.Adornee = anchor
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 3
	stroke.LineJoinMode = Enum.LineJoinMode.Miter
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = label

	-- Aparece con un saltito, sube y se va.
	TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(gui, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(random:NextNumber(-0.6, 0.6), height * 2.4, 0) }):Play()
	local fade = TweenInfo.new(time * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, time * 0.65)
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	Debris:AddItem(anchor, time + 0.05)
end

------------------------------------------------------------------ LO QUE CONSIGUES
local function showGain(position: Vector3, name: string, color: Color3, amount: number)
	FloatingNumbers.show(position + Vector3.new(0, 2.5, 0), string.format("+%s %s", short(amount), name), color:Lerp(Color3.new(1, 1, 1), 0.25), 1.7, 1.4)
end

-- DrillController avisa de cada golpe tuyo: así se sabe qué números de daño son tuyos.
function FloatingNumbers.myHit(rock: Instance)
	myRock = rock
	myHitTime = os.clock()
end

-- Has roto una roca: enseña "+N Mineral". La cantidad sale de cuánto ha subido la mochila
-- (FloatingNumbers.backpack); si ese dato no llega enseguida, se enseña +1.
function FloatingNumbers.gain(position: Vector3, name: string, color: Color3)
	if os.clock() - recentGainTime < 0.5 and recentGain > 0 then
		showGain(position, name, color, recentGain)
		recentGain = 0
		return
	end
	local mine = { position = position, name = name, color = color }
	pending = mine
	task.delay(0.5, function()
		if pending == mine then
			pending = nil
			showGain(position, name, color, 1)
		end
	end)
end

-- HudController avisa de cuántas cosas llevas en la mochila cada vez que llega el estado.
function FloatingNumbers.backpack(count: number)
	local before = lastBackpack
	lastBackpack = count
	if not before or count <= before then
		return
	end
	local waiting = pending
	if waiting then
		pending = nil
		showGain(waiting.position, waiting.name, waiting.color, count - before)
	else
		recentGain = count - before
		recentGainTime = os.clock()
	end
end

-- Texto verde suelto, por ejemplo "+250 monedas" al vender.
function FloatingNumbers.reward(position: Vector3, text: string)
	FloatingNumbers.show(position, text, GREEN, 1.7, 1.4)
end

------------------------------------------------------------------ DAÑO A ROCAS
local function watchRock(rock: Instance)
	if not rock:IsA("BasePart") then
		return
	end
	local last = rock:GetAttribute("HP")
	local sum, waiting = 0, false
	local connection
	connection = rock:GetAttributeChangedSignal("HP"):Connect(function()
		local hp = rock:GetAttribute("HP")
		if typeof(hp) ~= "number" then
			return
		end
		local before = last
		last = hp
		if typeof(before) ~= "number" or hp >= before or not near(rock.Position) then
			return
		end
		sum += before - hp
		if waiting then
			return
		end
		waiting = true
		task.delay(MERGE_TIME, function()
			waiting = false
			local damage = sum
			sum = 0
			if not rock.Parent then
				return
			end
			local mine = myRock == rock and os.clock() - myHitTime < 0.6
			local height = rock:GetAttribute("Height")
			local top = rock.Position + Vector3.new(0, (if typeof(height) == "number" then height else rock.Size.Y) * 0.6 + 1, 0)
			FloatingNumbers.show(top, "-" .. short(damage), if mine then YELLOW else GREY, if mine then 1.5 else 1, if mine then 0.9 else 0.7)
		end)
	end)
	rock.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

------------------------------------------------------------------ DAÑO A JUGADORES
local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		local before = last
		last = health
		local head = character:FindFirstChild("Head")
		if health < before - 0.5 and head and head:IsA("BasePart") and near(head.Position) then
			FloatingNumbers.show(head.Position + Vector3.new(0, 1.5, 0), "-" .. short(before - health), RED, 1.5, 1)
		end
	end)
end

local function watchPlayer(other: Player)
	other.CharacterAdded:Connect(watchCharacter)
	if other.Character then
		task.spawn(watchCharacter, other.Character)
	end
end

function FloatingNumbers.start()
	CollectionService:GetInstanceAddedSignal("Rock"):Connect(watchRock)
	for _, rock in CollectionService:GetTagged("Rock") do
		watchRock(rock)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
end

return FloatingNumbers
