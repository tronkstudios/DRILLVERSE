-- CFrame completo (con giro) para las pruebas del cliente y para dibujar los minerales sin Studio. Sustituye al
-- de qa_roblox.luau, que solo guarda la posición. Usa el Vector3 de ese archivo.
local CF = {}
local CFrame = {}
local function raw(p, m)
	return setmetatable({ Position = p, m = m, __kind = "CFrame" }, CF)
end
local ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function mul3(a, b)
	local o = table.create(9)
	for r = 0, 2 do
		for c = 1, 3 do
			o[r * 3 + c] = a[r * 3 + 1] * b[c] + a[r * 3 + 2] * b[3 + c] + a[r * 3 + 3] * b[6 + c]
		end
	end
	return o
end
local function app(m, v)
	return Vector3.new(m[1] * v.X + m[2] * v.Y + m[3] * v.Z, m[4] * v.X + m[5] * v.Y + m[6] * v.Z, m[7] * v.X + m[8] * v.Y + m[9] * v.Z)
end
local function tr(m)
	return { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] }
end
local function quat(m)
	local t = m[1] + m[5] + m[9]
	if t > 0 then
		local s = math.sqrt(t + 1) * 2
		return s / 4, (m[8] - m[6]) / s, (m[3] - m[7]) / s, (m[4] - m[2]) / s
	elseif m[1] > m[5] and m[1] > m[9] then
		local s = math.sqrt(1 + m[1] - m[5] - m[9]) * 2
		return (m[8] - m[6]) / s, s / 4, (m[2] + m[4]) / s, (m[3] + m[7]) / s
	elseif m[5] > m[9] then
		local s = math.sqrt(1 + m[5] - m[1] - m[9]) * 2
		return (m[3] - m[7]) / s, (m[2] + m[4]) / s, s / 4, (m[6] + m[8]) / s
	end
	local s = math.sqrt(1 + m[9] - m[1] - m[5]) * 2
	return (m[4] - m[2]) / s, (m[3] + m[7]) / s, (m[6] + m[8]) / s, s / 4
end
local function fromQuat(w, x, y, z)
	local n = math.sqrt(w * w + x * x + y * y + z * z)
	w, x, y, z = w / n, x / n, y / n, z / n
	return { 1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), 2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), 2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y) }
end
CF.__index = function(c, key)
	local m = rawget(c, "m")
	if key == "LookVector" then return Vector3.new(-m[3], -m[6], -m[9])
	elseif key == "RightVector" or key == "XVector" then return Vector3.new(m[1], m[4], m[7])
	elseif key == "UpVector" or key == "YVector" then return Vector3.new(m[2], m[5], m[8])
	elseif key == "ZVector" then return Vector3.new(m[3], m[6], m[9])
	elseif key == "Rotation" then return raw(Vector3.new(0, 0, 0), m)
	elseif key == "X" or key == "Y" or key == "Z" then return c.Position[key] end
	return CF[key]
end
function CFrame.new(x, y, z, ...)
	if type(x) == "table" then
		if type(y) == "table" then return CFrame.lookAt(x, y) end
		return raw(x, ID)
	end
	local rest = { ... }
	return raw(Vector3.new(x, y, z), if #rest == 9 then rest else ID)
end
function CFrame.lookAt(from, to, up)
	local f = (to - from)
	if f.Magnitude < 1e-9 then return raw(from, ID) end
	f = f.Unit
	up = up or Vector3.new(0, 1, 0)
	local r = f:Cross(up)
	if r.Magnitude < 1e-5 then r = f:Cross(Vector3.new(1, 0, 0)) end
	r = r.Unit
	local u = r:Cross(f)
	return raw(from, { r.X, u.X, -f.X, r.Y, u.Y, -f.Y, r.Z, u.Z, -f.Z })
end
function CFrame.fromAxisAngle(axis, a)
	local k, c, s = axis.Unit, math.cos(a), math.sin(a)
	local t = 1 - c
	return raw(Vector3.new(0, 0, 0), {
		t * k.X * k.X + c, t * k.X * k.Y - s * k.Z, t * k.X * k.Z + s * k.Y,
		t * k.X * k.Y + s * k.Z, t * k.Y * k.Y + c, t * k.Y * k.Z - s * k.X,
		t * k.X * k.Z - s * k.Y, t * k.Y * k.Z + s * k.X, t * k.Z * k.Z + c })
end
function CFrame.Angles(x, y, z)
	local function ax(v, a) return CFrame.fromAxisAngle(v, a).m end
	return raw(Vector3.new(0, 0, 0), mul3(mul3(ax(Vector3.new(1, 0, 0), x or 0), ax(Vector3.new(0, 1, 0), y or 0)), ax(Vector3.new(0, 0, 1), z or 0)))
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromOrientation(x, y, z)
	return CFrame.Angles(0, y, 0) * CFrame.Angles(x, 0, 0) * CFrame.Angles(0, 0, z)
end
CFrame.fromEulerAnglesYXZ = CFrame.fromOrientation
function CFrame.fromMatrix(p, x, y, z)
	z = z or x:Cross(y).Unit
	return raw(p, { x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z })
end
CF.__mul = function(a, b)
	if b.__kind == "Vector3" then return a.Position + app(a.m, b) end
	return raw(a.Position + app(a.m, b.Position), mul3(a.m, b.m))
end
CF.__add = function(a, v) return raw(a.Position + v, a.m) end
CF.__sub = function(a, v) return raw(a.Position - v, a.m) end
CF.__eq = function(a, b)
	for i = 1, 9 do if a.m[i] ~= b.m[i] then return false end end
	return a.Position == b.Position
end
function CF:Inverse()
	local t = tr(self.m)
	return raw(-app(t, self.Position), t)
end
function CF:PointToWorldSpace(v) return self * v end
function CF:PointToObjectSpace(v) return app(tr(self.m), v - self.Position) end
function CF:VectorToWorldSpace(v) return app(self.m, v) end
function CF:VectorToObjectSpace(v) return app(tr(self.m), v) end
function CF:ToWorldSpace(c) return self * c end
function CF:ToObjectSpace(c) return self:Inverse() * c end
function CF:GetComponents() return self.Position.X, self.Position.Y, self.Position.Z, table.unpack(self.m) end
function CF:Lerp(b, t)
	local w1, x1, y1, z1 = quat(self.m)
	local w2, x2, y2, z2 = quat(b.m)
	if w1 * w2 + x1 * x2 + y1 * y2 + z1 * z2 < 0 then w2, x2, y2, z2 = -w2, -x2, -y2, -z2 end
	local k = 1 - t
	return raw(self.Position:Lerp(b.Position, t), fromQuat(w1 * k + w2 * t, x1 * k + x2 * t, y1 * k + y2 * t, z1 * k + z2 * t))
end
CFrame.identity = CFrame.new(0, 0, 0)
