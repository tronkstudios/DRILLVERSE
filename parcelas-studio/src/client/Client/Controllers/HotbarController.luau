-- Barra de herramientas de abajo con el estilo nuevo: sustituye a la de Roblox, que solo
-- enseña el nombre del objeto ("Taladrito"). Cada hueco lleva el objeto en 3D girando
-- despacio, su número de tecla y el color de lo equipado. Funciona con cualquier Tool
-- que tenga el jugador (taladros, mechas, armas...), sin tener que subir imágenes.
--   Teclas 1 a 9 o clic/toque: equipar o guardar.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local UiKit = require(script.Parent.UiKit)
local Filigrana = require(script.Parent.Filigrana)
local HudLayout = require(script.Parent.HudLayout)
local SoundController = require(script.Parent.SoundController)

local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 208, 80)
local KEYS = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five,
	Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine,
}
local SLOT = 64 -- tamaño máximo de cada hueco
local GAP = 10
local SPIN_SPEED = 0.6 -- rad/s del objeto equipado

local HotbarController = {}

local Controls = require(script.Parent.Controles)
local player = Players.LocalPlayer
local bar: ScrollingFrame
local slots = {}
local order: { Tool } = {} -- orden fijo: el primero que llega se queda a la izquierda

-- Los tres ScreenGui comparten el área útil, ya descontados los márgenes de Roblox.
-- El joystick y el salto quedan a ambos lados de la barra. Si no caben todas
-- las herramientas, la fila se desplaza sin reducir los botones a miniaturas.
function HotbarController.metrics(width, height)
	local portrait = height > width
	local compact = width < 760 or height < 510 or portrait
	local side = math.min(math.floor(width * 0.30), if compact then 128 else 176)
	local size = math.clamp(math.floor(height * 0.109), 46, if compact then 54 else SLOT)
	local bottom = if compact then 4 else 10
	local barHeight = size + (if compact then 14 else 38)
	local prizes = bottom + barHeight + 6
	if portrait then
		prizes = math.max(prizes, math.min(166, math.floor(height * 0.26)))
	end
	return {
		compact = compact, size = size, bottom = bottom, height = barHeight,
		available = math.max(size + 14, width - 2 * side),
		prizes = prizes, prizeWidth = math.max(1, if portrait then width - 28 else width - 2 * side),
	}
end

-- En vertical Roblox reserva toda la parte inferior al joystick dinámico.
-- Deja los huecos en una columna desplazable bajo Menú y fuera de esa franja.
local function portraitBar(view)
	local size = 46
	local stride = size + GAP
	local total = #order * stride + 4
	local top = 8 + math.ceil(68 * HudLayout.scale())
	local limit = math.min(HudLayout.joystickTop() - 10, view.Y * 0.53)
	local height = math.min(total, math.max(size + 14, math.floor(limit - top)))
	local left = math.clamp(view.X - 14 - 240 * HudLayout.scale() - 66, 0, 14)
	bar.AnchorPoint = Vector2.zero
	bar.Position = UDim2.fromOffset(left, top)
	bar.Size = UDim2.fromOffset(size + 14, height)
	bar.ScrollingDirection = Enum.ScrollingDirection.Y
	bar.CanvasSize = UDim2.fromOffset(0, total)
	bar.ScrollingEnabled = total > height
	bar.ScrollBarThickness = if total > height then 3 else 0
	local scroll = math.clamp(bar.CanvasPosition.Y, 0, math.max(0, total - height))
	for i, tool in order do
		local slot = slots[i]
		local y = 7 + (i - 1) * stride
		slot.frame.Size = UDim2.fromOffset(size, size)
		slot.frame.Position = UDim2.fromOffset(7, y)
		slot.key.Visible = false
		slot.name.Visible = false
		if tool.Parent == player.Character then
			if y < scroll then
				scroll = y - 7
			elseif y + size + 7 > scroll + height then
				scroll = y + size + 7 - height
			end
		end
	end
	bar.CanvasPosition = Vector2.new(0, math.max(0, scroll))
end

local function arrange()
	local gui = bar.Parent
	if not gui then return end
	local view = (gui :: ScreenGui).AbsoluteSize
	local vertical = view.Y > view.X and HudLayout.profile().touch
	local screen = gui :: ScreenGui
	screen.Enabled = not HudLayout.windowOpen() and not (vertical and HudLayout.menuOpen())
	if vertical then
		portraitBar(view)
		return
	end
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.ScrollingDirection = Enum.ScrollingDirection.X
	local m = HotbarController.metrics(view.X, view.Y)
	local stride = m.size + GAP
	local total = #order * stride + 4
	local width = math.min(total, m.available)
	local xShift=0
	if HudLayout.combatLeft and HudLayout.profile().touch and view.Y<500 then
		local stop=HudLayout.combatLeft-8
		width=math.min(width,math.max(m.size+14,stop-151))
		xShift=math.floor(math.min(0,stop-width*.5-view.X*.5))
	end
	bar.Size = UDim2.fromOffset(width, m.height)
	bar.Position = UDim2.new(0.5, xShift, 1, -m.bottom)
	bar.CanvasSize = UDim2.fromOffset(total, 0)
	bar.ScrollingEnabled = total > width
	bar.ScrollBarThickness = if total > width then 3 else 0
	local scroll = math.clamp(bar.CanvasPosition.X, 0, math.max(0, total - width))
	for i, tool in order do
		local slot = slots[i]
		local x = 7 + (i - 1) * stride
		slot.frame.Size = UDim2.fromOffset(m.size, m.size)
		slot.frame.Position = UDim2.fromOffset(x, m.height - m.size - 7)
		slot.key.Visible = not m.compact and not Controls.pad()
		slot.name.Visible = not m.compact and tool.Parent == player.Character
		if tool.Parent == player.Character then
			if x < scroll then
				scroll = x - 7
			elseif x + m.size + 7 > scroll + width then
				scroll = x + m.size + 7 - width
			end
		end
	end
	bar.CanvasPosition = Vector2.new(math.max(0, scroll), 0)
end

-- Copia solo las piezas del objeto (sin scripts) para enseñarla en un ViewportFrame.
local function preview(tool: Tool): Model
	local model = Instance.new("Model")
	for _, d in tool:GetDescendants() do
		if d:IsA("BasePart") then
			local part = d:Clone()
			for _, child in part:GetChildren() do
				if not (child:IsA("SpecialMesh") or child:IsA("Decal") or child:IsA("Texture") or child:IsA("SurfaceAppearance")) then
					child:Destroy()
				end
			end
			part.CFrame = d.CFrame
			part.Parent = model
		end
	end
	return model
end

local function humanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function toggle(index: number)
	local tool = order[index]
	local h = humanoid()
	if not (tool and h) then
		return
	end
	SoundController.play("click")
	if tool.Parent == player.Character then
		h:UnequipTools()
	else
		h:EquipTool(tool)
	end
end

local function newSlot(index: number)
	local frame = UiKit.new("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(SLOT, SLOT), BackgroundColor3 = COLORS.row,
		BorderSizePixel = 0, LayoutOrder = index,
	}, bar)
	UiKit.new("UICorner", { CornerRadius = UDim.new(0, 16) }, frame)
	local stroke = UiKit.new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	UiKit.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(190, 190, 205)) }, frame)
	Filigrana.panel(frame, 2, 0.24) -- el marco de las teclas del menú; el borde queda para lo equipado
	local glow = UiKit.glow(frame, GOLD, { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), Visible = false })
	local holder = UiKit.new("Frame", { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, ZIndex = 2 }, frame)
	local key = UiKit.label(frame, { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(5, 3), Text = tostring(index), ZIndex = 3 })
	local name = UiKit.label(frame, {
		Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, -24), Visible = false, ZIndex = 3,
	})
	local scale = UiKit.new("UIScale", nil, frame)
	local slot = { frame = frame, stroke = stroke, glow = glow, holder = holder, key = key, name = name, scale = scale, tool = nil :: Tool?, spin = nil :: ((number) -> ())? }
	frame.Activated:Connect(function()
		toggle(index)
	end)
	frame.MouseEnter:Connect(function()
		slot.name.Visible = slot.key.Visible
	end)
	frame.MouseLeave:Connect(function()
		slot.name.Visible = slot.key.Visible and slot.tool ~= nil and slot.tool.Parent == player.Character
	end)
	slots[index] = slot
	return slot
end

local function render()
	-- Quita los que ya no tiene y añade los nuevos al final.
	local kept = {}
	for _, tool in order do
		if tool.Parent == player.Backpack or tool.Parent == player.Character then
			table.insert(kept, tool)
		end
	end
	order = kept
	local function add(container: Instance?)
		if not container then
			return
		end
		for _, child in container:GetChildren() do
			if child:IsA("Tool") and not table.find(order, child) and #order < #KEYS then
				table.insert(order, child)
			end
		end
	end
	add(player:FindFirstChildOfClass("Backpack"))
	add(player.Character)

	for i, tool in order do
		local slot = slots[i] or newSlot(i)
		slot.frame.Visible = true
		if slot.tool ~= tool then
			slot.tool = tool
			slot.holder:ClearAllChildren()
			local _, spin = UiKit.viewport(slot.holder, preview(tool), { Size = UDim2.fromScale(1, 1) }, math.rad(-120))
			slot.spin = spin
		end
		local equipped = tool.Parent == player.Character
		slot.name.Text = tool.Name
		slot.name.Visible = equipped
		slot.frame.BackgroundColor3 = if equipped then COLORS.blue else COLORS.row
		slot.stroke.Color = if equipped then GOLD else COLORS.ink
		slot.stroke.Thickness = if equipped then 5 else 3 -- 3 px a la vista: el marco tapa los otros dos
		slot.stroke.Transparency = if equipped then 0 else 1
		slot.glow.Visible = equipped
		TweenService:Create(slot.scale, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = if equipped then 1.035 else 1 }):Play()
	end
	for i = #order + 1, #slots do
		slots[i].frame.Visible = false
		slots[i].tool = nil
		slots[i].holder:ClearAllChildren()
	end
	bar.Visible = #order > 0
	arrange()
end

local function watch(container: Instance)
	container.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			task.defer(render)
		end
	end)
	container.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			task.defer(render)
		end
	end)
end

function HotbarController.start()
	-- Esconde la barra de Roblox (a veces falla si se llama muy pronto: se reintenta).
	task.spawn(function()
		for _ = 1, 20 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
				-- La lista de jugadores tapaba la tarjeta del objetivo, arriba a la derecha (josemi, 20-12).
				pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
				break
			end
			task.wait(0.5)
		end
	end)

	local gui = UiKit.new("ScreenGui", { Name = "DrillverseHotbar", ResetOnSpawn = false, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	bar = UiKit.new("ScrollingFrame", {
		Name = "Herramientas", AnchorPoint = Vector2.new(0.5, 1),
		ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.fromOffset(0, 0),
		BorderSizePixel = 0, BackgroundTransparency = 1, Visible = false,
	}, gui)
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
	HudLayout.Changed:Connect(arrange)
	player:GetAttributeChangedSignal("MenuAbierto"):Connect(arrange)
	arrange()

	ContextActionService:BindAction("DrillverseHotbar", function(_, inputState, input)
		if inputState ~= Enum.UserInputState.Begin or not Controls.foot() then
			return Enum.ContextActionResult.Pass
		end
		local index = table.find(KEYS, input.KeyCode)
		if index and order[index] then
			toggle(index)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, table.unpack(KEYS))

	local function cycle(dir)
		if not Controls.foot() or #order == 0 then return end
		for i, tool in order do
			if tool.Parent == player.Character then
				toggle((i - 1 + dir) % #order + 1)
				return
			end
		end
		toggle(if dir==1 then 1 else #order)
	end
	Controls.bind("HerramientaAnterior",Enum.KeyCode.ButtonL1,function() cycle(-1) end)
	Controls.bind("HerramientaSiguiente",Enum.KeyCode.ButtonR1,function() cycle(1) end)
	local function onCharacter(character: Model)
		watch(character)
		task.defer(render)
	end
	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			watch(child)
			task.defer(render)
		end
	end)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		watch(backpack)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end

	-- El objeto equipado gira despacio; los demás se quedan quietos.
	local angle = 0
	RunService.RenderStepped:Connect(function(dt)
		if not gui.Enabled or not bar.Visible then return end
		angle += dt * SPIN_SPEED
		for _, slot in slots do
			if slot.spin and slot.tool and slot.tool.Parent == player.Character then
				slot.spin(angle)
			end
		end
	end)
	render()
end

return HotbarController
