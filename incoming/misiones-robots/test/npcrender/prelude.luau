-- CFrame mínimo
local CF = {}
CF.__index = function(self, k)
	if k == "Position" then return self.p end
	if k == "Rotation" then return setmetatable({ p = { X = 0, Y = 0, Z = 0 }, R = self.R }, CF) end
	return rawget(CF, k)
end
local function mm(a, b)
	local r = {}
	for i = 1, 3 do r[i] = {} for j = 1, 3 do r[i][j] = a[i][1]*b[1][j] + a[i][2]*b[2][j] + a[i][3]*b[3][j] end end
	return r
end
local I3 = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
function CF:GetComponents()
	local R, p = self.R, self.p
	return p.X, p.Y, p.Z, R[1][1], R[1][2], R[1][3], R[2][1], R[2][2], R[2][3], R[3][1], R[3][2], R[3][3]
end
CF.__add = function(a, v)
	return setmetatable({ p = { X = a.p.X + v.X, Y = a.p.Y + v.Y, Z = a.p.Z + v.Z }, R = a.R }, CF)
end
CF.__mul = function(a, b)
	local R = a.R
	local q = b.p
	return setmetatable({ p = { X = a.p.X + R[1][1]*q.X + R[1][2]*q.Y + R[1][3]*q.Z, Y = a.p.Y + R[2][1]*q.X + R[2][2]*q.Y + R[2][3]*q.Z, Z = a.p.Z + R[3][1]*q.X + R[3][2]*q.Y + R[3][3]*q.Z }, R = mm(a.R, b.R) }, CF)
end
CFrame = {
	new = function(x, y, z)
		if type(x) == "table" then return setmetatable({ p = { X = x.X, Y = x.Y, Z = x.Z }, R = I3 }, CF) end
		return setmetatable({ p = { X = x or 0, Y = y or 0, Z = z or 0 }, R = I3 }, CF)
	end,
	Angles = function(rx, ry, rz)
		local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
		local Rx = { { 1, 0, 0 }, { 0, cx, -sx }, { 0, sx, cx } }
		local Ry = { { cy, 0, sy }, { 0, 1, 0 }, { -sy, 0, cy } }
		local Rz = { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } }
		return setmetatable({ p = { X = 0, Y = 0, Z = 0 }, R = mm(mm(Rx, Ry), Rz) }, CF)
	end,
}
local C3 = {}
C3.__index = C3
function C3:Lerp(o, t) return setmetatable({ r = self.r + (o.r - self.r) * t, g = self.g + (o.g - self.g) * t, b = self.b + (o.b - self.b) * t }, C3) end
Color3 = { fromRGB = function(r, g, b) return setmetatable({ r = r / 255, g = g / 255, b = b / 255 }, C3) end, new = function(r, g, b) return setmetatable({ r = r, g = g, b = b }, C3) end }
Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
UDim2 = { fromOffset = function() return {} end, new = function() return {} end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
PARTS = {}
local Inst = {}
Inst.__index = Inst
function Inst:SetAttribute() end
function Inst:IsA(c) return c == "BasePart" and self.Size ~= nil end
function Inst:GetDescendants() return PARTS end
Instance = { new = function(class) return setmetatable({ ClassName = class }, Inst) end }
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local Models = {}
function Models.box(parent, sx, sy, sz, cf, color, extra)
	local p = { Size = { X = sx, Y = sy, Z = sz }, CFrame = cf, Color = color, Transparency = 0 }
	for k, v in extra or {} do p[k] = v end
	table.insert(PARTS, p)
	return setmetatable(p, Inst)
end
Models.dark = function(c, a) return c:Lerp(BLACK, a or 0.25) end
Models.light = function(c, a) return c:Lerp(WHITE, a or 0.25) end
local COLS={Bujia={255,140,40},Azadon={120,170,70},Trufa={230,80,100},Percebe={50,170,220},Barreno={240,120,40},Lumi={190,110,255},Candil={255,180,60},Nilo={80,170,250},Fragua={255,90,30},Duna={226,160,50},Brisa={255,130,200},Chatarron={90,220,110},Voltio={255,230,70},Chispa={90,230,255}}
local Quests = { byId = setmetatable({}, { __index = function(_, k) local c = COLS[k] return { name = k, color = Color3.fromRGB(c[1], c[2], c[3]) } end }) }
local node = setmetatable({}, { __index = function(t, k) return t end })
function node:WaitForChild() return node end
local CS = { AddTag = function() end, GetTagged = function() return {} end }
game = { GetService = function(_, n) if n == "CollectionService" then return CS end return node end }
local realRequire = require
function require(x)
	if x == "Models" then return Models end
	if x == "Quests" then return Quests end
	if x == "Tidy" then return TIDY end
	return {}
end
