-- Misiones en pantalla:
--   * Botón "Misiones" con la lista de lo que te pide cada personaje, tu progreso y el premio.
--   * Marca sobre cada personaje: "!" misión nueva, "?" premio listo, "..." en curso.
--   * Diálogo al hablar con un personaje.
--   * Apertura de cajas de robot con el robot que sale y su rareza.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local Legacy = require(Shared.Config.Legacy)
local Miners = require(Shared.Config.Miners)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GOLD, GREEN = RGB(255, 214, 90), RGB(120, 255, 140)

local QuestController = {}
local state = nil

-- En otra Era, quien te atiende es el descendiente: mismo nombre con número.
local function npcName(npc)
	if npc.repeatable then
		return npc.name -- Chispa es un robot: sigue siendo él
	end
	return Legacy.descendant(npc.name, state and state.era or 0)
end
local panel, list, tuercasLabel, dialog, dialogText, crateGui
local levelLabel, levelBar, levelNote
local rows = {}

------------------------------------------------------------------ TEXTO DE UN PREMIO
local function rewardText(reward)
	if not reward then
		return ""
	end
	local parts = {}
	if reward.coins then
		table.insert(parts, "monedas")
	end
	if reward.tuercas then
		table.insert(parts, reward.tuercas .. " tuercas")
	end
	for _, key in { "robot", "robot2" } do
		local def = reward[key] and Miners.byId[reward[key]]
		if def then
			table.insert(parts, def.name .. " (" .. Miners.RARITY[def.rarity].name:lower() .. ")")
		end
	end
	if reward.crate then
		table.insert(parts, Quests.CRATES[reward.crate].name)
	end
	if reward.slot then
		table.insert(parts, "+1 hueco")
	end
	return table.concat(parts, ", ")
end

------------------------------------------------------------------ MARCAS SOBRE LOS PERSONAJES
local MARKS = {
	new = { "!", RGB(255, 220, 40) },
	ready = { "?", RGB(120, 255, 140) },
	active = { "...", RGB(220, 220, 235) },
}

local function paintNpc(model)
	local id = model:GetAttribute("NpcId")
	local mark = model:FindFirstChild("Mark", true)
	if not mark or not state then
		return
	end
	local info = state.npcs[id]
	local look = info and MARKS[info.status]
	mark.Visible = look ~= nil
	if look then
		mark.Text, mark.TextColor3 = look[1], look[2]
	end
end

local function paintAll()
	for _, model in CollectionService:GetTagged("QuestNpc") do
		paintNpc(model)
	end
end

------------------------------------------------------------------ LISTA DE MISIONES
local function newRow(index)
	local row = { frame = Ui.frame(list, { Size = UDim2.new(1, -14, 0, 76), BackgroundColor3 = COLORS.row, LayoutOrder = index }) }
	row.name = Ui.text(row.frame, { Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 4), TextColor3 = GOLD })
	row.text = Ui.text(row.frame, { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 25), TextWrapped = true })
	local back = Ui.make("Frame", row.frame, { Size = UDim2.new(1, -96, 0, 9), Position = UDim2.fromOffset(8, 47), BackgroundColor3 = COLORS.panel, BorderSizePixel = 0 })
	row.bar = Ui.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
	row.count = Ui.text(row.frame, { Size = UDim2.new(0, 80, 0, 15), Position = UDim2.new(1, -86, 0, 44), TextXAlignment = Enum.TextXAlignment.Right })
	row.reward = Ui.text(row.frame, { Size = UDim2.new(1, -16, 0, 14), Position = UDim2.fromOffset(8, 59), TextColor3 = GOLD, TextStrokeTransparency = 1 })
	rows[index] = row
	return row
end

local ORDER = { ready = 1, new = 2, active = 3 }

local function refreshList()
	if not state then
		return
	end
	tuercasLabel.Text = string.format("Tuercas: %s   ·   Robots %d / %d", NumberFormat(state.tuercas), state.used, state.slots)
	local items = {}
	for _, npc in Quests.NPCS do
		local info = state.npcs[npc.id]
		-- De las zonas cerradas no se enseña nada: aún no puedes llegar.
		local far = type(npc.place) == "number" and npc.place > state.zones
		if info and ORDER[info.status] and not (far and info.status == "new") then
			table.insert(items, { npc = npc, info = info })
		end
	end
	table.sort(items, function(a, b)
		if ORDER[a.info.status] ~= ORDER[b.info.status] then
			return ORDER[a.info.status] < ORDER[b.info.status]
		end
		return table.find(Quests.NPCS, a.npc) < table.find(Quests.NPCS, b.npc)
	end)
	for i, item in items do
		local row = rows[i] or newRow(i)
		local info, npc = item.info, item.npc
		row.frame.LayoutOrder = i
		row.frame.Visible = true
		if info.status == "new" then
			row.name.Text = npcName(npc) .. "  ·  ¡tiene algo para ti!"
			row.text.Text = "Ve a hablar con " .. npcName(npc)
			row.bar.Size = UDim2.fromScale(0, 1)
			row.count.Text = ""
			row.reward.Text = ""
		else
			local step = info.total and string.format("  ·  %d de %d", info.step, info.total) or ""
			row.name.Text = npcName(npc) .. step .. (info.status == "ready" and "  ·  ¡ve a cobrar!" or "")
			row.text.Text = info.text or ""
			local goal = info.goal or 1
			row.bar.Size = UDim2.fromScale(math.clamp((info.progress or 0) / goal, 0, 1), 1)
			row.count.Text = string.format("%s / %s", NumberFormat(info.progress or 0), NumberFormat(goal))
			row.reward.Text = info.reward and "Premio: " .. rewardText(info.reward) or (npc.repeatable and "Premio: tuercas y monedas" or "")
		end
	end
	for i = #items + 1, #rows do
		rows[i].frame.Visible = false
	end
end

------------------------------------------------------------------ DIÁLOGO
-- Caja abajo de la pantalla: retrato 3D de quien habla, su nombre en una pestaña de
-- su color y el texto saliendo letra a letra con su voz (balbuceo, ver Babble del hilo
-- de audio). Clic, toque o Enter: si está escribiendo, termina la frase; si no, pasa a
-- la siguiente. Se cierra sola si te alejas.
local VOICES = {
	Bujia = "medio", Azadon = "anciano", Trufa = "agudo", Percebe = "grave", Barreno = "grave",
	Lumi = "agudo", Candil = "anciano", Nilo = "medio", Fragua = "grave", Duna = "medio",
	Brisa = "nina", Chatarron = "robot", Voltio = "agudo", Chispa = "robot",
}
local CHARS_PER_SECOND = 42
local okBabble, Babble = pcall(function()
	return require(script.Parent:FindFirstChild("Babble") or error("sin Babble"))
end)
if not okBabble then
	Babble = nil
end
local NpcAnimator = require(script.Parent.NpcAnimator)

local talk = { npcId = nil, pages = {}, page = 0, typing = false, token = 0 }
local portraitBase = CFrame.new()
local portraitView, portraitCamera, portraitModel, nameTab, nameLabel, pageLabel, nextHint, accent
local nextArrow, nextClose

-- «Siguiente» con flecha o «Cerrar» con X.
local function setNextHint(more)
	nextHint.Text = if more then "Siguiente" else "Cerrar"
	if nextArrow and nextClose then
		nextArrow.Visible = more
		nextClose.Visible = not more
	end
end

local function babble(char)
	if Babble and talk.npcId then
		pcall(Babble.char, VOICES[talk.npcId] or "medio", char)
	end
end

local function babbleStop()
	if Babble then
		pcall(Babble.stop)
	end
end

local function setPortrait(npcId)
	if portraitModel then
		portraitModel:Destroy()
		portraitModel = nil
	end
	local model = NpcAnimator.find(npcId)
	local headGroup = model and model:FindFirstChild("Head")
	if not headGroup then
		return
	end
	local clone = headGroup:Clone()
	for _, part in clone:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Lid" then
			part.Transparency = 1
		end
	end
	clone.Parent = portraitView
	portraitModel = clone
	local head = clone:FindFirstChild("Head", true)
	local center, size = clone:GetBoundingBox()
	local look = head and head.CFrame.LookVector or Vector3.new(0, 0, -1)
	local distance = size.Magnitude * 0.95 + 1
	local target = center.Position - Vector3.new(0, size.Y * 0.08, 0)
	portraitBase = CFrame.lookAt(target + look * distance + Vector3.new(0, size.Y * 0.1, 0), target)
	portraitCamera.CFrame = portraitBase
end

local function closeDialog()
	talk.token += 1
	if talk.npcId then
		NpcAnimator.stopTalking(talk.npcId)
	end
	babbleStop()
	dialog.Visible = false
	talk.npcId = nil
end

local function showPage(index)
	talk.page = index
	talk.token += 1
	local token = talk.token
	local text = talk.pages[index]
	dialogText.Text = text
	dialogText.MaxVisibleGraphemes = 0
	pageLabel.Text = #talk.pages > 1 and (index .. "/" .. #talk.pages) or ""
	nextHint.Visible = false
	talk.typing = true
	local length = utf8.len(text) or #text
	NpcAnimator.talk(talk.npcId, length / CHARS_PER_SECOND + 0.4)
	task.spawn(function()
		local shown = 0
		local chars = {}
		for _, code in utf8.codes(text) do
			table.insert(chars, utf8.char(code))
		end
		while shown < #chars do
			if talk.token ~= token then
				return
			end
			shown += 1
			dialogText.MaxVisibleGraphemes = shown
			local c = chars[shown]
			babble(c)
			local pause = 1 / CHARS_PER_SECOND
			if c == "." or c == "!" or c == "?" then
				pause *= 6
			elseif c == "," then
				pause *= 3
			end
			task.wait(pause)
		end
		if talk.token == token then
			dialogText.MaxVisibleGraphemes = -1
			talk.typing = false
			setNextHint(index < #talk.pages)
			nextHint.Visible = true
		end
	end)
end

local function advance()
	if not dialog.Visible then
		return
	end
	if talk.typing then
		talk.token += 1
		talk.typing = false
		babbleStop()
		dialogText.MaxVisibleGraphemes = -1
		NpcAnimator.stopTalking(talk.npcId)
		setNextHint(talk.page < #talk.pages)
		nextHint.Visible = true
	elseif talk.page < #talk.pages then
		babbleStop()
		showPage(talk.page + 1)
	else
		closeDialog()
	end
end

local function showDialog(npcId, lines)
	local npc = Quests.byId[npcId]
	local color = npc and npc.color or GOLD
	talk.npcId = npcId
	talk.pages = {}
	for _, line in lines do
		if line ~= "" then
			table.insert(talk.pages, line)
		end
	end
	if #talk.pages == 0 then
		return
	end
	nameLabel.Text = npc and npcName(npc) or ""
	nameTab.BackgroundColor3 = color
	accent.BackgroundColor3 = color
	portraitView.BackgroundColor3 = color:Lerp(COLORS.ink, 0.55)
	setPortrait(npcId)
	dialog.Visible = true
	panel.Visible = false
	dialog.Position = UDim2.new(0.5, 0, 1, 40)
	TweenService:Create(dialog, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 1, -18) }):Play()
	showPage(1)
end

local function buildDialog(gui)
	dialog = Ui.frame(gui, {
		Size = UDim2.fromOffset(760, 176), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(dialog)
	accent = Ui.make("Frame", dialog, { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = GOLD, BorderSizePixel = 0 })
	-- Retrato
	local frame = Ui.frame(dialog, { Size = UDim2.fromOffset(150, 150), Position = UDim2.fromOffset(14, 16), BackgroundColor3 = COLORS.ink })
	portraitView = Ui.make("ViewportFrame", frame, {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0,
		Ambient = RGB(190, 190, 200), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.5, -1, 0.6),
	})
	portraitCamera = Ui.make("Camera", portraitView, { FieldOfView = 40 })
	portraitView.CurrentCamera = portraitCamera
	Ui.make("UIGradient", portraitView, { Rotation = 90, Transparency = NumberSequence.new(0, 0.15) })
	-- Pestaña con el nombre, encima de la caja
	nameTab = Ui.frame(dialog, { Size = UDim2.fromOffset(260, 40), Position = UDim2.fromOffset(176, -26), BackgroundColor3 = GOLD })
	nameLabel = Ui.text(nameTab, { Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), TextStrokeTransparency = 0 })
	-- Texto
	dialogText = Ui.text(dialog, {
		Size = UDim2.new(1, -210, 1, -64), Position = UDim2.fromOffset(182, 26), TextScaled = false, TextSize = 24,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 1, LineHeight = 1.1,
	})
	pageLabel = Ui.text(dialog, { Size = UDim2.fromOffset(60, 20), Position = UDim2.new(0, 182, 1, -32), TextColor3 = RGB(190, 185, 210), TextStrokeTransparency = 1 })
	nextHint = Ui.text(dialog, {
		Size = UDim2.fromOffset(160, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -48, 1, -36),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = GOLD, Text = "Siguiente", Visible = false,
	})
	-- Dibujo a la derecha del texto: flecha para seguir, X para cerrar (antes «▶» y «✕»).
	nextHint.Size = UDim2.fromOffset(190, 26)
	nextArrow = Ui.icon(nextHint, "arrow", { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 6, 0.5, 0) })
	nextClose = Ui.icon(nextHint, "close", { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 6, 0.5, 0), Visible = false })
	-- Toda la caja es un botón
	local hit = Ui.make("TextButton", dialog, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 5 })
	hit.Activated:Connect(advance)
	game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA then
			advance()
		end
	end)
	-- La flecha bota un poco y la caja se cierra si te alejas del personaje.
	game:GetService("RunService").Heartbeat:Connect(function()
		if not dialog.Visible then
			return
		end
		nextHint.Position = UDim2.new(1, -48 + math.sin(os.clock() * 6) * 3, 1, -36) -- deja sitio al dibujo
		if portraitModel then -- el retrato "habla" moviéndose un poco
			local t = os.clock()
			local bob = talk.typing and math.sin(t * 14) * 0.04 or math.sin(t * 1.6) * 0.05
			portraitCamera.CFrame = portraitBase * CFrame.new(0, bob, 0)
		end
		local model = talk.npcId and NpcAnimator.find(talk.npcId)
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if model and hrp and (model:GetPivot().Position - hrp.Position).Magnitude > 24 then
			closeDialog()
		end
	end)
end

------------------------------------------------------------------ CAJAS
local queue, opening = {}, false

local function openNext()
	if opening or #queue == 0 then
		return
	end
	opening = true
	local crateId, robotId = table.unpack(table.remove(queue, 1))
	local crate, def = Quests.CRATES[crateId] or { name = "¡Nuevo robot!", color = GOLD }, Miners.byId[robotId]
	local rarity = Miners.RARITY[def.rarity]
	-- Con la guía de los primeros minutos (GuideController pone GuiaNino) el premio sale pequeño,
	-- a un lado y breve: la caja grande del centro tapaba el camino al VENDER.
	local compact = player:GetAttribute("GuiaNino") == true
	local holder
	if compact then
		holder = Ui.make("Frame", crateGui, {
			Size = UDim2.fromOffset(340, 360), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.6, 0),
			BackgroundTransparency = 1,
		})
		Ui.make("UIScale", holder, { Scale = 0.45 })
	end
	local frame = Ui.frame(holder or crateGui, {
		Size = UDim2.fromOffset(340, 360), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, if compact then 0.5 else 0.48),
		BackgroundColor3 = COLORS.panel,
	})
	Ui.scaled(frame)
	local head = Ui.text(frame, { Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 8), Text = crate.name, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD })
	local view = Ui.make("ViewportFrame", frame, {
		Size = UDim2.fromOffset(260, 220), Position = UDim2.fromOffset(40, 48), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0,
		Ambient = RGB(200, 200, 210), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, -1),
	})
	local camera = Ui.make("Camera", view, {})
	view.CurrentCamera = camera
	-- La caja tiembla un momento y luego aparece el robot.
	local box = Ui.make("Frame", view, { Size = UDim2.fromOffset(110, 110), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = crate.color, BorderSizePixel = 0, Rotation = 0 })
	Ui.make("UIStroke", box, { Thickness = 5, Color = COLORS.ink })
	Ui.make("Frame", box, { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromScale(0, 0.4), BackgroundColor3 = GOLD, BorderSizePixel = 0 })
	local name = Ui.text(frame, { Size = UDim2.new(1, -20, 0, 32), Position = UDim2.fromOffset(10, 274), Text = "", TextXAlignment = Enum.TextXAlignment.Center })
	local tag = Ui.text(frame, { Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 308), Text = "", TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = rarity.color })
	for i = 1, if compact then 4 else 10 do
		box.Rotation = (i % 2 == 0 and 1 or -1) * (4 + i)
		task.wait(0.07 + i * 0.01)
	end
	box:Destroy()
	local model = Models.miner(robotId)
	model:PivotTo(CFrame.new())
	model.Parent = view
	local _, size = model:GetBoundingBox()
	local distance = size.Magnitude * 0.85 + 1
	camera.CFrame = CFrame.lookAt(Vector3.new(distance * 0.5, distance * 0.35, -distance), Vector3.zero)
	name.Text = def.name
	tag.Text = rarity.name .. " · " .. Miners.ROLES[def.role].name
	head.TextColor3 = rarity.color
	local spin = 0
	local started = os.clock()
	while os.clock() - started < (if compact then 1.6 else 3.2) do
		spin += task.wait() * 1.6
		model:PivotTo(CFrame.Angles(0, spin, 0))
	end
	TweenService:Create(frame, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	task.wait(0.2)
	frame:Destroy()
	if holder then
		holder:Destroy()
	end
	opening = false
	openNext()
end

------------------------------------------------------------------ ARRANQUE
function QuestController.start()
	local gui = Ui.make("ScreenGui", nil, { Name = "DrillverseMisiones", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	-- Misiones se abre tocando la tarjeta del objetivo (GuideController, arriba a la derecha):
	-- el botón antiguo de la columna derecha queda creado pero oculto, para no romper a quien lo busque.
	local corner = Ui.make("Frame", gui, { Name = "BotonMisiones", Size = UDim2.fromOffset(92, 76), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 88), BackgroundTransparency = 1, Visible = false })
	Ui.scaled(corner)
	local _, label = Ui.button(corner, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.green }, "star", function()
		panel.Visible = not panel.Visible
		closeDialog()
		player:SetAttribute("OpenPanel", panel.Visible and "Misiones" or nil)
	end)
	label.Text = "Misiones"
	player:GetAttributeChangedSignal("AbrirMisiones"):Connect(function()
		panel.Visible = not panel.Visible
		closeDialog()
		player:SetAttribute("OpenPanel", panel.Visible and "Misiones" or nil)
	end)

	-- Nivel de jugador: abajo a la izquierda en PC; en móvil, dentro del menú (HudController).
	-- Nivel = progresión: morado, con la barra de experiencia de cian a verde.
	local levelBox = Ui.frame(gui, { Name = "Nivel", Size = UDim2.fromOffset(150, 46), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -14), BackgroundColor3 = RGB(110, 60, 200) })
	Ui.header(levelBox)
	Ui.scaled(levelBox)
	levelLabel = Ui.text(levelBox, { Size = UDim2.new(1, -12, 0, 18), Position = UDim2.fromOffset(6, 3), TextColor3 = GOLD })
	local levelBack = Ui.make("Frame", levelBox, { Size = UDim2.new(1, -12, 0, 8), Position = UDim2.fromOffset(6, 23), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0 })
	Ui.make("UICorner", levelBack, { CornerRadius = UDim.new(1, 0) })
	levelBar = Ui.make("Frame", levelBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 })
	Ui.make("UICorner", levelBar, { CornerRadius = UDim.new(1, 0) })
	Ui.make("UIGradient", levelBar, { Color = ColorSequence.new(RGB(52, 217, 255), RGB(120, 240, 110)) })
	levelNote = Ui.text(levelBox, { Size = UDim2.new(1, -12, 0, 11), Position = UDim2.fromOffset(6, 33), TextStrokeTransparency = 1, TextColor3 = RGB(190, 185, 210) })

	panel = Ui.frame(gui, {
		Size = UDim2.fromOffset(440, 420), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	-- Ventana centrada como las demás: al abrirla se apartan accesos y tarjeta (PanelNav).
	panel:AddTag("PanelGrande")
	panel:SetAttribute("AnimarEntrada", true)
	-- El nivel se aparta con una ventana centrada abierta y al taladrar sin parar; en móvil
	-- solo se ve con el menú abierto (atributo MenuAbierto, HudController).
	local HudLayout = require(script.Parent.HudLayout)
	local function placeLevel()
		local small = HudLayout.compact()
		local show = not player:GetAttribute("VentanaCentro") and not HudLayout.folded
		if small then
			show = show and player:GetAttribute("MenuAbierto") == true
			-- justo debajo de la bandeja del menú (HudController publica dónde acaba)
			levelBox.AnchorPoint = Vector2.new(0, 0)
			levelBox.Position = UDim2.fromOffset(player:GetAttribute("MenuX") or 84, (player:GetAttribute("MenuAbajo") or 200) + 8)
		else
			levelBox.AnchorPoint = Vector2.new(0, 1)
			levelBox.Position = UDim2.new(0, 14, 1, -14)
		end
		levelBox.Visible = show
	end
	HudLayout.Changed:Connect(placeLevel)
	player:GetAttributeChangedSignal("MenuAbierto"):Connect(placeLevel)
	player:GetAttributeChangedSignal("MenuAbajo"):Connect(placeLevel)
	placeLevel()
	Ui.scaled(panel)
	Ui.canvas(panel)
	local header = Ui.make("Frame", panel, { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = COLORS.green, BorderSizePixel = 0 })
	Ui.header(header)
	Ui.text(header, { Size = UDim2.new(1, -70, 1, -14), Position = UDim2.fromOffset(14, 7), Text = "Misiones" })
	local _, close = Ui.button(header, { Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -40, 0, 6), BackgroundColor3 = COLORS.red }, nil, function()
		panel.Visible = false
	end)
	close.Text = "X"
	tuercasLabel = Ui.text(panel, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 54) })
	list = Ui.make("ScrollingFrame", panel, {
		Size = UDim2.new(1, -16, 1, -92), Position = UDim2.fromOffset(10, 84), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	Ui.make("UIListLayout", list, { Padding = UDim.new(0, 9), SortOrder = Enum.SortOrder.LayoutOrder })
	Ui.make("UIPadding", list, { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 5) })

	-- Solo un panel de la derecha abierto a la vez.
	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if player:GetAttribute("OpenPanel") == "Robots" then
			panel.Visible = false
			closeDialog()
		end
	end)

	-- Diálogo abajo, en el centro.
	buildDialog(gui)

	crateGui = Ui.make("ScreenGui", nil, { Name = "DrillverseCajas", ResetOnSpawn = false, DisplayOrder = 10 })
	crateGui.Parent = player:WaitForChild("PlayerGui")
	gui.Parent = player:WaitForChild("PlayerGui")

	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(newState)
		state = newState
		refreshList()
		paintAll()
		if state.level then
			levelLabel.Text = string.format("Nivel %d · +%d %%", state.level, (state.level - 1) * 2)
			levelBar.Size = UDim2.fromScale(math.clamp(state.xp / math.max(state.xpNeed, 1), 0, 1), 1)
			levelNote.Text = string.format("%d / %d XP%s", state.xp, state.xpNeed, state.friendBonus and " · +10 % con amigos" or "")
		end
	end)
	remotes:WaitForChild("QuestDialog").OnClientEvent:Connect(showDialog)
	remotes:WaitForChild("LevelUp").OnClientEvent:Connect(function()
		levelBar.BackgroundColor3 = GOLD
		TweenService:Create(levelBar, TweenInfo.new(1.2), { BackgroundColor3 = RGB(120, 200, 255) }):Play()
	end)
	remotes:WaitForChild("CrateOpened").OnClientEvent:Connect(function(crateId, robotId)
		table.insert(queue, { crateId, robotId })
		task.spawn(openNext)
	end)
	-- Los robots que da un personaje se enseñan igual que los de las cajas.
	remotes:WaitForChild("RobotGot").OnClientEvent:Connect(function(robotId, from)
		if from == "quest" or from == "mythic" then
			table.insert(queue, { from, robotId })
			task.spawn(openNext)
		end
	end)
	CollectionService:GetInstanceAddedSignal("QuestNpc"):Connect(paintNpc)
end

return QuestController
