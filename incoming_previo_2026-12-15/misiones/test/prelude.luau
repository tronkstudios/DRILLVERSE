MODULES = {}
local cache = {}
-- Árbol falso: cada nodo sabe su ruta.
local Node = {}
NODE_MT = Node
Node.__index = function(self, key)
	local m = rawget(Node, key)
	if m then return m end
	local path = rawget(self, "path")
	local child = path and (path == "" and key or path .. "/" .. key) or key
	if key == "Parent" then
		local parent = string.match(path, "^(.*)/[^/]+$") or ""
		return setmetatable({ path = parent }, Node)
	end
	return setmetatable({ path = child }, Node)
end
function Node:WaitForChild(name) return self[name] end
function Node:FindFirstChild(name) return self[name] end
local fakeGame = setmetatable({}, { __index = function(_, k)
	if k == "GetService" then
		return function(_, name)
			if name == "ReplicatedStorage" then return setmetatable({ path = "" }, Node) end
			return setmetatable({ path = "@" .. name }, Node)
		end
	end
end })
local realRequire = require
function require(node)
	local path = node.path
	if cache[path] ~= nil then return cache[path] end
	local fn = MODULES[path]
	assert(fn, "módulo no encontrado: " .. tostring(path))
	cache[path] = fn(setmetatable({ path = path }, Node), fakeGame)
	return cache[path]
end
local function rgb(r, g, b) return { r = r, g = g, b = b } end
Color3 = { fromRGB = rgb, new = rgb }
Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
local remoteLog = {}
REMOTE_LOG = remoteLog
INSTANCES = {}
Instance = { new = function(class)
	local o = { ClassName = class }
	table.insert(INSTANCES, o)
	function o:FireClient(_, ...) table.insert(remoteLog, { self.Name, ... }) end
	return o
end }
Random = { new = function(seed)
	local r = { s = seed or 7 }
	function r:NextNumber(a, b) return a + math.random() * (b - a) end
	function r:NextInteger(a, b) return math.random(a, b) end
	return r
end }
math.randomseed(42)
-- DataService falso
local DATA = {}
MODULES["Services/DataService"] = function()
	return { get = function(p) return DATA[p] end }
end
SET_DATA = function(p, d) DATA[p] = d end
