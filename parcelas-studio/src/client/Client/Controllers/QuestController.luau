-- Misiones en pantalla:
--   * Botón "Misiones" con la lista de lo que te pide cada personaje, tu progreso y el premio.
--   * Marca sobre cada personaje: "!" misión nueva, "?" premio listo, "..." en curso.
--   * Diálogo al hablar con un personaje.
--   * Las cajas de robot se abren en CrateOpening.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local Legacy = require(Shared.Config.Legacy)
local Miners = require(Shared.Config.Miners)
local IconosTexto = require(Shared.IconosTexto)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)
local CrateOpening = require(script.Parent.CrateOpening)
local EncargosController = require(script.Parent.EncargosController)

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
local panel, list, tuercasLabel, dialog, dialogText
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
-- Al elegir una fila con el mando, la lista la enseña entera.
local function reveal(frame)
	local top = frame.AbsolutePosition.Y - list.AbsolutePosition.Y
	local below = top + frame.AbsoluteSize.Y - list.AbsoluteSize.Y
	if top < 0 then
		list.CanvasPosition += Vector2.new(0, top - 6)
	elseif below > 0 then
		list.CanvasPosition += Vector2.new(0, below + 6)
	end
end

local function newRow(index)
	-- La fila es un botón para poder elegirla con el mando: PanelNav solo deja el foco en botones y, sin ninguno en
	-- la lista, no se podía bajar por ella.
	local row = { frame = Ui.make("TextButton", list, { Text = "", AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.new(1, -14, 0, 76), BackgroundColor3 = COLORS.row, LayoutOrder = index }) }
	Ui.make("UIStroke", row.frame, { Thickness = 3, Color = COLORS.ink, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	Ui.make("UICorner", row.frame, { CornerRadius = UDim.new(0, 10) })
	row.frame.SelectionGained:Connect(function()
		reveal(row.frame)
	end)
	row.name = Ui.text(row.frame, { Size = UDim2.new(1, -66, 0, 20), Position = UDim2.fromOffset(58, 3), TextColor3 = GOLD })
	row.text = Ui.text(row.frame, { Size = UDim2.new(1, -66, 0, 18), Position = UDim2.fromOffset(58, 23), TextWrapped = true })
	local back = Ui.make("Frame", row.frame, { Size = UDim2.new(1, -160, 0, 9), Position = UDim2.fromOffset(58, 45), BackgroundColor3 = COLORS.panel, BorderSizePixel = 0 })
	Ui.make("UICorner", back, { CornerRadius = UDim.new(1, 0) })
	row.bar = Ui.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN, BorderSizePixel = 0 })
	Ui.make("UICorner", row.bar, { CornerRadius = UDim.new(1, 0) })
	row.count = Ui.text(row.frame, { Size = UDim2.new(0, 86, 0, 18), Position = UDim2.new(1, -98, 0, 40), TextXAlignment = Enum.TextXAlignment.Right })
	row.reward = Ui.text(row.frame, { Size = UDim2.new(1, -90, 0, 18), Position = UDim2.fromOffset(80, 55), TextColor3 = GOLD, TextStrokeTransparency = 1 })
	rows[index] = row
	return row
end

-- Cara de quien la encarga a la izquierda y dibujo del premio: solo se rehacen si cambian.
local function paintRowIcons(row, face, prize)
	if row.faceName ~= face then
		if row.face then
			row.face:Destroy()
		end
		row.faceName = face
		row.face = Ui.icon(row.frame, face, { Name = "Cara", Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0) })
	end
	if row.prizeName ~= prize then
		if row.prize then
			row.prize:Destroy()
			row.prize = nil
		end
		row.prizeName = prize
		if prize then
			row.prize = Ui.icon(row.frame, prize, { Name = "Premio", Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(58, 55) })
		end
	end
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
		row.frame.LayoutOrder = if info.status == "ready" then i else 2 * EncargosController.ORDEN + i -- los encargos, en medio
		row.frame.Visible = true
		local prize = if info.status == "new" then nil elseif info.reward then IconosTexto.premio(info.reward) elseif npc.repeatable then IconosTexto.texto("tuercas") else nil
		paintRowIcons(row, IconosTexto.personaje(npc.id) or "questAvailable", prize)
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
local drawnFace = nil -- cara en 2D cuando no hay modelo 3D que copiar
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
	if drawnFace then
		drawnFace:Destroy()
		drawnFace = nil
	end
	if not headGroup then -- personaje lejos o sin cargar: su cara dibujada, nunca un hueco
		drawnFace = Ui.icon(portraitView, IconosTexto.personaje(npcId) or "talk", { Name = "Cara", Size = UDim2.fromScale(0.9, 0.9), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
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

-- En pantallas estrechas la caja mide menos de ancho y lo que haga falta de alto: así no se encoge entera y la letra
-- no baja de 14 píxeles reales (a 320 de ancho se quedaba en 9,5; Codex, 25-12).
local function fitDialog()
	local wide = math.min(760, math.floor((Ui.available(dialog).X - 18) / 0.58))
	local narrow = wide < 760
	local face, left, letter = if narrow then 104 else 150, if narrow then 132 else 182, if narrow then 26 else 24
	portraitView.Parent.Size = UDim2.fromOffset(face, face)
	nameTab.Position = UDim2.fromOffset(left - 6, -26)
	dialogText.TextSize = letter
	dialogText.Position = UDim2.fromOffset(left, 26)
	dialogText.Size = UDim2.new(1, -left - 28, 1, -64)
	pageLabel.Position = UDim2.new(0, left, 1, -32)
	local tall = 176
	if narrow then
		local need = game:GetService("TextService"):GetTextSize(dialogText.Text, letter, Enum.Font.FredokaOne, Vector2.new(wide - left - 32, 2000))
		tall = math.max(tall, math.ceil(need.Y * 1.12) + 68)
	end
	dialog.Size = UDim2.fromOffset(wide, tall)
end

local function showPage(index)
	talk.page = index
	talk.token += 1
	local token = talk.token
	local text = talk.pages[index]
	dialogText.Text = text
	fitDialog()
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
	-- Mientras habla un personaje, Bujía se calla y esconde su caja (BujiaDialogue mira este atributo).
	dialog:GetPropertyChangedSignal("Visible"):Connect(function()
		game:GetService("Players").LocalPlayer:SetAttribute("DialogoNpc", dialog.Visible or nil)
	end)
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
	Ui.onResize(dialog, function() -- girar el móvil con alguien hablando
		if dialog.Visible then
			fitDialog()
		end
	end)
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
	local levelBox = Ui.frame(gui, { Name = "Nivel", Size = UDim2.fromOffset(183, 48), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -14), BackgroundColor3 = RGB(110, 60, 200) })
	-- El nivel comparte borde y material con los contadores.
	Ui.scaled(levelBox)
	levelLabel = Ui.text(levelBox, { Size = UDim2.new(1, -12, 0, 18), Position = UDim2.fromOffset(6, 3), TextColor3 = GOLD })
	local levelBack = Ui.make("Frame", levelBox, { Size = UDim2.new(1, -12, 0, 8), Position = UDim2.fromOffset(6, 23), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0 })
	Ui.make("UICorner", levelBack, { CornerRadius = UDim.new(1, 0) })
	levelBar = Ui.make("Frame", levelBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 })
	Ui.make("UICorner", levelBar, { CornerRadius = UDim.new(1, 0) })
	Ui.make("UIGradient", levelBar, { Color = ColorSequence.new(RGB(52, 217, 255), RGB(120, 240, 110)) })
	levelNote = Ui.text(levelBox, { Size = UDim2.new(1, -12, 0, 11), Position = UDim2.fromOffset(6, 33), TextStrokeTransparency = 1, TextColor3 = RGB(190, 185, 210) })
	require(script.Parent.Cabina).level(levelBox,levelLabel,levelBack,levelNote)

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
			-- justo debajo de la bandeja del menú (HudController publica dónde acaba). La medalla sobresale
			-- 20 px por arriba y 7 por la izquierda: bajo la bandeja (en vertical) deja ese hueco para que
			-- la estrella no toque Robots; arriba del todo, al lado del Menú, se queda como estaba.
			local below = player:GetAttribute("MenuAbajo") or 200
			levelBox.AnchorPoint = Vector2.new(0, 0)
			levelBox.Position = UDim2.fromOffset((player:GetAttribute("MenuX") or 84) + (if below > 0 then 7 else 0), below + (if below > 0 then 28 else 8))
		else
			levelBox.AnchorPoint = Vector2.new(0, 1)
			levelBox.Position = UDim2.new(0, 18, 1, -24)
		end
		levelBox.Visible = show
	end
	HudLayout.Changed:Connect(placeLevel)
	player:GetAttributeChangedSignal("MenuAbierto"):Connect(placeLevel)
	player:GetAttributeChangedSignal("MenuAbajo"):Connect(placeLevel)
	placeLevel()
	Ui.scaled(panel, true)
	Ui.canvas(panel)
	local header = Ui.make("Frame", panel, { Name = "Cabecera", Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = COLORS.green, BorderSizePixel = 0 })
	Ui.header(header, "tasks", "Misiones")
	Ui.close(panel, function()
		panel.Visible = false
	end)
	tuercasLabel = Ui.text(panel, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 54) })
	list = Ui.make("ScrollingFrame", panel, {
		Size = UDim2.new(1, -16, 1, -92), Position = UDim2.fromOffset(10, 84), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	Ui.make("UIListLayout", list, { Padding = UDim.new(0, 9), SortOrder = Enum.SortOrder.LayoutOrder })
	Ui.make("UIPadding", list, { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 5) })

	EncargosController.monta(list, panel, function()
		panel.Visible = true
		closeDialog()
		player:SetAttribute("OpenPanel", "Misiones")
	end, reveal)

	-- Se cierre como se cierre (X, un diálogo, otra ventana), al ocultarse suelta OpenPanel, y solo si sigue
	-- siendo suyo. Con la X se quedaba puesto y ya no se podía picar (Codex, 25-12).
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not panel.Visible and player:GetAttribute("OpenPanel") == "Misiones" then
			player:SetAttribute("OpenPanel", nil)
		end
	end)
	-- Solo un panel de la derecha abierto a la vez.
	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if player:GetAttribute("OpenPanel") == "Robots" then
			panel.Visible = false
			closeDialog()
		end
	end)

	-- Diálogo abajo, en el centro.
	buildDialog(gui)

	CrateOpening.start() -- cajas de robot y robots de regalo
	gui.Parent = player:WaitForChild("PlayerGui")

	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(newState)
		state = newState
		refreshList()
		EncargosController.pinta(state)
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
	CollectionService:GetInstanceAddedSignal("QuestNpc"):Connect(paintNpc)
end

return QuestController
