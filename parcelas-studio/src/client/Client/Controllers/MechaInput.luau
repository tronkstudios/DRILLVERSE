-- Reparto de los mandos de mecha. Deja libre el salto del cliente táctil.
local Input = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local Controls = require(script.Parent.Controles)
local Keys = Enum.KeyCode
local Drive = {}

function Drive.new(gui, buttons, read)
	local self = { rise=false, dive=false, boost=false }
	local touch = {}
	for i,entry in {{"rise","SUBIR"},{"dive","BAJAR"},{"boost","TURBO"}} do
		local key, name = entry[1], entry[2]
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.Selectable = key, name, false
		b.BackgroundColor3 = Color3.fromRGB(21,46,74)
		b.TextColor3 = Color3.fromRGB(231,252,255)
		b.TextSize, b.Font = 13, Enum.Font.GothamBold
		b.AnchorPoint = Vector2.new(1,1)
		b.AutoButtonColor, b.Visible = false, false
		b.Parent = gui
		Instance.new("UICorner",b).CornerRadius = UDim.new(0,13)
		local border = Instance.new("UIStroke")
		border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		border.Thickness = 2
		border.Color = if i==3 then Color3.fromRGB(255,182,75) else Color3.fromRGB(77,222,255)
		border.Parent = b
		touch[i] = b
		Controls.hold(b,function()
			self[key] = true
			b.BackgroundColor3 = Color3.fromRGB(17,121,165)
		end,function()
			self[key] = false
			b.BackgroundColor3 = Color3.fromRGB(21,46,74)
		end)
	end
	local function keyLabel(pad, pc, mobile)
		if Controls.pad() then return Controls.label(pad) end
		return if Input.PreferredInput==Enum.PreferredInput.Touch then mobile else pc
	end
	local function position()
		local mounted, flying, clash = read()
		local size = gui.AbsoluteSize
		local w,h = size.X,size.Y
		local mobile = Input.PreferredInput==Enum.PreferredInput.Touch
		local compact = w < 850 or h < 520
		local portrait = w < h
		local inset = Gui:GetGuiInset().Y
		local pitch = if compact then 56 else 79
		local gap = if compact then 8 else 12
		local margin = if compact then 10 else 22
		local bottom = if mobile then (if compact then 108 else 138) else (if compact then 65 else 28)
		local keys = {
			keyLabel(Keys.ButtonL2,"R","PODER"),
			keyLabel(Keys.ButtonL1,"G",""),
			keyLabel(if mounted then Keys.ButtonX else Keys.ButtonL3,"H",""),
			keyLabel(Keys.ButtonR1,"B","")
		}
		local slot = 0
		for i,b in buttons.actions do
			b.Selectable = false
			b.Key.Text = keys[i]
			b.Key.Visible = keys[i] ~= ""
			local icon = b:FindFirstChild("Icon")
			if icon then icon.Size = UDim2.fromScale(0.94, if b.Key.Visible then 0.65 else 0.92) icon.Position = UDim2.fromScale(0.03,0.03) end
			if b.Visible then
				local col = if portrait then slot%2 else slot
				local row = if portrait then slot//2 else 0
				local width = if compact and i~=1 then 63 else pitch
				b.Size = UDim2.fromOffset(width,pitch)
				local x = margin+col*(pitch+gap+(compact and 7 or 0))
				b.Position = UDim2.new(1,-x,1,-bottom-row*(pitch+gap))
				slot += 1
			end
		end
		local pad = buttons.pad
		pad.Selectable = false
		pad.Size = UDim2.fromOffset(math.min(w-26, if compact then 232 else 306), if compact then 50 else 64)
		pad.Position = if mobile and mounted then UDim2.new(0.5,0,0,inset+(if compact then 105 else 176)) else UDim2.new(0.5,0,1,-(if mobile then bottom+10 else 102))
		pad.Key.Text = keyLabel(Keys.ButtonY, "F", "")
		pad.Key.Visible = not mobile
		buttons.clash.Selectable = false
		buttons.clash:FindFirstChildWhichIsA("TextLabel").Text = keyLabel(Keys.ButtonA,"ESPACIO","Rápido")
		buttons.clash.Size=UDim2.fromOffset(if compact then 90 else 126,if compact then 90 else 126)
		for i,b in touch do
			b.Visible = mobile and flying and mounted and not clash
			b.Size=UDim2.fromOffset(if compact then 64 else 79,if compact then 48 else 60)
			local bottomRow = bottom + (if portrait and slot>2 then 2 else 1)*(pitch+gap)
			b.Position = UDim2.new(1,-margin-(i-1)*(if compact then 72 else 91),1,-bottomRow)
		end
	end
	self.layout=position
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(position)
	Input:GetPropertyChangedSignal("PreferredInput"):Connect(position)
	Input.GamepadConnected:Connect(position)
	position()
	return self
end
return Drive
