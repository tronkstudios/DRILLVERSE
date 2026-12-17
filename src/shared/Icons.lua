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
