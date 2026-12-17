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

-- Iconos "de caramelo" (17-12-2026): dibujados en SVG con el estilo Ink and Candy de la bóveda
-- (borde de tinta, degradado, brillo y sombra dura). Fuente: carpeta iconos/ junto al proyecto.
Icons.IMAGES = {
	coin = 70406688746849, nut = 116259696023449, gem = 82834425768070, bag = 134388944616988,
	drill = 135979885092371, robot = 117021056013086, mine = 136074885725552, shop = 83659966130995,
	home = 87089603416888, lock = 84112607794424, up = 81938966746549, power = 88846416038905,
	star = 108656119028485, clock = 130374083874097, sword = 95775761318146, check = 114768756376610,
}

-- Las imágenes solo se usan si cargan de verdad en este juego (Roblox puede negarlas si el
-- dueño del juego no tiene permiso sobre ellas). Mientras tanto se pinta el mismo icono en
-- cuadraditos (IconSprites, generado a partir de las mismas imágenes), así nunca sale vacío.
local loaded: { [string]: boolean } = {}
if game:GetService("RunService"):IsClient() then
	task.spawn(function()
		local list, byId = {}, {}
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

-- Nombres antiguos que ya no tienen dibujo propio.
local ALIAS = { rebirth = "star" }

function Icons.has(name: string): boolean
	return Sprites[ALIAS[name] or name] ~= nil
end

function Icons.new(parent: Instance?, name: string, props: { [string]: any }?): GuiObject
	name = ALIAS[name] or name
	local image = Icons.IMAGES[name]
	local holder: GuiObject
	if image and image ~= 0 and loaded[name] then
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
