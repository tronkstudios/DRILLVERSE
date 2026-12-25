-- Lo que le falta a qa_roblox.luau para probar controladores del cliente: cámara, rayos contra cajas, ratón, dedo y
-- mando, etiquetas con sus señales, Clone y RenderStepped. No se ejecuta solo: lo pone delante correr_cliente.js.
local UI = { mouse = nil }
local Vector2 = {}
do
	local mt = {}
	mt.__index = function(v, k)
		if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y) end
		return nil
	end
	function Vector2.new(x, y) return setmetatable({ X = x or 0, Y = y or 0, __kind = "Vector2" }, mt) end
	mt.__add = function(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end
	mt.__sub = function(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end
	mt.__div = function(a, b) return Vector2.new(a.X / b, a.Y / b) end
	mt.__mul = function(a, b) return Vector2.new(a.X * b, a.Y * b) end
	mt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
	Vector2.zero = Vector2.new(0, 0)
end

function V3:Min(b) return Vector3.new(math.min(self.X, b.X), math.min(self.Y, b.Y), math.min(self.Z, b.Z)) end
function V3:Max(b) return Vector3.new(math.max(self.X, b.X), math.max(self.Y, b.Y), math.max(self.Z, b.Z)) end
function C3:ToHex()
	return string.format("%02x%02x%02x", math.round(self.R * 255), math.round(self.G * 255), math.round(self.B * 255))
end
function C3:ToHSV()
	local top, low = math.max(self.R, self.G, self.B), math.min(self.R, self.G, self.B)
	local gap, h = top - low, 0
	if gap > 0 then
		if top == self.R then h = ((self.G - self.B) / gap) % 6 elseif top == self.G then h = (self.B - self.R) / gap + 2 else h = (self.R - self.G) / gap + 4 end
	end
	return h / 6, if top > 0 then gap / top else 0, top
end
function Color3.fromHex(hex)
	hex = hex:gsub("#", "")
	return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
end
C3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end

-- script.Parent:FindFirstChild("X") da nil si ese módulo no existe (módulos opcionales de otros lotes).
local refIndex = REF.__index
REF.__index = function(self, key)
	if key ~= "FindFirstChild" then return refIndex(self, key) end
	local path = rawget(self, "__path")
	return function(_, name)
		local want = path .. "/" .. name
		if SOURCES[want] then return ref(want) end
		for p in SOURCES do
			if p:sub(1, #want + 1) == want .. "/" then return ref(want) end
		end
		return nil
	end
end

-- Etiquetas con señales de verdad.
local tagSignals = {}
local function tagSignal(tag, kind)
	tagSignals[tag] = tagSignals[tag] or { added = newSignal(), removed = newSignal() }
	return tagSignals[tag][kind]
end
local addTag, removeTag, destroy = I.AddTag, I.RemoveTag, I.Destroy
function I:AddTag(tag)
	local had = self:HasTag(tag)
	addTag(self, tag)
	if not had and tagSignals[tag] then tagSignals[tag].added:Fire(self) end
end
function I:RemoveTag(tag)
	local had = self:HasTag(tag)
	removeTag(self, tag)
	if had and tagSignals[tag] then tagSignals[tag].removed:Fire(self) end
end
function I:Destroy()
	if rawget(self, "__destroyed") then return end
	local signal = rawget(self, "Destroying")
	if signal then signal:Fire() end
	for _, tag in self:GetTags() do self:RemoveTag(tag) end
	for _, child in self:GetChildren() do child:Destroy() end
	destroy(self)
end
function I:Clone()
	local copy = Instance.new(self.ClassName)
	for key, value in self do
		if type(key) == "string" and not key:match("^__") and not (type(value) == "table" and rawget(value, "handlers")) then
			rawset(copy, key, value)
		end
	end
	rawset(copy, "__cf", rawget(self, "__cf"))
	for name, value in rawget(self, "__attrs") do rawget(copy, "__attrs")[name] = value end
	for _, tag in self:GetTags() do addTag(copy, tag) end
	for _, child in self:GetChildren() do child:Clone().Parent = copy end
	return copy
end
function I:Emit() end
function I:SetWaveformKeys() end
function I:FindFirstAncestor(name)
	local node = parentOf(self)
	while node do
		if node.Name == name then return node end
		node = parentOf(node)
	end
	return nil
end
function I:FindFirstAncestorWhichIsA(class)
	local node = parentOf(self)
	while node do
		if node:IsA(class) then return node end
		node = parentOf(node)
	end
	return nil
end
IS_A.Frame = { GuiObject = true }
IS_A.TextLabel = { GuiObject = true }
IS_A.ScreenGui = { LayerCollector = true }
IS_A.BillboardGui = { LayerCollector = true }
IS_A.PlayerGui = {}
function I:GetPropertyChangedSignal(name)
	local list = rawget(self, "__propSignals") or {}
	rawset(self, "__propSignals", list)
	list[name] = list[name] or newSignal()
	return list[name]
end

-- CFrame con giro en las piezas y en los modelos.
local oldNew, oldIndex = I.__newindex, I.__index
I.__newindex = function(self, key, value)
	if key == "CFrame" then
		rawset(self, "__cf", value)
		rawset(self, "Position", value.Position)
		return
	end
	oldNew(self, key, value)
end
I.__index = function(self, key)
	if key == "CFrame" then
		local p, cf = rawget(self, "Position"), rawget(self, "__cf")
		if not p then return nil end
		if cf then return if cf.Position == p then cf else cf.Rotation + p end
		return CFrame.new(p)
	elseif key == "Transparency" and rawget(self, "Size") then
		return 0
	elseif key == "Color" and rawget(self, "Size") then
		return Color3.new(0.6, 0.6, 0.6)
	elseif key == "CanCollide" or key == "CanQuery" or key == "CanTouch" or key == "CastShadow" then
		return if rawget(self, "Size") then true else nil
	elseif key == "Enabled" or key == "Visible" or key == "Interactable" then
		return true
	elseif key == "LocalTransparencyModifier" then
		return 0
	end
	return oldIndex(self, key)
end
function I:PivotTo(cf)
	local from = self:GetPivot()
	local move = cf * from:Inverse()
	for _, d in self:GetDescendants() do
		if d:IsA("BasePart") then d.CFrame = move * d.CFrame end
	end
	rawset(self, "WorldPivot", cf)
end
function I:GetPivot()
	local own = rawget(self, "WorldPivot")
	if own then return own end
	local root = self:FindFirstChild("HumanoidRootPart")
	if root then return root.CFrame end
	return CFrame.new(rawget(self, "Position") or Vector3.zero)
end

-- Rayo contra cajas: distancia de entrada o nil.
local function hitBox(origin, direction, cf, size)
	local o, d = cf:PointToObjectSpace(origin), cf:VectorToObjectSpace(direction)
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local half = size[axis] / 2
		if math.abs(d[axis]) < 1e-9 then
			if math.abs(o[axis]) > half then return nil end
		else
			local a, b = (-half - o[axis]) / d[axis], (half - o[axis]) / d[axis]
			enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
			if enter > leave then return nil end
		end
	end
	return if enter > 0 then enter else nil
end

-- Mundo de cliente: W.player (LocalPlayer), W.camera, W.input(...), W.press/W.release.
function H.client(opts)
	local W = H.world(opts)
	table.clear(tagSignals)
	local G = W.G
	G.Vector2 = Vector2
	G.math = setmetatable({ noise = function(x, y) return math.sin(x * 1.7 + (y or 0)) * 0.5 end }, { __index = math })
	G.RaycastParams = { new = function() return { FilterDescendantsInstances = {} } end }
	G.Ray = { new = function(o, d) return { Origin = o, Direction = d } end }
	G.Rect = { new = function() return {} end }
	G.UDim = { new = function() return {} end }
	G.FloatCurveKey = { new = function() return {} end }
	G.ColorSequence = { new = function(a, b) return { a, b } end }
	G.ColorSequenceKeypoint = { new = function() return {} end }
	G.NumberSequenceKeypoint = { new = function() return {} end }
	G.Content = { fromObject = function(o) return o end, none = nil }
	G.shared = {}
	local collection = W.service("CollectionService")
	function collection:GetInstanceAddedSignal(tag) return tagSignal(tag, "added") end
	function collection:GetInstanceRemovedSignal(tag) return tagSignal(tag, "removed") end
	local run = W.service("RunService")
	table.clear(HEARTBEATS)
	run.RenderStepped, run.PreSimulation, run.Heartbeat = newSignal(), newSignal(), run.Heartbeat or newSignal()
	table.insert(HEARTBEATS, run.RenderStepped)
	table.insert(HEARTBEATS, run.PreSimulation)
	table.insert(HEARTBEATS, run.Heartbeat)
	W.binds = {}
	function run:BindToRenderStep(name, _, fn)
		W.binds[name] = fn
		run.RenderStepped:Connect(fn)
	end
	function run:UnbindFromRenderStep() end
	local player = Instance.new("Player", W.Players)
	rawset(player, "Name", "Yo")
	rawset(player, "UserId", 7)
	function player:GetNetworkPing() return opts and opts.ping or 0.05 end
	Instance.new("Folder", player).Name = "Backpack"
	local gui = Instance.new("PlayerGui", player)
	rawset(gui, "Name", "PlayerGui")
	W.gui = gui
	W.guiAt = {}
	function gui:GetGuiObjectsAtPosition() return W.guiAt end
	rawset(W.Players, "LocalPlayer", player)
	W.player = player
	local character = W.giveCharacter(player, opts and opts.position or Vector3.new(0, 3, 0))
	character.Humanoid.MoveDirection = Vector3.zero
	W.moves = {}
	function character.Humanoid:Move(v) table.insert(W.moves, v) end
	W.root = character.HumanoidRootPart
	W.root.Size = Vector3.new(2, 2, 1)
	-- Cámara: mira desde `eye` hacia `at`.
	local camera = Instance.new("Camera", W.workspace)
	rawset(camera, "FieldOfView", 70)
	rawset(camera, "ViewportSize", Vector2.new(1200, 800))
	rawset(W.workspace, "CurrentCamera", camera)
	W.camera = camera
	function W.lookFrom(eye, at) camera.CFrame = CFrame.lookAt(eye, at) end
	W.lookFrom(Vector3.new(0, 14, 18), Vector3.new(0, 3, -4))
	function camera:ScreenPointToRay(x, y)
		local v = self.ViewportSize
		local k = math.tan(math.rad(self.FieldOfView) / 2)
		local d = Vector3.new((x - v.X / 2) / (v.Y / 2) * k, -(y - v.Y / 2) / (v.Y / 2) * k, -1).Unit
		return { Origin = self.CFrame.Position, Direction = self.CFrame:VectorToWorldSpace(d) }
	end
	-- Punto de la pantalla donde se ve un punto del mundo.
	function W.screen(p)
		local v, o = camera.ViewportSize, camera.CFrame:PointToObjectSpace(p)
		local k = math.tan(math.rad(camera.FieldOfView) / 2)
		return v.X / 2 + o.X / -o.Z / k * v.Y / 2, v.Y / 2 - o.Y / -o.Z / k * v.Y / 2
	end
	W.rays = 0
	local fat = Vector3.zero -- grosor del Spherecast
	function W.workspace:Spherecast(origin, radius, direction, params)
		fat = Vector3.one * radius * 2
		local result = self:Raycast(origin, direction, params)
		fat = Vector3.zero
		return result
	end
	function W.workspace:Raycast(origin, direction, params)
		W.rays += 1
		local list = params and params.FilterDescendantsInstances or {}
		local include = params and params.FilterType == Enum.RaycastFilterType.Include
		local best, found = math.huge, nil
		for _, part in self:GetDescendants() do
			if part:IsA("BasePart") and part.CanQuery then
				local listed = false
				for _, item in list do
					if part == item or part:IsDescendantOf(item) then listed = true break end
				end
				if listed == (include == true) then
					local t = hitBox(origin, direction, part.CFrame, part.Size + fat)
					if t and t < best then best, found = t, part end
				end
			end
		end
		return if found then { Instance = found, Position = origin + direction * best, Normal = Vector3.yAxis } else nil
	end
	local input = W.service("UserInputService")
	input.InputBegan, input.InputChanged, input.InputEnded = newSignal(), newSignal(), newSignal()
	input.WindowFocusReleased, input.GamepadDisconnected, input.TextBoxFocused = newSignal(), newSignal(), newSignal()
	rawset(input, "PreferredInput", Enum.PreferredInput.KeyboardAndMouse)
	function input:GetFocusedTextBox() return nil end
	function input:GetMouseLocation() return (UI.mouse or Vector2.new(-500, -500)) + Vector2.new(0, 58) end
	function input:GetStringForKeyCode() return "" end
	W.input = input
	local guiService = W.service("GuiService")
	rawset(guiService, "MenuIsOpen", false)
	rawset(guiService, "ReducedMotionEnabled", false)
	guiService.MenuOpened = newSignal()
	function guiService:GetGuiInset() return Vector2.new(0, 58) end
	local promptService = W.service("ProximityPromptService")
	promptService.PromptShown, promptService.PromptHidden = newSignal(), newSignal()
	W.prompts = promptService
	-- Pulsaciones. kind: "raton", "dedo" o "mando".
	function W.press(kind, x, y, processed)
		local types = Enum.UserInputType
		local object = {
			UserInputType = if kind == "raton" then types.MouseButton1 elseif kind == "dedo" then types.Touch else types.Gamepad1,
			KeyCode = if kind == "mando" then Enum.KeyCode.ButtonR2 else Enum.KeyCode.Unknown,
			Position = Vector3.new(x or 0, y or 0, 0),
		}
		rawset(input, "PreferredInput", Enum.PreferredInput[if kind == "raton" then "KeyboardAndMouse" elseif kind == "dedo" then "Touch" else "Gamepad"])
		if kind == "raton" then UI.mouse = Vector2.new(x, y) end
		input.InputBegan:Fire(object, processed == true)
		return object
	end
	function W.drag(object, x, y)
		object.Position = Vector3.new(x, y, 0)
		if object.UserInputType == Enum.UserInputType.MouseButton1 then
			UI.mouse = Vector2.new(x, y)
			input.InputChanged:Fire({ UserInputType = Enum.UserInputType.MouseMovement, Position = object.Position })
		else
			input.InputChanged:Fire(object)
		end
	end
	function W.release(object) input.InputEnded:Fire(object) end
	-- Remotos: lo que manda el cliente queda en W.fired; W.fromServer(nombre, ...) hace de servidor.
	local remotes = Instance.new("Folder", W.service("ReplicatedStorage"))
	remotes.Name = "Remotes"
	W.fired = {}
	for _, name in { "Drill", "State", "RockBroken", "Drops", "Reveal" } do
		local remote = Instance.new("RemoteEvent", remotes)
		remote.Name = name
		function remote:FireServer(...) table.insert(W.fired, { name = name, args = table.pack(...) }) end
	end
	function W.fromServer(name, ...) remotes:FindFirstChild(name).OnClientEvent:Fire(...) end
	-- Pieza suelta del mundo.
	function W.part(o)
		local part = Instance.new("Part")
		part.Name = o.name or "Pieza"
		part.Size = o.size or Vector3.new(4, 4, 4)
		part.CFrame = o.cf or CFrame.new(o.at)
		if o.collide == false then part.CanCollide = false end
		if o.alpha then part.Transparency = o.alpha end
		part.Parent = o.parent or W.workspace
		return part
	end
	-- Roca como las del servidor: pieza con la etiqueta y sus atributos.
	function W.stone(at, o)
		o = o or {}
		local size = o.size or Vector3.new(4, 4, 4)
		local rock = W.part({ name = o.id or "Piedra", size = size, at = at + Vector3.new(0, size.Y / 2, 0) })
		rock:SetAttribute("RockId", o.id or "Piedra")
		rock:SetAttribute("FieldId", o.field or 1)
		rock:SetAttribute("MaxHP", o.max or 10)
		rock:SetAttribute("HP", o.hp or o.max or 10)
		rock:SetAttribute("SpawnPos", at)
		rock:SetAttribute("Height", o.height or size.Y)
		rock:SetAttribute("Radius", o.radius or size.X / 2)
		for name, value in o.attrs or {} do rock:SetAttribute(name, value) end
		rock:AddTag("Rock")
		return rock
	end
	return W
end
H.Vector2, H.CFrame, H.Color3, H.Enum = Vector2, CFrame, Color3, Enum
