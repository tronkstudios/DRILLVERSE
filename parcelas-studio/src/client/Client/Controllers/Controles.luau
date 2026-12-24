-- El HUD, la herramienta y el mecha comparten botones. Solo un contexto los usa cada vez.
local Players = game:GetService("Players")
local Gui = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local player = Players.LocalPlayer
local Controls = {}
local cancels = {}
local context = Instance.new("InputContext")
context.Name = "DrillverseControles"
context.Priority = 2100
context.Sink = false
context.Enabled = true
context.Parent = game:GetService("ReplicatedStorage")

function Controls.bind(name, key, callback)
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = action
	action.Pressed:Connect(function()
		if not Input:GetFocusedTextBox() and not Gui.MenuIsOpen then callback() end
	end)
	action.Parent = context
	return action
end

function Controls.pad()
	return Input.PreferredInput == Enum.PreferredInput.Gamepad
end

function Controls.busy()
	return Gui.MenuIsOpen or Input:GetFocusedTextBox() ~= nil
		or player:GetAttribute("VentanaCentro") or player:GetAttribute("PanelDeJuego")
		or player:GetAttribute("MenuAbierto") or player:GetAttribute("DialogoNpc")
		or player:GetAttribute("Cinematic") or player:GetAttribute("OpenPanel")
		or Gui.SelectedObject ~= nil
end

function Controls.foot()
	return not Controls.busy() and not player:GetAttribute("ConMecha")
end

function Controls.visible(object)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	while object and object ~= gui do
		if object:IsA("GuiObject") then
			if not object.Visible or not object.Interactable then return false end
		elseif object:IsA("ScreenGui") and not object.Enabled then
			return false
		end
		object = object.Parent
	end
	return gui ~= nil and object == gui
end

-- Las teclas se consultan al dispositivo real. No se presupone que todo mando sea Xbox.
local xbox = {ButtonL1="LB",ButtonR1="RB",ButtonL2="LT",ButtonR2="RT",ButtonL3="LS",ButtonR3="RS"}
local symbols = { ButtonCross = "×", ButtonCircle = "○", ButtonSquare = "□", ButtonTriangle = "△" }
function Controls.label(key)
	local name = Input:GetStringForKeyCode(key)
	if name == "" then name = key.Name end
	if xbox[key.Name] and Input:GetStringForKeyCode(Enum.KeyCode.ButtonX) ~= "ButtonSquare" then
		return xbox[key.Name]
	end
	return symbols[name] or (name:gsub("^Button", ""))
end

function Controls.cancel()
	for _, release in cancels do release() end
end

function Controls.onCancel(release)
	table.insert(cancels,release)
end

function Controls.same(owner, input)
	if not owner then return false end
	if owner.UserInputType == Enum.UserInputType.Touch then return owner == input end
	return owner.UserInputType == input.UserInputType and owner.KeyCode == input.KeyCode
end

-- Un segundo dedo puede mover el joystick, no puede soltar el botón del primero.
function Controls.hold(button, down, up)
	local owner
	local function release()
		if owner then
			owner = nil
			up()
		end
	end
	button.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if not owner and (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1) and not Controls.busy() then
			owner = input
			down()
		end
	end)
	Input.InputEnded:Connect(function(input)
		if Controls.same(owner, input) then release() end
	end)
	button:GetPropertyChangedSignal("Visible"):Connect(function()
		if not button.Visible then release() end
	end)
	Controls.onCancel(release)
end

Input.WindowFocusReleased:Connect(Controls.cancel)
Input.GamepadDisconnected:Connect(Controls.cancel)
Input.TextBoxFocused:Connect(Controls.cancel)
Gui.MenuOpened:Connect(Controls.cancel)
player.CharacterRemoving:Connect(Controls.cancel)
for _, attr in {"VentanaCentro", "PanelDeJuego", "MenuAbierto", "DialogoNpc", "Cinematic", "ConMecha"} do
	player:GetAttributeChangedSignal(attr):Connect(function()
		if player:GetAttribute(attr) then Controls.cancel() end
	end)
end
local closeHandlers = setmetatable({}, {__mode="k"})
function Controls.window(panel, close)
	closeHandlers[panel] = close
	panel:AddTag("PanelGrande")
	panel.Destroying:Once(function() closeHandlers[panel] = nil end)
end

function Controls.modal(panel, close)
	panel:SetAttribute("SinFondo",true)
	panel:SetAttribute("AnimaSola",true)
	Controls.window(panel,close)
end

function Controls.close(panel)
	if not closeHandlers[panel] then return false end
	closeHandlers[panel]()
	return true
end
return Controls
