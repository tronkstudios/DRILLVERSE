-- Doble de Roblox para el combate de práctica, con cuentas 3D de verdad (giros, pivotes, puntos), reloj propio
-- y fotogramas. Encima corre el código real de ../../src: no se copia ni se resume ningún módulo.
-- Qué NO comprueba: el dibujo, las físicas, la red ni los sonidos.
local realType, realTypeof = type, typeof
local floor, sqrt, sin, cos = math.floor, math.sqrt, math.sin, math.cos

------------------------------------------------------------------ TIPOS
local function class(name)
	return { __type = name }
end
local V3 = class("Vector3")
local CF = class("CFrame")
Vector3 = {}
local function v3(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
end
Vector3.new = v3
Vector3.zero, Vector3.one = v3(0, 0, 0), v3(1, 1, 1)
Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)
local V3M = {
	Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end,
	Cross = function(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end,
	Lerp = function(a, b, t) return a + (b - a) * t end,
	FuzzyEq = function(a, b, e) return (a - b).Magnitude <= (e or 1e-5) end,
	Max = function(a, b) return v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z)) end,
	Min = function(a, b) return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)) end,
	Abs = function(a) return v3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z)) end,
}
V3.__index = function(v, k)
	if k == "Magnitude" then
		return sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return v3(v.X / m, v.Y / m, v.Z / m)
	end
	return V3M[k] or error("Vector3 no tiene " .. tostring(k), 2)
end
V3.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__mul = function(a, b)
	if realType(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) end
	if realType(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
	if realType(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end
	return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.__tostring = function(a) return string.format("(%.2f, %.2f, %.2f)", a.X, a.Y, a.Z) end

-- CFrame = posición + matriz de giro por filas.
local function cf(x, y, z, a, b, c, d, e, f, g, h, i)
	return setmetatable({ x, y, z, a or 1, b or 0, c or 0, d or 0, e or 1, f or 0, g or 0, h or 0, i or 1 }, CF)
end
CFrame = {}
local function fromAxes(p, r, u, b)
	return cf(p.X, p.Y, p.Z, r.X, u.X, b.X, r.Y, u.Y, b.Y, r.Z, u.Z, b.Z)
end
CFrame.fromMatrix = function(p, r, u, b)
	return fromAxes(p, r, u, b or r:Cross(u).Unit)
end
CFrame.lookAt = function(p, at, up)
	local back = p - at
	if back.Magnitude < 1e-9 then
		return cf(p.X, p.Y, p.Z)
	end
	back = back.Unit
	up = up or Vector3.yAxis
	local right = up:Cross(back)
	if right.Magnitude < 1e-6 then
		right = Vector3.xAxis:Cross(back).Magnitude > 1e-6 and v3(0, 0, 1):Cross(back) or Vector3.xAxis
		if right.Magnitude < 1e-6 then right = Vector3.xAxis end
	end
	right = right.Unit
	return fromAxes(p, right, back:Cross(right), back)
end
CFrame.lookAlong = function(p, dir, up) return CFrame.lookAt(p, p + dir, up) end
CFrame.new = function(x, y, z, ...)
	if x == nil then return cf(0, 0, 0) end
	if realType(x) ~= "number" then
		if y ~= nil then return CFrame.lookAt(x, y) end
		return cf(x.X, x.Y, x.Z)
	end
	if select("#", ...) == 9 then return cf(x, y, z, ...) end
	assert(select("#", ...) == 0, "CFrame.new con argumentos raros")
	return cf(x, y or 0, z or 0)
end
CFrame.identity = cf(0, 0, 0)
local function mul(a, b)
	local r = { 0, 0, 0 }
	for i = 0, 2 do
		local p, q, s = a[4 + i * 3], a[5 + i * 3], a[6 + i * 3]
		r[i + 1] = p * b[1] + q * b[2] + s * b[3] + a[i + 1]
		for j = 0, 2 do
			r[4 + i * 3 + j] = p * b[4 + j] + q * b[7 + j] + s * b[10 + j]
		end
	end
	return setmetatable(r, CF)
end
local function rotate(a, v)
	return v3(a[4] * v.X + a[5] * v.Y + a[6] * v.Z, a[7] * v.X + a[8] * v.Y + a[9] * v.Z, a[10] * v.X + a[11] * v.Y + a[12] * v.Z)
end
CFrame.Angles = function(x, y, z)
	local cx, sx, cy, sy, cz, sz = cos(x or 0), sin(x or 0), cos(y or 0), sin(y or 0), cos(z or 0), sin(z or 0)
	local X = cf(0, 0, 0, 1, 0, 0, 0, cx, -sx, 0, sx, cx)
	local Y = cf(0, 0, 0, cy, 0, sy, 0, 1, 0, -sy, 0, cy)
	local Z = cf(0, 0, 0, cz, -sz, 0, sz, cz, 0, 0, 0, 1)
	return mul(mul(X, Y), Z)
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
CFrame.fromOrientation = function(x, y, z)
	return mul(mul(CFrame.Angles(0, y, 0), CFrame.Angles(x, 0, 0)), CFrame.Angles(0, 0, z))
end
CFrame.fromEulerAnglesYXZ = CFrame.fromOrientation
CFrame.fromAxisAngle = function(axis, t)
	local u = axis.Unit
	local c, s, k = cos(t), sin(t), 1 - cos(t)
	return cf(0, 0, 0, c + u.X * u.X * k, u.X * u.Y * k - u.Z * s, u.X * u.Z * k + u.Y * s,
		u.Y * u.X * k + u.Z * s, c + u.Y * u.Y * k, u.Y * u.Z * k - u.X * s,
		u.Z * u.X * k - u.Y * s, u.Z * u.Y * k + u.X * s, c + u.Z * u.Z * k)
end
local CFM = {
	Inverse = function(a)
		local t = cf(0, 0, 0, a[4], a[7], a[10], a[5], a[8], a[11], a[6], a[9], a[12])
		local p = rotate(t, v3(a[1], a[2], a[3]))
		t[1], t[2], t[3] = -p.X, -p.Y, -p.Z
		return t
	end,
	ToOrientation = function(a)
		local x = math.asin(math.clamp(-a[9], -1, 1))
		return x, math.atan2(a[6], a[12]), math.atan2(a[7], a[8])
	end,
	ToEulerAnglesXYZ = function(a)
		return math.atan2(-a[9], a[12]), math.asin(math.clamp(a[6], -1, 1)), math.atan2(-a[5], a[4])
	end,
	GetComponents = function(a) return table.unpack(a, 1, 12) end,
}
CFM.ToEulerAnglesYXZ = CFM.ToOrientation
CFM.PointToWorldSpace = function(a, v) return rotate(a, v) + v3(a[1], a[2], a[3]) end
CFM.VectorToWorldSpace = rotate
CFM.ToObjectSpace = function(a, b) return mul(CFM.Inverse(a), b) end
CFM.ToWorldSpace = mul
CFM.PointToObjectSpace = function(a, v) return CFM.PointToWorldSpace(CFM.Inverse(a), v) end
CFM.VectorToObjectSpace = function(a, v) return rotate(CFM.Inverse(a), v) end
CFM.Orthonormalize = function(a)
	local back = v3(a[6], a[9], a[12]).Unit
	local up = v3(a[5], a[8], a[11])
	local right = up:Cross(back).Unit
	return fromAxes(v3(a[1], a[2], a[3]), right, back:Cross(right), back)
end
CFM.Lerp = function(a, b, t)
	local p = v3(a[1], a[2], a[3]):Lerp(v3(b[1], b[2], b[3]), t)
	local look = v3(-a[6], -a[9], -a[12]):Lerp(v3(-b[6], -b[9], -b[12]), t)
	local up = v3(a[5], a[8], a[11]):Lerp(v3(b[5], b[8], b[11]), t)
	return CFrame.lookAt(p, p + look, up)
end
CFM.FuzzyEq = function(a, b, e)
	for i = 1, 12 do
		if math.abs(a[i] - b[i]) > (e or 1e-5) then return false end
	end
	return true
end
CF.__index = function(a, k)
	if k == "Position" or k == "p" then return v3(a[1], a[2], a[3])
	elseif k == "X" then return a[1] elseif k == "Y" then return a[2] elseif k == "Z" then return a[3]
	elseif k == "LookVector" then return v3(-a[6], -a[9], -a[12])
	elseif k == "RightVector" or k == "XVector" then return v3(a[4], a[7], a[10])
	elseif k == "UpVector" or k == "YVector" then return v3(a[5], a[8], a[11])
	elseif k == "ZVector" then return v3(a[6], a[9], a[12])
	elseif k == "Rotation" then return cf(0, 0, 0, table.unpack(a, 4, 12)) end
	return CFM[k] or error("CFrame no tiene " .. tostring(k), 2)
end
CF.__mul = function(a, b)
	return if getmetatable(b) == V3 then CFM.PointToWorldSpace(a, b) else mul(a, b)
end
CF.__add = function(a, v) return cf(a[1] + v.X, a[2] + v.Y, a[3] + v.Z, table.unpack(a, 4, 12)) end
CF.__sub = function(a, v) return cf(a[1] - v.X, a[2] - v.Y, a[3] - v.Z, table.unpack(a, 4, 12)) end
CF.__eq = function(a, b)
	for i = 1, 12 do
		if a[i] ~= b[i] then return false end
	end
	return true
end

local V2 = class("Vector2")
Vector2 = { new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end }
V2.__index = function(v, k)
	if k == "Magnitude" then return sqrt(v.X * v.X + v.Y * v.Y)
	elseif k == "Unit" then local m = sqrt(v.X * v.X + v.Y * v.Y) return Vector2.new(v.X / m, v.Y / m) end
	return nil
end
V2.__add = function(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end
V2.__sub = function(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end
V2.__mul = function(a, b) return if realType(b) == "number" then Vector2.new(a.X * b, a.Y * b) else Vector2.new(a.X * b.X, a.Y * b.Y) end
V2.__div = function(a, b) return if realType(b) == "number" then Vector2.new(a.X / b, a.Y / b) else Vector2.new(a.X / b.X, a.Y / b.Y) end
V2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
Vector2.zero, Vector2.one = Vector2.new(0, 0), Vector2.new(1, 1)
local UD, UD2 = class("UDim"), class("UDim2")
UDim = { new = function(s, o) return setmetatable({ Scale = s or 0, Offset = o or 0 }, UD) end }
UD.__eq = function(a, b) return a.Scale == b.Scale and a.Offset == b.Offset end
UDim2 = { new = function(a, b, c, d)
	if realType(a) == "table" then return setmetatable({ X = a, Y = b }, UD2) end
	return setmetatable({ X = UDim.new(a, b), Y = UDim.new(c, d) }, UD2)
end }
UD2.__index = function(u, k) return if k == "Width" then u.X elseif k == "Height" then u.Y else nil end
UD2.__add = function(a, b) return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end
UD2.__sub = function(a, b) return UDim2.new(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset) end
UD2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
UDim2.fromOffset = function(x, y) return UDim2.new(0, x, 0, y) end
UDim2.fromScale = function(x, y) return UDim2.new(x, 0, y, 0) end
local C3 = class("Color3")
Color3 = { new = function(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3) end }
C3.__index = {
	Lerp = function(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end,
	ToHSV = function(c)
		local hi, lo = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
		local d = hi - lo
		if d == 0 then return 0, 0, hi end
		local h = if hi == c.R then ((c.G - c.B) / d) % 6 elseif hi == c.G then (c.B - c.R) / d + 2 else (c.R - c.G) / d + 4
		return h / 6, d / hi, hi
	end,
	ToHex = function(c) return string.format("%02x%02x%02x", c.R * 255, c.G * 255, c.B * 255) end,
}
C3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
Color3.fromRGB = function(r, g, b) return Color3.new(r / 255, g / 255, b / 255) end
Color3.fromHSV = function(h, s, v) return Color3.new(v, v * (1 - s), h) end
Color3.fromHex = function(h) h = h:gsub("#", "") return Color3.fromRGB(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)) end
local function plain(name) return { new = function(...) return setmetatable({ ... }, class(name)) end } end
ColorSequence, ColorSequenceKeypoint, NumberSequence, NumberSequenceKeypoint = plain("ColorSequence"), plain("ColorSequenceKeypoint"), plain("NumberSequence"), plain("NumberSequenceKeypoint")
NumberRange, Rect, TweenInfo, Font, BrickColor, PhysicalProperties = plain("NumberRange"), plain("Rect"), plain("TweenInfo"), plain("Font"), plain("BrickColor"), plain("PhysicalProperties")
RaycastParams = { new = function() return {} end }
OverlapParams = RaycastParams
Region3 = plain("Region3")
local realDebug = debug
debug = setmetatable({ profilebegin = function() end, profileend = function() end }, { __index = realDebug })
-- La cuarta entrega de Efectos (FxFondo) usa un azar propio.
Random = {
	new = function(seed)
		local r = {}
		function r:NextNumber(a, b)
			local t = math.random()
			return if a then a + (b - a) * t else t
		end
		function r:NextInteger(a, b) return math.random(a, b) end
		function r:NextUnitVector() return Vector3.new(0, 1, 0) end
		function r:Clone() return Random.new(seed) end
		return r
	end,
}
DateTime = { now = function() return { UnixTimestampMillis = 0, UnixTimestamp = 0 } end }

local ENUM = class("EnumItem")
ENUM.__index = { }
Enum = setmetatable({}, { __index = function(enum, kind)
	local list = setmetatable({}, { __index = function(t, name)
		local item = setmetatable({ Name = name, EnumType = kind, Value = 0 }, ENUM)
		rawset(t, name, item)
		return item
	end })
	rawset(enum, kind, list)
	return list
end })

function typeof(value)
	local mt = getmetatable(value)
	if realType(value) == "table" and realType(mt) == "table" and rawget(mt, "__type") then
		return rawget(mt, "__type")
	end
	return realTypeof(value)
end
-- En Roblox estos valores son userdata: type() no dice «table».
function type(value)
	local t = typeof(value)
	return if t == realTypeof(value) then realType(value) else "userdata"
end

------------------------------------------------------------------ RELOJ Y TAREAS
RELOJ = 100
local realOs = os
os = setmetatable({ clock = function() return RELOJ end, time = function() return floor(1.7e9 + RELOJ) end }, { __index = realOs })
time = os.clock
tick = os.clock
local queue = {}
local function run(f, ...)
	local co = if realType(f) == "thread" then f else coroutine.create(f)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		error(debug.traceback(co, tostring(err)), 0)
	end
	return co
end
task = {
	spawn = run,
	defer = function(f, ...) table.insert(queue, { RELOJ, f, table.pack(...) }) end,
	delay = function(t, f, ...)
		local item = { RELOJ + (t or 0), f, table.pack(...) }
		table.insert(queue, item)
		return item
	end,
	cancel = function(item)
		local at = table.find(queue, item)
		if at then table.remove(queue, at) end
	end,
	wait = function(t)
		if coroutine.isyieldable() then
			-- Como en Roblox: por poco que se pida, no vuelve hasta el fotograma siguiente.
			table.insert(queue, { RELOJ + (t or 0), coroutine.running(), table.pack(t or 0), (FOTOGRAMAS or 0) + 1 })
			return coroutine.yield()
		end
		return t or 0
	end,
}
wait, delay, spawn = task.wait, task.delay, task.spawn
local function tasks()
	for _ = 1, 30 do
		local due, rest = {}, {}
		for _, item in queue do
			table.insert(if item[1] <= RELOJ + 1e-9 and (item[4] or 0) <= (FOTOGRAMAS or 0) then due else rest, item)
		end
		if #due == 0 then return end
		queue = rest
		for _, item in due do
			run(item[2], table.unpack(item[3], 1, item[3].n))
		end
	end
end
function PENDIENTES() return #queue end

------------------------------------------------------------------ SEÑALES
CONEXIONES = 0
local function newSignal(name)
	local signal = setmetatable({ handlers = {}, name = name }, { __type = "RBXScriptSignal" })
	function signal:Connect(fn)
		assert(realType(fn) == "function", "Connect sin función en " .. tostring(name))
		CONEXIONES += 1
		local entry = { fn = fn }
		table.insert(signal.handlers, entry)
		local c = setmetatable({ Connected = true }, { __type = "RBXScriptConnection" })
		function c.Disconnect()
			if c.Connected then
				c.Connected = false
				CONEXIONES -= 1
				table.remove(signal.handlers, table.find(signal.handlers, entry))
			end
		end
		return c
	end
	function signal:Once(fn)
		local c
		c = signal:Connect(function(...)
			c.Disconnect()
			fn(...)
		end)
		return c
	end
	function signal:Wait()
		local co = coroutine.running()
		signal:Once(function(...) run(co, ...) end)
		return coroutine.yield()
	end
	function signal:Fire(...)
		for _, entry in table.clone(signal.handlers) do
			run(entry.fn, ...)
		end
	end
	function signal:Destroy()
		for _ in signal.handlers do CONEXIONES -= 1 end
		signal.handlers = {}
	end
	return signal
end
SENAL = newSignal

------------------------------------------------------------------ INSTANCIAS
local GUI = { "GuiBase2d", "GuiObject" }
local PARENTS = {
	Frame = GUI, TextLabel = GUI, ImageLabel = GUI, ScrollingFrame = GUI, ViewportFrame = GUI, CanvasGroup = GUI, TextBox = GUI,
	TextButton = { "GuiBase2d", "GuiObject", "GuiButton" }, ImageButton = { "GuiBase2d", "GuiObject", "GuiButton" },
	ScreenGui = { "GuiBase2d", "LayerCollector" }, BillboardGui = { "GuiBase2d", "LayerCollector" }, SurfaceGui = { "GuiBase2d", "LayerCollector" },
	Part = { "BasePart", "PVInstance" }, MeshPart = { "BasePart", "PVInstance" }, WedgePart = { "BasePart", "PVInstance" }, UnionOperation = { "BasePart", "PVInstance" }, Seat = { "BasePart", "PVInstance" },
	Model = { "PVInstance" }, Tool = { "BackpackItem", "Model", "PVInstance" }, Workspace = { "Model" }, PointLight = { "Light" }, SpotLight = { "Light" }, SurfaceLight = { "Light" },
	Motor6D = { "JointInstance" }, Weld = { "JointInstance" }, AnimationConstraint = { "Constraint" }, ColorCorrectionEffect = { "PostEffect" }, RemoteEvent = { "BaseRemoteEvent" },
}
local EVENTS = {}
for name in string.gmatch("Activated MouseEnter MouseLeave MouseButton1Down MouseButton1Up MouseButton1Click MouseButton2Click SelectionGained SelectionLost InputBegan InputEnded InputChanged Changed OnClientEvent OnServerEvent Event ChildAdded ChildRemoved DescendantAdded DescendantRemoving AncestryChanged CharacterAdded CharacterRemoving Pressed Released StateChanged Destroying Died PlayerAdded PlayerRemoving RenderStepped Stepped Heartbeat PreSimulation PreRender PostSimulation PreAnimation Completed Touched Ended Triggered PromptShown PromptHidden PromptTriggered WindowFocusReleased WindowFocused GamepadDisconnected GamepadConnected TextBoxFocused TextBoxFocusReleased MenuOpened MenuClosed LastInputTypeChanged JumpRequest Equipped Unequipped FocusLost TouchTap Landed Stopped TouchMoved TouchStarted TouchEnded", "%S+") do
	EVENTS[name] = true
end
local I = { __type = "Instance" }
local byClass = {}
CREADAS, VIVAS = 0, 0
local function isPart(className) return PARENTS[className] ~= nil and table.find(PARENTS[className], "BasePart") ~= nil end
local DEFAULT = {
	part = { Size = v3(4, 1.2, 2), Transparency = 0, LocalTransparencyModifier = 0, Anchored = false, CanCollide = true, CanTouch = true, CanQuery = true, CastShadow = true, Massless = false,
		Color = Color3.new(0.6, 0.6, 0.6), AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero, PivotOffset = CFrame.identity },
	gui = { Visible = true, Size = UDim2.new(0, 0, 0, 0), Position = UDim2.new(0, 0, 0, 0), AnchorPoint = Vector2.zero, ZIndex = 1, BackgroundTransparency = 0, Rotation = 0, LayoutOrder = 0, Active = false,
		Interactable = true, Selectable = false, ClipsDescendants = false, BackgroundColor3 = Color3.new(1, 1, 1), AutomaticSize = Enum.AutomaticSize.None },
}
local CLASS = {
	ScreenGui = { Enabled = true, DisplayOrder = 0, ResetOnSpawn = true, IgnoreGuiInset = false }, BillboardGui = { Enabled = true, StudsOffset = Vector3.zero, StudsOffsetWorldSpace = Vector3.zero, Size = UDim2.new(0, 0, 0, 0), SizeOffset = Vector2.zero },
	SurfaceGui = { Enabled = true }, TextLabel = { Text = "Label", TextSize = 14, TextTransparency = 0, TextStrokeTransparency = 1, TextScaled = false, RichText = false, TextWrapped = false, TextColor3 = Color3.new() },
	TextButton = { Text = "Button", TextSize = 14, TextTransparency = 0, TextStrokeTransparency = 1, TextScaled = false, Selectable = true, AutoButtonColor = true, TextColor3 = Color3.new() },
	ImageButton = { Selectable = true, Image = "", ImageTransparency = 0 }, ImageLabel = { Image = "", ImageTransparency = 0 }, UIScale = { Scale = 1 }, UIStroke = { Thickness = 1, Transparency = 0, Enabled = true, Color = Color3.new() },
	UITextSizeConstraint = { MaxTextSize = 100, MinTextSize = 1 }, UICorner = { CornerRadius = UDim.new(0, 8) }, ScrollingFrame = { CanvasPosition = Vector2.zero, CanvasSize = UDim2.new(0, 0, 2, 0), ScrollBarThickness = 12, AbsoluteCanvasSize = Vector2.zero },
	Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, MoveDirection = Vector3.zero, AutoRotate = true, CameraOffset = Vector3.zero, FloorMaterial = Enum.Material.Plastic, HipHeight = 2, PlatformStand = false, Sit = false },
	Motor6D = { C0 = CFrame.identity, C1 = CFrame.identity, Transform = CFrame.identity, Enabled = true }, AnimationConstraint = { Transform = CFrame.identity, Enabled = true }, Weld = { C0 = CFrame.identity, C1 = CFrame.identity, Enabled = true },
	Attachment = { CFrame = CFrame.identity, Visible = false }, Camera = { CFrame = CFrame.identity, Focus = CFrame.identity, FieldOfView = 70, ViewportSize = Vector2.new(1280, 720), CameraType = Enum.CameraType.Custom },
	Highlight = { FillTransparency = 0.5, OutlineTransparency = 0, Enabled = true, FillColor = Color3.new(1, 0, 0), OutlineColor = Color3.new(1, 1, 1) }, Beam = { Enabled = true }, Trail = { Enabled = true }, ParticleEmitter = { Enabled = true, Rate = 20 },
	ProximityPrompt = { Enabled = true, HoldDuration = 0, MaxActivationDistance = 10, RequiresLineOfSight = true, ClickablePrompt = true, ActionText = "Interact", ObjectText = "", KeyboardKeyCode = Enum.KeyCode.E, GamepadKeyCode = Enum.KeyCode.ButtonX },
	PointLight = { Brightness = 1, Range = 8, Enabled = true }, Player = { UserId = 1, CameraMinZoomDistance = 0.5, CameraMaxZoomDistance = 128 }, Sound = { Volume = 0.5, Playing = false }, InputAction = { Enabled = true }, InputContext = { Enabled = true },
}
local NIL_OK = { Adornee = true, Parent = true, PrimaryPart = true, Part0 = true, Part1 = true, Attachment0 = true, Attachment1 = true, Character = true, CurrentCamera = true, SelectedObject = true, CameraSubject = true, NextSelectionUp = true, NextSelectionDown = true, NextSelectionLeft = true, NextSelectionRight = true, KeyCode = true, OnClientInvoke = true, OnServerInvoke = true, Value = true, Text = true, Image = true, Font = true, Material = true, UIAspectRatioConstraint = true, AbsoluteWindowSize = true, Shape = true, SizeConstraint = true, TextTruncate = true, MeshId = true }

local function create(className, name)
	CREADAS += 1
	local o = { __class = className, __props = { Name = name or className, ClassName = className }, __children = {}, __attributes = {}, __events = {}, __changed = {}, __attr = {}, __tags = {} }
	local function put(list) for k, v in list or {} do o.__props[k] = v end end
	if isPart(className) then
		put(DEFAULT.part)
		o.__props.CFrame = CFrame.identity
	elseif PARENTS[className] and table.find(PARENTS[className], "GuiObject") then
		put(DEFAULT.gui)
	end
	put(CLASS[className])
	if className == "ParticleEmitter" then
		o.__props.Emitidas = 0
	end
	return setmetatable(o, I)
end
Instance = { new = function(className, parent)
	local o = create(className)
	if parent then o.Parent = parent end
	return o
end }

local function fire(o, event, ...)
	local s = o.__events[event]
	if s then s:Fire(...) end
end
local function changed(o, key)
	local s = o.__changed[key]
	if s then s:Fire() end
end
local method = {}
I.__index = function(o, key)
	local m = method[key]
	if m then return m end
	local props = rawget(o, "__props")
	local value = props[key]
	if value ~= nil then return value end
	if EVENTS[key] then
		local s = o.__events[key]
		if not s then
			s = newSignal(key)
			o.__events[key] = s
		end
		return s
	end
	if isPart(o.__class) then
		if key == "Position" then return props.CFrame.Position
		elseif key == "ExtentsCFrame" then return props.CFrame
		elseif key == "ExtentsSize" then return props.Size
		elseif key == "AssemblyRootPart" then return o end
	elseif o.__class == "Attachment" then
		local parent = props.Parent
		local world = if parent and isPart(parent.__class) then parent.CFrame * props.CFrame else props.CFrame
		if key == "WorldCFrame" then return world elseif key == "WorldPosition" then return world.Position elseif key == "Position" then return props.CFrame.Position end
	end
	if key == "AbsoluteSize" or key == "AbsolutePosition" then
		return if MEDIDA then MEDIDA(o, key) else Vector2.zero
	elseif key == "TextBounds" then
		return Vector2.new(#(props.Text or "") * (props.TextSize or 14) * 0.52, props.TextSize or 14)
	end
	for _, child in o.__children do
		if child.__props.Name == key then return child end
	end
	if NIL_OK[key] then return nil end
	return error(o.__class .. " «" .. tostring(props.Name) .. "» no tiene " .. tostring(key), 2)
end
-- Lo que Roblox no deja escribir a un LocalScript, tampoco aquí. Las pruebas usan PON(objeto, propiedad, valor).
local VETADAS = {}
for clase, props in PERMISOS do
	for prop, pide in props do
		VETADAS[prop] = VETADAS[prop] or {}
		VETADAS[prop][clase] = pide
	end
end
local function prohibe(o, key)
	for clase, pide in VETADAS[key] or {} do
		if o.__class == clase or method.IsA(o, clase) then
			error("The current thread cannot set '" .. key .. "' (lacking capability " .. pide .. ")", 3)
		end
	end
end
function PON(o, key, value)
	rawget(o, "__props")[key] = value
	changed(o, key)
end
I.__newindex = function(o, key, value)
	prohibe(o, key)
	local props = rawget(o, "__props")
	if props.Destruida and key ~= "Parent" and not RELAJADO then
		-- En Roblox se puede escribir en algo destruido; aquí se cuenta porque suele ser trabajo inútil.
		ESCRITURAS_MUERTAS = (ESCRITURAS_MUERTAS or 0) + 1
	end
	if key == "Parent" then
		if props.Destruida and value ~= nil then
			error("El Parent de " .. props.Name .. " está bloqueado", 2)
		end
		local old = props.Parent
		if old == value then return end
		if old then
			table.remove(old.__children, table.find(old.__children, o))
			fire(old, "ChildRemoved", o)
		end
		props.Parent = value
		if value then
			table.insert(value.__children, o)
			fire(value, "ChildAdded", o)
			local up = value
			while up do
				fire(up, "DescendantAdded", o)
				up = up.__props.Parent
			end
		end
		changed(o, "Parent")
		fire(o, "AncestryChanged", o, value)
		return
	end
	if isPart(o.__class) and (key == "Position") then
		props.CFrame = value - Vector3.zero == value and (props.CFrame.Rotation + value)
		return
	elseif o.__class == "Attachment" and key == "Position" then
		props.CFrame = props.CFrame.Rotation + value
		return
	elseif o.__class == "Attachment" and key == "WorldPosition" then
		local parent = props.Parent
		props.CFrame = if parent and isPart(parent.__class) then parent.CFrame:Inverse() * CFrame.new(value) else CFrame.new(value) -- el terreno está en el origen
		return
	end
	local mala = value ~= value
	if realType(value) == "table" and getmetatable(value) == CF then
		mala = false
		for i = 1, 12 do mala = mala or value[i] ~= value[i] end
	end
	if mala then error(props.Name .. "." .. key .. " = NaN", 2) end
	if key == "CFrame" and isPart(o.__class) then
		for i = 1, 12 do
			if value[i] ~= value[i] then error(props.Name .. ".CFrame con NaN", 2) end
		end
	elseif key == "AssemblyLinearVelocity" and (value.X ~= value.X or value.Y ~= value.Y or value.Z ~= value.Z) then
		error("velocidad NaN", 2)
	end
	local before = props[key]
	props[key] = value
	if before ~= value then changed(o, key) end
end
I.__tostring = function(o) return o.__props.Name end

function method.GetPropertyChangedSignal(o, key)
	o.__changed[key] = o.__changed[key] or newSignal(key)
	return o.__changed[key]
end
function method.GetAttributeChangedSignal(o, key)
	o.__attr[key] = o.__attr[key] or newSignal(key)
	return o.__attr[key]
end
function method.GetAttribute(o, key) return o.__attributes[key] end
function method.GetAttributes(o) return table.clone(o.__attributes) end
function method.SetAttribute(o, key, value)
	local before = o.__attributes[key]
	o.__attributes[key] = value
	if before ~= value and o.__attr[key] then o.__attr[key]:Fire() end
end
function method.IsA(o, name)
	return name == "Instance" or o.__class == name or (PARENTS[o.__class] ~= nil and table.find(PARENTS[o.__class], name) ~= nil)
end
function method.GetChildren(o) return table.clone(o.__children) end
function method.GetDescendants(o)
	local out = {}
	local function walk(x)
		for _, c in x.__children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(o)
	return out
end
function method.FindFirstChild(o, name, deep)
	for _, c in (if deep then o:GetDescendants() else o.__children) do
		if c.__props.Name == name then return c end
	end
	return nil
end
function method.WaitForChild(o, name, timeout)
	local found = o:FindFirstChild(name)
	if not found and not timeout then error("WaitForChild para siempre: " .. o:GetFullName() .. "." .. name, 2) end
	return found
end
function method.FindFirstChildOfClass(o, name)
	for _, c in o.__children do
		if c.__class == name then return c end
	end
	return nil
end
function method.FindFirstChildWhichIsA(o, name, deep)
	for _, c in (if deep then o:GetDescendants() else o.__children) do
		if c:IsA(name) then return c end
	end
	return nil
end
function method.FindFirstAncestor(o, name)
	local up = o.__props.Parent
	while up and up.__props.Name ~= name do up = up.__props.Parent end
	return up
end
function method.FindFirstAncestorOfClass(o, name)
	local up = o.__props.Parent
	while up and up.__class ~= name do up = up.__props.Parent end
	return up
end
function method.FindFirstAncestorWhichIsA(o, name)
	local up = o.__props.Parent
	while up and not up:IsA(name) do up = up.__props.Parent end
	return up
end
function method.IsDescendantOf(o, other)
	local up = o.__props.Parent
	while up do
		if up == other then return true end
		up = up.__props.Parent
	end
	return false
end
TAGS = setmetatable({}, { __index = function(t, k) local s = {} rawset(t, k, s) return s end })
local tagSignals = {}
local function tagSignal(kind, tag)
	local key = kind .. tag
	tagSignals[key] = tagSignals[key] or newSignal(key)
	return tagSignals[key]
end
function method.IsAncestorOf(o, other) return other:IsDescendantOf(o) end
function method.GetFullName(o) return (if o.__props.Parent then o.__props.Parent:GetFullName() .. "." else "") .. o.__props.Name end
function method.Destroy(o)
	if o.__props.Destruida then return end
	fire(o, "Destroying")
	o.Parent = nil
	for _, c in table.clone(o.__children) do c:Destroy() end
	o.__props.Destruida = true
	for _, group in { o.__events, o.__changed, o.__attr } do
		for _, s in group do s:Destroy() end
	end
	for tag in o.__tags do
		TAGS[tag][o] = nil
		tagSignal("-", tag):Fire(o)
	end
end
method.Remove = method.Destroy
function method.ClearAllChildren(o) for _, c in table.clone(o.__children) do c:Destroy() end end
function method.Clone(o)
	local map = {}
	local function copy(x)
		local n = create(x.__class)
		map[x] = n
		for k, v in x.__props do
			if k ~= "Parent" and k ~= "Destruida" then rawset(n.__props, k, v) end
		end
		for k, v in x.__attributes do n.__attributes[k] = v end
		for tag in x.__tags do n:AddTag(tag) end
		for _, c in x.__children do copy(c).Parent = n end
		return n
	end
	local n = copy(o)
	for _, x in map do
		for k, v in x.__props do
			if k ~= "Parent" and map[v] then rawset(x.__props, k, map[v]) end
		end
	end
	return n
end
function method.AddTag(o, tag) o.__tags[tag] = true TAGS[tag][o] = true tagSignal("+", tag):Fire(o) end
function method.RemoveTag(o, tag) o.__tags[tag] = nil TAGS[tag][o] = nil tagSignal("-", tag):Fire(o) end
function method.HasTag(o, tag) return o.__tags[tag] == true end
function method.GetTags(o) local out = {} for t in o.__tags do table.insert(out, t) end return out end
-- Modelos
function method.GetPivot(o)
	if isPart(o.__class) then return o.CFrame * o.PivotOffset end
	local p = rawget(o, "__props").PrimaryPart
	if p then return p.CFrame * p.PivotOffset end
	for _, d in o:GetDescendants() do
		if d:IsA("BasePart") then return d.CFrame end
	end
	return CFrame.identity
end
-- Las piezas sin anclar van unidas (Motor6D y soldaduras): se mueven igual que el resto.
function method.PivotTo(o, target)
	if isPart(o.__class) then
		o.CFrame = target * o.PivotOffset:Inverse()
		return
	end
	local move = target * o:GetPivot():Inverse()
	for _, d in o:GetDescendants() do
		-- Como el motor: los giros se rehacen, no se acumula el error de cada movimiento.
		if d:IsA("BasePart") then rawset(d.__props, "CFrame", CFM.Orthonormalize(move * d.CFrame)) end
	end
end
function method.GetBoundingBox(o)
	local lo, hi = v3(math.huge, math.huge, math.huge), v3(-math.huge, -math.huge, -math.huge)
	for _, d in o:GetDescendants() do
		if d:IsA("BasePart") then
			lo, hi = lo:Min(d.Position - d.Size * 0.5), hi:Max(d.Position + d.Size * 0.5)
		end
	end
	return CFrame.new((lo + hi) * 0.5), hi - lo
end
function method.GetExtentsSize(o) local _, s = o:GetBoundingBox() return s end
function method.ScaleTo() end
function method.GetTouchingParts() return {} end
function method.SetNetworkOwner() end
function method.ApplyImpulse(o, v) o.AssemblyLinearVelocity += v end
function method.Emit(o, n) o.Emitidas += n PARTICULAS = (PARTICULAS or 0) + n end
function method.Clear() end
function method.Play(o) o.Playing = true end
function method.Stop(o) o.Playing = false end
function method.GetPlayingAnimationTracks() return {} end
-- Humanoide
function method.EquipTool(o, tool)
	local character = o.Parent
	for _, c in character:GetChildren() do
		if c.__class == "Tool" and c ~= tool then c.Parent = JUGADOR:FindFirstChild("Backpack") end
	end
	tool.Parent = character
	local handle, hand = tool:FindFirstChild("Handle"), character:FindFirstChild("RightHand")
	if handle and hand then
		-- La herramienta va en la mano: el doble recoloca todas sus piezas.
		local move = hand.CFrame * handle.CFrame:Inverse()
		for _, d in tool:GetDescendants() do
			if d:IsA("BasePart") then d.CFrame = move * d.CFrame end
		end
	end
end
function method.UnequipTools(o)
	for _, c in o.Parent:GetChildren() do
		if c.__class == "Tool" then c.Parent = JUGADOR:FindFirstChild("Backpack") end
	end
end
function method.GetState() return Enum.HumanoidStateType.Running end
function method.ChangeState() end
function method.SetStateEnabled() end
function method.GetStateEnabled() return true end
function method.Move() end
function method.MoveTo() end
-- Remotos: el doble de servidor contesta en el acto.
function method.InvokeServer(o, ...)
	local f = o.__props.OnServerInvoke
	if not f then error("nadie contesta a " .. o.Name, 2) end
	return f(JUGADOR, ...)
end
function method.FireServer(o, ...) o.OnServerEvent:Fire(JUGADOR, ...) end
function method.FireClient(o, _, ...) o.OnClientEvent:Fire(...) end
function method.FireAllClients(o, ...) o.OnClientEvent:Fire(...) end
function method.SetMenuEnabled() end
function method.Fire(o, ...) o.Event:Fire(...) end
-- Cámara
function method.WorldToViewportPoint(o, p)
	local l = o.CFrame:PointToObjectSpace(p)
	local h = math.tan(math.rad(o.FieldOfView / 2))
	local size = o.ViewportSize
	local x, y = l.X / (-l.Z * h * size.X / size.Y), l.Y / (-l.Z * h)
	return v3((x + 1) / 2 * size.X, (1 - y) / 2 * size.Y, -l.Z), l.Z < 0 and math.abs(x) <= 1 and math.abs(y) <= 1
end
method.WorldToScreenPoint = method.WorldToViewportPoint
function method.ViewportPointToRay(o, x, y)
	local h = math.tan(math.rad(o.FieldOfView / 2))
	local size = o.ViewportSize
	local dir = v3((x / size.X * 2 - 1) * h * size.X / size.Y, (1 - y / size.Y * 2) * h, -1).Unit
	return { Origin = o.CFrame.Position, Direction = rotate(o.CFrame, dir) }
end
method.ScreenPointToRay = method.ViewportPointToRay

------------------------------------------------------------------ SERVICIOS
game = create("DataModel", "Game")
game.__props.CreatorType = Enum.CreatorType.User
game.__props.CreatorId, game.__props.PlaceId, game.__props.JobId, game.__props.GameId = 777, 1, "", 1
workspace = create("Workspace", "Workspace")
workspace.Parent = game
workspace.__props.StreamingEnabled = true
workspace.__props.Gravity = 196.2
workspace.__props.FallenPartsDestroyHeight = -500
Workspace = workspace
local terrain = create("Terrain", "Terrain")
terrain.Parent = workspace
local camera = create("Camera", "Camera")
camera.Parent = workspace
workspace.CurrentCamera = camera
-- Como en Roblox: cuentan las piezas con CanQuery o, con RespectCanCollide, las que chocan; y nunca la que contiene el origen.
function method.Raycast(_, origin, direction, params)
	local best, hit = 1, nil
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and (if params and params.RespectCanCollide then d.CanCollide else d.CanQuery) and not (params and params.FilterDescendantsInstances and (function()
			local inside = false
			for _, f in params.FilterDescendantsInstances do
				if d == f or d:IsDescendantOf(f) then inside = true end
			end
			return if params.FilterType == Enum.RaycastFilterType.Include then not inside else inside
		end)()) then
			local o, v = d.CFrame:PointToObjectSpace(origin), rotate(d.CFrame:Inverse(), direction)
			local near, far = 0, best
			local s = d.Size * 0.5
			if d.__props.Shape == Enum.PartType.Cylinder then s = v3(s.X, s.Y * 0.98, s.Z * 0.98) end
			for _, k in { "X", "Y", "Z" } do
				if math.abs(v[k]) < 1e-9 then
					if math.abs(o[k]) > s[k] then near = 2 end
				else
					local a, b = (-s[k] - o[k]) / v[k], (s[k] - o[k]) / v[k]
					near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
				end
			end
			if near > 0 and near <= far and near < best then
				best, hit = near, d
			end
		end
	end
	if hit then
		return { Instance = hit, Position = origin + direction * best, Normal = Vector3.yAxis, Distance = direction.Magnitude * best, Material = hit.__props.Material }
	end
	return nil
end
function method.GetPartBoundsInBox() return {} end
function method.GetPartBoundsInRadius() return {} end

local services = {}
local function service(name, props)
	local s = create(name, name)
	for k, v in props or {} do s.__props[k] = v end
	s.Parent = game
	services[name] = s
	return s
end
function method.GetService(_, name) return services[name] or service(name) end
function method.IsLoaded() return true end
services.Workspace = workspace
service("ReplicatedStorage") service("ServerScriptService") service("ServerStorage") service("StarterPlayer") service("Lighting") service("SoundService") service("Debris") service("HttpService")
local Players = service("Players")
local GuiS = service("GuiService", { ReducedMotionEnabled = false, MenuIsOpen = false, TouchControlsEnabled = true })
function method.GetGuiInset() return Vector2.new(0, 58), Vector2.zero end
local Input = service("UserInputService", { PreferredInput = Enum.PreferredInput.KeyboardAndMouse, KeyboardEnabled = true, TouchEnabled = false, GamepadEnabled = false, MouseEnabled = true, MouseBehavior = Enum.MouseBehavior.Default })
function method.GetFocusedTextBox() return nil end
function method.GetLastInputType() return Enum.UserInputType.Keyboard end
RATON = Vector2.new(640, 360)
function method.GetMouseLocation() return RATON end
function method.IsKeyDown() return false end
PLAYSTATION = false
PULSADOS = {} -- botones del mando que están abajo
function method.IsGamepadButtonDown(_, _pad, key) return PULSADOS[key] == true end
local PS = { ButtonX = "ButtonSquare", ButtonY = "ButtonTriangle", ButtonA = "ButtonCross", ButtonB = "ButtonCircle", ButtonL2 = "ButtonL2", ButtonR2 = "ButtonR2", ButtonL1 = "ButtonL1", ButtonR1 = "ButtonR1" }
function method.GetStringForKeyCode(_, key) return if PLAYSTATION and PS[key.Name] then PS[key.Name] elseif #key.Name == 1 then key.Name else "" end
function method.IsVibrationSupported() return true end
service("HapticService") service("VRService", { VREnabled = false })
function method.IsMotorSupported() return true end
function method.SetMotor() end
local Tween = service("TweenService")
TWEENS = 0
function method.Create(_, object, info, goals)
	local t = create("Tween")
	t.__props.PlaybackState = Enum.PlaybackState.Begin
	t.__props.Instance = object
	t.__play = function()
		TWEENS += 1
		local from = {}
		for k in goals do from[k] = object[k] end
		local start, seconds, stopped = RELOJ + (info[6] or 0), math.max(info[1] or 1, 1e-3), false
		t.__cancel = function() stopped = true end
		local function step()
			if stopped or object.__props.Destruida then
				TWEENS -= 1
				return
			end
			local u = math.clamp((RELOJ - start) / seconds, 0, 1)
			for k, goal in goals do
				local a = from[k]
				if realType(goal) == "number" then object[k] = a + (goal - a) * u
				elseif u >= 1 then object[k] = goal
				elseif typeof(goal) == "CFrame" or typeof(goal) == "Color3" or typeof(goal) == "Vector3" then object[k] = a:Lerp(goal, u) end
			end
			if u >= 1 then
				TWEENS -= 1
				t.__props.PlaybackState = Enum.PlaybackState.Completed
				t.Completed:Fire(Enum.PlaybackState.Completed)
			else
				task.delay(1 / 60, step)
			end
		end
		step()
	end
	return t
end
do
	local play, stop = method.Play, method.Stop
	method.Play = function(o) if o.__class == "Tween" then o.__play() else play(o) end end
	method.Cancel = function(o) if o.__cancel then o.__cancel() end end
	method.Stop = function(o) if o.__class == "Tween" then method.Cancel(o) else stop(o) end end
end
function method.AddItem(_, object, seconds)
	task.delay(seconds or 10, function() object:Destroy() end)
end
local Text = service("TextService")
function method.GetTextSize(_, text, size) return Vector2.new(#text * size * 0.52, size) end
local Tags = service("CollectionService")
function method.GetTagged(_, tag) local out = {} for o in TAGS[tag] do table.insert(out, o) end return out end
function method.GetInstanceAddedSignal(_, tag) return tagSignal("+", tag) end
function method.GetInstanceRemovedSignal(_, tag) return tagSignal("-", tag) end
local Run = service("RunService")
STUDIO = true
function method.IsStudio() return STUDIO end
function method.IsClient() return true end
function method.IsServer() return false end
function method.IsRunning() return true end
BINDS = {}
function method.BindToRenderStep(_, name, priority, fn)
	assert(not BINDS[name], "BindToRenderStep repetido: " .. name)
	BINDS[name] = { priority = priority, fn = fn }
end
function method.UnbindFromRenderStep(_, name) assert(BINDS[name], "Unbind sin Bind: " .. name) BINDS[name] = nil end
Enum.RenderPriority = { Camera = { Value = 200 }, Character = { Value = 300 }, First = { Value = 0 }, Input = { Value = 100 }, Last = { Value = 2000 } }
local Context = service("ContextActionService")
function method.BindAction() end
function method.BindActionAtPriority() end
function method.UnbindAction() end
-- Espera a que el mapa haya llegado (MAPA_CARGADO(), si la prueba lo define) o al tope.
function method.RequestStreamAroundAsync(_, _, tope)
	local hasta = RELOJ + (tope or 0)
	while MAPA_CARGADO and not MAPA_CARGADO() and RELOJ < hasta do task.wait() end
end
function method.GetPlayers() return Players:GetChildren() end
function method.GetPlayerFromCharacter(_, c) return if JUGADOR.Character == c then JUGADOR else nil end
function method.GetMouse() return { X = RATON.X, Y = RATON.Y } end

JUGADOR = create("Player", "Prueba")
JUGADOR.Parent = Players
Players.__props.LocalPlayer = JUGADOR
game.__props.Players = Players
create("PlayerGui", "PlayerGui").Parent = JUGADOR
create("Backpack", "Backpack").Parent = JUGADOR

------------------------------------------------------------------ MÓDULOS
AVISOS = {}
function warn(...)
	local parts = {}
	for _, v in { ... } do table.insert(parts, tostring(v)) end
	table.insert(AVISOS, table.concat(parts, " "))
end
local MODULES = {}
SUSTITUTOS = {}
local RS, SP, SS = services.ReplicatedStorage, services.StarterPlayer, services.ServerScriptService
local roots = { shared = { RS, "Shared" }, client = { create("Folder", "StarterPlayerScripts"), "Client" }, server = { SS, "Server" } }
roots.client[1].Parent = SP
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = create("Folder", name)
		f.Parent = parent
	end
	return f
end
for path in SOURCES do
	local parts = string.split(path, "/")
	local at = folder(roots[parts[1]][1], roots[parts[1]][2])
	for i = 2, #parts - 1 do at = folder(at, parts[i]) end
	local m = create("ModuleScript", parts[#parts])
	m.Parent = at
	m.__props.Ruta = path
	MODULES[path] = m
end
MODULO = MODULES
CARGADOS = {}
function require(m)
	local path = m.__props.Ruta
	local done = CARGADOS[path]
	if done ~= nil then return done[1] end
	local result
	if SUSTITUTOS[path] then
		result = SUSTITUTOS[path]
	else
		local chunk, err = loadstring("local script = ... ; " .. SOURCES[path], "=" .. path)
		if not chunk then error("no compila " .. path .. ": " .. tostring(err), 0) end
		result = chunk(m)
	end
	CARGADOS[path] = { result }
	return result
end
function CARGA(path)
	return require(assert(MODULES[path], "no existe " .. path))
end

------------------------------------------------------------------ FOTOGRAMAS
-- Antes de cada fotograma se llama a FISICA(dt), si la prueba la define, y a CAMARA(dt) como el guion de Roblox.
FOTOGRAMAS = 0
function PASO(dt)
	dt = dt or 1 / 60
	RELOJ += dt
	FOTOGRAMAS += 1
	tasks()
	Run.Stepped:Fire(RELOJ, dt)
	if FISICA then FISICA(dt) end
	Run.Heartbeat:Fire(dt)
	local list = {}
	for name, b in BINDS do table.insert(list, { b.priority, name, b.fn }) end
	table.insert(list, { 200, "", CAMARA or function() end })
	table.sort(list, function(a, b) return if a[1] == b[1] then a[2] < b[2] else a[1] < b[1] end)
	for _, item in list do item[3](dt) end
	Run.PreRender:Fire(dt)
	Run.RenderStepped:Fire(dt)
	tasks()
end
function CORRE(seconds, dt, each)
	local stop = RELOJ + seconds
	while RELOJ < stop - 1e-9 do
		PASO(dt)
		if each and each() then return true end
	end
	return false
end

------------------------------------------------------------------ PERSONAJE
-- R15 con el tipo de articulación que se pida: "Motor6D" (los de antes) o "AnimationConstraint" (los de ahora).
function PERSONAJE(kind, at)
	local old = JUGADOR.Character
	if old then old:Destroy() end
	local c = create("Model", "Prueba")
	local function part(name, size, pos)
		local p = create("MeshPart", name)
		p.Size, p.CFrame, p.Parent = size, CFrame.new(pos), c
		p.CanCollide = name == "HumanoidRootPart" or name == "UpperTorso" or name == "Head"
		return p
	end
	local root = part("HumanoidRootPart", v3(2, 2, 1), v3(0, 3, 0))
	root.Transparency = 1
	local parts = {
		LowerTorso = part("LowerTorso", v3(2, 0.4, 1), v3(0, 2.2, 0)), UpperTorso = part("UpperTorso", v3(2, 1.6, 1), v3(0, 3.2, 0)), Head = part("Head", v3(1.2, 1.2, 1.2), v3(0, 4.6, 0)),
		RightUpperArm = part("RightUpperArm", v3(1, 1.2, 1), v3(1.5, 3.4, 0)), RightLowerArm = part("RightLowerArm", v3(1, 1, 1), v3(1.5, 2.6, 0)), RightHand = part("RightHand", v3(1, 0.3, 1), v3(1.5, 2, 0)),
		LeftUpperArm = part("LeftUpperArm", v3(1, 1.2, 1), v3(-1.5, 3.4, 0)), LeftLowerArm = part("LeftLowerArm", v3(1, 1, 1), v3(-1.5, 2.6, 0)), LeftHand = part("LeftHand", v3(1, 0.3, 1), v3(-1.5, 2, 0)),
		RightUpperLeg = part("RightUpperLeg", v3(1, 1.2, 1), v3(0.5, 1.6, 0)), RightLowerLeg = part("RightLowerLeg", v3(1, 1.1, 1), v3(0.5, 0.8, 0)), RightFoot = part("RightFoot", v3(1, 0.3, 1), v3(0.5, 0.15, 0)),
		LeftUpperLeg = part("LeftUpperLeg", v3(1, 1.2, 1), v3(-0.5, 1.6, 0)), LeftLowerLeg = part("LeftLowerLeg", v3(1, 1.1, 1), v3(-0.5, 0.8, 0)), LeftFoot = part("LeftFoot", v3(1, 0.3, 1), v3(-0.5, 0.15, 0)),
		HumanoidRootPart = root,
	}
	c.PrimaryPart = root
	-- { nombre, pieza que lo lleva, la otra, punto }
	for _, j in {
		{ "Root", "LowerTorso", "HumanoidRootPart", v3(0, 2, 0) }, { "Waist", "UpperTorso", "LowerTorso", v3(0, 2.4, 0) }, { "Neck", "Head", "UpperTorso", v3(0, 4, 0) },
		{ "RightShoulder", "RightUpperArm", "UpperTorso", v3(1, 3.8, 0) }, { "LeftShoulder", "LeftUpperArm", "UpperTorso", v3(-1, 3.8, 0) },
		{ "RightElbow", "RightLowerArm", "RightUpperArm", v3(1.5, 2.9, 0) }, { "LeftElbow", "LeftLowerArm", "LeftUpperArm", v3(-1.5, 2.9, 0) },
		{ "RightWrist", "RightHand", "RightLowerArm", v3(1.5, 2.15, 0) }, { "LeftWrist", "LeftHand", "LeftLowerArm", v3(-1.5, 2.15, 0) },
		{ "RightHip", "RightUpperLeg", "LowerTorso", v3(0.5, 2, 0) }, { "LeftHip", "LeftUpperLeg", "LowerTorso", v3(-0.5, 2, 0) },
		{ "RightKnee", "RightLowerLeg", "RightUpperLeg", v3(0.5, 1.2, 0) }, { "LeftKnee", "LeftLowerLeg", "LeftUpperLeg", v3(-0.5, 1.2, 0) },
		{ "RightAnkle", "RightFoot", "RightLowerLeg", v3(0.5, 0.3, 0) }, { "LeftAnkle", "LeftFoot", "LeftLowerLeg", v3(-0.5, 0.3, 0) },
	} do
		local p1, p0 = parts[j[2]], parts[j[3]]
		local world = CFrame.new(j[4])
		local joint = create(kind, j[1])
		if kind == "Motor6D" then
			joint.Part0, joint.Part1, joint.C0, joint.C1 = p0, p1, p0.CFrame:ToObjectSpace(world), p1.CFrame:ToObjectSpace(world)
		else
			local a, b = create("Attachment", j[1] .. "RigAttachment"), create("Attachment", j[1] .. "RigAttachment")
			a.CFrame, b.CFrame, a.Parent, b.Parent = p0.CFrame:ToObjectSpace(world), p1.CFrame:ToObjectSpace(world), p0, p1
			joint.Attachment0, joint.Attachment1 = a, b
		end
		joint.Parent = p1
	end
	local h = create("Humanoid", "Humanoid")
	h.Parent = c
	create("Animator", "Animator").Parent = h
	h.Move = nil
	c:PivotTo((at or CFrame.new(0, 3, 0)))
	c.Parent = workspace
	JUGADOR.Character = c
	JUGADOR.CharacterAdded:Fire(c)
	return c, h, root
end
-- Un taladro con mango y punta, como los de DrillModels.
function TALADRO(id, parent)
	local t = create("Tool", "Taladro " .. id)
	local handle = create("Part", "Handle")
	handle.Size, handle.Parent = v3(0.6, 0.6, 1.4), t
	local tip = create("Part", "Broca")
	tip.Size, tip.CFrame, tip.Parent = v3(0.8, 0.8, 2), CFrame.new(0, 0.63, -1.6), t
	t:SetAttribute("DrillId", id)
	t:SetAttribute("BitTipZ", -2.58)
	t.Parent = parent or JUGADOR:FindFirstChild("Backpack")
	return t
end

------------------------------------------------------------------ COMPROBAR
local good, bad = 0, 0
function ES(name, ok, detail)
	if ok then
		good += 1
	else
		bad += 1
		print("  MAL  " .. name .. (if detail ~= nil then "  ->  " .. tostring(detail) else ""))
	end
end
function CERCA(name, a, b, margin)
	ES(name, math.abs(a - b) <= (margin or 1e-6), string.format("%.4f y se esperaba %.4f", a, b))
end
function RESUMEN()
	print(string.format("%d bien, %d mal", good, bad))
	if bad > 0 then error("suite con fallos", 0) end
end
