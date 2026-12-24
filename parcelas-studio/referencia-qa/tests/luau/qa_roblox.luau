-- Doble mínimo de Roblox para probar servicios del servidor con Luau suelto (sin Studio).
-- No se ejecuta solo: tests/luau/qa_correr.py le pone delante SOURCES (el código de
-- studio/src como texto) y detrás una prueba qa_*.luau.
--
-- Qué imita: game:GetService, Instance (partes, remotos, prompts, valores, carpetas), etiquetas
-- de CollectionService, Players, un DataStore en memoria con UpdateAsync, AnalyticsService,
-- Vector3/CFrame/Color3/Enum, Random con semilla, task con reloj falso y corrutinas, y require
-- de ModuleScripts por ruta (script.Parent.X, Shared.Config.Y).
-- Qué NO imita: física, red real (serialización de remotos), streaming, render ni cliente.
local MAIN = coroutine.running()
local realOs = os

------------------------------------------------------------------ RELOJ Y TAREAS
local CLOCK = { now = 1000, base = 1765000000 }
local queue = {} -- { t, seq, co, args }
local seq = 0
local schedErrors = {}

local function push(t, co, args)
	seq += 1
	table.insert(queue, { t = t, seq = seq, co = co, args = args })
end

local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		table.insert(schedErrors, tostring(err))
		print("  [tarea con error] " .. tostring(err))
	end
end

local function nextDue(limit)
	local best, index = nil, nil
	for i, item in queue do
		if item.t <= limit and (not best or item.t < best.t or (item.t == best.t and item.seq < best.seq)) then
			best, index = item, i
		end
	end
	if index then
		table.remove(queue, index)
	end
	return best
end

local HEARTBEATS = {} -- señales Heartbeat de RunService de cada mundo
local FRAME = 1 / 30
local function runDue(target)
	for _ = 1, 100000 do
		local item = nextDue(target)
		if not item then
			break
		end
		CLOCK.now = math.max(CLOCK.now, item.t)
		if coroutine.status(item.co) == "suspended" then
			resume(item.co, table.unpack(item.args, 1, item.args.n))
		end
	end
end
-- Avanza el reloj fotograma a fotograma (30 por segundo): tareas que vencen y Heartbeat.
local function advance(dt)
	local target = CLOCK.now + math.max(dt or 0, 0)
	local frames = math.max(math.ceil((target - CLOCK.now) / FRAME - 1e-9), 1)
	local start = CLOCK.now
	for i = 1, frames do
		local t = math.min(start + i * FRAME, target)
		if i == frames then
			t = target
		end
		runDue(t)
		CLOCK.now = t
		for _, signal in HEARTBEATS do
			signal:Fire(FRAME)
		end
		runDue(CLOCK.now)
	end
	CLOCK.now = target
end

local function asThread(f)
	return if type(f) == "thread" then f else coroutine.create(f)
end

local task = {}
function task.spawn(f, ...)
	local co = asThread(f)
	resume(co, ...)
	return co
end
function task.defer(f, ...)
	local co = asThread(f)
	push(CLOCK.now, co, table.pack(...))
	return co
end
function task.delay(d, f, ...)
	local co = asThread(f)
	push(CLOCK.now + (d or 0), co, table.pack(...))
	return co
end
function task.wait(d)
	d = d or 0
	local co = coroutine.running()
	if co ~= MAIN and coroutine.isyieldable() then
		local start = CLOCK.now
		push(CLOCK.now + d, co, { n = 0 })
		coroutine.yield()
		return CLOCK.now - start
	end
	advance(d)
	return d
end
function task.cancel(co)
	for i = #queue, 1, -1 do
		if queue[i].co == co then
			table.remove(queue, i)
		end
	end
end

local fakeOs = setmetatable({
	clock = function()
		return CLOCK.now
	end,
	time = function(t)
		if t then
			return realOs.time(t)
		end
		return CLOCK.base + math.floor(CLOCK.now)
	end,
}, { __index = realOs })

------------------------------------------------------------------ TIPOS DE DATOS
local Vector3 = {}
local V3 = {}
V3.__index = function(v, key)
	if key == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif key == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return if m > 0 then Vector3.new(v.X / m, v.Y / m, v.Z / m) else Vector3.new(0, 0, 0)
	end
	return V3[key]
end
function Vector3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __kind = "Vector3" }, V3)
end
V3.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__unm = function(a) return Vector3.new(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	if type(b) == "number" then return Vector3.new(a.X * b, a.Y * b, a.Z * b) end
	return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b) return Vector3.new(a.X / b, a.Y / b, a.Z / b) end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.__tostring = function(v) return string.format("(%g, %g, %g)", v.X, v.Y, v.Z) end
function V3:Lerp(b, t) return self + (b - self) * t end
function V3:Dot(b) return self.X * b.X + self.Y * b.Y + self.Z * b.Z end
function V3:Cross(b)
	return Vector3.new(self.Y * b.Z - self.Z * b.Y, self.Z * b.X - self.X * b.Z, self.X * b.Y - self.Y * b.X)
end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.one = Vector3.new(1, 1, 1)
Vector3.yAxis = Vector3.new(0, 1, 0)
Vector3.xAxis = Vector3.new(1, 0, 0)
Vector3.zAxis = Vector3.new(0, 0, 1)

local CF = {}
local CFrame = {}
CF.__index = function(c, key)
	if key == "LookVector" then return Vector3.new(0, 0, -1) end
	if key == "Rotation" then return c end
	return CF[key]
end
function CFrame.new(x, y, z)
	local p = if type(x) == "table" then x else Vector3.new(x, y, z)
	return setmetatable({ Position = p, __kind = "CFrame" }, CF)
end
function CFrame.lookAt(p) return CFrame.new(p) end
function CFrame.Angles() return CFrame.new(0, 0, 0) end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
CFrame.identity = CFrame.new(0, 0, 0)
CF.__mul = function(a, b)
	if type(b) == "table" and b.__kind == "Vector3" then return a.Position + b end
	return a
end
CF.__add = function(a, v) return CFrame.new(a.Position + v) end
CF.__sub = function(a, v) return CFrame.new(a.Position - v) end
function CF:Inverse() return self end
function CF:PointToWorldSpace(v) return self.Position + v end
function CF:PointToObjectSpace(v) return v - self.Position end
function CF:ToWorldSpace(c) return c end

local Color3 = {}
local C3 = {}
C3.__index = C3
function Color3.new(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0, __kind = "Color3" }, C3) end
function C3:Lerp(o, t) return Color3.new(self.R + (o.R - self.R) * t, self.G + (o.G - self.G) * t, self.B + (o.B - self.B) * t) end
function Color3.fromRGB(r, g, b) return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end
function Color3.fromHSV(h, s, v) return Color3.new(h, s, v) end

local function enumType(typeName)
	return setmetatable({}, {
		__index = function(self, item)
			local value = setmetatable({ Name = item, EnumType = typeName }, {
				__tostring = function() return "Enum." .. typeName .. "." .. item end,
			})
			rawset(self, item, value)
			return value
		end,
	})
end
local Enum = setmetatable({}, {
	__index = function(self, typeName)
		local value = enumType(typeName)
		rawset(self, typeName, value)
		return value
	end,
})

local function newRandom(seed)
	local state = (seed or 12345) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	local r = {}
	local function step()
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
	function r:NextNumber(a, b)
		local x = step()
		if a then
			return a + (b - a) * x
		end
		return x
	end
	function r:NextInteger(a, b)
		return a + math.floor(step() * (b - a + 1))
	end
	return r
end
local randomSeed = 1
local Random = {
	new = function(seed)
		if seed == nil then
			randomSeed += 1
			seed = randomSeed * 7919
		end
		return newRandom(seed)
	end,
}

------------------------------------------------------------------ SEÑALES
local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(fn)
		local entry = { fn = fn, on = true }
		table.insert(self.handlers, entry)
		return {
			Connected = true,
			Disconnect = function(c)
				entry.on = false
				c.Connected = false
			end,
		}
	end
	signal.Once = function(self, fn)
		local c
		c = self:Connect(function(...)
			c:Disconnect()
			fn(...)
		end)
		return c
	end
	-- Solo para las pruebas: Roblox no deja disparar señales del motor así.
	function signal:Fire(...)
		for _, entry in table.clone(self.handlers) do
			if entry.on then
				task.spawn(entry.fn, ...)
			end
		end
	end
	function signal:Wait()
		return nil
	end
	return signal
end

------------------------------------------------------------------ INSTANCIAS
local SIGNALS = {
	Event = true, OnServerEvent = true, OnClientEvent = true, Triggered = true, Touched = true,
	TouchEnded = true, Heartbeat = true, Stepped = true, PlayerAdded = true, PlayerRemoving = true,
	CharacterAdded = true, CharacterRemoving = true, Changed = true, AncestryChanged = true,
	Died = true, ChildAdded = true, ChildRemoved = true, PromptShown = true, PromptHidden = true,
	Destroying = true, PostSimulation = true, PreSimulation = true,
}
local IS_A = {
	Part = { BasePart = true, PVInstance = true }, MeshPart = { BasePart = true, PVInstance = true },
	Model = { PVInstance = true }, Player = {}, Folder = {}, Tool = { BackpackItem = true },
	RemoteEvent = {}, RemoteFunction = {}, BindableEvent = {}, ProximityPrompt = {}, Humanoid = {},
	NumberValue = { ValueBase = true }, IntValue = { ValueBase = true }, StringValue = { ValueBase = true },
	BoolValue = { ValueBase = true }, ObjectValue = { ValueBase = true }, ModuleScript = { LuaSourceContainer = true },
}

local tagged = {} -- [tag] = { [instance] = true }
local Instance = {}
local I = {}
local function children(self)
	return rawget(self, "__children")
end
I.__index = function(self, key)
	local method = I[key]
	if method then
		return method
	end
	if SIGNALS[key] then
		local s = newSignal()
		rawset(self, key, s)
		return s
	end
	-- Hijo con ese nombre (como en Roblox: workspace.Rock).
	for _, child in children(self) do
		if child.Name == key then
			return child
		end
	end
	return nil
end
I.__newindex = function(self, key, value)
	if key == "Parent" then
		local old = rawget(self, "__parent")
		if old then
			local list = children(old)
			local i = table.find(list, self)
			if i then
				table.remove(list, i)
			end
		end
		rawset(self, "__parent", value)
		if value then
			table.insert(children(value), self)
		end
		return
	end
	rawset(self, "__props", rawget(self, "__props") or {})
	rawset(self, key, value)
end
I.__tostring = function(self)
	return self.Name
end
-- Parent se guarda aparte para poder interceptar su escritura.
local function parentOf(self)
	return rawget(self, "__parent")
end
function I:GetAttribute(name)
	return rawget(self, "__attrs")[name]
end
function I:SetAttribute(name, value)
	local attrs = rawget(self, "__attrs")
	local changed = attrs[name] ~= value
	attrs[name] = value
	local signals = rawget(self, "__attrSignals")
	if changed and signals and signals[name] then
		signals[name]:Fire()
	end
end
function I:GetAttributeChangedSignal(name)
	local signals = rawget(self, "__attrSignals")
	if not signals then
		signals = {}
		rawset(self, "__attrSignals", signals)
	end
	signals[name] = signals[name] or newSignal()
	return signals[name]
end
function I:GetAttributes()
	return table.clone(rawget(self, "__attrs"))
end
function I:HasTag(tag)
	return tagged[tag] ~= nil and tagged[tag][self] == true
end
function I:AddTag(tag)
	tagged[tag] = tagged[tag] or {}
	tagged[tag][self] = true
end
function I:RemoveTag(tag)
	if tagged[tag] then
		tagged[tag][self] = nil
	end
end
function I:GetTags()
	local list = {}
	for tag, set in tagged do
		if set[self] then
			table.insert(list, tag)
		end
	end
	return list
end
function I:GetChildren()
	return table.clone(children(self))
end
function I:GetDescendants()
	local list = {}
	local function walk(node)
		for _, child in children(node) do
			table.insert(list, child)
			walk(child)
		end
	end
	walk(self)
	return list
end
function I:FindFirstChild(name, recursive)
	for _, child in children(self) do
		if child.Name == name then
			return child
		end
	end
	if recursive then
		for _, child in children(self) do
			local found = child:FindFirstChild(name, true)
			if found then
				return found
			end
		end
	end
	return nil
end
function I:WaitForChild(name)
	return self:FindFirstChild(name)
end
function I:IsA(className)
	local own = rawget(self, "ClassName")
	return className == "Instance" or own == className or (IS_A[own] ~= nil and IS_A[own][className] == true)
end
function I:FindFirstChildOfClass(className)
	for _, child in children(self) do
		if child.ClassName == className then
			return child
		end
	end
	return nil
end
function I:FindFirstChildWhichIsA(className)
	for _, child in children(self) do
		if child:IsA(className) then
			return child
		end
	end
	return nil
end
function I:FindFirstAncestorOfClass(className)
	local node = parentOf(self)
	while node do
		if node.ClassName == className then
			return node
		end
		node = parentOf(node)
	end
	return nil
end
function I:IsDescendantOf(other)
	local node = parentOf(self)
	while node do
		if node == other then
			return true
		end
		node = parentOf(node)
	end
	return false
end
function I:Destroy()
	for tag, set in tagged do
		set[self] = nil
	end
	self.Parent = nil
	rawset(self, "__destroyed", true)
end
function I:ClearAllChildren()
	for _, child in self:GetChildren() do
		child:Destroy()
	end
end
function I:GetFullName()
	local names, node = {}, self
	while node do
		table.insert(names, 1, node.Name)
		node = parentOf(node)
	end
	return table.concat(names, ".")
end
function I:PivotTo(cf)
	local root = self:FindFirstChild("HumanoidRootPart")
	if root then
		root.Position = cf.Position
	end
	rawset(self, "__pivot", cf)
end
function I:GetPivot()
	local root = self:FindFirstChild("HumanoidRootPart")
	if root then
		return CFrame.new(root.Position)
	end
	return rawget(self, "__pivot") or CFrame.new(rawget(self, "Position") or Vector3.zero)
end
-- Remotos y eventos: lo que se envía a clientes queda en WORLD.sent.
local SENT = {}
function I:FireClient(player, ...)
	table.insert(SENT, { remote = self.Name, player = player, args = table.pack(...) })
end
function I:FireAllClients(...)
	table.insert(SENT, { remote = self.Name, player = "all", args = table.pack(...) })
end
function I:Fire(...)
	self.Event:Fire(...)
end
function I:EquipTool(tool)
	tool.Parent = parentOf(self)
end
function I:UnequipTools() end
function I:LoadAnimation()
	return { Play = function() end, Stop = function() end, AdjustSpeed = function() end }
end

function Instance.new(className, parent)
	local self = setmetatable({
		ClassName = className, Name = className, __children = {}, __attrs = {},
	}, I)
	if className == "Part" or className == "MeshPart" then
		rawset(self, "Position", Vector3.zero)
		rawset(self, "Size", Vector3.new(4, 4, 4))
		rawset(self, "Anchored", true)
	elseif className == "Humanoid" then
		rawset(self, "Health", 100)
		rawset(self, "MaxHealth", 100)
		rawset(self, "WalkSpeed", 16)
	elseif className == "ProximityPrompt" then
		rawset(self, "MaxActivationDistance", 10)
		rawset(self, "Enabled", true)
	elseif className == "NumberValue" or className == "IntValue" then
		rawset(self, "Value", 0)
	end
	if parent then
		self.Parent = parent
	end
	return self
end
Instance.parentOf = parentOf

-- Parent y CFrame se leen como propiedad.
local baseIndex = I.__index
I.__index = function(self, key)
	if key == "Parent" then
		return rawget(self, "__parent")
	elseif key == "CFrame" then
		local p = rawget(self, "Position")
		return if p then CFrame.new(p) else nil
	end
	return baseIndex(self, key)
end

local function typeof(x)
	if type(x) == "table" then
		if getmetatable(x) == I then
			return "Instance"
		elseif x.__kind then
			return x.__kind
		elseif getmetatable(x) and rawget(x, "EnumType") then
			return "EnumItem"
		end
	end
	return type(x)
end

------------------------------------------------------------------ MÓDULOS
-- Referencia a un ModuleScript o carpeta de studio/src por ruta ("server/Services/GameService").
local REF = {}
local refs = {}
local function ref(path)
	local found = refs[path]
	if found then
		return found
	end
	local self = setmetatable({ __path = path }, REF)
	refs[path] = self
	return self
end
REF.__index = function(self, key)
	local path = rawget(self, "__path")
	if key == "Name" then
		return if path == "shared" then "Shared" else path:match("([^/]+)$")
	elseif key == "ClassName" then
		return "ModuleScript"
	elseif key == "Parent" then
		local up = path:match("^(.*)/[^/]+$")
		return up and ref(up) or nil
	elseif key == "WaitForChild" or key == "FindFirstChild" then
		return function(_, name)
			return ref(path .. "/" .. name)
		end
	elseif key == "IsA" then
		return function(_, c)
			return c == "ModuleScript" or c == "Instance"
		end
	elseif key == "GetChildren" then
		return function()
			local list, prefix = {}, path .. "/"
			for p in SOURCES do
				if p:sub(1, #prefix) == prefix and not p:sub(#prefix + 1):find("/") then
					table.insert(list, ref(p))
				end
			end
			return list
		end
	end
	return ref(path .. "/" .. key)
end
REF.__tostring = function(self)
	return rawget(self, "__path")
end

------------------------------------------------------------------ MUNDO
-- Un «servidor» con sus servicios, jugadores y módulos cargados. backend = DataStore compartido
-- entre mundos (dos servidores de la misma experiencia).
local H = { CLOCK = CLOCK, Vector3 = Vector3, Instance = Instance, typeof = typeof }

function H.newBackend()
	return { stores = {}, writes = 0, failNext = 0 }
end

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[deepCopy(k)] = deepCopy(v)
	end
	return out
end
H.deepCopy = deepCopy

local function newStore(backend, name)
	local data = backend.stores[name] or {}
	backend.stores[name] = data
	local store = {}
	function store:UpdateAsync(key, transform)
		if backend.failNext > 0 then
			backend.failNext -= 1
			error("DataStore: fallo simulado")
		end
		local old = deepCopy(data[key]) -- como al leer de la red: una copia
		local new = transform(old, { GetUserIds = function() return {} end, GetMetadata = function() return {} end })
		if new == nil then
			return nil
		end
		data[key] = deepCopy(new) -- como al guardar: otra copia
		backend.writes += 1
		return deepCopy(new)
	end
	function store:GetAsync(key)
		return deepCopy(data[key])
	end
	function store:SetAsync(key, value)
		data[key] = deepCopy(value)
		backend.writes += 1
	end
	function store:RemoveAsync(key)
		data[key] = nil
	end
	return store, data
end

function H.world(opts)
	opts = opts or {}
	local W = { sent = SENT, analytics = {}, kicked = {}, closers = {}, backend = opts.backend or H.newBackend() }
	local services = {}
	local game = Instance.new("DataModel")
	rawset(game, "Name", "Drillverse")
	local workspace = Instance.new("Workspace", game)
	rawset(workspace, "Name", "Workspace")
	services.Workspace = workspace
	local function service(name)
		local s = services[name]
		if s then
			return s
		end
		s = Instance.new(name, game)
		services[name] = s
		if name == "Players" then
			rawset(s, "MaxPlayers", 20)
			function s:GetPlayers()
				local list = {}
				for _, child in children(self) do
					if child.ClassName == "Player" then
						table.insert(list, child)
					end
				end
				return list
			end
			function s:GetPlayerByUserId(id)
				for _, p in self:GetPlayers() do
					if p.UserId == id then
						return p
					end
				end
				return nil
			end
			function s:GetPlayerFromCharacter(model)
				for _, p in self:GetPlayers() do
					if p.Character == model then
						return p
					end
				end
				return nil
			end
		elseif name == "CollectionService" then
			function s:GetTagged(tag)
				local list = {}
				for inst in tagged[tag] or {} do
					table.insert(list, inst)
				end
				return list
			end
			function s:AddTag(inst, tag) inst:AddTag(tag) end
			function s:RemoveTag(inst, tag) inst:RemoveTag(tag) end
			function s:HasTag(inst, tag) return inst:HasTag(tag) end
			function s:GetInstanceAddedSignal() return newSignal() end
			function s:GetInstanceRemovedSignal() return newSignal() end
		elseif name == "RunService" then
			function s:IsStudio() return opts.studio ~= false end
			function s:IsServer() return true end
			function s:IsClient() return false end
			function s:IsRunning() return true end
			table.insert(HEARTBEATS, s.Heartbeat)
		elseif name == "DataStoreService" then
			function s:GetDataStore(storeName)
				if opts.noDataStore then
					error("Studio sin acceso a API Services")
				end
				return (newStore(W.backend, storeName))
			end
			function s:GetOrderedDataStore(storeName)
				return (newStore(W.backend, "ordered:" .. storeName))
			end
		elseif name == "HttpService" then
			local n = 0
			function s:GenerateGUID()
				n += 1
				return string.format("guid-%s-%d", tostring(opts.name or "srv"), n)
			end
			function s:JSONEncode(v) return tostring(v) end
		elseif name == "AnalyticsService" then
			function s:LogCustomEvent(player, eventName, value, fields)
				table.insert(W.analytics, { kind = "custom", player = player, name = eventName, value = value, fields = fields })
			end
			function s:LogOnboardingFunnelStepEvent(player, step, stepName, fields)
				table.insert(W.analytics, { kind = "funnel", player = player, step = step, name = stepName, fields = fields })
			end
			function s:LogEconomyEvent(player, ...)
				table.insert(W.analytics, { kind = "economy", player = player, args = table.pack(...) })
			end
			function s:LogProgressionEvent(player, ...)
				table.insert(W.analytics, { kind = "progression", player = player, args = table.pack(...) })
			end
		elseif name == "MarketplaceService" then
			function s:UserOwnsGamePassAsync() return false end
			function s:PlayerOwnsAsset() return false end
		elseif name == "TeleportService" then
			function s:TeleportAsync() error("sin teleport en la prueba") end
		end
		return s
	end
	function game:GetService(name)
		return service(name)
	end
	function game:BindToClose(fn)
		table.insert(W.closers, fn)
	end
	rawset(game, "PlaceId", opts.placeId or 105066796348766)
	rawset(game, "JobId", opts.name or "srv")
	rawset(game, "Workspace", workspace)

	local ReplicatedStorage = service("ReplicatedStorage")
	-- Shared es una carpeta de módulos de studio/src/shared.
	local shared = ref("shared")
	table.insert(children(ReplicatedStorage), shared)

	local LOADED, STUBS = {}, opts.stubs or {}
	W.STUBS, W.LOADED = STUBS, LOADED
	local G = setmetatable({}, { __index = _G })
	local function requireRef(target)
		local path = if type(target) == "table" then rawget(target, "__path") else nil
		if not path then
			error("require de algo que no es un módulo: " .. tostring(target), 2)
		end
		if STUBS[path] ~= nil then
			return STUBS[path]
		end
		local done = LOADED[path]
		if done ~= nil then
			return done
		end
		local source = SOURCES[path]
		if not source then
			error("no hay código para el módulo " .. path, 2)
		end
		local fn, err = loadstring(source, "@" .. path)
		if not fn then
			error("no compila " .. path .. ": " .. tostring(err))
		end
		setfenv(fn, setmetatable({ script = ref(path) }, { __index = G }))
		local result = fn()
		LOADED[path] = result
		return result
	end
	G.game = game
	G.workspace = workspace
	G.require = requireRef
	G.Instance = Instance
	G.Vector3 = Vector3
	G.CFrame = CFrame
	G.Color3 = Color3
	G.Enum = Enum
	G.Random = Random
	G.task = task
	G.os = fakeOs
	G.typeof = typeof
	G.tick = function() return CLOCK.base + CLOCK.now end
	G.time = function() return CLOCK.now end
	G.warn = function(...)
		local parts = table.pack(...)
		for i = 1, parts.n do
			parts[i] = tostring(parts[i])
		end
		table.insert(W.warnings, table.concat(parts, " "))
	end
	G.wait = task.wait
	G.delay = task.delay
	G.spawn = task.defer
	G.UDim2 = { new = function() return {} end, fromScale = function() return {} end, fromOffset = function() return {} end }
	G.TweenInfo = { new = function() return {} end }
	G.NumberSequence = { new = function() return {} end }
	G.ColorSequence = { new = function() return {} end }
	G.NumberRange = { new = function() return {} end }
	G.BrickColor = { new = function(n) return { Name = n } end }
	G.PhysicalProperties = { new = function() return {} end }
	G.DateTime = { now = function() return { UnixTimestamp = CLOCK.base + math.floor(CLOCK.now) } end }
	W.warnings = {}
	W.G = G
	W.game = game
	W.workspace = workspace
	W.service = service
	W.G = G -- globales que ven los módulos de este mundo (p. ej. un doble de Content)
	W.ref = ref
	function W.require(path)
		return requireRef(ref(path))
	end
	W.Players = service("Players")

	-- Jugador conectado. opts: userId, name, position, teleportData, noCharacter
	local userIds = 0
	function W.newPlayer(p)
		p = p or {}
		userIds += 1
		local player = Instance.new("Player")
		rawset(player, "Name", p.name or ("Jugador" .. (p.userId or userIds)))
		rawset(player, "UserId", p.userId or (1000 + userIds))
		rawset(player, "DisplayName", player.Name)
		rawset(player, "AccountAge", 30)
		local join = { TeleportData = p.teleportData }
		function player:GetJoinData()
			return join
		end
		function player:Kick(message)
			table.insert(W.kicked, { player = self, message = message })
			rawset(self, "__kicked", message)
		end
		function player:IsInGroup() return false end
		function player:GetRankInGroup() return 0 end
		Instance.new("Folder", player).Name = "Backpack"
		Instance.new("Folder", player).Name = "PlayerGui"
		if not p.noCharacter then
			W.giveCharacter(player, p.position or Vector3.new(0, 5, 0))
		end
		player.Parent = W.Players
		W.Players.PlayerAdded:Fire(player)
		return player
	end
	function W.giveCharacter(player, position)
		local model = Instance.new("Model")
		model.Name = player.Name
		local root = Instance.new("Part", model)
		root.Name = "HumanoidRootPart"
		root.Position = position
		root.AssemblyLinearVelocity = Vector3.zero
		local humanoid = Instance.new("Humanoid", model)
		humanoid.Name = "Humanoid"
		model.Parent = workspace
		rawset(player, "Character", model)
		player.CharacterAdded:Fire(model)
		return model
	end
	function W.removePlayer(player)
		W.Players.PlayerRemoving:Fire(player)
		player.Parent = nil
	end
	function W.close()
		for _, fn in W.closers do
			fn()
		end
	end
	return W
end

-- Mensajes enviados a un jugador por un remoto concreto desde la marca `from`.
function H.sent(remote, player, from)
	local list = {}
	for i = (from or 0) + 1, #SENT do
		local item = SENT[i]
		if item.remote == remote and (player == nil or item.player == player) then
			table.insert(list, item.args)
		end
	end
	return list
end
function H.mark()
	return #SENT
end
H.run = task.wait -- avanza el reloj y ejecuta lo que toque
H.task = task
H.schedErrors = schedErrors

------------------------------------------------------------------ PRUEBAS
local results = { pass = 0, fail = 0, failed = {} }
H.results = results

function H.reset()
	table.clear(queue)
	table.clear(HEARTBEATS)
	table.clear(tagged)
	table.clear(SENT)
	table.clear(schedErrors)
	CLOCK.now = 1000
	randomSeed = 1
	math.randomseed(20261218)
end

function H.case(name, fn)
	H.reset()
	local ok, err = xpcall(fn, function(e)
		return tostring(e) .. "\n" .. debug.traceback("", 2)
	end)
	if ok and #schedErrors > 0 then
		ok, err = false, "error dentro de una tarea: " .. schedErrors[1]
	end
	if ok then
		results.pass += 1
		print("  ok    " .. name)
	else
		results.fail += 1
		table.insert(results.failed, name)
		local first = tostring(err):match("^[^\n]*")
		print("  FALLA " .. name .. "\n        " .. first)
	end
end

function H.eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: esperaba %s y hay %s", label or "valor", tostring(expected), tostring(actual)), 2)
	end
end

function H.near(actual, expected, tolerance, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > (tolerance or 1e-9) then
		error(string.format("%s: esperaba %s y hay %s", label or "valor", tostring(expected), tostring(actual)), 2)
	end
end

function H.truthy(value, label)
	if not value then
		error((label or "condición") .. " no se cumple", 2)
	end
end

function H.finish(title)
	print(string.format("\n%s: %d bien, %d fallan", title, results.pass, results.fail))
	if results.fail > 0 then
		for _, name in results.failed do
			print("  · " .. name)
		end
		error("hay pruebas que fallan", 0)
	end
	print("OK")
end

-- Busca cualquier número no finito o negativo en saldos y contadores de la partida.
function H.badNumbers(data)
	local bad = {}
	for _, key in { "coins", "lifetimeEarned", "backpackCount", "tuercas", "tickets", "rocksBroken", "drill", "zones" } do
		local v = data[key]
		if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge or v < 0 then
			table.insert(bad, key .. "=" .. tostring(v))
		end
	end
	for kind, level in data.upgrades or {} do
		if type(level) ~= "number" or level ~= level or level < 0 then
			table.insert(bad, "upgrades." .. kind .. "=" .. tostring(level))
		end
	end
	return bad
end

------------------------------------------------------------------ SERVIDOR DE DRILLVERSE
-- Monta GameService y DataService reales (y TutorialService si opts.tutorial) con dobles de
-- mapa, misiones, mecánicas, vetas, parcelas y modelos. Lo que hacen los dobles queda en W.calls.
-- opts.backend comparte el DataStore con otro mundo (otro servidor).
function H.server(opts)
	opts = opts or {}
	local W = H.world(opts)
	local calls = {}
	W.calls = calls
	local function record(name)
		return function(...)
			table.insert(calls, { name = name, args = table.pack(...) })
		end
	end
	local Fields = W.require("shared/Config/Fields")
	local function prompted(position, distance)
		local part = Instance.new("Part", W.workspace)
		part.Position = position
		local prompt = Instance.new("ProximityPrompt", part)
		prompt.MaxActivationDistance = distance or 10
		return part
	end
	-- Puesto de VENDER en (80, 5, 8) con prompt; alfombra en (60, 1, 8) sin prompt.
	local sellPoint = prompted(Vector3.new(80, 5, 8))
	sellPoint.Name = "Vender"
	local sellPad = Instance.new("Part", W.workspace)
	sellPad.Name = "AlfombraVender"
	sellPad.Position = Vector3.new(60, 1, 8)
	W.sellPoint, W.sellPad = sellPoint, sellPad
	W.STUBS["server/Services/MapService"] = {
		sellPoints = { sellPoint }, sellPad = sellPad, shops = {}, chests = {}, plots = {}, water = {},
		defOf = function(rock)
			local field = Fields[rock:GetAttribute("FieldId") or 1]
			return field.rocks[rock:GetAttribute("RockIndex") or 1]
		end,
		updateRockLabel = function() end,
		respawnLater = record("respawnLater"),
		rescueCFrame = function() return CFrame.new(0, 5, 0) end,
	}
	W.STUBS["server/Services/MissionService"] = opts.mission or {
		start = function() end, event = record("mission.event"), progress = record("mission.progress"),
		sync = function() end, syncNow = function() end, tryUnlock = function() end, playerLoaded = record("mission.playerLoaded"),
	}
	W.STUBS["server/Services/MechanicsService"] = {
		start = function() end, broken = function() return 1 end, damaged = function() end,
		hitMultiplier = function() return 1 end, thawed = function() end,
	}
	W.STUBS["server/Services/VeinService"] = {
		rockBroken = function() end, collected = function() end, discovered = record("vein.discovered"),
		luckOf = function() return {} end,
	}
	W.STUBS["server/Services/PlotService"] = {
		assign = function() end, rockBroken = function() end, release = function() end,
		ownerOf = function() return nil end, refresh = function() end,
	}
	W.STUBS["server/Services/CartService"] = { leave = function() end }
	W.STUBS["shared/Models"] = {
		drillTool = function(def)
			local tool = Instance.new("Tool")
			tool.Name = def.name
			tool:SetAttribute("DrillId", def.id)
			return tool
		end,
		applySkin = function() end,
	}
	for path, stub in opts.extraStubs or {} do
		W.STUBS[path] = stub
	end
	if opts.realMissions then
		W.STUBS["server/Services/MissionService"] = nil
		W.Missions = W.require("server/Services/MissionService")
	end
	W.Onboarding = W.require("server/Services/Onboarding")
	W.DS = W.require("server/Services/DataService")
	if opts.tutorial then
		W.TS = W.require("server/Services/TutorialService")
		W.TS.start()
	end
	W.GS = W.require("server/Services/GameService")
	W.GS.start()
	W.remotes = W.GS.remotes
	W.Formulas = W.require("shared/Formulas")
	W.Fields = Fields

	function W.join(p)
		local player = W.newPlayer(p)
		H.run(0)
		return player, W.DS.get(player)
	end
	function W.leave(player)
		W.removePlayer(player)
		H.run(0)
	end
	-- Llama al RemoteFunction Request como lo haría el cliente.
	function W.request(player, action, arg)
		local result
		task.spawn(function()
			result = table.pack(W.remotes.Request.OnServerInvoke(player, action, arg))
		end)
		H.run(0)
		return table.unpack(result or {}, 1, result and result.n or 0)
	end
	function W.moveTo(player, position)
		player.Character.HumanoidRootPart.Position = position
	end
	-- Roca de la zona fieldId (por defecto la primera de la Pradera) junto al jugador.
	function W.rock(player, o)
		o = o or {}
		local field = Fields[o.field or 1]
		local def = field.rocks[o.index or 1]
		local rock = Instance.new("Part", W.workspace)
		rock.Name = def.id
		rock.Position = o.position or (player.Character.HumanoidRootPart.Position + Vector3.new(3, 0, 0))
		rock:SetAttribute("FieldId", field.id)
		rock:SetAttribute("RockIndex", o.index or 1)
		rock:SetAttribute("HP", o.hp or 1)
		rock:SetAttribute("Value", o.value or def.value)
		if o.owner then
			rock:SetAttribute("OwnerId", o.owner)
		end
		rock:AddTag("Rock")
		return rock, def
	end
	-- Mete en la mochila n minerales de valor v (sin pasar por las tiradas).
	function W.fill(data, n, value, shiny)
		local key = "test@" .. tostring(value)
		local bag = data.backpack[key] or { normal = 0, shiny = 0, value = value }
		data.backpack[key] = bag
		if shiny then
			bag.shiny += n
		else
			bag.normal += n
		end
		data.backpackCount += n
	end
	return W
end

-- os.time() del mundo de mentira (las pruebas corren fuera de él y su os.time es el real).
function H.time()
	return CLOCK.base + math.floor(CLOCK.now)
end
