-- Tu primer ayudante en pequeño: pica, llena la mochila, va al puesto, vende y vuelve a picar. Sale en MIS
-- ROBOTS cuando aún no tienes ninguno (josemi, 25-12). Es el robot de verdad (Models.miner) con su mochila de
-- verdad (MochilaMinero), delante de una roca de Pradera.
--   local escena = EscenaAyudante.new(marco, "Minibot", 10)   -- marco: Frame que ocupa; 10: monedas de una venta
--   escena.step(dt)       -- cada fotograma, solo con la ventana abierta
--   escena.fit()          -- cuando cambia el tamaño del marco
--   escena.sale(12)       -- otra ganancia para el «+N»
--   escena.destroy()
-- Debajo, tres rótulos (1 PICA, 2 CARGA, 3 VENDE): se enciende el que toca. Con «reducir movimiento», dos
-- posturas quietas que se turnan.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Bag = require(Shared.MochilaMinero)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Talla = require(Shared.Talla)
local EscenaRobot = require(script.Parent.EscenaRobot)
local Theme = require(script.Parent.Theme)
local UiKit = require(script.Parent.UiKit)

local C, A, V, rgb = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local sin, pi = math.sin, math.pi
local COLORS = UiKit.COLORS

local EscenaAyudante = {}

-- El ciclo, en segundos: pica, anda, vende y vuelve.
local DIG, GO, SELL = 4.4, 1.4, 1.8
local AWAY, SOLD = DIG + GO, DIG + GO + SELL
local CYCLE = SOLD + GO
local CHIP_EVERY, CHIP_FLIES, CHIPS = 0.68, 0.5, 6 -- seis trozos llenan la mochila
local CAPACITY = 12

-- La cámara mira hacia +Z: lo que está en +X sale a la izquierda. Roca a la izquierda, puesto a la derecha.
local FOV, WIDE, TALL, DEPTH = 26, 11.6, 5, 1.8 -- lo que tiene que caber, en studs
local SIZE = 3.3 -- alto del robot
local LEAN = 0.5 -- se vuelve un poco a la cámara: se le ve la cara
local ROCK, STALL = V(4.15, 0, -0.9), V(-4.1, 0, 0.5)
local AT_ROCK, AT_STALL = 1.05, -1.35 -- dónde se para el robot
local TO_ROCK, TO_STALL = -pi / 2 + LEAN, pi / 2 - LEAN
local STEPS = { "1 PICA", "2 CARGA", "3 VENDE" }

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function buildStall(parent: Instance)
	local base = C(STALL) * A(0, -0.55, 0)
	local function piece(name, form, size, cf, color, material)
		return Talla.shape(parent, name, form, size, base * cf, color, material)
	end
	local wood, dark, gold = rgb(205, 134, 74), rgb(118, 70, 44), rgb(255, 200, 60)
	piece("Mostrador", "Suave", V(2.5, 1.15, 1.05), C(0, 0.58, 0), wood)
	piece("Tabla", "Bisel", V(2.85, 0.22, 1.4), C(0, 1.24, 0), rgb(255, 226, 160))
	for _, side in { -1, 1 } do
		piece("Poste", "Bisel", V(0.22, 3.2, 0.22), C(side * 1.2, 1.6, 0.55), dark)
	end
	for i = 1, 5 do -- toldo a rayas
		piece("Toldo", "Suave", V(0.58, 0.2, 1.75), C((i - 3) * 0.57, 3.12, -0.15) * A(-0.3, 0, 0), if i % 2 == 1 then rgb(232, 62, 70) else rgb(255, 246, 232))
	end
	piece("Moneda", "Cilindro", V(0.2, 1.05, 1.05), C(0, 3.95, 0.1) * A(0, pi / 2, 0), gold, Enum.Material.Metal)
	piece("Cara", "Cilindro", V(0.26, 0.68, 0.68), C(0, 3.95, 0.1) * A(0, pi / 2, 0), rgb(255, 233, 140))
	return (base * C(0, 1.5, -0.1)).Position -- donde se dejan los minerales
end

function EscenaAyudante.new(frame: GuiObject, id: string, coins: number)
	local field = Fields[1]
	local ore = field.rocks[4] or field.rocks[1] -- cobre: naranja, se ve bien sobre el prado
	local parts = Instance.new("Model")
	parts.Name = "Escena"

	local view = UiKit.new("ViewportFrame", {
		Name = "Vista", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, -38), ZIndex = 2,
		Ambient = rgb(168, 172, 196), LightColor = rgb(255, 246, 226), LightDirection = V(0.5, -1.2, 0.9),
	}, frame)
	local camera = UiKit.new("Camera", { FieldOfView = FOV }, view)
	view.CurrentCamera = camera
	parts.Parent = view

	Talla.shape(parts, "Prado", "Suave", V(13, 0.6, 6), C(0, -0.3, 0.2), field.ground)
	Talla.shape(parts, "Camino", "Bisel", V(5.4, 0.08, 1.7), C(-0.2, 0.03, 0), rgb(214, 172, 116))
	local shadow = Talla.shape(parts, "Sombra", "Cilindro", V(0.05, 2.3, 2), C(0, 0.09, 0) * A(0, 0, pi / 2), rgb(40, 62, 30))
	shadow.Transparency = 0.62
	local rock = Instance.new("Model")
	rock.Name = "Roca"
	local stone = Models.rock(ore, 1, ROCK, 0.72)
	stone.Parent = rock
	rock.PrimaryPart = stone
	rock.Parent = parts
	local rest = rock:GetPivot()
	local counter = buildStall(parts)

	-- La mochila se monta antes: EscenaRobot lee las uniones para saber qué cuelga de qué.
	local model = Models.miner(id)
	local body = model:FindFirstChild("Body", true)
	local joint = nil
	for _, link in if body then body:GetChildren() else {} do
		if link:IsA("Weld") and link.Part1 == body then
			joint = link
		end
	end
	local bag = if joint then Bag.mount(model, body, joint.C0) else nil
	local actor = EscenaRobot.new(model, SIZE)
	model.Parent = parts

	local chips = {}
	for i = 1, 3 do
		chips[i] = Talla.shape(parts, "Trozo", "Cristal", V(0.42, 0.55, 0.42), C(0, -9, 0), ore.color)
	end

	-- «+N» sobre el puesto al vender.
	local gain = UiKit.label(view, { Name = "Venta", Size = UDim2.new(0.34, 0, 0, 34), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.8, 0.34), TextColor3 = COLORS.gold, Visible = false, ZIndex = 4 })
	local pills = {}
	for i, text in STEPS do
		local pill = UiKit.box(frame, { Name = "Paso" .. i, Size = UDim2.new(1 / 3, -10, 0, 26), Position = UDim2.new((i - 1) / 3, 5, 1, -32), ZIndex = 2 }, COLORS.row, 9, true)
		UiKit.label(pill, { Name = "Texto", Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), Text = text, ZIndex = 3 })
		pills[i] = pill
	end

	local scene = {}
	local clock, lit, still = 0, 0, 0

	function scene.sale(value: number)
		gain.Text = "+" .. NumberFormat(math.max(1, math.floor(value)))
	end
	scene.sale(coins)

	-- En un marco estrecho no caben los tres rótulos: se ve solo el que toca, a lo ancho.
	local narrow = false
	local function placePills()
		for i, pill in pills do
			pill.Visible = not narrow or i == math.max(lit, 1)
			pill.Size = if narrow then UDim2.new(1, -10, 0, 26) else UDim2.new(1 / 3, -10, 0, 26)
			pill.Position = if narrow then UDim2.new(0, 5, 1, -32) else UDim2.new((i - 1) / 3, 5, 1, -32)
		end
	end
	-- wide = ancho del marco, si se acaba de decidir.
	function scene.fit(wide: number?)
		if wide and narrow ~= (wide < 280) then
			narrow = wide < 280
			placePills()
		end
		local size = view.AbsoluteSize
		local aspect = if size.X > 1 and size.Y > 1 then size.X / size.Y else 1.6
		local tan = math.tan(math.rad(FOV / 2))
		local distance = math.max(TALL / 2 / tan, WIDE / 2 / (tan * aspect)) + DEPTH
		local focus = V(0, 1.85, 0)
		camera.CFrame = CFrame.lookAt(focus + V(0, 0.24, -1).Unit * distance, focus)
	end
	scene.fit()
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		scene.fit()
	end)

	-- Dónde está la mochila, para que los trozos vayan a ella.
	local function bagAt(ground: CFrame): Vector3
		return (ground * C(0, actor.height * 0.78, 0.34 * SIZE)).Position
	end

	local function draw(t: number, dt: number)
		local x, yaw, stride, drill, joy, load, step = AT_ROCK, TO_ROCK, 0, 0, 0, 0, 1
		if t < DIG then
			drill = math.min(1, t / 0.3, (DIG - t) / 0.25)
			load = math.clamp(math.floor((t - CHIP_FLIES) / CHIP_EVERY) + 1, 0, CHIPS)
			step = if load >= 1 then 2 else 1
		elseif t < AWAY then
			local u = (t - DIG) / GO
			x, yaw = AT_ROCK + (AT_STALL - AT_ROCK) * smooth(u), TO_ROCK + (TO_STALL - TO_ROCK) * smooth(u * 2)
			stride, load, step = sin(t * 13) * math.min(1, u * 6, (1 - u) * 6), CHIPS, 2
		elseif t < SOLD then
			local u = (t - AWAY) / SELL
			x, yaw, step = AT_STALL, TO_STALL, 3
			load = math.clamp(CHIPS - math.floor(u * 2.2 * CHIPS), 0, CHIPS)
			joy = math.sin(math.clamp((u - 0.35) / 0.6, 0, 1) * pi)
		else
			local u = (t - SOLD) / GO
			x, yaw = AT_STALL + (AT_ROCK - AT_STALL) * smooth(u), TO_STALL + (TO_ROCK - TO_STALL) * smooth(u * 2)
			stride = sin(t * 13) * math.min(1, u * 6, (1 - u) * 6)
		end
		local ground = C(x, 0, 0) * A(0, yaw, 0)
		actor:place(ground, { drill = drill, stride = stride, tuck = math.abs(stride) * 0.35, joy = joy }, dt)
		actor:eyes(if joy > 0.05 then "happy" else "on")
		shadow.CFrame = C(x, 0.09, 0) * A(0, 0, pi / 2)
		if bag then
			Bag.refresh(bag, load * CAPACITY / CHIPS, CAPACITY, ore.color, if step == 3 then "entrega" else nil, true, 0)
		end
		-- La roca acusa el golpe.
		rock:PivotTo(rest * C(sin(t * 34) * 0.035 * drill, 0, 0))

		-- Trozos que saltan a la mochila al picar y al mostrador al vender.
		for i, chip in chips do
			local from, to, u = nil, nil, -1
			if t < DIG then
				local beat = math.floor(t / CHIP_EVERY)
				u = (t - beat * CHIP_EVERY) / CHIP_FLIES
				if i == 1 and beat < CHIPS then
					from, to = ROCK + V(-1.15, 1.5, -0.35), bagAt(ground)
				end
			elseif t >= AWAY and t < SOLD then
				u = (t - AWAY - (i - 1) * 0.16) / 0.45
				from, to = bagAt(ground), counter + V((i - 2) * 0.5, 0, 0)
			end
			if from and u >= 0 and (u < 1 or t >= AWAY) then
				local k = math.min(u, 1)
				chip.CFrame = C(from:Lerp(to, k) + V(0, sin(k * pi) * 1.5, 0)) * A(k * 5, i + k * 7, 0)
			else
				chip.CFrame = C(0, -9, 0)
			end
		end
		local shown = t >= AWAY + 0.55 and t < SOLD + 0.5
		gain.Visible = shown
		if shown then
			gain.Position = UDim2.fromScale(0.8, 0.34 - 0.1 * smooth((t - AWAY - 0.55) / 0.5))
		end
		if lit ~= step then
			lit = step
			for i, pill in pills do
				pill.BackgroundColor3 = if i == step then COLORS.orange else COLORS.row
			end
			if narrow then
				placePills()
			end
		end
	end

	function scene.step(dt: number)
		if Theme.reducedMotion() then
			still += dt
			draw(if still % 6 < 3 then CHIP_EVERY * 3.9 else AWAY + SELL * 0.6, 0)
			return
		end
		clock = (clock + math.min(dt, 0.1)) % CYCLE
		draw(clock, math.min(dt, 0.1))
	end
	scene.step(0)

	function scene.destroy()
		view:Destroy()
		for _, pill in pills do
			pill:Destroy()
		end
	end
	return scene
end

return EscenaAyudante
