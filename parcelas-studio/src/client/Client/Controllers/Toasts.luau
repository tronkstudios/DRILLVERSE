-- Avisos en cola (bóveda: "Notification and Toast Systems" y "HUD Design").
--   * Viven arriba a la derecha, en el carril de avisos de la columna derecha (HudLayout), bajo la
--     tarjeta del objetivo: lejos de la herramienta, del joystick, del botón de saltar y del menú.
--   * Uno a la vez. El resto espera en cola por prioridad: problemas (y mochila llena), después
--     compras y avisos, después premios. Un problema interrumpe una felicitación. Los avisos
--     viejos en cola caducan, menos las compras, que nunca se pierden.
--   * Repetidos agrupados solo si el texto es idéntico: se suma un contador (x2). «+5» y «+7» son
--     dos avisos distintos (sumar cifras mentiría), y nunca se mezclan compras ni niveles.
--   * Cada tipo tiene su icono de 38 px (Icons: noticeBag, noticeGift, noticeBell, noticeWarning)
--     sobre su color, para no depender solo del color. Texto de 16 px en hasta 6 líneas: nunca
--     se encoge para caber (en móvil el carril ya va a escala 1 o más).
--   * Mientras habla Bujía o se enseña un hallazgo, los avisos esperan su turno (los problemas no): una
--     sola cosa que leer a la vez.
--   * Duran según lo que se tarda en leerlos. Con la bandeja del menú abierta se esperan ocultos
--     y el tiempo no corre.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)
local Filigrana = require(script.Parent.Filigrana)
local HudLayout = require(script.Parent.HudLayout)
local Juice = require(script.Parent.Juice)
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))
local IconosTexto = require(ReplicatedStorage.Shared:WaitForChild("IconosTexto"))

local player = Players.LocalPlayer
local Toasts = {}

local RGB = Color3.fromRGB
local PANEL, INK, TEXT = RGB(22, 36, 61), RGB(10, 16, 28), RGB(245, 247, 250)
local KINDS = {
	bag = { color = RGB(255, 150, 50), icon = "noticeBag", rank = 1 },
	problem = { color = RGB(239, 71, 88), icon = "noticeWarning", rank = 1 },
	purchase = { color = RGB(120, 220, 110), icon = "noticeGift", rank = 2, keep = true },
	info = { color = RGB(50, 140, 255), icon = "noticeBell", rank = 2 },
	reward = { color = RGB(255, 202, 56), icon = "noticeGift", rank = 3 },
}
local WIDTH, TILE, ICON, PAD = 300, 46, 38, 8
local FONT, TEXT_SIZE, LINE, MAX_LINES = Enum.Font.FredokaOne, 16, 19, 6
local MIN_HEIGHT = TILE + PAD * 2 - 4
local STALE = 8 -- s que puede esperar en cola un aviso que no es una compra
local QUEUE_MAX = 12

local holder
local shown = nil -- el aviso visible: { frame, label, badge, text, key, kind, count, token, left }
local queue = {}

local PROBLEMS = {
	"te faltan", "cerrada", "ve a un puesto", "no caben", "necesitas", "no puedes", "espera a", "aterriza",
	"baja al suelo", "no es la tuya", "de otro jugador", "destrozado", "te ha roto", "aún no", "solo funciona",
	"solo puede", "solo pueden", "acércate", "no se pudo", "ha fallado", "falta poner",
}

local function kindOf(text)
	local lower = text:lower()
	if text:find("⚠", 1, true) or text:find("^Acércate") then
		return "problem"
	end
	if lower:find("mochila llena") or lower:find("mochila está llena") then
		return "bag"
	end
	for _, word in PROBLEMS do
		if lower:find(word, 1, true) then
			return "problem"
		end
	end
	if lower:find("compr") or lower:find("nuevo taladro") then
		return "purchase"
	end
	if text:find("^¡") or lower:find("premio") or lower:find("hecho") or lower:find("nivel") or text:find("^%+") or text:find("%+%d") then
		return "reward"
	end
	return "info"
end

-- Clave para agrupar: solo el texto idéntico.
local function keyOf(text)
	return text
end

local function lifeOf(text)
	return math.clamp(2 + #text * 0.05, 2.5, 6.5)
end

-- Ancho del aviso: 300, o en compacto el de la tarjeta del objetivo, cuyo hueco ocupa mientras
-- se ve (y nunca más de lo que deje la pantalla).
local function width()
	local gui = holder and holder:FindFirstAncestorWhichIsA("ScreenGui")
	local room = gui and gui.AbsoluteSize.X or 1000
	return math.floor(math.min(HudLayout.toastWidth(), (room - 28) / HudLayout.scale()))
end

-- Líneas que caben sin llegar al botón de saltar (en móvil apaisado bajo hay menos sitio).
local function maxLines()
	local room = (HudLayout.columnLimit() - holder.AbsolutePosition.Y) / HudLayout.scale()
	if room == math.huge then
		return MAX_LINES
	end
	return math.clamp(math.floor((room - PAD * 2) / LINE), 2, MAX_LINES)
end

local function measure(text, w)
	local textWidth = w - (PAD + TILE + PAD) - PAD
	local size = TextService:GetTextSize(text, TEXT_SIZE, FONT, Vector2.new(textWidth, 1e4))
	local lines = math.clamp(math.ceil(size.Y / LINE - 0.05), 1, maxLines())
	return math.max(MIN_HEIGHT, lines * LINE + PAD * 2), textWidth
end

local function setLane(h)
	holder.Size = UDim2.fromOffset(if h > 0 then width() else 0, h) -- pegado a la derecha del carril
	HudLayout.setToast(h > 0, h * HudLayout.scale())
end

local function urgent(kindName)
	return KINDS[kindName].rank == 1
end

-- ¿Hay otra cosa que leer delante? (Bujía hablando o la tarjeta grande de un hallazgo)
local function waiting()
	return player:GetAttribute("BujiaHabla") == true or player:GetAttribute("DescubrimientoHUD") == true
end

local function paused(kindName)
	return HudLayout.menuOpen() or (waiting() and not (kindName and urgent(kindName)))
end

local schedule -- (declaradas abajo)
local nextInQueue

local function sortQueue()
	local now = os.clock()
	for i = #queue, 1, -1 do
		local q = queue[i]
		if now - q.at > STALE and not KINDS[q.kind].keep then
			table.remove(queue, i)
		end
	end
	table.sort(queue, function(a, b)
		local ra, rb = KINDS[a.kind].rank, KINDS[b.kind].rank
		if ra ~= rb then
			return ra < rb
		end
		return a.at < b.at
	end)
end

local function hide(item, thenNext)
	if shown ~= item then
		return
	end
	shown = nil
	local frame = item.frame
	if Juice.reduced() then
		frame:Destroy()
	else
		-- Salida más rápida que la entrada (0,18) y acelerando, sin rebote (bóveda, «UI Motion»).
		local out = TweenService:Create(frame, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(1, WIDTH + 30, 0, 0) })
		out:Play()
		out.Completed:Once(function()
			frame:Destroy()
		end)
	end
	setLane(0)
	if thenNext then
		nextInQueue()
	end
end

-- Saca el siguiente de la cola, si no hay ninguno a la vista y puede salir ya.
nextInQueue = function()
	sortQueue()
	if shown or #queue == 0 or paused(queue[1].kind) then
		return
	end
	local q = table.remove(queue, 1)
	Toasts.show(q.text, q.count)
end

schedule = function(item, seconds)
	item.token += 1
	local token = item.token
	item.left = seconds or lifeOf(item.text)
	item.since = os.clock()
	if paused(item.kind) then
		return -- el tiempo corre al cerrar el menú (resume)
	end
	task.delay(item.left, function()
		if item.token == token and shown == item and not paused(item.kind) then
			hide(item, true)
		end
	end)
end

local function setText(item, text)
	item.text = text
	item.key = keyOf(text)
	item.label.Text = text
	local h, textWidth = measure(text, width())
	item.frame.Size = UDim2.fromOffset(width(), h)
	item.label.Size = UDim2.fromOffset(textWidth, h - PAD * 2)
	item.badge.Visible = item.count > 1
	item.badge.Text = "x" .. item.count
	setLane(if holder.Visible then h else 0) -- escondido no le quita el sitio a la tarjeta
end

local function build(text, kindName)
	local kind = KINDS[kindName]
	local w = width()
	local frame = Ui.make("Frame", holder, {
		Name = "Aviso", Size = UDim2.fromOffset(w, MIN_HEIGHT), BackgroundColor3 = PANEL, BackgroundTransparency = 0.05,
		BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, Juice.reduced() and 0 or WIDTH + 30, 0, 0),
	})
	Ui.make("UICorner", frame, { CornerRadius = UDim.new(0, 10) })
	Ui.make("UIStroke", frame, { Thickness = 3, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	Filigrana.panel(frame, 2, 0.353) -- el mismo marco que la tarjeta del objetivo
	-- Icono del tipo (38 px) sobre una baldosa de su color.
	local tile = Ui.make("Frame", frame, {
		Name = "Tipo", Size = UDim2.fromOffset(TILE, TILE), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, PAD, 0.5, 0),
		BackgroundColor3 = kind.color, BorderSizePixel = 0,
	})
	Ui.make("UICorner", tile, { CornerRadius = UDim.new(0, 8) })
	Ui.make("UIStroke", tile, { Thickness = 2, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	-- Premios y noticias enseñan su propio dibujo (monedas, tuercas, robot...); los problemas y la
	-- mochila llena conservan el suyo, que es el que se reconoce de un vistazo.
	local own = if kind.rank > 1 then IconosTexto.texto(text) else nil
	Icons.new(tile, own or kind.icon, {
		Name = "Icono", Size = UDim2.fromOffset(ICON, ICON), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1, ZIndex = 2,
	})
	local label = Ui.make("TextLabel", frame, {
		Name = "Texto", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, PAD + TILE + PAD, 0.5, 0), BackgroundTransparency = 1,
		Font = FONT, TextSize = TEXT_SIZE, TextScaled = false, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, LineHeight = 1,
		TextColor3 = TEXT, TextStrokeColor3 = INK, TextStrokeTransparency = 0.5, Text = text,
	})
	-- Contador de repetidos, en la esquina del icono para no quitar sitio al texto.
	local badge = Ui.make("TextLabel", frame, {
		Name = "Veces", Size = UDim2.fromOffset(30, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(PAD + TILE - 2, 8),
		BackgroundColor3 = INK, BorderSizePixel = 0, Font = FONT, TextSize = 14, TextColor3 = kind.color, Text = "x2", Visible = false, ZIndex = 3,
	})
	Ui.make("UICorner", badge, { CornerRadius = UDim.new(1, 0) })
	return frame, label, badge
end

function Toasts.show(text, count)
	if type(text) ~= "string" or text == "" then
		return
	end
	if not holder then
		Toasts.start()
	end
	local kindName = kindOf(text)
	local kind = KINDS[kindName]
	local key = keyOf(text)
	count = count or 1
	-- Igual (o con otras cifras) que el que se ve: se queda el más reciente y suma.
	if shown and shown.key == key then
		shown.count += count
		setText(shown, shown.text)
		schedule(shown)
		return
	end
	if shown or paused(kindName) then
		-- Igual que uno que ya espera: se actualiza en la cola.
		for _, q in queue do
			if q.key == key then
				q.count += count
				q.at = os.clock() -- repetido: vuelve a estar fresco y no caduca enseguida
				return
			end
		end
		local entry = { text = text, key = key, kind = kindName, at = os.clock(), count = count }
		-- Un problema interrumpe una felicitación (que vuelve a la cola).
		if shown and kind.rank == 1 and (KINDS[shown.kind].rank == 3 or not holder.Visible) then
			table.insert(queue, { text = shown.text, key = shown.key, kind = shown.kind, at = os.clock(), count = shown.count })
			table.insert(queue, entry)
			hide(shown, true)
			return
		end
		if #queue >= QUEUE_MAX then
			-- Cola llena: sale el más viejo que no sea una compra; una compra siempre entra.
			for i = #queue, 1, -1 do
				if not KINDS[queue[i].kind].keep then
					table.remove(queue, i)
					break
				end
			end
		end
		if #queue < QUEUE_MAX or kind.keep then
			table.insert(queue, entry)
		end
		return
	end
	local frame, label, badge = build(text, kindName)
	local item = { frame = frame, label = label, badge = badge, kind = kindName, count = count, token = 0 }
	shown = item
	holder.Visible = true
	setText(item, text)
	if not Juice.reduced() then
		TweenService:Create(frame, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(1, 0) }):Play()
	end
	schedule(item)
end

-- Con la bandeja del menú abierta el aviso se oculta y su tiempo se para; al cerrarla vuelve
-- con el tiempo que le quedaba (al menos 1,5 s para poder leerlo).
local wasPaused = false
local function onLayout()
	if not holder then
		return
	end
	local now = paused(shown and shown.kind)
	holder.Visible = not now
	if now == wasPaused then
		if not shown and not now then
			nextInQueue()
		end
		return
	end
	wasPaused = now
	if shown then
		if now then
			shown.token += 1
			shown.left = math.max(shown.left - (os.clock() - shown.since), 1.5)
			setLane(0)
		else
			setText(shown, shown.text)
			schedule(shown, shown.left)
		end
	elseif not now then
		for _, q in queue do
			q.at = math.max(q.at, os.clock() - STALE / 2) -- ha esperado por turno, no por viejo
		end
		nextInQueue()
	end
end

function Toasts.start()
	if holder then
		return
	end
	-- En el carril de avisos de la columna derecha: la zona decide dónde y a qué escala.
	holder = Ui.make("Frame", HudLayout.toastLane(), {
		Name = "Avisos", Size = UDim2.fromOffset(0, 0), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		BackgroundTransparency = 1, ClipsDescendants = false,
	})
	HudLayout.Changed:Connect(onLayout)
	player:GetAttributeChangedSignal("BujiaHabla"):Connect(onLayout)
	player:GetAttributeChangedSignal("DescubrimientoHUD"):Connect(onLayout)
	-- Al aparecer el aviso se apartan los eventos y el carril sube, y al girar la pantalla cambia
	-- el ancho: se vuelve a medir el aviso activo. Una vez por fotograma y sin reentrar.
	local pending = false
	local function remeasure()
		if pending or not shown then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			if shown then
				setText(shown, shown.text)
			end
		end)
	end
	holder:GetPropertyChangedSignal("AbsolutePosition"):Connect(remeasure)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(remeasure)
	HudLayout.Changed:Connect(remeasure)
	onLayout()
end

return Toasts
