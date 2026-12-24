-- La Estirpe en pantalla (ver Config/Legacy y LegacyService).
--   * Se abre con el ProximityPrompt del altar (etiqueta "LegacyAltar") o con LegacyController.open().
--   * Pestaña "Relevo": eliges heredero (3), pieza nueva del taladro (3) y el robot reliquia
--     que te llevas. Enseña los mutadores de la Era que viene. Hay que confirmar dos veces.
--   * Pestaña "Linaje": tu héroe de ahora, sus piezas, y todos tus antepasados.
--   * Al dar el relevo sale la escena (LegacyScene: cinco pasos junto al altar) y cambia la estatua.
--   * Estatua del mentor: tu último antepasado, en la peana del altar. Solo la ves tú.
--   * Efectos de las piezas: onda sísmica (anillo) y eslabón saltarín (rayo), por "LegacyFx".
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Legacy = require(Shared.Config.Legacy)
local Miners = require(Shared.Config.Miners)
local Models = require(Shared.Models)
local Figures = require(Shared.Figures)
local Ui = require(script.Parent.Ui)
local LegacyScene = require(script.Parent.LegacyScene)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GOLD, SOFT = RGB(255, 214, 90), RGB(200, 195, 220)
local STONE = RGB(150, 148, 160)

local LegacyController = {}
local legacyRemote
local gui, panel, title, passPage, treePage, lockLabel, eraLabel, passButton, passLabel, messageLabel, relicList, treeList
local raceLabel, lessonLabel, forgeList
local heirCards, pieceCards = {}, {}
local banner, bannerText
local bannerShows = 0
local info = nil
local choice = { heir = nil, piece = nil, relic = nil }
local armed = false -- primera pulsación de "Dar el relevo" hecha
local statues = {} -- [altar] = modelo de la estatua

local function traitText(id)
	local trait = Legacy.traitById[id]
	return trait and (trait.name .. ": " .. trait.text) or "Sin rasgo (primer héroe)"
end

local function pieceText(id, level)
	local piece = Legacy.pieceById[id]
	return string.format(piece.text, piece.value(level))
end

local function mutatorText(list)
	local out = {}
	for _, id in list do
		local mutator = Legacy.mutatorById[id]
		if mutator then
			table.insert(out, mutator.name .. " (" .. mutator.text .. ")")
		end
	end
	return #out > 0 and table.concat(out, " · ") or "ninguno"
end

------------------------------------------------------------------ ESTATUA DEL MENTOR
local function buildStatue(altar, ancestor)
	if statues[altar] then
		statues[altar]:Destroy()
		statues[altar] = nil
	end
	local cf = altar:GetAttribute("MentorCF")
	if not ancestor or typeof(cf) ~= "CFrame" then
		return
	end
	-- Solo el muñeco: la peana ya es del altar.
	local stone = Figures.STONE
	local m = Figures.build(nil, cf, { stone, Models.dark(stone, 0.25), stone }, Enum.Material.Slate)
	m.Name = "Mentor"
	Models.box(m, 0.7, 0.7, 0.7, cf * Figures.HAND * CFrame.new(0, 0.15, 0), Models.dark(stone, 0.25), { Material = Enum.Material.Slate })
	Models.box(m, 0.4, 0.5, 0.4, cf * Figures.HAND * CFrame.new(0, 0.75, 0), GOLD, { Material = Enum.Material.Metal })
	local head = m.PrimaryPart
	local tag = Ui.make("BillboardGui", head, { Size = UDim2.fromOffset(260, 44), StudsOffsetWorldSpace = Vector3.new(0, 4.0, 0), AlwaysOnTop = false, MaxDistance = 70 })
	Ui.text(tag, { Size = UDim2.fromScale(1, 0.55), Text = ancestor.name, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Center })
	Ui.text(tag, { Size = UDim2.fromScale(1, 0.45), Position = UDim2.fromScale(0, 0.55), Text = "Tu mentor · Generación " .. ancestor.gen, TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Center })
	m.Parent = altar
	statues[altar] = m
end

local function refreshStatues()
	local lineage = info and info.lineage or {}
	local last = lineage[#lineage]
	for _, altar in CollectionService:GetTagged("LegacyAltar") do
		buildStatue(altar, last)
	end
	-- En el paseo de los mentores (lo pone el servidor para todos) el tuyo sobra: ya está en la peana.
	local walk = workspace:FindFirstChild("Mentores")
	local mine = walk and walk:FindFirstChild(tostring(player.UserId))
	if mine then
		mine:Destroy()
	end
end

------------------------------------------------------------------ PINTAR
local function select(cards, index)
	for i, card in cards do
		card.stroke.Thickness = i == index and 4 or 0
	end
end

-- Dibujo del talento o de la pieza en la esquina de la tarjeta; solo se rehace si cambia.
local function paintIcon(card, name)
	if card.iconName == name then
		return
	end
	if card.icon then
		card.icon:Destroy()
	end
	card.iconName = name
	card.icon = Ui.icon(card.frame, name, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(6, 7) })
end

local function refresh()
	if not info then
		return
	end
	title.Text = string.format("La Estirpe · %s · Generación %d · Era %d", info.name, info.gen, info.era)
	lockLabel.Visible = not info.can
	lockLabel.Text = "Consigue el último taladro (la Barrena Infinita) y podrás pasárselo a tu heredero. No pierdes tu nivel, tu Robodéx, tus vales, tus tuercas ni lo comprado con Robux."
	for i, card in heirCards do
		local heir = info.offer.heirs[i]
		card.frame.Visible = heir ~= nil
		if heir then
			local trait = Legacy.traitById[heir.trait]
			card.name.Text = heir.name
			card.sub.Text = trait.name
			paintIcon(card, "talent" .. tostring(heir.trait))
			card.text.Text = trait.text
		end
	end
	for i, card in pieceCards do
		local id = info.offer.pieces[i]
		card.frame.Visible = id ~= nil
		if id then
			local level = info.pieces[id] or 0
			card.name.Text = Legacy.pieceById[id].name
			card.sub.Text = level > 0 and string.format("Nivel %d  ▶  %d", level, level + 1) or "Pieza nueva"
			card.text.Text = pieceText(id, level + 1)
			paintIcon(card, "trait" .. tostring(id))
		end
	end
	select(heirCards, choice.heir)
	select(pieceCards, choice.piece)
	eraLabel.Text = string.format("Era %d: tus golpes rinden un %d %% menos, las menas valen un %d %% más. Mutadores: %s",
		info.era + 1, math.floor(100 - 100 / (1 + Legacy.ERA_HARDNESS * (info.era + 1)) + 0.5), math.floor(Legacy.ERA_VALUE * (info.era + 1) * 100 + 0.5), mutatorText(info.offer.mutators))
	local ready = info.can and choice.heir and choice.piece
	passButton.BackgroundColor3 = ready and COLORS.green or COLORS.grey
	passLabel.Text = armed and "¿Seguro? Pulsa otra vez" or "Dar el relevo"

	-- Robots que puedes llevarte como reliquia
	for _, child in relicList:GetChildren() do
		if child:IsA("GuiButton") or child.Name == "SinRobots" then
			child:Destroy()
		end
	end
	if #info.relics == 0 then
		local empty = Ui.text(relicList, { Size = UDim2.new(1, -12, 0, 40), TextScaled = false, TextSize = 16, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = RGB(200, 194, 220) })
		empty.Name = "SinRobots"
		empty.Text = "No tienes robots que llevarte. Consigue uno en las geodas o en las misiones."
	end
	local rank = {}
	for i, key in Miners.RARITY_ORDER do
		rank[key] = i
	end
	table.sort(info.relics, function(a, b) -- primero los más raros y los más subidos
		local ra, rb = rank[Miners.byId[a.id].rarity] or 0, rank[Miners.byId[b.id].rarity] or 0
		if ra ~= rb then
			return ra > rb
		end
		if a.level ~= b.level then
			return a.level > b.level
		end
		return a.id < b.id
	end)
	for i, relic in info.relics do
		if i > 24 then
			break
		end
		local def = Miners.byId[relic.id]
		local rarity = Miners.RARITY[def.rarity]
		local button, label = Ui.button(relicList, { Size = UDim2.fromOffset(150, 40), BackgroundColor3 = rarity and rarity.color or COLORS.row, LayoutOrder = i }, nil, function()
			choice.relic = choice.relic ~= relic.id and relic.id or nil
			armed = false
			refresh()
		end)
		label.Text = string.format("%s%s", def.name, relic.level > 0 and (" +" .. relic.level) or "")
		Ui.icon(button, "robot", { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0) })
		label.Size, label.Position = UDim2.new(1, -42, 1, -12), UDim2.fromOffset(36, 6)
		Ui.make("UIStroke", button, { Color = Color3.new(1, 1, 1), Thickness = choice.relic == relic.id and 4 or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	end

	-- Linaje
	for _, child in treeList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local function row(order, name, line1, line2, color)
		local frame = Ui.frame(treeList, { Size = UDim2.new(1, -12, 0, 62), BackgroundColor3 = COLORS.row, LayoutOrder = order })
		Ui.make("Frame", frame, { Size = UDim2.new(0, 8, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = color, BorderSizePixel = 0 })
		Ui.text(frame, { Size = UDim2.new(0.34, 0, 0, 24), Position = UDim2.fromOffset(22, 6), Text = name, TextColor3 = color })
		Ui.text(frame, { Size = UDim2.new(0.62, 0, 0, 20), Position = UDim2.new(0.37, 0, 0, 8), Text = line1, TextStrokeTransparency = 1 })
		Ui.text(frame, { Size = UDim2.new(1, -34, 0, 18), Position = UDim2.fromOffset(22, 36), Text = line2, TextColor3 = SOFT, TextStrokeTransparency = 1 })
	end
	local pieces = {}
	for id, level in info.pieces do
		table.insert(pieces, string.format("%s nv. %d (%s)", Legacy.pieceById[id].name, level, pieceText(id, level)))
	end
	table.sort(pieces)
	row(0, info.name .. " (tú)", traitText(info.trait), "Taladro reliquia: " .. (#pieces > 0 and table.concat(pieces, " · ") or "aún sin piezas"), GOLD)
	-- La sombra del mentor y los ecos de la Era
	local mentor = info.lineage[#info.lineage]
	if mentor then
		local opened, total = 0, 0
		for _ in info.marks do
			opened += 1
		end
		for _ in mentor.marks or {} do
			total += 1
		end
		raceLabel.Text = string.format("Carrera contra %s: le has ganado %d de %d zonas abiertas (cada victoria da tuercas y 1 eco) · Ecos de la Era: %d",
			mentor.name, info.wins, math.min(opened, total), info.echoes)
	else
		raceLabel.Text = "Cuando des el relevo, correrás contra los tiempos de tu antepasado y saldrán ecos de la Era para mejorar tus piezas."
	end
	local lesson = info.lesson
	if lesson and lesson.done then
		lessonLabel.Text = string.format("Lecciones de %s: las %d superadas. «Ahora te toca a ti dejar marca.»", lesson.mentor, lesson.total)
	elseif lesson then
		lessonLabel.Text = string.format("Lección %d de %d de %s: %s (%d / %d) · premio: %d ecos y %d tuercas\n«%s»",
			lesson.step, lesson.total, lesson.mentor, lesson.text, lesson.progress, lesson.goal, lesson.reward.echoes, lesson.reward.tuercas, lesson.say)
	else
		lessonLabel.Text = ""
	end
	for _, child in forgeList:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	for id, level in info.pieces do
		local cost = Legacy.echoCost(level)
		local forgeButton, label = Ui.button(forgeList, { Size = UDim2.fromOffset(250, 34), BackgroundColor3 = info.echoes >= cost and COLORS.green or COLORS.grey }, nil, function()
			local ok, result = legacyRemote:InvokeServer("Forge", id)
			if ok then
				info = result
				refresh()
			end
		end)
		label.Text = string.format("%s nv. %d ▶ %d · %d ecos", Legacy.pieceById[id].name, level, level + 1, cost)
		Ui.icon(forgeButton, "trait" .. tostring(id), { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0) })
		label.Size, label.Position = UDim2.new(1, -42, 1, -12), UDim2.fromOffset(36, 6)
	end
	-- Cada bloque va debajo del anterior y el árbol ocupa lo que sobra: sin huecos si falta alguno.
	local y = 0
	for _, block in { { raceLabel, 38, raceLabel.Text ~= "" }, { lessonLabel, 40, lessonLabel.Text ~= "" }, { forgeList, 48, next(info.pieces) ~= nil } } do
		local object, height, shown = block[1], block[2], block[3]
		object.Visible = shown
		if shown then
			object.Position = UDim2.fromOffset(0, y)
			y += height
		end
	end
	treeList.Position = UDim2.fromOffset(0, y)
	treeList.Size = UDim2.new(1, 0, 1, -y)
	if #info.mutators > 0 then
		row(1, "Era " .. info.era, "Mutadores de esta Era", mutatorText(info.mutators), RGB(160, 230, 255))
	end
	for i = #info.lineage, 1, -1 do
		local a = info.lineage[i]
		local piece = Legacy.pieceById[a.piece]
		row(2 + #info.lineage - i, string.format("%d. %s", a.gen, a.name), traitText(a.trait),
			string.format("Rompió %d rocas en %d h %02d min y forjó: %s", a.rocks or 0, (a.minutes or 0) // 60, (a.minutes or 0) % 60, piece and piece.name or "?"), STONE)
	end
end

local function fetch()
	local ok, result = legacyRemote:InvokeServer("Info")
	if ok and result then
		info = result
		refresh()
		refreshStatues()
	end
end

local function showPage(tree)
	passPage.Visible = not tree
	treePage.Visible = tree
end

local function pass()
	if not info or not info.can then
		messageLabel.Text = "Aún no tienes el último taladro"
		return
	end
	if not choice.heir or not choice.piece then
		messageLabel.Text = "Elige heredero y pieza"
		return
	end
	if not armed then
		armed = true
		messageLabel.Text = choice.relic and "" or "Vas sin robot reliquia: elige uno si quieres llevártelo"
		refresh()
		return
	end
	armed = false
	local ok, result = legacyRemote:InvokeServer("Pass", choice)
	if ok then
		info = result
		choice = { heir = nil, piece = nil, relic = nil }
		panel.Visible = false
		refresh() -- la estatua nueva la pone playScene al acabar la escena
	else
		messageLabel.Text = type(result) == "string" and result or "No se ha podido dar el relevo"
		refresh()
	end
end

function LegacyController.open()
	armed = false
	messageLabel.Text = ""
	panel.Visible = true
	showPage(false)
	task.spawn(fetch)
end

function LegacyController.close()
	panel.Visible = false
end

------------------------------------------------------------------ ESCENA DEL RELEVO
local function playScene(data)
	for altar, statue in statues do -- la estatua nueva sale cuando acaba la escena
		statue:Destroy()
		statues[altar] = nil
	end
	LegacyScene.play(gui, data)
	task.spawn(fetch)
end

------------------------------------------------------------------ EFECTOS DE LAS PIEZAS
local function fxPart(size, cf, color)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	part.CFrame = cf
	part.Parent = workspace
	Debris:AddItem(part, 1)
	return part
end

local function onFx(kind, a, b)
	if kind == "wave" and typeof(a) == "Vector3" then
		local ring = fxPart(Vector3.new(0.4, 4, 4), CFrame.new(a) * CFrame.Angles(0, 0, math.pi / 2), RGB(255, 200, 90))
		ring.Shape = Enum.PartType.Cylinder
		ring.Transparency = 0.3
		TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.4, 26, 26), Transparency = 1 }):Play()
	elseif kind == "chain" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		local length = (b - a).Magnitude
		if length > 0.1 then
			local beam = fxPart(Vector3.new(0.35, 0.35, length), CFrame.lookAt((a + b) / 2, b), RGB(140, 230, 255))
			TweenService:Create(beam, TweenInfo.new(0.3), { Transparency = 1, Size = Vector3.new(0.05, 0.05, length) }):Play()
		end
	end
end

------------------------------------------------------------------ ARRANQUE
local function card(parent, x, onClick)
	local button = Ui.make("TextButton", parent, { Size = UDim2.fromOffset(268, 104), Position = UDim2.fromOffset(x, 26), BackgroundColor3 = COLORS.row, Text = "", AutoButtonColor = true, BorderSizePixel = 0 })
	Ui.make("UICorner", button, { CornerRadius = UDim.new(0, 10) })
	local stroke = Ui.make("UIStroke", button, { Color = GOLD, Thickness = 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local out = {
		frame = button, stroke = stroke,
		name = Ui.text(button, { Size = UDim2.new(1, -64, 0, 26), Position = UDim2.fromOffset(56, 6), TextColor3 = GOLD }),
		sub = Ui.text(button, { Size = UDim2.new(1, -64, 0, 18), Position = UDim2.fromOffset(56, 34), TextColor3 = RGB(160, 230, 255) }),
		text = Ui.text(button, { Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 56), TextScaled = false, TextSize = 14, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 1 }),
	}
	button.Activated:Connect(onClick)
	return out
end

function LegacyController.start()
	legacyRemote = remotes:WaitForChild("Legacy")
	gui = Ui.make("ScreenGui", nil, { Name = "DrillverseEstirpe", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 6 })

	panel = Ui.frame(gui, {
		Size = UDim2.fromOffset(860, 520), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	Ui.scaled(panel)
	require(script.Parent.Controles).window(panel,LegacyController.close)
	local header = Ui.make("Frame", panel, { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0 })
	title = Ui.text(header, { Size = UDim2.new(1, -270, 1, -12), Position = UDim2.fromOffset(14, 6), TextColor3 = GOLD })
	local _, passTab = Ui.button(header, { Size = UDim2.fromOffset(92, 34), Position = UDim2.new(1, -246, 0, 7), BackgroundColor3 = COLORS.green }, nil, function()
		showPage(false)
	end)
	passTab.Text = "Relevo"
	local _, treeTab = Ui.button(header, { Size = UDim2.fromOffset(92, 34), Position = UDim2.new(1, -148, 0, 7), BackgroundColor3 = COLORS.gold }, nil, function()
		showPage(true)
	end)
	treeTab.Text = "Linaje"
	local _, closeLabel = Ui.button(header, { Size = UDim2.fromOffset(36, 36), Position = UDim2.new(1, -42, 0, 6), BackgroundColor3 = COLORS.red }, nil, LegacyController.close)
	closeLabel.Text = "X"

	-- Página del relevo
	passPage = Ui.make("Frame", panel, { Size = UDim2.new(1, -24, 1, -60), Position = UDim2.fromOffset(12, 54), BackgroundTransparency = 1 })
	local heirRow = Ui.make("Frame", passPage, { Size = UDim2.new(1, 0, 0, 134), BackgroundTransparency = 1 })
	Ui.text(heirRow, { Size = UDim2.new(1, 0, 0, 22), Text = "1. Elige heredero: su rasgo cambia cómo juegas" })
	local pieceRow = Ui.make("Frame", passPage, { Size = UDim2.new(1, 0, 0, 134), Position = UDim2.fromOffset(0, 136), BackgroundTransparency = 1 })
	Ui.text(pieceRow, { Size = UDim2.new(1, 0, 0, 22), Text = "2. Forja una pieza para el taladro reliquia (se queda para siempre)" })
	for i = 1, 3 do
		heirCards[i] = card(heirRow, (i - 1) * 284, function()
			choice.heir = i
			armed = false
			refresh()
		end)
		pieceCards[i] = card(pieceRow, (i - 1) * 284, function()
			choice.piece = i
			armed = false
			refresh()
		end)
	end
	Ui.text(passPage, { Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 272), Text = "3. Llévate un robot como reliquia (conserva su nivel)" })
	relicList = Ui.make("ScrollingFrame", passPage, {
		Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 296), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(),
	})
	Ui.make("UIListLayout", relicList, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	Ui.make("UIPadding", relicList, { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) })
	eraLabel = Ui.text(passPage, { Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 356), TextScaled = false, TextSize = 14, TextWrapped = true, TextColor3 = RGB(255, 190, 140), TextStrokeTransparency = 1, TextYAlignment = Enum.TextYAlignment.Top })
	messageLabel = Ui.text(passPage, { Size = UDim2.new(1, -280, 0, 20), Position = UDim2.new(0, 0, 1, -40), TextColor3 = RGB(255, 140, 140) })
	passButton, passLabel = Ui.button(passPage, { Size = UDim2.fromOffset(260, 52), Position = UDim2.new(1, -262, 1, -60), BackgroundColor3 = COLORS.grey }, nil, pass)
	lockLabel = Ui.text(passPage, {
		Size = UDim2.new(1, -280, 0, 54), Position = UDim2.new(0, 0, 1, -62), TextScaled = false, TextSize = 14, TextWrapped = true,
		TextColor3 = SOFT, TextStrokeTransparency = 1, TextYAlignment = Enum.TextYAlignment.Top, Visible = false,
	})

	-- Página del linaje
	treePage = Ui.make("Frame", panel, { Size = UDim2.new(1, -24, 1, -60), Position = UDim2.fromOffset(12, 54), BackgroundTransparency = 1, Visible = false })
	raceLabel = Ui.text(treePage, { Size = UDim2.new(1, 0, 0, 36), TextScaled = false, TextSize = 14, TextWrapped = true, TextColor3 = RGB(160, 230, 255), TextStrokeTransparency = 1, TextYAlignment = Enum.TextYAlignment.Top })
	lessonLabel = Ui.text(treePage, { Size = UDim2.new(1, 0, 0, 38), Position = UDim2.fromOffset(0, 38), TextScaled = false, TextSize = 14, TextWrapped = true, TextColor3 = GOLD, TextStrokeTransparency = 1, TextYAlignment = Enum.TextYAlignment.Top })
	forgeList = Ui.make("ScrollingFrame", treePage, {
		Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 78), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(),
	})
	Ui.make("UIListLayout", forgeList, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) })
	treeList = Ui.make("ScrollingFrame", treePage, {
		Size = UDim2.new(1, 0, 1, -130), Position = UDim2.fromOffset(0, 130), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	})
	Ui.make("UIListLayout", treeList, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })

	-- Cartel para todo el servidor
	banner = Ui.frame(gui, { Size = UDim2.fromOffset(560, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), BackgroundColor3 = COLORS.ink, Visible = false }) -- solo se ve mientras baja
	Ui.scaled(banner)
	bannerText = Ui.text(banner, { Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD })

	gui.Parent = player:WaitForChild("PlayerGui")

	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who ~= player then
			return
		end
		local model = prompt:FindFirstAncestorWhichIsA("Model")
		while model and not CollectionService:HasTag(model, "LegacyAltar") do
			model = model:FindFirstAncestorWhichIsA("Model")
		end
		if model then
			LegacyController.open()
		end
	end)
	CollectionService:GetInstanceAddedSignal("LegacyAltar"):Connect(function()
		task.defer(refreshStatues)
	end)

	remotes:WaitForChild("LegacyPassed").OnClientEvent:Connect(function(data)
		task.spawn(playScene, data)
	end)
	remotes:WaitForChild("LegacyAnnounce").OnClientEvent:Connect(function(name, gen, era)
		-- Si llega con la escena del relevo (la tuya o la de este momento), espera a que acabe.
		task.wait(0.3)
		while LegacyScene.isPlaying() do
			task.wait(0.25)
		end
		bannerText.Text = string.format("¡%s ha dado el relevo! Generación %d, Era %d", name, gen, era)
		bannerShows += 1
		local mine = bannerShows
		banner.Visible = true
		TweenService:Create(banner, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
		task.delay(5, function()
			local away = TweenService:Create(banner, TweenInfo.new(0.4), { Position = UDim2.new(0.5, 0, 0, -60) })
			away:Play()
			away.Completed:Wait()
			if mine == bannerShows then -- si mientras tanto ha llegado otro aviso, se queda
				banner.Visible = false
			end
		end)
	end)
	remotes:WaitForChild("LegacyFx").OnClientEvent:Connect(onFx)

	task.spawn(fetch) -- para la estatua del mentor
end

return LegacyController
