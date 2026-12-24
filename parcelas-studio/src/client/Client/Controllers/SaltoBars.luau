-- Comparación del taladro que llevas con el siguiente sobre una roca real, en movimiento.
-- Dos barras de vida de la misma roca que se vacían a la vez, golpe a golpe y a su ritmo real:
--   «Cobre: 30 golpes → 10»   Ahora ▮▮▮▮▮▮  7,5 s    Nuevo ▮▮  2,5 s
-- Los números vienen del servidor (state.leap, ver Shared/Salto). Con menos movimiento las barras
-- se quedan quietas y su largo es la cantidad de golpes: se entiende igual.
local Motion = require(script.Parent.Motion)

local RGB = Color3.fromRGB
local PAUSE = 1.1 -- s con las dos barras acabadas antes de repetir

local SaltoBars = {}

local function make(class: string, props: { [string]: any }, parent: Instance): any
	local obj = Instance.new(class) :: any
	for key, value in props do
		obj[key] = value
	end
	obj.Parent = parent
	return obj
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local label = make("TextLabel", {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = RGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	for key, value in props do
		label[key] = value
	end
	return label
end

local function seconds(n: number): string
	local value = if n < 10 then string.format("%.1f", n) else string.format("%d", math.floor(n + 0.5))
	return (string.gsub(value, "%.", ",")) .. " s"
end

function SaltoBars.title(leap): string
	return string.format("%s: %d golpes → %d", leap.rock, leap.now, leap.next)
end

function SaltoBars.create(parent: Instance, props: { [string]: any })
	local frame = make("Frame", { Name = "Salto", BackgroundTransparency = 1, Visible = false }, parent)
	for key, value in props do
		frame[key] = value
	end
	local title = text(frame, { Name = "Titulo", Size = UDim2.new(1, 0, 0, 18), TextColor3 = RGB(255, 214, 92) })
	make("UITextSizeConstraint", { MaxTextSize = 17 }, title)
	local function row(name: string, y: number, color: Color3)
		local tag = text(frame, { Size = UDim2.fromOffset(44, 14), Position = UDim2.fromOffset(0, y), Text = name, TextColor3 = RGB(214, 226, 240) })
		make("UITextSizeConstraint", { MaxTextSize = 13 }, tag)
		local back = make("Frame", { Size = UDim2.new(1, -100, 0, 12), Position = UDim2.fromOffset(48, y + 1), BackgroundColor3 = RGB(16, 26, 40), BorderSizePixel = 0 }, frame)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, back)
		local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, back)
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
		local time = text(frame, { Size = UDim2.fromOffset(46, 14), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, y), TextXAlignment = Enum.TextXAlignment.Right })
		make("UITextSizeConstraint", { MaxTextSize = 13 }, time)
		return { fill = fill, time = time, color = color }
	end
	local now = row("Ahora", 21, RGB(255, 150, 60))
	local new = row("Nuevo", 37, RGB(84, 214, 104))

	local bars = { frame = frame }
	local leap = nil
	local since = 0

	function bars.set(value)
		local good = type(value) == "table" and value.next < value.now
		frame.Visible = good
		if not good then
			leap = nil
			return
		end
		if not leap or leap.rock ~= value.rock or leap.now ~= value.now or leap.next ~= value.next then
			since = os.clock()
		end
		leap = value
		title.Text = SaltoBars.title(value)
	end

	local function paint(item, hits: number, total: number, t: number)
		local left = 1 - math.min(math.floor(t / total * hits + 1e-6), hits) / hits
		item.fill.Size = UDim2.fromScale(left, 1)
		item.fill.Visible = left > 0
		item.time.Text = if left <= 0 then "¡Rota!" else seconds(total)
		item.time.TextColor3 = if left <= 0 then item.color else RGB(255, 255, 255)
	end

	-- Llamar en cada fotograma con la tienda a la vista.
	function bars.update()
		local data = leap
		if not data then
			return
		end
		if Motion.reduced() then
			now.fill.Visible, new.fill.Visible = true, true
			now.fill.Size = UDim2.fromScale(1, 1)
			new.fill.Size = UDim2.fromScale(math.clamp(data.next / data.now, 0.02, 1), 1)
			now.time.Text, new.time.Text = seconds(data.nowTime), seconds(data.nextTime)
			now.time.TextColor3, new.time.TextColor3 = RGB(255, 255, 255), RGB(255, 255, 255)
			return
		end
		local t = (os.clock() - since) % (math.max(data.nowTime, data.nextTime) + PAUSE)
		paint(now, data.now, data.nowTime, t)
		paint(new, data.next, data.nextTime, t)
	end

	return bars
end

return SaltoBars
