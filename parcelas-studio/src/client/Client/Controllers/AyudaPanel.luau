-- Ventana «CÓMO SE JUEGA» (contenido en Shared/Config/Ayuda). Se abre con el botón AYUDA del carril.
--   local ayuda = AyudaPanel.create(gui, { ir = function(id) end, lecciones = function() end, leccion = function(id) end })
--   ayuda.open(pagina?)   ayuda.render(state)   ayuda.frame
-- Grande: una pestaña por página, con su tira de dibujos y cuatro tarjetas, y otra con las lecciones de la guía, para
-- repetir o saltar cada una. En móvil: todo seguido, a tamaño real, y arriba un botón que baja a cada parte.
-- lecciones() da las filas (BujiaGuia.capitulos) y leccion(id, boton) hace lo que dice su botón. Sin ellas, no hay pestaña.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ayuda = require(Shared.Config.Ayuda)
local Icons = require(Shared.Icons)
local BujiaDialogue = require(script.Parent.BujiaDialogue)
local Filigrana = require(script.Parent.Filigrana)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local COLORS = UiKit.COLORS
local AyudaPanel = {}

local SIZE = Vector2.new(780, 520)
local STRIP, GAP, BUTTON = 62, 8, 44
local CARD = Vector2.new(372, 158)

-- Tira de dibujos: lo que se hace, en orden y de un vistazo.
local function strip(parent: Instance, page, order: number): Frame
	local box = UiKit.box(parent, { Name = "Tira", Size = UDim2.new(1, 0, 0, STRIP), LayoutOrder = order }, COLORS.well, 14, true)
	local n = #page.tira
	for i, item in page.tira do
		local cell = UiKit.new("Frame", { Name = "Paso" .. i, BackgroundTransparency = 1, Size = UDim2.new(1 / n, 0, 1, 0), Position = UDim2.fromScale((i - 1) / n, 0) }, box)
		Icons.new(cell, item[1], { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), ZIndex = 2 })
		UiKit.label(cell, { Name = "Texto", Size = UDim2.new(1, -10, 0, 17), Position = UDim2.new(0, 5, 1, -22), Text = item[2], ZIndex = 2 }, true)
		if page.flechas and i < n then
			UiKit.label(box, { Name = "Luego", Size = UDim2.fromOffset(22, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(i / n, 0, 0.5, -10), Text = "›", TextColor3 = COLORS.gold, ZIndex = 3 }, true)
		end
	end
	return box
end

local function card(parent: Instance, def, order: number, onClick: (string) -> ())
	local c: any = { def = def }
	c.frame = UiKit.box(parent, { Name = "Tarjeta" .. def.id, Size = UDim2.fromOffset(CARD.X, CARD.Y), LayoutOrder = order }, COLORS.row, 14)
	local tile = UiKit.box(c.frame, { Name = "Dibujo", Size = UDim2.fromOffset(74, 74), Position = UDim2.fromOffset(12, 12) }, COLORS.well, 14, true)
	Icons.new(tile, if Icons.has(def.icono) then def.icono else "info", { Size = UDim2.fromScale(0.84, 0.84), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
	UiKit.label(c.frame, { Name = "Titulo", Size = UDim2.new(1, -110, 0, 24), Position = UDim2.fromOffset(98, 10), Text = def.titulo, TextColor3 = COLORS.gold, TextXAlignment = Enum.TextXAlignment.Left })
	c.text = UiKit.new("TextLabel", {
		Name = "Frases", BackgroundTransparency = 1, RichText = true, TextWrapped = true, Font = Enum.Font.FredokaOne, TextSize = 15, TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -110, 0, 68), Position = UDim2.fromOffset(98, 36), Text = "",
	}, c.frame)
	c.fact = UiKit.new("TextLabel", {
		Name = "Dato", BackgroundTransparency = 1, TextWrapped = true, Font = Enum.Font.FredokaOne, TextSize = 14, TextColor3 = COLORS.soft,
		TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -190, 0, BUTTON), Position = UDim2.new(0, 12, 1, -BUTTON - 8), Text = "",
	}, c.frame)
	c.button = UiKit.button(c.frame, { Name = "Ir", Size = UDim2.fromOffset(160, BUTTON), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -8) }, def.boton, COLORS[def.color] or COLORS.blue, nil, function()
		onClick(def.id)
	end)
	return c
end

-- Una lección: dibujo, cómo va (vista, en marcha, por hacer o cerrada con lo que falta) y su botón.
local COLOR_BOTON = { SALTAR = COLORS.grey, EMPEZAR = COLORS.green, SEGUIR = COLORS.green, ["OTRA VEZ"] = COLORS.blue }
local AL_LADO = 370 -- con menos ancho, el botón baja debajo del texto
local function leccion(parent: Instance, id: string, icono: string, titulo: string, onClick: (string, string) -> ())
	local fila = nil
	local frame = UiKit.box(parent, { Name = "Leccion" .. id }, COLORS.row, 14)
	local borde = frame:FindFirstChildOfClass("UIStroke")
	local tile = UiKit.box(frame, { Name = "Dibujo", Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(10, 10) }, COLORS.well, 12, true)
	Icons.new(tile, if Icons.has(icono) then icono else "info", { Size = UDim2.fromScale(0.84, 0.84), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
	local sello = { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 5, 1, 5), ZIndex = 4 }
	local vista, cerrada = Icons.new(tile, "check", sello), Icons.new(tile, "lock", sello)
	local title = UiKit.label(frame, { Name = "Titulo", Position = UDim2.fromOffset(74, 8), Text = titulo, TextXAlignment = Enum.TextXAlignment.Left })
	local text = UiKit.new("TextLabel", {
		Name = "Texto", BackgroundTransparency = 1, TextWrapped = true, Font = Enum.Font.FredokaOne, TextSize = 14, Position = UDim2.fromOffset(74, 31),
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = "",
	}, frame)
	local button
	button = UiKit.button(frame, { Name = "Hacer", Size = UDim2.fromOffset(116, BUTTON), AnchorPoint = Vector2.new(1, 1) }, "", COLORS.blue, nil, function()
		onClick(id, fila.boton)
	end)
	return {
		frame = frame,
		boton = function() -- el suyo si se ve, y si es el de la lección en marcha
			return if fila.boton then button.frame else nil, fila.como == "marcha"
		end,
		pinta = function(new)
			fila = new
			vista.Visible, cerrada.Visible = new.como == "hecho", new.como == "cerrado"
			borde.Color = if new.como == "marcha" then COLORS.gold else COLORS.ink
			title.TextColor3 = if new.como == "cerrado" then COLORS.soft else COLORS.gold
			text.TextColor3 = if new.como == "cerrado" then COLORS.soft else Color3.new(1, 1, 1)
			text.Text = new.texto
			button.frame.Visible = new.boton ~= nil
			button.setText(new.boton or "")
			button.setColor(COLOR_BOTON[new.boton] or COLORS.blue)
		end,
		coloca = function(x: number, y: number, width: number): number -- devuelve su alto
			local beside = width >= AL_LADO
			local high = if beside or not fila.boton then 72 else 120
			local free = width - 74 - (if beside and fila.boton then 132 else 12)
			frame.Position, frame.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(width, high)
			title.Size, text.Size = UDim2.fromOffset(free, 22), UDim2.fromOffset(free, 34)
			button.frame.Position = UDim2.new(1, -8, 1, if beside then -14 else -8)
			return high
		end,
	}
end

-- Todas las lecciones dentro de `parent`: pinta(filas) y coloca(...), que devuelve dónde acaba la última.
local function tablero(parent: Instance, onClick: (string, string) -> ())
	local rows, order = {}, {}
	return {
		pinta = function(filas)
			table.clear(order)
			for _, r in rows do
				r.frame.Visible = false
			end
			for _, fila in filas do
				local r = rows[fila.id] or leccion(parent, fila.id, fila.icono, fila.titulo, onClick)
				rows[fila.id] = r
				r.frame.Visible = true
				r.pinta(fila)
				table.insert(order, r)
			end
		end,
		elige = function(): GuiObject? -- el botón de la lección en marcha o, si no hay, el primero
			local first = nil
			for _, r in order do
				local button, now = r.boton()
				if button and now then
					return button
				end
				first = first or button
			end
			return first
		end,
		coloca = function(x: number, y: number, width: number, columns: number): number
			local each = math.floor((width - GAP * (columns - 1)) / columns)
			for i, r in order do
				local column = (i - 1) % columns
				local high = r.coloca(x + column * (each + GAP), y, each)
				if column == columns - 1 or i == #order then
					y += high + GAP
				end
			end
			return y
		end,
	}
end

-- Lo que se ve de la lista, en un texto: si no cambia, no hace falta repintar.
local function firma(filas): string
	local parts = {}
	for _, fila in filas do
		table.insert(parts, table.concat({ fila.id, fila.como, fila.texto, fila.boton or "" }, ":"))
	end
	return table.concat(parts, "|")
end

function AyudaPanel.create(gui: Instance, callbacks: { ir: (string) -> (), lecciones: (() -> { any })?, leccion: ((string, string) -> ())? })
	local names = {}
	for i, page in Ayuda.PAGINAS do
		names[i] = page.nombre
	end
	local lecciones = callbacks.lecciones
	if lecciones then
		table.insert(names, "LECCIONES")
	end
	local window = UiKit.window(gui, "Ayuda", "CÓMO SE JUEGA", "info", COLORS.blue, SIZE, names)
	window.ownCompact = true
	local state, perMinute = nil, nil
	local cards = {}
	local compact = false
	local arrange, big, small -- abajo: colocar la versión de móvil, y las lecciones de cada versión
	local waiting: { string }? = nil -- lección pedida y su botón: empieza cuando la ventana ya se ha cerrado
	local drawn, watching = "", false -- la lista pintada, y si se está repasando

	local function pick(id: string)
		window.close()
		callbacks.ir(id)
	end
	local function paint()
		if not window.frame.Visible then
			return
		end
		for _, c in cards do
			c.text.Text = BujiaDialogue.format(table.concat(c.def.frases, "\n"))
			c.fact.Text = Ayuda.dato(c.def.id, state, perMinute)
		end
		if not lecciones then
			return
		end
		local filas = lecciones()
		drawn = firma(filas)
		local board = if compact then small else big
		board.pinta(filas)
		if compact then
			arrange()
		else
			big.coloca(0, 0, SIZE.X - 28, 2)
		end
		-- Con mando: si el botón elegido se ha ido de la lista, el de la lección que va ahora.
		local chosen = GuiService.SelectedObject
		if chosen and chosen.Name == "Hacer" and not chosen.Visible and chosen:IsDescendantOf(window.frame) then
			GuiService.SelectedObject = board.elige()
		end
	end
	-- La guía sigue con la ventana abierta, y la misión llega después del estado: se repasa dos veces por segundo.
	local function watch()
		if watching or not lecciones then
			return
		end
		watching = true
		task.spawn(function()
			while window.frame.Visible do
				task.wait(0.5)
				if window.frame.Visible and firma(lecciones()) ~= drawn then
					paint()
				end
			end
			watching = false
		end)
	end
	local function learn(id: string, button: string)
		if button == "SALTAR" then -- se queda abierta: se ve que ya está y se puede elegir otra
			callbacks.leccion(id, button)
			paint()
		else
			waiting = { id, button }
			window.close()
		end
	end

	-- Grande
	for i, page in Ayuda.PAGINAS do
		strip(window.pages[i], page, 1)
		for j, def in page.tarjetas do
			local c = card(window.pages[i], def, j, pick)
			c.frame.Position = UDim2.fromOffset((j - 1) % 2 * (CARD.X + GAP), STRIP + GAP + math.floor((j - 1) / 2) * (CARD.Y + GAP))
			table.insert(cards, c)
		end
	end
	if lecciones then
		big = tablero(window.pages[#names], learn)
	end

	-- Móvil: una lista a pantalla completa con todo seguido.
	local root = UiKit.new("Frame", { Name = "Compacta", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, window.frame)
	local heading = UiKit.label(root, { Name = "TituloCompacto", Size = UDim2.new(1, -80, 0, 28), Position = UDim2.fromOffset(16, 16), Text = "CÓMO SE JUEGA", TextXAlignment = Enum.TextXAlignment.Left })
	UiKit.button(root, { Name = "CerrarCompacta", Size = UDim2.fromOffset(48, 48), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), ZIndex = 3 }, "X", COLORS.red, nil, window.close)
	local list = UiKit.new("ScrollingFrame", {
		Name = "Lista", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 62), Size = UDim2.new(1, -20, 1, -72), ScrollBarThickness = 6,
		ScrollBarImageColor3 = COLORS.soft, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
	}, root)
	local pieces = {}
	for _, page in Ayuda.PAGINAS do
		local block = { tira = strip(list, page, 1), cards = {} }
		for _, def in page.tarjetas do
			local c = card(list, def, 1, pick)
			table.insert(cards, c)
			table.insert(block.cards, c)
		end
		table.insert(pieces, block)
	end
	if lecciones then
		small = tablero(list, learn)
		table.insert(pieces, { cards = {} })
	end
	-- Un botón por parte: la lista es larga y las lecciones van al final.
	local jumps = {}
	local function jump(index: number)
		list.CanvasPosition = Vector2.new(0, if index > 1 then pieces[index].y - 4 else 0)
	end
	for i, name in names do
		jumps[i] = UiKit.button(root, { Name = "Salto" .. i, Size = UDim2.fromOffset(110, BUTTON), ZIndex = 3 }, name, COLORS.row, nil, function()
			jump(i)
		end)
	end
	local function mark()
		local now = 1
		for i, block in pieces do
			now = if block.y and list.CanvasPosition.Y >= block.y - 8 then i else now
		end
		for i, button in jumps do
			button.setColor(if i == now then COLORS.blue else COLORS.row)
			button.setTextColor(if i == now then Color3.new(1, 1, 1) else COLORS.soft)
		end
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(mark)
	function arrange()
		local full = Ui.available(gui).X - 12
		-- Tumbado, los botones van en la cabecera, al lado de la X. De pie no caben: debajo del título.
		local beside = full - 84 >= 380
		local widths = UiKit.even(jumps, 16, if beside then full - 84 else full - 24, GAP)
		local x, top = 12, if beside then 62 else 112
		for i, button in jumps do
			button.frame.Position, button.frame.Size = UDim2.fromOffset(x, if beside then 10 else 60), UDim2.fromOffset(widths[i], BUTTON)
			x += widths[i] + GAP
		end
		heading.Visible = not beside
		list.Position, list.Size = UDim2.fromOffset(12, top), UDim2.new(1, -20, 1, -top - 10)

		local inner = full - 20 - 10
		local columns = if inner >= 620 then 2 else 1
		local width = math.floor((inner - GAP * (columns - 1)) / columns)
		local y = 2
		for _, block in pieces do
			block.y = y
			if not block.tira then
				y = small.coloca(2, y, inner, columns)
				continue
			end
			block.tira.Position, block.tira.Size = UDim2.fromOffset(2, y), UDim2.fromOffset(inner, STRIP)
			y += STRIP + GAP
			for i, c in block.cards do
				local column = (i - 1) % columns
				c.frame.Position, c.frame.Size = UDim2.fromOffset(2 + column * (width + GAP), y), UDim2.fromOffset(width, CARD.Y)
				if column == columns - 1 or i == #block.cards then
					y += CARD.Y + GAP
				end
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, y + 4)
		mark()
	end
	local function layout()
		-- Siempre, aunque no cambie de versión: la grande también se recoloca (se cortaba por abajo a 1734x704).
		compact = window.needsCompact(BUTTON)
		window.setFill(compact)
		root.Visible = compact
		if compact then
			arrange()
		end
	end
	window.frame:GetPropertyChangedSignal("Visible"):Connect(function()
		local asked = waiting
		waiting = nil
		if window.frame.Visible then
			layout()
			paint()
			watch()
		elseif asked then
			task.defer(callbacks.leccion, asked[1], asked[2]) -- después de que PanelNav sepa que ya no hay ventana
		end
	end)
	Ui.onResize(gui, function()
		if window.frame.Visible then
			layout()
			paint()
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("GuiaCapitulo"):Connect(paint) -- una lección acaba o se aparta sola

	-- Lo que venden tus robots, en monedas por minuto (el mismo dato que enseña su ventana).
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local function hook(child: Instance)
		if child.Name == "RobotState" and child:IsA("RemoteEvent") then
			child.OnClientEvent:Connect(function(packet)
				if type(packet) == "table" and type(packet.total) == "number" then
					perMinute = packet.total -- con los de la mina privada, que no están en places
					paint()
				end
			end)
		end
	end
	for _, child in remotes:GetChildren() do
		hook(child)
	end
	remotes.ChildAdded:Connect(hook)

	return {
		frame = window.frame,
		-- Con una lección en marcha abre por ella: es donde se salta.
		open = function(page: number?)
			local index = page or if lecciones and Players.LocalPlayer:GetAttribute("GuiaCapitulo") then #names else 1
			window.open(index)
			if compact then
				jump(index)
			end
		end,
		render = function(new)
			state = new
			paint()
		end,
	}
end

return AyudaPanel
