-- La ventana de habilidades de la sala de práctica (lote 12). Se elige una, se prueba gratis con el muñeco, se compra con
-- monedas del juego y se queda puesta. Ni Robux ni ventana de compra de Roblox.
--   Tienda.hay() -> false si el servidor no las tiene: entonces no sale el botón y usas la de tu taladro
--   Tienda.equipada() -> id     Tienda.start(tu)     Tienda.stop()     Tienda.alterna()     Tienda.abierta()
--   Tienda.sitio(ancho, alto)   el reparto, sin crear nada (pruebas)
-- Lo que tienes lo dice el servidor en dos atributos tuyos (Services/PracticaHabilidadesService). Un toque, un cobro: se
-- manda el precio que enseñaba el botón y el freno de CompraTaller dura hasta la respuesta, aunque el estado llegue antes.
-- En la mano solo cambia lo que confirma el servidor, salvo PROBAR. Con una compra a medias no se equipa: al confirmarse se
-- pone la recién comprada, y se perdería lo último que has elegido (josemi, 25-12, 08:26).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Habilidades = require(Shared.Config.PracticaHabilidades)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local CompraTaller = require(script.Parent.CompraTaller)
local Controles = require(script.Parent.Controles)
local SoundController = require(script.Parent.SoundController)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local COLORS, WHITE = UiKit.COLORS, Color3.new(1, 1, 1)
local COMPRA = "PracticaHabilidad" -- el freno: uno por habilidad
local SIN_RESPUESTA = "No ha contestado. No la pagues otra vez: si se compró, aparecerá aquí"
local ESPERA = "Espera: se está guardando tu compra. Después podrás cambiar"

local Tienda = {}
local tu = nil -- tú, mientras estás en la sala
local ventana = nil -- se crea la primera vez que se abre; después solo se esconde
local abierto = false
local elegida = Habilidades.GRATIS
local enVuelo = 0 -- compras mandadas y sin contestar
local duda: string? = nil -- la que el servidor ha dicho que aún está guardando
local equipando: string? = nil -- pedida y sin contestar
local probando = false -- lo último ha sido PROBAR: lo que confirme el servidor no te la quita de la mano
local aviso: { texto: string, color: Color3 }? = nil -- ocupa el sitio de la frase hasta que eliges otra

------------------------------------------------------------------ LO QUE TIENES
local function remoto(): any
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return remotes and remotes:FindFirstChild("PracticaHabilidades")
end
function Tienda.equipada(): string?
	return player:GetAttribute("HabilidadPuesta")
end
function Tienda.hay(): boolean
	return Tienda.equipada() ~= nil and remoto() ~= nil
end
local function mia(id: string): boolean
	return table.find(string.split(player:GetAttribute("HabilidadesMias") or "", ","), id) ~= nil
end
local function aMedias(): boolean
	if duda and mia(duda) then
		duda = nil
	end
	return enVuelo > 0 or duda ~= nil
end
local function cartera(): any
	local datos = player:FindFirstChild("leaderstats")
	return datos and datos:FindFirstChild("Monedas")
end

------------------------------------------------------------------ REPARTO
-- Medidas en píxeles de verdad, sin encoger. Tumbada, tres columnas y todo lo de abajo en una fila; de pie, dos columnas
-- y la frase encima de los botones.
function Tienda.sitio(w: number, h: number)
	local BORDE, HUECO, CABEZA = 10, 8, 44
	local ancho = math.min(w - 16, 720)
	local depie = ancho < 440
	local columnas = if depie then 2 else 3
	local filas = math.ceil(#Habilidades.LISTA / columnas)
	local boton = if h < 300 then 44 else 50
	local abajo = if depie then 40 + HUECO + boton else boton
	local libre = h - 16 - CABEZA - 3 * HUECO - abajo - (filas - 1) * HUECO
	local cw, ch = math.floor((ancho - 2 * BORDE - (columnas - 1) * HUECO) / columnas), math.min(96, math.floor(libre / filas))
	local cartas, y = {}, CABEZA + HUECO
	for i in Habilidades.LISTA do
		local col, fila = (i - 1) % columnas, math.floor((i - 1) / columnas)
		cartas[i] = { x = BORDE + col * (cw + HUECO), y = y + fila * (ch + HUECO), w = cw, h = ch }
	end
	y += filas * (ch + HUECO)
	local bw = if depie then math.floor((ancho - 2 * BORDE - HUECO) / 2) else math.floor(math.clamp(ancho * 0.28, 128, 190))
	local fila = if depie then y + 40 + HUECO else y
	local derecha = ancho - BORDE - bw
	return {
		ancho = ancho, alto = fila + boton + HUECO, cartas = cartas, icono = if ch < 64 then 28 else math.floor(math.min(ch - 16, cw * 0.27, 60)),
		comprar = { x = derecha, y = fila, w = bw, h = boton }, probar = { x = derecha - HUECO - bw, y = fila, w = bw, h = boton },
		frase = { x = BORDE + 2, y = y, w = if depie then ancho - 2 * BORDE - 4 else derecha - 2 * HUECO - bw - BORDE, h = if depie then 40 else boton },
		cabeza = CABEZA,
	}
end
local function letra(label: TextLabel, tope: number)
	local limite = label:FindFirstChildOfClass("UITextSizeConstraint") or UiKit.new("UITextSizeConstraint", nil, label)
	limite.MaxTextSize = tope
	return label
end
-- La mayor (hasta 20) con la que cabe entera la palabra más larga: Roblox parte las palabras antes que encoger la letra.
local function sinPartir(label: TextLabel, ancho: number)
	local larga = 0
	for palabra in string.gmatch(label.Text, "%S+") do
		larga = math.max(larga, TextService:GetTextSize(palabra, 100, label.Font, Vector2.new(9999, 400)).X / 100)
	end
	letra(label, math.clamp(math.floor((ancho - 3) / math.max(larga, 0.1)), 9, 20))
end
local function pon(object: GuiObject, at)
	object.Position, object.Size = UDim2.fromOffset(at.x, at.y), UDim2.fromOffset(at.w, at.h)
end
local function coloca()
	local size = ventana.gui.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return
	end
	local s = Tienda.sitio(size.X, size.Y)
	ventana.frame.Size = UDim2.fromOffset(s.ancho, s.alto)
	for i, def in Habilidades.LISTA do
		local c, at = ventana.cartas[def.id], s.cartas[i]
		pon(c.frame, at)
		local x = 8 + s.icono + 8
		c.icono.Position, c.icono.Size = UDim2.new(0, 8, 0.5, 0), UDim2.fromOffset(s.icono, s.icono)
		c.nombre.Position, c.nombre.Size = UDim2.fromOffset(x, 3), UDim2.new(1, -x - 6, 1, -25)
		sinPartir(c.nombre, at.w - x - 6)
		c.estado.Position, c.estado.Size = UDim2.new(0, x, 1, -22), UDim2.new(1, -x - 6, 0, 19)
	end
	pon(ventana.probar.frame, s.probar)
	pon(ventana.comprar.frame, s.comprar)
	pon(ventana.frase, s.frase)
end

------------------------------------------------------------------ PINTAR
local function pinta()
	if not abierto then
		return
	end
	local v, dinero, puesta = ventana, cartera(), Tienda.equipada()
	local saldo = if dinero then dinero.Value else 0
	v.monedas.Text = NumberFormat(saldo)
	for id, c in v.cartas do
		local precio, suya = Habilidades.porId[id].precio, mia(id)
		c.frame.BackgroundColor3 = if id == elegida then COLORS.blue:Lerp(COLORS.row, 0.45) else COLORS.row
		c.borde.Color, c.borde.Thickness = if id == elegida then WHITE else COLORS.ink, if id == elegida then 3 else 2
		c.frame.SelectionOrder = if id == elegida then -1 else 0 -- con mando se empieza por ella
		if id == puesta and (not tu or tu.id == id) then
			c.estado.Text, c.estado.TextColor3 = "LA LLEVAS", Color3.fromRGB(125, 235, 140)
		elseif suya then
			c.estado.Text, c.estado.TextColor3 = "TUYA", COLORS.soft
		elseif tu and tu.id == id then
			c.estado.Text, c.estado.TextColor3 = "PROBANDO", Color3.fromRGB(130, 205, 255)
		else
			c.estado.Text, c.estado.TextColor3 = NumberFormat(precio), if saldo >= precio then Color3.fromRGB(255, 205, 80) else COLORS.cantAfford
		end
	end
	local def = Habilidades.porId[elegida]
	local suya = mia(elegida)
	v.visto = { precio = def.precio } -- lo que enseña el botón: es lo que se manda al pulsarlo
	local texto, color
	if suya then
		local usa, pedida = tu ~= nil and tu.id == elegida and puesta == elegida, equipando == elegida
		texto = if usa then "LA LLEVAS" elseif pedida then "EQUIPANDO…" else "EQUIPAR"
		color = if usa or pedida or aMedias() then COLORS.grey else COLORS.green
	elseif CompraTaller.pidiendo(COMPRA, elegida, v.visto) then
		texto, color = CompraTaller.ESPERA, COLORS.grey
	else
		texto, color = "COMPRAR " .. NumberFormat(def.precio), if saldo >= def.precio then COLORS.green else COLORS.grey
	end
	v.comprar.setText(texto)
	v.comprar.setColor(color)
	v.probar.frame.Visible = not suya
	v.frase.Text = if aviso then aviso.texto else def.frase
	v.frase.TextColor3 = if aviso then aviso.color else COLORS.soft
end
local function di(texto: string?, bien: boolean?)
	aviso = if texto then { texto = texto, color = if bien then Color3.fromRGB(125, 235, 140) else Color3.fromRGB(255, 190, 90) } else nil
	pinta()
end
local function elige(id: string)
	elegida = id
	di(nil)
end

------------------------------------------------------------------ PROBAR, COMPRAR Y EQUIPAR
function Tienda.abierta(): boolean
	return abierto
end
local function cierra()
	abierto = false
	if ventana then
		ventana.frame.Visible = false
	end
end
-- contesta(ok, texto, motivo): sin texto, el servidor no tiene nada que decir (ya era tuya). Motivo "corte": no ha contestado.
local function pide(accion: string, id: string, visto, contesta: (boolean, string?, string?) -> ())
	task.spawn(function()
		local bien, ok, texto, info = pcall(function()
			return remoto():InvokeServer(accion, id, visto)
		end)
		if bien then
			contesta(ok == true, texto, if type(info) == "table" then info.motivo else nil)
		else
			contesta(false, nil, "corte")
		end
	end)
end
local function probar()
	probando = true
	if tu then
		tu:lleva(elegida)
	end
	cierra() -- a pegar al muñeco
end
local function comprar()
	local id = elegida
	if mia(id) then
		if aMedias() then
			di(ESPERA)
			ventana.comprar.shake()
		elseif Tienda.equipada() == id then
			probando = false -- ya es la tuya: solo dejas de probar la otra
			if tu then
				tu:lleva(id)
			end
			pinta()
		elseif equipando ~= id then
			equipando, probando = id, false
			pinta()
			pide("Equipar", id, nil, function(ok, texto)
				if equipando == id then
					equipando = nil
				end
				if elegida == id then
					di(if ok then nil else texto or "No se ha podido equipar: prueba otra vez")
				end
			end)
		end
		return
	end
	CompraTaller.pide(function(_, que, visto, contesta)
		enVuelo += 1
		probando = false
		pide("Comprar", que, visto, function(ok, texto, motivo)
			enVuelo -= 1
			if ok then
				SoundController.play("buy")
			elseif motivo == "incierto" then
				duda = que
			end
			if elegida == que then
				di(if ok then (if probando then "¡Es tuya!" else "¡Es tuya y ya la llevas!") elseif motivo == "corte" then SIN_RESPUESTA else texto, ok)
			else
				pinta()
			end
			contesta(ok)
		end)
	end, COMPRA, id, ventana.visto, ventana.comprar.shake)
end

------------------------------------------------------------------ LA VENTANA
local function carta(parent: Instance, def)
	local frame = UiKit.new("TextButton", { Name = def.id, Text = "", AutoButtonColor = false, BackgroundColor3 = COLORS.row, BorderSizePixel = 0 })
	UiKit.new("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	local borde = UiKit.new("UIStroke", { Thickness = 2, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	local icono = Icons.new(frame, def.icono, { AnchorPoint = Vector2.new(0, 0.5) })
	local nombre = UiKit.label(frame, { Name = "Nombre", Text = Combat.Abilities[def.id].name, TextXAlignment = Enum.TextXAlignment.Left })
	local estado = letra(UiKit.label(frame, { Name = "Estado", TextXAlignment = Enum.TextXAlignment.Left }), 18)
	frame.Activated:Connect(function()
		SoundController.play("click")
		elige(def.id)
	end)
	frame.Parent = parent
	return { frame = frame, borde = borde, icono = icono, nombre = nombre, estado = estado }
end
local function crea()
	local gui = UiKit.new("ScreenGui", { Name = "PracticaHabilidades", ResetOnSpawn = false, DisplayOrder = 8 })
	local frame = UiKit.box(gui, { Name = "Ventana", Visible = false, Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, COLORS.panel, 16)
	local v = { gui = gui, frame = frame, cartas = {}, visto = { precio = 0 } }
	letra(UiKit.label(frame, { Name = "Titulo", Text = "HABILIDADES", Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -196, 0, 28), TextXAlignment = Enum.TextXAlignment.Left }), 24)
	v.monedas = letra(UiKit.value(frame, { Name = "Monedas", Position = UDim2.new(1, -180, 0, 6), Size = UDim2.fromOffset(122, 32) }, "coin"), 20)
	for _, def in Habilidades.LISTA do
		v.cartas[def.id] = carta(frame, def)
	end
	v.frase = letra(UiKit.label(frame, { Name = "Frase", TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true }, true), 18)
	v.probar = UiKit.button(frame, { Name = "Probar", Size = UDim2.fromOffset(140, 50) }, "PROBAR", COLORS.blue, nil, probar)
	v.comprar = UiKit.button(frame, { Name = "Comprar", Size = UDim2.fromOffset(140, 50) }, "", COLORS.green, nil, comprar)
	UiKit.button(frame, { Name = "Cerrar", Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, 0), SelectionOrder = 5 }, "X", COLORS.red, nil, cierra)
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(coloca)
	Controles.window(frame, cierra) -- fondo oscuro, foco del mando y B para cerrar
	CompraTaller.alCambiar(pinta)
	return v
end

------------------------------------------------------------------ ENTRAR Y SALIR
local cables: { RBXScriptConnection } = {} -- solo mientras estás en la sala
function Tienda.stop()
	cierra()
	tu, probando = nil, false
	for _, cable in cables do
		cable:Disconnect()
	end
	table.clear(cables)
end
function Tienda.start(quien)
	Tienda.stop()
	tu = quien
	table.insert(cables, player:GetAttributeChangedSignal("HabilidadesMias"):Connect(function()
		aMedias() -- si era la que estaba en duda, ya consta
		pinta()
	end))
	table.insert(cables, player:GetAttributeChangedSignal("HabilidadPuesta"):Connect(function()
		local id = Tienda.equipada()
		if tu and id and not probando then
			tu:lleva(id) -- recién comprada o equipada: ya la llevas
		end
		pinta()
	end))
	local dinero = cartera()
	if dinero then
		table.insert(cables, dinero.Changed:Connect(pinta))
	end
end
function Tienda.alterna()
	if abierto then
		cierra()
	elseif tu then
		ventana = ventana or crea()
		abierto = true
		elige(tu.id)
		coloca()
		ventana.frame.Visible = true
	end
end

return Tienda
