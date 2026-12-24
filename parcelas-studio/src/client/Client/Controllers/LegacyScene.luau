-- Escena del relevo de La Estirpe. Dura unos 20 s, se puede saltar y se entiende sin leer el menú.
-- Pasa junto al altar (etiqueta "LegacyAltar"), con la cámara fija y dos muñecos de bloques:
--   1. EL RELEVO      el héroe clava el taladro en la roca, se sube las gafas y se lo lanza
--                     al heredero.
--   2. EL MENTOR      el héroe se vuelve de piedra y sube a la peana del altar.
--   3. EL EQUIPAJE    dos columnas: a la izquierda lo que se queda con el mentor (se tacha),
--                     a la derecha lo que se lleva el heredero (se marca), con el robot reliquia.
--   4. LA PIEZA       tarjeta de la pieza forjada para el taladro reliquia.
--   5. LA NUEVA ERA   número de Era, cuánto cambian rocas y menas, y los 2 mutadores.
-- Luego funde a negro, avisa al servidor ("LegacyReady") para reaparecer en la plaza y abre
-- con el nombre del heredero. Abajo hay siempre un rótulo y cinco puntos que marcan el paso.
-- Si no hay altar en el mapa, pasa lo mismo sobre fondo oscuro, sin muñecos.
--   LegacyScene.play(gui, data) -- data = lo que manda LegacyService por "LegacyPassed"
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Legacy = require(Shared.Config.Legacy)
local Miners = require(Shared.Config.Miners)
local Drills = require(Shared.Config.Drills)
local Models = require(Shared.Models)
local Figures = require(Shared.Figures)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB, C = Color3.fromRGB, CFrame.new
local GOLD, SOFT, SKY = RGB(255, 214, 90), RGB(200, 195, 220), RGB(160, 230, 255)
local RED, GREEN, STONE = RGB(255, 120, 110), RGB(120, 230, 130), RGB(150, 148, 160)
local CENTER = Enum.TextXAlignment.Center
local SMOOTH = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local BOUNCE = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local LegacyScene = {}
local playing = false

function LegacyScene.isPlaying()
	return playing
end

local function tween(object, info, goal)
	local t = TweenService:Create(object, info, goal)
	t:Play()
	return t
end

local function pieceText(id, level)
	local piece = Legacy.pieceById[id]
	return string.format(piece.text, piece.value(level))
end

------------------------------------------------------------------ MUÑECOS
local HAND = Figures.HAND
LegacyScene.figure = Figures.build

local function drillModel(parent, cf)
	local m = Instance.new("Model")
	m.Name = "TaladroReliquia"
	local metal = { Material = Enum.Material.Metal }
	local body = Models.box(m, 0.9, 0.9, 0.9, cf, RGB(214, 70, 60))
	Models.box(m, 0.7, 0.4, 0.7, cf * C(0, 0.65, 0), RGB(170, 176, 188), metal)
	Models.box(m, 0.45, 0.4, 0.45, cf * C(0, 1.05, 0), GOLD, metal)
	Models.box(m, 0.2, 0.3, 0.2, cf * C(0, 1.4, 0), RGB(170, 176, 188), metal)
	Models.box(m, 0.3, 0.3, 0.2, cf * C(0, 0, -0.5), SKY, { Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 12
	light.Brightness = 2
	light.Parent = body
	m.PrimaryPart = body
	m.Parent = parent
	return m
end

local function flash(parent, position, color)
	local ring = Instance.new("Part")
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CastShadow = true, false, false, false
	ring.Material = Enum.Material.Neon
	ring.Shape = Enum.PartType.Ball
	ring.Color = color
	ring.Size = Vector3.new(1, 1, 1)
	ring.Transparency = 0.2
	ring.Position = position
	ring.Parent = parent
	tween(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(11, 11, 11), Transparency = 1 })
end

local function nearestAltar()
	local best, bestDistance = nil, math.huge
	local character = player.Character
	local origin = character and character.PrimaryPart and character.PrimaryPart.Position
	for _, altar in CollectionService:GetTagged("LegacyAltar") do
		if altar.PrimaryPart and altar:IsDescendantOf(workspace) then
			local distance = origin and (altar.PrimaryPart.Position - origin).Magnitude or 0
			if distance < bestDistance then
				best, bestDistance = altar, distance
			end
		end
	end
	return best
end

------------------------------------------------------------------ PANTALLA
local function build(gui)
	local root = Ui.make("Frame", gui, { Name = "EscenaRelevo", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 50, Active = true })
	local ui = { root = root }
	-- Franjas de cine
	ui.top = Ui.make("Frame", root, { Size = UDim2.new(1, 0, 0.11, 0), Position = UDim2.fromScale(0, -0.11), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 51 })
	ui.bottom = Ui.make("Frame", root, { Size = UDim2.new(1, 0, 0.19, 0), Position = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 51 })
	ui.step = Ui.text(ui.top, { Size = UDim2.new(0.6, 0, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), TextXAlignment = CENTER, TextColor3 = GOLD, ZIndex = 52 })
	ui.caption = Ui.text(ui.bottom, { Size = UDim2.new(0.84, 0, 0.42, 0), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1), TextXAlignment = CENTER, TextWrapped = true, ZIndex = 52 })
	ui.dots = {}
	for i = 1, 5 do
		local dot = Ui.make("Frame", ui.bottom, { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (i - 3) * 26, 0.74, 0), BackgroundColor3 = RGB(90, 86, 110), BorderSizePixel = 0, ZIndex = 52 })
		Ui.make("UICorner", dot, { CornerRadius = UDim.new(1, 0) })
		ui.dots[i] = dot
	end
	local skip = Ui.make("TextButton", root, { Size = UDim2.fromOffset(120, 36), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -14), BackgroundColor3 = RGB(60, 56, 80), Text = "Saltar ▶", Font = Enum.Font.FredokaOne, TextSize = 18, TextColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 60 })
	Ui.make("UICorner", skip, { CornerRadius = UDim.new(0, 10) })
	ui.skip = skip

	-- Paso 3: dos columnas
	local function column(x, anchorX, titleText, color)
		local frame = Ui.frame(root, { Size = UDim2.fromOffset(330, 292), AnchorPoint = Vector2.new(anchorX, 0.5), Position = UDim2.new(x, 0, 0.47, 0), BackgroundColor3 = COLORS.panel, Visible = false, ZIndex = 53 })
		Ui.scaled(frame)
		Ui.make("UIStroke", frame, { Color = color, Thickness = 3 })
		Ui.text(frame, { Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 8), Text = titleText, TextColor3 = color, TextXAlignment = CENTER, ZIndex = 54 })
		local rows = {}
		for i = 1, 5 do
			local row = Ui.make("Frame", frame, { Size = UDim2.new(1, -20, 0, 42), Position = UDim2.fromOffset(10, 44 + (i - 1) * 48), BackgroundColor3 = COLORS.row, BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 54 })
			Ui.make("UICorner", row, { CornerRadius = UDim.new(0, 8) })
			rows[i] = {
				frame = row,
				mark = Ui.text(row, { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(6, 6), TextXAlignment = CENTER, TextColor3 = color, TextTransparency = 1, ZIndex = 55 }),
				-- Lo que se pierde se marca con la X del pack (antes el texto «✕»).
				cross = Ui.icon(row, "close", { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(6, 6), Visible = false, ZIndex = 56 }),
				label = Ui.text(row, { Size = UDim2.new(1, -48, 0, 26), Position = UDim2.fromOffset(42, 8), TextTransparency = 1, ZIndex = 55 }),
				line = Ui.make("Frame", row, { Size = UDim2.new(0, 0, 0, 3), Position = UDim2.new(0, 42, 0.5, 0), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 56 }),
			}
		end
		return frame, rows
	end
	ui.lostFrame, ui.lostRows = column(0.04, 0, "SE QUEDA CON EL MENTOR", RED)
	ui.keptFrame, ui.keptRows = column(0.96, 1, "SE LO LLEVA EL HEREDERO", GREEN)

	-- Pasos 4 y 5: tarjeta central
	local cardFrame = Ui.frame(root, { Size = UDim2.fromOffset(560, 230), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), BackgroundColor3 = COLORS.panel, Visible = false, ZIndex = 53 })
	Ui.scaled(cardFrame)
	ui.card = cardFrame
	ui.cardStroke = Ui.make("UIStroke", cardFrame, { Color = GOLD, Thickness = 3 })
	ui.cardSmall = Ui.text(cardFrame, { Size = UDim2.new(1, -30, 0, 24), Position = UDim2.fromOffset(15, 12), TextXAlignment = CENTER, TextColor3 = SOFT, ZIndex = 54 })
	ui.cardBig = Ui.text(cardFrame, { Size = UDim2.new(1, -30, 0, 58), Position = UDim2.fromOffset(15, 40), TextXAlignment = CENTER, TextColor3 = GOLD, ZIndex = 54 })
	ui.cardLines = {}
	for i = 1, 3 do
		-- Hasta dos renglones por línea: el texto más largo de piezas y mutadores cabe entero.
		local line = Ui.text(cardFrame, { Size = UDim2.new(1, -30, 0, 36), Position = UDim2.fromOffset(15, 104 + (i - 1) * 40), TextXAlignment = CENTER, TextScaled = true, TextWrapped = true, ZIndex = 54 })
		Ui.make("UITextSizeConstraint", line, { MinTextSize = 12, MaxTextSize = 19 })
		ui.cardLines[i] = line
	end

	-- Final: nombre del heredero sobre negro
	ui.finalBig = Ui.text(root, { Size = UDim2.new(0.8, 0, 0, 70), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), TextXAlignment = CENTER, TextColor3 = GOLD, TextTransparency = 1, ZIndex = 58 })
	ui.finalSmall = Ui.text(root, { Size = UDim2.new(0.8, 0, 0, 34), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), TextXAlignment = CENTER, TextColor3 = SOFT, TextTransparency = 1, ZIndex = 58 })
	return ui
end

------------------------------------------------------------------ ESCENA
function LegacyScene.play(gui, data)
	if playing then
		return
	end
	playing = true
	player:SetAttribute("Cinematic", true) -- otras pantallas (habilidades…) se esconden solas mientras dura
	local ui = build(gui)
	-- Nada más tapa la escena: se apagan las demás pantallas y los rótulos del mundo, y al
	-- terminar (también al saltar o si algo falla) cada uno vuelve a como estaba.
	local hidden, shown = {}, {}
	local watchers = {}
	-- Las pantallas que se encienden a mitad (otras pantallas, o una que su código vuelve a
	-- encender, como la del botón de habilidad) se apagan al momento.
	local function mute(other)
		if not other:IsA("ScreenGui") or other == gui then
			return
		end
		if other.Enabled then
			hidden[other] = true
			other.Enabled = false
		end
		table.insert(watchers, other:GetPropertyChangedSignal("Enabled"):Connect(function()
			if other.Enabled then
				hidden[other] = true
				other.Enabled = false
			end
		end))
	end
	for _, other in player.PlayerGui:GetChildren() do
		mute(other)
	end
	table.insert(watchers, player.PlayerGui.ChildAdded:Connect(mute))
	-- En la propia pantalla del altar, lo que aparezca a mitad (fuera de la escena) también se esconde.
	table.insert(watchers, gui.ChildAdded:Connect(function(object)
		task.defer(function()
			if object:IsA("GuiObject") and object.Visible and object.Name ~= "EscenaRelevo" and object.Parent == gui then
				shown[object] = true
				object.Visible = false
			end
		end)
	end))
	local function hideLabel(label)
		if label:IsA("BillboardGui") and label.Enabled then
			hidden[label] = true
			label.Enabled = false
		end
	end
	for _, label in workspace:GetDescendants() do
		hideLabel(label)
	end
	-- Los rótulos que salgan durante la escena (estatua, jugador que reaparece) también se apagan.
	local added = workspace.DescendantAdded:Connect(function(object)
		task.defer(hideLabel, object) -- cuando ya tiene puestas sus propiedades
	end)
	-- Tu personaje no se ve mientras dura: los protagonistas son los dos muñecos.
	local ghosts = {}
	local function ghost(object)
		if object:IsA("BasePart") or object:IsA("Decal") then
			ghosts[object] = true
			object.LocalTransparencyModifier = 1
		end
	end
	local function ghostCharacter(character)
		for _, object in character:GetDescendants() do
			ghost(object)
		end
	end
	if player.Character then
		ghostCharacter(player.Character)
	end
	local respawned = player.CharacterAdded:Connect(function(character)
		ghostCharacter(character)
	end)
	local ghostAdded = RunService.RenderStepped:Connect(function()
		-- Los accesorios y la ropa llegan poco a poco y el motor reajusta el modificador: se mantiene a 1.
		for object in ghosts do
			if object.Parent then
				object.LocalTransparencyModifier = 1
			end
		end
		local character = player.Character
		if character then
			for _, object in character:GetDescendants() do
				if not ghosts[object] then
					ghost(object)
				end
			end
		end
	end)
	local function restore()
		added:Disconnect()
		respawned:Disconnect()
		ghostAdded:Disconnect()
		for _, watcher in watchers do
			watcher:Disconnect()
		end
		for object in shown do
			if object.Parent then
				object.Visible = true
			end
		end
		for object in hidden do
			if object.Parent then
				object.Enabled = true
			end
		end
		hidden = {}
		for object in ghosts do
			if object.Parent then
				object.LocalTransparencyModifier = 0
			end
		end
		ghosts = {}
	end
	local stage = Instance.new("Folder")
	stage.Name = "EscenaRelevo"
	stage.Parent = workspace
	local camera = workspace.CurrentCamera
	local skipped = false
	local connection = nil
	ui.skip.Activated:Connect(function()
		skipped = true
	end)

	-- Espera que se corta al saltar. Devuelve false si hay que dejar la escena.
	local function pause(seconds)
		local left = seconds
		while left > 0 and not skipped do
			left -= task.wait()
		end
		return not skipped
	end
	local function step(index, name, caption)
		for i, dot in ui.dots do
			tween(dot, SMOOTH, { BackgroundColor3 = i == index and GOLD or (i < index and RGB(170, 150, 90) or RGB(90, 86, 110)), Size = i == index and UDim2.fromOffset(20, 20) or UDim2.fromOffset(14, 14) })
		end
		ui.step.Text = string.format("%d de 5 · %s", index, name)
		ui.caption.TextTransparency = 1
		ui.caption.Text = caption
		tween(ui.caption, SMOOTH, { TextTransparency = 0 })
	end
	local function showCard(small, big, lines, color)
		ui.cardSmall.Text, ui.cardBig.Text = small, big
		ui.cardBig.TextColor3, ui.cardStroke.Color = color, color
		for i, label in ui.cardLines do
			label.Text = lines[i] and lines[i][1] or ""
			label.TextColor3 = lines[i] and lines[i][2] or Color3.new(1, 1, 1)
		end
		ui.card.Visible = true
		ui.card.Position = UDim2.fromScale(0.5, 0.52)
		tween(ui.card, BOUNCE, { Position = UDim2.fromScale(0.5, 0.45) })
	end

	local altar = nearestAltar()
	local top = altar and altar.PrimaryPart
	local hero, heir, drill, statue
	local heroCF, heirCF

	local ok, problem = pcall(function()
		-- Entrada: franjas y cámara
		tween(ui.top, SMOOTH, { Position = UDim2.fromScale(0, 0) })
		tween(ui.bottom, SMOOTH, { Position = UDim2.fromScale(0, 0.81) })
		if top then
			local base = top.CFrame * C(0, -1.5, 0) -- suelo, en el centro del altar
			local heroPos, heirPos = (base * C(-3, 0, -6.5)).Position, (base * C(3, 0, -6.5)).Position
			heroCF, heirCF = CFrame.lookAt(heroPos, heirPos), CFrame.lookAt(heirPos, heroPos)
			hero = LegacyScene.figure(stage, heroCF, { RGB(240, 130, 50), RGB(255, 200, 50), RGB(255, 205, 160) }, nil, true)
			heir = LegacyScene.figure(stage, heirCF, { RGB(70, 150, 240), RGB(240, 240, 250), RGB(255, 215, 175) })
			heir:ScaleTo(0.85)
			heir:PivotTo(heir:GetPivot() + Vector3.new(0, -0.4, 0)) -- al encoger, vuelve a pisar el suelo
			drill = drillModel(stage, heroCF * HAND * C(0, 0.6, 0))
			camera.CameraType = Enum.CameraType.Scriptable
			-- Cámara delante del altar (por -Z), a unos 13 studs de los muñecos. Si una roca o una pared
			-- del mapa se mete entre el foco y la cámara, la cámara se acerca hasta justo antes.
			local focus = (base * C(0, 2.8, -5)).Position
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = { stage, altar, player.Character }
			local function clear(position)
				local hit = workspace:Raycast(focus, position - focus, rayParams)
				if not hit then
					return position
				end
				local distance = math.max(hit.Distance - 1.2, 5)
				return focus + (position - focus).Unit * distance
			end
			camera.CFrame = CFrame.lookAt(clear((base * C(-6, 6.5, -22)).Position), focus)
			tween(camera, TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = CFrame.lookAt(clear((base * C(0, 4.5, -19.5)).Position), focus) })
		else
			tween(ui.root, SMOOTH, { BackgroundTransparency = 0.15 })
		end

		-- 1. El relevo: clava el taladro, se sube las gafas y lo lanza al heredero
		step(1, "EL RELEVO", string.format("%s clava su taladro en la roca: hasta aquí ha llegado.", data.from))
		local function glide(model, from, to, duration, arc, spins)
			local elapsed = 0
			connection = RunService.RenderStepped:Connect(function(dt)
				elapsed = math.min(elapsed + dt, duration)
				local a = elapsed / duration
				local eased = a * a * (3 - 2 * a)
				local position = from.Position:Lerp(to.Position, eased) + Vector3.new(0, math.sin(a * math.pi) * arc, 0)
				model:PivotTo(CFrame.new(position) * to.Rotation * CFrame.Angles(0, a * math.pi * 2 * spins, 0))
			end)
			local finished = pause(duration)
			connection:Disconnect()
			connection = nil
			if finished then
				model:PivotTo(to)
			end
			return finished
		end
		local raised, planted, caught
		if drill then
			raised = heroCF * HAND * C(0, 0.6, 0)
			planted = heroCF * C(0, 1.9, -1.9) * CFrame.Angles(math.pi, 0, 0) -- punta abajo, delante de los pies
			caught = heirCF * C(0.9, 4.2, 0)
			if not pause(0.6) then
				return
			end
			if not glide(drill, raised, planted, 0.45, 0, 0) then
				return
			end
			flash(stage, (heroCF * C(0, 0.3, -1.9)).Position, RGB(255, 190, 120))
		end
		if not pause(0.8) then
			return
		end
		ui.caption.Text = string.format("%s se sube las gafas y mira a %s.", data.from, data.to)
		if hero then
			for _, part in hero:GetDescendants() do
				if part:IsA("BasePart") and part:GetAttribute("Gafas") then
					tween(part, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = part.CFrame + Vector3.new(0, 0.62, 0) })
				end
			end
		end
		if not pause(1.1) then
			return
		end
		ui.caption.Text = string.format("«Ahora es tuyo, %s. Llega más hondo que yo.»", data.to)
		if drill then
			if not glide(drill, planted, caught, 1.2, 4, 2) then
				return
			end
			flash(stage, caught.Position, GOLD)
		end
		if not pause(0.85) then
			return
		end

		-- 2. El mentor
		step(2, "EL MENTOR", string.format("%s se queda en la plaza como tu mentor. Su nombre entra en tu linaje.", data.from))
		if hero then
			for _, part in hero:GetDescendants() do
				if part:IsA("BasePart") then
					part.Material = Enum.Material.Slate
					tween(part, TweenInfo.new(0.9), { Color = STONE })
				end
			end
			if not pause(0.9) then
				return
			end
			local spot = altar:GetAttribute("MentorCF")
			if typeof(spot) == "CFrame" then
				local value = Instance.new("CFrameValue")
				value.Value = hero:GetPivot()
				value.Changed:Connect(function(cf)
					hero:PivotTo(cf)
				end)
				local offset = hero:GetPivot():ToObjectSpace(heroCF):Inverse() -- del pie al pivote
				tween(value, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Value = spot * offset })
				statue = value
			end
		end
		if not pause(1.6) then
			return
		end

		-- 3. El equipaje
		step(3, "EL EQUIPAJE", string.format("%s empieza de cero, pero no con las manos vacías.", data.to))
		local lost, kept = data.lost or {}, data.kept or {}
		local drillDef = Drills[lost.drill or 1]
		local lostTexts = {
			NumberFormat(lost.coins or 0) .. " monedas",
			drillDef and drillDef.name or "Tu taladro",
			string.format("Las %d zonas abiertas", lost.zones or 1),
			"Mejoras, misiones y mina",
			string.format("%d robots", math.max(0, (lost.robots or 0) - (data.relic and 1 or 0))),
		}
		local relicDef = data.relic and Miners.byId[data.relic]
		local keptTexts = {
			string.format("Nivel %d de jugador", kept.level or 1),
			string.format("Robodéx (%d) y pases", kept.dex or 0),
			string.format("%d vales y %s tuercas", kept.tickets or 0, NumberFormat(kept.tuercas or 0)),
			"Todo lo comprado con Robux",
			relicDef and string.format("Reliquia: %s%s", relicDef.name, (data.relicLevel or 0) > 0 and (" +" .. data.relicLevel) or "") or "Sin robot reliquia",
		}
		ui.lostFrame.Visible, ui.keptFrame.Visible = true, true
		for i = 1, 5 do
			local l, k = ui.lostRows[i], ui.keptRows[i]
			l.label.Text, l.mark.Text = lostTexts[i], ""
			l.cross.Visible = false
			k.label.Text, k.mark.Text = keptTexts[i], "✓"
			tween(l.frame, SMOOTH, { BackgroundTransparency = 0 })
			tween(l.label, SMOOTH, { TextTransparency = 0 })
			if not pause(0.18) then
				return
			end
			l.cross.Visible = true -- la X aparece al tachar la línea
			tween(l.line, SMOOTH, { Size = UDim2.new(1, -52, 0, 3) })
			tween(l.label, TweenInfo.new(0.6), { TextTransparency = 0.5 })
			tween(k.frame, SMOOTH, { BackgroundTransparency = 0 })
			tween(k.label, SMOOTH, { TextTransparency = 0 })
			tween(k.mark, BOUNCE, { TextTransparency = 0 })
			if i == 5 and relicDef then
				k.label.TextColor3 = GOLD
			end
			if not pause(0.27) then
				return
			end
		end
		if not pause(1.75) then
			return
		end
		ui.lostFrame.Visible, ui.keptFrame.Visible = false, false

		-- 4. La pieza
		local piece = Legacy.pieceById[data.piece]
		step(4, "LA PIEZA", "El taladro reliquia gana una pieza. Las piezas no se pierden nunca.")
		showCard(data.pieceLevel > 1 and ("Pieza mejorada · nivel " .. data.pieceLevel) or "Pieza nueva del taladro reliquia", piece.name,
			{ { pieceText(data.piece, data.pieceLevel), SKY } }, GOLD)
		if drill then
			flash(stage, drill:GetPivot().Position, SKY)
		end
		if not pause(2.5) then
			return
		end

		-- 5. La nueva Era
		local trait = Legacy.traitById[data.trait]
		step(5, "LA NUEVA ERA", "El mundo cambia: rocas más duras, menas más valiosas y reglas nuevas.")
		local lines = {
			{ string.format("Tus golpes rinden un %d %% menos · las menas valen un %d %% más",
				math.floor(100 - 100 / (1 + Legacy.ERA_HARDNESS * data.era) + 0.5), math.floor(Legacy.ERA_VALUE * data.era * 100 + 0.5)), Color3.new(1, 1, 1) },
		}
		for _, id in data.mutators do
			local mutator = Legacy.mutatorById[id]
			if mutator then
				table.insert(lines, { mutator.name .. ": " .. mutator.text, RGB(255, 190, 140) })
			end
		end
		showCard(trait and string.format("%s · %s", data.to, trait.name) or data.to, "ERA " .. data.era, lines, RGB(255, 170, 120))
		pause(3.0)
	end)
	if not ok then
		warn("[LegacyScene]", problem)
	end
	if connection then
		connection:Disconnect()
	end

	-- Fundido a negro, reaparecer y abrir con el heredero
	local endOk, endProblem = pcall(function()
		tween(ui.root, TweenInfo.new(0.4), { BackgroundTransparency = 0 })
		task.wait(0.4)
		ui.card.Visible, ui.lostFrame.Visible, ui.keptFrame.Visible, ui.skip.Visible = false, false, false, false
		ui.top.Visible, ui.bottom.Visible = false, false
		if statue then
			statue:Destroy()
		end
		stage:Destroy()
		local ready = ReplicatedStorage.Remotes:FindFirstChild("LegacyReady")
		if ready then
			local spawned = false
			local wait = player.CharacterAdded:Connect(function()
				spawned = true
			end)
			ready:FireServer()
			local left = 4
			while not spawned and left > 0 do
				left -= task.wait()
			end
			wait:Disconnect()
		end
		camera.CameraType = Enum.CameraType.Custom
		ui.finalBig.Text = data.to
		ui.finalSmall.Text = string.format("Generación %d · Era %d", data.gen or (data.era + 1), data.era)
		tween(ui.finalBig, SMOOTH, { TextTransparency = 0 })
		tween(ui.finalSmall, SMOOTH, { TextTransparency = 0 })
		task.wait(1.3)
		tween(ui.finalBig, SMOOTH, { TextTransparency = 1 })
		tween(ui.finalSmall, SMOOTH, { TextTransparency = 1 })
		tween(ui.root, TweenInfo.new(0.8), { BackgroundTransparency = 1 })
		task.wait(0.8)
	end)
	if not endOk then
		warn("[LegacyScene]", endProblem)
		camera.CameraType = Enum.CameraType.Custom
	end
	ui.root:Destroy()
	restore()
	player:SetAttribute("Cinematic", nil)
	playing = false
end

return LegacyScene
