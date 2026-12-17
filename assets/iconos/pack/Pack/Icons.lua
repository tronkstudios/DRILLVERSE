-- Iconos propios en píxel art, dibujados con Frames (sin emojis ni imágenes).
-- Cada letra es un color de la paleta; "." es transparente.
local RGB = Color3.fromRGB
local PALETTE = {
	k = RGB(45, 32, 48), w = RGB(255, 255, 255), y = RGB(255, 208, 60), o = RGB(232, 145, 30),
	l = RGB(255, 238, 150), r = RGB(235, 65, 75), d = RGB(165, 35, 60), b = RGB(70, 155, 255),
	n = RGB(35, 90, 190), c = RGB(110, 225, 255), g = RGB(90, 210, 100), e = RGB(40, 140, 70),
	s = RGB(200, 207, 222), t = RGB(130, 138, 162), p = RGB(185, 100, 255), v = RGB(115, 55, 190),
	m = RGB(160, 100, 58),
}

local ICONS = {
	coin = {
		"..kkkk..", ".kyyyyk.", "kylyyyok", "klyooyok", "kyyooyok", "kyyyyook", ".kooook.", "..kkkk..",
	},
	bag = {
		"..kkkk..", ".kk..kk.", ".krrrrk.", "krrrrrrk", "kryyyyrk", "kdyooydk", "kddddddk", ".kkkkkk.",
	},
	drill = {
		"kkkkk...", "kyyyykk.", "kyooyksk", "kyyyyktk", "kkkkkkk.", ".ktk....", ".ktk....", ".kkk....",
	},
	robot = {
		"...kr...", ".kkkkkk.", "kbbbbbbk", "kkckkckk", "kbbbbbbk", ".kssssk.", "kbkbbkbk", ".kk..kk.",
	},
	lock = {
		"..kkkk..", ".kskksk.", ".ksk.ksk", "kkkkkkkk", "kyyyyyyk", "kyokkoyk", "kooooook", ".kkkkkk.",
	},
	up = {
		"...kk...", "..kggk..", ".kggggk.", "kggggggk", "kkkggkkk", "..kggk..", "..keek..", "..kkkk..",
	},
	home = {
		"...kk...", "..krrk..", ".krrrrk.", "krrrrrrk", "kkllllkk", ".klmmlk.", ".klmmlk.", ".kkkkkk.",
	},
	shop = {
		"kkkkkkkk", "krwrwrwk", "krwrwrwk", "kkkkkkkk", ".kcclmk.", ".kcclmk.", ".kllomk.", ".kkkkkk.",
	},
	mine = {
		".kkkkk..", "ksssssk.", "kkkkmsk.", "...kmksk", "..kmk.kk", ".kmk....", "kmk.....", "kk......",
	},
	gem = {
		"........", ".kkkkkk.", "kcwcbbbk", "kkkkkkkk", ".kcbbnk.", "..kbnk..", "...kk...", "........",
	},
	sword = { -- dos taladros cruzados (combate)
		"ks....sk", "stk..kts", ".ktkktk.", "..kttk..", "..kttk..", ".kykkyk.", "kyk..kyk", "kk....kk",
	},
	star = { -- misiones
		"...kk...", "..kyyk..", "kkkyykkk", "kyyyyyyk", ".kyyyyk.", "..kyyk..", ".kyykyk.", ".kk..kk.",
	},
	gift = { -- premio diario
		".kk..kk.", "k.rkkr.k", "kkkkkkkk", "krryyrrk", "kkkyykkk", ".kryyrk.", ".kryyrk.", ".kkkkkk.",
	},
	trophy = { -- clasificación
		"kkkkkkkk", "kyylyyyk", ".kylyyk.", ".kyyyyk.", "..kyyk..", "...kk...", "..kyyk..", ".kkkkkk.",
	},
	trade = { -- comercio
		".....k..", "kkkkkgk.", "kggggggk", "kkkkkgk.", ".kbkkkkk", "kbbbbbbk", ".kbkkkkk", "..k.....",
	},
	ticket = { -- códigos
		"........", "kkkkkkkk", "kppkpwpk", ".kpkpwk.", ".kpkpwk.", "kppkpwpk", "kkkkkkkk", "........",
	},
	clock = {
		"..kkkk..", ".kwwwwk.", "kwwkwwwk", "kwwkwwwk", "kwwkkkwk", "kwwwwwwk", ".kwwwwk.", "..kkkk..",
	},
}

local Icons = {}
-- DRILLVERSE | Sustituye los dos ceros por los IDs de imagen de los atlas.
local atlas = {0, 0}
local motion = true
local Tween = game:GetService("TweenService")
local slots = {}
for i, key in ipairs({
 "coin","bag","power","snow","drill","robot","mine","star",
 "shop","inventory","squad","capsule","xp","chest","map","sell",
 "lock","up","home","gem","sword","gift","trophy","trade",
 "ticket","clock","settings","music","cart","heart","ore","coins"
}) do
 slots[key] = i - 1
end

function Icons.pulse(holder)
 if not motion or not holder then return end
 local img = holder:FindFirstChild("Art")
 if not img or img:GetAttribute("Playing") then return end
 img:SetAttribute("Playing", true)
 local kind = img:GetAttribute("Kind")
 local goal = {Size = UDim2.fromScale(1.13,1.13), Rotation = -9}
 if kind == "coin" or kind == "coins" then
  goal = {Size = UDim2.fromScale(0.24,1.12), Rotation = 8}
 elseif kind == "robot" or kind == "squad" or kind == "bag" then
  goal = {Position = UDim2.fromScale(0.5,0.39), Rotation = 6}
 elseif kind == "settings" or kind == "snow" then
  goal = {Rotation = 35}
 elseif kind == "drill" or kind == "mine" then
  goal = {Rotation = 16, Position = UDim2.fromScale(0.55,0.53)}
 end
 local first = Tween:Create(img,TweenInfo.new(0.12,Enum.EasingStyle.Quad),goal)
 first.Completed:Once(function()
  if not img.Parent then return end
  local back = Tween:Create(img,TweenInfo.new(0.28,Enum.EasingStyle.Back,Enum.EasingDirection.Out),
   {Size=UDim2.fromScale(1,1), Rotation=0, Position=UDim2.fromScale(0.5,0.5)})
  back.Completed:Once(function()
   if img.Parent then img:SetAttribute("Playing",false) end
  end)
  back:Play()
 end)
 first:Play()
end

-- Dibuja un icono cuadrado que llena su marco. props: Size, Position, AnchorPoint, ZIndex...
function Icons.new(parent, name, props)
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	for key, value in props or {} do
		holder[key] = value
	end
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = holder
 local index = slots[name]
 local id = index and atlas[1 + math.floor(index/16)]
 if id and id > 0 then
  local img = Instance.new("ImageLabel")
  img.Name = "Art"
  img.BackgroundTransparency = 1
  img.AnchorPoint = Vector2.new(0.5,0.5)
  img.Position = UDim2.fromScale(0.5,0.5)
  img.Size = UDim2.fromScale(1,1)
  img.ZIndex = holder.ZIndex
  img.Image = "rbxassetid://" .. id
  img.ImageRectSize = Vector2.new(256,256)
  img.ImageRectOffset = Vector2.new(index%4*256, math.floor(index/4)%4*256)
  img:SetAttribute("Kind",name)
  img.Parent = holder
  holder.Parent = parent
  if motion and parent:IsA("GuiButton") then
   local conn = parent.Activated:Connect(function() Icons.pulse(holder) end)
   holder.Destroying:Once(function() conn:Disconnect() end)
  end
  return holder
 end
 if name == "squad" then name = "robot" end
 if not ICONS[name] then name = "star" end
	local rows = ICONS[name]
	local n = #rows
	for y, row in rows do
		local x = 1
		while x <= n do
			local ch = row:sub(x, x)
			local color = PALETTE[ch]
			if color then
				-- Une los píxeles iguales seguidos para usar menos Frames.
				local run = 1
				while x + run <= n and row:sub(x + run, x + run) == ch do
					run += 1
				end
				local pixel = Instance.new("Frame")
				pixel.BorderSizePixel = 0
				pixel.BackgroundColor3 = color
				pixel.Position = UDim2.fromScale((x - 1) / n, (y - 1) / n)
				pixel.Size = UDim2.new(run / n, 1, 1 / n, 1)
				pixel.ZIndex = holder.ZIndex
				pixel.Parent = holder
				x += run
			else
				x += 1
			end
		end
	end
	holder.Parent = parent
	return holder
end

return Icons
