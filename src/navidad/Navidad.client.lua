-- Navidad en tu pantalla: nieve que cae, hierba nevada, luces que cambian y la misión de copos (la música es de MusicController).
-- No crea suelo nuevo: repinta las piezas que ya hay y guarda su color para devolverlo al apagarse.
-- Lo enciende el servidor con el atributo NavidadActiva de ReplicatedStorage.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Navidad)
local Controllers = script.Parent:WaitForChild("Client"):WaitForChild("Controllers")
local Ui = require(Controllers:WaitForChild("Ui"))
local SoundController = require(Controllers:WaitForChild("SoundController"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local CENTER = Enum.TextXAlignment.Center
local active = false

------------------------------------------------------------------ MAPA NEVADO
local originals = {} -- [pieza] = color de siempre (claves fuertes: con débiles se perdían y la nieve no se quitaba)
workspace:WaitForChild("Map").DescendantRemoving:Connect(function(part)
	originals[part] = nil
end)
local mapConnection
local pass = 0

local function snowColor(part)
	if part.Material == Enum.Material.Neon or part.Transparency > 0.5 or part.Name == "Sign" then
		return nil
	end
	local color = part.Color
	local hue, saturation, value = color:ToHSV()
	local green = hue > 0.16 and hue < 0.47 and saturation > 0.15
	if part.Name == "Ground" or part.Name == "Tile" then
		if part:FindFirstAncestor("Volcán Burbujeante") then
			return nil -- en el volcán no cuaja
		end
		return color:Lerp(Config.SNOW, green and 0.78 or 0.4)
	elseif green and saturation < 0.62 and value > 0.2 and not part:FindFirstAncestor("Rocks") then
		return color:Lerp(Config.SNOW, 0.6) -- copas, matas y bordes de hierba
	end
	return nil
end

local function paint(part)
	if part:IsA("BasePart") and not originals[part] then
		local color = snowColor(part)
		if color then
			originals[part] = part.Color
			part.Color = color
		end
	end
end

local function snowMap(on)
	pass += 1
	local mine = pass
	if mapConnection then
		mapConnection:Disconnect()
		mapConnection = nil
	end
	local map = workspace:WaitForChild("Map")
	if on then
		mapConnection = map.DescendantAdded:Connect(paint) -- lo que llega con el streaming
		for i, part in map:GetDescendants() do
			if i % 1500 == 0 then -- a trozos, para no dar un tirón
				task.wait()
				if pass ~= mine then
					return
				end
			end
			paint(part)
		end
	else
		local n = 0
		local list = originals
		originals = {}
		for part, color in list do
			part.Color = color
			n += 1
			if n % 1500 == 0 then
				task.wait()
			end
		end
	end
end

------------------------------------------------------------------ NIEVE QUE CAE, TONO Y LUCES
local snow, tone

local function startSnow()
	snow = Instance.new("Part")
	snow.Name = "NieveNavidad"
	snow.Anchored, snow.CanCollide, snow.CanQuery, snow.CanTouch, snow.CastShadow = true, false, false, false, false
	snow.Transparency = 1
	snow.Size = Vector3.new(100, 1, 100)
	local flakes = Instance.new("ParticleEmitter")
	flakes.Name = "Copos"
	flakes.EmissionDirection = Enum.NormalId.Bottom
	flakes.Color = ColorSequence.new(WHITE)
	flakes.Size = NumberSequence.new(0.42)
	flakes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
	flakes.Lifetime = NumberRange.new(4.5, 6)
	flakes.Speed = NumberRange.new(6, 9)
	flakes.SpreadAngle = Vector2.new(12, 12)
	flakes.Parent = snow
	snow.Parent = workspace
	tone = Instance.new("ColorCorrectionEffect")
	tone.Name = "TonoNavidad"
	tone.TintColor = RGB(242, 247, 255)
	tone.Parent = Lighting
end

task.spawn(function()
	local turn = 0
	while true do
		task.wait(0.15)
		if active and snow then
			local camera = workspace.CurrentCamera.CFrame
			local ahead = camera.LookVector * Vector3.new(1, 0, 1) * 22
			snow.CFrame = CFrame.new(camera.Position + ahead + Vector3.new(0, 26, 0))
			local y = camera.Position.Y
			local calm = Ui.reducedMotion() and 0.3 or 1 -- con movimiento reducido cae muy poca
			local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
			snow.Copos.Enabled = y > -80 and y < 260 -- no nieva en el espacio de los mechas
			snow.Copos.Rate = (touch and 26 or 60) * calm
			turn += 0.15
			if turn >= 1.4 and not Ui.reducedMotion() then -- cambio lento: nada de parpadeos
				turn = 0
				for _, bulb in CollectionService:GetTagged("LuzNavidad") do
					if (bulb.Position - camera.Position).Magnitude < 170 then
						local index = ((bulb:GetAttribute("Luz") or 0) + 1) % #Config.LIGHTS
						bulb:SetAttribute("Luz", index)
						bulb.Color = Config.LIGHTS[index + 1]
					end
				end
			end
		end
	end
end)

------------------------------------------------------------------ NIEVE EN EL HUD
local CAPPED = { Taladros = true, Robots = true, Mina = true, Mochila = true, Tienda = true, ["Mis robots"] = true, Misiones = true }

local function cap(object)
	if object:FindFirstChild("NieveHud") then
		return
	end
	local holder = Ui.make("Frame", object, { Name = "NieveHud", Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, -5), BackgroundTransparency = 1, ZIndex = 4 })
	for _, p in { { 0.04, 0.92, 8 }, { 0.1, 0.2, 13 }, { 0.46, 0.14, 11 }, { 0.74, 0.17, 14 } } do -- capa y tres goterones
		local bit = Ui.make("Frame", holder, { Position = UDim2.fromScale(p[1], 0), Size = UDim2.new(p[2], 0, 0, p[3]), BackgroundColor3 = RGB(244, 249, 255), BorderSizePixel = 0, ZIndex = 4 })
		Ui.make("UICorner", bit, { CornerRadius = UDim.new(1, 0) })
	end
end

local function clearCaps(except)
	for _, d in playerGui:GetDescendants() do
		if d.Name == "NieveHud" and d.Parent ~= except then
			d:Destroy()
		end
	end
end

-- El HUD nuevo marca con el atributo RemateNieve el único sitio que lleva nieve (banda de recursos).
local function snowSpot()
	local hud = playerGui:FindFirstChild("DrillverseHUD")
	for _, d in hud and hud:GetDescendants() or {} do
		if d:GetAttribute("RemateNieve") == true then
			return d
		end
	end
	return nil
end

local function snowHud(on)
	if not on then
		clearCaps()
		return
	end
	local spot = snowSpot()
	if spot then
		clearCaps(spot)
		cap(spot)
		return
	end
	for _, d in playerGui:GetDescendants() do -- HUD anterior, sin esa marca: botones y recursos
		if d:IsA("TextButton") then
			local label = d:FindFirstChildOfClass("TextLabel")
			if label and CAPPED[label.Text] and d.AbsoluteSize.Y > 30 and d.AbsoluteSize.X < 140 then
				cap(d)
			end
		elseif d:IsA("Frame") and d.Size == UDim2.fromOffset(212, 48) and d:FindFirstChild("Icon") then -- monedas y mochila
			cap(d)
		end
	end
end

------------------------------------------------------------------ MISIÓN DE COPOS
local folder = ReplicatedStorage:WaitForChild("Navidad")
local state
local gui = Ui.make("ScreenGui", nil, { Name = "DrillverseNavidad", ResetOnSpawn = false, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })

-- Pastilla a la izquierda del nivel: cuántos copos llevas y cuántos pide el siguiente premio.
local pillHolder = Ui.make("Frame", gui, { Size = UDim2.fromOffset(112, 46), AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, Visible = false })
Ui.scaled(pillHolder)
local panel
local pill, pillLabel = Ui.button(pillHolder, { Name = "Copos", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Config.RED }, nil, function()
	SoundController.play("click")
	local open = not panel.Visible
	if open then -- una sola ventana grande a la vez
		for _, other in CollectionService:GetTagged("PanelGrande") do
			if other ~= panel and other:IsDescendantOf(playerGui) then
				other.Visible = false
			end
		end
	end
	panel.Visible = open
end)
pillLabel.Size, pillLabel.Position = UDim2.new(1, -14, 1, -20), UDim2.fromOffset(7, 8)

local levelBox -- panel de Nivel (QuestController): en móvil está más arriba que en PC
local function place() -- pegada a ese panel (150 de ancho y 14 de margen) a cualquier escala
	local y = levelBox and levelBox.Position.Y or UDim.new(0.5, -82)
	pillHolder.Position = UDim2.new(UDim.new(1, -14 - math.ceil(150 * pillHolder.UIScale.Scale) - 10), y)
end
local function findLevel()
	local quests = not levelBox and playerGui:FindFirstChild("DrillverseMisiones")
	for _, frame in quests and quests:GetChildren() or {} do
		if frame:IsA("Frame") and frame.Size == UDim2.fromOffset(150, 46) then
			levelBox = frame
			frame:GetPropertyChangedSignal("Position"):Connect(place)
			place()
		end
	end
end
place()
pillHolder.UIScale:GetPropertyChangedSignal("Scale"):Connect(place)

panel = Ui.frame(gui, { Name = "PanelNavidad", Size = UDim2.fromOffset(460, 400), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54), BackgroundColor3 = Ui.COLORS.panel, Visible = false, Active = true })
Ui.make("UICorner", panel, { CornerRadius = UDim.new(0, 14) })
panel:FindFirstChildOfClass("UIStroke").LineJoinMode = Enum.LineJoinMode.Round
Ui.scaled(panel)
panel:AddTag("PanelGrande")
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	player:SetAttribute("OpenPanel", panel.Visible and "Navidad" or nil)
end)
local header = Ui.make("Frame", panel, { Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = Config.RED, BorderSizePixel = 0 })
Ui.make("UICorner", header, { CornerRadius = UDim.new(0, 14) })
Ui.text(header, { Size = UDim2.new(1, -80, 1, -16), Position = UDim2.fromOffset(16, 8), Text = "❄ Copos de Navidad" })
local _, closeLabel = Ui.button(header, { Name = "Cerrar", Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -45, 0, 6), BackgroundColor3 = RGB(120, 24, 32) }, nil, function()
	SoundController.play("click")
	panel.Visible = false
end)
closeLabel.Text = "X"
local total = Ui.text(panel, { Size = UDim2.new(1, -28, 0, 26), Position = UDim2.fromOffset(14, 58), TextColor3 = Config.GOLD })
local help = Ui.text(panel, { Size = UDim2.new(1, -28, 0, 38), Position = UDim2.fromOffset(14, 86), TextWrapped = true, TextScaled = false, TextSize = 16, TextStrokeTransparency = 1 })

local rows = {}
for i, prize in Config.REWARDS do
	local row = Ui.frame(panel, { Size = UDim2.new(1, -28, 0, 56), Position = UDim2.fromOffset(14, 132 + (i - 1) * 64), BackgroundColor3 = Ui.COLORS.row })
	Ui.make("UICorner", row, { CornerRadius = UDim.new(0, 10) })
	Ui.text(row, { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(9, 10), Text = prize.icon, TextXAlignment = CENTER, TextStrokeTransparency = 1 })
	Ui.text(row, { Size = UDim2.new(1, -180, 0, 23), Position = UDim2.fromOffset(54, 6), Text = prize.text })
	local back = Ui.make("Frame", row, { Size = UDim2.new(1, -180, 0, 10), Position = UDim2.fromOffset(54, 36), BackgroundColor3 = Ui.COLORS.ink, BorderSizePixel = 0 })
	Ui.make("UICorner", back, { CornerRadius = UDim.new(1, 0) })
	local bar = Ui.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = RGB(150, 214, 255), BorderSizePixel = 0 })
	Ui.make("UICorner", bar, { CornerRadius = UDim.new(1, 0) })
	local count = Ui.text(row, { Size = UDim2.fromOffset(106, 24), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), TextXAlignment = CENTER })
	local key = prize.hat and "hat" or prize.trail and "trail" or nil
	local toggle, toggleLabel
	if key then -- lo ganado para siempre se puede poner y quitar
		toggle, toggleLabel = Ui.button(row, { Size = UDim2.fromOffset(106, 40), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), BackgroundColor3 = Ui.COLORS.green, Visible = false }, nil, function()
			SoundController.play("click")
			local new = folder.Pedir:InvokeServer(key)
			if new then
				state = new
				rows.render()
			end
		end)
	end
	rows[i] = { bar = bar, count = count, toggle = toggle, toggleLabel = toggleLabel, key = key }
end

function rows.render()
	if not state then
		return
	end
	local nextPrize = Config.REWARDS[state.claimed + 1]
	local owns = state.hat or state.trail
	pillHolder.Visible = active or owns == true -- al acabar el evento queda para poner y quitar lo ganado
	pillLabel.Text = not active and "❄ Navidad" or nextPrize and string.format("❄ %d / %d", state.flakes, nextPrize.flakes) or "❄ " .. state.flakes
	total.Text = active and string.format("Tienes %d copos  ·  hasta el %s", state.flakes, Config.FINISH_TEXT) or "El evento ha terminado"
	help.Text = active and string.format("Las rocas con regalos dan copos, y también 1 cada %d rocas. Los premios llegan solos.", Config.ROCKS_PER_FLAKE) or "Lo que ganaste es tuyo: póntelo cuando quieras."
	for i, prize in Config.REWARDS do
		local row = rows[i]
		local done = state.claimed >= i
		local owned = row.key and state[row.key]
		row.bar.Size = UDim2.fromScale(done and 1 or math.clamp(state.flakes / prize.flakes, 0, 1), 1)
		row.count.Text = done and "¡Tuyo!" or string.format("%d / %d", math.min(state.flakes, prize.flakes), prize.flakes)
		row.count.Visible = not owned
		if row.toggle then
			row.toggle.Visible = owned == true
			row.toggleLabel.Text = state[row.key .. "On"] and "Quitar" or "Poner"
		end
	end
end
gui.Parent = playerGui

folder:WaitForChild("Estado").OnClientEvent:Connect(function(new)
	state = new
	rows.render()
end)
task.spawn(function()
	local first = folder:WaitForChild("Pedir"):InvokeServer("load")
	state = state or first
	rows.render()
end)

------------------------------------------------------------------ ENCENDER Y APAGAR
local function refresh()
	local on = ReplicatedStorage:GetAttribute("NavidadActiva") == true
	if on == active then
		return
	end
	active = on
	if on then
		startSnow()
	else
		for _, object in { snow, tone } do
			object:Destroy()
		end
		snow, tone = nil, nil
		panel.Visible = false
	end
	rows.render()
	snowHud(on)
	task.spawn(snowMap, on)
end

ReplicatedStorage:GetAttributeChangedSignal("NavidadActiva"):Connect(refresh)
refresh()
-- La interfaz se termina de montar un poco después: se repasa al principio.
for _ = 1, 8 do
	findLevel()
	task.wait(3)
	if active then
		snowHud(true)
	end
end
