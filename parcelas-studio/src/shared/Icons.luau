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
-- hud3 (Atlas3): close, arrow, route, menu, alert, info, level, luck, speed, boost, follow, storage,
-- scrap, vault, megavein, portal. Atlas4 (assets/icons/generados): talk, sound, unlock, zone, tap,
-- comfort, soundOff. Todos con sprite propio en IconSprites (tools/iconos_generados.py).
-- Minerales, tesoros y premios (MineralSprites): Icons.art(parent, props) + Icons.setArt(hueco, clave).
-- En la versión local priorizamos los dibujos del taller cuando el dispositivo los admite.
local workshop = script.Parent:FindFirstChild("AtlasTaller")
local Atlas = if workshop then require(workshop) else nil
local Sprites = require(script.Parent.IconSprites)
local Art = require(script.Parent.MineralSprites) -- minerales, tesoros y premios (assets/icons/minerales)

local pixelModule = script.Parent:FindFirstChild("HudPixels")
local previews = if pixelModule then require(pixelModule) else {}
local Icons = {}

Icons.ATLAS = { 0, 0, 0, 0 } -- Atlas1, Atlas2, assets/icons/hud3/Atlas3.png, assets/icons/generados/Atlas4.png
local SLOTS = {}
for i, key in {
	"coin", "bag", "power", "snow", "drill", "robot", "mine", "star",
	"shop", "inventory", "squad", "capsule", "xp", "chest", "map", "sell",
	"lock", "up", "home", "gem", "sword", "gift", "trophy", "trade",
	"ticket", "clock", "settings", "music", "cart", "heart", "ore", "coins",
	"close", "arrow", "route", "menu", "alert", "info", "level", "luck", "speed", "boost", "follow", "storage", "scrap", "vault", "megavein", "portal",
	-- Atlas4 (tools/iconos_generados.py): hablar, sonido, candado abierto, entrada de mina, «toca aquí»,
	-- comodidad y sonido apagado.
	"talk", "sound", "unlock", "zone", "tap", "comfort", "soundOff",
} do
	SLOTS[key] = i - 1
end

-- Atlas de minerales y premios (assets/icons/minerales/Minerales1..5.png, 4x4 celdas de 256 px).
-- Pon aquí sus números cuando los suba la cuenta dueña del juego; mientras sean 0 se pintan
-- los mismos dibujos a 32x32 desde MineralSprites. Uso: Icons.art(...) y Icons.setArt(...).
Icons.ART = { 0, 0, 0, 0, 0 }

-- Imágenes sueltas subidas a Roblox. Vacío: las de tuercas y visto bueno no tenían permiso en este
-- juego y solo daban un aviso al cargar. Las dos se pintan con su dibujo local (AtlasTaller, IconHD).
Icons.IMAGES = {} :: { [string]: number }

-- Iconos que Josemi entrega en assets/icons/chatgpt (tools/iconos_entrantes.py, Shared/IconExtra):
-- normal = iconos nuevos; navidad = versión navideña, solo con ReplicatedStorage.NavidadActiva.
-- Atlas de 16 celdas en assets/icons/chatgpt/listos/AtlasExtra<n>.png y AtlasNavidad<n>.png: pon
-- aquí sus números, en orden, cuando los suba la cuenta dueña. Mientras falten, copia de 128x128.
Icons.ATLAS_EXTRA = {}
Icons.ATLAS_NAVIDAD = {}
local extraModule = script.Parent:FindFirstChild("IconExtra")
local Extra = if extraModule then require(extraModule) :: any else nil
local extraCell: { [string]: { [string]: number } } = { normal = {}, navidad = {} }
for set, cells in extraCell do
	for i, name in if Extra then Extra[set].order else {} do
		cells[name] = i - 1
	end
end
local extraAtlas = { normal = Icons.ATLAS_EXTRA, navidad = Icons.ATLAS_NAVIDAD }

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
		for i, id in Icons.ART do
			if id ~= 0 then
				local uri = "rbxassetid://" .. id
				table.insert(list, uri)
				byId[uri] = "#art" .. i
			end
		end
		for set, ids in extraAtlas do
			for i, id in ids do
				if id ~= 0 then
					local uri = "rbxassetid://" .. id
					table.insert(list, uri)
					byId[uri] = "#" .. set .. i
				end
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
local ALIAS = {
	rebirth = "star", tuercas = "nut", quest = "star", inventario = "inventory",
	Coin = "coin", sound_off = "soundOff", mute = "soundOff", sfx = "sound",
	hablar = "talk", sonido = "sound", desbloquear = "unlock", zona = "zone", tocar = "tap", comodidad = "comfort",
}

-- Un nombre desconocido se prueba en minúsculas («Coin» → «coin») antes de caer en la estrella.
local function resolve(name: string): string
	if Atlas and Atlas.has(name) then return name end
	if extraCell.normal[name] ~= nil then
		return name -- un dibujo propio entregado después (p. ej. rebirth) gana al alias antiguo
	end
	name = ALIAS[name] or name
	if Sprites[name] == nil and SLOTS[name] == nil and previews[name] == nil and extraCell.normal[name] == nil then
		local lower = string.lower(name)
		name = ALIAS[lower] or lower
	end
	return name
end

function Icons.has(name: string): boolean
	name = resolve(name)
	return (Atlas and Atlas.has(name)) or Sprites[name] ~= nil or SLOTS[name] ~= nil or previews[name] ~= nil or extraCell.normal[name] ~= nil
end

-- Navidad activa (la pone navidad/Navidad.server.lua). Los iconos ya pintados que tienen versión
-- navideña se cambian solos al encenderla o apagarla (ver festive, al final de Icons.new).
function Icons.navidad(): boolean
	return game:GetService("ReplicatedStorage"):GetAttribute("NavidadActiva") == true
end

-- Último recurso si faltara un sprite: hoy los 16 de hud3 tienen el suyo en IconSprites
-- (tools/iconos_generados.py), así que una X ya no sale como candado.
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
-- Solo para la ruta sin EditableImage. Cada plantilla puede contener cientos de Frames.
local artTemplates: { string } = {}
local MAX_ART_TEMPLATES = 8
local MAX_ART_PER_SLOT = 3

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

-- Copia nítida de 128x128 (Shared/IconHD, tools/iconos_hd.py) de los mismos atlas de 256 px. Se pinta
-- antes que los sprites de 24x24, que ampliados a 36-72 px se veían pixelados. Necesita EditableImage;
-- si el juego no lo permite se prueba una sola vez y se sigue con los sprites.
local hdModule = script.Parent:FindFirstChild("IconHD")
local HD = if hdModule then require(hdModule) :: any else nil
local hdContent: { [string]: any } = {}
local hdBlocked = false
local EncodingService = game:GetService("EncodingService")

-- Píxeles RGBA de un icono de IconHD, o de IconExtra con set = "normal" o "navidad"
-- (también lo usa la prueba qa_iconos). Cada entrada es base64(zstd(paleta de 256 colores RGBA
-- + un índice por píxel)); EncodingService lo abre en código nativo.
function Icons.hdPixels(name: string, set: string?): buffer?
	local source = if set then Extra and Extra[set] else HD
	local entry = source and source.icons[name]
	if not entry then
		return nil
	end
	local n = if set then Extra.size else HD.size
	local encoding = EncodingService :: any
	local packed = encoding:Base64Decode(buffer.fromstring(entry))
	local raw = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(raw) == 1024 + n * n, name)
	local pixels = buffer.create(n * n * 4)
	for i = 0, n * n - 1 do
		buffer.writeu32(pixels, i * 4, buffer.readu32(raw, buffer.readu8(raw, 1024 + i) * 4))
	end
	return pixels
end

local function contentHD(name: string, set: string?): any
	local id = if set then set .. ":" .. name else name
	local cached = hdContent[id]
	if cached ~= nil then
		return cached
	end
	local source = if set then Extra and Extra[set] else HD
	if hdBlocked or not (source and source.icons[name]) then
		return false
	end
	local ok, content = pcall(function()
		local n = source.size or Extra.size
		local image = (AssetService :: any):CreateEditableImage({ Size = Vector2.new(n, n) })
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(n, n), Icons.hdPixels(name, set))
		return (Content :: any).fromObject(image)
	end)
	if not ok or not content then
		hdBlocked = true -- sin «Allow Mesh / Image APIs»: no volver a intentarlo
		return false
	end
	hdContent[id] = content
	return content
end

-- Icono de IconExtra (set "normal" o "navidad"): del atlas subido si carga, si no la copia de 128x128.
local function extraLabel(name: string, set: string): ImageLabel?
	local cell = extraCell[set][name]
	if cell == nil then
		return nil
	end
	local index = 1 + cell // 16
	local id = extraAtlas[set][index] or 0
	local label = Instance.new("ImageLabel")
	label.ScaleType = Enum.ScaleType.Fit
	if id ~= 0 and loaded["#" .. set .. index] then
		label.Image = "rbxassetid://" .. id
		label.ImageRectSize = Vector2.new(256, 256)
		label.ImageRectOffset = Vector2.new(cell % 4 * 256, cell // 4 % 4 * 256)
		return label
	elseif contentHD(name, set) then
		(label :: any).ImageContent = hdContent[set .. ":" .. name]
		return label
	end
	label:Destroy()
	return nil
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
	if string.sub(name, 1, 5) == "arte:" then
		if #artTemplates >= MAX_ART_TEMPLATES then
			local first = table.remove(artTemplates, 1) :: string
			templates[first]:Destroy()
			templates[first] = nil
		end
		table.insert(artTemplates, name)
	end
	templates[name] = holder
	return holder
end

-- Iconos ya pintados que tienen versión navideña: cuando cambia NavidadActiva toman la imagen que
-- les toca, así el adorno va en el propio dibujo y no hace falta poner nieve encima del botón.
local festive: { [ImageLabel]: string } = {}
local watching = false
local function watchFestive(holder: ImageLabel, name: string)
	festive[holder] = name
	holder.Destroying:Once(function()
		festive[holder] = nil
	end)
	if watching then
		return
	end
	watching = true
	game:GetService("ReplicatedStorage"):GetAttributeChangedSignal("NavidadActiva"):Connect(function()
		for label, kind in festive do
			local fresh = Icons.new(nil, kind)
			if fresh:IsA("ImageLabel") then
				label.ImageRectSize, label.ImageRectOffset = fresh.ImageRectSize, fresh.ImageRectOffset;
				(label :: any).ImageContent = (fresh :: any).ImageContent
				label:SetAttribute("Navidad", fresh:GetAttribute("Navidad"))
			end
			fresh:Destroy()
		end
	end)
end

function Icons.new(parent: Instance?, name: string, props: { [string]: any }?): GuiObject
	name = resolve(name)
	local slot = SLOTS[name]
	local atlasIndex = slot and 1 + math.floor(slot / 16)
	local atlasId = atlasIndex and Icons.ATLAS[atlasIndex]
	local image = Icons.IMAGES[name]
	local holder: GuiObject
	local painted = Atlas and Atlas.new(name)
	local special = not painted and (Icons.navidad() and extraLabel(name, "navidad")) or nil
	local extra = if not painted and not special and extraCell.normal[name] ~= nil then extraLabel(name, "normal") else nil
	if painted then
		holder = painted
	elseif special then
		holder = special
		holder:SetAttribute("Navidad", true)
	elseif atlasId and atlasId ~= 0 and loaded["#atlas" .. atlasIndex] then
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
	elseif extra then
		holder = extra
	elseif contentHD(name) then
		local label = Instance.new("ImageLabel")
		label.ScaleType = Enum.ScaleType.Fit;
		(label :: any).ImageContent = hdContent[name]
		holder = label
	else
		local spriteName = if Sprites[name] then name else (fallback[name] or ({attack="sword",especial="power",guard="heart",dodge="speed"})[name] or "star")
		local content = contentFor(if previews[name] then name else spriteName, Sprites[spriteName])
		if content then
			local label = Instance.new("ImageLabel")
			label.ScaleType = Enum.ScaleType.Fit;
			(label :: any).ImageContent = content
			holder = label
		else
			if previews[name] and not Sprites[name] then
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
	if not painted and parent and extraCell.navidad[name] ~= nil and holder:IsA("ImageLabel") then
		watchFestive(holder, name)
	end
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

------------------------------------------------------------------ ARTE DE MINERALES Y PREMIOS
-- Un hueco reutilizable: se crea una vez y setArt solo cambia lo que enseña. Se reutilizan los objetos más frecuentes.
--   * con el atlas subido, una sola ImageLabel a la que se le cambia la celda;
--   * sin atlas y con EditableImage, otra ImageLabel que comparte la imagen de cada icono;
--   * si no, caché limitada de plantillas y copias por hueco.
function Icons.hasArt(key: string?): boolean
	return key ~= nil and Art.cells[key] ~= nil
end

function Icons.art(parent: Instance?, props: { [string]: any }?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Arte"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	for key, value in props or {} do
		(holder :: any)[key] = value
	end
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = holder
	holder.Parent = parent
	return holder
end

local function artLabel(holder: Frame, name: string): ImageLabel
	local label = holder:FindFirstChild(name) :: ImageLabel?
	if not label then
		local new = Instance.new("ImageLabel")
		new.Name = name
		new.BackgroundTransparency = 1
		new.BorderSizePixel = 0
		new.Size = UDim2.fromScale(1, 1)
		new.ScaleType = Enum.ScaleType.Fit
		new.ZIndex = holder.ZIndex
		new.Parent = holder
		label = new
	end
	return label :: ImageLabel
end

-- Enseña el icono key en un hueco de Icons.art. Devuelve false (y lo deja vacío) si no existe.
function Icons.setArt(holder: Frame, key: string?): boolean
	local cell = key and Art.cells[key]
	if holder:GetAttribute("Kind") == key and cell then
		return true
	end
	holder:SetAttribute("Kind", if cell then key else nil)
	local show: GuiObject? = nil
	if cell then
		local atlasId = Icons.ART[cell[1]]
		local rich=Atlas and Atlas.texture(key)
		if rich then
			local label=artLabel(holder,"Espiral")
			label.ImageContent=rich
			show=label
		elseif atlasId ~= 0 and loaded["#art" .. cell[1]] then
			local label = artLabel(holder, "Atlas")
			label.Image = "rbxassetid://" .. atlasId
			label.ImageRectSize = Vector2.new(256, 256)
			label.ImageRectOffset = Vector2.new(cell[2] % 4 * 256, math.floor(cell[2] / 4) * 256)
			show = label
		else
			local content = contentFor("arte:" .. key, Art.sprites[key])
			if content then
				local label = artLabel(holder, "Pixeles");
				(label :: any).ImageContent = content
				show = label
			else
				local name = "Arte_" .. key
				local frames = holder:FindFirstChild(name) :: GuiObject?
				if not frames then
					local copy = templateFor("arte:" .. key, Art.sprites[key]):Clone()
					copy.Name = name
					copy.Size = UDim2.fromScale(1, 1)
					copy.ZIndex = holder.ZIndex
					for _, pixel in copy:GetChildren() do
						if pixel:IsA("GuiObject") then
							pixel.ZIndex = holder.ZIndex
						end
					end
					local count = 0
					local oldest: Frame? = nil
					for _, child in holder:GetChildren() do
						if child:IsA("Frame") and string.sub(child.Name, 1, 5) == "Arte_" then
							count += 1
							oldest = oldest or child
						end
					end
					if count >= MAX_ART_PER_SLOT and oldest then
						oldest:Destroy()
					end
					copy.Parent = holder
					frames = copy
				end
				show = frames
			end
		end
	end
	for _, child in holder:GetChildren() do
		if child:IsA("GuiObject") then
			child.Visible = child == show
		end
	end
	return show ~= nil
end

return Icons
