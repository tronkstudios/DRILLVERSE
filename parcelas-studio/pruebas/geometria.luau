-- Vector3, CFrame y Color3 de verdad (con giros) para probar geometría sin Studio. El doble de qa_roblox.luau
-- no gira nada: vale para la lógica, no para colocar piezas. Devuelve { V3, CF, C3, Enum, instancia }.
local V3mt, CFmt, C3mt = {}, {}, {}
local V3, CF, C3 = {}, {}, {}
function V3.new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3mt) end
V3mt.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then local m = v.Magnitude return if m > 0 then V3.new(v.X / m, v.Y / m, v.Z / m) else V3.new() end
	return V3mt[k]
end
V3mt.__add = function(a, b) return V3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3mt.__sub = function(a, b) return V3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3mt.__unm = function(a) return V3.new(-a.X, -a.Y, -a.Z) end
V3mt.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	if type(b) == "number" then return V3.new(a.X * b, a.Y * b, a.Z * b) end
	return V3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3mt.__div = function(a, b) return V3.new(a.X / b, a.Y / b, a.Z / b) end
V3mt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3mt.__tostring = function(v) return string.format("(%.2f, %.2f, %.2f)", v.X, v.Y, v.Z) end
function V3mt:Dot(b) return self.X * b.X + self.Y * b.Y + self.Z * b.Z end
function V3mt:Cross(b) return V3.new(self.Y * b.Z - self.Z * b.Y, self.Z * b.X - self.X * b.Z, self.X * b.Y - self.Y * b.X) end
function V3mt:Lerp(b, t) return self + (b - self) * t end
V3.zero, V3.one = V3.new(), V3.new(1, 1, 1)
V3.xAxis, V3.yAxis, V3.zAxis = V3.new(1, 0, 0), V3.new(0, 1, 0), V3.new(0, 0, 1)

-- r = filas de la matriz: { r00, r01, r02, r10, r11, r12, r20, r21, r22 }
local function cf(p, r) return setmetatable({ Position = p, r = r }, CFmt) end
local ID = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
function CF.lookAt(at, to, up)
	local f = (to - at).Unit
	local r = f:Cross(up or V3.yAxis).Unit
	if r.Magnitude < 0.5 then r = f:Cross(V3.xAxis).Unit end
	local u = r:Cross(f)
	return cf(at, { r.X, u.X, -f.X, r.Y, u.Y, -f.Y, r.Z, u.Z, -f.Z })
end
function CF.new(x, y, z)
	if type(x) == "table" then return if type(y) == "table" then CF.lookAt(x, y) else cf(x, ID) end
	return cf(V3.new(x, y, z), ID)
end
CF.identity = CF.new()
local function mat(a, b)
	local o = {}
	for i = 0, 2 do for j = 0, 2 do o[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[j + 4] + a[i * 3 + 3] * b[j + 7] end end
	return o
end
local function rot(r, v)
	return V3.new(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z)
end
function CF.fromAxisAngle(u, t)
	u = u.Unit
	local c, s, k = math.cos(t), math.sin(t), 1 - math.cos(t)
	return cf(V3.zero, { c + u.X * u.X * k, u.X * u.Y * k - u.Z * s, u.X * u.Z * k + u.Y * s, u.Y * u.X * k + u.Z * s, c + u.Y * u.Y * k, u.Y * u.Z * k - u.X * s, u.Z * u.X * k - u.Y * s, u.Z * u.Y * k + u.X * s, c + u.Z * u.Z * k })
end
function CF.Angles(x, y, z) -- X, luego Y, luego Z, como Roblox
	return CF.fromAxisAngle(V3.xAxis, x) * CF.fromAxisAngle(V3.yAxis, y) * CF.fromAxisAngle(V3.zAxis, z)
end
CF.fromEulerAnglesXYZ = CF.Angles
CFmt.__index = function(c, k)
	local r = rawget(c, "r")
	if k == "LookVector" then return V3.new(-r[3], -r[6], -r[9]) end
	if k == "RightVector" then return V3.new(r[1], r[4], r[7]) end
	if k == "UpVector" then return V3.new(r[2], r[5], r[8]) end
	if k == "Rotation" then return cf(V3.zero, r) end
	if k == "X" or k == "Y" or k == "Z" then return rawget(c, "Position")[k] end
	return CFmt[k]
end
CFmt.__mul = function(a, b)
	if getmetatable(b) == V3mt then return a.Position + rot(a.r, b) end
	return cf(a.Position + rot(a.r, b.Position), mat(a.r, b.r))
end
CFmt.__add = function(a, v) return cf(a.Position + v, a.r) end
CFmt.__sub = function(a, v) return cf(a.Position - v, a.r) end
function CFmt:Inverse()
	local r = self.r
	local t = { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] }
	return cf(-rot(t, self.Position), t)
end
function CFmt:ToObjectSpace(b) return self:Inverse() * b end
function CFmt:ToWorldSpace(b) return self * b end
function CFmt:PointToObjectSpace(v) return self:Inverse() * v end
function CFmt:PointToWorldSpace(v) return self * v end
function CFmt:VectorToWorldSpace(v) return rot(self.r, v) end
function CFmt:VectorToObjectSpace(v) return rot(self:Inverse().r, v) end
function CFmt:Lerp(b, t) -- basta para probar: posición recta y giro del destino a partir de la mitad
	return cf(self.Position:Lerp(b.Position, t), if t < 0.5 then self.r else b.r)
end

function C3.new(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3mt) end
function C3.fromRGB(r, g, b) return C3.new(r / 255, g / 255, b / 255) end
C3mt.__index = C3mt
C3mt.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
function C3mt:Lerp(o, t) return C3.new(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t) end

return { V3 = V3, CF = CF, C3 = C3, V3mt = V3mt, CFmt = CFmt, C3mt = C3mt }
