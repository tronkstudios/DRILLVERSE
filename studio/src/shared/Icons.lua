-- Iconos del juego. Misma forma de uso que siempre: Icons.new(parent, nombre, props).
-- Se pintan, por orden de preferencia:
--   1. Desde los atlas del pack de iconos (drillverse iconos/Pack/Atlas1.png y Atlas2.png,
--      16 iconos de 256 px cada uno). Pega sus números en Icons.ATLAS cuando estén subidos con
--      la cuenta dueña del juego.
--   2. Desde una imagen suelta en Icons.IMAGES (los iconos de caramelo de antes).
--   3. Si ninguna imagen carga de verdad en este juego, con cuadraditos (Shared/IconSprites,
--      generado a partir del mismo pack): nunca sale un hueco vacío.
-- Nombres del pack: coin, coins, bag, power, snow, drill, robot, mine, star, shop, inventory,
-- squad, capsule, xp, chest, map, sell, lock, up, home, gem, sword, gift, trophy, trade, ticket,
-- clock, settings, music, cart, heart, ore. Además: nut, check.
local Sprites = require(script.Parent.IconSprites)

local Icons = {}

Icons.ATLAS = { 0, 0 } -- Atlas1, Atlas2
local SLOTS = {}
for i, key in {
	"coin", "bag", "power", "snow", "drill", "robot", "mine", "star",
	"shop", "inventory", "squad", "capsule", "xp", "chest", "map", "sell",
	"lock", "up", "home", "gem", "sword", "gift", "trophy", "trade",
	"ticket", "clock", "settings", "music", "cart", "heart", "ore", "coins",
} do
	SLOTS[key] = i - 1
end

-- Imágenes sueltas de los iconos que el pack no trae (tuercas y visto bueno).
Icons.IMAGES = { nut = 116259696023449, check = 114768756376610 }

-- Las imágenes solo se usan si cargan de verdad en este juego (Roblox puede negarlas si el
-- dueño del juego no tiene permiso sobre ellas). Mientras tanto se pinta el mismo icono en
-- cuadraditos (IconSprites, generado a partir de las mismas imágenes), así nunca sale vacío.
local loaded: { [string]: boolean } = {}
if game:GetService("RunService"):IsClient() then
	task.spawn(function()
		local list, byId = {}, {}
		for i, id in Icons.ATLAS do
			if id ~= 0 then
				local uri = "rbxassetid://" .. id
				table.insert(list, uri)
				byId[uri] = "#atlas" .. i
			end
		end
		for name, id in Icons.IMAGES do
			if id ~= 0 then
				local uri = "rbxassetid://" .. id
				table.insert(list, uri)
				byId[uri] = name
			end
		end
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(list, function(uri, status)
				if status == Enum.AssetFetchStatus.Success and byId[uri] then
					loaded[byId[uri]] = true
				end
			end)
		end)
	end)
end

-- Nombres antiguos o de otros módulos que usan un dibujo del pack.
local ALIAS = { rebirth = "star", tuercas = "nut", quest = "star", inventario = "inventory" }

function Icons.has(name: string): boolean
	name = ALIAS[name] or name
	return Sprites[name] ~= nil or SLOTS[name] ~= nil
end

local function reduced()
	local player = game:GetService("Players").LocalPlayer
	return (player and player:GetAttribute("ReducedMotion")) or game:GetService("GuiService").ReducedMotionEnabled
end

-- Reacción corta del icono al pulsar su botón (moneda que gira, robot que bota…). Una vez por
-- pulsación y nunca en bucle; con «menos movimiento» no hace nada.
local TweenService = game:GetService("TweenService")
function Icons.pulse(holder: GuiObject?)
	if not holder or reduced() or holder:GetAttribute("Playing") then
		return
	end
	holder:SetAttribute("Playing", true)
	local kind = holder:GetAttribute("Kind")
	local scale = holder:FindFirstChild("Pulso") or Instance.new("UIScale")
	scale.Name = "Pulso"
	scale.Parent = holder
	local goal = { Scale = 1.15 }
	local rotation = if kind == "settings" or kind == "snow" then 35 elseif kind == "drill" or kind == "mine" then 16 else -9
	local first = TweenService:Create(scale, TweenInfo.new(0.1, Enum.EasingStyle.Quad), goal)
	TweenService:Create(holder, TweenInfo.new(0.1, Enum.EasingStyle.Quad), { Rotation = rotation }):Play()
	first.Completed:Once(function()
		TweenService:Create(scale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		local back = TweenService:Create(holder, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 0 })
		back.Completed:Once(function()
			holder:SetAttribute("Playing", false)
		end)
		back:Play()
	end)
	first:Play()
end

function Icons.new(parent: Instance?, name: string, props: { [string]: any }?): GuiObject
	name = ALIAS[name] or name
	local slot = SLOTS[name]
	local atlasIndex = slot and 1 + math.floor(slot / 16)
	local atlasId = atlasIndex and Icons.ATLAS[atlasIndex]
	local image = Icons.IMAGES[name]
	local holder: GuiObject
	if atlasId and atlasId ~= 0 and loaded["#atlas" .. atlasIndex] then
		local label = Instance.new("ImageLabel")
		label.Image = "rbxassetid://" .. atlasId
		label.ImageRectSize = Vector2.new(256, 256)
		label.ImageRectOffset = Vector2.new(slot % 4 * 256, math.floor(slot / 4) % 4 * 256)
		label.ScaleType = Enum.ScaleType.Fit
		holder = label
	elseif image and image ~= 0 and loaded[name] then
		local label = Instance.new("ImageLabel")
		label.Image = "rbxassetid://" .. image
		label.ScaleType = Enum.ScaleType.Fit
		holder = label
	else
		holder = Instance.new("Frame")
	end
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder:SetAttribute("Kind", name)
	for key, value in props or {} do
		(holder :: any)[key] = value
	end
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = holder

	local sprite = Sprites[name] or Sprites.star
	if holder:IsA("Frame") then
		-- Une los píxeles iguales seguidos en tramos, y un tramo con el de la fila de arriba si
		-- coincide (mismo color y anchura): menos Frames que mover por pantalla.
		local rows = sprite.rows
		local n = #rows
		local above, tall = {}, {}
		for y, row in rows do
			local here = {}
			local x = 1
			while x <= n do
				local ch = string.sub(row, x, x)
				local color = sprite.palette[ch]
				if color then
					local run = 1
					while x + run <= n and string.sub(row, x + run, x + run) == ch do
						run += 1
					end
					local key = x .. ":" .. run .. ch
					local pixel = above[key]
					if pixel then
						tall[pixel] += 1
						pixel.Size = UDim2.new(run / n, 1, tall[pixel] / n, 1)
					else
						pixel = Instance.new("Frame")
						pixel.BorderSizePixel = 0
						pixel.BackgroundColor3 = color
						pixel.Position = UDim2.fromScale((x - 1) / n, (y - 1) / n)
						pixel.Size = UDim2.new(run / n, 1, 1 / n, 1)
						tall[pixel] = 1
						pixel.ZIndex = holder.ZIndex
						pixel.Parent = holder
					end
					here[key] = pixel
					x += run
				else
					x += 1
				end
			end
			above = here
		end
	end
	holder.Parent = parent
	if parent and parent:IsA("GuiButton") then
		local connection = parent.Activated:Connect(function()
			Icons.pulse(holder)
		end)
		holder.Destroying:Once(function()
			connection:Disconnect()
		end)
	end
	return holder
end

return Icons
