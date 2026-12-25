-- Prisma de la Suerte en pantalla (reglas en Config/LuckyBlock; el servidor, LuckyService, decide
-- cuándo sale y qué da). Aquí solo se dibuja:
--   * el Prisma: su modelo (PrismaModel, que mueve PrismaVisual) sobre la roca del servidor y un «¡Rómpelo!» encima del
--     tuyo. Pierde cantoneras y luz con cada etapa y se aclara si te tapa la cámara;
--   * la tabla de premios con su probabilidad real (la misma con la que tira el servidor), cada
--     cuántas rocas sale y cuánto falta para el seguro;
--   * los premios de tiempo activos (Lluvia de minerales, Taladro turbo, Robots a tope) con lo
--     que les queda. Solo bajan mientras juegas.
-- La tarjeta del premio la enseña RevealController (Reveal con kind = "lucky").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LuckyBlock = require(Shared.Config.LuckyBlock)
local PrismaModel = require(Shared.PrismaModel)
local Minerals = require(Shared.Config.Minerals)
local IconosTexto = require(Shared.IconosTexto)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)
local HudLayout = require(script.Parent.HudLayout)
local PrismaVisual = require(script.Parent.PrismaVisual)
local RockFeel = require(script.Parent.RockFeel)
local RockWear = require(Shared.RockWear)
local RockWearController = require(script.Parent.RockWearController)
local SoundController = require(script.Parent.SoundController)

local COLORS = UiKit.COLORS
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local player = Players.LocalPlayer

local SuerteController = {}
local state = nil
local window, rowsFrame, oneInLabel, setPity
local strip, chips = nil, {}
local boostsLeft, boostsAt = {}, 0
local blocks = {} -- [bloque] = { sign, rig, ground, mine }

local function percent(chance)
	local text = string.format("%.2f", chance * 100):gsub("0+$", ""):gsub("%.$", "")
	return text .. " %"
end

------------------------------------------------------------------ TABLA
local function render()
	if not window or not state then
		return
	end
	for _, child in rowsFrame:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local lucky = state.lucky or {}
	local odds = LuckyBlock.odds(state, state.zones or 1)
	for i, row in odds do
		local prize = row.prize
		local tier = Minerals.RARITY[prize.rarity] or Minerals.RARITY[1]
		local box = UiKit.box(rowsFrame, { Size = UDim2.new(1, -8, 0, 44), LayoutOrder = i }, COLORS.row, 10)
		Ui.icon(box, IconosTexto.texto(prize.name) or prize.icon or "luck", { Size = UDim2.fromOffset(36, 36), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) })
		UiKit.label(box, { Size = UDim2.new(0.6, -52, 0, 24), Position = UDim2.fromOffset(52, 2), Text = prize.name, TextXAlignment = LEFT, TextColor3 = tier.color:Lerp(Color3.new(1, 1, 1), 0.35) })
		UiKit.label(box, { Size = UDim2.new(0.6, -52, 0, 16), Position = UDim2.fromOffset(52, 25), Text = prize.text or "Monedas de tu planta", TextXAlignment = LEFT, TextColor3 = COLORS.soft }, true)
		local found = (lucky.found or {})[prize.id] or 0
		UiKit.label(box, { Size = UDim2.new(0.4, -16, 0, 24), Position = UDim2.new(0.6, 0, 0, 2), Text = percent(row.chance), TextXAlignment = RIGHT })
		UiKit.label(box, { Size = UDim2.new(0.4, -16, 0, 16), Position = UDim2.new(0.6, 0, 0, 25), Text = if found > 0 then "Tienes " .. found else "", TextXAlignment = RIGHT, TextColor3 = Color3.fromRGB(120, 235, 130) }, true)
	end
	local oneIn = math.floor((state.luckyOneIn or LuckyBlock.ONE_IN) + 0.5)
	oneInLabel.Text = string.format("Sale 1 de cada %d rocas. Gratis: solo se gana picando.", oneIn)
	local since = lucky.since or 0
	setPity(since / LuckyBlock.PITY, string.format("Seguro: sale sí o sí antes de %d rocas más", math.max(LuckyBlock.PITY - since, 1)))
end

local function build()
	local gui = UiKit.new("ScreenGui", { Name = "BloqueSuerte", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	window = UiKit.window(gui, "Suerte", "BLOQUE DE LA SUERTE", PrismaModel.miniatura(), COLORS.purple, Vector2.new(580, 520), {})
	window.frame:AddTag("PanelGrande")
	oneInLabel = UiKit.label(window.frame, { Size = UDim2.new(1, -36, 0, 22), Position = UDim2.fromOffset(18, 62), Text = "", TextXAlignment = LEFT, TextColor3 = COLORS.soft }, true)
	rowsFrame = UiKit.grid(window.frame, { Size = UDim2.new(1, -36, 0, 360), Position = UDim2.fromOffset(18, 90) }, Vector2.new(520, 44))
	local layout = rowsFrame:FindFirstChildOfClass("UIGridLayout")
	if layout then
		layout:Destroy()
	end
	UiKit.new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, rowsFrame)
	setPity = UiKit.bar(window.frame, { Size = UDim2.new(1, -36, 0, 30), Position = UDim2.new(0, 18, 1, -48) }, COLORS.gold)
end

function SuerteController.open()
	if not window then
		build()
	end
	render()
	window.open()
end

------------------------------------------------------------------ PREMIOS DE TIEMPO
local function clock(seconds)
	seconds = math.max(math.floor(seconds), 0)
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function renderStrip()
	if not strip then
		return
	end
	local now = os.clock()
	local index = 0
	for kind, info in LuckyBlock.BOOSTS do
		local left = (boostsLeft[kind] or 0) - (now - boostsAt)
		local chip = chips[kind]
		if left > 0 then
			index += 1
			chip.frame.Visible = true
			chip.frame.LayoutOrder = index
			chip.setText(info.short .. "  " .. clock(left))
		else
			chip.frame.Visible = false
		end
	end
	-- Sin premios activos no ocupa sitio en la fila de eventos.
	strip.Visible = index > 0
end

local function buildStrip()
	local gui = UiKit.new("ScreenGui", { Name = "PremiosTiempo", ResetOnSpawn = false, DisplayOrder = 3 }, player:WaitForChild("PlayerGui"))
	-- Premios de tiempo activos: en la fila de eventos de la columna derecha (HudLayout), uno bajo
	-- otro. Antes iban sueltos en (derecha, y = 150) y se montaban sobre los copos, los encargos de
	-- la zona y los avisos (prueba tests/luau/hud_solapes.py, 19-12).
	strip = UiKit.new("Frame", {
		Name = "PremiosTiempo", Size = UDim2.fromOffset(210, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false,
	}, gui)
	UiKit.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right }, strip)
	for kind, info in LuckyBlock.BOOSTS do
		chips[kind] = UiKit.button(strip, { Size = UDim2.fromOffset(210, 44) }, info.short, COLORS.gold, IconosTexto.texto(info.name) or info.icon, SuerteController.open)
		chips[kind].frame.Visible = false
	end
	HudLayout.adopt(strip, HudLayout.eventRow(), 3)
end

------------------------------------------------------------------ EL BLOQUE EN EL MUNDO
-- Acorde de cristal que sube, nota a nota (el mismo tono de la racha, siempre en la misma escala).
local CHORD = { 1, 1.25, 1.5, 1.875, 2.5 }
local function chord(position, gain, delay, notes)
	for i = 1, notes do
		task.delay(delay + (i - 1) * 0.085, SoundController.play, "streak", position, CHORD[i], gain, 3)
	end
end

local FLAT = Vector3.new(1, 0, 1)
local VEIL = 0.65 -- cuánto se aclara el bloque que tapa a tu personaje
local BLINK, BLINK_EVERY = 0.1, 0.34 -- s que se ven con un golpe las grietas que vienen y, como mucho, cada cuánto

-- ¿Queda el bloque entre la cámara y tu personaje?
local function covers(ground: Vector3, eye: Vector3, body: Vector3): boolean
	local from, to = (eye - ground) * FLAT, (body - ground) * FLAT
	local way = to - from
	local t = if way.Magnitude > 0.5 then -from:Dot(way) / way:Dot(way) else 0
	local y = eye.Y + (body.Y - eye.Y) * t - ground.Y
	return t > 0.02 and t < 0.98 and (from + way * t).Magnitude < 2.7 and y > -1 and y < PrismaModel.HEIGHT + 0.6
end

local function decorate(block)
	if blocks[block] or not block:IsA("BasePart") then
		return
	end
	local mine = block:GetAttribute("OwnerId") == player.UserId
	-- Cartel tocable (en PlayerGui con Adornee, para que el botón funcione): abre la tabla.
	local sign = Instance.new("BillboardGui")
	sign.Name = "Rompelo"
	sign.Adornee = block
	sign.Size = UDim2.fromOffset(170, 48)
	sign.StudsOffset = Vector3.new(0, 5.6, 0)
	sign.AlwaysOnTop = true
	sign.MaxDistance = 140
	sign.Active = true
	sign.Enabled = mine
	local text = Instance.new("TextButton")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = "¡Rómpelo!"
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0
	text.Activated:Connect(SuerteController.open)
	text.Parent = sign
	sign.Parent = player:WaitForChild("PlayerGui")
	local ground = block.Position - Vector3.new(0, block.Size.Y / 2, 0)
	local hp = block:GetAttribute("HP") or 1
	local maxHp = block:GetAttribute("MaxHP") or hp
	local item = { sign = sign, rig = nil :: any, ground = ground, mine = mine, veil = 0 }
	blocks[block] = item
	local function wear(struck: boolean?) -- lo que se le nota con la vida que le queda
		local stage = RockWear.stageOf(hp, maxHp)
		item.rig.setStage(stage)
		PrismaModel.gasta(item.rig.model, stage, struck)
	end
	local blinkAt = -math.huge
	task.spawn(function()
		-- Si aún falta alguna figura (se piden en start), pasa delante de todas.
		local limit = os.clock() + 3
		while not PrismaModel.prepara(6) and PrismaModel.puede() and os.clock() < limit do
			task.wait(0.1)
		end
		if blocks[block] ~= item then
			return
		end
		-- Sin girar: sus caras coinciden con las de la roca que se pica y la broca toca donde se ve.
		local ok, rig = pcall(PrismaVisual.new, ground, 0, mine)
		if not ok then
			warn("[SuerteController] sin modelo del Prisma:", rig)
			return
		elseif blocks[block] ~= item then
			rig.destroy()
			return
		end
		item.rig = rig
		block.LocalTransparencyModifier = 1
		wear()
		RockWearController.setCustom(block, {
			model = rig.model, topY = rig.topY,
			jolt = function(from, strength)
				-- El punto que toca la broca: el lado del Prisma que mira al jugador, a la altura del pecho.
				local toward = (from - ground) * Vector3.new(1, 0, 1)
				local side = if toward.Magnitude > 0.1 then toward.Unit else Vector3.zAxis
				rig.hit(ground + side * 1.8 + Vector3.new(0, 3.2, 0), from, strength)
				if os.clock() - blinkAt >= BLINK_EVERY and not RockFeel.reducedFlashes() then
					blinkAt = os.clock()
					wear(true)
					task.delay(BLINK, wear)
				end
			end,
		})
		if mine then
			chord(ground, 0.5, 0.3, 3)
		end
	end)
	block:GetAttributeChangedSignal("HP"):Connect(function()
		hp = block:GetAttribute("HP") or 0
		if item.rig then
			wear()
			if not mine then
				item.rig.hit(ground + Vector3.new(0, 3.2, 0)) -- los golpes de otro: solo la onda, sin sacudida
			end
		end
	end)
	block.AncestryChanged:Connect(function()
		if block.Parent then
			return
		end
		blocks[block] = nil
		RockWearController.setCustom(block, nil)
		sign:Destroy()
		if item.rig then
			if hp <= 1e-3 then -- rota (si te vas sin romperla, se quita sin más)
				item.rig.shatter()
				if mine then
					chord(ground, 1, 0.12, 5)
				end
			else
				item.rig.destroy()
			end
		end
	end)
	-- El primer bloque de tu vida: la tabla se enseña sola una vez (qué es y qué puede dar).
	if mine and state and state.lucky and (state.lucky.opened or 0) == 0 and not SuerteController.shownOnce then
		SuerteController.shownOnce = true
		task.delay(0.8, SuerteController.open)
	end
end

local stripClock = 0
local function animate(dt)
	local t = os.clock()
	local reduced = Ui.reducedMotion and Ui.reducedMotion()
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, item in blocks do
		if item.rig then
			item.rig.update(t, reduced == true, (eye - item.ground).Magnitude)
			local veil = if root and covers(item.ground, eye, root.Position) then VEIL else 0
			if veil ~= item.veil then
				item.veil = if math.abs(veil - item.veil) < 0.03 then veil else item.veil + (veil - item.veil) * math.min(dt * 8, 1)
				for _, part in item.rig.model:GetDescendants() do
					if part:IsA("BasePart") then
						part.LocalTransparencyModifier = item.veil
					end
				end
			end
		end
		if item.mine and not reduced then
			item.sign.StudsOffset = Vector3.new(0, 5.6 + math.sin(t * 4) * 0.3, 0)
		end
	end
	stripClock += dt
	if stripClock >= 0.5 then
		stripClock = 0
		renderStrip()
	end
end

function SuerteController.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	buildStrip()
	remotes:WaitForChild("State").OnClientEvent:Connect(function(newState)
		if type(newState) ~= "table" then
			return
		end
		state = newState
		boostsLeft, boostsAt = table.clone(type(state.boosts) == "table" and state.boosts or {}), os.clock()
		renderStrip()
		if window and window.frame.Visible then
			render()
		end
	end)
	remotes.OpenShop.OnClientEvent:Connect(function(key)
		if key == "Suerte" then
			SuerteController.open()
		end
	end)
	task.spawn(function()
		local folder = workspace:WaitForChild("BloquesSuerte", 60)
		if not folder then
			return
		end
		for _, block in folder:GetChildren() do
			decorate(block)
		end
		folder.ChildAdded:Connect(decorate)
		-- Sus figuras se esculpen sin prisa, detrás de los minerales que tienes delante.
		while not PrismaModel.prepara(-1) and PrismaModel.puede() do
			task.wait(1)
		end
	end)
	RunService.RenderStepped:Connect(animate)
end

return SuerteController
