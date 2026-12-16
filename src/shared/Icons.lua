-- Iconos del juego, estilo cartoon. Misma forma de uso que antes: Icons.new(parent, nombre, props).
-- Hay dos maneras de pintarlos:
--   1. Imagen subida a Roblox (se ve perfecta a cualquier tamaño). Sube los PNG de
--      fx/assets/icons y pega aquí abajo el número de cada una en Icons.IMAGES.
--   2. Mientras el número sea 0, se dibuja el mismo icono con cuadraditos (32x32) a partir de
--      Shared/IconSprites.lua, que no necesita subir nada.
-- Nombres: coin, nut, gem, bag, drill, robot, mine, shop, home, lock, up, power, star, clock,
-- sword, check.
local Sprites = require(script.Parent.IconSprites)

local Icons = {}

Icons.IMAGES = {
	coin = 0, nut = 0, gem = 0, bag = 0, drill = 0, robot = 0, mine = 0, shop = 0,
	home = 0, lock = 0, up = 0, power = 0, star = 0, clock = 0, sword = 0, check = 0,
}

-- Nombres antiguos que ya no tienen dibujo propio.
local ALIAS = { rebirth = "star" }

function Icons.has(name: string): boolean
	return Sprites[ALIAS[name] or name] ~= nil
end

function Icons.new(parent: Instance?, name: string, props: { [string]: any }?): GuiObject
	name = ALIAS[name] or name
	local image = Icons.IMAGES[name]
	local holder: GuiObject
	if image and image ~= 0 then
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
	for key, value in props or {} do
		(holder :: any)[key] = value
	end
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = holder

	local sprite = Sprites[name] or Sprites.star
	if holder:IsA("Frame") then
		local rows = sprite.rows
		local n = #rows
		for y, row in rows do
			local x = 1
			while x <= n do
				local ch = string.sub(row, x, x)
				local color = sprite.palette[ch]
				if color then
					-- Une los píxeles iguales seguidos para usar menos Frames.
					local run = 1
					while x + run <= n and string.sub(row, x + run, x + run) == ch do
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
	end
	holder.Parent = parent
	return holder
end

return Icons
