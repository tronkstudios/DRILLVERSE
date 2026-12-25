-- Ventana COLECCIÓN (josemi, 25-12-2026). Dos pestañas con la misma forma: lista a la izquierda y ficha a la derecha.
--   MINERALES  una zona cada vez: sus cinco minerales, con tres muestras cada uno, y su muestra única. Lo que
--              falta sale en silueta y la ficha dice cómo conseguirlo. Arriba, qué conviene buscar ahora.
--   VITRINA    tus mejores hallazgos, para elegir cuál luces en la urna que llevas a la espalda.
-- No añade botones al HUD: se abre desde la Mochila (LuckPanel.open) o con ColeccionPanel.open(pestaña, zona).
-- Aquí solo se enseña y se pide. Lo que tienes y lo que luces lo decide el servidor (ColeccionService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Coleccion = require(Shared.Config.Coleccion)
local Fields = require(Shared.Config.Fields)
local Minerals = require(Shared.Config.Minerals)
local Parcelas = require(Shared.Config.Parcelas)
local Treasures = require(Shared.Config.Treasures)
local Icons = require(Shared.Icons)
local VitrinaModelo = require(Shared.VitrinaModelo)
local Zonas = require(Shared.Zonas)
local Controles = require(script.Parent.Controles)
local SoundController = require(script.Parent.SoundController)
local Toasts = require(script.Parent.Toasts)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local COLORS = UiKit.COLORS
local RGB, px, at = Color3.fromRGB, UDim2.fromOffset, UDim2.new
local WHITE = Color3.new(1, 1, 1)
local SILUETA = RGB(24, 19, 46)
local LOGRADO = RGB(130, 240, 140)
local LEFT = Enum.TextXAlignment.Left
local FICHA = 270 -- ancho de la ficha
local MEJORES = 24 -- tarjetas de la vitrina: lo más raro. El resto se luce desde MINERALES
local ICONO = { normal = "ore", honda = "arrow", brillante = "star" } -- tres dibujos distintos, no solo tres colores

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remoto: any = nil

local ColeccionPanel = {}
local c = { muestras = {}, retos = {} } -- igual que en el servidor
local luce, variante = nil, nil
local estado: any = { zones = 1 }
local nuevas, ultima = {}, nil -- piezas recién conseguidas, solo de esta sesión
local puntos = {} -- puntos rojos en los botones que abren la ventana

local ui: any = nil -- la ventana, que se crea al abrirla por primera vez
local tab, zona, elegida, objetivo, dentro = 1, 1, nil, nil, false
local compacta, sola, lado = false, false, 570

------------------------------------------------------------------ CONSULTAS
local function abiertas(): number
	return math.clamp(estado.zones or 1, 1, #Fields)
end

local function encontrados()
	return type(estado.luck) == "table" and estado.luck.found or {}
end

local function aqui(): number?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and Zonas.at(root.Position)
end

-- Capa por la que va ahora la mina de una zona (la pone el servidor en el modelo de la parcela).
local function capaDe(z: number): number?
	local mapa = workspace:FindFirstChild("Map")
	local mina = mapa and mapa:FindFirstChild(Fields[z].name)
	local n = mina and mina:GetAttribute("Nivel")
	return if type(n) == "number" then n else nil
end

-- Qué falta para abrir la zona siguiente. Regiones es del hilo del mapa y puede no estar todavía.
local function queFalta(z: number): string
	local regiones = Shared.Config:FindFirstChild("Regiones")
	if regiones then
		local ok, texto = pcall(function()
			return (require(regiones) :: any).texto(estado, z)
		end)
		if ok and type(texto) == "string" and texto ~= "" then
			return texto
		end
	end
	return Parcelas.lockText(Fields[z].requiredPower)
end

-- La mejor variante que tienes de una pieza, o nil si no la tienes.
local function mejorVariante(id: string): string?
	for i = #Coleccion.VARIANTES, 1, -1 do
		local v = Coleccion.VARIANTES[i].id
		if Coleccion.puedeLucir(c, encontrados(), id, v) then
			return v
		end
	end
	return nil
end

local function pista(z: number, indice: number, clase: string): string
	if clase == "brillante" then
		return "Cualquier roca puede darla. Sube tu Suerte."
	elseif clase == "honda" then
		local capa = capaDe(z)
		if capa and capa >= Coleccion.HONDA then
			return "¡Ahora sale! La mina va por la capa " .. capa .. "."
		end
		return "Pícalo desde la capa " .. Coleccion.HONDA .. " hacia abajo."
	end
	local capa = Coleccion.mejorNivel(indice)
	return if capa == 1 then "Sale mucho en la capa 1, la de arriba." else "Donde más sale es en la capa " .. capa .. "."
end

local function queBuscar(): string
	if not objetivo then
		return if Coleccion.cuenta(c) >= Coleccion.TOTAL then "¡Colección completa!" else "¡Zonas completas! Abre otra"
	elseif Coleccion.pieza[objetivo.id].unica then
		return "BUSCA AHORA: muestra única"
	elseif objetivo.variante == "honda" then
		return "BUSCA AHORA: " .. objetivo.id .. " en la capa " .. Coleccion.HONDA
	end
	return "BUSCA AHORA: " .. objetivo.id .. (if objetivo.variante == "brillante" then " brillante" else "")
end

-- Lo que se puede lucir, de lo más raro a lo más común, con la que llevas puesta la primera.
local function lucibles()
	local lista = {}
	local function mete(id, puntosDe)
		local v = mejorVariante(id)
		if v then
			table.insert(lista, { id = id, variante = v, orden = if id == luce then math.huge else puntosDe + (Coleccion.bit[v] or 1) * 10 })
		end
	end
	for z, field in Fields do
		for indice, rock in field.rocks do
			mete(rock.id, indice * 100 + z)
		end
		mete(Coleccion.MUESTRAS[z].id, 620 + z)
	end
	for _, item in Treasures.LIST do
		mete(item.id, item.rarity * 100 + 50)
	end
	table.sort(lista, function(a, b)
		return a.orden > b.orden
	end)
	return lista
end

------------------------------------------------------------------ PIEZAS DE LA VENTANA
local function texto(parent, props, max: number, borde: boolean?): TextLabel
	local label = UiKit.label(parent, props, not borde)
	local tope = label:FindFirstChildOfClass("UITextSizeConstraint")
	if tope then
		tope.MaxTextSize = max
	end
	return label
end

-- Un hueco para un dibujo: los minerales y tesoros, en su imagen; las muestras únicas y la urna, en 3D.
-- pon(id, tengo, clave, hazModelo): con clave se monta el modelo una vez y se deja mientras no cambie.
local function cuadro(parent, props)
	local hueco = UiKit.new("Frame", { Name = "Cuadro", BackgroundTransparency = 1 }, parent)
	for key, value in props do
		hueco[key] = value
	end
	local arte = Icons.art(hueco, { Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 })
	local duda = texto(hueco, { Name = "Duda", Size = UDim2.fromScale(0.6, 0.6), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Text = "?", ZIndex = 5 }, 40, true)
	local vista, gira, puesta = nil, nil, nil
	local function pon(id: string?, tengo: boolean, clave: string?, hazModelo: (() -> Model?)?)
		if clave ~= puesta then
			if vista then
				vista:Destroy()
			end
			vista, gira, puesta = nil, nil, clave
			local model = if clave and hazModelo then hazModelo() else nil
			if model then
				vista, gira = UiKit.viewport(hueco, model, { Name = "Vista", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
			end
		end
		arte.Visible = vista == nil and id ~= nil
		if arte.Visible then
			Icons.setArt(arte, id)
		end
		local tinte = if tengo then WHITE else SILUETA
		if vista then
			vista.ImageColor3 = tinte
		end
		for _, d in arte:GetChildren() do
			if d:IsA("ImageLabel") then
				d.ImageColor3 = tinte
			elseif not tengo and d:IsA("GuiObject") and d.Visible then
				arte.Visible = false -- dibujo de reserva hecho con cuadritos: no se puede teñir, basta con el «?»
			end
		end
		duda.Visible = not tengo and id ~= nil
	end
	return pon, function()
		return gira
	end
end

local function tarjeta(parent, nombre: string, alPulsar: () -> ())
	local carta: any = UiKit.card(parent, { Name = nombre }, alPulsar)
	carta.name.Name = "NombrePieza"
	carta.name.Size = at(1, -4, 1, -6)
	carta.name.Position = px(2, 3)
	carta.pon = cuadro(carta.holder, { Size = at(1, -8, 1, -14), Position = px(4, 14) })
	return carta
end

local function pideLucir(id: string, v: string)
	if remoto then
		if luce == id and variante == v then
			remoto:FireServer("guardar")
		else
			remoto:FireServer("lucir", id, v)
		end
	end
end

local function viaja(z: number)
	ColeccionPanel.cierra()
	local remote = remotes:FindFirstChild("Viajar")
	if remote then
		task.spawn(function()
			SoundController.play("travel")
			local ok, _, aviso = pcall(remote.InvokeServer, remote, "Mine", z)
			if ok and type(aviso) == "string" then
				Toasts.show(aviso)
			end
		end)
	end
end

------------------------------------------------------------------ PINTAR
local function pintaPuntos()
	local hay = next(nuevas) ~= nil
	for punto in puntos do
		punto.Visible = hay
	end
end

local function pintaFicha()
	local f = ui.ficha
	local pieza = elegida and Coleccion.pieza[elegida]
	local v = elegida and mejorVariante(elegida)
	local vitrina = tab == 2
	local abierta = not pieza or pieza.zona <= abiertas()
	ui.columna.Visible = elegida ~= nil and (not sola or dentro)
	if not elegida then
		return
	end
	local unica = pieza and pieza.unica
	local tengo = v ~= nil
	local color = Minerals.RARITY[Coleccion.rareza(elegida)].color
	f.escena.BackgroundColor3 = UiKit.tint(color, 0.72)
	f.escena.Size = at(1, -8, 0, if vitrina then 176 else 100)
	f.ahora.Visible = not vitrina and objetivo ~= nil and objetivo.id == elegida
	if vitrina then
		local peana = Coleccion.peana((Coleccion.cuenta(c)))
		f.pon(elegida, true, "urna" .. elegida .. v .. peana, function()
			return VitrinaModelo.urna(elegida, v, peana)
		end)
	elseif unica then
		f.pon(elegida, tengo, "unica" .. elegida, function()
			return VitrinaModelo.muestra(elegida)
		end)
	else
		f.pon(elegida, tengo)
	end

	local y = if vitrina then 184 else 108
	f.nombre.Text = if not abierta then "???" elseif unica and not tengo then "Muestra única" else elegida
	f.nombre.Position = px(3, y)
	f.texto.Position = px(3, y + 26)
	if vitrina then
		f.texto.Text = if not pieza then "Tesoro que encontraste picando." elseif unica then "Muestra única de " .. Fields[pieza.zona].name .. "."
			else string.format("Muestra %s de %s.", v, Fields[pieza.zona].name)
	elseif not abierta then
		f.texto.Text = queFalta(pieza.zona)
	elseif unica then
		f.texto.Text = if tengo then unica.texto else "Solo sale en " .. Fields[pieza.zona].name .. "."
	else
		f.texto.Text = Minerals.DESCRIPTION[elegida] or ""
	end

	local bits = if pieza then Coleccion.bits(c, elegida) else 0
	for i, def in Coleccion.VARIANTES do
		local fila = f.filas[i]
		fila.caja.Visible = not vitrina and not unica and abierta
		if fila.caja.Visible then
			local lograda = bit32.band(bits, def.bit) ~= 0
			fila.pista.Text = if lograda then "¡La tienes!" else pista(pieza.zona, pieza.indice, def.id)
			fila.pista.TextColor3 = if lograda then LOGRADO else COLORS.soft
			fila.tinta(lograda)
		end
	end
	f.como.Visible = not vitrina and unica ~= nil and not tengo and abierta
	f.vecesCaja.Visible = f.como.Visible
	if f.como.Visible then
		local n = Coleccion.reto(c, pieza.zona)
		f.como.Text = unica.haz .. "."
		f.veces(n / unica.meta, string.format("%d de %d", n, unica.meta))
	end
	local capa = pieza and capaDe(pieza.zona)
	f.capa.Visible = not vitrina and not unica and abierta and (pieza.def.rare or capa ~= nil)
	if f.capa.Visible then
		f.capa.Text = if pieza.def.rare then "En tu álbum suma un 5 % de monedas." else "La mina va ahora por la capa " .. capa .. "."
	end
	f.piezasCaja.Visible = vitrina
	f.base.Visible = vitrina
	if vitrina then
		local n, total = Coleccion.cuenta(c)
		local i = Coleccion.peana(n)
		local sigue = Coleccion.PEANAS[i + 1]
		f.piezas(if sigue then n / sigue.desde else 1, string.format("%d de %d piezas", n, total), Coleccion.PEANAS[i].color)
		f.base.Text = if sigue then string.format("Base de %s. Con %d piezas, de %s.", Coleccion.PEANAS[i].nombre, sigue.desde, sigue.nombre)
			else "¡Tienes la base Estrella, la mejor!"
	end
	f.lista.CanvasSize = px(0, if vitrina then 314 else 352)

	-- Botones de la ficha, repartidos a partes iguales.
	local puesta = tengo and luce == elegida and variante == v
	ui.lucir.frame.Visible = tengo
	ui.lucir.setText(if puesta then "GUARDAR" else "LUCIR")
	ui.lucir.setColor(if puesta then COLORS.purple else COLORS.blue)
	local falta = pieza and abierta and (if unica then not tengo else bits < 7)
	ui.ir.frame.Visible = not vitrina and falta == true and aqui() ~= pieza.zona
	ui.volver.frame.Visible = sola
	local fila = {}
	for _, boton in { ui.volver, ui.lucir, ui.ir } do
		if boton.frame.Visible then
			table.insert(fila, boton)
		end
	end
	local ancho = if sola then lado else FICHA
	local w = math.floor((ancho - (#fila - 1) * 8) / math.max(#fila, 1))
	for i, boton in fila do
		boton.frame.Size = px(w, 46)
		boton.frame.Position = px((i - 1) * (w + 8), 0)
	end
	if #fila > 0 then
		UiKit.even(fila, 20)
	end
end

local function elige(id: string?, entra: boolean?)
	elegida = id
	if entra and sola and id then
		dentro = true
		ui.ficha.lista.CanvasPosition = Vector2.zero
	end
	for _, carta in ui.cartas do
		carta.setSelected(carta.id == id)
	end
	for _, carta in ui.lucidas do
		carta.setSelected(carta.id == id)
	end
	ui.paginas[1].Visible = tab == 1 and not dentro
	ui.paginas[2].Visible = tab == 2 and not dentro
	pintaFicha()
end

local function pintaMinerales()
	local field, abierta = Fields[zona], zona <= abiertas()
	objetivo = Coleccion.siguiente(c, abiertas(), aqui())
	local n, total = Coleccion.cuenta(c, zona)
	ui.zona.Text = string.format("%d · %s", zona, field.name)
	ui.progreso(n / total, string.format("%d de %d", n, total), if abierta then field.accent else COLORS.grey)
	ui.anterior.setColor(if zona > 1 then COLORS.blue else COLORS.grey)
	ui.siguiente.setColor(if zona < math.min(abiertas() + 1, #Fields) then COLORS.blue else COLORS.grey)
	ui.busca.setText(queBuscar())
	ui.busca.setColor(if objetivo then COLORS.blue else COLORS.green)
	for i, carta in ui.cartas do
		local unica = i > #field.rocks
		local id = if unica then Coleccion.MUESTRAS[zona].id else field.rocks[i].id
		local bits = Coleccion.bits(c, id)
		carta.id = id
		carta.name.Text = if not abierta or (unica and bits == 0) then "???" elseif unica then Coleccion.MUESTRAS[zona].corto else id
		carta.setRarity(Minerals.RARITY[Coleccion.rareza(id)].color)
		carta.setLocked(not abierta)
		if unica then
			carta.pon(id, bits > 0, id, function()
				return VitrinaModelo.muestra(id)
			end)
			carta.count.Visible = abierta and bits == 0
			carta.count.Text = string.format("%d/%d", Coleccion.reto(c, zona), Coleccion.MUESTRAS[zona].meta)
		else
			carta.pon(id, bits > 0)
			for k, def in Coleccion.VARIANTES do
				carta.marcas[k].caja.Visible = abierta
				carta.marcas[k].tinta(bit32.band(bits, def.bit) ~= 0)
			end
		end
		carta.dot.Visible = nuevas[id] == true
	end
end

local function pintaVitrina()
	local lista = lucibles()
	for i = 1, math.max(math.min(#lista, MEJORES), #ui.lucidas) do
		local carta = ui.lucidas[i]
		if not carta then
			carta = tarjeta(ui.rejilla, "Luce_" .. i, function()
				elige(ui.lucidas[i].id, true)
			end)
			carta.frame.LayoutOrder = i
			carta.frame.SelectionOrder = -1 -- el mando empieza por la primera
			carta.badge.Name = "Puesta"
			carta.badge.Text = "PUESTA"
			carta.badge.BackgroundColor3 = COLORS.blue
			ui.lucidas[i] = carta
		end
		local item = if i <= MEJORES then lista[i] else nil
		carta.frame.Visible = item ~= nil
		carta.id = item and item.id
		if item then
			local pieza = Coleccion.pieza[item.id]
			local unica = pieza and pieza.unica
			carta.name.Text = if unica then unica.corto else item.id
			carta.setRarity(Minerals.RARITY[Coleccion.rareza(item.id)].color)
			carta.badge.Visible = item.id == luce
			carta.pon(item.id, true, if unica then item.id else nil, function()
				return VitrinaModelo.muestra(item.id)
			end)
		end
	end
	ui.vacia.Visible = #lista == 0
	ui.rejilla.Visible = #lista > 0
	if elegida == nil or not mejorVariante(elegida) then
		elegida = lista[1] and lista[1].id
	end
end

local function pinta()
	if not ui or not ui.ventana.frame.Visible then
		return
	end
	local n, total = Coleccion.cuenta(c)
	ui.total(n / total, string.format("%d de %d", n, total))
	for i, pestana in ui.pestanas do
		pestana.setColor(if i == tab then COLORS.blue else COLORS.row)
		pestana.setTextColor(if i == tab then WHITE else COLORS.soft)
	end
	if tab == 1 then
		pintaMinerales()
	else
		pintaVitrina()
	end
	elige(elegida)
end

------------------------------------------------------------------ COLOCAR
-- Todo se vuelve a colocar con cada cambio de tamaño, también dentro del mismo modo.
local function acomoda()
	local a = Ui.available(ui.gui)
	if a.X < 145 or a.Y < 140 then
		return
	end
	local frame = ui.ventana.frame
	compacta = a.X < 1020 or a.Y < 590
	sola = compacta and a.X < 608
	local w = if compacta then math.min(952, a.X - 18) else 880
	local h = if compacta then math.min(584, a.Y - 18) else 540
	local escala = if compacta then 1 else Ui.fitScale(ui.gui, 976, 566, 12, 1.15)
	ui.zoom:SetAttribute("Fija", escala)
	ui.zoom:SetAttribute("Base", escala)
	ui.zoom.Scale = escala
	frame.Size = px(w, h)
	frame.Position = UDim2.fromScale(0.5, if compacta then 0.5 else 0.51)
	ui.ventana.header.Visible = not compacta
	ui.cerrar.Size = if compacta then px(44, 44) else px(54, 54)
	ui.cerrar.Position = if compacta then at(1, -8, 0, 8) else at(1, 8, 0, -8)
	local borde, arriba = if compacta then 10 else 14, if compacta then 8 else 62
	local ancho = if compacta then math.floor((w - 2 * borde - 44 - 12) / 2) else 210
	for i, pestana in ui.pestanas do
		pestana.frame.Size = px(ancho, 44)
		pestana.frame.Position = px(borde + (i - 1) * (ancho + 6), arriba)
	end
	UiKit.even(ui.pestanas, 20)
	local alto = h - arriba - 52 - (if compacta then 8 else 14)
	ui.cuerpo.Position = px(borde, arriba + 52)
	ui.cuerpo.Size = px(w - 2 * borde, alto)
	lado = w - 2 * borde - (if sola then 0 else FICHA + 10)
	if not sola then
		dentro = false
	end
	for _, pagina in ui.paginas do
		pagina.Size = px(lado, alto)
	end
	ui.columna.Position = px(if sola then 0 else lado + 10, 0)
	ui.columna.Size = px(if sola then lado else FICHA, alto)
	ui.ficha.lista.Size = at(1, 0, 1, -52)

	-- MINERALES: zona arriba, qué buscar y las seis tarjetas.
	ui.siguiente.frame.Position = px(lado - 44, 0)
	ui.zona.Size = px(lado - 96, 24)
	ui.progresoCaja.Size = px(lado - 110, 20)
	local n = math.clamp(math.floor((lado - 6) / 118), 2, 3)
	local filas = math.ceil(#ui.cartas / n)
	local cw = math.floor((lado - 14 - (n - 1) * 10) / n)
	local ch = math.clamp(math.floor((alto - 52 - 60 - filas * 10) / filas), 112, 150)
	ui.minerales.Size = px(lado, alto - 52)
	ui.busca.frame.Size = px(lado - 14, 46)
	for i, carta in ui.cartas do
		carta.frame.Size = px(cw, ch)
		carta.frame.Position = px(4 + (i - 1) % n * (cw + 10), 58 + math.floor((i - 1) / n) * (ch + 10))
	end
	ui.minerales.CanvasSize = px(0, 58 + filas * (ch + 10))

	-- VITRINA: la misma rejilla.
	local columnas = math.max(2, math.floor((lado - 6) / 128))
	ui.celdas.CellSize = px(math.floor((lado - 20 - (columnas - 1) * 10) / columnas), 124)
	ui.rejilla.Size = px(lado, alto)
	ui.vacia.Size = px(lado - 40, 90)
	pinta()
end

------------------------------------------------------------------ CREAR
local function marca(parent, clase: string, props)
	local icono = Icons.new(parent, ICONO[clase], props)
	icono.Rotation = if clase == "honda" then 90 else 0 -- la flecha, hacia abajo
	return icono, function(lograda: boolean)
		if icono:IsA("ImageLabel") then
			icono.ImageColor3 = if lograda then WHITE else SILUETA
			icono.ImageTransparency = if lograda then 0 else 0.4
		else
			icono.Visible = lograda
		end
	end
end

local function pasa(paso: number)
	local nueva = zona + paso
	if nueva < 1 or nueva > math.min(abiertas() + 1, #Fields) then
		(if paso < 0 then ui.anterior else ui.siguiente).shake()
		return
	end
	zona = nueva
	elegida = if objetivo and objetivo.zona == zona then objetivo.id else Fields[zona].rocks[1].id
	pinta()
end

local function crea()
	local gui = UiKit.new("ScreenGui", { Name = "Coleccion", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	local ventana = UiKit.window(gui, "Coleccion", "COLECCIÓN", "gem", COLORS.purple, Vector2.new(880, 540), {})
	ventana.ownCompact = true
	local frame = ventana.frame
	ui = { gui = gui, ventana = ventana, zoom = frame:FindFirstChildOfClass("UIScale"), cerrar = frame.Cerrar, cartas = {}, lucidas = {}, paginas = {}, pestanas = {} }
	ui.total = UiKit.bar(ventana.header, { Name = "Total", Size = px(250, 28), AnchorPoint = Vector2.new(1, 0.5), Position = at(1, -64, 0.5, 0) }, COLORS.gold)
	for i, nombre in { "MINERALES", "VITRINA" } do
		ui.pestanas[i] = UiKit.button(frame, { Name = if i == 1 then "VerMinerales" else "VerVitrina", Size = px(210, 44) }, nombre, COLORS.row, nil, function()
			ColeccionPanel.open(if i == 1 then "minerales" else "vitrina", zona)
		end)
	end
	ui.cuerpo = UiKit.new("Frame", { Name = "Cuerpo", BackgroundTransparency = 1 }, frame)
	for i = 1, 2 do
		ui.paginas[i] = UiKit.new("Frame", { Name = "Pagina" .. i, BackgroundTransparency = 1 }, ui.cuerpo)
	end

	-- MINERALES
	local uno = ui.paginas[1]
	ui.anterior = UiKit.button(uno, { Name = "Anterior", Size = px(44, 44) }, "<", COLORS.blue, nil, function()
		pasa(-1)
	end)
	ui.siguiente = UiKit.button(uno, { Name = "Siguiente", Size = px(44, 44) }, ">", COLORS.blue, nil, function()
		pasa(1)
	end)
	ui.zona = texto(uno, { Name = "Zona", Position = px(48, 0), Size = px(400, 24) }, 21, true)
	ui.progreso, ui.progresoCaja = UiKit.bar(uno, { Name = "Progreso", Position = px(55, 25), Size = px(400, 20) }, COLORS.green)
	ui.minerales = UiKit.new("ScrollingFrame", {
		Name = "Minerales", Position = px(0, 52), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, ScrollBarImageColor3 = COLORS.soft,
		ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable, Selectable = false,
	}, uno)
	ui.busca = UiKit.button(ui.minerales, { Name = "Busca", Position = px(4, 4), Size = px(400, 46) }, "", COLORS.blue, "star", function()
		if objetivo then
			zona = objetivo.zona
			elegida = objetivo.id
			dentro = sola
			pinta()
		end
	end)
	ui.busca.frame.SelectionOrder = -1 -- el mando empieza por aquí, no por la X
	for i = 1, #Fields[1].rocks + 1 do
		local carta
		carta = tarjeta(ui.minerales, "Pieza_" .. i, function()
			nuevas[carta.id] = nil
			carta.dot.Visible = false
			elige(carta.id, true)
		end)
		carta.marcas = {}
		if i <= #Fields[1].rocks then
			for k, def in Coleccion.VARIANTES do
				local caja, tinta = marca(carta.frame, def.id, { Size = px(20, 20), Position = px(6 + (k - 1) * 22, 6), ZIndex = 4 })
				carta.marcas[k] = { caja = caja, tinta = tinta }
			end
		end
		ui.cartas[i] = carta
	end

	-- VITRINA
	ui.rejilla = UiKit.grid(ui.paginas[2], { Name = "Rejilla" }, Vector2.new(120, 124))
	ui.celdas = ui.rejilla:FindFirstChildOfClass("UIGridLayout")
	ui.vacia = texto(ui.paginas[2], { Name = "Vacia", Position = px(20, 40), TextWrapped = true, Text = "Pica tu primera roca y luce aquí lo que encuentres." }, 22, true)

	-- FICHA
	ui.columna = UiKit.new("Frame", { Name = "Columna", BackgroundTransparency = 1 }, ui.cuerpo)
	local lista = UiKit.new("ScrollingFrame", {
		Name = "Ficha", BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = COLORS.soft,
		ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable, Selectable = false,
	}, ui.columna)
	local f: any = { lista = lista, filas = {} }
	ui.ficha = f
	f.escena = UiKit.box(lista, { Name = "Escena", Position = px(3, 3), ClipsDescendants = true }, COLORS.well, 12)
	f.pon, f.gira = cuadro(f.escena, { Size = at(1, -12, 1, -10), Position = px(6, 5) })
	f.ahora = UiKit.tag(f.escena, { Name = "Ahora", Position = px(8, 8), ZIndex = 6, TextSize = 14 }, "BUSCA AHORA", COLORS.blue)
	f.nombre = texto(lista, { Name = "Nombre", Size = at(1, -8, 0, 25), TextXAlignment = LEFT }, 21, true)
	f.texto = texto(lista, { Name = "Texto", Size = at(1, -8, 0, 34), TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextColor3 = COLORS.soft }, 14)
	for i, def in Coleccion.VARIANTES do
		local caja = UiKit.box(lista, { Name = "Fila_" .. def.id, Size = at(1, -8, 0, 50), Position = px(3, 172 + (i - 1) * 55) }, COLORS.row, 10, true)
		local _, tinta = marca(caja, def.id, { Size = px(28, 28), Position = px(8, 11), ZIndex = 2 })
		texto(caja, { Name = "Variante", Size = at(1, -50, 0, 19), Position = px(44, 3), Text = def.nombre, TextXAlignment = LEFT }, 16, true)
		f.filas[i] = {
			caja = caja, tinta = tinta,
			pista = texto(caja, { Name = "Pista_" .. def.id, Size = at(1, -50, 0, 26), Position = px(44, 22), TextXAlignment = LEFT, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true }, 13),
		}
	end
	f.capa = texto(lista, { Name = "Capa", Size = at(1, -8, 0, 17), Position = px(3, 335), TextXAlignment = LEFT, TextColor3 = COLORS.soft }, 13)
	f.como = texto(lista, { Name = "Como", Size = at(1, -8, 0, 54), Position = px(3, 176), TextXAlignment = LEFT, TextWrapped = true }, 19, true)
	f.veces, f.vecesCaja = UiKit.bar(lista, { Name = "Veces", Size = at(1, -14, 0, 28), Position = px(6, 238) }, COLORS.orange)
	f.piezas, f.piezasCaja = UiKit.bar(lista, { Name = "Piezas", Size = at(1, -14, 0, 28), Position = px(6, 246) }, COLORS.gold)
	f.base = texto(lista, { Name = "Base", Size = at(1, -8, 0, 32), Position = px(3, 280), TextXAlignment = LEFT, TextWrapped = true, TextColor3 = COLORS.soft }, 14)

	local acciones = UiKit.new("Frame", { Name = "Acciones", BackgroundTransparency = 1, Position = at(0, 0, 1, -46), Size = at(1, 0, 0, 46) }, ui.columna)
	ui.volver = UiKit.button(acciones, { Name = "Volver", Size = px(120, 46) }, "VOLVER", COLORS.row, nil, function()
		dentro = false
		elige(elegida)
	end)
	ui.lucir = UiKit.button(acciones, { Name = "Lucir", Size = px(130, 46) }, "LUCIR", COLORS.blue, nil, function()
		local v = elegida and mejorVariante(elegida)
		if v then
			pideLucir(elegida, v)
		end
	end)
	ui.lucir.frame:SetAttribute("Tutorial", "vitrinaLucir")
	ui.ir = UiKit.button(acciones, { Name = "Ir", Size = px(130, 46) }, "IR", COLORS.blue, nil, function()
		viaja(Coleccion.pieza[elegida].zona)
	end)

	-- El modelo de la ficha gira despacio, y solo con la ventana abierta.
	local vuelta, reloj = nil, 0
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if vuelta then
			vuelta:Disconnect()
			vuelta = nil
		end
		if not frame.Visible then -- cerrada con la X, con el mando o tocando fuera: lo nuevo ya se ha visto
			table.clear(nuevas)
			pintaPuntos()
		elseif not Ui.reducedMotion() then
			vuelta = RunService.Heartbeat:Connect(function(dt)
				local gira = f.gira()
				if gira and ui.columna.Visible then
					reloj += dt * 0.8
					gira(0.45 + math.sin(reloj) * 0.6)
				end
			end)
		end
	end)
	Controles.window(frame, ColeccionPanel.cierra)
	Ui.onResize(gui, acomoda)
end

------------------------------------------------------------------ ABRIR Y CERRAR
function ColeccionPanel.open(pestana: string?, z: number?)
	if not ui then
		crea()
	end
	local estaba = ui.ventana.frame.Visible
	tab = if pestana == "vitrina" then 2 else 1
	dentro = false
	if tab == 1 then
		objetivo = Coleccion.siguiente(c, abiertas(), aqui())
		local nueva = not z and ultima and Coleccion.pieza[ultima]
		if nueva then
			zona, elegida = nueva.zona, ultima
		else
			zona = math.clamp(z or (objetivo and objetivo.zona) or abiertas(), 1, math.min(abiertas() + 1, #Fields))
			elegida = if objetivo and objetivo.zona == zona then objetivo.id else Fields[zona].rocks[1].id
		end
	else
		elegida = luce
	end
	ultima = nil
	if not estaba then
		ui.ventana.open()
	end
	acomoda()
	-- Ya se ha visto que hay algo nuevo: fuera el punto del botón. Los de las tarjetas, al tocarlas o al cerrar.
	for punto in puntos do
		punto.Visible = false
	end
end

function ColeccionPanel.cierra()
	if ui then
		ui.ventana.close()
	end
end

function ColeccionPanel.ventana()
	return ui and ui.ventana
end

-- Punto rojo en un botón de fuera mientras haya algo nuevo sin mirar.
function ColeccionPanel.aviso(boton: GuiObject)
	local punto = UiKit.dot(boton, { Name = "PuntoColeccion", Position = at(1, 6, 0, -6), AnchorPoint = Vector2.new(1, 0), Visible = false, ZIndex = 5 }, "!")
	puntos[punto] = true
	punto.Destroying:Once(function()
		puntos[punto] = nil
	end)
	pintaPuntos()
end

------------------------------------------------------------------ ESCUCHAR
local llega = {
	todo = function(foto)
		c = { muestras = foto.muestras or {}, retos = foto.retos or {} }
		luce, variante = if foto.luce ~= "" then foto.luce else nil, foto.variante
	end,
	nueva = function(id, bits)
		c.muestras[id] = bits
		nuevas[id], ultima = true, id
		if not (ui and ui.ventana.frame.Visible) then
			pintaPuntos()
		end
	end,
	reto = function(z, n)
		c.retos[tostring(z)] = n
	end,
	luce = function(id, v)
		luce, variante = id, v
	end,
}

-- nuevo = lo último de Remotes.State (lo pasa LuckPanel, que ya lo escuchaba). Llega con cada roca: solo se repinta
-- si han cambiado las zonas abiertas o los tesoros ganados, que es lo que se enseña aquí.
local vista = ""
function ColeccionPanel.estado(nuevo)
	estado = nuevo
	local suma = 0
	for _, veces in encontrados() do
		suma += tonumber(veces) or 0
	end
	local ahora = tostring(nuevo.zones) .. ":" .. suma
	if ahora ~= vista then
		vista = ahora
		pinta()
	end
end

function ColeccionPanel.start()
	task.spawn(function()
		remoto = remotes:WaitForChild("Coleccion")
		remoto.OnClientEvent:Connect(function(que, ...)
			local fn = llega[que]
			if fn then
				fn(...)
				pinta()
			end
		end)
		remoto:FireServer("lista")
	end)
end

return ColeccionPanel
