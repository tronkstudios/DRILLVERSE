# Ejecuta EnemyModels.lua con el luau suelto (con sustitutos mínimos de la API de
# Roblox) y comprueba que ninguna pieza se mete en otra ni queda en el aire.
import subprocess, sys, os
src = open(sys.argv[1]).read().replace("require(Shared.Models)", "__Models")
harness = r'''
local function vec(x, y, z)
	local v = { X = x, Y = y, Z = z }
	return setmetatable(v, __V)
end
__V = {
	__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end,
	__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end,
	__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end,
	__mul = function(a, b) if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end return vec(a * b.X, a * b.Y, a * b.Z) end,
	__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end,
}
Vector3 = { new = function(x, y, z) return vec(x or 0, y or 0, z or 0) end }
local function cf(p, rot)
	return setmetatable({ Position = p, rot = rot or 0 }, __C)
end
__C = {
	__mul = function(a, b) return cf(a.Position, a.rot + b.rot) end,
	__index = { ToObjectSpace = function(self, other) return cf(vec(0, 0, 0)) end },
}
CFrame = {
	new = function(x, y, z) if type(x) == "table" then return cf(x) end return cf(vec(x or 0, y or 0, z or 0)) end,
	Angles = function(x, y, z) return cf(vec(0, 0, 0), z) end,
}
local function color() return setmetatable({}, { __index = { Lerp = function(self) return self end } }) end
Color3 = { new = color, fromRGB = color }
Enum = setmetatable({}, { __index = function(t, k) return setmetatable({}, { __index = function(_, k2) return k .. "." .. tostring(k2) end }) end })
local all = {}
Instance = { new = function(class)
	local o = { ClassName = class, attrs = {} }
	return setmetatable(o, { __index = { SetAttribute = function(self, k, v) self.attrs[k] = v end } })
end }
__Models = { P = function(parent, props)
	local part = Instance.new("Part")
	for k, v in props do part[k] = v end
	part.Position = part.CFrame.Position
	table.insert(all, part)
	return part
end }
script = { Parent = {} }
local function __module()
''' + src + r'''
end
local EnemyModels = __module()
local kinds = { "Grunt", "Swarm", "Charger", "Shooter", "Brute", "Burrower", "Shield", "Boss" }
local problems, models = 0, 0
for _, kind in kinds do
	for theme = 0, 12 do
		for _, elite in { false, true } do
			for _, size in { 2.6, 4.5, 6, 15 } do
				if not (kind == "Boss" and elite) then
					all = {}
					local model = EnemyModels.enemy({ name = "x", body = Color3.new(), accent = Color3.new(), size = size, kind = kind, theme = theme }, elite)
					models += 1
					local boxes = {}
					for _, part in all do
						if part.Name ~= "Root" then
							local z = part.Size
							local half = vec(z.X / 2, z.Y / 2, z.Z / 2)
							if part.CFrame.rot ~= 0 then -- girada 45° sobre Z: caja que la contiene
								local r = z.X / 2 * math.sqrt(2)
								half = vec(r, r, z.Z / 2)
							end
							local p = part.Position
							table.insert(boxes, { name = part.Name, lo = p - half, hi = p + half })
							if p.Y - half.Y < -1e-6 then problems += 1 print("BAJO EL SUELO", kind, theme, part.Name) end
						end
					end
					local n = #boxes
					local adj = table.create(n)
					for i = 1, n do adj[i] = {} end
					for i = 1, n do
						for j = i + 1, n do
							local a, b = boxes[i], boxes[j]
							local ox = math.min(a.hi.X, b.hi.X) - math.max(a.lo.X, b.lo.X)
							local oy = math.min(a.hi.Y, b.hi.Y) - math.max(a.lo.Y, b.lo.Y)
							local oz = math.min(a.hi.Z, b.hi.Z) - math.max(a.lo.Z, b.lo.Z)
							local e = 1e-6
							if ox > e and oy > e and oz > e then
								problems += 1
								if problems < 4000 then print(string.format("SOLAPE %s tema %d elite %s tam %.1f: #%d %s con #%d %s (%.3f %.3f %.3f)", kind, theme, tostring(elite), size, i, a.name, j, b.name, ox, oy, oz)) end
							elseif ox > -e and oy > -e and oz > -e then
								local faces = (ox > e and 1 or 0) + (oy > e and 1 or 0) + (oz > e and 1 or 0)
								if faces >= 2 then table.insert(adj[i], j) table.insert(adj[j], i) end
							end
						end
					end
					local seen, stack, count = { [1] = true }, { 1 }, 1
					while #stack > 0 do
						local x = table.remove(stack)
						for _, y in adj[x] do
							if not seen[y] then seen[y] = true count += 1 table.insert(stack, y) end
						end
					end
					if count < n then
						problems += 1
						for i = 1, n do
							if not seen[i] and problems < 4000 then print(string.format("FLOTA %s tema %d elite %s tam %.1f: #%d %s", kind, theme, tostring(elite), size, i, boxes[i].name)) end
						end
					end
				end
			end
		end
	end
end
print(string.format("%d modelos comprobados, %d problemas", models, problems))
'''
open("/tmp/verify_enemies.luau", "w").write(harness)
r = subprocess.run([os.path.expanduser("~/tools/luau"), "/tmp/verify_enemies.luau"], capture_output=True, text=True); print((r.stdout + r.stderr)[-200000:] or "sin salida")
