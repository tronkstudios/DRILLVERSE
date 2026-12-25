------------------------------------------------------------------ HUD ENTERO: SOLAPES
-- tests/luau/hud_solapes.py pone delante SOURCES, ICON_NAMES y el doble de Roblox de
-- tiendas_ui.luau (hasta la sección DRILLSHOP). Aquí se arrancan a la vez los módulos reales que
-- pintan el HUD y se mide, pieza contra pieza, en PC y en móviles.
-- Qué NO mide: el ancho real de cada letra (se estima), el 3D, los carteles sobre el mundo
-- (BillboardGui) ni las ventanas grandes centradas (tienen su propia prueba en tiendas_ui).

------------------------------------------------------------------ DOBLE: AJUSTES PARA EL HUD
-- Un fallo dentro de una tarea no tumba la prueba: se apunta y se informa al final.
local ERRORS = {}
local function note(err)
	local text = tostring(err)
	for _, seen in ERRORS do
		if seen == text then
			return
		end
	end
	table.insert(ERRORS, text)
end
function task.spawn(f, ...)
	local co = coroutine.create(f)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		note(debug.traceback(co, tostring(err)))
	end
	return co
end
function task.wait(t)
	local co = coroutine.running()
	if coroutine.isyieldable() then
		table.insert(delayed, { clock + (t or 0), function()
			if coroutine.status(co) == "suspended" then
				local ok, err = coroutine.resume(co)
				if not ok then
					note(debug.traceback(co, tostring(err)))
				end
			end
		end, table.pack() })
		coroutine.yield()
	end
	return t or 0
end

-- Remotos: cualquiera que se pida existe (RemoteEvent que también sirve de RemoteFunction).
I.FireServer = function() end
I.InvokeServer = function() return nil end
I.FireClient = function() end
I.Clone = function(self)
	local copy = make(self.__props.ClassName)
	for k, v in self.__props do
		if k ~= "Parent" then
			copy.__props[k] = v
		end
	end
	for _, c in self.__children do
		c:Clone().Parent = copy
	end
	return copy
end
I.GetFullName = function(self) return self.__props.Name end
I.IsAncestorOf = function(self, other) return other:IsDescendantOf(self) end
I.GetPivot = function(self) return self.__props.Pivot or CFrame.new() end
I.GetAttributes = function(self) return table.clone(self.__attributes) end
I.GetTags = function(self)
	local out = {}
	for tag in self.__tags do
		table.insert(out, tag)
	end
	return out
end
I.RemoveTag = function(self, tag) self.__tags[tag] = nil end
I.ScaleTo = function() end
I.GetScale = function() return 1 end
I.Play = function() end
I.Stop = function() end
I.Pause = function() end
I.Resume = function() end
I.Emit = function() end
I.LoadAnimation = function() return make("AnimationTrack") end
I.GetPlayingAnimationTracks = function() return {} end
I.GetTextSize = function() return Vector2.new(0, 0) end
I.CaptureFocus = function() end
I.ReleaseFocus = function() end
I.WritePixelsBuffer = function() end
I.WritePixels = function() end
I.GetValue = function() return 0 end
I.BindToClose = function() end
I.MoveTo = function() end
I.ChangeState = function() end
I.GetState = function() return Enum.HumanoidStateType.Running end
I.SetStateEnabled = function() end
I.ApplyImpulse = function() end
I.GetMass = function() return 1 end
I.GetConnectedParts = function() return {} end
I.GetTouchingParts = function() return {} end
I.GetChildrenOfClass = function(self, className)
	local out = {}
	for _, c in self.__children do
		if c.__props.ClassName == className then
			table.insert(out, c)
		end
	end
	return out
end
IS.RemoteEvent = { RemoteEvent = true }
IS.TextBox = { GuiObject = true }
IS.ImageButton = { GuiObject = true, GuiButton = true }
IS.BillboardGui = { LayerCollector = true }
IS.SurfaceGui = { LayerCollector = true }
IS.UIScale = {}
EVENTS.OnClientInvoke = true
EVENTS.Died = true
EVENTS.Touched = true
EVENTS.FocusLost = true
EVENTS.Triggered = true
EVENTS.CharacterAdded = true
EVENTS.CharacterRemoving = true
EVENTS.DescendantAdded = true
EVENTS.DescendantRemoving = true
EVENTS.ChildRemoved = true
EVENTS.AttributeChanged = true
EVENTS.Stepped = true
EVENTS.HealthChanged = true
EVENTS.StateChanged = true
EVENTS.Completed = true
EVENTS.Ended = true
EVENTS.Destroying = true
EVENTS.MouseButton2Click = true
EVENTS.TouchTap = true
EVENTS.MoveToFinished = true
EVENTS.Running = true

local function remoteIn(folder, name)
	local found = folder:FindFirstChild(name)
	if found then
		return found
	end
	local r = make("RemoteEvent")
	r.Name = name
	r.Parent = folder
	return r
end
local autoFolders = { [remotesFolder] = true }
local rawWait = I.WaitForChild
function I:WaitForChild(name, timeout)
	local found = self:FindFirstChild(name)
	if found then
		return found
	end
	if autoFolders[self] then
		return remoteIn(self, name)
	end
	if self == replicated and (name == "CombatRemotes" or name == "Remotes") then
		local folder = make("Folder")
		folder.Name = name
		folder.Parent = replicated
		autoFolders[folder] = true
		return folder
	end
	-- Como en Roblox: dentro de una tarea espera (hasta timeout, o 5 s) y si no aparece da nil.
	if coroutine.isyieldable() then
		local waited = 0
		while waited < (timeout or 5) do
			task.wait(0.25)
			waited += 0.25
			found = self:FindFirstChild(name)
			if found then
				return found
			end
		end
		return nil
	end
	if timeout then
		return nil
	end
	return rawWait(self, name)
end
-- Los remotos también se piden por índice (remotes.State.OnClientEvent).
local function indexRemote(folder)
	local mt = getmetatable(folder)
	return setmetatable(folder, {
		__index = function(self, key)
			local value = mt.__index(self, key)
			if value == nil and type(key) == "string" and string.match(key, "^%u") then
				return remoteIn(self, key)
			end
			return value
		end,
		__newindex = mt.__newindex,
	})
end
indexRemote(remotesFolder)
remotesFolder.Name = "Remotes"
remotesFolder.Parent = replicated

-- Servicios que el doble de las tiendas no traía.
local function stubService(fields)
	fields = fields or {}
	return setmetatable(fields, { __index = function(t, k)
		if type(k) == "string" and (string.match(k, "ed$") or string.match(k, "ing$") or string.match(k, "Changed")) then
			local s = newSignal()
			rawset(t, k, s)
			return s
		end
		return function() return nil end
	end })
end
services.SoundService = stubService({ RespectFilteringEnabled = true })
services.TextService = stubService({ GetTextSize = function(_, text, size) return Vector2.new(#(text or "") * (size or 14) * 0.55, size or 14) end })
services.Debris = stubService({ AddItem = function() end })
services.StarterGui = stubService({ SetCoreGuiEnabled = function() end, SetCore = function() end, GetCore = function() return nil end })
services.ContentProvider = stubService({ PreloadAsync = function() end })
services.HttpService = stubService({ GenerateGUID = function() return "guid" end, JSONEncode = function() return "{}" end, JSONDecode = function() return {} end })
services.SocialService = stubService()
services.PolicyService = stubService()
services.Teams = stubService({ GetTeams = function() return {} end })
services.ProximityPromptService = stubService()
services.VRService = stubService({ VREnabled = false })
services.HapticService = stubService({ IsVibrationSupported = function() return false end })
services.Workspace = workspace
services.TeleportService = stubService()
services.AssetService = stubService({ CreateEditableImage = function() return nil end })
services.Chat = stubService()
services.TextChatService = stubService()
services.PathfindingService = stubService()
services.CollectionService.GetInstanceRemovedSignal = function() return newSignal() end
services.RunService.RenderStepped = newSignal()
services.RunService.Stepped = newSignal()
services.RunService.PostSimulation = newSignal()
services.RunService.PreSimulation = newSignal()
services.RunService.IsClient = function() return true end
services.RunService.IsServer = function() return false end
services.RunService.BindToRenderStep = function() end
services.RunService.UnbindFromRenderStep = function() end
services.UserInputService.InputEnded = newSignal()
services.UserInputService.InputChanged = newSignal()
services.UserInputService.TouchStarted = newSignal()
services.UserInputService.TouchEnded = newSignal()
services.UserInputService.TouchTap = newSignal()
services.UserInputService.JumpRequest = newSignal()
services.UserInputService.GamepadConnected = newSignal()
services.UserInputService.GamepadDisconnected = newSignal()
services.UserInputService.WindowFocused = newSignal()
services.UserInputService.WindowFocusReleased = newSignal()
services.UserInputService.GetMouseLocation = function() return Vector2.new(0, 0) end
services.UserInputService.IsKeyDown = function() return false end
services.UserInputService.IsMouseButtonPressed = function() return false end
services.UserInputService.GetConnectedGamepads = function() return {} end
services.UserInputService.GetFocusedTextBox = function() return nil end
services.UserInputService.MouseBehavior = Enum.MouseBehavior.Default
services.Players.PlayerAdded = newSignal()
services.Players.GetPlayerFromCharacter = function() return nil end
services.GuiService.MenuOpened = newSignal()
services.GuiService.MenuClosed = newSignal()
services.GuiService.IsTenFootInterface = function() return false end
services.Lighting.ClockTime = 14
for _, service in services do
	if type(service) == "table" and getmetatable(service) == nil and service.GetPropertyChangedSignal == nil then
		service.GetPropertyChangedSignal = function() return newSignal() end
	end
end
services.SoundService.GetPropertyChangedSignal = function() return newSignal() end
game.GetService = function(_, name)
	return services[name] or (function()
		local s = stubService()
		services[name] = s
		return s
	end)()
end
game.Workspace = workspace
workspace.Raycast = function() return nil end
workspace.GetPartBoundsInRadius = function() return {} end
workspace.GetPartBoundsInBox = function() return {} end
workspace.GetServerTimeNow = function() return clock end
workspace.Gravity = 196
workspace.DistributedGameTime = 0
camera.CFrame = CFrame.new(0, 10, 10)
camera.FieldOfView = 70
camera.ScreenPointToRay = function() return { Origin = Vector3.new(), Direction = Vector3.new(0, 0, -1) } end
camera.ViewportPointToRay = camera.ScreenPointToRay
player.UserId = 1
player.DisplayName = "Jugador"
player.GetMouse = function() return { Hit = CFrame.new(), Target = nil, X = 0, Y = 0, Move = newSignal(), Button1Down = newSignal(), Button1Up = newSignal(), Icon = "" } end
player.GetJoinData = function() return {} end
player.IsInGroup = function() return false end
player.GetRankInGroup = function() return 0 end
DateTime = { now = function() return { UnixTimestamp = 0, UnixTimestampMillis = 0, FormatLocalTime = function() return "" end } end }
utf8 = utf8 or {}
Random = Random or { new = function() return { NextNumber = function(_, a, b) return (a or 0) end, NextInteger = function(_, a) return a end } end }
PhysicalProperties = { new = function(...) return { ... } end }
NumberRange = { new = function(...) return { ... } end }
Region3 = { new = function(...) return { ... } end }
BrickColor = { new = function(...) return { ... } end }
Ray = { new = function(o, d) return { Origin = o, Direction = d } end }
Faces = { new = function(...) return { ... } end }
Axes = { new = function(...) return { ... } end }
PathWaypoint = { new = function(...) return { ... } end }
SharedTable = SharedTable or { new = function() return {} end }
if not os.clock then os.clock = function() return clock end end

C3.ToHex = function(c) return string.format("%02X%02X%02X", math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255)) end
C3.ToHSV = function(c) return c.R, c.G, c.B end
Color3.fromHex = function() return Color3.new(1, 1, 1) end
CF.Inverse = function(a) return a end
CF.ToWorldSpace = function(a) return a end
CF.ToObjectSpace = function(a) return a end
CF.PointToObjectSpace = function(_, p) return p end
CF.PointToWorldSpace = function(_, p) return p end
CF.VectorToWorldSpace = function(_, p) return p end
CF.Lerp = function(a) return a end
CF.ToEulerAnglesXYZ = function() return 0, 0, 0 end
CF.GetComponents = function(a) return a.Position.X, a.Position.Y, a.Position.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1 end
V3.Lerp = function(a, b, t) return a + (b - a) * t end
V3.Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
V3.Cross = function(a, b) return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
V3.__div = function(a, b) return Vector3.new(a.X / b, a.Y / b, a.Z / b) end
V2.Lerp = function(a, b, t) return a + (b - a) * t end
V2.__div = function(a, b) return Vector2.new(a.X / b, a.Y / b) end
V2.__unm = function(a) return Vector2.new(-a.X, -a.Y) end
Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
Vector2.one = Vector2.new(1, 1)
CFrame.identity = CFrame.new()
CFrame.fromEulerAnglesXYZ = CFrame.Angles
CFrame.fromOrientation = CFrame.Angles
CFrame.fromAxisAngle = function() return CFrame.new() end
CFrame.fromMatrix = function(p) return CFrame.new(p) end

-- Personaje en el mundo.
local character = make("Model")
character.Name = "Jugador"
local rootPart = make("Part")
rootPart.Name = "HumanoidRootPart"
rootPart.Position = Vector3.new(0, 5, 0) -- se mueve a la Pradera tras cargar Fields
rootPart.CFrame = CFrame.new(0, 5, 0)
rootPart.Size = Vector3.new(2, 2, 1)
rootPart.Parent = character
local humanoid = make("Humanoid")
humanoid.Name = "Humanoid"
humanoid.Health, humanoid.MaxHealth, humanoid.WalkSpeed = 100, 100, 16
humanoid.Parent = character
local head = make("Part")
head.Name = "Head"
head.Position = Vector3.new(0, 7, 0)
head.Parent = character
character.PrimaryPart = rootPart
character.Parent = workspace
player.Character = character
player.CharacterAdded = newSignal()

------------------------------------------------------------------ GEOMETRÍA REAL (con UIScale)
-- Alto automático más fiel: suma la lista, el UIPadding y los textos que se parten en líneas.
local function paddingOf(object)
	local p = layoutOf(object, "UIPadding")
	if not p then
		return 0, 0, 0, 0
	end
	local function off(u) return if u then u.Offset else 0 end
	return off(p.PaddingLeft), off(p.PaddingTop), off(p.PaddingRight), off(p.PaddingBottom)
end
local function textHeight(object, width)
	local size = object.TextSize or 14
	local text = tostring(object.Text or "")
	text = string.gsub(text, "<[^>]+>", "")
	local chars = utf8.len(text) or #text
	if chars == 0 then
		return 0
	end
	local perLine = math.max(1, math.floor(width / (size * 0.55)))
	local lines = if object.TextWrapped then math.ceil(chars / perLine) else 1
	return math.ceil(lines * size * 1.15)
end
local function widthOf(object)
	local size = object.Size
	if size.X.Scale == 0 then
		return size.X.Offset
	end
	local parent = object.__props.Parent
	local pw = SCREEN.X
	if parent and parent.__props.ClassName ~= "ScreenGui" then
		local l, _, r = paddingOf(parent)
		pw = widthOf(parent) - l - r
	end
	return size.X.Scale * pw + size.X.Offset
end
-- UIListLayout horizontal con Wraps (la fila de eventos): reparte los hijos en filas que caben en
-- el ancho, cada fila alineada según HorizontalAlignment. Devuelve {hijo = {x, y, w, h}} relativo a
-- la caja de contenido y el alto total.
local function wrapLayout(parent, list)
	local l, _, r = paddingOf(parent)
	local pw = widthOf(parent) - l - r
	local gap = if list.Padding then list.Padding.Offset else 0
	local kids = {}
	for _, c in parent.__children do
		if c:IsA("GuiObject") and c.Visible then
			table.insert(kids, c)
		end
	end
	table.sort(kids, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	local rows, row = {}, { w = 0, h = 0, items = {} }
	for _, c in kids do
		local cw = c.Size.X.Scale * pw + c.Size.X.Offset
		local ch = c.Size.Y.Offset
		if c.AutomaticSize and (c.AutomaticSize.Name == "Y" or c.AutomaticSize.Name == "XY") and ch == 0 then
			ch = autoHeight(c)
		end
		if #row.items > 0 and row.w + gap + cw > pw then
			table.insert(rows, row)
			row = { w = 0, h = 0, items = {} }
		end
		row.w += (if #row.items > 0 then gap else 0) + cw
		row.h = math.max(row.h, ch)
		table.insert(row.items, { c, cw, ch })
	end
	if #row.items > 0 then
		table.insert(rows, row)
	end
	local align = list.HorizontalAlignment and list.HorizontalAlignment.Name
	local out, y = {}, 0
	for _, rw in rows do
		local free = pw - rw.w
		local x = if align == "Right" then free elseif align == "Center" then free / 2 else 0
		for _, item in rw.items do
			out[item[1]] = { x, y, item[2], item[3] }
			x += item[2] + gap
		end
		y += rw.h + gap
	end
	return out, if #rows > 0 then y - gap else 0
end
local function wrapsOf(object)
	local list = object and object.__props and layoutOf(object, "UIListLayout")
	if list and list.Wraps and list.FillDirection ~= nil and list.FillDirection.Name == "Horizontal" then
		return list
	end
	return nil
end

autoHeight = function(object)
	local wrapList = wrapsOf(object)
	if wrapList then
		local _, total = wrapLayout(object, wrapList)
		local _, top, _, bottom = paddingOf(object)
		return total + top + bottom
	end
	local list = layoutOf(object, "UIListLayout")
	local vertical = list and not (list.FillDirection and list.FillDirection.Name == "Horizontal")
	local gap = if list and list.Padding then list.Padding.Offset else 0
	local _, top, _, bottom = paddingOf(object)
	local total, count = 0, 0
	local left, _, right = paddingOf(object)
	local width = widthOf(object) - left - right
	for _, c in object.__children do
		if c:IsA("GuiObject") and c.Visible then
			local h = c.Size.Y.Offset
			if c.AutomaticSize and (c.AutomaticSize.Name == "Y" or c.AutomaticSize.Name == "XY") and h == 0 then
				if (c.__props.ClassName == "TextLabel" or c.__props.ClassName == "TextButton") and #c.__children == 0 then
					h = textHeight(c, c.Size.X.Scale * width + c.Size.X.Offset)
				else
					h = autoHeight(c)
				end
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
	local limit = layoutOf(object, "UISizeConstraint")
	local minimum = if limit and limit.MinSize then limit.MinSize.Y else 0
	return math.max(total + top + bottom, minimum)
end

-- Marco con UIGridLayout y AutomaticSize (el carril de accesos): mide su rejilla.
local baseRect = rect
rect = function(object)
	local grid = object.__props and layoutOf(object, "UIGridLayout")
	if grid and object.AutomaticSize and object.AutomaticSize.Name ~= "None" and object.Size.X.Offset == 0 then
		local count = 0
		for _, c in object.__children do
			if c:IsA("GuiObject") and c.Visible then
				count += 1
			end
		end
		local cols = math.max(1, math.min(grid.FillDirectionMaxCells or count, count))
		local rows = math.ceil(count / cols)
		local cell, pad = grid.CellSize, grid.CellPadding
		local w = cols * cell.X.Offset + (cols - 1) * pad.X.Offset
		local h = rows * cell.Y.Offset + math.max(0, rows - 1) * pad.Y.Offset
		local parent = object.__props.Parent
		local px, py, pw, ph = 0, 0, SCREEN.X, SCREEN.Y
		if parent and parent.__props.ClassName ~= "ScreenGui" then
			px, py, pw, ph = baseRect(parent)
		end
		local pos, anchor = object.Position, object.AnchorPoint
		return px + pos.X.Scale * pw + pos.X.Offset - anchor.X * w, py + pos.Y.Scale * ph + pos.Y.Offset - anchor.Y * h, w, h
	end
	-- Pieza suelta en el ScreenGui con AutomaticSize Y (la caja de Bujía, la columna derecha).
	local parent = object.__props and object.__props.Parent
	if parent and parent.__props.ClassName == "ScreenGui" and object.AutomaticSize
		and (object.AutomaticSize.Name == "Y" or object.AutomaticSize.Name == "XY") and object.Size.Y.Offset == 0 and object.Size.Y.Scale == 0 then
		local size, pos, anchor = object.Size, object.Position, object.AnchorPoint
		local w = size.X.Scale * SCREEN.X + size.X.Offset
		local h = autoHeight(object)
		return pos.X.Scale * SCREEN.X + pos.X.Offset - anchor.X * w, pos.Y.Scale * SCREEN.Y + pos.Y.Offset - anchor.Y * h, w, h
	end
	local wrapList = parent and parent.__props.ClassName ~= "ScreenGui" and wrapsOf(parent)
	if wrapList and object:IsA("GuiObject") then
		local spots = wrapLayout(parent, wrapList)
		local spot = spots[object]
		if spot then
			local px, py = contentBox(parent)
			return px + spot[1], py + spot[2], spot[3], spot[4]
		end
	end
	local x, y, w, h = baseRect(object)
	-- UIListLayout con HorizontalAlignment (la columna derecha y la fila de eventos van a la derecha).
	local list = parent and parent.__props.ClassName ~= "ScreenGui" and layoutOf(parent, "UIListLayout")
	local align = list and list.HorizontalAlignment and list.HorizontalAlignment.Name
	if list and object:IsA("GuiObject") and (align == "Right" or align == "Center") then
		local px, _, pw = contentBox(parent)
		local horizontal = list.FillDirection ~= nil and list.FillDirection.Name == "Horizontal"
		local free
		if horizontal then
			local gap = if list.Padding then list.Padding.Offset else 0
			local used, count = 0, 0
			for _, c in parent.__children do
				if c:IsA("GuiObject") and c.Visible then
					local _, _, cw = baseRect(c)
					used += cw
					count += 1
				end
			end
			free = pw - used - gap * math.max(count - 1, 0)
		else
			free = pw - w
			x = px
		end
		x += if align == "Right" then free else free / 2
	end
	return x, y, w, h
end

local function ownScale(object)
	for _, c in object.__children do
		if c.__props.ClassName == "UIScale" then
			return c.Scale or 1
		end
	end
	return 1
end

-- Rectángulo real en pantalla: la UIScale de cada pieza crece desde su AnchorPoint.
local function real(object)
	local parent = object.__props.Parent
	local x, y, w, h = rect(object)
	local s = ownScale(object)
	if not parent or parent.__props.ClassName == "ScreenGui" then
		local a = object.AnchorPoint
		return x + a.X * w * (1 - s), y + a.Y * h * (1 - s), w * s, h * s, s
	end
	local rx, ry, _, _, ps = real(parent)
	local dx, dy = rect(parent)
	local a = object.AnchorPoint
	local ox, oy = (x - dx) * ps, (y - dy) * ps
	local W, H = w * ps, h * ps
	return rx + ox + a.X * W * (1 - s), ry + oy + a.Y * H * (1 - s), W * s, H * s, ps * s
end
-- Los módulos leen AbsolutePosition y AbsoluteSize: que vean la medida real.
ABS_RECT = function(object)
	local x, y, w, h = real(object)
	return x, y, w, h
end

-- Roblox avisa cuando cambian AbsolutePosition y AbsoluteSize: el doble lo hace tras cada paso.
local watched = setmetatable({}, { __mode = "k" })
local rawSignal = I.GetPropertyChangedSignal
function I:GetPropertyChangedSignal(key)
	if (key == "AbsolutePosition" or key == "AbsoluteSize") and IS[self.__props.ClassName] and IS[self.__props.ClassName].GuiObject then
		watched[self] = watched[self] or {}
	end
	return rawSignal(self, key)
end
local function pump()
	for _ = 1, 8 do
		local any = false
		for object, last in watched do
			local ok, x, y, w, h = pcall(real, object)
			if ok then
				if last.x ~= x or last.y ~= y then
					last.x, last.y = x, y
					any = true
					changed(object, "AbsolutePosition")
				end
				if last.w ~= w or last.h ~= h then
					last.w, last.h = w, h
					any = true
					changed(object, "AbsoluteSize")
				end
			end
		end
		flush()
		if not any then
			return
		end
	end
end
local rawAdvance = advance
advance = function(seconds)
	-- Fotogramas de 0,1 s: los módulos que se repintan en RenderStepped o Heartbeat también corren.
	local steps = math.max(1, math.floor(seconds / 0.1 + 0.5))
	for _ = 1, steps do
		rawAdvance(0.1)
		local run = services.RunService
		for _, signal in { run.RenderStepped, run.PreRender, run.Heartbeat, run.Stepped, run.PostSimulation } do
			local ok, err = pcall(signal.Fire, signal, 0.1)
			if not ok then
				note("fotograma: " .. tostring(err))
			end
		end
	end
	pump()
end

------------------------------------------------------------------ CONTROLES TÁCTILES DE ROBLOX
-- Como los pone el módulo de controles de Roblox: botón de saltar y zona del joystick dinámico.
local touchGui = make("ScreenGui")
touchGui.Name = "TouchGui"
local touchFrame = make("Frame")
touchFrame.Name = "TouchControlFrame"
touchFrame.Size = UDim2.fromScale(1, 1)
touchFrame.BackgroundTransparency = 1
touchFrame.Parent = touchGui
local jump = make("ImageButton")
jump.Name = "JumpButton"
jump.Parent = touchFrame
local stick = make("Frame")
stick.Name = "DynamicThumbstickFrame"
stick.Parent = touchFrame
local function placeTouch(touch)
	touchGui.Enabled = touch
	touchGui.AbsoluteSize = SCREEN
	local small = math.min(SCREEN.X, SCREEN.Y) <= 500
	local size = if small then 70 else 120
	jump.Size = UDim2.fromOffset(size, size)
	jump.Position = if small then UDim2.new(1, -(size * 1.5 - 10), 1, -size - 20) else UDim2.new(1, -(size * 1.5 - 10), 1, -size * 1.75)
	-- DynamicThumbstick de Roblox: tumbado, el 40 % de la izquierda; de pie, toda la franja de abajo.
	-- STICK_TUMBADO: la franja de tumbado en una pantalla de pie (así lo midió Codex a 320×480).
	local depie = SCREEN.Y > SCREEN.X and not STICK_TUMBADO
	stick.Size = if depie then UDim2.fromScale(1, 0.4) else UDim2.fromScale(0.4, 2 / 3)
	stick.Position = if depie then UDim2.fromScale(0, 0.6) else UDim2.fromScale(0, 1 / 3)
	stick.Visible = touch
	jump.Visible = touch
	touchGui.Parent = if touch then playerGui else nil
end

------------------------------------------------------------------ ARRANQUE DE LOS MÓDULOS
-- Aquí Bujía y su foco son los de verdad (en tiendas_ui solo se apunta lo que se les pide).
STUBS["client/Controllers/BujiaDialogue"] = nil
STUBS["client/Controllers/Spotlight"] = nil
local input = services.UserInputService
local function setInput(touch)
	input.TouchEnabled = touch
	input.KeyboardEnabled = not touch
	input.PreferredInput = if touch then Enum.PreferredInput.Touch else Enum.PreferredInput.KeyboardAndMouse
end

local Fields = load("shared/Config/Fields")
-- En la Pradera: en PC salen también los encargos de la zona en la columna derecha.
rootPart.Position = Fields[1].center
rootPart.CFrame = CFrame.new(Fields[1].center)
local started = {}
local function start(name, fn)
	local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
	started[name] = ok
	if not ok then
		note(name .. ": " .. tostring(err))
	end
end

local function boot(touch, screen)
	setInput(touch)
	setScreen(screen)
	placeTouch(touch)
	start("DropsController", function() load("client/Controllers/DropsController").start() end)
	start("GuideController", function() load("client/Controllers/GuideController").start() end)
	start("BujiaDialogue", function() load("client/Controllers/BujiaDialogue").start() end)
	start("RenacerController", function() task.spawn(load("client/Controllers/RenacerController").start) end)
	start("SuerteController", function() task.spawn(load("client/Controllers/SuerteController").start) end)
	start("CombatController", function()
		local Combat = load("client/Controllers/CombatController")
		Combat.__buildUi()
	end)
	start("Abilities", function()
		local folder = replicated:WaitForChild("CombatRemotes")
		local map = {}
		for _, n in { "Ability" } do
			map[n] = folder:WaitForChild(n)
		end
		load("client/Combat/Abilities").start(map)
	end)
	start("ZoneController", function() load("client/Controllers/ZoneController").start() end)
	start("QuestController", function() load("client/Controllers/QuestController").start() end)
	start("HotbarController", function() load("client/Controllers/HotbarController").start() end)
	start("PremiosController", function() load("client/Controllers/PremiosController").start() end)
	-- Copos de Navidad: la pastilla como la crea Navidad.client (112 x 46 con su UIScale); el
	-- script entero necesita el mapa, así que aquí solo va la pieza que entra en el HUD.
	start("Navidad", function()
		local navidad = make("ScreenGui")
		navidad.Name = "DrillverseNavidad"
		local holder = make("Frame")
		holder.Size = UDim2.fromOffset(112, 46)
		holder.AnchorPoint = Vector2.new(1, 0.5)
		holder.BackgroundTransparency = 1
		make("UIScale").Parent = holder
		local pill = make("TextButton")
		pill.Name = "Copos"
		pill.Size = UDim2.fromScale(1, 1)
		pill.Parent = holder
		holder.Parent = navidad
		navidad.Parent = playerGui
	end)
	start("HudController", function() load("client/Controllers/HudController").start(function() end) end)
	start("Toasts", function() load("client/Controllers/Toasts").start() end)
	advance(1)
end

------------------------------------------------------------------ ESTADO DE JUEGO
local Drills = load("shared/Config/Drills")
local LuckyBlock = load("shared/Config/LuckyBlock")
local function gameState(o)
	o = o or {}
	local upgrades, costs, caps = {}, {}, {}
	for kind in load("shared/Config/Upgrades") do
		upgrades[kind], costs[kind], caps[kind] = 1, 50, 4
	end
	local robots = {}
	for _, def in load("shared/Config/Miners").list do
		robots[def.id] = { count = 0, stored = 0, followers = 0, level = 0, power = 5, price = 100, forSale = true, upgrade = false, place = 1 }
	end
	return {
		coins = o.coins or 10, drill = 1, drillName = Drills[1].name, power = Drills[1].power, hitsPerSecond = 2, multiplier = 1,
		upgrades = upgrades, upgradeCosts = costs, upgradeCaps = caps,
		nextDrillPrice = Drills[2] and Drills[2].price or false, nextDrillName = Drills[2] and Drills[2].name or "",
		backpackCount = o.bag or 10, backpackCapacity = 25, zones = 1, miners = {}, robots = robots, minerSlots = 3, maxEscorts = 1,
		mine = { Level = 0 }, mineCosts = {}, mineRocks = 5, mineOres = "Carbón", mineRespawn = 5,
		rebirthReady = o.rebirth or false, lucky = LuckyBlock.state({}), boosts = o.boosts or {}, luckyOneIn = 200,
		tuercas = 0, tickets = 0, inventory = {}, treasures = {}, drills = { [1] = true },
	}
end
local questState = {
	npcs = { Bujia = { status = "active", step = 2, total = 6, goal = 5, progress = 1, text = "¡Sigue picando!" } },
	level = 1, xp = 0, xpNeed = 100, tuercas = 0, used = 0, slots = 3, zones = 1, boardLevels = {}, missions = {},
}
local function fire(name, ...)
	local remote = remotesFolder:WaitForChild(name)
	local args = table.pack(...)
	local ok, err = pcall(function()
		remote.OnClientEvent:Fire(table.unpack(args, 1, args.n))
	end)
	if not ok then
		note(name .. ": " .. tostring(err))
	end
end

------------------------------------------------------------------ PIEZAS EN PANTALLA
-- Capas que tapan a propósito toda la pantalla o viven en la barra de Roblox (no son HUD).
local OVERLAY = {
	DrillverseIntro = true, DrillverseMenu = true, DrillverseViaje = true, RenacerFiesta = true, BujiaFoco = true,
	DrillverseAudio = true, DrillverseAudioPanel = true, Comodidad = true, Revelacion = true, DrillverseCajas = true,
	-- Ventanas (tienen su prueba en tiendas_ui): cuando se abren, el HUD se aparta.
	Renacer = true, CajaFuerte = true, BloqueSuerte = true, Tesoros = true, DrillverseEstirpe = true, DrillverseCapsulas = true,
}
-- Contenedores que solo ordenan: cuenta lo que llevan dentro.
-- TouchControlFrame ocupa toda la pantalla, pero no es una ventana: lleva el salto y el joystick.
local EXPAND = { ColumnaDerecha = true, Eventos = true, Avisos = true, Cartas = true, TouchControlFrame = true }
-- Piezas que se miden enteras aunque su fondo sea transparente (su contenido va pegado).
local WHOLE = { Caja = true, DynamicThumbstickFrame = true }
local function shownReal(object)
	local node = object
	while node and node.__props.ClassName ~= "ScreenGui" do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.__props.Parent
	end
	return node == nil or node.Enabled ~= false
end
local function isWindow(object)
	local parent = object.__props.Parent
	local root = parent == nil or parent.__props.ClassName == "ScreenGui"
	return object:HasTag("PanelGrande") or (root and object.Size == UDim2.fromScale(1, 1))
end
local function pieces()
	local out = {}
	local function add(gui, object)
		if not object:IsA("GuiObject") or not shownReal(object) or (isWindow(object) and not EXPAND[object.Name]) then
			return
		end
		local holder = object.__props.ClassName == "Frame" and (object.BackgroundTransparency or 0) >= 1
			and not object:FindFirstChildOfClass("UIStroke")
		if EXPAND[object.Name] or (holder and not WHOLE[object.Name]) then
			for _, c in object.__children do
				add(gui, c)
			end
			return
		end
		local x, y, w, h = real(object)
		if w < 2 or h < 2 then
			-- Marco vacío que solo sostiene (el carril de avisos): mira dentro.
			for _, c in object.__children do
				add(gui, c)
			end
			return
		end
		table.insert(out, { name = gui.Name .. "/" .. object.Name, label = textOf(object), object = object, x = x, y = y, w = w, h = h })
	end
	for _, gui in playerGui.__children do
		if gui.__props.ClassName == "ScreenGui" and gui.Enabled ~= false and not OVERLAY[gui.Name] then
			for _, c in gui.__children do
				add(gui, c)
			end
		end
	end
	return out
end
local function hits(a, b, margin)
	margin = margin or 0
	return a.x < b.x + b.w + margin - 1 and b.x < a.x + a.w + margin - 1 and a.y < b.y + b.h + margin - 1 and b.y < a.y + a.h + margin - 1
end
-- Pares que se tocan a propósito: la meta cuelga de la banda; los dos controles de Roblox.
local ALLOWED = {
	["TouchGui/DynamicThumbstickFrame|TouchGui/JumpButton"] = true,
}
-- Dentro de una misma pieza (el botón de habilidad con su tecla y su nombre) no es solape.
local SAME_PIECE = { AbilityHud = true, BujiaSubtitulos = true }
local function describe(p)
	return string.format("%s «%s» (%d,%d %dx%d)", p.name, string.sub(p.label, 1, 24), p.x, p.y, p.w, p.h)
end
local function dump(object, depth, maxDepth)
	if depth > maxDepth then
		return
	end
	local ok, x, y, w, h = pcall(real, object)
	print(string.format("%s%s [%s] vis=%s %s", string.rep("  ", depth), object.Name, object.__props.ClassName,
		tostring(object.Visible), if ok and object:IsA("GuiObject") then string.format("(%d,%d %dx%d)", x, y, w, h) else ""))
	for _, c in object.__children do
		if c:IsA("GuiObject") or c.__props.ClassName == "ScreenGui" then
			dump(c, depth + 1, maxDepth)
		end
	end
end
DUMP = dump
-- La zona del joystick es grande e invisible: un rótulo encima no estorba, un botón sí (se queda el toque). Con la
-- bandeja del menú abierta o con el aviso central, que piden un toque, no se está moviendo.
local STICK = "TouchGui/DynamicThumbstickFrame"
local function sinTocar(a, b)
	local otro = if a.name == STICK then b elseif b.name == STICK then a else nil
	return otro ~= nil and (player:GetAttribute("MenuAbierto") == true or otro.name == "DrillverseAvisoCentral/Aviso"
		or not (otro.object:IsA("GuiButton") or otro.object.Active == true))
end
local CARD = "DrillverseHudDerecha/Objetivo"
local MANDOS = { ["TouchGui/JumpButton"] = true, [STICK] = true, ["DrillverseHotbar/Herramientas"] = true }
local function measure(title, soloTarjeta)
	local list = pieces()
	local visto = {}
	local clash, outsideList = {}, {}
	for i = 1, #list do
		local a = list[i]
		if a.x < -1 or a.y < -1 or a.x + a.w > SCREEN.X + 1 or a.y + a.h > SCREEN.Y + 1 then
			table.insert(outsideList, describe(a))
		end
		for j = i + 1, #list do
			local b = list[j]
			local key1, key2 = a.name .. "|" .. b.name, b.name .. "|" .. a.name
			local sameGui = a.name:match("^[^/]+") == b.name:match("^[^/]+") and SAME_PIECE[a.name:match("^[^/]+")]
			if hits(a, b) and not sameGui and not sinTocar(a, b) and not ALLOWED[key1] and not ALLOWED[key2] and not a.object:IsDescendantOf(b.object) and not b.object:IsDescendantOf(a.object) then
				local suyo = (a.name == CARD and MANDOS[b.name]) or (b.name == CARD and MANDOS[a.name])
				table.insert(if soloTarjeta and not suyo then visto else clash, describe(a) .. "  ×  " .. describe(b))
			end
		end
	end
	if HUD_TODO then
		print("      piezas en " .. title .. ":")
		for _, p in list do
			print("        " .. describe(p))
		end
	end
	check(title .. ": 0 solapes", #clash == 0, if #clash > 0 then "\n        " .. table.concat(clash, "\n        ") else nil)
	for _, v in visto do
		print("      visto: " .. v)
	end
	if soloTarjeta then
		return clash
	end
	check(title .. ": todo dentro de la pantalla", #outsideList == 0, if #outsideList > 0 then "\n        " .. table.concat(outsideList, "\n        ") else nil)
	return clash
end

------------------------------------------------------------------ PANTALLAS Y ESTADOS
local SCREENS = {
	{ name = "PC 1280x720", size = Vector2.new(1280, 720), touch = false },
	{ name = "PC Studio 1736x752", size = Vector2.new(1736, 752), touch = false },
	{ name = "PC bajo 1096x452", size = Vector2.new(1096, 452), touch = false },
	{ name = "tableta 1024x768", size = Vector2.new(1024, 768), touch = true },
	{ name = "móvil A06 800x360", size = Vector2.new(800, 360), touch = true },
	{ name = "móvil 667x375", size = Vector2.new(667, 375), touch = true },
	{ name = "móvil pequeño 568x320", size = Vector2.new(568, 320), touch = true },
	{ name = "móvil vertical 375x667", size = Vector2.new(375, 667), touch = true },
	{ name = "móvil vertical 360x800", size = Vector2.new(360, 800), touch = true },
	-- Medidos por Codex en Play el 25-12: la tarjeta con «Ir a vender» llegaba al salto o al joystick. En estas solo
	-- falla lo que pise la tarjeta con los mandos o las herramientas; lo demás se apunta como «visto».
	{ name = "táctil 480x244", size = Vector2.new(480, 244), touch = true, tarjeta = true },
	{ name = "táctil 480x270", size = Vector2.new(480, 270), touch = true, tarjeta = true },
	{ name = "táctil 563x260", size = Vector2.new(563, 260), touch = true, tarjeta = true },
	{ name = "táctil 564x260", size = Vector2.new(564, 260), touch = true, tarjeta = true },
	{ name = "táctil vertical 320x480", size = Vector2.new(320, 480), touch = true, tarjeta = true },
	{ name = "táctil vertical 320x480, joystick de tumbado", size = Vector2.new(320, 480), touch = true, tarjeta = true, tumbado = true },
}

local Abilities, Combat, Bujia, Toasts
local function rebuildAbility()
	local old = playerGui:FindFirstChild("AbilityHud")
	if old then
		old.Parent = nil
	end
	local folder = replicated:WaitForChild("CombatRemotes")
	Abilities.start({ Ability = folder:WaitForChild("Ability") })
end
local combatGui
local function combatButtons(on)
	combatGui = combatGui or playerGui:FindFirstChild("CombatHud")
	if not combatGui then
		return
	end
	for _, c in combatGui.__children do
		if c.__props.ClassName == "TextButton" and (c.Text == "" or c.Text == "ATQ" or c.Text == "ESQ" or c.Text == "DEF") and c.Size.X.Offset >= 60 and c.Size.X.Offset <= 96 then
			c.Visible = on and input.TouchEnabled
		end
	end
	load("client/Controllers/HudLayout").refresh() -- como hace CombatController al mostrarlos
end

local function bujiaSays()
	local ok, err = pcall(Bujia.say, { { "¡Hola! Soy Bujía. Mantén pulsado sobre la roca para picar", "feliz", "drill" } })
	if not ok then
		note("Bujía: " .. tostring(err))
	end
end
local function bujiaQuiet()
	pcall(Bujia.clear)
	advance(1)
end
local function boost()
	local boosts = {}
	for kind in LuckyBlock.BOOSTS do
		boosts[kind] = 600
		break
	end
	fire("State", gameState({ boosts = boosts }))
end
local function rocks()
	fire("Drops", { results = { { id = "coal", name = "Carbón", tier = 1, value = 14 }, { id = "coal", name = "Carbón", tier = 1, value = 14 }, { id = "copper", name = "Cobre", tier = 2, value = 30 } } })
end
local function fullBag()
	fire("State", gameState({ bag = 25 }))
	Toasts.show("¡Mochila llena! Pulsa VENDER para vaciarla")
end
local function reset()
	fire("State", gameState())
	combatButtons(false)
	advance(6)
end
local STATES = {
	{ name = "normal", on = function() end, off = function() end },
	{ name = "guía: ir a vender", on = function() fire("State", gameState({ bag = 25 })) end, off = reset },
	{ name = "picando", on = function() player:SetAttribute("Taladrando", true) end, off = function() player:SetAttribute("Taladrando", nil) end },
	{ name = "mochila llena + aviso", on = fullBag, off = reset },
	{ name = "premio de tiempo activo", on = boost, off = reset },
	{ name = "premio de tiempo + aviso", on = function() boost() fullBag() end, off = reset },
	{ name = "Renacer listo", on = function()
		fire("State", gameState({ rebirth = true }))
		advance(0.5)
		local window = playerGui:FindFirstChild("Renacer")
		for _, c in window and window.__children or {} do
			c.Visible = false -- se abre sola una vez; aquí se mira el HUD con el botón RENACER
		end
	end, off = reset },
	{ name = "Renacer + premio + aviso", on = function()
		local boosts = {}
		for kind in LuckyBlock.BOOSTS do
			boosts[kind] = 600
		end
		fire("State", gameState({ rebirth = true, boosts = boosts, bag = 25 }))
		advance(0.5)
		local window = playerGui:FindFirstChild("Renacer")
		for _, c in window and window.__children or {} do
			c.Visible = false
		end
		Toasts.show("¡Mochila llena! Pulsa VENDER para vaciarla")
	end, off = reset },
	{ name = "cerca de un enemigo", on = function() combatButtons(true) end, off = reset },
	{ name = "enemigo + aviso", on = function() combatButtons(true) Toasts.show("¡Cuidado! Un Brainbot") end, off = reset },
	{ name = "menú abierto", touchOnly = true, on = function() player:SetAttribute("MenuAbierto", true) end, off = function() player:SetAttribute("MenuAbierto", nil) end },
	{ name = "Bujía hablando", on = bujiaSays, off = bujiaQuiet },
	{ name = "recompensas de la roca", on = rocks, off = function() advance(6) end },
	{ name = "Bujía + recompensas (tutorial)", on = function() bujiaSays() advance(0.5) rocks() end, off = function() bujiaQuiet() advance(6) end },
	{ name = "Bujía + enemigo", on = function() bujiaSays() combatButtons(true) end, off = function() bujiaQuiet() reset() end },
}

------------------------------------------------------------------ PRUEBA
print("HUD entero · arranque")
local tool = make("Tool")
tool.Name = "Taladrito"
local handle = make("Part")
handle.Name = "Handle"
handle.Parent = tool
local backpack = make("Folder")
backpack.Name = "Backpack"
backpack.Parent = player
tool:SetAttribute("DrillId", 1)
tool.Parent = character -- en la mano, como al picar
player:SetAttribute("CombatField", 1) -- en una zona con enemigos se ve el botón de habilidad
-- Los módulos que escriben `game.ReplicatedStorage` (la guía y la barra de combate) también arrancan: sin esto, la tarjeta no se medía.
game.ReplicatedStorage = replicated
STUBS["shared/Talla"] = STUBS["shared/Talla"] or function() return { shape = function(parent) local p = make("Part"); p.Parent = parent; return p end } end
boot(false, Vector2.new(1280, 720))
local names = {}
for name in started do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	check(name .. " arranca", started[name])
end
Abilities = load("client/Combat/Abilities")
Bujia = load("client/Controllers/BujiaDialogue")
Toasts = load("client/Controllers/Toasts")
fire("QuestState", questState)
fire("State", gameState())
advance(2)

-- El peor caso del carril: con el botón MECAS y su aviso.
player:SetAttribute("MecaNivel", 1)
player:SetAttribute("MecaProgreso", 1)
local total = {}
for _, screen in SCREENS do
	print("HUD entero · " .. screen.name .. (if screen.touch then " (táctil)" else " (ratón)"))
	setInput(screen.touch)
	setScreen(screen.size)
	STICK_TUMBADO = screen.tumbado
	placeTouch(screen.touch)
	rebuildAbility()
	load("client/Controllers/HudLayout").refresh()
	fire("State", gameState())
	advance(1)
	for _, st in STATES do
		if not st.touchOnly or screen.touch then
			st.on()
			advance(1)
			if HUD_DUMP and string.find(screen.name, HUD_DUMP_SCREEN, 1, true) and st.name == HUD_DUMP then
				for _, g in playerGui.__children do
					if HUD_DUMP_ALL or g.Name == "DrillverseHudDerecha" or g.Name == "BujiaSubtitulos" or g.Name == "DrillverseRecompensas" or g.Name == "PremiosTiempo" then
						print("ScreenGui " .. g.Name .. " enabled=" .. tostring(g.Enabled))
						dump(g, 0, 4)
					end
				end
			end
			local clash = measure(screen.name .. " · " .. st.name, screen.tarjeta)
			for _, c in clash do
				total[c] = (total[c] or 0) + 1
			end
			st.off()
			advance(1)
		end
	end
end

check("ningún módulo da error por dentro", #ERRORS == 0)
if #ERRORS > 0 then
	print("\nAvisos del doble (fallos dentro de los módulos durante la prueba):")
	for _, e in ERRORS do
		print("  · " .. string.sub(e, 1, 500))
	end
end
print(string.format("\n%d bien, %d mal", passed, failed))
