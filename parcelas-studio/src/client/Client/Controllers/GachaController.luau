local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gacha = require(Shared.Config.Gacha)
local Miners = require(Shared.Config.Miners)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local Controls = require(script.Parent.Controles)
local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GOLD = RGB(255, 214, 90)

local GachaController = {}
local gachaRemote
local gui, panel, title, grid, oddsList, walletLabel, messageLabel
local sheet,guide
local claiming=false
local rollButtons, ticketToggle, dailyButton
local resultLayer, banner
local current = 1 -- geoda abierta
local info = nil
local useTickets = false
local cards = {}
local oddsMode = false -- la rejilla deja sitio a la lista de % por robot
local dexMode = false -- la rejilla enseña el Robodéx entero en vez de la geoda

local percent = Gacha.percent -- los mismos decimales en toda la pantalla: nada posible sale como 0 %

local function clock(seconds)
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 3600 then
		return string.format("%d h %02d min", seconds // 3600, seconds % 3600 // 60)
	end
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

------------------------------------------------------------------ MINIATURA 3D
local function loadView(view,robotId)
	local camera = Ui.make("Camera", view, { FieldOfView = 40 })
	view.CurrentCamera = camera
	local model = Models.miner(robotId)
	model:PivotTo(CFrame.new())
	model.Parent = view
	local cf, size = model:GetBoundingBox()
	local distance=math.max(size.X,size.Y,size.Z)*1.82
	camera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(distance*.49,distance*.25,-distance),cf.Position)
	return model
end
-- Solo los robots de las filas visibles mantienen cámara y malla.
local queued=false
local function queueCards()
	if queued then return end
	queued=true
	task.defer(function()
		queued=false
		if not grid then return end
		local first=grid.AbsolutePosition.Y
		local last=first+grid.AbsoluteSize.Y
		for id,card in cards do
			local frame=card.frame
			local y=frame.AbsolutePosition.Y
			local show=panel.Visible and grid.Visible and y<last+12 and y+frame.AbsoluteSize.Y>first-12
			if show and not card.view.CurrentCamera then
				loadView(card.view,id)
			elseif not show and card.view.CurrentCamera then
				card.view.CurrentCamera=nil
				for _,item in card.view:GetChildren() do
					if item:IsA("Model") or item:IsA("Camera") then item:Destroy() end
				end
			end
		end
	end)
end

local function viewport(parent,robotId,props,deferLoad)
	local view = Ui.make("ViewportFrame", parent, props)
	view.BorderSizePixel = 0
	view.Ambient = RGB(200, 200, 210)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-1, -1, -1)
	local model=if deferLoad then nil else loadView(view,robotId)
	return view, model
end

------------------------------------------------------------------ PINTAR
local opening = nil -- apertura en marcha: { alive, skip }
local lockedUntil = 0 -- tras cerrar, los botones de tirar esperan: un toque de antes no gasta otra vez
local rolling = false -- hay una tirada esperando respuesta del servidor
local function refresh()
	if not info then
		return
	end
	local capsule = Gacha.CAPSULES[current]
	if dexMode then
		local total = #Miners.list * 3
		local nextAt = (info.dex // Gacha.DEX_STEP + 1) * Gacha.DEX_STEP
		title.Text = string.format("Robodéx %d / %d · premio en %d", info.dex, total, nextAt - info.dex)
		title.TextColor3 = GOLD
	else
		title.Text = "Geoda Mecánica"
		title.TextColor3 = capsule.color
	end
	sheet.numbers(info)
	local vouchers=if info.tickets==1 then "1 vale" else tostring(info.tickets).." vales"
	local found=if info.dex==1 then "1 descubierto" else tostring(info.dex).." descubiertos"
	walletLabel.Text = string.format("%s monedas   ·   %s   ·   %s",NumberFormat(info.coins),vouchers,found)
	local price = info.prices[current]
	local unlocked = info.unlocked[current]
	for _, item in rollButtons do
		local count = item.count
		if not unlocked then
			item.label.Text = "Cerrada"
		elseif useTickets then
			item.label.Text = "Taladrar  •  1 vale"
		else
			item.label.Text = "Taladrar  •  "..NumberFormat(price).." monedas"
		end
		local can = unlocked and ((useTickets and info.tickets >= count) or (not useTickets and info.coins >= price * count))
		-- Estados del botón: abriendo / cerrada / no te llega (dice cuánto falta) / listo.
		if rolling then
			item.label.Text = "Abriendo…"
		elseif unlocked and not can then
			if useTickets then
				item.label.Text = "Necesitas un vale"
			else
				item.label.Text = "Faltan "..NumberFormat(price-info.coins).." monedas"
			end
		end
		item.button.BackgroundColor3 = (can and not rolling) and COLORS.green or COLORS.grey
	end
	ticketToggle.label.Text = useTickets and "Pagar con monedas" or "Pagar con vales"
	ticketToggle.button.BackgroundColor3 = useTickets and COLORS.gold or COLORS.blue
	guide.Text = if not unlocked then "Explora esta región para abrirla"
		elseif useTickets and info.tickets>0 or not useTickets and info.coins>=price then "Pulsa Taladrar"
		elseif info.tickets>0 then "Tienes un vale disponible"
		elseif info.dailyIn<=0 then "Recoge tu vale gratis"
		else "Un vale cada "..Gacha.PLAYTIME_MINUTES.." min"
	dailyButton.label.Text = info.dailyIn <= 0 and "¡Vale diario gratis!" or ("Diario en " .. clock(info.dailyIn))
	dailyButton.button.BackgroundColor3 = info.dailyIn <= 0 and COLORS.green or COLORS.grey
	-- Los que ya tienes
	local owned = info.dexOwned or {}
	for id, card in cards do
		local any=false
		for suffix, mark in card.marks do
			local has=owned[id..suffix]==true
			any=any or has
			mark.TextTransparency=if has then 0 else .7
		end
		card.owned.Visible=any
		card.frame.LayoutOrder=card.order+(if any then 0 else 1000)
		-- ImageColor3 también tiñe el fondo del propio ViewportFrame. El campo
		-- claro es un hermano, para que se distinga el contorno del robot.
		card.view.ImageColor3=if any then Color3.new(1,1,1) else RGB(20,31,56)
		card.view.BackgroundTransparency=1
		card.plate.BackgroundColor3=if any then card.tint:Lerp(COLORS.ink,.72) else card.tint:Lerp(RGB(205,229,248),.77)
		card.name.Text=if any then card.realName else card.rarity
	end
end

-- Lista de % por robot y variante, para la próxima tirada.
local function fillOdds()
	sheet.page(current,dexMode,oddsMode)
	queueCards()
	if not oddsMode or not info then
		return
	end
	for _, child in oddsList:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local rows, order = {}, {}
	for _, item in Gacha.outcomes(current, info.luck, info.sinceE, info.sinceL) do
		if not rows[item.base] then
			rows[item.base] = { rarity = item.rarity }
			table.insert(order, item.base)
		end
		rows[item.base][item.mutation or "N"] = item.chance * info.geodes[current].miner / 100
	end
	local function add(index, color, texts)
		local row = Ui.make("Frame", oddsList, { Size = UDim2.new(1, -12, 0, 26), BackgroundColor3 = COLORS.row, BorderSizePixel = 0, LayoutOrder = index })
		for i, text in texts do
			Ui.text(row, {
				Size = if i == 1 then UDim2.new(0.34, -8, 1, -4) else UDim2.new(0.22, -6, 1, -4), Position = if i == 1 then UDim2.fromOffset(8, 2) else UDim2.new(0.34 + (i - 2) * 0.22, 0, 0, 2),
				Text = text, TextColor3 = color, TextXAlignment = if i == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
			})
		end
	end
	local geo=info.geodes[current]
	add(-200,GOLD,{"Turbo","60 s","+50 %",percent(geo.speed)})
	add(-199,GOLD,{"Minerales","60 s","+50 %",percent(geo.ores)})
	add(-198,RGB(132,244,226),{"Minirrobot","Total","",percent(geo.miner)})
	add(-197,RGB(251,170,215),{"Especial","Nuevo","",percent(geo.combat)})
	add(-196,RGB(174,217,248),{"Suerte","×"..string.format("%.2f",info.luck),"",""})
	add(-195,RGB(174,217,248),{"Garantía","Épico",info.pity.E.." más",""})
	add(-194,RGB(174,217,248),{"Garantía","Legendario",info.pity.L.." más",""})
	for i,key in Gacha.ORDER do
		local rarity=Miners.RARITY[key]
		add(i-190,rarity.color,{rarity.name,"Minirrobot","",percent(info.odds[key]*geo.miner/100)})
	end
	local pool = info.geodes[current].pool
	for i,id in pool do
		add(-i,GOLD,{require(Shared.Config.Brainbots).byId[id].name,"Especial","",percent(info.geodes[current].combat/#pool)})
	end
	add(0, GOLD, { "Robot", "Normal", "Dorado", "Arcoíris" })
	for i = #order, 1, -1 do -- de lo más raro a lo más común
		local id = order[i]
		local row = rows[id]
		local owned = info.dexOwned or {}
		local known = owned[id] or owned[id .. "+G"] or owned[id .. "+A"]
		add(#order - i + 1, Miners.RARITY[row.rarity].color, { if known then Miners.byId[id].name else "??? " .. Miners.RARITY[row.rarity].name, percent(row.N or 0), percent(row.G or 0), percent(row.A or 0) })
	end
end

local pendingRoll
local showOpening -- más abajo
local function fetch()
	local called,ok,result=pcall(gachaRemote.InvokeServer,gachaRemote,"Info")
	if not called or not ok or type(result)~="table" then
		if panel.Visible and not info then messageLabel.Text="No hay conexión. Vuelve a abrir la geoda." end
		return
	end
	if not rolling and not claiming and (not info or result.serial>=info.serial) then
		if not info then messageLabel.Text="" end
		local changed = not info or info.luck~=result.luck or info.serial~=result.serial or info.sinceE~=result.sinceE or info.sinceL~=result.sinceL
			or table.concat(result.geodes[current].pool,",")~=table.concat(info.geodes[current].pool,",")
		info = result
		refresh()
		if changed then
			fillOdds()
		end
		if info.pending and not opening and not rolling and panel.Visible then
			pendingRoll=nil
			showOpening(info.pending, nil) -- se cortó antes de verlo: ya es tuyo, aquí está
		end
	end
end

local function fillGrid()
	for _, card in cards do
		card.frame:Destroy()
	end
	table.clear(cards)
	if not dexMode then return end
	grid.CanvasPosition=Vector2.zero
	local ids = {}
	if dexMode then
		for _, def in Miners.list do
			table.insert(ids, def.id)
		end
		table.sort(ids, function(x, y)
			local dx, dy = Miners.byId[x], Miners.byId[y]
			local rx, ry = Miners.RARITY[dx.rarity].order, Miners.RARITY[dy.rarity].order
			if rx ~= ry then
				return rx > ry
			end
			return dx.order < dy.order
		end)
	else
		for _, key in { "M", "L", "E", "R", "PC", "C" } do
			for _, id in Miners.capsulePool[current][key] or {} do
				table.insert(ids, id)
			end
		end
	end
	for order, id in ids do
		local def = Miners.byId[id]
		local rarity = Miners.RARITY[def.rarity]
		local frame = Ui.frame(grid, { BackgroundColor3 = COLORS.row, LayoutOrder = order })
		Ui.make("Frame", frame, { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = rarity.color, BorderSizePixel = 0 })
		local plate=Ui.make("Frame",frame,{Name="Fondo",Size=UDim2.new(1,-8,1,-44),Position=UDim2.fromOffset(4,8),BorderSizePixel=0})
		Ui.make("UICorner",plate,{CornerRadius=UDim.new(0,8)})
		Ui.make("UIGradient",plate,{Rotation=95,Color=ColorSequence.new(Color3.new(1,1,1),RGB(123,158,208))})
		local view = viewport(frame, id, { Size = UDim2.new(1, -8, 1, -44), Position = UDim2.fromOffset(4, 8), BackgroundTransparency = 1, BackgroundColor3 = RGB(226, 232, 244) },true)
		Ui.make("UICorner", view, { CornerRadius = UDim.new(0, 8) })
		local name = Ui.text(frame, { Size = UDim2.new(1, -6, 0, 16), Position = UDim2.new(0, 3, 1, -36), Text = def.name, TextXAlignment = Enum.TextXAlignment.Center })
		local card = { frame=frame, view=view, name=name, realName=def.name, plate=plate, tint=rarity.color, rarity=rarity.name, order=order }
		card.owned = Ui.icon(frame, "check", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -25, 0, 7), Visible = false })
		if dexMode then
			-- Tres marcas: normal, dorado y arcoíris.
			card.marks = {}
			for i, item in { { "", Color3.new(1, 1, 1) }, { "+G", Miners.MUTATIONS.G.color }, { "+A", Miners.MUTATIONS.A.color } } do
				card.marks[item[1]] = Ui.text(frame, { Size = UDim2.fromOffset(18, 16), Position = UDim2.new(0.5, -27 + (i - 1) * 18, 1, -18), Text = "★", TextColor3 = item[2], TextXAlignment = Enum.TextXAlignment.Center })
			end
		else
			Ui.text(frame, { Size = UDim2.new(1, -6, 0, 13), Position = UDim2.new(0, 3, 1, -18), Text = rarity.name, TextColor3 = rarity.color, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 1 })
		end
		cards[id] = card
	end
	queueCards()
end

------------------------------------------------------------------ APERTURA
local function closeResults()
	if opening then
		opening.alive = false
		opening = nil
	end
	resultLayer.Visible = false
	panel:SetAttribute("Revelando",nil)
	resultLayer:ClearAllChildren()
	lockedUntil = os.clock() + 0.4
	task.delay(0.45, refresh)
end

local function clearLayer(dim)
	resultLayer:ClearAllChildren()
	resultLayer.BackgroundTransparency = dim or 0.35
	resultLayer.Visible = true
	panel:SetAttribute("Revelando",true)
	-- Tapa el panel entero: ningún toque llega a los botones de debajo.
	return Ui.make("TextButton", resultLayer, { Name = "Saltar", Selectable=false, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Active = true, ZIndex = 1 })
end

-- Espera s segundos o hasta que el jugador salte. false = ya no hay apertura.
local function hold(run, seconds)
	local stop = os.clock() + seconds
	while run.alive and not run.skip and os.clock() < stop do
		task.wait()
	end
	return run.alive
end
local function once(callback)
	local used = false
	return function()
		if not used then
			used = true
			callback()
		end
	end
end

-- Todos los de una tirada de diez (o lo que quedó sin ver al desconectarse).
local function summary(run, results, heading)
	local cover = clearLayer()
	local count = #results
	local columns = math.min(count, 5)
	local w, h = 150, 206
	local holder = Ui.make("Frame", resultLayer, {
		Size = UDim2.fromOffset(columns * (w + 10), math.ceil(count / columns) * (h + 10)), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46), BackgroundTransparency = 1, ZIndex = 2,
	})
	Ui.scaled(holder)
	local news = 0
	for _, result in results do
		news += result.new and 1 or 0
	end
	Ui.text(resultLayer, { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 24), Text = heading .. (if news > 0 then string.format(" · %d nuevos", news) else ""), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = GOLD, ZIndex = 2 })
	local _, close = Ui.button(resultLayer, { Size = UDim2.fromOffset(200, 50), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), BackgroundColor3 = COLORS.green, ZIndex = 3 }, nil, once(closeResults))
	close.Text, close.ZIndex = "Cerrar", 4
	run.skip = false
	cover.Activated:Connect(function()
		run.skip = true -- salen todas de golpe
	end)
	for i, result in results do
		if not run.alive then
			return
		end
		local def = Miners.byId[result.id]
		if not def then
			continue
		end
		local rarity = Miners.RARITY[def.rarity]
		local mutation = def.mutation and Miners.MUTATIONS[def.mutation]
		local col, row = (i - 1) % columns, (i - 1) // columns
		local center = Enum.TextXAlignment.Center
		local card = Ui.frame(holder, { Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(col * (w + 10), row * (h + 10)), BackgroundColor3 = COLORS.panel, ZIndex = 2 })
		Ui.make("Frame", card, { Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = rarity.color, BorderSizePixel = 0, ZIndex = 2 })
		viewport(card, result.id, { Size = UDim2.new(1, -10, 0, 108), Position = UDim2.fromOffset(5, 12), BackgroundColor3 = rarity.color:Lerp(COLORS.ink, 0.7), ZIndex = 2 })
		Ui.text(card, { Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 124), Text = def.name, TextXAlignment = center, ZIndex = 3 })
		Ui.icon(card, "rarity" .. rarity.order, { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(6, 146), ZIndex = 3 })
		Ui.text(card, { Size = UDim2.new(1, -32, 0, 16), Position = UDim2.fromOffset(26, 147), Text = rarity.name, TextColor3 = rarity.color, TextXAlignment = center, ZIndex = 3 })
		Ui.text(card, { Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 166), Text = if mutation then "★ " .. mutation.name .. " x" .. mutation.mult elseif result.new then "¡NUEVO!" else "Otro igual", TextColor3 = if mutation then mutation.color elseif result.new then GOLD else RGB(196, 210, 226), TextXAlignment = center, ZIndex = 3 })
		Ui.text(card, { Size = UDim2.new(1, -8, 0, 14), Position = UDim2.fromOffset(4, 186), Text = Gacha.percent(result.chance or 0) .. (if result.forced then " · garantía" else ""), TextColor3 = RGB(196, 210, 226), TextXAlignment = center, TextStrokeTransparency = 1, ZIndex = 3 })
		if not run.skip then
			if not Ui.reducedMotion() then
				local scale = Ui.make("UIScale", card, { Scale = 0.2 })
				TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			hold(run, if rarity.order >= 4 then 0.45 else 0.14) -- los tiempos de Audio.client
		end
	end
end

-- Enseña una operación ya entregada. before = { luck, sinceE, sinceL } de antes de pagar (nil si
-- viene de otra sesión: entonces va directa al resumen).
function showOpening(last, before)
	closeResults()
	local run = { alive = true, skip = false }
	opening = run
	local seen = once(function()
		task.spawn(function()
			for _ = 1, 3 do -- el servidor contesta false si está ocupado con otra petición
				local ok, done = pcall(gachaRemote.InvokeServer, gachaRemote, "Seen", last.op)
				if ok and done then
					return
				end
				task.wait(0.5)
			end
		end)
	end)
	local function play()
		local results=last.results
		if #results>1 or not results[1].kind then
			summary(run,results,"Tus robots")
			run.finished = true
			seen()
			return
		end
		local cover=clearLayer(.025)
		cover.Selectable=false
		require(script.Parent.GeodaEscena)(resultLayer,run,results[1],seen,closeResults,not before)
	end
	task.spawn(function()
		local ok, err = pcall(play)
		if not ok then -- un fallo del dibujo no deja la pantalla tapada: el robot ya está entregado
			warn("[Geodas] apertura:", err)
			if opening == run then
				closeResults()
			end
		end
	end)
end

local function say(text)
	messageLabel.Text = text or ""
	task.delay(3, function()
		if messageLabel.Text == text then
			messageLabel.Text = ""
		end
	end)
end

pendingRoll = nil -- petición sin respuesta: se repite con el MISMO número y no cobra dos veces
local function roll(count)
	if rolling or claiming or opening or not info or os.clock() < lockedUntil or not panel.Visible then
		return false
	end
	rolling = true
	refresh() -- botones en «Abriendo…» mientras contesta el servidor
	if pendingRoll and (pendingRoll.arg.capsule~=current or pendingRoll.arg.tickets~=useTickets) then
		pendingRoll=nil
	end
	local ask = pendingRoll or {
		arg = { serial=info.serial, pool=table.concat(info.geodes[current].pool,","), luck=info.luck, op = HttpService:GenerateGUID(false), capsule = current, count = count, tickets = useTickets, price = info.prices[current] * count },
		before = { luck = info.luck, sinceE = info.sinceE, sinceL = info.sinceL },
	}
	pendingRoll = ask
	local called, ok, result, last
	for _ = 1, 3 do
		called, ok, result, last = pcall(gachaRemote.InvokeServer, gachaRemote, "Roll", ask.arg)
		if called and (ok or type(result) == "string") then
			break
		end
		task.wait(0.6)
	end
	rolling = false
	if called and (ok or type(result) == "string") then
		pendingRoll = nil
	end
	if called and ok and type(result) == "table" then
		info = result
		refresh()
		fillOdds()
		if type(last) == "table" then
			showOpening(last, ask.before)
		end
		return true
	end
	refresh() -- no ha salido: los botones vuelven a su estado
	say(called and type(result) == "string" and result or "Sin respuesta. Pulsa otra vez: no se cobra dos veces")
	task.spawn(fetch) -- por si cambió el precio o el saldo
	return false
end

------------------------------------------------------------------ ABRIR Y CERRAR
function GachaController.open(capsuleId, dex)
	current = capsuleId or current
	dexMode = dex == true
	panel.Visible = true
	oddsMode = oddsMode and not dexMode
	fillGrid()
	fillOdds()
	refresh()
	task.spawn(fetch)
end

function GachaController.close()
	closeResults()
	panel.Visible = false
end

------------------------------------------------------------------ ARRANQUE
function GachaController.start()
	gachaRemote = remotes:WaitForChild("Gacha")
	gui = Ui.make("ScreenGui", nil, { Name = "DrillverseCapsulas", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50 })

	panel = Ui.frame(gui, {
		Size = UDim2.fromOffset(880, 520), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = COLORS.panel, Visible = false, Active = true,
	})
	local function back()
		dexMode,oddsMode=false,false
		GachaController.open(current)
	end
	Controls.window(panel,function()
		if dexMode or oddsMode then back() else GachaController.close() end
	end)
	panel:SetAttribute("AnimarEntrada",true)
	sheet = require(script.Parent.GeodaPanel).create(gui,panel,{
		region=function(region)
			if not rolling then oddsMode=false GachaController.open(region) end
		end,
		close=GachaController.close,
		dex=function() if not rolling then GachaController.open(current,not dexMode) end end,
		back=back,
		odds=function()
			if rolling then return end
			oddsMode=true
			oddsList.CanvasPosition=Vector2.zero
			fillOdds()
			refresh()
		end,
		roll=function() if not (oddsMode or dexMode) then roll(1) end end,
		toggle=function()
			if rolling then return end
			useTickets=not useTickets
			refresh()
		end,
		daily=function()
			if rolling or claiming or opening then return end
			claiming=true
			local called,ok,result=pcall(gachaRemote.InvokeServer,gachaRemote,"Daily")
			claiming=false
			if called and ok and type(result)=="table" then
				info=result
				useTickets=true
				refresh()
			elseif called then say(type(result)=="string" and result or "El vale aún no está listo")
			else say("No ha llegado respuesta. Comprueba el saldo.") end
		end,
	})
	title,grid,oddsList,guide=sheet.title,sheet.grid,sheet.list,sheet.guide
	walletLabel,messageLabel=sheet.wallet,sheet.message
	rollButtons,ticketToggle,dailyButton={sheet.roll},sheet.toggle,sheet.daily
	sheet.roll.count=1
	sheet.page(current,false,false)
	grid:GetPropertyChangedSignal("CanvasPosition"):Connect(queueCards)
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueCards)
	grid.UIGridLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(queueCards)
	panel:GetPropertyChangedSignal("Visible"):Connect(queueCards)

	-- Capa de resultados y cartel de avisos
	resultLayer = Ui.make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.ink, BackgroundTransparency = 0.35, Visible = false, ZIndex = 10 })
	Controls.modal(resultLayer,function()
		if opening and not opening.finished then opening.skip = true else closeResults() end
	end)
	-- Oculto de verdad mientras no hay aviso (escondido solo por posición asomaba por arriba
	-- como una barra negra vacía).
	banner = Ui.frame(gui, { Size = UDim2.fromOffset(560, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), BackgroundColor3 = COLORS.ink, Visible = false })
	Ui.scaled(banner)
	local bannerText = Ui.text(banner, { Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5), TextXAlignment = Enum.TextXAlignment.Center })

	gui.Parent = player:WaitForChild("PlayerGui")

	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who ~= player then
			return
		end
		local model = prompt:FindFirstAncestorWhichIsA("Model")
		while model and not CollectionService:HasTag(model, "GachaMachine") do
			model = model:FindFirstAncestorWhichIsA("Model")
		end
		if model then
			GachaController.open(model:GetAttribute("CapsuleId"))
		end
	end)

	remotes:WaitForChild("GachaAnnounce").OnClientEvent:Connect(function(name, robotId)
		local def = Miners.byId[robotId]
		if not def then
			return
		end
		if name == player.DisplayName then -- el tuyo no se adelanta a tu propia apertura
			task.wait(0.5)
			while opening or rolling do
				task.wait(0.2)
			end
		end
		local rarity = Miners.RARITY[def.rarity]
		bannerText.Text = string.format("¡%s ha sacado %s (%s)!", name, def.name, rarity.name)
		bannerText.TextColor3 = def.mutation and Miners.MUTATIONS[def.mutation].color or rarity.color
		banner.Visible = true
		TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, 70) }):Play()
		task.delay(5, function()
			local out = TweenService:Create(banner, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -60) })
			out:Play()
			out.Completed:Once(function()
				banner.Visible = banner.Position.Y.Offset > 0
			end)
		end)
	end)

	-- Los datos se refrescan solos mientras la pantalla está abierta.
	task.spawn(function()
		while true do
			task.wait(5)
			if panel.Visible and not rolling and not opening then
				fetch()
			end
		end
	end)
end

return GachaController
