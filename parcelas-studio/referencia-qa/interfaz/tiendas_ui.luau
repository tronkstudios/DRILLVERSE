-- Prueba de las tiendas (DrillShop, RobotShop, RobuxShop) y de PanelNav sin Studio.
-- tests/luau/tiendas_ui.py le pone delante SOURCES (código real de studio/src como texto) e
-- ICON_NAMES (iconos que existen en Shared.Icons). Ejecuta create, render y los clics de verdad
-- sobre un doble de interfaz y mide la geometría de diseño: solapes, cosas fuera de su caja,
-- tamaño de los botones en un móvil en horizontal y en un PC.
-- Qué NO comprueba: el dibujo real, el ancho real de los textos, el 3D ni la entrada táctil.

------------------------------------------------------------------ TIPOS BÁSICOS
local function class(name, fields)
	local mt = {}
	mt.__index = mt
	mt.__type = name
	for k, v in fields or {} do
		mt[k] = v
	end
	return mt
end

local V2 = class("Vector2")
V2.__add = function(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end
V2.__sub = function(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end
V2.__mul = function(a, b) if type(b) == "number" then return Vector2.new(a.X * b, a.Y * b) end return Vector2.new(a.X * b.X, a.Y * b.Y) end
V2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
V2.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y)
	end
	return rawget(V2, k)
end
Vector2 = { new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end }
Vector2.zero = Vector2.new(0, 0)

local V3 = class("Vector3")
V3.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__mul = function(a, b) if type(b) == "number" then return Vector3.new(a.X * b, a.Y * b, a.Z * b) end return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
V3.__unm = function(a) return Vector3.new(-a.X, -a.Y, -a.Z) end
Vector3 = { new = function(x, y, z)
	local v = setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3)
	rawset(v, "Magnitude", math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z))
	return v
end }

V3.__index = function(v, k)
	if k == "Unit" then
		local m = rawget(v, "Magnitude")
		return Vector3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return rawget(V3, k)
end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
Vector3.zero = Vector3.new(0, 0, 0)
Vector3.one = Vector3.new(1, 1, 1)

local CF = class("CFrame")
CF.__mul = function(a, b)
	if getmetatable(b) == V3 then
		return a.Position + b
	end
	return a
end
CFrame = {
	new = function(x, y, z)
		if type(x) == "table" then -- CFrame.new(Vector3)
			x, y, z = x.X, x.Y, x.Z
		end
		return setmetatable({ Position = Vector3.new(x or 0, y or 0, z or 0), LookVector = Vector3.new(0, 0, -1), RightVector = Vector3.new(1, 0, 0) }, CF)
	end,
}
CFrame.Angles = function() return CFrame.new() end
CFrame.lookAt = function(p) return CFrame.new(p.X, p.Y, p.Z) end

local UD = class("UDim")
UD.__eq = function(a, b) return a.Scale == b.Scale and a.Offset == b.Offset end
UDim = { new = function(s, o) return setmetatable({ Scale = s or 0, Offset = o or 0 }, UD) end }
local UD2 = class("UDim2")
UD2.__add = function(a, b) return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end
UD2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
UDim2 = { new = function(xs, xo, ys, yo)
	if type(xs) == "table" then -- UDim2.new(UDim, UDim)
		return setmetatable({ X = xs, Y = xo or UDim.new() }, UD2)
	end
	return setmetatable({ X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }, UD2)
end }
UDim2.fromOffset = function(x, y) return UDim2.new(0, x or 0, 0, y or 0) end
UDim2.fromScale = function(x, y) return UDim2.new(x or 0, 0, y or 0, 0) end

local C3 = class("Color3", {
	Lerp = function(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end,
	ToHSV = function(c)
		local high, low = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
		local d = high - low
		if d == 0 then
			return 0, 0, high
		end
		local h = if high == c.R then ((c.G - c.B) / d) % 6 elseif high == c.G then (c.B - c.R) / d + 2 else (c.R - c.G) / d + 4
		return h / 6, d / high, high
	end,
})
C3.__eq = function(a, b) return math.abs(a.R - b.R) < 1e-6 and math.abs(a.G - b.G) < 1e-6 and math.abs(a.B - b.B) < 1e-6 end
Color3 = { new = function(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3) end }
Color3.fromRGB = function(r, g, b) return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end
Color3.fromHSV = function(h, s, v) return Color3.new(h, s, v) end
ColorSequence = { new = function(...) return { ... } end }
ColorSequenceKeypoint = { new = function(...) return { ... } end }
NumberSequence = ColorSequence
NumberSequenceKeypoint = ColorSequenceKeypoint
TweenInfo = { new = function(...) return { ... } end }
Font = { new = function(...) return { ... } end }
Rect = { new = function(...) return { ... } end }

Enum = setmetatable({}, { __index = function(enum, typeName)
	local items = setmetatable({}, { __index = function(t, itemName)
		local item = { Name = itemName, EnumType = typeName, Value = 0 }
		rawset(t, itemName, item)
		return item
	end })
	rawset(enum, typeName, items)
	return items
end })

------------------------------------------------------------------ TAREAS
local deferred = {}
local delayed = {}
local clock = 0
task = {}
function task.spawn(f, ...)
	local co = coroutine.create(f)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		error(err)
	end
	return co
end
-- Cada tarea en su propia corrutina (como en Roblox): así puede esperar (Wait, task.wait).
function task.defer(f, ...)
	table.insert(deferred, { function(...) task.spawn(f, ...) end, table.pack(...) })
end
function task.delay(t, f, ...)
	table.insert(delayed, { clock + (t or 0), function(...) task.spawn(f, ...) end, table.pack(...) })
end
function task.wait(t)
	-- Dentro de una tarea: se duerme y advance() la despierta cuando toca.
	local co = coroutine.running()
	if coroutine.isyieldable() then
		table.insert(delayed, { clock + (t or 0), function()
			if coroutine.status(co) == "suspended" then
				local ok, err = coroutine.resume(co)
				if not ok then
					error(err)
				end
			end
		end, table.pack() })
		coroutine.yield()
	end
	return t or 0
end
local function flush()
	for _ = 1, 50 do
		if #deferred == 0 then
			return
		end
		local list = deferred
		deferred = {}
		for _, item in list do
			item[1](table.unpack(item[2], 1, item[2].n))
		end
	end
end
local function advance(seconds)
	-- Paso a paso de 0,1 s para que las tareas que se vuelven a dormir también corran.
	local target = clock + seconds
	repeat
		clock = math.min(target, clock + 0.1)
		local list = delayed
		delayed = {}
		for _, item in list do
			if item[1] <= clock then
				item[2](table.unpack(item[3], 1, item[3].n))
			else
				table.insert(delayed, item)
			end
		end
		flush()
	until clock >= target
end

------------------------------------------------------------------ SEÑALES E INSTANCIAS
local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(fn)
		table.insert(self.handlers, fn)
		local connection = { Connected = true }
		function connection.Disconnect()
			connection.Connected = false
			for i, h in signal.handlers do
				if h == fn then
					table.remove(signal.handlers, i)
					break
				end
			end
		end
		return connection
	end
	function signal:Once(fn)
		local connection
		connection = self:Connect(function(...)
			connection.Disconnect()
			fn(...)
		end)
		return connection
	end
	signal.waiting = {}
	function signal:Wait()
		local co = coroutine.running()
		table.insert(self.waiting, co)
		return coroutine.yield()
	end
	function signal:Fire(...)
		for _, h in table.clone(self.handlers) do
			h(...)
		end
		local waiting = self.waiting
		self.waiting = {}
		for _, co in waiting do
			if coroutine.status(co) == "suspended" then
				local ok, err = coroutine.resume(co, ...)
				if not ok then
					error(err)
				end
			end
		end
	end
	return signal
end

local IS = {
	Frame = { GuiObject = true }, TextLabel = { GuiObject = true }, ImageLabel = { GuiObject = true },
	TextButton = { GuiObject = true, GuiButton = true }, ImageButton = { GuiObject = true, GuiButton = true },
	ScrollingFrame = { GuiObject = true }, ViewportFrame = { GuiObject = true }, CanvasGroup = { GuiObject = true },
	ScreenGui = { LayerCollector = true }, PlayerGui = {}, Part = { BasePart = true, PVInstance = true }, Player = {}, Humanoid = {},
	Model = { PVInstance = true }, Tool = {}, Camera = {}, Folder = {}, ModuleScript = {}, RemoteFunction = {},
	RemoteEvent = {},
}
local EVENTS = {
	Activated = true, MouseEnter = true, MouseLeave = true, MouseButton1Down = true, MouseButton1Up = true,
	MouseButton1Click = true, SelectionGained = true, SelectionLost = true, InputBegan = true, InputEnded = true,
	Changed = true, OnClientEvent = true, Event = true, ChildAdded = true, AncestryChanged = true,
	CharacterRemoving = true, CharacterAdded = true, Pressed = true, Released = true, StateChanged = true, ChildRemoved = true, DescendantAdded = true, DescendantRemoving = true, InputChanged = true, Destroying = true,
}
local DEFAULTS = {
	Visible = true, Interactable = true, Enabled = true, ZIndex = 1, BackgroundTransparency = 0, Rotation = 0, Text = "", LayoutOrder = 0,
	Active = false, ScrollBarThickness = 12,
}

local I = {}
local function make(className)
	local object = {
		__props = { ClassName = className, Name = className, Size = UDim2.new(), Position = UDim2.new(), AnchorPoint = Vector2.new(0, 0) },
		__children = {}, __attributes = {}, __signals = {}, __changed = {}, __attrChanged = {}, __tags = {},
	}
	for k, v in DEFAULTS do
		object.__props[k] = v
	end
	object.__props.Selectable = className == "TextButton" or className == "ImageButton"
	if className == "ScrollingFrame" then
		object.__props.CanvasPosition = Vector2.zero
	elseif className == "UIScale" then
		object.__props.Scale = 1
	elseif className == "UITextSizeConstraint" then
		object.__props.MaxTextSize, object.__props.MinTextSize = 100, 1
	elseif className == "TextLabel" or className == "TextButton" then
		object.__props.TextSize, object.__props.TextTransparency, object.__props.TextStrokeTransparency = 14, 0, 1
	end
	return setmetatable(object, I)
end

local function changed(object, key)
	local s = object.__changed[key]
	if s then
		s:Fire()
	end
end

I.__index = function(self, key)
	local method = rawget(I, key)
	if method then
		return method
	end
	local props = rawget(self, "__props")
	local value = props[key]
	if value ~= nil then
		return value
	end
	if EVENTS[key] then
		local s = self.__signals[key]
		if not s then
			s = newSignal()
			self.__signals[key] = s
		end
		return s
	end
	if key == "TextBounds" then
		return Vector2.new(#(props.Text or "") * 8, 14)
	end
	if key == "AbsoluteCellCount" then
		return Vector2.new(0, 0) -- antes de la primera medida
	end
	if key == "AbsoluteSize" or key == "AbsolutePosition" then
		-- Medida de diseño (sin UIScale) con la misma cuenta que usan las pruebas de geometría.
		if ABS_RECT and IS[props.ClassName] and IS[props.ClassName].GuiObject then
			local x, y, w, h = ABS_RECT(self)
			return if key == "AbsoluteSize" then Vector2.new(w, h) else Vector2.new(x, y)
		end
		return Vector2.new(0, 0)
	end
	for _, child in self.__children do
		if child.__props.Name == key then
			return child
		end
	end
	return nil
end

I.__newindex = function(self, key, value)
	if key == "Parent" then
		local old = self.__props.Parent
		if old == value then
			return
		end
		if old then
			for i, c in old.__children do
				if c == self then
					table.remove(old.__children, i)
					break
				end
			end
		end
		self.__props.Parent = value
		if value then
			table.insert(value.__children, self)
			if value.__onChild then
				value.__onChild(self)
			end
		end
		changed(self, "Parent")
		return
	end
	local before = self.__props[key]
	self.__props[key] = value
	if before ~= value then
		changed(self, key)
	end
end

function I:GetPropertyChangedSignal(key)
	local s = self.__changed[key]
	if not s then
		s = newSignal()
		self.__changed[key] = s
	end
	return s
end
function I:GetAttributeChangedSignal(key)
	local s = self.__attrChanged[key]
	if not s then
		s = newSignal()
		self.__attrChanged[key] = s
	end
	return s
end
function I:GetAttribute(key) return self.__attributes[key] end
function I:SetAttribute(key, value)
	local before = self.__attributes[key]
	self.__attributes[key] = value
	if before ~= value and self.__attrChanged[key] then
		self.__attrChanged[key]:Fire()
	end
end
function I:IsA(name)
	local own = self.__props.ClassName
	return name == "Instance" or own == name or (IS[own] ~= nil and IS[own][name] == true)
end
function I:GetChildren() return table.clone(self.__children) end
function I:GetDescendants()
	local out = {}
	local function walk(o)
		for _, c in o.__children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function I:FindFirstChild(name, recursive)
	for _, c in (if recursive then self:GetDescendants() else self.__children) do
		if c.__props.Name == name then
			return c
		end
	end
	return nil
end
function I:WaitForChild(name)
	return assert(self:FindFirstChild(name), "falta " .. name)
end
function I:FindFirstChildOfClass(name)
	for _, c in self.__children do
		if c.__props.ClassName == name then
			return c
		end
	end
	return nil
end
function I:FindFirstChildWhichIsA(name, recursive)
	for _, c in (if recursive then self:GetDescendants() else self.__children) do
		if c:IsA(name) then
			return c
		end
	end
	return nil
end
function I:FindFirstAncestorWhichIsA(name)
	local node = self.__props.Parent
	while node do
		if node:IsA(name) then
			return node
		end
		node = node.__props.Parent
	end
	return nil
end
I.FindFirstAncestorOfClass = I.FindFirstAncestorWhichIsA
function I:IsDescendantOf(other)
	local node = self.__props.Parent
	while node do
		if node == other then
			return true
		end
		node = node.__props.Parent
	end
	return false
end
function I:Destroy() self.Parent = nil end
function I:ClearAllChildren()
	for _, c in table.clone(self.__children) do
		c.Parent = nil
	end
end
function I:AddTag(tag) self.__tags[tag] = true end
function I:HasTag(tag) return self.__tags[tag] == true end
function I:GetBoundingBox() return CFrame.new(), Vector3.new(2, 2, 2) end
function I:Fire(...) self.Event:Fire(...) end -- BindableEvent
function I:PivotTo(cf) -- un personaje: mueve su raíz
	local root = self:FindFirstChild("HumanoidRootPart")
	if root then
		root.Position = cf.Position
	end
	self.__props.Pivot = cf
end
OverlapParams = { new = function() return {} end }
-- typeof de Roblox para los dobles: instancias, Vector3 y CFrame.
function typeof(value)
	local mt = getmetatable(value)
	if mt == I then
		return "Instance"
	elseif mt == V3 then
		return "Vector3"
	elseif mt == CF then
		return "CFrame"
	end
	return type(value)
end
RaycastParams = { new = function() return {} end }

Instance = { new = function(className, parent)
	local object = make(className)
	if parent then
		object.Parent = parent
	end
	return object
end }

------------------------------------------------------------------ SERVICIOS
local SCREEN = Vector2.new(812, 375)
local TOUCH = 44 -- blanco táctil mínimo, en píxeles reales
local camera = make("Camera")
camera.ViewportSize = SCREEN
-- Proyección de mentira: el mundo (x, z) cae en el centro de la pantalla.
camera.WorldToViewportPoint = function(_, position)
	return Vector3.new(SCREEN.X / 2 + position.X, SCREEN.Y / 2, 0), true
end
workspace = make("Folder")
workspace.CurrentCamera = camera

local player = make("Player")
player.Name = "Jugador"
local playerGui = make("PlayerGui")
playerGui.Name = "PlayerGui"
playerGui.Parent = player

local tagged = {}
local tagAdded = newSignal()
local remotesFolder = make("Folder")
remotesFolder.Name = "Remotes"
local robotsCalls = {}
local robotsRemote = make("RemoteFunction")
robotsRemote.Name = "Robots"
function robotsRemote:InvokeServer(...)
	table.insert(robotsCalls, { ... })
end
robotsRemote.Parent = remotesFolder

TWEENS = setmetatable({}, { __mode = "k" })
local services = {
	RunService = { RenderStepped = newSignal(), PreRender = newSignal(), Heartbeat = newSignal(), IsStudio = function() return false end },
	-- Pone el valor final al empezar (las pruebas miran el resultado) y avisa Completed al acabar
	-- su tiempo; si otra animación toma la misma propiedad antes, esta acaba como Cancelled.
	TweenService = { Create = function(_, object, info, goal)
		local tween = { Completed = newSignal(), PlaybackState = Enum.PlaybackState.Begin }
		local function finish(state)
			if tween.PlaybackState == Enum.PlaybackState.Begin or tween.PlaybackState == Enum.PlaybackState.Playing then
				tween.PlaybackState = state
				tween.Completed:Fire(state)
			end
		end
		function tween.Play()
			TWEENS[object] = TWEENS[object] or {}
			for k, v in goal do
				local old = TWEENS[object][k]
				if old and old ~= tween then
					old.cancelled(Enum.PlaybackState.Cancelled)
				end
				TWEENS[object][k] = tween
				object[k] = v
			end
			tween.PlaybackState = Enum.PlaybackState.Playing
			task.delay(type(info) == "table" and info[1] or 0.2, finish, Enum.PlaybackState.Completed)
		end
		tween.cancelled = finish
		function tween.Cancel()
			finish(Enum.PlaybackState.Cancelled)
		end
		return tween
	end },
	Players = { LocalPlayer = player, PlayerRemoving = newSignal(), GetPlayers = function() return { player } end },
	GuiService = {
		ReducedMotionEnabled = false, SelectedObject = nil, TopbarInset = { Min = Vector2.zero, Max = Vector2.zero },
		GetGuiInset = function() return Vector2.zero, Vector2.zero end,
	},
	UserInputService = {
		TouchEnabled = true, KeyboardEnabled = false, GamepadEnabled = false, PreferredInput = Enum.PreferredInput.Touch,
		GetLastInputType = function() return Enum.UserInputType.Touch end,
		GetFocusedTextBox = function() return nil end,
		GetStringForKeyCode = function(_, key) return key.Name end,
		InputBegan = newSignal(), LastInputTypeChanged = newSignal(),
	},
	CollectionService = {
		GetTagged = function(_, tag)
			local out = {}
			for o in tagged[tag] or {} do
				table.insert(out, o)
			end
			return out
		end,
		GetInstanceAddedSignal = function() return tagAdded end,
		GetInstanceRemovedSignal = function() return newSignal() end,
		HasTag = function(_, o, tag) return o:HasTag(tag) end,
		AddTag = function(_, o, tag) o:AddTag(tag) end,
	},
	ContextActionService = {
		bound = {},
		BindActionAtPriority = function(self, name, fn) self.bound[name] = fn end,
		BindAction = function(self, name, fn) self.bound[name] = fn end,
		UnbindAction = function(self, name) self.bound[name] = nil end,
	},
	Lighting = make("Folder"),
	ContentProvider = { PreloadAsync = function() end },
	TextService = { GetTextSize = function(_, text, size) return Vector2.new((utf8.len(text) or #text) * size * 0.52, size) end },
	MarketplaceService = { PromptProductPurchase = function() end, PromptGamePassPurchase = function() end },
}
-- Los servicios de tabla también avisan de cambios (HudLayout escucha TopbarInset y PreferredInput).
for _, service in services do
	service.GetPropertyChangedSignal = function() return newSignal() end
end
for _, service in services do -- señales que no se nombran arriba
	if getmetatable(service) == nil then
		setmetatable(service, { __index = function(t, k)
			for _, tail in { "Released", "Disconnected", "Connected", "Focused", "Opened", "Closed", "Began", "Ended", "Changed", "Removing", "Added" } do
				if string.sub(k, -#tail) == tail then
					local s = newSignal()
					rawset(t, k, s)
					return s
				end
			end
			return nil
		end })
	end
end
local replicated = make("Folder")
replicated.Name = "ReplicatedStorage"
services.ReplicatedStorage = replicated
remotesFolder.Parent = replicated

game = { GetService = function(_, name) return assert(services[name], "servicio sin doble: " .. tostring(name)) end }
game.Players = services.Players

-- AddTag también avisa a CollectionService.
local rawAddTag = I.AddTag
function I:AddTag(tag)
	rawAddTag(self, tag)
	tagged[tag] = tagged[tag] or {}
	tagged[tag][self] = true
	tagAdded:Fire(self)
end

------------------------------------------------------------------ MÓDULOS
local usedIcons = {}
local function iconStub()
	local Icons = {}
	function Icons.new(parent, name, props)
		usedIcons[name] = true
		local f = make("ImageLabel")
		f.Name = "Icono_" .. name
		f.BackgroundTransparency = 1
		for k, v in props or {} do
			f[k] = v
		end
		f.Parent = parent
		return f
	end
	Icons.has = function(name) return ICON_NAMES[name] == true end
	-- Arte de minerales (Icons.art + setArt): un hueco que recuerda qué enseña.
	Icons.art = function(parent, props) return Icons.new(parent, "ore", props) end
	Icons.setArt = function(holder, key) holder:SetAttribute("Arte", key) return true end
	return Icons
end
local function modelStub()
	local function model(className)
		local m = make(className or "Model")
		local p = make("Part")
		p.Parent = m
		return m
	end
	return {
		drillTool = function() return model("Tool") end,
		miner = function() return model() end,
		drillDisplay = function() return model() end,
		applySkin = function() end,
	}
end
local sounds = {}
BUJIA_SAID, SPOTLIGHT = {}, {}
local STUBS = {
	["shared/Icons"] = iconStub,
	["shared/Models"] = modelStub,
	["shared/MineralModels"] = function()
		return { build = function() local m = make("Model"); make("Part").Parent = m; return m end, find = function() return nil end }
	end,
	["client/Controllers/SoundController"] = function()
		return { play = function(name) table.insert(sounds, name) end }
	end,
	-- Bujía y el foco del tutorial: solo se apunta lo que se les pide (CajaController).
	["client/Controllers/BujiaDialogue"] = function()
		return { start = function() end, say = function(lines) table.insert(BUJIA_SAID, lines) end }
	end,
	["client/Controllers/Spotlight"] = function()
		return { show = function(key) table.insert(SPOTLIGHT, key) return true end }
	end,
}

local cache = {}
local function moduleFor(path)
	-- Crea la carpeta y el ModuleScript de una ruta ("shared/Config/Drills").
	local parts = string.split(path, "/")
	local node
	if parts[1] == "shared" then
		node = replicated:FindFirstChild("Shared")
		if not node then
			node = make("Folder")
			node.Name = "Shared"
			node.Parent = replicated
		end
	else
		node = player:FindFirstChild("Scripts")
		if not node then
			node = make("Folder")
			node.Name = "Scripts"
			node.Parent = player
		end
	end
	for i = 2, #parts do
		local child = node:FindFirstChild(parts[i])
		if not child then
			child = make(if i == #parts then "ModuleScript" else "Folder")
			child.Name = parts[i]
			child.Parent = node
		end
		node = child
	end
	rawset(node, "__path", path)
	return node
end

function require(moduleScript)
	local path = rawget(moduleScript, "__path")
	assert(path, "require de algo que no es un módulo")
	if cache[path] ~= nil then
		return cache[path]
	end
	local result
	if STUBS[path] then
		result = STUBS[path]()
	else
		local source = assert(SOURCES[path], "sin código para " .. path)
		local chunk, err = loadstring("local script = ... " .. source, "=" .. path)
		assert(chunk, err)
		result = chunk(moduleScript)
	end
	cache[path] = result
	return result
end

for path in SOURCES do
	moduleFor(path)
end
for path in STUBS do
	moduleFor(path)
end
local function load(path)
	return require(moduleFor(path))
end

------------------------------------------------------------------ GEOMETRÍA
-- Rectángulo de diseño (sin UIScale) relativo al ScreenGui: x, y, ancho, alto.
local function layoutOf(parent, className)
	for _, c in parent.__children do
		if c.__props.ClassName == (className or "UIGridLayout") then
			return c
		end
	end
	return nil
end

-- Caja de contenido de un contenedor: descuenta UIPadding y la barra de un ScrollingFrame que
-- no la deja tapar el contenido (VerticalScrollBarInset = ScrollBar).
local rect
local function contentBox(parent)
	local px, py, pw, ph = rect(parent)
	local padding = layoutOf(parent, "UIPadding")
	if padding then
		local function off(name)
			local u = padding[name]
			return if u then u.Scale * 0 + u.Offset else 0
		end
		px += off("PaddingLeft")
		py += off("PaddingTop")
		pw -= off("PaddingLeft") + off("PaddingRight")
		ph -= off("PaddingTop") + off("PaddingBottom")
	end
	if parent.__props.ClassName == "ScrollingFrame" and parent.VerticalScrollBarInset and parent.VerticalScrollBarInset.Name == "ScrollBar" then
		pw -= parent.ScrollBarThickness or 0
	end
	return px, py, pw, ph
end

-- Alto de un marco con AutomaticSize Y: lo que ocupan sus hijos visibles (en lista vertical,
-- sumados; si no, el más bajo).
local function autoHeight(object)
	local list = layoutOf(object, "UIListLayout")
	local vertical = list and not (list.FillDirection and list.FillDirection.Name == "Horizontal")
	local gap = if list and list.Padding then list.Padding.Offset else 0
	local total, count = 0, 0
	for _, c in object.__children do
		if c:IsA("GuiObject") and c.Visible then
			local h = c.Size.Y.Offset
			if c.AutomaticSize and (c.AutomaticSize.Name == "Y" or c.AutomaticSize.Name == "XY") and h == 0 then
				h = autoHeight(c)
			end
			if vertical then
				total += h
				count += 1
			else
				total = math.max(total, (if list then 0 else c.Position.Y.Offset) + h)
			end
		end
	end
	if vertical and count > 1 then
		total += gap * (count - 1)
	end
	return total
end

rect = function(object)
	local parent = object.__props.Parent
	if not parent or parent.__props.ClassName == "ScreenGui" then
		local size, pos, anchor = object.Size, object.Position, object.AnchorPoint
		local w = size.X.Scale * SCREEN.X + size.X.Offset
		local h = size.Y.Scale * SCREEN.Y + size.Y.Offset
		return pos.X.Scale * SCREEN.X + pos.X.Offset - anchor.X * w, pos.Y.Scale * SCREEN.Y + pos.Y.Offset - anchor.Y * h, w, h
	end
	local px, py, pw, ph = contentBox(parent)
	local function ownSize()
		local size = object.Size
		local w = size.X.Scale * pw + size.X.Offset
		local h = size.Y.Scale * ph + size.Y.Offset
		if object.AutomaticSize and object.AutomaticSize.Name == "X" then
			w = math.max(w, #(object.Text or "") * 8 + 16)
		end
		if object.AutomaticSize and (object.AutomaticSize.Name == "Y" or object.AutomaticSize.Name == "XY") and size.Y.Offset == 0 and size.Y.Scale == 0 then
			h = autoHeight(object)
		end
		return w, h
	end
	local function siblings()
		local out = {}
		for _, c in parent.__children do
			if c:IsA("GuiObject") and c.Visible then
				table.insert(out, c)
			end
		end
		table.sort(out, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
		return out
	end
	local grid = layoutOf(parent)
	if grid and object:IsA("GuiObject") then
		local cell, pad = grid.CellSize, grid.CellPadding
		local columns = math.max(1, math.floor((pw + pad.X.Offset) / (cell.X.Offset + pad.X.Offset)))
		for i, c in siblings() do
			if c == object then
				local col, row = (i - 1) % columns, math.floor((i - 1) / columns)
				return px + col * (cell.X.Offset + pad.X.Offset), py + row * (cell.Y.Offset + pad.Y.Offset), cell.X.Offset, cell.Y.Offset
			end
		end
	end
	local list = layoutOf(parent, "UIListLayout")
	if list and object:IsA("GuiObject") then
		local gap = if list.Padding then list.Padding.Offset else 0
		local horizontal = list.FillDirection ~= nil and list.FillDirection.Name == "Horizontal"
		local x, y = px, py
		for _, c in siblings() do
			local cw = c.Size.X.Scale * pw + c.Size.X.Offset
			local ch = c.Size.Y.Scale * ph + c.Size.Y.Offset
			if c.AutomaticSize and c.AutomaticSize.Name == "X" then
				cw = math.max(cw, #(c.Text or "") * 8 + 24)
			end
			if c.AutomaticSize and (c.AutomaticSize.Name == "Y" or c.AutomaticSize.Name == "XY") and c.Size.Y.Offset == 0 and c.Size.Y.Scale == 0 then
				ch = autoHeight(c)
			end
			if c == object then
				return x, y, cw, ch
			end
			if horizontal then
				x += cw + gap
			else
				y += ch + gap
			end
		end
	end
	local w, h = ownSize()
	local pos, anchor = object.Position, object.AnchorPoint
	return px + pos.X.Scale * pw + pos.X.Offset - anchor.X * w, py + pos.Y.Scale * ph + pos.Y.Offset - anchor.Y * h, w, h
end

ABS_RECT = rect

local function shown(object)
	local node = object
	while node and node.__props.ClassName ~= "ScreenGui" do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.__props.Parent
	end
	return true
end

local function overlap(a, b)
	local ax, ay, aw, ah = rect(a)
	local bx, by, bw, bh = rect(b)
	return ax < bx + bw - 1 and bx < ax + aw - 1 and ay < by + bh - 1 and by < ay + ah - 1
end

local function textOf(object)
	for _, d in object:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and d.Text ~= "" then
			return d.Text
		end
	end
	return object.Name
end

------------------------------------------------------------------ PRUEBAS
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
		print("  ok  " .. name)
	else
		failed += 1
		print("  MAL " .. name .. (if detail then "  ·  " .. detail else ""))
	end
end

-- Hermanos visibles que se pisan dentro de un contenedor (los fondos a pantalla completa, las
-- capas de ZIndex mayor y los iconos decorativos no cuentan).
local function overlapsIn(container)
	local found = {}
	local kids = {}
	for _, c in container.__children do
		if c:IsA("GuiObject") and shown(c) and c.Size ~= UDim2.fromScale(1, 1) and not string.find(c.Name, "^Icono_") and c.Name ~= "Brillo" and c.Name ~= "Esmalte" and (c.ZIndex or 1) < 3 then
			table.insert(kids, c)
		end
	end
	for i = 1, #kids do
		for j = i + 1, #kids do
			if overlap(kids[i], kids[j]) then
				table.insert(found, textOf(kids[i]) .. " / " .. textOf(kids[j]))
			end
		end
	end
	return found
end

-- Hijos visibles que se salen de su contenedor (tolerancia de 2).
local function outside(container)
	local found = {}
	local cx, cy, cw, ch = rect(container)
	for _, c in container.__children do
		if c:IsA("GuiObject") and shown(c) and not string.find(c.Name, "^Icono_") and c.Name ~= "Cerrar" and c.Name ~= "Esmalte" then
			local x, y, w, h = rect(c)
			if x < cx - 2 or y < cy - 2 or x + w > cx + cw + 2 or y + h > cy + ch + 2 then
				table.insert(found, string.format("%s (%d,%d %dx%d en %dx%d)", textOf(c), x - cx, y - cy, w, h, cw, ch))
			end
		end
	end
	return found
end

local function buttonsOf(root)
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("GuiButton") and shown(d) then
			table.insert(out, d)
		end
	end
	return out
end

local function scaleOf(frame)
	local s = frame:FindFirstChildOfClass("UIScale")
	return s and s.Scale or 1
end

local function setScreen(size)
	SCREEN = size
	camera.ViewportSize = size
	for _, gui in playerGui.__children do
		gui.AbsoluteSize = size
	end
end

local function newGui()
	local gui = make("ScreenGui")
	gui.Name = "DrillverseHUD"
	gui.AbsoluteSize = SCREEN
	gui.Parent = playerGui
	return gui
end

local Drills = load("shared/Config/Drills")
local Upgrades = load("shared/Config/Upgrades")
local Miners = load("shared/Config/Miners")

local function drillState(drill, coins)
	local upgrades, costs, caps = {}, {}, {}
	for kind in Upgrades do
		upgrades[kind] = 1
		costs[kind] = 50
		caps[kind] = 4
	end
	return {
		coins = coins, drill = drill, drillName = Drills[drill].name, power = Drills[drill].power, hitsPerSecond = 2,
		upgrades = upgrades, upgradeCosts = costs, upgradeCaps = caps,
		nextDrillPrice = if Drills[drill + 1] then Drills[drill + 1].price else false,
	}
end

------------------------------------------------------------------ DRILLSHOP
print("DrillShop · versión completa (PC 1280x720)")
local DrillShop = load("client/Controllers/DrillShop")
setScreen(Vector2.new(1280, 720))
local gui = newGui()
local requests = {}
local shop = DrillShop.create(gui, { request = function(action, arg) table.insert(requests, { action, arg }) end })
local frame = shop.frame
local fullRoot = frame:FindFirstChild("Completa")
local compactRoot = frame:FindFirstChild("Compacta")

local function findText(root, text)
	for _, d in root:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and d.Text == text and shown(d) then
			return d
		end
	end
	return nil
end
-- Primer elemento con el atributo Tutorial = key en todo PlayerGui (lo que hace Spotlight.find).
local function tutorialTarget(key)
	local found = {}
	for _, d in playerGui:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute("Tutorial") == key then
			table.insert(found, d)
		end
	end
	return found[1], #found
end
-- Tamaño de letra que deja TextScaled (aprox.: FredokaOne ~0,6 em por carácter).
local function textSize(labelObject)
	local _, _, w, h = rect(labelObject)
	local limit = labelObject:FindFirstChildOfClass("UITextSizeConstraint")
	local max = if limit then limit.MaxTextSize else 100
	local chars = math.max(1, utf8.len(labelObject.Text) or #labelObject.Text)
	if labelObject.TextWrapped then
		-- Varias líneas: el mayor tamaño s con chars·0,6·s/w líneas de 1,2·s que quepan en h.
		return math.min(max, math.sqrt(h * w / (chars * 0.6 * 1.2)))
	end
	return math.min(max, h, w / (chars * 0.6))
end

shop.render(drillState(1, 0))
frame.Visible = true
flush()
check("en PC usa la versión completa", fullRoot.Visible and not compactRoot.Visible)
check("en PC crece hasta el tope de 1,3", math.abs(scaleOf(frame) - 1.3) < 0.01, tostring(scaleOf(frame)))

local upgradePage, buyPage
for _, c in fullRoot.__children do
	if c.__props.ClassName == "Frame" and c.BackgroundTransparency == 1 then
		if c:FindFirstChildWhichIsA("ScrollingFrame", true) then
			buyPage = c
		elseif not upgradePage and #c.__children > 3 then
			upgradePage = c
		end
	end
end
check("se abre en «Mejorar» si no llega para el siguiente", upgradePage.Visible and not buyPage.Visible)

local scale = scaleOf(frame)
local small = {}
for _, b in buttonsOf(fullRoot) do
	local _, _, w, h = rect(b)
	if math.min(w, h) * scale < TOUCH then
		table.insert(small, string.format("%s %.0fx%.0f px", textOf(b), w * scale, h * scale))
	end
end
check("en PC todos los botones de Mejorar miden 44 px o más", #small == 0, table.concat(small, "; "))

local problems = {}
for _, d in upgradePage:GetDescendants() do
	if d.__props.ClassName == "Frame" then
		for _, o in overlapsIn(d) do
			table.insert(problems, o)
		end
		for _, o in outside(d) do
			table.insert(problems, "fuera: " .. o)
		end
	end
end
for _, o in overlapsIn(upgradePage) do
	table.insert(problems, o)
end
for _, o in outside(upgradePage) do
	table.insert(problems, "fuera: " .. o)
end
check("página Mejorar sin solapes ni piezas fuera", #problems == 0, table.concat(problems, "; "))

check("el atajo dice «Te faltan 60 monedas»", findText(fullRoot, "Te faltan 60 monedas") ~= nil)
findText(fullRoot, "TALADRO NUEVO").Parent.Activated:Fire()
flush()
check("el atajo abre la pestaña Comprar", buyPage.Visible)

problems = {}
for _, d in buyPage:GetDescendants() do
	if (d.__props.ClassName == "Frame" and d.Parent and not d.Parent:IsA("ScrollingFrame")) or d:IsA("ScrollingFrame") then
		for _, o in overlapsIn(d) do
			table.insert(problems, o)
		end
	end
end
local list = buyPage:FindFirstChildWhichIsA("ScrollingFrame")
for _, card in list.__children do
	if card.__props.ClassName == "Frame" then
		for _, o in overlapsIn(card) do
			table.insert(problems, "tarjeta " .. card.LayoutOrder .. ": " .. o)
		end
		for _, o in outside(card) do
			table.insert(problems, "tarjeta " .. card.LayoutOrder .. " fuera: " .. o)
		end
	end
end
for _, o in overlapsIn(buyPage) do
	table.insert(problems, o)
end
check("página Comprar sin solapes", #problems == 0, table.concat(problems, "; "))
check("la tarjeta grande dice «Faltan 60» y nombra el siguiente", findText(fullRoot, "Faltan 60") ~= nil and findText(fullRoot, Drills[2].name) ~= nil)
check("la barra cuenta «0 / 60»", findText(fullRoot, "0 / 60") ~= nil)

local function bigBuy()
	for _, b in buttonsOf(buyPage) do
		if not b:FindFirstAncestorWhichIsA("ScrollingFrame") then
			return b
		end
	end
	return nil
end
requests = {}
bigBuy().Activated:Fire()
flush()
check("sin monedas no se pide la compra", #requests == 0)
check("sale el cartel «Te faltan 60 monedas para comprarlo»", findText(frame, "Te faltan 60 monedas para comprarlo") ~= nil)
advance(3)
check("el cartel se va solo", findText(frame, "Te faltan 60 monedas para comprarlo") == nil)

-- Tutorial en la completa: atributos en la pestaña, la X y la tarjeta del Taladro de mano.
local target, count = tutorialTarget("buy")
check("tutorial «buy»: un solo destino, la tarjeta 2 de la cuadrícula", count == 1 and target and target.Parent.LayoutOrder == 2 and target:FindFirstAncestorWhichIsA("ScrollingFrame") == list)
target = tutorialTarget("tabBuy")
check("tutorial «tabBuy»: la pestaña COMPRAR TALADROS", target and textOf(target) == "COMPRAR TALADROS")
target = tutorialTarget("close")
check("tutorial «close»: la X de la completa", target and target:IsDescendantOf(fullRoot) and textOf(target) == "X")

local ribbons = {}
for _, d in list:GetDescendants() do
	if d.__props.ClassName == "TextLabel" and d.Text == "SIGUIENTE" and shown(d) then
		table.insert(ribbons, d:FindFirstAncestorWhichIsA("Frame").Parent.LayoutOrder)
	end
end
check("solo el siguiente (el 2) lleva la etiqueta SIGUIENTE", #ribbons == 1 and ribbons[1] == 2, table.concat(ribbons, ","))

frame.Visible = false
shop.render(drillState(1, 100))
upgradePage.Visible = true
buyPage.Visible = false
frame.Visible = true
flush()
check("con dinero para el siguiente se abre en Comprar", buyPage.Visible)
requests = {}
bigBuy().Activated:Fire()
check("con dinero pide la compra al servidor", #requests == 1 and requests[1][1] == "Drill")

local card5
for _, card in list.__children do
	if card.__props.ClassName == "Frame" and card.LayoutOrder == 5 then
		card5 = card
	end
end
requests = {}
card5:FindFirstChildWhichIsA("TextButton").Activated:Fire()
check("un taladro bloqueado no se compra y dice cuál toca", #requests == 0 and findText(frame, "Antes toca comprar: " .. Drills[2].name) ~= nil)

shop.render(drillState(7, 10))
flush()
check("la cuadrícula baja hasta el siguiente taladro", list.CanvasPosition.Y == 2 * (204 + 10), tostring(list.CanvasPosition.Y))
shop.render(drillState(#Drills, 10))
flush()
check("con el último taladro dice «¡TALADRO MÁXIMO!» y no hay botón grande", findText(fullRoot, "¡TALADRO MÁXIMO!") ~= nil and bigBuy() == nil)

frame.Visible = false
frame:SetAttribute("AbrirEn", "Upgrade")
shop.render(drillState(1, 1000))
frame.Visible = true
flush()
check("AbrirEn manda sobre la pestaña de arranque", upgradePage.Visible)
frame:SetAttribute("AbrirEn", nil)
frame.Visible = false

------------------------------------------------------------------ DRILLSHOP COMPACTA
-- Pantallas útiles de móvil: apaisado normal y bajo, y vertical estrecho.
local PHONES = {
	{ "apaisado 812x375", Vector2.new(812, 375) },
	{ "apaisado bajo 568x260", Vector2.new(568, 260) },
	{ "vertical 320x560", Vector2.new(320, 560) },
	{ "vertical 317x560", Vector2.new(317, 560) },
}
local compactBuy = compactRoot:FindFirstChild("Comprar", true)
local function compactPage(key)
	return compactRoot:FindFirstChild("Pagina" .. key)
end
local function inWindow(object, scroll)
	-- ¿Se ve entero sin desplazar? (la lista empieza arriba)
	local _, y, _, h = rect(object)
	local _, sy, _, sh = rect(scroll)
	return y >= sy - 1 and y + h <= sy + sh + 1
end
local function smallText(root)
	local out = {}
	for _, d in root:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and shown(d) and d.Text ~= "" and d.TextScaled then
			local size = textSize(d)
			if size < 11 then
				table.insert(out, string.format("«%s» %.1f px", d.Text, size))
			end
		end
	end
	return out
end
local function compactProblems(root)
	local out = {}
	local function scan(container)
		for _, o in overlapsIn(container) do
			table.insert(out, container.Name .. ": " .. o)
		end
		for _, o in outside(container) do
			table.insert(out, "fuera: " .. o)
		end
	end
	scan(root)
	for _, d in root:GetDescendants() do
		if (d.__props.ClassName == "Frame" or d.__props.ClassName == "TextButton") and shown(d) and not d:FindFirstChildOfClass("UIListLayout") then
			scan(d)
		end
	end
	return out
end

for _, phone in PHONES do
	local name, size = phone[1], phone[2]
	print("DrillShop · compacta en " .. name)
	setScreen(size)
	frame.Visible = false
	shop.render(drillState(1, 20))
	frame.Visible = true
	flush()
	shop.open("Upgrade")
	flush()
	check(name .. ": usa la compacta a tamaño real", compactRoot.Visible and not fullRoot.Visible and scaleOf(frame) == 1)
	local fx, fy, fw, fh = rect(frame)
	check(name .. ": ocupa la pantalla sin salirse", fx >= 0 and fy >= 0 and fx + fw <= size.X and fy + fh <= size.Y)

	-- MEJORAR: la primera mejora se ve entera sin desplazar, con precio y lo que falta.
	local upScroll = compactPage("Upgrade"):FindFirstChildWhichIsA("ScrollingFrame")
	local firstRow
	for _, c in upScroll.__children do
		if c.__props.ClassName == "Frame" and c.LayoutOrder == 2 then
			firstRow = c
		end
	end
	check(name .. ": la primera mejora y su botón se ven sin desplazar", inWindow(firstRow, upScroll), string.format("%d,%d", select(2, rect(firstRow)), select(4, rect(firstRow))))
	check(name .. ": la mejora dice precio y botón «Faltan 30»", findText(firstRow, "Faltan 30") ~= nil and string.find(textOf(firstRow), "Nv. 1/4") ~= nil)
	local priceLine = false
	for _, d in firstRow:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and string.find(d.Text, "^Precio 50") then
			priceLine = true
		end
	end
	check(name .. ": la mejora enseña «Precio 50»", priceLine)
	local problems2 = compactProblems(compactRoot)
	check(name .. ": Mejorar sin solapes ni piezas fuera", #problems2 == 0, table.concat(problems2, "; "))
	local tiny = smallText(compactRoot)
	check(name .. ": Mejorar sin textos de menos de 11 px", #tiny == 0, table.concat(tiny, "; "))
	local small2 = {}
	for _, b in buttonsOf(compactRoot) do
		local _, _, w, h = rect(b)
		if math.min(w, h) < TOUCH then
			table.insert(small2, string.format("%s %.0fx%.0f", textOf(b), w, h))
		end
	end
	check(name .. ": todos los botones miden 44 px reales o más", #small2 == 0, table.concat(small2, "; "))
	requests = {}
	findText(firstRow, "Faltan 30").Parent.Activated:Fire()
	check(name .. ": mejorar sin monedas no se pide y avisa", #requests == 0 and findText(frame, "Te faltan 30 monedas para mejorar") ~= nil)
	advance(3)

	-- COMPRAR: taladro siguiente con precio, lo que falta y botón, sin desplazar.
	shop.open("Buy")
	flush()
	local buyScroll = compactPage("Buy"):FindFirstChildWhichIsA("ScrollingFrame")
	check(name .. ": el botón de comprar se ve entero sin desplazar", inWindow(compactBuy, buyScroll))
	do
		local _, sy, _, sh = rect(buyScroll)
		local bx, by, bw, bh = rect(compactBuy)
		local _, _, xw2, xh2 = rect(compactRoot:FindFirstChild("CerrarCompacta"))
		print(string.format("      medidas: lista %d px de alto desde y=%d · comprar %dx%d en y=%d · X %dx%d", sh, sy, bw, bh, by, xw2, xh2))
	end
	check(name .. ": dice el taladro, «Te faltan 40 monedas», «20 / 60» y «Faltan 40»",
		findText(compactRoot, Drills[2].name) ~= nil and findText(compactRoot, "Te faltan 40 monedas") ~= nil and findText(compactRoot, "20 / 60") ~= nil and findText(compactRoot, "Faltan 40") ~= nil)
	problems2 = compactProblems(compactRoot)
	check(name .. ": Comprar sin solapes ni piezas fuera", #problems2 == 0, table.concat(problems2, "; "))
	tiny = smallText(compactRoot)
	check(name .. ": Comprar sin textos de menos de 11 px", #tiny == 0, table.concat(tiny, "; "))
	small2 = {}
	for _, b in buttonsOf(compactRoot) do
		local _, _, w, h = rect(b)
		if math.min(w, h) < TOUCH then
			table.insert(small2, string.format("%s %.0fx%.0f", textOf(b), w, h))
		end
	end
	check(name .. ": botones de Comprar de 44 px reales o más", #small2 == 0, table.concat(small2, "; "))
	local x = compactRoot:FindFirstChild("CerrarCompacta")
	local _, _, xw, xh = rect(x)
	check(name .. ": la X mide 44 px reales o más", math.min(xw, xh) >= TOUCH, string.format("%dx%d", xw, xh))

	requests = {}
	compactBuy.Activated:Fire()
	check(name .. ": comprar sin monedas no se pide y avisa", #requests == 0 and findText(frame, "Te faltan 40 monedas para comprarlo") ~= nil)
	advance(3)
	shop.render(drillState(1, 60))
	requests = {}
	check(name .. ": con monedas el botón dice «COMPRAR 60»", findText(compactRoot, "COMPRAR 60") ~= nil)
	compactBuy.Activated:Fire()
	check(name .. ": con monedas se pide la compra", #requests == 1 and requests[1][1] == "Drill")

	-- Tutorial: los destinos son los de la compacta y uno por clave.
	local t, n = tutorialTarget("buy")
	local page = t and t:FindFirstAncestorWhichIsA("ScrollingFrame")
	check(name .. ": tutorial «buy» señala el botón compacto, en su página visible", n == 1 and t == compactBuy and page and page.Parent.Visible)
	t = tutorialTarget("tabBuy")
	check(name .. ": tutorial «tabBuy» y «close» señalan los de la compacta", t and t:IsDescendantOf(compactRoot) and tutorialTarget("close"):IsDescendantOf(compactRoot))
	shop.open("Upgrade")
	flush()
	page = compactBuy:FindFirstAncestorWhichIsA("ScrollingFrame")
	check(name .. ": en Mejorar la página del botón de comprar no se ve (el tutorial señala la pestaña)", not page.Parent.Visible)

	x.Activated:Fire()
	advance(0.2) -- la salida dura 0,14 s (Motion.exit)
	check(name .. ": la X cierra", not frame.Visible)
end

-- Girar con la tienda abierta: completa <-> compacta, y el tutorial cambia de destino.
setScreen(Vector2.new(1280, 720))
shop.render(drillState(1, 20))
frame.Visible = true
flush()
check("girar: en 1280x720 vuelve la completa", fullRoot.Visible and not compactRoot.Visible and tutorialTarget("buy"):IsDescendantOf(fullRoot))
setScreen(Vector2.new(568, 260))
flush()
check("girar: al pasar a 568x260 con la tienda abierta, compacta a tamaño real", compactRoot.Visible and not fullRoot.Visible and scaleOf(frame) == 1)
check("girar: el tutorial pasa a la compacta", tutorialTarget("buy") == compactBuy)
frame.Visible = false
setScreen(Vector2.new(812, 375))

------------------------------------------------------------------ ROBOTSHOP
-- Tienda de robots para peques (19-12-2026): ROBOTS (tarjeta + un botón: comprar o mejorar con
-- monedas; ficha con dónde trabaja) y MINAS (sitios y monedas por minuto de cada mina).
print("RobotShop · versión grande (PC 1280x720)")
setScreen(Vector2.new(1280, 720))
local robotWorkCalls = {}
local robotWorkReply = nil
local robotWork = make("RemoteFunction")
robotWork.Name = "RobotWork"
function robotWork:InvokeServer(action, arg)
	table.insert(robotWorkCalls, { action, arg })
	return if action == "State" then robotWorkReply else false
end
robotWork.Parent = remotesFolder
local robotStateRemote = make("RemoteEvent")
robotStateRemote.Name = "RobotState"
robotStateRemote.Parent = remotesFolder

-- Robots de monedas por zona, en el orden de la lista.
local byZone = {}
for _, def in Miners.list do
	if def.currency == "coins" then
		byZone[def.zone] = byZone[def.zone] or {}
		table.insert(byZone[def.zone], def)
	end
end
local firstBot, secondBot, lockedBot = byZone[1][1], byZone[1][2], byZone[3][1]
-- Estado como el de MinerService.state: zonas 1 y 2 abiertas, el primero lo tienes y te acompaña.
local function robotPacket(o)
	o = o or {}
	local robotsInfo = {}
	for zone = 1, 3 do
		for _, def in byZone[zone] do
			robotsInfo[def.id] = {
				count = 0, stored = 0, followers = 0, level = 0, power = 5, price = 100 * zone,
				forSale = zone <= 2, upgrade = false, place = 2,
			}
		end
	end
	local mine = robotsInfo[firstBot.id]
	mine.count, mine.followers, mine.level, mine.upgrade = 1, o.followers or 1, 3, 40
	mine.place = o.place or 2
	return {
		robots = robotsInfo,
		places = { { id = 2, name = "Bosque de Setas", zone = 2, robots = 0, perMinute = 0 }, { id = 1, name = "Pradera Pedrusca", zone = 1, robots = o.inMine or 0, perMinute = o.perMinute or 0 } },
		zones = 2, used = o.used or 1, slots = o.slots or 3, slotCost = 400, escorts = 1, maxEscorts = 2, full = o.full or false,
	}
end
robotWorkReply = robotPacket()
local RobotShop = load("client/Controllers/RobotShop")
local robotGui = newGui()
requests = {}
local robots = RobotShop.create(robotGui, {
	request = function(action, arg) table.insert(requests, { action, arg }) end,
	buyProduct = function() end,
})
check("al crearse pide el estado de robots al servidor (State)", #robotWorkCalls >= 1 and robotWorkCalls[1][1] == "State")
robots.render({ coins = 30 })
robots.open(1)
flush()
local window = robots.frame
local robotCompact = window:FindFirstChild("Compacta")
scale = scaleOf(window)
check("en PC usa la ventana grande a escala 1,3", not robotCompact.Visible and math.abs(scale - 1.3) < 0.01, tostring(scale))
local function robotText(text)
	for _, d in window:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and d.Text == text and shown(d) then
			return d
		end
	end
	return nil
end
local function press(text)
	local label = robotText(text)
	if label then
		label.Parent.Activated:Fire()
	end
	return label ~= nil
end
local function fichaProblems(root)
	local out = {}
	for _, box in { root:FindFirstChild("Ficha", true), root:FindFirstChild("Donde", true) } do
		if box and shown(box) then
			for _, o in overlapsIn(box) do
				table.insert(out, o)
			end
			for _, o in outside(box) do
				table.insert(out, "fuera: " .. o)
			end
		end
	end
	return out
end
check("con el estado pedido ya salen los robots (sin esperar a RobotState)", robotText(firstBot.name) ~= nil and robotText(secondBot.name) ~= nil)
check("los robots raros y épicos de la zona se compran con monedas (no salen con candado)", #byZone[1] >= 3)
problems = fichaProblems(window)
check("ficha sin solapes ni piezas fuera", #problems == 0, table.concat(problems, "; "))
small = {}
for _, b in buttonsOf(window) do
	local _, _, w, h = rect(b)
	if math.min(w, h) * scale < TOUCH then
		table.insert(small, string.format("%s %.0fx%.0f px", textOf(b), w * scale, h * scale))
	end
end
check("en PC todos los botones de robots miden 44 px o más", #small == 0, table.concat(small, "; "))
local tinyBig = smallText(window)
check("en PC sin textos de menos de 11 px (sin contar la escala 1,3)", #tinyBig == 0, table.concat(tinyBig, "; "))
check("el que tienes sale elegido, con su nivel, y te acompaña", robotText(firstBot.name .. "  Nv. 3") ~= nil and robotText("Contigo") ~= nil)
check("mejorar cuesta monedas: «Faltan 10» (tienes 30, cuesta 40)", robotText("Faltan 10") ~= nil)
robotWorkCalls = {}
press("Faltan 10")
check("sin monedas no se pide la mejora", #robotWorkCalls == 0)

-- Uno que no tienes: COMPRAR.
local secondCard = robotText(secondBot.name)
secondCard.Parent.Parent.Activated:Fire()
flush()
check("al tocar otro robot, la ficha dice cuánto falta y el botón «Faltan 70»", robotText("Te faltan 70 monedas") ~= nil and robotText("Faltan 70") ~= nil)
check("si no lo tienes no salen las flechas de dónde trabaja", not shown(window:FindFirstChild("Donde", true)))
local buyButton = window:FindFirstChild("Ficha", true):FindFirstChild("Comprar")
local upButton = window:FindFirstChild("Ficha", true):FindFirstChild("Mejorar")
check("solo COMPRAR: va abajo del todo, donde suele estar MEJORAR", buyButton.Position == upButton.Position and not shown(upButton))
requests = {}
buyButton.Activated:Fire()
check("sin monedas no se pide el robot", #requests == 0)
robots.render({ coins = 500 })
flush()
check("con monedas «COMPRAR 100» pide BuyMiner de ese robot", press("COMPRAR 100") and #requests == 1 and requests[1][1] == "BuyMiner" and requests[1][2] == secondBot.id)

-- Uno de una zona cerrada: candado y «Zona 3».
requests = {}
local lockedCard = robotText(lockedBot.name)
check("los de la zona siguiente salen con «Zona 3»", lockedCard ~= nil and robotText("Zona 3") ~= nil)
press("Zona 3")
check("tocar «Zona 3» no compra nada", #requests == 0)

-- Sin sitio: el botón compra un sitio más.
robots.renderRobots(robotPacket({ used = 3, slots = 3 }))
secondCard.Parent.Parent.Activated:Fire()
flush()
check("sin sitio lo dice y ofrece «+1 SITIO 400»", robotText("No caben más robots: compra un sitio") ~= nil and robotText("+1 SITIO 400") ~= nil)
requests = {}
press("+1 SITIO 400")
check("«+1 SITIO» pide UpgradeMine Slots", #requests == 1 and requests[1][1] == "UpgradeMine" and requests[1][2] == "Slots")

-- El que tienes: MEJORAR y dónde trabaja.
robots.renderRobots(robotPacket())
robotText(firstBot.name).Parent.Parent.Activated:Fire()
flush()
robotWorkCalls = {}
check("con monedas «MEJORAR 40» pide Upgrade", press("MEJORAR 40") and #robotWorkCalls == 1 and robotWorkCalls[1][1] == "Upgrade" and robotWorkCalls[1][2] == firstBot.id)
robotWorkCalls = {}
window:FindFirstChild("Siguiente", true).Activated:Fire()
flush()
local call = robotWorkCalls[1]
check("[>] lo manda a la primera mina (Work) y se ve al momento", call ~= nil and call[1] == "Work" and call[2].id == firstBot.id and call[2].where == 2 and robotText("Bosque de Setas") ~= nil)
robotStateRemote.OnClientEvent:Fire(robotPacket({ followers = 0, place = 1, inMine = 1, perMinute = 12 }))
flush()
check("con el estado nuevo (RobotState) dice dónde trabaja de verdad", robotText("Pradera Pedrusca") ~= nil)
robotWorkCalls = {}
window:FindFirstChild("Anterior", true).Activated:Fire()
check("[<] desde la última mina pasa a la anterior", robotWorkCalls[1] ~= nil and robotWorkCalls[1][2].where == 2)
problems = fichaProblems(window)
check("ficha del que tienes sin solapes ni piezas fuera", #problems == 0, table.concat(problems, "; "))

-- MINAS
robots.open(2)
flush()
check("MINAS dice cuántos robots trabajan y cuántos te acompañan", robotText("Robots trabajando: 1 de 3") ~= nil and robotText("Te acompañan 1 de 2") ~= nil)
check("MINAS enseña cada mina con sus monedas por minuto", robotText("Pradera Pedrusca") ~= nil and robotText("+12 /min") ~= nil and robotText("1 robot") ~= nil)
problems = {}
for _, box in { window:FindFirstChild("Sitios", true), window:FindFirstChild("Mina", true) } do
	for _, o in overlapsIn(box) do
		table.insert(problems, o)
	end
	for _, o in outside(box) do
		table.insert(problems, "fuera: " .. o)
	end
end
check("MINAS sin solapes ni piezas fuera", #problems == 0, table.concat(problems, "; "))
requests = {}
check("«+1 SITIO 400» de MINAS pide UpgradeMine", press("+1 SITIO 400") and #requests == 1 and requests[1][1] == "UpgradeMine")
robots.renderRobots(robotPacket({ full = true }))
flush()
check("con la Caja Fuerte llena lo avisa", robotText("¡La Caja Fuerte está llena! Ve a vender") ~= nil)
local header = window:FindFirstChildWhichIsA("Frame")
problems = overlapsIn(header)
check("cabecera de robots sin solapes", #problems == 0, table.concat(problems, "; "))
window:FindFirstChild("Cerrar").Activated:Fire()
advance(0.2) -- la salida dura 0,14 s (Motion.exit)
check("la X cierra la ventana", not window.Visible)

for _, phone in PHONES do
	local name, size = phone[1], phone[2]
	print("RobotShop · compacta en " .. name)
	setScreen(size)
	robots.renderRobots(robotPacket())
	robots.render({ coins = 30 })
	robots.open(1)
	flush()
	check(name .. ": compacta a tamaño real y sin la ventana grande detrás", robotCompact.Visible and scaleOf(window) == 1 and not shown(window:FindFirstChild("Cerrar")))
	local fx, fy, fw, fh = rect(window)
	check(name .. ": ocupa la pantalla sin salirse", fx >= 0 and fy >= 0 and fx + fw <= size.X and fy + fh <= size.Y)
	local list1 = robotCompact:FindFirstChild("Pagina1"):FindFirstChildWhichIsA("ScrollingFrame")
	local card = robotCompact:FindFirstChild("Ficha", true)
	-- Elige el primero (el que tienes) tocando su fila.
	for _, d in list1:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and d.Parent.Name == "Fila" and d.Text == firstBot.name .. "  x1" then
			d.Parent.Activated:Fire()
		end
	end
	flush()
	local upC = card:FindFirstChild("Mejorar")
	check(name .. ": MEJORAR y las flechas se ven enteras sin desplazar", inWindow(upC, list1) and inWindow(card:FindFirstChild("Donde"), list1))
	local problems3 = compactProblems(robotCompact)
	check(name .. ": ROBOTS sin solapes ni piezas fuera", #problems3 == 0, table.concat(problems3, "; "))
	local tiny = smallText(robotCompact)
	check(name .. ": ROBOTS sin textos de menos de 11 px", #tiny == 0, table.concat(tiny, "; "))
	local small3 = {}
	for _, b in buttonsOf(robotCompact) do
		local _, _, w, h = rect(b)
		if math.min(w, h) < TOUCH then
			table.insert(small3, string.format("%s %.0fx%.0f", textOf(b), w, h))
		end
	end
	check(name .. ": todos los botones y filas miden 44 px reales o más", #small3 == 0, table.concat(small3, "; "))
	robotWorkCalls = {}
	upC.Activated:Fire()
	check(name .. ": sin monedas no se pide la mejora", #robotWorkCalls == 0)
	-- Tocar otra fila la elige y la ficha vuelve arriba.
	local secondRow
	for _, d in list1:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and d.Parent.Name == "Fila" and d.Text == secondBot.name then
			secondRow = d.Parent
		end
	end
	list1.CanvasPosition = Vector2.new(0, 120)
	if secondRow then
		secondRow.Activated:Fire()
	end
	flush()
	check(name .. ": tocar una fila elige ese robot y sube a la ficha", secondRow ~= nil and findText(card, secondBot.name) ~= nil and list1.CanvasPosition.Y == 0)
	local buyC = card:FindFirstChild("Comprar")
	check(name .. ": dice «Te faltan 70 monedas» y «Faltan 70», y COMPRAR se ve sin desplazar", robotText("Te faltan 70 monedas") ~= nil and findText(buyC, "Faltan 70") ~= nil and inWindow(buyC, list1))
	problems3 = compactProblems(robotCompact)
	check(name .. ": ficha de comprar sin solapes ni piezas fuera", #problems3 == 0, table.concat(problems3, "; "))
	requests = {}
	buyC.Activated:Fire()
	check(name .. ": sin monedas no se pide", #requests == 0)
	robots.render({ coins = 500 })
	flush()
	buyC.Activated:Fire()
	check(name .. ": con monedas dice «COMPRAR 100» y pide BuyMiner", findText(buyC, "COMPRAR 100") ~= nil and #requests == 1 and requests[1][1] == "BuyMiner")

	robots.open(2)
	flush()
	check(name .. ": MINAS enseña sitios y minas", robotText("Robots trabajando: 1 de 3") ~= nil and robotText("Bosque de Setas") ~= nil and robotText("+1 SITIO 400") ~= nil)
	problems3 = compactProblems(robotCompact)
	check(name .. ": MINAS sin solapes ni piezas fuera", #problems3 == 0, table.concat(problems3, "; "))
	tiny = smallText(robotCompact)
	check(name .. ": MINAS sin textos de menos de 11 px", #tiny == 0, table.concat(tiny, "; "))
	small3 = {}
	for _, b in buttonsOf(robotCompact) do
		local _, _, w, h = rect(b)
		if math.min(w, h) < TOUCH then
			table.insert(small3, string.format("%s %.0fx%.0f", textOf(b), w, h))
		end
	end
	check(name .. ": MINAS con botones de 44 px reales o más", #small3 == 0, table.concat(small3, "; "))
	robotCompact:FindFirstChild("CerrarCompacta").Activated:Fire()
	advance(0.2) -- la salida dura 0,14 s (Motion.exit)
	check(name .. ": la X cierra", not window.Visible)
end
setScreen(Vector2.new(1280, 720))
robots.open(1)
flush()
check("girar de vuelta a PC: ventana grande otra vez", not robotCompact.Visible and shown(window:FindFirstChild("Cerrar")) and math.abs(scaleOf(window) - 1.3) < 0.01)
window.Visible = false
setScreen(Vector2.new(812, 375))

------------------------------------------------------------------ PANELNAV
print("PanelNav")
local PanelNav = load("client/Controllers/PanelNav")
frame:AddTag("PanelGrande")
window:AddTag("PanelGrande")
PanelNav.start()
frame.Visible = true
local backdrop = gui:FindFirstChild("FondoCerrarVentana")
check("con una ventana centrada abierta hay fondo para cerrar", backdrop ~= nil and backdrop.Visible)
check("el fondo queda por debajo de todo", backdrop and backdrop.ZIndex < 0 and backdrop.Selectable == false)
check("VentanaCentro se pone", player:GetAttribute("VentanaCentro") == true)
backdrop.Activated:Fire()
advance(0.2) -- la salida dura 0,14 s (Motion.exit)
check("tocar fuera cierra la ventana", not frame.Visible)
check("y quita el fondo y VentanaCentro", not backdrop.Visible and player:GetAttribute("VentanaCentro") == nil)
frame:SetAttribute("Lateral", true)
frame.Visible = true
check("una ventana Lateral no pone fondo", not backdrop.Visible)
frame.Visible = false

------------------------------------------------------------------ VENTANAS QUE SE DESPLAZAN
-- Inventario, Tesoros y Tienda no tienen versión compacta propia: en móvil se muestran a la
-- escala que deja sus botones en 44 px reales dentro de un marco que se desplaza, con una X fija.
local function scrollWindowChecks(label, frameOf, openIt, screens)
	for _, phone in screens do
		local name, size = phone[1], phone[2]
		setScreen(size)
		openIt()
		flush()
		local f = frameOf()
		local holder = f.Parent
		local isHolder = holder and holder.__props.ClassName == "ScrollingFrame" and string.find(holder.Name, "^Desplazar") ~= nil
		check(label .. " en " .. name .. ": va dentro del marco que se desplaza", isHolder and holder.Visible)
		local s = scaleOf(f)
		local small4 = {}
		for _, b in buttonsOf(f) do
			local _, _, w, h = rect(b)
			if math.min(w, h) * s < TOUCH - 0.5 then
				table.insert(small4, string.format("%s %.0fx%.0f", textOf(b), w * s, h * s))
			end
		end
		check(label .. " en " .. name .. ": botones de 44 px reales o más", #small4 == 0, table.concat(small4, "; "))
		if isHolder then
			local fixed = holder.Parent:FindFirstChild("CerrarFijo" .. f.Name)
			local x, y, w, h = rect(fixed)
			check(label .. " en " .. name .. ": X fija visible de 48 px dentro de la pantalla", fixed.Visible and w >= TOUCH and x + w <= size.X and y >= 0)
			check(label .. " en " .. name .. ": el lienzo abarca la ventana entera", holder.CanvasSize.X.Offset >= f.Size.X.Offset * s and holder.CanvasSize.Y.Offset >= f.Size.Y.Offset * s)
			fixed.Activated:Fire()
			advance(0.2) -- la salida dura 0,14 s (Motion.exit)
			check(label .. " en " .. name .. ": la X fija cierra y se va con el marco", not f.Visible and not holder.Visible and not fixed.Visible)
		end
	end
	-- De vuelta en PC: ventana normal, sin marco.
	setScreen(Vector2.new(1280, 720))
	openIt()
	flush()
	local f = frameOf()
	check(label .. " en PC: ventana normal en el ScreenGui", f.Parent.__props.ClassName == "ScreenGui" and scaleOf(f) >= 1)
	f.Visible = false
end

print("RobuxShop")
local robux
local okRobux, errRobux = pcall(function()
	local RobuxShop = load("client/Controllers/RobuxShop")
	robux = RobuxShop.create(newGui(), { request = function() end })
	robux.open(1)
	flush()
end)
check("RobuxShop se crea y se abre sin errores", okRobux, tostring(errRobux))
if robux then
	scrollWindowChecks("Tienda", function() return robux.frame end, function() robux.open(1) end, PHONES)
end

print("Inventario")
local inventory
local okInv, errInv = pcall(function()
	local Inventory = load("client/Controllers/Inventory")
	inventory = Inventory.create(newGui(), { request = function() end })
end)
check("Inventario se crea sin errores", okInv, tostring(errInv))
if inventory then
	local okOpen, errOpen = pcall(function()
		scrollWindowChecks("Inventario", function() return inventory.frame end, function() inventory.open(3) end, PHONES)
	end)
	check("Inventario se abre en todas las pantallas sin errores", okOpen, tostring(errOpen))
end

------------------------------------------------------------------ COLUMNA DERECHA DEL HUD
-- Encargos de la zona (ZoneController) y tarjeta del objetivo: antes el panel de encargos iba
-- suelto arriba a la derecha y en la Pradera quedaba debajo de la tarjeta y de los copos.
print("HUD · encargos de la zona y tarjeta del objetivo")
local function hudRun()
	local QuestState = make("RemoteEvent")
	QuestState.Name = "QuestState"
	QuestState.Parent = remotesFolder
	local HudLayout = load("client/Controllers/HudLayout")
	local ZoneController = load("client/Controllers/ZoneController")
	local Fields = load("shared/Config/Fields")
	local column = HudLayout.rightColumn()
	-- La tarjeta del objetivo, como la pone GuideController (orden 1, 300 x ~100).
	local card = make("TextButton")
	card.Name = "Objetivo"
	card.LayoutOrder = 1
	card.Size = UDim2.fromOffset(300, 100)
	card.Parent = column
	local copos = make("Frame")
	copos.Name = "Copos"
	copos.Size = UDim2.fromOffset(120, 44)
	copos.Parent = HudLayout.eventRow()
	HudLayout.start()
	ZoneController.start()
	-- El jugador entra en la Pradera.
	local character = make("Model")
	local root = make("Part")
	root.Name = "HumanoidRootPart"
	root.Position = Fields[1].center
	root.Parent = character
	player.Character = character
	return column, card, services.UserInputService, Fields
end
local okHud, columnOrErr, objective, input, Fields = pcall(hudRun)
check("HudLayout y ZoneController arrancan sin errores", okHud, tostring(columnOrErr))
if okHud then
	local column = columnOrErr
	local zonePanel = column:FindFirstChild("Zona")
	check("orden de la columna: tarjeta, copos, encargos de la zona, avisos", zonePanel ~= nil and objective.LayoutOrder == 1
		and column:FindFirstChild("Eventos").LayoutOrder == 2 and zonePanel.LayoutOrder == 3 and column:FindFirstChild("Avisos").LayoutOrder == 4)
	-- PC (ratón, 1280x720): se ven los encargos, sin pisar tarjeta ni eventos.
	input.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
	setScreen(Vector2.new(1280, 720))
	advance(0.5)
	check("PC: en la Pradera se ven los encargos", zonePanel.Visible)
	local pieces = {}
	for _, c in column.__children do
		if c:IsA("GuiObject") and c.Visible then
			table.insert(pieces, c)
		end
	end
	local clash = {}
	for i = 1, #pieces do
		for j = i + 1, #pieces do
			if overlap(pieces[i], pieces[j]) then
				table.insert(clash, pieces[i].Name .. " / " .. pieces[j].Name)
			end
		end
	end
	check("PC: 0 solapes entre tarjeta, encargos, eventos y avisos", #clash == 0, table.concat(clash, "; "))
	local _, _, zw = rect(zonePanel)
	check("PC: los encargos miden lo mismo que la tarjeta (300)", zw == 300, tostring(zw))
	local premio = false
	for _, d in zonePanel:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and string.find(d.Text, "^Premio: ") then
			premio = true
		end
	end
	check("PC: dicen la zona, los encargos y el premio", textOf(zonePanel) == Fields[1].name and premio)
	player:SetAttribute("VentanaCentro", true)
	advance(0.1)
	check("PC: con una ventana abierta se apartan", not zonePanel.Visible)
	player:SetAttribute("VentanaCentro", nil)
	advance(0.1)
	check("PC: al cerrarla vuelven", zonePanel.Visible)
	-- La ventana de Play de Studio de la captura (PC, 1096x452): se ven y sin solapes, y la
	-- columna no se sale por abajo.
	input.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
	setScreen(Vector2.new(1096, 452))
	advance(0.5)
	check("PC 1096x452: se ven los encargos de la zona", zonePanel.Visible)
	pieces = {}
	for _, c in column.__children do
		if c:IsA("GuiObject") and c.Visible then
			table.insert(pieces, c)
		end
	end
	clash = {}
	local lowest = 0
	for i = 1, #pieces do
		local _, y, _, h = rect(pieces[i])
		lowest = math.max(lowest, y + h)
		for j = i + 1, #pieces do
			if overlap(pieces[i], pieces[j]) then
				table.insert(clash, pieces[i].Name .. " / " .. pieces[j].Name)
			end
		end
	end
	check("PC 1096x452: 0 solapes en la columna derecha", #clash == 0, table.concat(clash, "; "))
	local cx, cy = rect(objective)
	local _, zy = rect(zonePanel)
	local _, ey = rect(column:FindFirstChild("Eventos"))
	print(string.format("      medidas: tarjeta y=%d · encargos y=%d · copos y=%d · fondo de la columna y=%d de 452", cy, zy, ey, lowest))
	check("PC 1096x452: tarjeta, copos y encargos en ese orden y dentro de la pantalla", cy < ey and ey < zy and lowest <= 452)
	-- Con el botón de habilidad («Golpe Sísmico», AbilityHud) abajo a la derecha, como en la
	-- captura de Play: la lista enseña las líneas que caben y no se monta encima.
	local abilityGui = make("ScreenGui")
	abilityGui.Name = "AbilityHud"
	abilityGui.AbsoluteSize = Vector2.new(1096, 452)
	abilityGui.Parent = playerGui
	local ability = make("TextButton")
	ability.AnchorPoint = Vector2.new(1, 1)
	ability.Position = UDim2.new(1, -124, 1, -40)
	ability.Size = UDim2.fromOffset(92, 92)
	ability.Parent = abilityGui
	advance(0.5)
	local _, ay = rect(ability)
	local _, zy2, _, zh2 = rect(zonePanel)
	local _, ey2, _, eh2 = rect(column:FindFirstChild("Eventos"))
	local shownLines = 0
	for _, d in zonePanel:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and shown(d) and string.find(d.Text, "^Premio: ") then
			shownLines += 1
		end
	end
	print(string.format("      con habilidad: copos y=%d-%d · encargos y=%d-%d (%d líneas) · Golpe Sísmico desde y=%d", ey2, ey2 + eh2, zy2, zy2 + zh2, shownLines, ay))
	check("PC 1096x452 con «Golpe Sísmico»: la lista no llega al botón (8 de margen)", zonePanel.Visible and zy2 + zh2 <= ay - 8)
	check("PC 1096x452 con «Golpe Sísmico»: sigue la lista, con al menos una línea", shownLines >= 1, tostring(shownLines))
	check("PC 1096x452 con «Golpe Sísmico»: los copos no tocan el botón", ey2 + eh2 <= ay - 8)
	abilityGui.Parent = nil
	advance(0.5)
	-- Con el dedo no se repiten (los resume la tarjeta y no bajan hasta el botón de saltar).
	input.PreferredInput = Enum.PreferredInput.Touch
	setScreen(Vector2.new(812, 375))
	load("client/Controllers/HudLayout").refresh()
	advance(0.5)
	check("móvil 812x375: los encargos no se ponen (los resume la tarjeta)", not zonePanel.Visible)
	input.PreferredInput = Enum.PreferredInput.Touch
	setScreen(Vector2.new(812, 375))
end

------------------------------------------------------------------ VIAJES (TALADROS, VENDER, MINAS)
print("Viajes · reglas del servidor (TravelService)")
local TravelService = load("server/Services/TravelService")
local Fields = load("shared/Config/Fields")
local HALF = 70
local function fieldAt(position)
	for _, field in Fields do
		local d = position - field.center
		if math.abs(d.X) <= HALF and math.abs(d.Z) <= HALF and math.abs(d.Y) < 60 then
			return field.id
		end
	end
	return nil
end
local function travelData(zones)
	return { zones = zones, drill = 1, upgrades = { Power = 0 }, boardLevels = {} }
end
local data2 = travelData(2)
check("regiones por profundidad: plaza 1, subsuelo 2, cumbre 3", TravelService.regionOf(Vector3.new(0, 0, 0)) == 1 and TravelService.regionOf(Vector3.new(0, 0, -1000)) == 2 and TravelService.regionOf(Vector3.new(0, 0, -1700)) == 3)
check("con 2 zonas abiertas: va a la 1 y a la 2, no a la 3", TravelService.zoneAllowed(data2, 1) and TravelService.zoneAllowed(data2, 2) and not TravelService.zoneAllowed(data2, 3))
check("zonas raras no valen (0, 1,5, «1», 99, nil)", not TravelService.zoneAllowed(data2, 0) and not TravelService.zoneAllowed(data2, 1.5) and not TravelService.zoneAllowed(data2, "1") and not TravelService.zoneAllowed(data2, 99) and not TravelService.zoneAllowed(data2, nil))

local function part(name, position, size)
	local p = make("Part")
	p.Name = name
	p.Position = position
	p.Size = size or Vector3.new(10, 3, 2.4)
	p.CFrame = CFrame.new(position.X, position.Y, position.Z)
	p.Parent = workspace
	return p
end
local pradera, bosque, cueva = Fields[1], Fields[2], Fields[5]
local plazaSell = part("VenderPlaza", Vector3.new(82, 4, 8))
local avenueSell = part("VenderAvenida", Vector3.new(-64, 7, -299))
local meadowSell = part("PuestoPradera", pradera.center + Vector3.new(59, 1.5, 0))
local bellota = part("DonBellota", Vector3.new(2070, 6, -106)) -- el vendedor del campamento
local caveSell = part("PuestoCueva", cueva.center + Vector3.new(59, 1.5, 0)) -- zona 5, cerrada
local deepSell = part("VenderSubsuelo", Vector3.new(0, -35, -900)) -- región 2, cerrada
local points = { plazaSell, avenueSell, meadowSell, caveSell, deepSell }
check("VENDER en la Pradera elige el puesto de la Pradera", TravelService.pickSell(data2, pradera.center + Vector3.new(0, 3, 10), points, fieldAt) == meadowSell)
check("VENDER en la Pradera gana a Don Bellota", TravelService.pickSell(data2, pradera.center + Vector3.new(0, 3, 10), points, fieldAt, { bellota }) == meadowSell)
check("VENDER en el campamento va a Don Bellota", TravelService.pickSell(data2, Vector3.new(2000, 7, 40), points, fieldAt, { bellota }) == bellota)
check("VENDER en la plaza elige el más cercano abierto", TravelService.pickSell(data2, Vector3.new(60, 5, 20), points, fieldAt) == plazaSell)
local picked = TravelService.pickSell(data2, Vector3.new(0, -35, -905), points, fieldAt)
check("nunca un puesto de una zona o región cerrada, aunque esté al lado", picked ~= caveSell and picked ~= deepSell and picked ~= nil, picked and picked.Name)

-- Mostrador con el lado de delante tapado: busca otro lado libre, cerca para usar el mostrador.
local drillCounter = part("TiendaTaladros", Vector3.new(-54, 4, -66), Vector3.new(10, 4, 3))
local front = TravelService.standNear(drillCounter, function() return true end, function() return 2 end)
local side = TravelService.standNear(drillCounter, function(at) return at.Z > drillCounter.Position.Z end, function() return 2 end)
check("llegada a la tienda: delante del mostrador, a pie de suelo", front ~= nil and math.abs(front.Position.Y - 5) < 0.01 and front.Position.Z < drillCounter.Position.Z)
check("si delante no cabe, por otro lado libre", side ~= nil and side.Position.Z > drillCounter.Position.Z)
check("la llegada queda a distancia de usar el mostrador (16 studs)", front and (front.Position - drillCounter.Position).Magnitude <= 16 and side and (side.Position - drillCounter.Position).Magnitude <= 16)
check("sin suelo ni hueco no hay llegada (no se teletransporta a la nada)", TravelService.standNear(drillCounter, function() return true end, function() return nil end) == nil and TravelService.standNear(drillCounter, function() return false end, function() return 2 end) == nil)
drillCounter:SetAttribute("Llegada", Vector3.new(-54, 5, -56))
check("un atributo «Llegada» en el mostrador manda", TravelService.standNear(drillCounter, function() return true end, function() return 2 end).Position == Vector3.new(-54, 5, -56))
drillCounter:SetAttribute("Llegada", nil)
local arrival = TravelService.zoneArrival(bosque, function() return true end, function() return bosque.center.Y end)
check("llegada a una zona: dentro, junto a su entrada", arrival and fieldAt(arrival.Position) == bosque.id and math.abs(arrival.Position.X - bosque.center.X) > 40)

print("Viajes · petición completa (TravelService.request)")
local openShops, sold = {}, { result = "far", calls = 0 }
local OpenShop = make("RemoteEvent")
OpenShop.Name = "OpenShop"
function OpenShop:FireClient(_, key) table.insert(openShops, key) end
OpenShop.Parent = remotesFolder
workspace.GetPartBoundsInBox = function() return {} end
workspace.Raycast = function(_, origin) return { Position = Vector3.new(origin.X, origin.Y - 12 - 1, origin.Z) } end
local travelState = { data = data2 }
local MapStub = { shops = { Drills = drillCounter }, sellPoints = points, fieldAt = fieldAt, spawnCFrame = if load("shared/Config/Parcelas").ON then CFrame.new(0, 7, 86) else CFrame.new(2000, 8, 36) }
TravelService.start(
	{ sell = function()
		sold.calls += 1
		return sold.result == true, sold.result
	end },
	{ get = function() return travelState.data end },
	MapStub
)
check("crea el remoto Remotes.Viajar", remotesFolder:FindFirstChild("Viajar") ~= nil)
local character = make("Model")
local hrp = make("Part")
hrp.Name = "HumanoidRootPart"
hrp.Position = Vector3.new(0, 5, 60)
hrp.Parent = character
local humanoid = make("Humanoid")
humanoid.Health = 100
humanoid.Parent = character
player.Character = character
TravelService.COOLDOWN, TravelService.COVER = 0, 0
local ok, text = TravelService.request(player, "Drills")
check("TALADROS desde la aparición: llega al lado de la tienda", ok and (hrp.Position - drillCounter.Position).Magnitude <= 16, tostring(text))
ok = TravelService.request(player, "Drills")
check("TALADROS ya al lado: abre la tienda (OpenShop) sin moverse", ok and openShops[#openShops] == "Drills")
data2.backpack, data2.backpackCount = { ["ore@1"] = { normal = 3, shiny = 0, value = 1 } }, 3
hrp.Position = pradera.center + Vector3.new(-20, 3, 0)
ok = TravelService.request(player, "Sell")
check("VENDER lejos con la mochila vacía: teletransporte igual al puesto de la zona", ok and (hrp.Position - meadowSell.Position).Magnitude <= 16)
local arrivalSide = hrp.Position - meadowSell.Position
check("llega por delante del mostrador (su LookVector), no por detrás", arrivalSide.Z < 0, tostring(arrivalSide.Z))
-- Con mineral y lejos: teletransporte sin cobrar nada por el camino.
data2.backpackCount, data2.backpack = 12, { Cobre = 12 }
hrp.Position = pradera.center + Vector3.new(-30, 3, 20)
sold.calls = 0
ok = TravelService.request(player, "Sell")
check("VENDER lejos con mineral: llega al puesto y no vende por el camino", ok and (hrp.Position - meadowSell.Position).Magnitude <= 16 and sold.result == "far")
sold.calls = 0
sold.result = true
ok = TravelService.request(player, "Sell")
check("VENDER ya en el puesto con mineral: vende una sola vez (sin doble cobro)", ok and sold.calls == 1)
sold.result = "far"
data2.backpackCount, data2.backpack = 0, {}
sold.result = true
local before = hrp.Position
ok = TravelService.request(player, "Sell")
check("VENDER al lado del puesto: vende ahí (GameService.sell) y no se mueve", ok and hrp.Position == before)
sold.result = "empty"
data2.backpack, data2.backpackCount = {}, 0
ok = TravelService.request(player, "Sell")
check("VENDER con la mochila vacía al lado: el aviso de siempre, sin viajar", ok and hrp.Position == before)
hrp.Position = pradera.center + Vector3.new(-20, 3, 0)
ok = TravelService.request(player, "Sell")
check("VENDER con la mochila vacía lejos: también lleva al puesto (decisión del 19-12)", ok and (hrp.Position - meadowSell.Position).Magnitude <= 16)
before = hrp.Position
sold.result = "far"
ok, text = TravelService.request(player, "Mine", 3)
check("MINAS a una zona cerrada: no va y lo dice", not ok and (text == "Esa mina aún está cerrada" or string.find(text or "", "^Necesitas")) and hrp.Position == before)
ok = TravelService.request(player, "Mine", 2)
check("MINAS a una zona abierta: llega dentro de ella", ok and fieldAt(hrp.Position) == 2)
ok, text = TravelService.request(player, "Mine", 2)
check("MINAS a la zona donde ya está: no viaja y lo dice", ok and text == "Ya estás en " .. bosque.name)
player:SetAttribute("UltimaMina", 1)
ok = TravelService.request(player, "Mine")
check("MINAS sin elegir: vuelve a la última mina (UltimaMina)", ok and fieldAt(hrp.Position) == 1)
for _, bad in { { "Teleport" }, { 7 }, { "Mine", "2" }, { "Mine", 1.5 } } do
	local okBad = TravelService.request(player, bad[1], bad[2])
	check("petición rara rechazada: " .. tostring(bad[1]) .. " " .. tostring(bad[2]), not okBad)
end
local Mapas = load("shared/Config/Mapas")
if Mapas.byId(1) then
	-- Mapas aparte (campamento, zonas 1 a 4 y Bosque Salvaje): se llega a la pieza «Llegada».
	local Mapas = load("shared/Config/Mapas")
	MapStub.arrivals = {}
	for _, id in { 1, 2, 3, 4, "salvaje" } do
		MapStub.arrivals[id] = part("Llegada", Mapas.byId(id).center + Vector3.new(0, 3.5, 140))
	end
	local banner = {}
	player:GetAttributeChangedSignal("Viajando"):Connect(function()
		table.insert(banner, player:GetAttribute("Viajando") or "fin")
	end)
	hrp.Position = Vector3.new(2000, 7, 36)
	ok, text = TravelService.request(player, "Mine", 1)
	check("del campamento a la Pradera: otro mapa", ok and Mapas.at(hrp.Position).id == 1, tostring(text))
	check("durante el viaje el cartel dice a dónde", banner[1] == pradera.name and banner[2] == "fin", table.concat(banner, ","))
	ok, text = TravelService.request(player, "Mine", 1)
	check("ya en la Pradera: no viaja", ok and text == "Ya estás en " .. pradera.name)
	ok = TravelService.request(player, "Salvaje")
	check("con la zona 2 abierta se entra en el Bosque Salvaje", ok and Mapas.at(hrp.Position).id == "salvaje")
	ok = TravelService.request(player, "Hub")
	check("y la puerta de vuelta lleva al campamento", ok and Mapas.at(hrp.Position).id == "hub")
	local zonesBefore = data2.zones
	data2.zones = 1
	ok = TravelService.request(player, "Salvaje")
	check("sin la zona 2 no se entra en el Bosque Salvaje", not ok and Mapas.at(hrp.Position).id == "hub")
	data2.zones = zonesBefore
	local BosqueService = load("server/Services/BosqueService")
	check("el candado dice qué falta, corto", BosqueService.lockText(data2, 4) == "Antes abre " .. Fields[3].name and BosqueService.lockText(data2, 1) == nil, BosqueService.lockText(data2, 4))
else
	-- Modo parcelas (Config/Parcelas): las zonas 1 a 4 son su parcela; solo el campamento es mapa aparte.
	MapStub.arrivals = {}
	hrp.Position = Vector3.new(2000, 7, 36)
	ok, text = TravelService.request(player, "Mine", 1)
	check("parcelas: del campamento a la parcela 1, dentro de su cuadrado", ok and fieldAt(hrp.Position) == 1, tostring(text))
	ok, text = TravelService.request(player, "Mine", 1)
	check("parcelas: ya en la parcela 1, no viaja", ok and text == "Ya estás en " .. pradera.name)
	ok = TravelService.request(player, "Hub")
	check("parcelas: HUB lleva al campamento", ok and Mapas.at(hrp.Position) ~= nil and Mapas.at(hrp.Position).id == "hub")
	local BosqueService = load("server/Services/BosqueService")
	local d4 = { zones = 3, drill = 1, upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 }, boardLevels = {}, missions = {}, legacy = {} }
	local needed
	for _, drill in Drills do
		if not needed and drill.power >= Fields[4].requiredPower then
			needed = drill
		end
	end
	check("parcelas: el candado nombra el taladro que hace falta", BosqueService.lockText(d4, 4) == "Necesitas la " .. needed.name and needed.name == "Perforadora", tostring(BosqueService.lockText(d4, 4)))
end
character:SetAttribute("OnRails", true)
ok, text = TravelService.request(player, "Drills")
check("en vagoneta no viaja y explica por qué", not ok and text == "Baja antes de lo que estés montando")
character:SetAttribute("OnRails", nil)
humanoid.Health = 0
ok = TravelService.request(player, "Drills")
check("muerto no viaja", not ok)
humanoid.Health = 100
travelState.data = nil
ok = TravelService.request(player, "Drills")
check("sin partida cargada no viaja", not ok)
travelState.data = data2
TravelService.COOLDOWN = 60
TravelService.request(player, "Mine", 2)
ok, text = TravelService.request(player, "Mine", 1)
check("un viaje cada COOLDOWN segundos: el segundo se rechaza", not ok and text == "Espera un momento")
TravelService.COOLDOWN = 0

print("Viajes · botones y ventana de minas (TravelController)")
local invokes, toasts = {}, {}
local Viajar = remotesFolder:FindFirstChild("Viajar")
function Viajar:InvokeServer(kind, zone)
	table.insert(invokes, { kind, zone })
	return true, nil
end
local TravelController = load("client/Controllers/TravelController")
local travelGui = newGui()
local travel = TravelController.create(travelGui, { toast = function(t) table.insert(toasts, t) end })
travel.render({ zones = 2 })
travel.go("Drills")
advance(1)
check("TALADROS pide el viaje «Drills» y el fundido se va", #invokes == 1 and invokes[1][1] == "Drills" and not playerGui:FindFirstChild("DrillverseViaje").Velo.Visible)
player:SetAttribute("UltimaMina", 2)
travel.openMines()
flush()
local minesFrame = travel.minesFrame
local firstRow, firstOrder = nil, math.huge
for _, d in minesFrame:GetDescendants() do
	if d:IsA("GuiButton") and string.find(d.Name, "^Mina%d") and d.LayoutOrder < firstOrder then
		firstRow, firstOrder = d, d.LayoutOrder
	end
end
check("la ventana de minas pone arriba la última, «aquí estabas»", firstRow and textOf(firstRow) == bosque.name .. "  ·  aquí estabas")
local lockedRow = minesFrame:FindFirstChild("Mina3", true)
local lockIcon = lockedRow and lockedRow:FindFirstChild("Icono_lock")
check("las minas cerradas llevan candado", lockIcon ~= nil and lockIcon.Visible)
invokes = {}
lockedRow.Activated:Fire()
check("tocar una mina cerrada no viaja y avisa", #invokes == 0 and (toasts[#toasts] == "Esa mina aún está cerrada" or string.find(toasts[#toasts] or "", "^Necesitas") ~= nil))
firstRow.Activated:Fire()
advance(1)
check("tocar la última: cierra la ventana y pide «Mine» 2", not minesFrame.Visible and #invokes == 1 and invokes[1][1] == "Mine" and invokes[1][2] == 2)
for _, phone in PHONES do
	setScreen(phone[2])
	travel.openMines()
	flush()
	local s = scaleOf(minesFrame)
	local small5 = {}
	for _, b in buttonsOf(minesFrame) do
		local _, _, w, h = rect(b)
		if math.min(w, h) * s < TOUCH - 0.5 then
			table.insert(small5, string.format("%s %.0fx%.0f", textOf(b), w * s, h * s))
		end
	end
	check("ventana de minas en " .. phone[1] .. ": botones de 44 px reales o más", #small5 == 0, table.concat(small5, "; "))
	minesFrame.Visible = false
end
setScreen(Vector2.new(812, 375))

------------------------------------------------------------------ RENACER, CAJA FUERTE Y BLOQUE
print("Renacer, Caja Fuerte y Bloque de la Suerte")
local function remoteFunction(name, handler)
	local remote = make("RemoteFunction")
	remote.Name = name
	function remote:InvokeServer(...)
		return handler(...)
	end
	remote.Parent = remotesFolder
	return remote
end
local function remoteEvent(name)
	local remote = remotesFolder:FindFirstChild(name) or make("RemoteEvent")
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end
local StateRemote = remoteEvent("State")
local CajaTuto = remoteEvent("CajaFuerteTuto")
local bloques = make("Folder")
bloques.Name = "BloquesSuerte"
bloques.Parent = workspace
local Rebirth = load("shared/Config/Rebirth")
local LuckyBlock = load("shared/Config/LuckyBlock")
local rebirthCalls = {}
local rebirthInfo = {
	ok = true, goal = 4, done = 4, goalName = "Cantera Honda", regionName = "Bosque Pedrusco", number = 1, points = 1,
	sellNow = 1, sellAfter = 1.5, lose = { "Monedas", "Taladro y sus mejoras" }, keep = { "Robots y tu mina" },
	count = 0, pointsLeft = 2, best = 0, perks = { Speed = 0, Power = 10, Backpack = 0, Sell = 0, Lucky = 0 },
}
remoteFunction("Renacer", function(action, arg)
	table.insert(rebirthCalls, { action, arg })
	return true, rebirthInfo
end)
local cajaCalls = {}
local cajaInfo = { coins = 120, units = 12, capacity = 500, full = false, pay = 180, near = true, tuto = 3, sold = 0,
	ores = { { id = "Piedra", n = 10, coins = 50 }, { id = "Cobre", n = 2, coins = 70 } } }
remoteFunction("CajaFuerte", function(action)
	table.insert(cajaCalls, action)
	return true, cajaInfo
end)
local okUi, errUi = pcall(function()
	load("client/Controllers/RenacerController").start()
	load("client/Controllers/CajaController").start()
	load("client/Controllers/SuerteController").start()
end)
check("los tres controladores arrancan sin errores", okUi, tostring(errUi))
local renacer = load("client/Controllers/RenacerController")
local caja = load("client/Controllers/CajaController")
local suerte = load("client/Controllers/SuerteController")
local function windowNamed(name)
	for _, d in playerGui:GetDescendants() do
		if d.__props.ClassName == "Frame" and d.Name == name then
			return d
		end
	end
	return nil
end
local function buttonByText(root, text)
	for _, b in buttonsOf(root) do
		if textOf(b) == text then
			return b
		end
	end
	return nil
end
local function bigButtons(label, frame)
	for _, phone in PHONES do
		setScreen(phone[2])
		flush()
		local s = scaleOf(frame)
		local small = {}
		for _, b in buttonsOf(frame) do
			local _, _, w, h = rect(b)
			if math.min(w, h) * s < TOUCH - 0.5 then
				table.insert(small, string.format("%s %.0fx%.0f", textOf(b), w * s, h * s))
			end
		end
		check(label .. " en " .. phone[1] .. ": botones de 44 px reales o más", #small == 0, table.concat(small, "; "))
	end
	setScreen(Vector2.new(812, 375))
end
-- Botón RENACER del HUD: aparece al estar listo y abre la ventana una vez sola.
local state = { zones = 4, rebirthReady = false, lucky = LuckyBlock.state({}), boosts = {}, luckyOneIn = 200, caja = cajaInfo }
StateRemote.OnClientEvent:Fire(state)
local hudButton = windowNamed("RENACER")
local rebirthHud
for _, gui in playerGui.__children do
	if gui.Name == "RenacerBoton" then
		rebirthHud = gui
	end
end
local hudRenacer = rebirthHud and buttonsOf(rebirthHud)[1]
check("sin terminar la región no hay botón RENACER", rebirthHud ~= nil and (hudRenacer == nil or not hudRenacer.Visible))
state.rebirthReady = true
StateRemote.OnClientEvent:Fire(state)
advance(2)
local rWindow = windowNamed("Renacer")
check("al terminar la región se abre sola la ventana del Renacer", rWindow ~= nil and rWindow.Visible)
check("pide al servidor la información", #rebirthCalls >= 1 and rebirthCalls[#rebirthCalls][1] == "Info")
local go = rWindow and buttonByText(rWindow, "RENACER")
check("botón RENACER verde en la ventana", go ~= nil)
if go then
	rebirthCalls = {}
	go.Activated:Fire()
	flush()
	local asked = false
	for _, c in rebirthCalls do
		asked = asked or c[1] == "Renacer"
	end
	check("el primer toque solo pide confirmación", not asked and buttonByText(rWindow, "¿SEGURO? TOCA OTRA VEZ") ~= nil)
	buttonByText(rWindow, "¿SEGURO? TOCA OTRA VEZ").Activated:Fire()
	flush()
	advance(0.2) -- la ventana sale animada en 0,14 s (Motion.exit)
	asked = false
	for _, c in rebirthCalls do
		asked = asked or c[1] == "Renacer"
	end
	check("el segundo toque renace y cierra", asked and not rWindow.Visible)
end
renacer.open(2)
flush()
check("Taller: la mejora al máximo dice MÁXIMO", rWindow and buttonByText(rWindow, "MÁXIMO") ~= nil)
local mejorar = rWindow and buttonByText(rWindow, "MEJORAR")
if mejorar then
	rebirthCalls = {}
	mejorar.Activated:Fire()
	check("MEJORAR pide «Mejorar» con su id", #rebirthCalls >= 1 and rebirthCalls[1][1] == "Mejorar" and Rebirth.perkById[rebirthCalls[1][2]] ~= nil)
end
if rWindow then
	renacer.open(1)
	bigButtons("ventana del Renacer", rWindow)
	renacer.open(2)
	bigButtons("Taller del Renacer", rWindow)
	rWindow.Visible = false
end
-- Caja Fuerte
OpenShop.OnClientEvent:Fire("Caja", cajaInfo)
flush()
local cWindow = windowNamed("Caja")
check("OpenShop «Caja» abre la Caja Fuerte", cWindow ~= nil and cWindow.Visible)
local sellAll = cWindow and buttonByText(cWindow, "VENDER TODO")
check("con botón VENDER TODO marcado para el tutorial", sellAll ~= nil and sellAll:GetAttribute("Tutorial") == "venderTodo")
if sellAll then
	cajaCalls = {}
	sellAll.Activated:Fire()
	check("VENDER TODO pide «Vender»", cajaCalls[1] == "Vender")
	bigButtons("Caja Fuerte", cWindow)
	cWindow.Visible = false
end
CajaTuto.OnClientEvent:Fire(4, { done = "sell", target = "venderTodo", goal = "Toca VENDER TODO" }, { { "¡Eso lo compro yo!", "alegre" } })
advance(1)
check("el tutorial de la Caja habla y señala VENDER TODO", #BUJIA_SAID >= 1 and SPOTLIGHT[#SPOTLIGHT] == "venderTodo")
-- Bloque de la Suerte
suerte.open()
flush()
local sWindow = windowNamed("Suerte")
check("la tabla del Bloque de la Suerte se abre", sWindow ~= nil and sWindow.Visible)
local shownPrizes = 0
for _, d in sWindow and sWindow:GetDescendants() or {} do
	if d.__props.ClassName == "TextLabel" and string.find(tostring(d.Text), "%%$") then
		shownPrizes += 1
	end
end
check("enseña el porcentaje de cada premio", shownPrizes == #LuckyBlock.PRIZES, tostring(shownPrizes))
if sWindow then
	bigButtons("Bloque de la Suerte", sWindow)
	sWindow.Visible = false
end
state.boosts = { ores = 300 }
StateRemote.OnClientEvent:Fire(state)
advance(1)
local chip
for _, gui in playerGui.__children do
	local holder = if gui.Name == "PremiosTiempo" then gui else gui:FindFirstChild("PremiosTiempo", true)
	if holder then
		for _, b in buttonsOf(holder) do
			chip = b
		end
	end
end
check("premio de tiempo activo a la vista con lo que queda", chip ~= nil and string.find(textOf(chip), "minerales") ~= nil, chip and textOf(chip) or "")

------------------------------------------------------------------ MOVIMIENTO (Motion, Juice, RenacerFx)
print("Movimiento · lenguaje común (Motion)")
local Motion = load("client/Controllers/Motion")
local UiKit = load("client/Controllers/UiKit")
local COLORS = UiKit.COLORS
local mGui = newGui()
local function panelWithScale(base)
	local f = make("Frame")
	f.Size = UDim2.fromOffset(300, 200)
	f.Visible = false
	f.Parent = mGui
	local s = make("UIScale")
	s.Scale = base
	s:SetAttribute("Base", base)
	s.Parent = f
	return f, s
end
check("salida más rápida que la entrada, y ambas cortas", Motion.EXIT < Motion.ENTER and Motion.ENTER <= 0.3 and Motion.EXIT <= 0.18)
local f1, s1 = panelWithScale(0.8)
Motion.enter(f1)
check("entrar: visible desde el primer fotograma (se puede tocar ya)", f1.Visible)
advance(0.3)
check("entrar: acaba en su escala de reposo (la de la ventana)", math.abs(s1.Scale - 0.8) < 1e-6, tostring(s1.Scale))
Motion.exit(f1)
check("salir: sigue visible mientras sale", f1.Visible)
advance(0.2)
check("salir: se oculta al acabar y recupera su escala", not f1.Visible and math.abs(s1.Scale - 0.8) < 1e-6)
-- Diez toques seguidos: manda el último.
for i = 1, 10 do
	if i % 2 == 1 then
		Motion.enter(f1)
	else
		Motion.exit(f1)
	end
	advance(0.03)
end
advance(0.3)
check("diez toques seguidos acabando en cerrar: cerrada", not f1.Visible)
for i = 1, 9 do
	if i % 2 == 1 then
		Motion.enter(f1)
	else
		Motion.exit(f1)
	end
	advance(0.03)
end
advance(0.3)
check("nueve toques seguidos acabando en abrir: abierta", f1.Visible)
Motion.exit(f1)
Motion.cancel(f1)
advance(0.3)
check("una salida anulada (se vuelve a abrir) no oculta", f1.Visible)
player:SetAttribute("ReducedMotion", true)
Motion.exit(f1)
check("reducir movimiento: cerrar es inmediato", not f1.Visible)
Motion.enter(f1)
check("reducir movimiento: abrir sin escala", f1.Visible and math.abs(s1.Scale - 0.8) < 1e-6)
player:SetAttribute("ReducedMotion", nil)
check("vuelo: el tiempo crece con la raíz de la distancia, entre 0,15 y 0,45 s",
	Motion.flyTime(0) == 0.15 and Motion.flyTime(10000) == 0.45 and Motion.flyTime(400) < Motion.flyTime(1600) and Motion.flyTime(1600) < 2 * Motion.flyTime(400))

-- Botón con rebote (UiKit.button usa Motion.press).
local pressed = UiKit.button(mGui, { Size = UDim2.fromOffset(120, 50) }, "OK", COLORS.green, nil, function() end)
local pressScale = pressed.frame:FindFirstChildOfClass("UIScale")
pressed.frame.MouseButton1Down:Fire()
check("pulsar: el botón se aplasta a 0,94", math.abs(pressScale.Scale - 0.94) < 1e-6)
pressed.frame.MouseButton1Up:Fire()
check("soltar: vuelve a 1 con rebote", math.abs(pressScale.Scale - 1) < 1e-6)
player:SetAttribute("ReducedMotion", true)
pressed.frame.MouseButton1Down:Fire()
check("reducir movimiento: pulsar no mueve el botón", math.abs(pressScale.Scale - 1) < 1e-6)
player:SetAttribute("ReducedMotion", nil)

-- Ventana de UiKit: cerrar y abrir enseguida no la deja cerrada.
local w2 = UiKit.window(mGui, "Prueba", "PRUEBA", "star", COLORS.blue, Vector2.new(400, 300), {})
w2.open()
w2.close()
w2.open()
advance(0.3)
check("ventana: cerrar y volver a abrir enseguida la deja abierta", w2.frame.Visible)
w2.close()
advance(0.3)
check("ventana: cerrar la oculta tras la salida", not w2.frame.Visible)

print("Movimiento · venta con monedas volando (Juice.sold)")
local Juice = load("client/Controllers/Juice")
local coinBox = make("Frame")
coinBox.Size = UDim2.fromOffset(112, 40)
coinBox.Position = UDim2.fromOffset(400, 10)
coinBox.Parent = mGui
local valor = make("TextLabel")
valor.Name = "Valor"
valor.TextColor3 = Color3.new(1, 1, 1)
valor.Parent = coinBox
local function coinsOnScreen()
	local n = 0
	for _, c in mGui.__children do
		if c.Name == "Icono_coin" then
			n += 1
		end
	end
	return n
end
Juice.sold(coinBox, 1500, true)
advance(0.5)
local flying = coinsOnScreen()
check("móvil: también vuelan monedas, pocas (como mucho 6)", flying >= 1 and flying <= 6, tostring(flying))
check("el importe «+1.5K» sale junto al saldo", findText(coinBox, "+1.5K") ~= nil)
advance(2)
check("las monedas desaparecen al llegar (no se quedan en pantalla)", coinsOnScreen() == 0)
player:SetAttribute("ReducedMotion", true)
Juice.sold(coinBox, 300, false)
advance(0.1)
check("reducir movimiento: sin vuelo, el saldo cambia de color", coinsOnScreen() == 0 and valor.TextColor3 ~= Color3.new(1, 1, 1))
advance(0.5)
check("y vuelve a su color", valor.TextColor3 == Color3.new(1, 1, 1))
player:SetAttribute("ReducedMotion", nil)

print("Movimiento · fiesta del Renacer (RenacerFx)")
local RenacerFx = load("client/Controllers/RenacerFx")
RenacerFx.play(3)
local fiesta = playerGui:FindFirstChild("RenacerFiesta")
check("renacer: cartel «¡RENACISTE!» con «Renacido x3»", fiesta and fiesta.Enabled and findText(fiesta, "¡RENACISTE!") ~= nil and findText(fiesta, "Renacido x3") ~= nil)
local stars = 0
for _, c in fiesta.__children do
	if c.Name == "Icono_star" then
		stars += 1
	end
end
check("renacer: corona de estrellas", stars >= 8, tostring(stars))
local blocking = false
for _, d in fiesta:GetDescendants() do
	if d:IsA("GuiButton") or (d:IsA("GuiObject") and d.Active) then
		blocking = true
	end
end
check("renacer: nada captura toques (se puede seguir jugando)", not blocking)
advance(2.2)
check("renacer: se va solo en menos de 2,2 s", not fiesta.Enabled and #fiesta.__children == 0)
player:SetAttribute("ReducedMotion", true)
RenacerFx.play(4)
stars = 0
for _, c in fiesta.__children do
	if c.Name == "Icono_star" then
		stars += 1
	end
end
check("renacer con «reducir movimiento»: cartel sin estrellas ni destello", findText(fiesta, "Renacido x4") ~= nil and stars == 0)
advance(2.2)
player:SetAttribute("ReducedMotion", nil)

------------------------------------------------------------------ ICONOS
local missing = {}
for name in usedIcons do
	if not ICON_NAMES[name] then
		table.insert(missing, name)
	end
end
table.sort(missing)
check("todos los iconos usados existen en Shared.Icons", #missing == 0, table.concat(missing, ", "))

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
