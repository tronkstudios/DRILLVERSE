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

local pixelModule = script.Parent:FindFirstChild("HudPixels")
local previews = if pixelModule then require(pixelModule) else {}
local Icons = {}

Icons.ATLAS = { 0, 0, 0 } -- Atlas1, Atlas2, assets/icons/hud3/Atlas3.png
local SLOTS = {}
for i, key in {
	"coin", "bag", "power", "snow", "drill", "robot", "mine", "star",
	"shop", "inventory", "squad", "capsule", "xp", "chest", "map", "sell",
	"lock", "up", "home", "gem", "sword", "gift", "trophy", "trade",
	"ticket", "clock", "settings", "music", "cart", "heart", "ore", "coins",
	"close", "arrow", "route", "menu", "alert", "info", "level", "luck", "speed", "boost", "follow", "storage", "scrap", "vault", "megavein", "portal",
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

-- Mientras no se haya publicado Atlas3, conservar símbolos reconocibles del pack.
local fallback = {
 close = "lock", arrow = "up", route = "map", menu = "home", alert = "bag",
 info = "star", level = "xp", luck = "gem", speed = "clock", boost = "coins",
 follow = "robot", storage = "inventory", scrap = "nut", vault = "chest",
 megavein = "ore", portal = "map",
}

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

------------------------------------------------------------------ DIBUJO BARATO
-- Antes cada icono sin imagen eran entre 130 y 390 Frames (uno por tramo de píxeles), creados
-- uno a uno cada vez: un aviso, una tarjeta o la lluvia de monedas de una venta (14 monedas =
-- más de 5.000 instancias de golpe) daban un tirón. Ahora:
--   1. Si el juego permite EditableImage (Ajustes > Seguridad > «Allow Mesh / Image APIs»), cada
--      icono se pinta UNA vez en una imagen de 32x32 que comparten todos los que lo usan:
--      una sola instancia por icono en pantalla.
--   2. Si no, se construye una plantilla por icono (rectángulos fusionados en las dos
--      direcciones) y se clona: clonar es mucho más rápido que crear y configurar cada Frame.
local AssetService = game:GetService("AssetService")

local editable: { [string]: any } = {} -- [nombre] = Content compartido, o false si no se puede
local templates: { [string]: Frame } = {}

local function contentFor(name: string, sprite): any
	local cached = editable[name]
	if cached ~= nil then
		return cached
	end
	local ok, content = pcall(function()
		if previews[name] then
			local size = Vector2.new(40, 40)
			local preview = (AssetService :: any):CreateEditableImage({ Size = size })
			preview:WritePixelsBuffer(Vector2.zero, size, buffer.fromstring(previews[name]))
			return (Content :: any).fromObject(preview)
		end
		local rows = sprite.rows
		local n = #rows
		local image = (AssetService :: any):CreateEditableImage({ Size = Vector2.new(n, n) })
		local pixels = buffer.create(n * n * 4) -- RGBA, a cero = transparente
		for y, row in rows do
			for x = 1, n do
				local color = sprite.palette[string.sub(row, x, x)]
				if color then
					local at = ((y - 1) * n + (x - 1)) * 4
					buffer.writeu8(pixels, at, math.floor(color.R * 255 + 0.5))
					buffer.writeu8(pixels, at + 1, math.floor(color.G * 255 + 0.5))
					buffer.writeu8(pixels, at + 2, math.floor(color.B * 255 + 0.5))
					buffer.writeu8(pixels, at + 3, 255)
				end
			end
		end
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(n, n), pixels)
		return (Content :: any).fromObject(image)
	end)
	editable[name] = if ok and content then content else false
	return editable[name]
end

-- Plantilla de Frames: fusiona los píxeles iguales a lo ancho y después a lo alto.
local function templateFor(name: string, sprite): Frame
	local cached = templates[name]
	if cached then
		return cached
	end
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	local rows = sprite.rows
	local n = #rows
	local used = table.create(n * n, false)
	for y = 1, n do
		local x = 1
		while x <= n do
			local ch = string.sub(rows[y], x, x)
			local color = sprite.palette[ch]
			if not color or used[(y - 1) * n + x] then
				x += 1
				continue
			end
			local run = 1
			while x + run <= n and string.sub(rows[y], x + run, x + run) == ch and not used[(y - 1) * n + x + run] do
				run += 1
			end
			local tall = 1
			while y + tall <= n do
				local same = string.sub(rows[y + tall], x, x + run - 1) == string.rep(ch, run)
				for i = 0, run - 1 do
					same = same and not used[(y + tall - 1) * n + x + i]
				end
				if not same then
					break
				end
				tall += 1
			end
			for j = 0, tall - 1 do
				for i = 0, run - 1 do
					used[(y + j - 1) * n + x + i] = true
				end
			end
			local pixel = Instance.new("Frame")
			pixel.BorderSizePixel = 0
			pixel.BackgroundColor3 = color
			pixel.Position = UDim2.fromScale((x - 1) / n, (y - 1) / n)
			pixel.Size = UDim2.new(run / n, 1, tall / n, 1)
			pixel.Parent = holder
			x += run
		end
	end
	templates[name] = holder
	return holder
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
		local spriteName = if Sprites[name] then name else (fallback[name] or "star")
		local content = contentFor(if previews[name] then name else spriteName, Sprites[spriteName])
		if content then
			local label = Instance.new("ImageLabel")
			label.ScaleType = Enum.ScaleType.Fit;
			(label :: any).ImageContent = content
			holder = label
		else
			if previews[name] then
				-- Sin permisos de EditableImage se mantiene el texto del botón.
				local label = Instance.new("TextLabel")
				label.Text = ({ menu = "≡", speed = "»", luck = "%" })[name]
				label.TextScaled = true
				label.TextColor3 = Color3.new(1, 1, 1)
				holder = label
			else
				holder = templateFor(spriteName, Sprites[spriteName]):Clone()
			end
		end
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

	if holder:IsA("Frame") and holder.ZIndex ~= 1 then
		for _, pixel in holder:GetChildren() do
			if pixel:IsA("Frame") then
				pixel.ZIndex = holder.ZIndex
			end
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
