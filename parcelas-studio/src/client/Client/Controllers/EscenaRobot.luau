-- Un robot actuando dentro de un ViewportFrame (cajas, geodas). Ahí las uniones no mueven nada,
-- así que se colocan las piezas a mano siguiendo las articulaciones de RobotModels:
--   Base > LegL, LegR, Wheel, Body > Head, ArmL, ArmR > Bit · Prop · Orbit
-- Uso:
--   local actor = EscenaRobot.new(id, 3.5)   -- mayor medida en studs; mira a -Z, a la cámara. id = robot
--                                            -- de Miners o un modelo ya hecho (BrainbotModels.build)
--   actor.model.Parent = viewport
--   actor:place(CFrame del suelo que pisa, { drill = 1, joy = 0, ... })   -- cada fotograma
--   actor:light(0)      -- 0 = silueta negra, 1 = su color
--   actor:eyes("on")    -- "off", "on" o "happy"; con la silueta apagada solo brillan ellos
--   actor:peek(true)    -- solo cuerpo y cabeza (dentro de la caja no caben brazos ni patas)
-- Posturas, de 0 a 1: fold (plegado), squash (agachado, con peso), drill (trabaja), joy (celebra), alza (los taladros al cielo),
-- punch (puñetazo de los de combate: articulación "Arm").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = require(Shared.Models)
local Bag = require(Shared.MochilaMinero)

local C, A = CFrame.new, CFrame.Angles
local sin, cos, abs = math.sin, math.cos, math.abs
local SHADOW = Color3.fromRGB(12, 13, 22)
local STEPS = 12 -- la silueta se aclara a saltos: no se repinta cada pieza en cada fotograma
local HIDDEN = { LegL = true, LegR = true, Wheel = true, ArmL = true, ArmR = true, Bit = true, Orbit = true, Prop = true }

local EscenaRobot = {}
EscenaRobot.__index = EscenaRobot

local function halfHeight(part)
	local cf, size = part.CFrame, part.Size
	return (abs(cf.RightVector.Y) * size.X + abs(cf.UpVector.Y) * size.Y + abs(cf.LookVector.Y) * size.Z) / 2
end

-- fit = fondo del que no puede pasar (para esconderse dentro de una caja); opcional.
function EscenaRobot.new(robot: string | Model, size: number, fit: number?)
	local model = if typeof(robot) == "Instance" then robot else Models.miner(robot)
	model:PivotTo(CFrame.identity)
	-- Con su mochila puesta, como en la mina. Antes de leer las uniones, para que cuelgue del cuerpo.
	local body = if typeof(robot) == "string" then model:FindFirstChild("Body") else nil
	local spine = body and body:FindFirstChild("Joint")
	if spine then
		Bag.mount(model, body, spine.C0)
	end
	local _, bounds = model:GetBoundingBox()
	local scale = math.clamp(size / math.max(bounds.X, bounds.Y, bounds.Z, 0.1), 0.05, 20)
	if fit then
		scale = math.min(scale, fit / math.max(bounds.Z, 0.1))
	end
	model:ScaleTo(scale)
	local middle = model:GetBoundingBox().Position

	local self = setmetatable({
		model = model, scale = scale, flyer = model:GetAttribute("Cuerpo") == "flyer",
		root = { name = "Root", parts = {}, rest = CFrame.identity, world = CFrame.identity },
		order = {}, paint = {}, open = {}, happy = {}, spin = 0, clock = 0,
	}, EscenaRobot)

	-- Qué cuelga de qué: lo dicen las uniones del modelo.
	local nodes, joined = {}, {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			for _, link in part:GetChildren() do
				if (link:IsA("Weld") or link:IsA("WeldConstraint")) and link.Part1 == part then
					joined[part] = link.Part0
					link:Destroy()
				end
			end
			if part:GetAttribute("Joint") then
				nodes[part] = { name = part.Name, part = part, parts = {}, rest = part.CFrame, world = part.CFrame }
			end
			part.Anchored = true
		end
	end
	local function add(node)
		if node.done then
			return
		end
		node.done = true
		node.parent = nodes[joined[node.part]] or self.root
		if node.parent ~= self.root then
			add(node.parent) -- el padre se coloca siempre antes
		end
		node.link = node.parent.rest:ToObjectSpace(node.rest)
		node.hidden = HIDDEN[node.name] or node.parent.hidden
		node.index = 0
		for _, other in self.order do
			node.index += if other.name == node.name then 1 else 0
		end
		table.insert(self.order, node)
	end
	for _, node in nodes do
		add(node)
	end

	local floor = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local node = nodes[part] or nodes[joined[part]] or self.root
			table.insert(node.parts, { part = part, at = node.rest:ToObjectSpace(part.CFrame) })
			if part.Transparency < 1 then
				floor = math.min(floor, part.Position.Y - halfHeight(part))
			end
			local eye = part.Name == "Eye"
			if eye then
				table.insert(self.open, part)
			elseif part.Name == "EyeHappy" then
				table.insert(self.happy, part)
			end
			table.insert(self.paint, {
				part = part, color = part.Color, material = part.Material, clear = part.Transparency, reflect = part.Reflectance,
				eye = eye or part.Name == "EyeHappy", hidden = node.hidden == true,
			})
		end
	end
	if floor == math.huge then
		floor = 0
	end
	for _, node in self.order do -- ¿lleva taladro también en el brazo izquierdo?
		self.both = self.both or (node.name == "Bit" and node.parent.name == "ArmL")
	end
	-- Origen de la escena: el punto del suelo bajo el centro del robot.
	self.origin = C(-middle.X, -floor, -middle.Z)
	self.height = 2 * (middle.Y - floor)
	local eyes = 0
	for _, part in self.open do
		eyes += part.Position.Y / #self.open
	end
	self.eyeHeight = if #self.open > 0 then eyes - floor else self.height * 0.75
	return self
end

-- Postura de cada articulación. Las distancias van a la escala del robot.
local function pose(self, node, p)
	local s, t, name = self.scale, self.clock, node.name
	local fold, squash, drill, joy = p.fold or 0, p.squash or 0, p.drill or 0, p.joy or 0
	local shake = drill * 0.03 * s
	local pump = drill * (0.12 + 0.12 * sin(t * 17)) * s
	if name == "Body" then
		local breathe = sin(t * 2.1) * 0.04 * (1 - squash)
		return C(sin(t * 61) * shake, (breathe - squash * 0.42 - fold * 0.2) * s, -drill * 0.1 * s) * A(-drill * 0.14 - squash * 0.2 + joy * 0.08, 0, 0)
	elseif name == "Head" then
		return A(fold * 0.12 + joy * 0.3 - squash * 0.12 - drill * 0.06, p.look or 0, sin(t * 0.8) * 0.04 + joy * sin(t * 9) * 0.08)
	elseif name=="AlaR" or name=="AlaL" then
		local direction=if name=="AlaR" then 1 else -1
		return A(0,direction*(.28*sin(t*23)+.15),direction*(.18*cos(t*23)+fold*.6))
	elseif name=="Panuelo" then
		return A(0,.14*sin(t*5)+.22*drill,.087*cos(t*6)+.25*joy)
	elseif (name=="ArmR" or name=="ArmL") and self.model:GetAttribute("BrainbotId") then
		local side=if name=="ArmR" then 1 else -1
		local strike=if side==1 then (p.punch or 0) else (p.left or 0)
		local guard=if side==1 then (p.left or 0) else (p.punch or 0)
		local lift=if self.flyer and side==1 then .7 else -.046
		return C(-side*strike*.165*s,(joy*.322+strike*.25-fold*.21)*s,(-strike*1.325+guard*.19)*s)
			*A(lift+.375*joy+.137*strike+.034*sin(t*4+side)-fold*.783,side*(strike*.164+joy*.091),side*(joy*.162-strike*.102))
	elseif name == "ArmR" then
		if self.flyer then
			return C(0, fold * 0.7 * s - pump, 0)
		end
		return C(0, 0, -pump) * A(math.max(joy * 1.05, (p.alza or 0) * 1.6) - fold * 1.35 - squash * 0.25 + sin(t * 2.1 + 0.6) * 0.05, 0, 0)
	elseif name == "ArmL" and self.both then -- el otro taladro, a contratiempo
		return C(0, 0, -drill * (0.12 - 0.12 * sin(t * 17)) * s) * A(math.max(joy * 1.05, (p.alza or 0) * 1.6) - fold * 1.35 - squash * 0.25 + sin(t * 2.1) * 0.05, 0, 0)
	elseif name == "ArmL" then
		return A(math.max(joy * 1.5, (p.alza or 0) * 1.6) - fold * 1.35 - squash * 0.25 + drill * 0.25 + sin(t * 2.1) * 0.06, 0, 0)
	elseif name == "LegL" or name == "LegR" then
		local stride = (if name=="LegR" then 1 else -1)*(p.stride or 0)
		return C(0, (fold*.5 + (p.tuck or 0)*.26)*s, stride*.34*s) * A(stride*.28,0,-stride*.1)
	elseif name == "Bit" then
		return A(0, 0, (node.part:GetAttribute("Giro") or (if node.index % 2 == 0 then 1 else -1)) * self.spin)
	elseif name == "Prop" then
		return A(0, (if node.index % 2 == 0 then 1 else -1) * t * 24, 0)
	elseif name == "Orbit" then
		return A(0, t * 1.5, 0)
	end
	return CFrame.identity
end

function EscenaRobot:place(ground: CFrame, p, dt: number?)
	dt = dt or 0
	self.clock += dt
	self.spin = (self.spin + dt * (2 + math.max(p.drill or 0, p.alza or 0) * 26)) % (math.pi * 2)
	self.root.world = ground * self.origin
	for _, item in self.root.parts do
		item.part.CFrame = self.root.world * item.at
	end
	for _, node in self.order do
		node.world = node.parent.world * node.link * pose(self, node, p)
		for _, item in node.parts do
			item.part.CFrame = node.world * item.at
		end
	end
end

function EscenaRobot:light(k: number)
	k = math.floor(math.clamp(k, 0, 1) * STEPS + 0.5) / STEPS
	if self.lit == k then
		return
	end
	self.lit = k
	for _, item in self.paint do
		if not item.eye then
			item.part.Color = if k >= 1 then item.color else SHADOW:Lerp(item.color, k)
			item.part.Material = if k >= 1 then item.material else Enum.Material.SmoothPlastic
			item.part.Reflectance = item.reflect * k
		end
	end
end

function EscenaRobot:eyes(mode: string)
	if self.look == mode then
		return
	end
	self.look = mode
	-- Un robot sin ojos contentos no se queda sin cara al celebrar.
	local smile = mode == "happy" and #self.happy > 0
	for _, part in self.open do
		part.Transparency = if mode == "off" or smile then 1 else 0
	end
	local tint = self.open[1] and self.open[1].Color
	for _, part in self.happy do
		part.Transparency = if smile then 0 else 1
		part.Color = tint or part.Color
	end
end

function EscenaRobot:peek(on: boolean)
	if self.peeking == on then
		return
	end
	self.peeking = on
	for _, item in self.paint do
		if item.hidden and not item.eye then
			item.part.Transparency = if on then 1 else item.clear
		end
	end
end

return EscenaRobot
