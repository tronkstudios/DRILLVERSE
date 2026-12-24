-- Intro de arranque de Drillverse: LDF y luego Tronkstudios, que se forma al paso de un taladro.
-- Igual que el ArranqueLogos de TheFog (negro, LDF con fundido lento, Tronkstudios con «with the participation of»
-- encima), pero aquí el logo de Tronkstudios lo va tallando un taladro que cruza la pantalla de izquierda a derecha:
-- detrás de la broca el logo aparece al rojo vivo y se enfría; saltan chispas y la pantalla tiembla un poco.
-- Cuando el taladro ha salido por la derecha suena el afilado y un destello recorre el logo.
-- Todo lo que se ve depende solo del tiempo t, así que saltar (cualquier tecla, clic, toque o «Saltar») solo
-- tiene que fundir a negro y abrir el juego. Ajustes, IDs de imágenes y sonidos: Shared/Config/Intro.lua.
--
-- Uso (lo primero en init.client.lua, para que tape la carga):
--   local IntroController = require(Controllers:WaitForChild("IntroController"))
--   IntroController.start()          -- no bloquea; o IntroController.play() que espera a que acabe
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Intro"))

local IntroController = {}

local RGB = Color3.fromRGB
local HUESO = RGB(232, 226, 212) -- el color del logo de LDF
local INK = RGB(30, 24, 40)
local BODY = RGB(240, 130, 35)
local STRIPE = RGB(255, 196, 60)
local COLLAR = RGB(112, 106, 130)
local STEEL_LIGHT = RGB(232, 236, 244)
local STEEL_DARK = RGB(104, 112, 132)
local HOT_WHITE = RGB(255, 246, 210)
local HOT_ORANGE = RGB(255, 150, 40)
local HOT_RED = RGB(200, 40, 20)

local T = Config.Times
local running = false -- intro o menú principal en pantalla
local logos = false -- solo la intro de logos (la música espera a que acabe)
local menuPending = false -- tras los logos viene el menú: el CoreGui sigue apagado
local finished = Instance.new("BindableEvent") -- acaban los logos
local closed = Instance.new("BindableEvent") -- acaban logos y menú: empieza el juego
IntroController.Finished = closed.Event
local lastSkipped = false
local started = false -- play() ya ha empezado (o no había nada que enseñar)

-- Menú principal (Controllers/MainMenu): opcional, si falta el módulo se entra directo al juego.
local function mainMenu()
	local module = script.Parent:FindFirstChild("MainMenu")
	local ok, MainMenu = pcall(require, module)
	local usable = ok and type(MainMenu) == "table" and MainMenu.enabled and MainMenu.enabled() and not MainMenu.used()
	return if usable then MainMenu else nil
end

-- ------------------------------------------------------------------ Utilidades

local function make(class, parent, props)
	local object = Instance.new(class)
	for key, value in props or {} do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function clamp01(x)
	return math.clamp(x, 0, 1)
end

local function smooth(x)
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end

local function lerp(a, b, k)
	return a + (b - a) * k
end

-- Secuencias de UIGradient a partir de una función: los puntos se ordenan y se quitan los repetidos.
local function sampleTimes(points)
	local list = { 0, 1 }
	for _, p in points do
		table.insert(list, clamp01(p))
	end
	table.sort(list)
	local out = {}
	for _, p in list do
		if #out == 0 or p - out[#out] > 0.0005 then
			table.insert(out, p)
		end
	end
	if out[#out] < 1 then
		out[#out] = 1
	end
	return out
end

local function numberSequence(points, f)
	local keys = {}
	for _, p in sampleTimes(points) do
		table.insert(keys, NumberSequenceKeypoint.new(p, math.clamp(f(p), 0, 1)))
	end
	return NumberSequence.new(keys)
end

local function colorSequence(points, f)
	local keys = {}
	for _, p in sampleTimes(points) do
		table.insert(keys, ColorSequenceKeypoint.new(p, f(p)))
	end
	return ColorSequence.new(keys)
end

local function imageId(id)
	return (id and id ~= 0) and ("rbxassetid://" .. tostring(id)) or nil
end

-- ------------------------------------------------------------------ Logos (imagen subida o versión de texto)

-- Imagen original del logo (la del usuario, 648 x 112), dibujada píxel a píxel con EditableImage
-- desde TronkLogoData: paleta RGBA + píxeles en RLE (pares índice de paleta, repeticiones) en base64.
-- Se decodifica una vez; "full" es el logo tal cual y "white" la misma silueta en blanco (para el
-- metal al rojo y el destello, que se tiñen con ImageColor3).
local logoImages = nil -- { full = Content, white = Content } o false si no se pudo
local function tronkImages()
	if logoImages ~= nil then
		return logoImages or nil
	end
	logoImages = false
	local ok, result = pcall(function()
		local data = require(script.Parent:WaitForChild("TronkLogoData"))
		local w, h = data.width, data.height
		local palette = {}
		for i = 0, #data.palette // 8 - 1 do
			local hex = data.palette:sub(i * 8 + 1, i * 8 + 8)
			palette[i] = { tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16), tonumber(hex:sub(7, 8), 16) }
		end
		-- base64 -> bytes
		local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
		local value = {}
		for i = 1, 64 do
			value[alphabet:byte(i)] = i - 1
		end
		local text = data.runs
		local bytes = buffer.create(#text * 3 // 4 + 3)
		local count, bits, acc = 0, 0, 0
		for i = 1, #text do
			local v = value[text:byte(i)]
			if v then
				acc = bit32.band(bit32.bor(bit32.lshift(acc, 6), v), 0xFFFFFF)
				bits += 6
				if bits >= 8 then
					bits -= 8
					buffer.writeu8(bytes, count, bit32.band(bit32.rshift(acc, bits), 255))
					count += 1
				end
			end
		end
		local total = w * h * 4
		local full = buffer.create(total)
		local white = buffer.create(total)
		local at = 0
		for i = 0, count - 2, 2 do
			local color = palette[buffer.readu8(bytes, i)]
			for _ = 1, buffer.readu8(bytes, i + 1) do
				if at >= total then
					break
				end
				buffer.writeu8(full, at, color[1])
				buffer.writeu8(full, at + 1, color[2])
				buffer.writeu8(full, at + 2, color[3])
				buffer.writeu8(full, at + 3, color[4])
				buffer.writeu8(white, at, 255)
				buffer.writeu8(white, at + 1, 255)
				buffer.writeu8(white, at + 2, 255)
				buffer.writeu8(white, at + 3, color[4])
				at += 4
			end
		end
		assert(at == total, "faltan píxeles: " .. at .. " de " .. total)
		local AssetService = game:GetService("AssetService")
		local size = Vector2.new(w, h)
		local fullImage = AssetService:CreateEditableImage({ Size = size })
		fullImage:WritePixelsBuffer(Vector2.zero, size, full)
		local whiteImage = AssetService:CreateEditableImage({ Size = size })
		whiteImage:WritePixelsBuffer(Vector2.zero, size, white)
		return { full = Content.fromObject(fullImage), white = Content.fromObject(whiteImage), keep = { fullImage, whiteImage } }
	end)
	if ok and result then
		logoImages = result
	else
		warn("[Intro] No se pudo dibujar el logo con EditableImage:", result)
	end
	return logoImages or nil
end

-- Logo de Tronkstudios llenando parent. tint = nil: colores originales; Color3: silueta de ese color.
local function buildTronk(parent, tint)
	local drawn = tronkImages()
	if drawn then
		return make("ImageLabel", parent, {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
			ImageContent = if tint then drawn.white else drawn.full,
			ImageColor3 = tint or Color3.new(1, 1, 1), ScaleType = Enum.ScaleType.Stretch,
		})
	end
	-- Si EditableImage no está disponible: la imagen subida (Config/Intro, Images.tronk).
	local full = imageId(Config.Images.tronk)
	local silhouette = imageId(Config.Images.tronkSilhouette)
	local image = (tint and silhouette) or full
	if image then
		return make("ImageLabel", parent, {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = image,
			ImageColor3 = tint or Color3.new(1, 1, 1), ScaleType = Enum.ScaleType.Stretch,
		})
	end
	return make("Frame", parent, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
end

local function buildLdf(parent)
	local id = imageId(Config.Images.ldf)
	if id then
		return make("ImageLabel", parent, {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit,
		})
	end
	local holder = make("CanvasGroup", parent, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	make("TextLabel", holder, {
		Size = UDim2.fromScale(1, 0.09), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
		Text = "G A M E   B Y", TextScaled = true, TextColor3 = HUESO,
	})
	-- La rejilla de 3 x 4: tres filas huecas y la de abajo llena.
	for row = 0, 3 do
		for col = 0, 2 do
			local cell = make("Frame", holder, {
				Size = UDim2.fromScale(0.27, 0.05), Position = UDim2.fromScale(0.04 + col * 0.33, 0.2 + row * 0.1),
				BackgroundColor3 = HUESO, BackgroundTransparency = row == 3 and 0 or 1, BorderSizePixel = 0,
			})
			if row < 3 then
				make("UIStroke", cell, { Color = HUESO, Thickness = 2, Transparency = 0.5 })
			end
		end
	end
	make("TextLabel", holder, {
		Size = UDim2.fromScale(1, 0.3), Position = UDim2.fromScale(0, 0.68), BackgroundTransparency = 1,
		Font = Enum.Font.Gotham, Text = "L D F", TextScaled = true, TextColor3 = HUESO,
	})
	return holder
end

local function setAlpha(root, alpha)
	-- alpha 1 = visible. Sirve para ImageLabel y para el CanvasGroup del logo de texto.
	if root:IsA("ImageLabel") then
		root.ImageTransparency = 1 - alpha
	elseif root:IsA("CanvasGroup") then
		root.GroupTransparency = 1 - alpha
	end
end

-- ------------------------------------------------------------------ El taladro (hecho con marcos, apunta a la derecha)

-- Medidas en altos del taladro (D). La punta está en el borde derecho del marco.
local BODY_LEN, COLLAR_LEN, BIT_LEN = 1.0, 0.14, 1.1
local DRILL_LEN = BODY_LEN + COLLAR_LEN + BIT_LEN
local BIT_SLICES = 14

local function buildDrill(parent)
	local drill = make("Frame", parent, {
		Name = "Drill", AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, ZIndex = 20,
	})
	local body = make("Frame", drill, {
		BackgroundColor3 = BODY, BorderSizePixel = 0, ZIndex = 21,
		Size = UDim2.fromScale(BODY_LEN / DRILL_LEN, 0.7), Position = UDim2.fromScale(0, 0.15),
	})
	make("UICorner", body, { CornerRadius = UDim.new(0.22, 0) })
	local bodyStroke = make("UIStroke", body, { Color = INK, Thickness = 3 })
	make("UIGradient", body, {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, RGB(255, 190, 110)), ColorSequenceKeypoint.new(0.45, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(1, RGB(150, 70, 20)),
		}),
	})
	make("Frame", body, { -- franja amarilla
		BackgroundColor3 = STRIPE, BorderSizePixel = 0, ZIndex = 22,
		Size = UDim2.fromScale(0.78, 0.16), Position = UDim2.fromScale(0.12, 0.24),
	})
	for i = 0, 2 do -- rejilla de ventilación
		make("Frame", body, {
			BackgroundColor3 = INK, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 22,
			Size = UDim2.fromScale(0.05, 0.3), Position = UDim2.fromScale(0.14 + i * 0.09, 0.55),
		})
	end
	local collar = make("Frame", drill, {
		BackgroundColor3 = COLLAR, BorderSizePixel = 0, ZIndex = 22,
		Size = UDim2.fromScale(COLLAR_LEN / DRILL_LEN, 0.86), Position = UDim2.fromScale(BODY_LEN / DRILL_LEN, 0.07),
	})
	local collarStroke = make("UIStroke", collar, { Color = INK, Thickness = 3 })
	make("UIGradient", collar, {
		Rotation = 90,
		Color = ColorSequence.new(RGB(220, 216, 230), RGB(70, 64, 86)),
	})
	-- La broca: rodajas cada vez más bajas hacia la punta. El sombreado se desplaza para que parezca que gira.
	local slices = {}
	local x0 = (BODY_LEN + COLLAR_LEN) / DRILL_LEN
	local w = BIT_LEN / DRILL_LEN / BIT_SLICES
	for i = 1, BIT_SLICES do
		local k = (i - 0.5) / BIT_SLICES
		local h = lerp(0.62, 0.05, k)
		slices[i] = make("Frame", drill, {
			BackgroundColor3 = STEEL_LIGHT, BorderSizePixel = 0, ZIndex = 21,
			Size = UDim2.new(w, 1, h, 0), Position = UDim2.fromScale(x0 + (i - 1) * w, 0.5 - h / 2),
		})
	end
	return {
		frame = drill, slices = slices, strokes = { bodyStroke, collarStroke },
	}
end

local function animateDrill(d, now, height)
	for _, stroke in d.strokes do
		stroke.Thickness = math.max(2, height * 0.03)
	end
	for i, slice in d.slices do
		-- Rosca en espiral: bandas claras y oscuras que corren hacia la punta.
		local shade = 0.5 + 0.5 * math.sin(i * 1.25 - now * 46)
		slice.BackgroundColor3 = STEEL_DARK:Lerp(STEEL_LIGHT, shade)
	end
end

-- ------------------------------------------------------------------ Partículas (chispas, virutas y humo)

local function newParticleSystem(parent)
	local list = {}
	local system = {}

	function system.spawn(kind, x, y, scale)
		local p = { kind = kind, age = 0, x = x, y = y }
		if kind == "spark" then
			p.vx = -math.random(250, 900) * scale
			p.vy = -math.random(80, 620) * scale
			p.life = 0.25 + math.random() * 0.35
			p.size = (2 + math.random() * 3) * scale
			p.frame = make("Frame", parent, {
				AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, BackgroundColor3 = HOT_WHITE, ZIndex = 25,
			})
		elseif kind == "chip" then
			p.vx = -math.random(80, 360) * scale
			p.vy = -math.random(60, 380) * scale
			p.life = 0.5 + math.random() * 0.4
			p.size = (3 + math.random() * 4) * scale
			p.spin = math.random(-720, 720)
			p.frame = make("Frame", parent, {
				AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, ZIndex = 24,
				BackgroundColor3 = STEEL_DARK:Lerp(STEEL_LIGHT, math.random()),
			})
		else -- smoke
			p.vx = -math.random(30, 110) * scale
			p.vy = -math.random(10, 60) * scale
			p.life = 0.7 + math.random() * 0.5
			p.size = (14 + math.random() * 14) * scale
			p.frame = make("Frame", parent, {
				AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, ZIndex = 15, BackgroundColor3 = RGB(120, 116, 130),
			})
			make("UICorner", p.frame, { CornerRadius = UDim.new(0.5, 0) })
		end
		table.insert(list, p)
	end

	function system.step(dt, scale)
		for i = #list, 1, -1 do
			local p = list[i]
			p.age += dt
			local k = p.age / p.life
			if k >= 1 then
				p.frame:Destroy()
				table.remove(list, i)
				continue
			end
			local f = p.frame
			if p.kind == "spark" then
				p.vy += 1500 * scale * dt
				p.x += p.vx * dt
				p.y += p.vy * dt
				local speed = math.sqrt(p.vx * p.vx + p.vy * p.vy)
				f.Size = UDim2.fromOffset(math.max(p.size, speed * 0.022), p.size)
				f.Rotation = math.deg(math.atan2(p.vy, p.vx))
				f.BackgroundColor3 = HOT_WHITE:Lerp(HOT_ORANGE, math.min(1, k * 1.6))
				f.BackgroundTransparency = k * k
			elseif p.kind == "chip" then
				p.vy += 1100 * scale * dt
				p.x += p.vx * dt
				p.y += p.vy * dt
				f.Size = UDim2.fromOffset(p.size, p.size)
				f.Rotation += p.spin * dt
				f.BackgroundTransparency = math.max(0, k * 1.4 - 0.4)
			else
				p.x += p.vx * dt
				p.y += p.vy * dt
				local s = p.size * (1 + k * 1.6)
				f.Size = UDim2.fromOffset(s, s)
				f.BackgroundTransparency = 0.55 + 0.45 * k
			end
			f.Position = UDim2.fromOffset(p.x, p.y)
		end
	end

	function system.clear()
		for _, p in list do
			p.frame:Destroy()
		end
		table.clear(list)
	end

	return system
end

-- ------------------------------------------------------------------ Sonidos

local function makeSound(parent, def, looped)
	if not def then
		return nil
	end
	local id, speed, volume
	if def.id and def.id ~= 0 then
		id, speed, volume = "rbxassetid://" .. tostring(def.id), def.speed or 1, def.volume or 0.5
	elseif def.fallback then
		id, speed, volume = def.fallback, def.fallbackSpeed or 1, def.fallbackVolume or def.volume or 0.5
	else
		return nil
	end
	local sound = make("Sound", parent, { SoundId = id, PlaybackSpeed = speed, Volume = volume, Looped = looped or false })
	sound:SetAttribute("BaseVolume", volume)
	sound:SetAttribute("BaseSpeed", speed)
	return sound
end

-- Notas de un sonido sin ID propio (Config.Sounds[...].notes). Van con el reloj de la intro, no con task.delay:
-- al saltar no entra ninguna nota suelta.
local function makeNotes(parent, def)
	if not def or not def.notes or (def.id and def.id ~= 0) then
		return nil
	end
	local notes = {}
	for i, note in def.notes do
		local take = note[1] -- { id, segundo del ataque, ganancia }
		local volume = note[4] * (take[3] or 1)
		notes[i] = {
			sound = make("Sound", parent, { SoundId = "rbxassetid://" .. tostring(take[1]), PlaybackSpeed = note[2], Volume = volume }),
			from = take[2] or 0, delay = note[3], volume = volume, cut = note[5], played = false,
		}
	end
	return notes
end

local NOTE_FADE = 0.25 -- s que tarda en apagarse la cola de una nota
-- elapsed = segundos desde que empezó el sonido.
local function stepNotes(notes, elapsed: number)
	for _, note in notes do
		local at = elapsed - note.delay
		if at >= 0 and not note.played then
			note.played = true
			note.sound:Play()
			note.sound.TimePosition = note.from
		elseif note.played and at > note.cut and note.sound.IsPlaying then
			local k = clamp01(1 - (at - note.cut) / NOTE_FADE)
			note.sound.Volume = note.volume * k
			if k <= 0 then
				note.sound:Stop()
			end
		end
	end
end

-- ------------------------------------------------------------------ Tiempos (igual que ArranqueLogos)

local INICIO_LDF = T.negroInicial
local DURACION_LDF = T.ldfEntrada + T.ldfQuieto + T.ldfSalida
local INICIO_TRONK = INICIO_LDF + DURACION_LDF + T.entrePantallas
-- Dentro de la parte de Tronkstudios (tt = t - INICIO_TRONK):
local SALE_TALADRO = T.taladroEntra + T.taladroTalla + T.taladroSale
local FIN_DESTELLO = SALE_TALADRO + T.destello
local DURACION_TRONK = FIN_DESTELLO + T.tronkQuieto + T.tronkSalida
local TOTAL = INICIO_TRONK + DURACION_TRONK + T.negroFinal

-- ------------------------------------------------------------------ La intro

-- Al acabar se devuelve lo que la intro apagó, salvo la mochila de Roblox: el juego usa su
-- propia barra (HotbarController) y la estándar no debe volver a salir.
local function setCoreGui(enabled)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, enabled)
		if enabled then
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			-- La lista de jugadores de Roblox tapaba la tarjeta del objetivo (captura de josemi, 20-12).
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end
	end)
end

local function run()
	local player = Players.LocalPlayer
	local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
		Name = "DrillverseIntro", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.None,
	})
	local black = make("Frame", gui, {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Active = true,
	})
	local stage = make("Frame", black, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	setCoreGui(false)

	-- LDF
	local ldfBox = make("Frame", stage, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false })
	local ldf = buildLdf(ldfBox)

	-- Tronkstudios: el logo se recorta por la derecha hasta donde ha llegado la punta del taladro.
	local tronkBox = make("Frame", stage, { BackgroundTransparency = 1, Visible = false })
	local tronkScale = make("UIScale", tronkBox)
	local clip = make("Frame", tronkBox, { BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(0, 1) })
	local inner = make("Frame", clip, { BackgroundTransparency = 1 })
	local base = make("CanvasGroup", inner, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	buildTronk(base, nil)
	-- Metal al rojo: la silueta, blanca en la punta, naranja y roja detrás, y se apaga del todo un poco más atrás.
	local hot = make("CanvasGroup", inner, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	buildTronk(hot, Color3.new(1, 1, 1))
	local hotGradient = make("UIGradient", hot)
	-- Destello: una franja de luz inclinada que cruza la silueta.
	local shine = make("CanvasGroup", tronkBox, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1 })
	buildTronk(shine, Color3.new(1, 1, 1))
	local shineGradient = make("UIGradient", shine, {
		Rotation = 18,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.38, 1), NumberSequenceKeypoint.new(0.47, 0.35),
			NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.53, 0.35), NumberSequenceKeypoint.new(0.62, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	-- Chispa final en la esquina del logo cuando el destello acaba.
	local glint = make("Frame", tronkBox, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 30 })
	local glintBars = {}
	for i, rot in { 0, 90, 45, 135 } do
		glintBars[i] = make("Frame", glint, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = rot,
			Size = UDim2.fromScale(1, i <= 2 and 0.07 or 0.04), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
			ZIndex = 30,
		})
		make("UIGradient", glintBars[i], {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end
	local participation = make("TextLabel", stage, {
		BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextColor3 = HUESO, TextScaled = true,
		TextTransparency = 1, Text = string.upper(Config.Text.participation):gsub(".", "%0 "):gsub("   ", "     "),
		AnchorPoint = Vector2.new(0.5, 1),
	})

	local drill = buildDrill(stage)
	local particles = newParticleSystem(stage)

	-- Botón «Saltar»
	local skipButton = make("TextButton", gui, {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -20), Size = UDim2.fromOffset(130, 40),
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, BorderSizePixel = 0, AutoButtonColor = true,
		Font = Enum.Font.GothamMedium, Text = Config.Text.skip .. "  »", TextSize = 18, TextColor3 = HUESO,
		TextTransparency = 0.25, ZIndex = 50,
	})
	make("UICorner", skipButton, { CornerRadius = UDim.new(0, 8) })
	make("UIStroke", skipButton, { Color = HUESO, Transparency = 0.6, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })

	-- Sonidos
	local S = Config.Sounds
	local sounds = {
		ldf = makeSound(gui, S.ldf),
		whoosh = makeSound(gui, S.whoosh),
		bite = makeSound(gui, S.bite),
		drill = makeSound(gui, S.drill, true),
		grind = makeSound(gui, S.grind, true),
		sharpen = makeSound(gui, S.sharpen),
		shine = makeSound(gui, S.shine),
	}
	local notes = { ldf = makeNotes(gui, S.ldf), sharpen = makeNotes(gui, S.sharpen), shine = makeNotes(gui, S.shine) }
	local played = {}
	local notesFrom = {} -- [nombre] = segundo de la intro en que empezó
	local t = 0
	local function playOnce(name)
		if played[name] then
			return
		end
		played[name] = true
		notesFrom[name] = if notes[name] then t else nil
		local sound = sounds[name]
		if sound then
			sound:Play()
		end
	end

	-- Precarga de imágenes y sonidos, con un límite para no quedarse esperando en negro.
	local toLoad = {}
	for _, object in gui:GetDescendants() do
		if object:IsA("ImageLabel") or object:IsA("Sound") then
			table.insert(toLoad, object)
		end
	end
	local loaded = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(toLoad)
		end)
		loaded = true
	end)
	local waitStart = os.clock()
	while not loaded and os.clock() - waitStart < 3 do
		task.wait()
	end

	-- Saltar
	local skipping = -1
	local inputConnection = UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.Gamepad1 then
			if skipping < 0 then
				skipping = 0
			end
		end
	end)
	skipButton.Activated:Connect(function()
		if skipping < 0 then
			skipping = 0
		end
	end)

	local wasCutting = false
	local spawnDebt = 0
	local done = false
	local closing = -1 -- >= 0: el negro se está abriendo hacia el juego

	local function stopLoops()
		for _, name in { "drill", "grind" } do
			if sounds[name] then
				sounds[name]:Stop()
			end
		end
	end

	local connection
	local function finish()
		if done then
			return
		end
		done = true
		if connection then
			connection:Disconnect()
		end
		inputConnection:Disconnect()
		stopLoops()
		if not menuPending then
			setCoreGui(true)
		end
		gui:Destroy()
		finished:Fire(skipping >= 0)
	end

	local function step(dt)
		dt = math.min(dt, 0.1)
		local view = gui.AbsoluteSize
		local W, H = view.X, view.Y
		if W < 2 or H < 2 then
			return
		end
		local px = H / 1080

		-- Final: se abre el negro y se ve el juego.
		if closing >= 0 then
			closing += dt
			local k = smooth(closing / T.fundidoJuego)
			black.BackgroundTransparency = k
			if k >= 1 then
				finish()
			end
			return
		end
		if skipping >= 0 then
			skipping += dt
			local k = clamp01(1 - skipping / T.saltar)
			stage.Visible = k > 0
			setAlpha(ldf, k * (ldfBox:GetAttribute("Alpha") or 0))
			base.GroupTransparency = 1 - k
			hot.GroupTransparency = 1
			shine.GroupTransparency = 1
			participation.TextTransparency = 1
			drill.frame.Visible = false
			particles.clear()
			stopLoops()
			for _, sound in sounds do
				sound.Volume = (sound:GetAttribute("BaseVolume") or 0.5) * k
			end
			for _, list in notes do
				for _, note in list do
					note.sound.Volume = math.min(note.sound.Volume, note.volume * k) -- la que ya se apagaba no revive
				end
			end
			skipButton.Visible = false
			if skipping >= T.saltar then
				closing = 0
			end
			return
		end

		t += dt
		if t >= TOTAL then
			stopLoops()
			skipButton.Visible = false
			closing = 0
			return
		end

		for name, from in notesFrom do
			stepNotes(notes[name], t - from)
		end

		-- ---------------- LDF: fundido lento de entrada y de salida
		local tl = t - INICIO_LDF
		if tl >= 0 and tl < DURACION_LDF then
			playOnce("ldf")
			local a
			if tl < T.ldfEntrada then
				a = smooth(tl / T.ldfEntrada)
			elseif tl < T.ldfEntrada + T.ldfQuieto then
				a = 1
			else
				a = 1 - smooth((tl - T.ldfEntrada - T.ldfQuieto) / T.ldfSalida)
			end
			local h = H * Config.Layout.altoLdf
			local w = h * Config.ImageAspect.ldf
			ldfBox.Visible = true
			ldfBox.Size = UDim2.fromOffset(w, h)
			ldfBox.Position = UDim2.fromOffset(W / 2, H / 2)
			ldfBox:SetAttribute("Alpha", a)
			setAlpha(ldf, a)
		else
			ldfBox.Visible = false
		end

		-- ---------------- Tronkstudios
		local tt = t - INICIO_TRONK
		if tt < 0 or tt >= DURACION_TRONK then
			tronkBox.Visible = false
			drill.frame.Visible = false
			participation.TextTransparency = 1
			if tt >= DURACION_TRONK then
				stopLoops()
			end
			return
		end
		tronkBox.Visible = true
		playOnce("whoosh")
		if tt >= T.taladroEntra then
			playOnce("bite")
		end

		local logoW = math.min(H * Config.Layout.anchoTronk, W * 0.86)
		local logoH = logoW / Config.ImageAspect.tronk
		local logoX = (W - logoW) / 2
		local logoY = (H - logoH) / 2
		tronkBox.Size = UDim2.fromOffset(logoW, logoH)
		tronkBox.Position = UDim2.fromOffset(logoX, logoY)
		inner.Size = UDim2.fromOffset(logoW, logoH)

		-- El taladro: la punta va de fuera por la izquierda hasta que el taladro entero ha salido por la derecha.
		local dH = logoH * Config.Layout.altoTaladro
		local dLen = dH * DRILL_LEN
		-- Entra rápido, frena al morder el logo y lo cruza a velocidad constante, y acelera al salir.
		local tipX
		local startX, endX = -dH * 0.2, W + dLen + 4
		if tt < T.taladroEntra then
			tipX = lerp(startX, logoX, tt / T.taladroEntra)
		elseif tt < T.taladroEntra + T.taladroTalla then
			tipX = lerp(logoX, logoX + logoW, (tt - T.taladroEntra) / T.taladroTalla)
		else
			local k = clamp01((tt - T.taladroEntra - T.taladroTalla) / T.taladroSale)
			tipX = lerp(logoX + logoW, endX, k * 0.35 + k * k * 0.65)
		end
		local drillVisible = tt < SALE_TALADRO
		drill.frame.Visible = drillVisible
		drill.frame.Size = UDim2.fromOffset(dLen, dH)
		drill.frame.Position = UDim2.fromOffset(tipX, H / 2 + math.sin(tt * 95) * dH * 0.012)
		drill.frame.Rotation = math.sin(tt * 70) * 0.6
		animateDrill(drill, tt, dH)

		-- Lo tallado: hasta la punta.
		local cut = math.clamp(tipX - logoX, 0, logoW)
		clip.Size = UDim2.fromOffset(cut, logoH)
		local u = (tipX - logoX) / logoW -- posición de la punta en el logo (0..1, puede salirse)
		local cutting = drillVisible and u > 0 and u < 1

		-- Metal al rojo detrás de la punta.
		local tail = Config.Layout.colaCaliente
		hot.GroupTransparency = 0
		hotGradient.Transparency = numberSequence({ u - tail, u - tail * 0.5, u - 0.04, u }, function(x)
			if x >= u then
				return 0
			end
			local k = clamp01((u - x) / tail)
			return k ^ 1.4
		end)
		hotGradient.Color = colorSequence({ u - tail, u - tail * 0.45, u - 0.05, u }, function(x)
			local k = clamp01((u - x) / tail)
			if k < 0.15 then
				return HOT_WHITE:Lerp(HOT_ORANGE, k / 0.15)
			end
			return HOT_ORANGE:Lerp(HOT_RED, (k - 0.15) / 0.85)
		end)

		-- Chispas, virutas, humo y temblor mientras corta.
		if cutting then
			spawnDebt += dt * 90
			while spawnDebt >= 1 do
				spawnDebt -= 1
				local y = H / 2 + (math.random() - 0.5) * logoH * 0.7
				particles.spawn("spark", tipX, y, px)
				if math.random() < 0.25 then
					particles.spawn("chip", tipX, y, px)
				end
			end
			stage.Position = UDim2.fromOffset((math.random() - 0.5) * 5 * px, (math.random() - 0.5) * 5 * px)
		else
			stage.Position = UDim2.fromOffset(0, 0)
		end
		if drillVisible and math.random() < dt * 14 then
			particles.spawn("smoke", tipX - dLen, H / 2 + (math.random() - 0.3) * dH * 0.3, px)
		end
		particles.step(dt, px)

		-- Sonido del taladro: sube al acercarse al centro y baja al irse (efecto Doppler), y el corte mientras talla.
		local drillSound, grindSound = sounds.drill, sounds.grind
		if drillVisible then
			local center = (tipX - dLen / 2) / W -- 0..1 en pantalla
			local near = 1 - math.min(1, math.abs(center - 0.5) * 1.6)
			if drillSound then
				if not drillSound.IsPlaying then
					drillSound:Play()
				end
				drillSound.Volume = drillSound:GetAttribute("BaseVolume") * (0.35 + 0.65 * near)
				drillSound.PlaybackSpeed = drillSound:GetAttribute("BaseSpeed") * lerp(1.18, 0.86, clamp01(center))
			end
		elseif drillSound and drillSound.IsPlaying then
			drillSound:Stop()
		end
		if grindSound then
			if cutting and not grindSound.IsPlaying then
				grindSound:Play()
			elseif not cutting and grindSound.IsPlaying and wasCutting then
				grindSound:Stop()
			end
			if cutting then
				grindSound.PlaybackSpeed = grindSound:GetAttribute("BaseSpeed") * (0.95 + math.random() * 0.1)
			end
		end
		wasCutting = cutting

		-- Al salir el taladro: afilado y destello recorriendo el logo, con un pequeño golpe de escala.
		local tf = tt - SALE_TALADRO
		if tf >= 0 then
			playOnce("sharpen")
			local p = clamp01(tf / T.destello)
			shine.GroupTransparency = (p <= 0 or p >= 1) and 1 or 0
			shineGradient.Offset = Vector2.new(lerp(-1.1, 1.1, smooth(p)), 0)
			tronkScale.Scale = 1 + 0.035 * math.sin(math.pi * clamp01(tf / 0.35))
			if p >= 0.92 then
				playOnce("shine")
			end
		else
			shine.GroupTransparency = 1
			tronkScale.Scale = 1
		end

		-- Chispa final en la esquina superior derecha del logo.
		local tg = tf - T.destello * 0.92
		if tg >= 0 and tg < 0.6 then
			local k = tg / 0.6
			local size = logoH * 1.6 * math.sin(math.pi * k)
			glint.Visible = true
			glint.Size = UDim2.fromOffset(size, size)
			glint.Position = UDim2.fromScale(0.97, 0.12)
			glint.Rotation = k * 90
			for _, bar in glintBars do
				bar.BackgroundTransparency = k * 0.6
			end
		else
			glint.Visible = false
		end

		-- «with the participation of», pequeño, encima del logo, cuando ya brilla. Y fundido final.
		local fin = 1 - smooth((tt - FIN_DESTELLO - T.tronkQuieto) / T.tronkSalida)
		local pText = smooth((tf - T.destello * 0.4) / 0.6)
		participation.Size = UDim2.fromOffset(W, math.max(12, H * 0.026))
		participation.Position = UDim2.fromOffset(W / 2, logoY - H * 0.05)
		participation.TextTransparency = 1 - pText * 0.82 * fin
		base.GroupTransparency = 1 - fin
		if fin < 1 then
			hot.GroupTransparency = 1
		end
	end

	-- Si algo falla en un fotograma, no dejamos al jugador atrapado en negro: se cierra la intro.
	connection = RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[Intro] Error, se cierra la intro:", err)
			finish()
		end
	end)
	task.delay(TOTAL + 15, finish)

	if not done then
		finished.Event:Wait()
	end
end

-- Reproduce la intro y luego el menú principal, y espera a que el jugador pulse JUGAR.
-- Devuelve true si se saltó la intro.
function IntroController.play(): boolean
	local introOn = Config.Enabled and not (RunService:IsStudio() and not Config.PlayInStudio)
	local menu = mainMenu()
	if not introOn and not menu then
		started = true
		return false
	end
	if running then
		closed.Event:Wait()
		return lastSkipped
	end
	running = true
	logos = introOn
	started = true
	menuPending = menu ~= nil
	-- El menú se monta ya, tapado por el negro de la intro: al abrirse se ve el menú y no el HUD.
	if menu then
		local ok, err = pcall(menu.prepare)
		if not ok then
			warn("[Menú] Error al preparar el menú, se entra directo:", err)
			pcall(menu.abort)
			menu, menuPending = nil, false
		end
	end
	local skipped = false
	if introOn then
		logos = true
		local conn = finished.Event:Once(function(value)
			skipped = value
		end)
		local ok, err = pcall(run)
		if not ok then
			warn("[Intro] Error, se salta la intro:", err)
			conn:Disconnect()
			local leftover = Players.LocalPlayer:FindFirstChild("PlayerGui") and Players.LocalPlayer.PlayerGui:FindFirstChild("DrillverseIntro")
			if leftover then
				leftover:Destroy()
			end
			skipped = true
		end
		logos = false
	end
	if menu then
		setCoreGui(false)
		local ok, err = pcall(menu.waitForPlay)
		if not ok then
			warn("[Menú] Error, se cierra el menú:", err)
			pcall(menu.abort)
		end
	end
	menuPending = false
	setCoreGui(true)
	running = false
	lastSkipped = skipped
	closed:Fire(skipped)
	return skipped
end

-- Lanza la intro sin bloquear (el juego carga detrás del negro). onFinished(skipped) es opcional.
function IntroController.start(onFinished)
	task.spawn(function()
		local skipped = IntroController.play()
		if onFinished then
			onFinished(skipped)
		end
	end)
end

-- true mientras la intro o el menú principal están en pantalla (el juego aún no ha empezado).
function IntroController.isRunning(): boolean
	return running
end

-- true solo mientras se ven los logos (la música de menú entra al acabar).
function IntroController.inLogos(): boolean
	return logos
end

-- true en cuanto la intro (o el menú) ha arrancado: otros scripts esperan a esto antes de mirar
-- inLogos o isRunning, porque pueden arrancar antes que el script que lanza la intro.
function IntroController.started(): boolean
	return started
end

return IntroController
