-- Números flotantes (solo visuales, en el cliente):
--   · Daño a las rocas: los golpes seguidos sobre la misma roca se suman en UN número que crece
--     ("-12", "-24", "-36"...). Amarillo y grande si es tuyo, naranja si el golpe ha sido fuerte;
--     gris y pequeño si es de otro jugador o de un robot; azul si es a la capa de hielo.
--   · Daño a jugadores: "-8" en rojo encima de cualquier personaje que pierde vida.
--   · Lo que consigues: "+12 Oro" a tu lado; va sumando mientras sigues con el mismo mineral.
--   · Ritmo: "¡Ritmo x6!" al encadenar rocas sin parar (solo espectáculo, no cambia premios).
-- No hace falta tocar el servidor: el daño sale de los cambios de vida que ya se replican.
-- Los carteles salen de una reserva con tope y los mueve un solo bucle.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local RockFeel = require(script.Parent.RockFeel)
local Looks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MineralLooks"))

local random = Random.new()

local FloatingNumbers = {}

local MAX_DISTANCE = 90 -- studs: más lejos no se enseñan números
local OTHERS_DISTANCE = 45 -- los de los demás, solo de cerca
local CHAIN_TIME = 0.75 -- s sin golpes para empezar un número nuevo
local GAIN_HOLD = 2.4 -- s que se queda el contador de mineral sin ganar más
local GAIN_DELAY = 0.6 -- s que tardan las gemas en llegar a ti
local INK = Color3.fromRGB(10, 16, 26)
local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 220, 70)
local ORANGE = Color3.fromRGB(255, 138, 31)
local GREY = Color3.fromRGB(205, 205, 215)
local ICE = Color3.fromRGB(150, 226, 255)
local RED = Color3.fromRGB(255, 80, 80)
local GREEN = Color3.fromRGB(110, 235, 120)

local player = Players.LocalPlayer
local myRock: Instance? = nil -- última roca que has golpeado tú
local myHitTime = -10
local lastBackpack: number? = nil
local finishers: { [Instance]: () -> () } = {} -- último golpe de cada roca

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

local function near(position: Vector3, distance: number): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < distance
end

------------------------------------------------------------------ RESERVA DE CARTELES
type Tag = {
	anchor: Attachment, gui: BillboardGui, label: TextLabel, stroke: UIStroke, scale: UIScale,
	live: boolean, age: number, life: number, popAge: number, pop: number, height: number, side: number, keep: boolean,
	order: number, -- cambia cada vez que se reutiliza: así nadie sigue usando un cartel que ya es de otro
}
local tags: { Tag } = {}
local orders = 0
local icon: ViewportFrame? = nil -- mineral en 3D del contador (ver showIcon)
local iconName = ""

local function newTag(): Tag
	local anchor = Instance.new("Attachment")
	anchor.Name = "FloatingNumber"
	anchor.Parent = workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Name = "FloatingNumber"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = MAX_DISTANCE
	gui.Enabled = false
	gui.Adornee = anchor
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.8, 0.7)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 3
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Parent = label
	return { anchor = anchor, gui = gui, label = label, stroke = stroke, scale = scale, live = false, age = 0, life = 1, popAge = 0, pop = 0, height = 1, side = 0, keep = false, order = 0 }
end

-- keep = no sube ni se roba para otro número (contador de mineral).
local function take(position: Vector3, text: string, color: Color3, height: number, life: number, keep: boolean?): Tag
	local chosen: Tag? = nil
	local oldest: Tag? = nil
	local live = 0
	for _, tag in tags do
		if not tag.live then
			chosen = chosen or tag
		else
			live += 1
			if not tag.keep and (not oldest or tag.age > oldest.age) then
				oldest = tag
			end
		end
	end
	if live >= RockFeel.limits().numbers and oldest then
		chosen = oldest -- lleno: se recicla el más viejo
	end
	if not chosen then
		chosen = newTag()
		table.insert(tags, chosen :: Tag)
	end
	local tag = chosen :: Tag
	orders += 1
	tag.order = orders
	tag.live, tag.age, tag.life, tag.popAge, tag.pop = true, 0, life, 0, 0.5
	tag.height, tag.keep = height, keep == true
	tag.side = random:NextNumber(-0.6, 0.6)
	tag.anchor.WorldPosition = position
	tag.gui.Adornee = tag.anchor
	tag.gui.Size = UDim2.fromScale(height * 7, height * 1.4)
	tag.gui.StudsOffset = Vector3.zero
	tag.label.Text = text
	tag.label.TextColor3 = color
	tag.label.TextTransparency = 0
	tag.stroke.Transparency = 0
	tag.scale.Scale = if RockFeel.reducedMotion() then 1 else 0.5
	if icon and icon.Parent == tag.gui then
		icon.Parent = nil -- el cartel se reutiliza para otra cosa
	end
	tag.gui.Enabled = true
	return tag
end

-- Cambia el texto de un cartel que sigue vivo y le da otro golpecito.
local function bump(tag: Tag, text: string, color: Color3, pop: number)
	tag.label.Text = text
	tag.label.TextColor3 = color
	tag.age, tag.popAge, tag.pop = 0, 0, pop
end

local function update(dt: number)
	local reduced = RockFeel.reducedMotion()
	for _, tag in tags do
		if not tag.live then
			continue
		end
		tag.age += dt
		tag.popAge += dt
		if tag.age >= tag.life then
			tag.live = false
			tag.gui.Enabled = false
			continue
		end
		-- Golpecito: se pasa de tamaño y vuelve (empieza grande, así se ve desde el primer fotograma).
		if not reduced then
			local t = math.min(tag.popAge / 0.18, 1)
			tag.scale.Scale = 1 + tag.pop * (1 - t) * (1 - t)
		end
		local part = tag.age / tag.life
		if not tag.keep then
			local rise = if reduced then 0.4 else 1 - (1 - part) * (1 - part)
			tag.gui.StudsOffset = Vector3.new(tag.side * rise, tag.height * 1.5 * rise, 0)
		end
		local fade = math.clamp((part - 0.65) / 0.35, 0, 1)
		tag.label.TextTransparency = fade
		tag.stroke.Transparency = fade
		if icon and icon.Parent == tag.gui then
			icon.ImageTransparency = fade
		end
	end
end

-- Enseña un texto que sube y se desvanece. size = alto del texto en studs.
function FloatingNumbers.show(position: Vector3, text: string, color: Color3, size: number?, life: number?)
	take(position + Vector3.new(random:NextNumber(-0.8, 0.8), 0, random:NextNumber(-0.8, 0.8)), text, color, size or 1.4, life or 0.9)
end

------------------------------------------------------------------ LO QUE CONSIGUES
-- Un solo contador a tu lado: "+4 Oro" -> "+9 Oro" mientras sigues con el mismo mineral.
local gainTag: Tag? = nil
local gainOrder, gainTotal, gainName = 0, 0, ""
local pending: { name: string, color: Color3, at: number }? = nil
local recentGain, recentGainTime = 0, -10

-- Icono 3D del mineral encima del contador (uno solo; cambia de modelo con el mineral).
local function showIcon(tag: Tag, name: string)
	local frame = icon
	if not frame then
		frame = Instance.new("ViewportFrame")
		frame.Name = "Mineral"
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.new(0.5, 1)
		frame.Position = UDim2.fromScale(0.5, 0.18)
		frame.Size = UDim2.fromScale(1.5, 1.5)
		frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
		frame.Ambient = Color3.fromRGB(170, 170, 185)
		frame.LightColor = Color3.fromRGB(255, 250, 240)
		frame.LightDirection = Vector3.new(0.6, -1.3, -0.9)
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 1.1, 4.2), Vector3.zero)
		camera.Parent = frame
		frame.CurrentCamera = camera
		icon = frame
	end
	local view = frame :: ViewportFrame
	if iconName ~= name then
		iconName = name
		for _, child in view:GetChildren() do
			if child:IsA("BasePart") then
				child:Destroy()
			end
		end
		local def = Looks.def(name)
		if def then
			Looks.put(view, def, CFrame.Angles(math.rad(8), math.rad(28), 0), 1.8)
		end
	end
	view.Visible = true
	view.ImageTransparency = 0
	view.Parent = tag.gui
end

local function addGain(name: string, color: Color3, amount: number)
	task.delay(GAIN_DELAY, function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local bright = color:Lerp(WHITE, 0.35)
		local tag = gainTag
		if tag and tag.live and tag.order == gainOrder and gainName == name then
			gainTotal += amount
			bump(tag, string.format("+%s %s", short(gainTotal), name), bright, 0.45)
			return
		end
		if tag and tag.live and tag.order == gainOrder then
			tag.keep = false -- mineral distinto: el anterior se va
			tag.age = math.max(tag.age, tag.life * 0.65)
		end
		gainTotal, gainName = amount, name
		local new = take(root.Position, string.format("+%s %s", short(amount), name), bright, 1.5, GAIN_HOLD, true)
		new.gui.Adornee = root
		new.gui.StudsOffset = Vector3.new(0, 4.4, 0)
		gainTag, gainOrder = new, new.order
		showIcon(new, name)
	end)
end

-- DrillController avisa de cada golpe tuyo: así se sabe qué números de daño son tuyos.
function FloatingNumbers.myHit(rock: Instance)
	myRock = rock
	myHitTime = os.clock()
end

-- La roca que estabas picando se ha roto: el número llega al total.
function FloatingNumbers.finish()
	local finisher = myRock and finishers[myRock]
	if finisher then
		finisher()
	end
end

-- Has roto una roca. La cantidad sale de cuánto ha subido la mochila (FloatingNumbers.backpack):
-- si no sube (mochila llena), no se enseña nada.
function FloatingNumbers.gain(_position: Vector3, name: string, color: Color3)
	if os.clock() - recentGainTime < 0.5 and recentGain > 0 then
		addGain(name, color, recentGain)
		recentGain = 0
		return
	end
	pending = { name = name, color = color, at = os.clock() }
end

-- HudController avisa de cuántas cosas llevas en la mochila cada vez que llega el estado.
function FloatingNumbers.backpack(count: number)
	local before = lastBackpack
	lastBackpack = count
	if not before or count <= before then
		return
	end
	local waiting = pending
	pending = nil
	if waiting and os.clock() - waiting.at < 2 then
		addGain(waiting.name, waiting.color, count - before)
	else
		recentGain = count - before
		recentGainTime = os.clock()
	end
end

-- Texto verde suelto, por ejemplo "+250 monedas" al vender.
function FloatingNumbers.reward(position: Vector3, text: string)
	FloatingNumbers.show(position, text, GREEN, 1.7, 1.4)
end

-- Rocas seguidas sin parar.
function FloatingNumbers.rhythm(position: Vector3, count: number)
	FloatingNumbers.show(position + Vector3.new(0, 3.5, 0), string.format("¡Ritmo x%d!", count), YELLOW:Lerp(ORANGE, RockFeel.heat()), 1.9 + RockFeel.heat() * 0.6, 1.2)
end

------------------------------------------------------------------ DAÑO A ROCAS
local function watchRock(rock: Instance)
	if not rock:IsA("BasePart") then
		return
	end
	local sum, hits, lastDamage, lastTime = 0, 0, 0, -10
	local tag: Tag? = nil
	local order = 0

	local function damaged(damage: number, ice: boolean)
		local mine = myRock == rock and os.clock() - myHitTime < 0.6
		if not near(rock.Position, if mine then MAX_DISTANCE else OTHERS_DISTANCE) then
			return
		end
		local now = os.clock()
		local strong = mine and hits > 0 and damage >= lastDamage * 1.8 -- crítico, punto débil o golpe doble
		lastDamage = damage
		local color = if ice then ICE elseif strong then ORANGE elseif mine then YELLOW else GREY
		local current = tag
		if current and current.live and current.order == order and now - lastTime < CHAIN_TIME then
			lastTime = now
			sum += damage
			hits += 1
			current.height = (if mine then 1.4 else 0.9) + math.min(hits, 12) * 0.05
			current.gui.Size = UDim2.fromScale(current.height * 7, current.height * 1.4)
			bump(current, "-" .. short(sum), color, if strong then 0.9 elseif mine then 0.35 else 0.15)
			return
		end
		lastTime, sum, hits = now, damage, 1
		local height = rock:GetAttribute("Height")
		local tall = if typeof(height) == "number" then height else rock.Size.Y
		local at = Vector3.new(rock.Position.X, rock.Position.Y - rock.Size.Y / 2 + tall + 2.2, rock.Position.Z)
		local new = take(at, "-" .. short(damage), color, if mine then 1.4 else 0.9, if mine then 0.9 else 0.7)
		tag, order = new, new.order
	end

	-- El golpe que la rompe no llega como cambio de vida: es todo lo que le quedaba.
	finishers[rock] = function()
		local left = rock:GetAttribute("HP")
		if typeof(left) == "number" and left > 0 then
			damaged(left, false)
		end
	end
	rock.Destroying:Connect(function()
		task.defer(function()
			finishers[rock] = nil
		end)
	end)

	for _, name in { "HP", "Ice" } do
		local last = rock:GetAttribute(name)
		rock:GetAttributeChangedSignal(name):Connect(function()
			local value, before = rock:GetAttribute(name), last
			last = value
			if typeof(value) == "number" and typeof(before) == "number" and value < before then
				damaged(before - value, name == "Ice")
			end
		end)
	end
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
		if health < before - 0.5 and head and head:IsA("BasePart") and near(head.Position, MAX_DISTANCE) then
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
	RunService.RenderStepped:Connect(update)
end

return FloatingNumbers
