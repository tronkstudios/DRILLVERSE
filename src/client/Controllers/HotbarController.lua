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
local SoundController = require(script.Parent.SoundController)

local COLORS = UiKit.COLORS
local WHITE = Color3.new(1, 1, 1)
local KEYS = {
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five,
	Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine,
}
local SLOT = 78 -- tamaño de cada hueco
local GAP = 10
local SPIN_SPEED = 0.6 -- rad/s del objeto equipado

local HotbarController = {}

local player = Players.LocalPlayer
local bar: Frame
local slots = {}
local order: { Tool } = {} -- orden fijo: el primero que llega se queda a la izquierda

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
			if part then
				part.CFrame = d.CFrame
				part.Parent = model
			end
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
	local glow = UiKit.glow(frame, WHITE, { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), Visible = false })
	local holder = UiKit.new("Frame", { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, ZIndex = 2 }, frame)
	local key = UiKit.label(frame, { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(5, 3), Text = tostring(index), ZIndex = 3 })
	local name = UiKit.label(frame, {
		Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 0, -24), Visible = false, ZIndex = 3,
	})
	local scale = UiKit.new("UIScale", nil, frame)
	local slot = { frame = frame, stroke = stroke, glow = glow, holder = holder, key = key, name = name, scale = scale, tool = nil :: Tool?, spin = nil :: ((number) -> ())? }
	frame.Activated:Connect(function()
		toggle(index)
	end)
	frame.MouseEnter:Connect(function()
		slot.name.Visible = true
	end)
	frame.MouseLeave:Connect(function()
		slot.name.Visible = slot.tool ~= nil and slot.tool.Parent == player.Character
	end)
	slots[index] = slot
	return slot
end

local function renderNow()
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
		slot.stroke.Color = if equipped then WHITE else COLORS.ink
		slot.stroke.Thickness = if equipped then 4 else 3
		slot.glow.Visible = equipped
		TweenService:Create(slot.scale, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = if equipped then 1.1 else 1 }):Play()
	end
	for i = #order + 1, #slots do
		slots[i].frame.Visible = false
		slots[i].tool = nil
		slots[i].holder:ClearAllChildren()
	end
	bar.Visible = #order > 0
end

-- Si algo falla al pintar un hueco, se avisa en la consola y la barra sigue funcionando.
local function render()
	local ok, err = pcall(renderNow)
	if not ok then
		warn("[Hotbar] " .. tostring(err))
	end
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
	-- Esconde la barra de Roblox y la mantiene escondida: la intro vuelve a encender toda la
	-- interfaz de Roblox al terminar (SetCoreGuiEnabled All), y eso la traería de vuelta.
	task.spawn(function()
		while true do
			pcall(function()
				if StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Backpack) then
					StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
				end
			end)
			task.wait(0.5)
		end
	end)

	local gui = UiKit.new("ScreenGui", { Name = "DrillverseHotbar", ResetOnSpawn = false, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	bar = UiKit.new("Frame", {
		Size = UDim2.fromOffset(#KEYS * (SLOT + GAP), SLOT), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18),
		BackgroundTransparency = 1, Visible = false,
	}, gui)
	UiKit.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, bar)
	UiKit.scaled(bar)
	gui.Parent = player:WaitForChild("PlayerGui")

	ContextActionService:BindAction("DrillverseHotbar", function(_, inputState, input)
		if inputState ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local index = table.find(KEYS, input.KeyCode)
		if index and order[index] then
			toggle(index)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, table.unpack(KEYS))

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
