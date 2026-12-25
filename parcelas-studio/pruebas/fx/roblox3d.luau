-- Doble de Roblox con geometría de verdad (giros incluidos) para ver modelos y espacios sin Studio.
-- No simula física ni red: sirve para construir con el código real y medir o dibujar lo que sale.
local realType = type
------------------------------------------------------------------ Vector3 / Vector2
local V3mt = {}
local Vector3 = {}
local function V(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __kind = "Vector3" }, V3mt) end
V3mt.__index = function(s, k)
	if k == "Magnitude" then return math.sqrt(s.X * s.X + s.Y * s.Y + s.Z * s.Z) end
	if k == "Unit" then local m = math.sqrt(s.X * s.X + s.Y * s.Y + s.Z * s.Z) return V(s.X / m, s.Y / m, s.Z / m) end
	return V3mt[k]
end
V3mt.__add = function(a, b) return V(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3mt.__sub = function(a, b) return V(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3mt.__unm = function(a) return V(-a.X, -a.Y, -a.Z) end
V3mt.__mul = function(a, b)
	if realType(a) == "number" then return V(a * b.X, a * b.Y, a * b.Z) end
	if realType(b) == "number" then return V(a.X * b, a.Y * b, a.Z * b) end
	return V(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3mt.__div = function(a, b)
	if realType(b) == "number" then return V(a.X / b, a.Y / b, a.Z / b) end
	return V(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
V3mt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3mt.__tostring = function(a) return string.format("%.3f, %.3f, %.3f", a.X, a.Y, a.Z) end
function V3mt:Dot(b) return self.X * b.X + self.Y * b.Y + self.Z * b.Z end
function V3mt:Cross(b) return V(self.Y * b.Z - self.Z * b.Y, self.Z * b.X - self.X * b.Z, self.X * b.Y - self.Y * b.X) end
function V3mt:Lerp(b, t) return self + (b - self) * t end
function V3mt:Abs() return V(math.abs(self.X), math.abs(self.Y), math.abs(self.Z)) end
function V3mt:Max(b) return V(math.max(self.X, b.X), math.max(self.Y, b.Y), math.max(self.Z, b.Z)) end
function V3mt:Min(b) return V(math.min(self.X, b.X), math.min(self.Y, b.Y), math.min(self.Z, b.Z)) end
function V3mt:FuzzyEq(b, e) return (self - b).Magnitude <= (e or 1e-5) end
Vector3.new = V
Vector3.zero, Vector3.one = V(0, 0, 0), V(1, 1, 1)
Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)
local V2mt = {}
local Vector2 = {}
function Vector2.new(x, y) return setmetatable({ X = x or 0, Y = y or 0, __kind = "Vector2" }, V2mt) end
V2mt.__index = function(s, k) if k == "Magnitude" then return math.sqrt(s.X * s.X + s.Y * s.Y) end return V2mt[k] end
V2mt.__add = function(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end
V2mt.__sub = function(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end
V2mt.__mul = function(a, b) if realType(b) == "number" then return Vector2.new(a.X * b, a.Y * b) end return Vector2.new(a.X * b.X, a.Y * b.Y) end
V2mt.__div = function(a, b) if realType(b) == "number" then return Vector2.new(a.X / b, a.Y / b) end return Vector2.new(a.X / b.X, a.Y / b.Y) end
Vector2.zero, Vector2.one = Vector2.new(0, 0), Vector2.new(1, 1)
------------------------------------------------------------------ CFrame (posición + matriz 3x3 por filas)
local CFmt = {}
local CFrame = {}
local function CF(x, y, z, a, b, c, d, e, f, g, h, i)
	return setmetatable({ X = x, Y = y, Z = z, a = a, b = b, c = c, d = d, e = e, f = f, g = g, h = h, i = i, __kind = "CFrame" }, CFmt)
end
CFmt.__index = function(s, k)
	if k == "Position" or k == "p" then return V(s.X, s.Y, s.Z) end
	if k == "LookVector" then return V(-s.c, -s.f, -s.i) end
	if k == "RightVector" or k == "XVector" then return V(s.a, s.d, s.g) end
	if k == "UpVector" or k == "YVector" then return V(s.b, s.e, s.h) end
	if k == "ZVector" then return V(s.c, s.f, s.i) end
	if k == "Rotation" then return CF(0, 0, 0, s.a, s.b, s.c, s.d, s.e, s.f, s.g, s.h, s.i) end
	return CFmt[k]
end
local function rotate(s, v) return V(s.a * v.X + s.b * v.Y + s.c * v.Z, s.d * v.X + s.e * v.Y + s.f * v.Z, s.g * v.X + s.h * v.Y + s.i * v.Z) end
CFmt.__mul = function(s, o)
	if o.__kind == "Vector3" then local r = rotate(s, o) return V(r.X + s.X, r.Y + s.Y, r.Z + s.Z) end
	local p = rotate(s, V(o.X, o.Y, o.Z))
	return CF(p.X + s.X, p.Y + s.Y, p.Z + s.Z,
		s.a * o.a + s.b * o.d + s.c * o.g, s.a * o.b + s.b * o.e + s.c * o.h, s.a * o.c + s.b * o.f + s.c * o.i,
		s.d * o.a + s.e * o.d + s.f * o.g, s.d * o.b + s.e * o.e + s.f * o.h, s.d * o.c + s.e * o.f + s.f * o.i,
		s.g * o.a + s.h * o.d + s.i * o.g, s.g * o.b + s.h * o.e + s.i * o.h, s.g * o.c + s.h * o.f + s.i * o.i)
end
CFmt.__add = function(s, v) return CF(s.X + v.X, s.Y + v.Y, s.Z + v.Z, s.a, s.b, s.c, s.d, s.e, s.f, s.g, s.h, s.i) end
CFmt.__sub = function(s, v) return CF(s.X - v.X, s.Y - v.Y, s.Z - v.Z, s.a, s.b, s.c, s.d, s.e, s.f, s.g, s.h, s.i) end
CFmt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z and a.a == b.a and a.e == b.e and a.i == b.i and a.b == b.b and a.c == b.c end
function CFmt:Inverse()
	local r = CF(0, 0, 0, self.a, self.d, self.g, self.b, self.e, self.h, self.c, self.f, self.i)
	local p = rotate(r, V(-self.X, -self.Y, -self.Z))
	r.X, r.Y, r.Z = p.X, p.Y, p.Z
	return r
end
function CFmt:ToWorldSpace(o) return self * o end
function CFmt:ToObjectSpace(o) return self:Inverse() * o end
function CFmt:PointToWorldSpace(v) return self * v end
function CFmt:PointToObjectSpace(v) return self:Inverse() * v end
function CFmt:VectorToWorldSpace(v) return rotate(self, v) end
function CFmt:VectorToObjectSpace(v) return rotate(self:Inverse(), v) end
function CFmt:GetComponents() return self.X, self.Y, self.Z, self.a, self.b, self.c, self.d, self.e, self.f, self.g, self.h, self.i end
CFmt.components = CFmt.GetComponents
function CFmt:ToEulerAnglesXYZ() return math.atan2(-self.f, self.i), math.asin(math.clamp(self.c, -1, 1)), math.atan2(-self.b, self.a) end
function CFmt:ToOrientation() return math.asin(math.clamp(-self.f, -1, 1)), math.atan2(self.c, self.i), math.atan2(self.d, self.e) end
CFmt.ToEulerAnglesYXZ = CFmt.ToOrientation
function CFmt:Lerp(o, t)
	local p = V(self.X, self.Y, self.Z):Lerp(V(o.X, o.Y, o.Z), t)
	local z = V(self.c, self.f, self.i):Lerp(V(o.c, o.f, o.i), t)
	local y = V(self.b, self.e, self.h):Lerp(V(o.b, o.e, o.h), t)
	z = z.Magnitude > 1e-6 and z.Unit or V(0, 0, 1)
	local x = y:Cross(z) x = x.Magnitude > 1e-6 and x.Unit or V(1, 0, 0)
	y = z:Cross(x)
	return CF(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end
function CFrame.new(x, y, z, ...)
	if realType(x) == "table" and x.__kind == "Vector3" then
		if y then return CFrame.lookAt(x, y) end
		return CF(x.X, x.Y, x.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
	end
	if select("#", ...) == 9 then return CF(x, y, z, ...) end
	return CF(x or 0, y or 0, z or 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
end
CFrame.identity = CFrame.new(0, 0, 0)
function CFrame.fromMatrix(p, x, y, z) z = z or x:Cross(y).Unit return CF(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z) end
function CFrame.lookAt(at, target, up)
	local z = (at - target).Unit
	local x = (up or V(0, 1, 0)):Cross(z)
	if x.Magnitude < 1e-5 then x = V(1, 0, 0):Cross(z) if x.Magnitude < 1e-5 then x = V(0, 0, 1):Cross(z) end end
	x = x.Unit
	return CFrame.fromMatrix(at, x, z:Cross(x), z)
end
function CFrame.lookAlong(at, dir, up) return CFrame.lookAt(at, at + dir, up) end
local function RX(r) local c, s = math.cos(r), math.sin(r) return CF(0, 0, 0, 1, 0, 0, 0, c, -s, 0, s, c) end
local function RY(r) local c, s = math.cos(r), math.sin(r) return CF(0, 0, 0, c, 0, s, 0, 1, 0, -s, 0, c) end
local function RZ(r) local c, s = math.cos(r), math.sin(r) return CF(0, 0, 0, c, -s, 0, s, c, 0, 0, 0, 1) end
function CFrame.Angles(x, y, z) return RX(x or 0) * RY(y or 0) * RZ(z or 0) end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromOrientation(x, y, z) return RY(y or 0) * RX(x or 0) * RZ(z or 0) end
CFrame.fromEulerAnglesYXZ = CFrame.fromOrientation
function CFrame.fromAxisAngle(axis, r)
	local u, c, s = axis.Unit, math.cos(r), math.sin(r)
	local t, x, y, z = 1 - c, u.X, u.Y, u.Z
	return CF(0, 0, 0, t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c)
end
------------------------------------------------------------------ Color3 y tipos sueltos
local C3mt = {}
C3mt.__index = C3mt
C3mt.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
local Color3 = {}
function Color3.new(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0, __kind = "Color3" }, C3mt) end
function Color3.fromRGB(r, g, b) return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end
function Color3.fromHSV(h, s, v)
	local i = math.floor(h * 6) local f = h * 6 - i
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	local k = i % 6
	if k == 0 then return Color3.new(v, t, p) elseif k == 1 then return Color3.new(q, v, p) elseif k == 2 then return Color3.new(p, v, t)
	elseif k == 3 then return Color3.new(p, q, v) elseif k == 4 then return Color3.new(t, p, v) end
	return Color3.new(v, p, q)
end
function Color3.fromHex(h) h = string.gsub(h, "#", "") return Color3.fromRGB(tonumber(string.sub(h, 1, 2), 16), tonumber(string.sub(h, 3, 4), 16), tonumber(string.sub(h, 5, 6), 16)) end
function C3mt:Lerp(o, t) return Color3.new(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t) end
function C3mt:ToHSV()
	local mx, mn = math.max(self.R, self.G, self.B), math.min(self.R, self.G, self.B)
	local d, h = mx - mn, 0
	if d > 0 then if mx == self.R then h = ((self.G - self.B) / d) % 6 elseif mx == self.G then h = (self.B - self.R) / d + 2 else h = (self.R - self.G) / d + 4 end h /= 6 end
	return h, mx > 0 and d / mx or 0, mx
end
function C3mt:ToHex() return string.format("%02x%02x%02x", math.floor(self.R * 255 + 0.5), math.floor(self.G * 255 + 0.5), math.floor(self.B * 255 + 0.5)) end
local function plain(kind) return function(...) return { __kind = kind, ... } end end
local UDim = { new = function(s, o) return { __kind = "UDim", Scale = s or 0, Offset = o or 0 } end }
local UDim2 = {}
function UDim2.new(a, b, c, d)
	if realType(a) == "table" then return { __kind = "UDim2", X = a, Y = b } end
	return { __kind = "UDim2", X = UDim.new(a, b), Y = UDim.new(c, d) }
end
function UDim2.fromScale(x, y) return UDim2.new(x, 0, y, 0) end
function UDim2.fromOffset(x, y) return UDim2.new(0, x, 0, y) end
local enumCache = {}
local Enum = setmetatable({}, { __index = function(_, t)
	enumCache[t] = enumCache[t] or setmetatable({ __kind = "Enum" }, { __index = function(self, n)
		local item = { __kind = "EnumItem", Name = n, Value = 0, EnumType = t }
		rawset(self, n, item)
		return item
	end })
	return enumCache[t]
end })
local Random = {}
function Random.new(seed)
	local s = (seed or 12345) % 2147483647 if s == 0 then s = 1 end
	local r = {}
	function r:NextNumber(a, b) s = (s * 48271) % 2147483647 local u = s / 2147483647 return a and a + (b - a) * u or u end
	function r:NextInteger(a, b) return math.min(b, a + math.floor(r:NextNumber() * (b - a + 1))) end
	function r:Shuffle(t) for i = #t, 2, -1 do local j = r:NextInteger(1, i) t[i], t[j] = t[j], t[i] end end
	function r:Clone() return Random.new(s) end
	return r
end
------------------------------------------------------------------ Instancias
local PARTS = { Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true, UnionOperation = true, TrussPart = true, Seat = true, SpawnLocation = true, VehicleSeat = true }
local tags = {}
local I = {}
local mt = {}
local function signal()
	local s = { list = {} }
	function s:Connect(f) table.insert(s.list, f) return { Disconnect = function() local i = table.find(s.list, f) if i then table.remove(s.list, i) end end, Connected = true } end
	s.Once = s.Connect
	function s:Wait() end
	function s:Fire(...) for _, f in table.clone(s.list) do f(...) end end
	return s
end
local EVENTS = { Changed = 1, Triggered = 1, Touched = 1, ChildAdded = 1, ChildRemoved = 1, DescendantAdded = 1, DescendantRemoving = 1, AncestryChanged = 1, Destroying = 1, Event = 1, OnClientEvent = 1, OnServerEvent = 1, Activated = 1, MouseEnter = 1, MouseLeave = 1, Heartbeat = 1, RenderStepped = 1, Stepped = 1, InputBegan = 1, InputEnded = 1, InputChanged = 1, SelectionGained = 1, SelectionLost = 1, MouseButton1Click = 1, MouseButton1Down = 1, MouseButton1Up = 1, FocusLost = 1, PlayerAdded = 1, PlayerRemoving = 1, CharacterAdded = 1, CharacterRemoving = 1, Died = 1, Completed = 1, Ended = 1, LastInputTypeChanged = 1, PromptShown = 1, PromptHidden = 1, Reached = 1 }
local DEFAULTS = {
	part = function() return { Size = V(4, 1.2, 2), CFrame = CFrame.new(0, 0, 0), Color = Color3.fromRGB(163, 162, 165), Transparency = 0, Material = Enum.Material.Plastic, Anchored = false, CanCollide = true, CanQuery = true, CanTouch = true, CastShadow = true, Massless = false, Reflectance = 0, Shape = Enum.PartType.Block } end,
}
local count = 0
local function make(class)
	count += 1
	local self = { __kind = "Instance", ClassName = class, Name = class, _children = {}, _attr = {}, _tags = {}, _sig = {}, _id = count, _p = PARTS[class] and DEFAULTS.part() or {} }
	return setmetatable(self, mt)
end
local function isPart(x) return PARTS[rawget(x, "ClassName")] == true end
mt.__index = function(self, k)
	if k == "Parent" then return rawget(self, "_parent") end
	local m = I[k]
	if m ~= nil then return m end
	local p = rawget(self, "_p")
	if k == "Position" and isPart(self) then return p.CFrame.Position end
	if k == "Orientation" and isPart(self) then local x, y, z = p.CFrame:ToOrientation() return V(math.deg(x), math.deg(y), math.deg(z)) end
	if k == "WorldPosition" then return (self.Parent.CFrame * (p.CFrame or CFrame.new(p.Position or V(0, 0, 0)))).Position end
	if k == "WorldCFrame" then return self.Parent.CFrame * (p.CFrame or CFrame.new(p.Position or V(0, 0, 0))) end
	if p[k] ~= nil then return p[k] end
	if EVENTS[k] then local s = rawget(self, "_sig") s[k] = s[k] or signal() return s[k] end
	for _, c in rawget(self, "_children") do if c.Name == k then return c end end
	if k == "PrimaryPart" and rawget(self, "ClassName") == "Model" then return nil end
	return nil
end
mt.__newindex = function(self, k, v)
	if k == "Parent" then
		local old = rawget(self, "_parent")
		if old then local i = table.find(old._children, self) if i then table.remove(old._children, i) end end
		rawset(self, "_parent", v)
		if v then table.insert(v._children, self) end
		return
	end
	local p = rawget(self, "_p")
	if k == "Position" and isPart(self) then p.CFrame = p.CFrame.Rotation + v return end
	if k == "Orientation" and isPart(self) then p.CFrame = CFrame.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)) + p.CFrame.Position return end
	if k == "Rotation" and isPart(self) then p.CFrame = CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)) + p.CFrame.Position return end
	p[k] = v
end
mt.__tostring = function(self) return rawget(self, "Name") end
function I:GetChildren() return table.clone(self._children) end
function I:GetDescendants() local out = {} local function walk(x) for _, c in x._children do table.insert(out, c) walk(c) end end walk(self) return out end
function I:FindFirstChild(n, deep) for _, c in self._children do if c.Name == n then return c end end if deep then for _, c in self:GetDescendants() do if c.Name == n then return c end end end return nil end
function I:WaitForChild(n) return self:FindFirstChild(n) end
function I:FindFirstChildOfClass(c) for _, x in self._children do if x.ClassName == c then return x end end return nil end
function I:FindFirstChildWhichIsA(c) for _, x in self._children do if x:IsA(c) then return x end end return nil end
function I:FindFirstAncestor(n) local p = self.Parent while p do if p.Name == n then return p end p = p.Parent end return nil end
function I:FindFirstAncestorOfClass(c) local p = self.Parent while p do if p.ClassName == c then return p end p = p.Parent end return nil end
I.FindFirstAncestorWhichIsA = I.FindFirstAncestorOfClass
local GUI = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, ViewportFrame = true, CanvasGroup = true, TextBox = true }
function I:IsA(c)
	local k = self.ClassName
	if k == c or c == "Instance" then return true end
	if c == "BasePart" or c == "PVInstance" then return PARTS[k] == true or (c == "PVInstance" and k == "Model") end
	if c == "GuiObject" then return GUI[k] == true end
	if c == "GuiButton" then return k == "TextButton" or k == "ImageButton" end
	if c == "Light" then return k == "PointLight" or k == "SpotLight" or k == "SurfaceLight" end
	if c == "Model" then return k == "WorldModel" end
	return false
end
function I:IsDescendantOf(o) local p = self.Parent while p do if p == o then return true end p = p.Parent end return false end
function I:SetAttribute(k, v) self._attr[k] = v end
function I:GetAttribute(k) return self._attr[k] end
function I:GetAttributes() return table.clone(self._attr) end
function I:GetAttributeChangedSignal(k) self._sig["@" .. k] = self._sig["@" .. k] or signal() return self._sig["@" .. k] end
function I:GetPropertyChangedSignal(k) self._sig["#" .. k] = self._sig["#" .. k] or signal() return self._sig["#" .. k] end
function I:AddTag(t) self._tags[t] = true tags[t] = tags[t] or {} tags[t][self] = true end
function I:RemoveTag(t) self._tags[t] = nil if tags[t] then tags[t][self] = nil end end
function I:HasTag(t) return self._tags[t] == true end
function I:GetTags() local o = {} for t in self._tags do table.insert(o, t) end return o end
function I:Destroy() self.Parent = nil for _, c in table.clone(self._children) do c:Destroy() end end
function I:ClearAllChildren() for _, c in table.clone(self._children) do c:Destroy() end end
function I:Clone()
	local map = {}
	local function copy(x)
		local n = make(x.ClassName) rawset(n, "Name", x.Name) rawset(n, "_malla", rawget(x, "_malla")) rawset(n, "_idMalla", rawget(x, "_idMalla"))
		for k, v in x._p do n._p[k] = v end
		for k, v in x._attr do n._attr[k] = v end
		for t in x._tags do n:AddTag(t) end
		map[x] = n
		for _, c in x._children do copy(c).Parent = n end
		return n
	end
	local root = copy(self)
	for _, n in map do for k, v in n._p do if realType(v) == "table" and map[v] then n._p[k] = map[v] end end end
	return root
end
function I:GetFullName() return (self.Parent and self.Parent:GetFullName() .. "." or "") .. self.Name end
local function partsOf(m) local o = {} if isPart(m) then table.insert(o, m) end for _, d in m:GetDescendants() do if isPart(d) then table.insert(o, d) end end return o end
function I:GetPivot()
	if isPart(self) then return self.CFrame end
	if self._p.PrimaryPart then return self._p.PrimaryPart.CFrame end
	if self._p.WorldPivot then return self._p.WorldPivot end
	local cf = self:GetBoundingBox() return cf
end
function I:PivotTo(cf)
	local delta = cf * self:GetPivot():Inverse()
	for _, p in partsOf(self) do p._p.CFrame = delta * p._p.CFrame end
	if not isPart(self) and not self._p.PrimaryPart then self._p.WorldPivot = cf end
end
function I:MoveTo(p) self:PivotTo(self:GetPivot().Rotation + p) end
function I:SetPrimaryPartCFrame(cf) self:PivotTo(cf) end
local function bounds(list)
	local lo, hi = V(math.huge, math.huge, math.huge), V(-math.huge, -math.huge, -math.huge)
	for _, p in list do
		local c, s = p.CFrame, p.Size
		local ex = V((math.abs(c.a) * s.X + math.abs(c.b) * s.Y + math.abs(c.c) * s.Z) / 2, (math.abs(c.d) * s.X + math.abs(c.e) * s.Y + math.abs(c.f) * s.Z) / 2, (math.abs(c.g) * s.X + math.abs(c.h) * s.Y + math.abs(c.i) * s.Z) / 2)
		lo, hi = lo:Min(c.Position - ex), hi:Max(c.Position + ex)
	end
	return lo, hi
end
function I:GetBoundingBox() local lo, hi = bounds(partsOf(self)) return CFrame.new((lo + hi) / 2), hi - lo end
function I:GetExtentsSize() local lo, hi = bounds(partsOf(self)) return hi - lo end
function I:ScaleTo(s)
	local old = self._p.Scale or 1
	local k, pivot = s / old, self:GetPivot()
	self._p.Scale = s
	for _, p in partsOf(self) do local rel = pivot:ToObjectSpace(p.CFrame) p._p.CFrame = pivot * (rel.Rotation + rel.Position * k) p._p.Size = p._p.Size * k end
end
function I:GetScale() return self._p.Scale or 1 end
function I:GetMass() return self.Size.X * self.Size.Y * self.Size.Z * 0.7 end
function I:Emit() end function I:Play() end function I:Stop() end function I:Cancel() end function I:Pause() end
function I:FireServer() end function I:FireClient() end function I:FireAllClients() end
function I:Fire(...) if self._sig.Event then self._sig.Event:Fire(...) end end
function I:GetTextBoundsAsync() return Vector2.new(100, 20) end
function I:SetNetworkOwner() end
function I:CanSetNetworkOwnership() return false end
function I:Clear() end
--@TALLAR
local Instance = {}
function Instance.new(class, parent) local x = make(class) if parent then x.Parent = parent end return x end
local function typeof(x) local t = realType(x) if t == "table" and rawget(x, "__kind") then return x.__kind end return t end
------------------------------------------------------------------ Mundo, servicios y require
local game = make("DataModel") game.Name = "game"
local services = {}
local function service(name) if not services[name] then local s = make(name) s.Name = name s.Parent = game services[name] = s end return services[name] end
rawset(game, "GetService", nil)
I.GetService = function(_, n) return service(n) end
I.FindService = I.GetService
local workspace = service("Workspace")
rawset(workspace, "CurrentCamera", make("Camera"))
workspace.CurrentCamera._p.ViewportSize = Vector2.new(1280, 720)
workspace.CurrentCamera._p.CFrame = CFrame.new(0, 10, 20)
I.Raycast = function() return nil end
I.GetPartBoundsInBox = function() return {} end
I.GetServerTimeNow = function() return 1000 end
local CS = service("CollectionService")
rawset(CS, "AddTag", function(_, x, t) x:AddTag(t) end) rawset(CS, "RemoveTag", function(_, x, t) x:RemoveTag(t) end)
rawset(CS, "HasTag", function(_, x, t) return x:HasTag(t) end)
rawset(CS, "GetTagged", function(_, t) local o = {} for x in tags[t] or {} do table.insert(o, x) end table.sort(o, function(a, b) return a._id < b._id end) return o end)
local added = {}
rawset(CS, "GetInstanceAddedSignal", function(_, t) added[t] = added[t] or signal() return added[t] end)
rawset(CS, "GetInstanceRemovedSignal", function(_, t) return signal() end)
rawset(service("TweenService"), "Create", function(_, x, info, goal) local t = make("Tween") rawset(t, "Play", function() for k, v in goal do x[k] = v end end) return t end)
rawset(service("RunService"), "IsStudio", function() return true end)
rawset(service("RunService"), "IsRunning", function() return true end)
rawset(service("RunService"), "IsClient", function() return true end)
rawset(service("RunService"), "IsServer", function() return true end)
rawset(service("RunService"), "BindToRenderStep", function() end)
rawset(service("RunService"), "UnbindFromRenderStep", function() end)
rawset(service("Players"), "GetPlayers", function() return {} end)
rawset(service("PhysicsService"), "RegisterCollisionGroup", function() end)
rawset(service("PhysicsService"), "CollisionGroupSetCollidable", function() end)
rawset(service("Debris"), "AddItem", function() end)
local task = { wait = function(t) return t or 0 end, spawn = function(f, ...) if realType(f) == "function" then f(...) end end, defer = function(f, ...) f(...) end, delay = function() end, cancel = function() end }
local modules, loading = {}, {}
local env -- se rellena abajo
local nodes = {}
local function node(path)
	if nodes[path] then return nodes[path] end
	local n = make("ModuleScript")
	rawset(n, "Name", string.match(path, "[^/]+$")) rawset(n, "_path", path)
	nodes[path] = n
	local up = string.match(path, "^(.*)/[^/]+$")
	n.Parent = up and node(up) or nil
	return n
end
for path in SOURCES do node(path) end
if nodes.shared then rawset(nodes.shared, "Name", "Shared") nodes.shared.Parent = service("ReplicatedStorage") end
local function require(m)
	local path = rawget(m, "_path")
	if modules[path] then return modules[path].value end
	assert(SOURCES[path], "sin módulo " .. tostring(path))
	assert(not loading[path], "require en círculo: " .. path)
	loading[path] = true
	local f, err = loadstring(SOURCES[path], path)
	assert(f, err)
	local e = setmetatable({ script = m }, { __index = env })
	setfenv(f, e)
	modules[path] = { value = f() }
	loading[path] = nil
	return modules[path].value
end
env = setmetatable({ Vector3 = Vector3, Vector2 = Vector2, CFrame = CFrame, Color3 = Color3, UDim = UDim, UDim2 = UDim2, Enum = Enum, Random = Random, Instance = Instance, typeof = typeof, game = game, workspace = workspace, task = task, require = require,
	TweenInfo = { new = plain("TweenInfo") }, NumberRange = { new = plain("NumberRange") }, NumberSequence = { new = plain("NumberSequence") }, NumberSequenceKeypoint = { new = plain("NSK") }, ColorSequence = { new = plain("ColorSequence") }, ColorSequenceKeypoint = { new = plain("CSK") }, Rect = { new = plain("Rect") }, Font = { new = plain("Font"), fromEnum = plain("Font"), fromName = plain("Font") }, PhysicalProperties = { new = plain("PhysicalProperties") }, RaycastParams = { new = function() return {} end }, OverlapParams = { new = function() return {} end }, warn = function(...) print("[aviso]", ...) end, tick = os.clock }, { __index = getfenv() })
------------------------------------------------------------------ Volcado para el dibujante
local function hex(c) return c:ToHex() end
local SHAPES = { WedgePart = "w", CornerWedgePart = "k" }
local vistas = {}
local function volcar(root, filter)
	local out = {}
	for _, p in partsOf(root) do
		if p.Transparency < 0.98 and not (filter and not filter(p)) then
			local c, s = p.CFrame, p.Size
			local idMalla = rawget(p, "_idMalla")
			if idMalla and not vistas[idMalla] then
				vistas[idMalla] = true
				local nums = {}
				for _, t in rawget(p, "_malla") do for _, v in t do table.insert(nums, string.format("%.5f %.5f %.5f", v.X, v.Y, v.Z)) end end
				print("@M " .. idMalla .. "\t" .. table.concat(nums, " "))
			end
			local shape = idMalla or SHAPES[p.ClassName] or (p.Shape and ({ Cylinder = "c", Ball = "b", Wedge = "w", CornerWedge = "k" })[p.Shape.Name]) or "p"
			local texts = {}
			for _, g in p:GetChildren() do
				if g.ClassName == "SurfaceGui" then
					for _, d in g:GetDescendants() do
						if d.ClassName == "TextLabel" and d.Text and d.Text ~= "" then
							table.insert(texts, (g.Face and g.Face.Name or "Front") .. "\1" .. hex(d.TextColor3 or Color3.new(1, 1, 1)) .. "\1" .. string.gsub(d.Text, "[\n\t]", " "))
							break
						end
					end
				end
			end
			table.insert(out, table.concat({ shape, string.format("%.4f\t%.4f\t%.4f\t%.5f\t%.5f\t%.5f\t%.5f\t%.5f\t%.5f\t%.5f\t%.5f\t%.5f", c:GetComponents()), string.format("%.4f\t%.4f\t%.4f", s.X, s.Y, s.Z), hex(p.Color), string.format("%.3f", p.Transparency), p.Material.Name, p.Name, table.concat(texts, "\2") }, "\t"))
		end
	end
	return out
end
local VISOR = { volcar = volcar, partes = partsOf, limites = bounds, require = require, nodo = node, env = env, servicio = service }
