-- Doble de Roblox para construir rocas e iconos de minerales sin Studio (Models.rock,
-- MineralModels.build, MineralLooks). A diferencia de qa_roblox.luau, aquí CFrame gira de verdad:
-- hace falta para saber dónde queda cada pieza y dibujarla después (minerales_aspecto.py).
-- No se ejecuta solo: minerales_aspecto.py le pone delante GEMKIT (medidas de las piezas
-- talladas) y SOURCES (los módulos como texto), y detrás el guion que construye y vuelca.

------------------------------------------------------------------ VECTOR3
local V3 = {}
local Vector3 = {}
local function v3(x, y, z)
	return setmetatable({ X = x, Y = y, Z = z, __kind = "Vector3" }, V3)
end
V3.__index = function(self, key)
	if key == "Magnitude" then
		return math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
	elseif key == "Unit" then
		local m = math.sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
		if m == 0 then
			return v3(0, 0, 0)
		end
		return v3(self.X / m, self.Y / m, self.Z / m)
	end
	return V3[key]
end
V3.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b)
	if type(a) == "number" then
		return v3(a * b.X, a * b.Y, a * b.Z)
	elseif type(b) == "number" then
		return v3(a.X * b, a.Y * b, a.Z * b)
	end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
	if type(b) == "number" then
		return v3(a.X / b, a.Y / b, a.Z / b)
	end
	return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.__tostring = function(a) return string.format("%g, %g, %g", a.X, a.Y, a.Z) end
function V3.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V3.Cross(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function V3.Lerp(a, b, t) return a + (b - a) * t end
function V3.Abs(a) return v3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z)) end
function V3.Max(a, b) return v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z)) end
function V3.Min(a, b) return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)) end
function Vector3.new(x, y, z) return v3(x or 0, y or 0, z or 0) end
Vector3.zero = v3(0, 0, 0)
Vector3.one = v3(1, 1, 1)
Vector3.xAxis = v3(1, 0, 0)
Vector3.yAxis = v3(0, 1, 0)
Vector3.zAxis = v3(0, 0, 1)

local Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0, __kind = "Vector2" } end }

------------------------------------------------------------------ CFRAME
-- m = matriz de giro por filas { m00, m01, m02, m10, ... }. Columnas: derecha, arriba, atrás.
local CF = {}
local CFrame = {}
local function cf(p, m)
	return setmetatable({ p = p, m = m, __kind = "CFrame" }, CF)
end
local ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function mulM(a, b)
	local out = {}
	for r = 0, 2 do
		for c = 0, 2 do
			out[r * 3 + c + 1] = a[r * 3 + 1] * b[c + 1] + a[r * 3 + 2] * b[3 + c + 1] + a[r * 3 + 3] * b[6 + c + 1]
		end
	end
	return out
end
local function mulV(m, v)
	return v3(m[1] * v.X + m[2] * v.Y + m[3] * v.Z, m[4] * v.X + m[5] * v.Y + m[6] * v.Z, m[7] * v.X + m[8] * v.Y + m[9] * v.Z)
end
local function transpose(m)
	return { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] }
end
local function columns(x, y, z)
	return { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z }
end
CF.__index = function(self, key)
	local m = self.m
	if key == "Position" then
		return self.p
	elseif key == "X" then
		return self.p.X
	elseif key == "Y" then
		return self.p.Y
	elseif key == "Z" then
		return self.p.Z
	elseif key == "RightVector" or key == "XVector" then
		return v3(m[1], m[4], m[7])
	elseif key == "UpVector" or key == "YVector" then
		return v3(m[2], m[5], m[8])
	elseif key == "ZVector" then
		return v3(m[3], m[6], m[9])
	elseif key == "LookVector" then
		return v3(-m[3], -m[6], -m[9])
	elseif key == "Rotation" then
		return cf(v3(0, 0, 0), m)
	end
	return CF[key]
end
CF.__mul = function(a, b)
	if getmetatable(b) == CF then
		return cf(a.p + mulV(a.m, b.p), mulM(a.m, b.m))
	end
	return a.p + mulV(a.m, b)
end
CF.__add = function(a, v) return cf(a.p + v, a.m) end
CF.__sub = function(a, v) return cf(a.p - v, a.m) end
function CF.Inverse(a)
	local t = transpose(a.m)
	return cf(-mulV(t, a.p), t)
end
function CF.VectorToWorldSpace(a, v) return mulV(a.m, v) end
function CF.VectorToObjectSpace(a, v) return mulV(transpose(a.m), v) end
function CF.PointToWorldSpace(a, v) return a.p + mulV(a.m, v) end
function CF.PointToObjectSpace(a, v) return mulV(transpose(a.m), v - a.p) end
function CF.ToWorldSpace(a, b) return a * b end
function CF.ToObjectSpace(a, b) return a:Inverse() * b end
function CF.GetComponents(a)
	local m = a.m
	return a.p.X, a.p.Y, a.p.Z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9]
end

function CFrame.new(x, y, z)
	if type(x) == "table" then
		return cf(x, ID)
	end
	return cf(v3(x or 0, y or 0, z or 0), ID)
end
function CFrame.Angles(rx, ry, rz)
	local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	local X = { 1, 0, 0, 0, cx, -sx, 0, sx, cx }
	local Y = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
	local Z = { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }
	return cf(v3(0, 0, 0), mulM(mulM(X, Y), Z))
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromAxisAngle(axis, angle)
	local u = axis.Unit
	local c, s, t = math.cos(angle), math.sin(angle), 1 - math.cos(angle)
	local x, y, z = u.X, u.Y, u.Z
	return cf(v3(0, 0, 0), {
		t * x * x + c, t * x * y - s * z, t * x * z + s * y,
		t * x * y + s * z, t * y * y + c, t * y * z - s * x,
		t * x * z - s * y, t * y * z + s * x, t * z * z + c,
	})
end
function CFrame.lookAt(at, target, up)
	up = up or Vector3.yAxis
	local look = (target - at).Unit
	local right = look:Cross(up)
	if right.Magnitude < 1e-6 then
		right = look:Cross(Vector3.zAxis)
	end
	right = right.Unit
	local top = right:Cross(look)
	return cf(at, columns(right, top, -look))
end
function CFrame.fromMatrix(pos, x, y, z)
	z = z or x:Cross(y).Unit
	return cf(pos, columns(x, y, z))
end
CFrame.identity = cf(v3(0, 0, 0), ID)

------------------------------------------------------------------ COLOR3, ENUM, SECUENCIAS
local C3 = {}
C3.__index = C3
local Color3 = {}
function Color3.new(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0, __kind = "Color3" }, C3) end
function Color3.fromRGB(r, g, b) return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end
function C3.Lerp(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
function C3.ToHSV(c)
	local r, g, b = c.R, c.G, c.B
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == r then h = ((g - b) / d) % 6 elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
		h /= 6
	end
	return h, if mx > 0 then d / mx else 0, mx
end
C3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
function Color3.fromHSV(h, s, v)
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	local k = i % 6
	if k == 0 then return Color3.new(v, t, p) elseif k == 1 then return Color3.new(q, v, p) elseif k == 2 then return Color3.new(p, v, t)
	elseif k == 3 then return Color3.new(p, q, v) elseif k == 4 then return Color3.new(t, p, v) end
	return Color3.new(v, p, q)
end

local enumCache = {}
local Enum = setmetatable({}, {
	__index = function(_, typeName)
		enumCache[typeName] = enumCache[typeName] or setmetatable({}, {
			__index = function(t, name)
				local item = { Name = name, EnumType = typeName, __kind = "EnumItem" }
				rawset(t, name, item)
				return item
			end,
		})
		return enumCache[typeName]
	end,
})

local function keypoints(...)
	local args = { ... }
	if type(args[1]) == "table" and args[1].__kind == nil and args[2] == nil then
		return args[1]
	end
	return args
end
local NumberSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
local NumberSequence = { new = function(...) return { Keypoints = keypoints(...), __kind = "NumberSequence" } end }
local ColorSequence = { new = function(...) return { Keypoints = keypoints(...), __kind = "ColorSequence" } end }
local NumberRange = { new = function(a, b) return { Min = a, Max = b or a, __kind = "NumberRange" } end }

local function typeof(x)
	if type(x) == "table" then
		if x.__kind then
			return x.__kind
		end
		if x.ClassName then
			return "Instance"
		end
	end
	return type(x)
end

------------------------------------------------------------------ INSTANCIAS
local BASEPART = { Part = true, UnionOperation = true, MeshPart = true, WedgePart = true }
local I = {}
local function inst(className)
	local self = setmetatable({}, I)
	rawset(self, "_props", { ClassName = className, Name = className })
	rawset(self, "_children", {})
	rawset(self, "_attr", {})
	rawset(self, "_parent", nil)
	if BASEPART[className] then
		local p = self._props
		p.Size = Vector3.new(4, 1, 2)
		p.CFrame = CFrame.new()
		p.Color = Color3.fromRGB(163, 162, 165)
		p.Material = Enum.Material.Plastic
		p.Transparency = 0
		p.Reflectance = 0
		p.LocalTransparencyModifier = 0
		p.Anchored = false
		p.CanCollide = true
		p.CanQuery = true
		p.CanTouch = true
		p.CastShadow = true
	end
	return self
end
I.__index = function(self, key)
	if key == "Parent" then
		return rawget(self, "_parent")
	elseif key == "Position" and self._props.CFrame then
		return self._props.CFrame.Position
	elseif key == "WorldPosition" and self._props.ClassName == "Attachment" then
		local parent = rawget(self, "_parent")
		local local_ = self._props.Position or Vector3.zero
		return if parent and parent._props.CFrame then parent._props.CFrame * local_ else local_
	end
	local value = self._props[key]
	if value ~= nil then
		return value
	end
	local method = I[key]
	if method then
		return method
	end
	return self:FindFirstChild(key)
end
I.__newindex = function(self, key, value)
	if key == "Parent" then
		local old = rawget(self, "_parent")
		if old then
			local list = old._children
			for i, c in list do
				if c == self then
					table.remove(list, i)
					break
				end
			end
		end
		rawset(self, "_parent", value)
		if value then
			table.insert(value._children, self)
		end
	elseif key == "Position" and self._props.CFrame then
		self._props.CFrame = self._props.CFrame.Rotation + value
	elseif key == "WorldPosition" and self._props.ClassName == "Attachment" then
		local parent = rawget(self, "_parent")
		self._props.Position = if parent and parent._props.CFrame then parent._props.CFrame:PointToObjectSpace(value) else value
	else
		self._props[key] = value
	end
end
I.__tostring = function(self) return self._props.Name end
function I:IsA(className)
	local own = self._props.ClassName
	return own == className or (className == "BasePart" and BASEPART[own] == true) or className == "Instance"
end
function I:GetChildren() return table.clone(self._children) end
function I:GetDescendants()
	local out = {}
	local function walk(node)
		for _, c in node._children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function I:FindFirstChild(name, recursive)
	for _, c in self._children do
		if c._props.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in self._children do
			local found = c:FindFirstChild(name, true)
			if found then
				return found
			end
		end
	end
	return nil
end
function I:WaitForChild(name) return self:FindFirstChild(name) end
function I:FindFirstChildOfClass(className)
	for _, c in self._children do
		if c._props.ClassName == className then
			return c
		end
	end
	return nil
end
function I:FindFirstChildWhichIsA(className)
	for _, c in self._children do
		if c:IsA(className) then
			return c
		end
	end
	return nil
end
function I:SetAttribute(name, value) self._attr[name] = value end
function I:GetAttribute(name) return self._attr[name] end
function I:GetAttributes() return table.clone(self._attr) end
function I:ClearAllChildren()
	for _, c in self:GetChildren() do
		c.Parent = nil
	end
end
function I:Destroy() self.Parent = nil end
function I:Clone()
	local copy = inst(self._props.ClassName)
	for k, v in self._props do
		copy._props[k] = v
	end
	for k, v in self._attr do
		copy._attr[k] = v
	end
	for _, c in self._children do
		c:Clone().Parent = copy
	end
	return copy
end
function I:GetFullName() return self._props.Name end
function I:GetBoundingBox()
	local lo, hi = nil, nil
	for _, d in self:GetDescendants() do
		if d:IsA("BasePart") then
			local c, h = d.CFrame, d.Size / 2
			local r, u, b = c.RightVector, c.UpVector, c.ZVector
			local e = v3(
				math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(b.X) * h.Z,
				math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(b.Y) * h.Z,
				math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(b.Z) * h.Z
			)
			lo = if lo then lo:Min(c.Position - e) else c.Position - e
			hi = if hi then hi:Max(c.Position + e) else c.Position + e
		end
	end
	lo = lo or Vector3.zero
	hi = hi or Vector3.zero
	return CFrame.new((lo + hi) / 2), hi - lo
end
local Instance = { new = function(className, parent)
	local self = inst(className)
	if parent then
		self.Parent = parent
	end
	return self
end }

------------------------------------------------------------------ MÓDULOS
-- Shared como árbol de carpetas: cada módulo es un ModuleScript con Source; require lo ejecuta
-- una vez con su propio `script`.
local GEMKIT_SIZES = GEMKIT -- { [forma] = { x, y, z } }, lo pone delante minerales_aspecto.py
local shared = inst("Folder")
shared.Name = "Shared"
local loaded = {}
local function folderAt(root, parts)
	local node = root
	for _, name in parts do
		local child = node:FindFirstChild(name)
		if not child then
			child = inst("Folder")
			child.Name = name
			child.Parent = node
		end
		node = child
	end
	return node
end
for path, source in SOURCES do
	local parts = string.split(path, "/")
	local name = table.remove(parts)
	local module = inst("ModuleScript")
	module.Name = name
	module._props.Source = source
	module.Parent = folderAt(shared, parts)
end
if GEMKIT_SIZES then
	local kit = inst("Folder")
	kit.Name = "GemKit"
	kit.Parent = shared
	for name, size in GEMKIT_SIZES do
		local part = inst("UnionOperation")
		part.Name = name
		part.Size = Vector3.new(size[1], size[2], size[3])
		part:SetAttribute("Kit", name)
		part.Parent = kit
	end
end

local env
local function require(module)
	if loaded[module] ~= nil then
		return loaded[module]
	end
	local source = module._props.Source
	assert(source, "no es un módulo: " .. tostring(module))
	local chunk = assert(loadstring(source, "=" .. module._props.Name))
	local scope = setmetatable({ script = module }, { __index = env })
	setfenv(chunk, scope)
	local result = chunk()
	loaded[module] = result
	return result
end
local function stub(path, value)
	local parts = string.split(path, "/")
	local name = table.remove(parts)
	local module = inst("ModuleScript")
	module.Name = name
	module._props.Source = "return {}"
	module.Parent = folderAt(shared, parts)
	loaded[module] = value
end

env = setmetatable({
	Vector3 = Vector3, Vector2 = Vector2, CFrame = CFrame, Color3 = Color3, Enum = Enum,
	NumberSequence = NumberSequence, NumberSequenceKeypoint = NumberSequenceKeypoint, ColorSequence = ColorSequence,
	NumberRange = NumberRange, Instance = Instance, typeof = typeof, require = require,
	workspace = inst("Workspace"), game = { GetService = function() return {} end },
}, { __index = _G })
