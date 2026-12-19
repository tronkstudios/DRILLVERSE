-- Carteles ilustrados: pinta en una pieza del mapa una imagen hecha a mano (assets/carteles), en vez
-- de dibujarla con cubos. La imagen viaja en Shared/CartelesImagen (tools/carteles.py), sin subir nada.
--   Pieza con la etiqueta «CartelDibujado» y los atributos:
--     Dibujo = "mapaBosque"     nombre de la imagen
--     Cara   = "Front"          cara en la que se pinta (Front si falta)
--     Titulo = "CANTERA"        texto opcional, en la franja lisa de abajo
--     Pines  = "pinMine,0.39,0.39;pinCamp,0.5,0.5"   chinchetas opcionales: icono, x, y (de 0 a 1,
--              desde arriba a la izquierda; la punta cae en ese sitio)
--   Icono suelto: un BillboardGui, SurfaceGui o Frame con la etiqueta «IconoDibujado» y el atributo
--     Icono  = "gift"       nombre de Shared/Icons. Lo pinta el cliente: en el servidor no se vería.
-- Si la imagen no está o el juego no permite EditableImage, la pieza se queda como estaba.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(Shared.Icons)

local TAG = "CartelDibujado"
local ICON_TAG = "IconoDibujado"
local CartelController = {}
local contents: { [string]: any } = {} -- una imagen compartida por dibujo

function CartelController.pixels(entry): buffer
	local encoding = EncodingService :: any
	local raw = encoding:DecompressBuffer(encoding:Base64Decode(buffer.fromstring(entry.data)), Enum.CompressionAlgorithm.Zstd)
	local count = entry.w * entry.h
	assert(buffer.len(raw) == 1024 + count, "cartel dañado")
	local pixels = buffer.create(count * 4)
	for i = 0, count - 1 do
		buffer.writeu32(pixels, i * 4, buffer.readu32(raw, buffer.readu8(raw, 1024 + i) * 4))
	end
	return pixels
end

local function contentOf(name: string): any
	if contents[name] ~= nil then
		return contents[name]
	end
	local module = Shared:FindFirstChild("CartelesImagen")
	local entry = module and (require(module) :: any)[name]
	if not entry then
		return false
	end
	local ok, content = pcall(function()
		local size = Vector2.new(entry.w, entry.h)
		local image = (AssetService :: any):CreateEditableImage({ Size = size })
		image:WritePixelsBuffer(Vector2.zero, size, CartelController.pixels(entry))
		return (Content :: any).fromObject(image)
	end)
	contents[name] = if ok and content then content else false
	return contents[name]
end

local function paint(part: Instance)
	local name = part:GetAttribute("Dibujo")
	if not part:IsA("BasePart") or type(name) ~= "string" or part:FindFirstChild("CartelImagen") then
		return
	end
	local content = contentOf(name)
	if not content then
		return
	end
	local ok, face = pcall(function()
		return (Enum.NormalId :: any)[part:GetAttribute("Cara") or "Front"]
	end)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "CartelImagen"
	gui.Face = if ok then face else Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.35 -- de noche se oscurece algo, pero se sigue leyendo
	gui.MaxDistance = 220
	local picture = Instance.new("ImageLabel")
	picture.Name = "Dibujo"
	picture.Size = UDim2.fromScale(1, 1)
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Crop
	picture.Parent = gui;
	(picture :: any).ImageContent = content
	for pin in string.gmatch(tostring(part:GetAttribute("Pines") or ""), "[^;]+") do
		local icon, x, y = string.match(pin, "^%s*(%w+),([%d%.]+),([%d%.]+)")
		if icon and Icons.has(icon) then
			Icons.new(gui, icon, { Name = "Pin", Size = UDim2.fromScale(0.11, 0.17), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(tonumber(x) or 0, tonumber(y) or 0), ZIndex = 2 })
		end
	end
	local title = part:GetAttribute("Titulo")
	if type(title) == "string" and title ~= "" then
		local label = Instance.new("TextLabel")
		label.Name = "Titulo"
		label.Size = UDim2.fromScale(0.86, 0.17)
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.Position = UDim2.fromScale(0.5, 0.965)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = title
		label.TextColor3 = Color3.fromRGB(255, 246, 222)
		label.TextStrokeColor3 = Color3.fromRGB(46, 28, 16)
		label.TextStrokeTransparency = 0
		label.ZIndex = 3
		label.Parent = gui
	end
	gui.Parent = part
end

local function paintIcon(gui: Instance)
	local name = gui:GetAttribute("Icono")
	if type(name) ~= "string" or not Icons.has(name) or gui:FindFirstChild("Icon") then
		return
	end
	Icons.new(gui, name, { Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
end

function CartelController.start()
	for _, gui in CollectionService:GetTagged(ICON_TAG) do
		task.spawn(paintIcon, gui)
	end
	CollectionService:GetInstanceAddedSignal(ICON_TAG):Connect(function(gui)
		task.defer(paintIcon, gui)
	end)
	for _, part in CollectionService:GetTagged(TAG) do
		task.spawn(paint, part)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(part)
		task.defer(paint, part) -- los atributos llegan con la pieza; un paso después ya están todos
	end)
end

return CartelController
