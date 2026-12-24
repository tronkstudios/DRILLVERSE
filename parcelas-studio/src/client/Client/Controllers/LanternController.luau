-- Vida de las luminarias (las construye LuminariaService, etiqueta «Luminaria»). Todo es de este cliente:
--   * Presupuesto de luces: solo se encienden las más cercanas a la cámara; las demás siguen viéndose
--     porque su vidrio brilla, pero no iluminan. Menos luces con calidad baja o en móvil.
--   * Las que cuelgan se mecen un poco y reciben un empujón cuando pasa una carretilla o una vagoneta.
--     El gancho no se mueve del sitio: giran alrededor de él.
--   * Alturas: descargas cortas entre los dos rayos de la bobina.
--   * LanternController.pulse(desde, hasta): la luz corre de farol en farol hasta el arco nuevo.
-- Con movimiento reducido no se mecen ni parpadean, y el pulso enciende todos los del camino a la vez.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local RockFeel = require(script.Parent.RockFeel)

local LanternController = {}

local HOOK = 2.1 -- altura del gancho sobre el pie del farol
local MOVE_AT, MOVING = 65, 12 -- studs y número de faroles que se mueven a la vez
local LIGHT_AT = 110
local WIND, PUSH = math.rad(1.6), math.rad(8)
local CART_REACH, CART_SPEED = 11, 4
local WHITE = Color3.new(1, 1, 1)
local PULSE_TIME, PULSE_WIDTH, GLOW_TIME = 1.5, 45, 0.7 -- s de punta a punta, studs a cada lado y s que dura cada uno

type Lamp = {
	model: Model, base: CFrame, family: string, hangs: boolean, seed: number,
	pieces: { { part: BasePart, rest: CFrame } }, glows: { { part: BasePart, color: Color3 } },
	light: PointLight?, power: number, boltA: BasePart?, boltB: BasePart?,
	pushAt: number, pushAxis: Vector3, litAt: number, moved: boolean, painted: boolean, distance: number, spark: number,
}
local lamps: { [Instance]: Lamp } = {}
local near: { Lamp } = {}

local function add(model: Instance)
	if not model:IsA("Model") or lamps[model] then
		return
	end
	local base = model:GetPivot()
	local lamp: Lamp = {
		model = model, base = base, family = model:GetAttribute("Familia") or "Superficie", hangs = model:GetAttribute("Cuelga") == true,
		seed = (base.X * 0.37 + base.Z * 0.73) % 10, pieces = {}, glows = {}, light = nil, power = 0, boltA = nil, boltB = nil,
		pushAt = -math.huge, pushAxis = Vector3.xAxis, litAt = -math.huge, moved = false, painted = false, distance = math.huge, spark = 0,
	}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(lamp.pieces, { part = part, rest = base:ToObjectSpace(part.CFrame) })
			if part.Name:sub(1, 3) == "Luz" then
				table.insert(lamp.glows, { part = part, color = part.Color })
			end
			lamp.light = lamp.light or part:FindFirstChildOfClass("PointLight")
		end
	end
	table.sort(lamp.glows, function(a, b)
		return a.part.Name < b.part.Name
	end)
	lamp.boltA, lamp.boltB = model:FindFirstChild("RayoA") :: BasePart?, model:FindFirstChild("RayoB") :: BasePart?
	if lamp.light then
		lamp.power = lamp.light.Brightness
		lamp.light.Enabled = false
	end
	lamps[model] = lamp
end

local function budget(): number
	local ok, level = pcall(function()
		return (UserSettings() :: any).GameSettings.SavedQualityLevel.Value
	end)
	if ok and level > 0 then -- 0 = automática
		return if level <= 3 then 3 elseif level <= 6 then 6 else 10
	end
	return if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then 5 else 9
end

-- Cuáles están cerca, qué luces se encienden y si algún carro las empuja. Unas 5 veces por segundo.
local lastCart: { [Instance]: Vector3 } = {}
local lastSurvey = os.clock()
local function survey(eye: Vector3)
	local list = {}
	for _, lamp in lamps do
		lamp.distance = (lamp.base.Position - eye).Magnitude
		if lamp.distance < LIGHT_AT then
			table.insert(list, lamp)
		elseif lamp.light and lamp.light.Enabled then
			lamp.light.Enabled = false
		end
	end
	table.sort(list, function(a, b)
		return a.distance < b.distance
	end)
	near = list
	local left = budget()
	local night = math.abs(Lighting.ClockTime - 12) > 5.5
	for _, lamp in list do
		local light = lamp.light
		if light then
			light.Enabled = left > 0
			light.Brightness = lamp.power * (if night then 1.5 else 0.8)
			left -= 1
		end
	end

	local now = os.clock()
	local dt = math.max(now - lastSurvey, 0.05)
	lastSurvey = now
	local seen = {}
	local function cart(item: Instance)
		if not item:IsA("PVInstance") or not item:IsDescendantOf(workspace) then
			return
		end
		local at = item:GetPivot().Position
		seen[item] = at
		local before = lastCart[item]
		local step = if before then at - before else Vector3.zero
		if step.Magnitude / dt < CART_SPEED or step.Magnitude > 60 then
			return
		end
		for i = 1, math.min(#list, MOVING) do
			local lamp = list[i]
			local gap = (lamp.base.Position - at) * Vector3.new(1, 0.4, 1)
			if lamp.hangs and gap.Magnitude < CART_REACH and now - lamp.pushAt > 1.6 then
				lamp.pushAt = now
				lamp.pushAxis = Vector3.yAxis:Cross(step.Unit)
				if lamp.pushAxis.Magnitude < 0.1 then
					lamp.pushAxis = Vector3.xAxis
				end
			end
		end
	end
	for _, item in CollectionService:GetTagged("Cart") do
		cart(item)
	end
	for _, item in workspace:GetChildren() do
		if item.Name == "VagonetaDeViaje" then
			cart(item)
		end
	end
	lastCart = seen
end

local function swing(lamp: Lamp, now: number, still: boolean)
	if still then
		if lamp.moved then
			lamp.moved = false
			for _, piece in lamp.pieces do
				piece.part.CFrame = lamp.base * piece.rest
			end
		end
		return
	end
	lamp.moved = true
	local t = now - lamp.pushAt
	local pushed = if t < 3 then PUSH * math.exp(-t * 1.4) * math.sin(t * 5.2) else 0
	local sway = CFrame.Angles(math.sin(now * 1.1 + lamp.seed) * WIND, 0, math.sin(now * 0.83 + lamp.seed * 2) * WIND)
	local pivot = CFrame.new(lamp.base.Position + Vector3.new(0, HOOK, 0))
	local turn = pivot * CFrame.fromAxisAngle(lamp.pushAxis, pushed) * sway * pivot:Inverse() * lamp.base
	for _, piece in lamp.pieces do
		piece.part.CFrame = turn * piece.rest
	end
end

-- El pulso aclara el vidrio; en la geoda los tres tramos del prisma se encienden uno detrás de otro.
local function paint(lamp: Lamp, now: number)
	local age = now - lamp.litAt
	if age > GLOW_TIME + 0.4 then
		if lamp.painted then
			lamp.painted = false
			for _, glow in lamp.glows do
				glow.part.Color = glow.color
			end
		end
		return
	end
	if age < 0 then
		return
	end
	lamp.painted = true
	local top = 0
	for i, glow in lamp.glows do
		local t = (age - (i - 1) * 0.12) / GLOW_TIME
		local power = if t < 0 or t > 1 then 0 else math.min(1, t * 8) * (1 - t)
		top = math.max(top, power)
		glow.part.Color = glow.color:Lerp(WHITE, power * 0.85)
	end
	if lamp.light then
		lamp.light.Enabled = true -- la siguiente vuelta de survey la devuelve a su sitio
		lamp.light.Brightness = lamp.power + top * 2.5
	end
end

local function discharge(lamp: Lamp, now: number, still: boolean)
	local a, b = lamp.boltA, lamp.boltB
	if not a or not b then
		return
	end
	local shownA, shownB = 0.15, 1
	if not still then
		local cycle = (now + lamp.seed) % 2.6
		local on = cycle < 0.42 or now - lamp.litAt < GLOW_TIME and now >= lamp.litAt
		local first = math.floor(now * 9) % 2 == 0
		shownA, shownB = if on and first then 0 else 1, if on and not first then 0 else 1
	end
	a.Transparency, b.Transparency = shownA, shownB
end

-- Chispa que recorre los faroles y acaba en el arco: los de lejos pueden no haber llegado aún a este
-- cliente, y así el camino se ve entero.
local function spark(points: { Vector3 }, color: Color3)
	local part = Instance.new("Part")
	part.Name = "ChispaDeFaroles"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * 0.9
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Position = points[1]
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, 0.4, 0), Vector3.new(0, -0.4, 0)
	top.Parent, bottom.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Color = ColorSequence.new(color)
	trail.LightEmission = 0.8
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Lifetime = 0.45
	trail.FaceCamera = true
	trail.Parent = part
	part.Parent = workspace
	local total = 0
	for i = 2, #points do
		total += (points[i] - points[i - 1]).Magnitude
	end
	local began = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - began) / PULSE_TIME
		if t >= 1 then
			connection:Disconnect()
			part.Transparency = 1
			trail.Enabled = false
			task.delay(0.5, part.Destroy, part)
			return
		end
		local left = t * total
		for i = 2, #points do
			local step = points[i] - points[i - 1]
			if left <= step.Magnitude or i == #points then
				part.Position = points[i - 1] + step * math.clamp(left / math.max(step.Magnitude, 0.01), 0, 1)
				return
			end
			left -= step.Magnitude
		end
	end)
end

-- La luz corre por los faroles que hay entre los dos puntos y acaba en el arco. No mueve la cámara.
function LanternController.pulse(from: Vector3, to: Vector3)
	local path = to - from
	local length = path.Magnitude
	if length < 1 then
		return
	end
	local reduced = RockFeel.reducedMotion()
	local now = os.clock()
	local route = {}
	for _, lamp in lamps do
		local offset = lamp.base.Position - from
		local along = offset:Dot(path.Unit)
		if along > -8 and along < length + 15 and (offset - path.Unit * along).Magnitude < PULSE_WIDTH then
			table.insert(route, { lamp = lamp, along = math.clamp(along, 0, length) })
		end
	end
	table.sort(route, function(a, b)
		return a.along < b.along
	end)
	local points = { from + Vector3.new(0, 3, 0) }
	for _, stop in route do
		table.insert(points, stop.lamp.base.Position + Vector3.new(0, 1, 0))
	end
	table.insert(points, to + Vector3.new(0, 9, 0))
	-- Cada farol se enciende cuando pasa la chispa.
	local total, walked = 0, 0
	for i = 2, #points do
		total += (points[i] - points[i - 1]).Magnitude
	end
	for i, stop in route do
		walked += (points[i + 1] - points[i]).Magnitude
		stop.lamp.litAt = now + (if reduced then 0 else walked / total * PULSE_TIME)
	end
	if not reduced then
		spark(points, if from.Y < -10 then Color3.fromRGB(120, 230, 255) elseif from.Y > 32 then Color3.fromRGB(150, 200, 255) else Color3.fromRGB(255, 196, 96))
	end
end

function LanternController.start()
	for _, model in CollectionService:GetTagged("Luminaria") do
		add(model)
	end
	CollectionService:GetInstanceAddedSignal("Luminaria"):Connect(function(model)
		task.defer(add, model)
	end)
	CollectionService:GetInstanceRemovedSignal("Luminaria"):Connect(function(model)
		lamps[model] = nil
	end)
	local sinceSurvey, sinceMove = math.huge, 0
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		sinceSurvey += dt
		sinceMove += dt
		if sinceSurvey > 0.2 then
			sinceSurvey = 0
			survey(camera.CFrame.Position)
		end
		if sinceMove < 1 / 31 then
			return
		end
		sinceMove = 0
		local now = os.clock()
		local reduced, dim = RockFeel.reducedMotion(), RockFeel.reducedFlashes()
		for i, lamp in near do
			local close = i <= MOVING and lamp.distance < MOVE_AT
			if lamp.hangs then
				swing(lamp, now, reduced or not close)
			end
			paint(lamp, now)
			discharge(lamp, now, dim or not close)
		end
	end)
end

return LanternController
