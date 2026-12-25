-- La pantalla de la práctica: arriba, cuatro botones (salir, habilidades, qué ataca el rival y su ritmo) y la
-- tarjeta del paso; abajo a la derecha, los cuatro mandos de siempre (BarraCombate). Cada botón enseña su tecla,
-- la del aparato que estés usando (PC, Xbox o PlayStation); en táctil no hay teclas: el botón es el mando.
--   Hud.nuevo(acciones) -> hud      acciones = { salir, tienda?, rival, ritmo, saltar, barra = { ... }, mantener }
--   hud:pon({ modo, ritmo, paso, cuenta, racha, mejor })   hud.barra   hud:teclas()   hud:quita()
--   Hud.sitio(ancho, alto)          el reparto, sin crear nada (pruebas)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local Practica = require(ReplicatedStorage:WaitForChild("Shared").Config.Practica)
local Barra = require(script.Parent.BarraCombate)
local BujiaDialogue = require(script.Parent.BujiaDialogue)
local Controles = require(script.Parent.Controles)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local Hud = {}
Hud.__index = Hud

local COLORS = UiKit.COLORS
local K = Enum.KeyCode
local FLECHAS = { [K.DPadUp] = "↑", [K.DPadDown] = "↓", [K.DPadLeft] = "←", [K.DPadRight] = "→" }
-- { acción, texto, color, tecla, botón del mando }
local BOTONES = {
	{ "salir", "SALIR", COLORS.grey, K.P, K.DPadDown },
	{ "tienda", "HABILIDADES", COLORS.purple, K.H, K.DPadLeft },
	{ "rival", "RIVAL", COLORS.blue, K.T, K.DPadRight },
	{ "ritmo", "RITMO", COLORS.blue, K.V, K.DPadUp },
}
local MANDOS = { { "clic", K.ButtonX, "GOLPE" }, { "C", K.ButtonL2, "GUARDIA" }, { "Q", K.ButtonB, "ESQUIVA" }, { "R", K.ButtonY, "HABILIDAD" } }
local SALTAR = { K.K, K.ButtonL3 }

local function aparato(): string
	return BujiaDialogue.device()
end
local function nombre(tecla, boton): string
	if aparato() == "Gamepad" then
		return FLECHAS[boton] or Controles.label(boton)
	end
	return tecla.Name
end
-- Cómo se llama el mando `i` (1 golpe, 2 guardia, 3 esquiva, 4 habilidad) en el aparato que usas.
function Hud.mando(i: number): string
	local m, quien = MANDOS[i], aparato()
	return if quien == "Touch" then m[3] elseif quien == "Gamepad" then Controles.label(m[2]) else m[1]
end

------------------------------------------------------------------ REPARTO
-- Medidas en píxeles de verdad, sin encoger: 44 de alto como poco y letra de 14 o más.
function Hud.sitio(w: number, h: number, cuantos: number?)
	local n = cuantos or 4
	local M, HUECO, ALTO = 10, 8, 44
	local ancha, baja = w >= 1100, h < 420
	local enana = w > h and w < 540 -- móvil tumbado muy pequeño: la tarjeta, a la izquierda de tu personaje
	local columnas = if w >= 540 or enana then n else 2
	local ancho = math.floor(math.min(186, (w - 2 * M - HUECO * (columnas - 1)) / columnas))
	local botones = {}
	for i = 1, n do
		local col, fila = (i - 1) % columnas, math.floor((i - 1) / columnas)
		local x = M + col * (ancho + HUECO)
		if ancha and i > n - 2 then -- los dos del rival, a la derecha: el centro queda para la tarjeta
			x = w - M - (n - i + 1) * ancho - (n - i) * HUECO
		end
		botones[i] = { x = x, y = 8 + fila * (ALTO + HUECO), w = ancho, h = ALTO }
	end
	if enana then
		return { botones = botones, tarjeta = { x = 8, y = 58, w = math.floor(w / 2) - 26, h = 64 }, baja = true, enana = true }
	end
	local filas = math.ceil(n / columnas)
	local tw = math.min(if baja then 400 else 440, w - 2 * M)
	local ty = if ancha then 8 else 8 + filas * (ALTO + HUECO)
	return { botones = botones, tarjeta = { x = math.floor((w - tw) / 2), y = ty, w = tw, h = if baja then 60 else 78 }, baja = baja }
end

------------------------------------------------------------------ PIEZAS
local function chapa(parent: Instance, props): TextLabel
	local label = UiKit.new("TextLabel", {
		Name = "Tecla", BackgroundColor3 = COLORS.ink, BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = Color3.new(1, 1, 1),
		Text = "", ZIndex = 6,
	})
	for key, value in props do
		(label :: any)[key] = value
	end
	UiKit.new("UICorner", { CornerRadius = UDim.new(0, 7) }, label)
	UiKit.new("UIStroke", { Thickness = 1.5, Color = COLORS.soft, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, label)
	label.Parent = parent
	return label
end

function Hud.nuevo(acciones)
	local gui = UiKit.new("ScreenGui", { Name = "PracticaCombate", ResetOnSpawn = false, DisplayOrder = 6 })
	local self = setmetatable({ gui = gui, acciones = acciones, botones = {}, cables = {}, lista = {} }, Hud)
	for _, spec in BOTONES do
		if acciones[spec[1]] then
			local b = UiKit.button(gui, { Name = spec[1], Size = UDim2.fromOffset(150, 44) }, spec[2], spec[3], nil, acciones[spec[1]])
			b.frame.Selectable = false -- con mando van por la cruceta
			table.insert(self.botones, { spec = spec, boton = b, tecla = chapa(b.frame, { Size = UDim2.fromOffset(24, 22), Position = UDim2.fromOffset(-5, -7) }) })
		end
	end
	local card = UiKit.box(gui, { Name = "Paso", Size = UDim2.fromOffset(440, 78), Visible = false }, COLORS.panel, 14)
	self.tarjeta = card
	self.titulo = UiKit.label(card, { Name = "Titulo", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.gold })
	self.texto = UiKit.label(card, { Name = "Texto", TextXAlignment = Enum.TextXAlignment.Left, RichText = true }, true)
	self.cuenta = UiKit.label(card, { Name = "Cuenta", TextXAlignment = Enum.TextXAlignment.Right })
	for label, tope in { [self.titulo] = 24, [self.texto] = 18, [self.cuenta] = 22 } do
		local limite = label:FindFirstChildOfClass("UITextSizeConstraint")
		if limite then
			limite.MaxTextSize = tope
		end
	end
	self.saltar = UiKit.button(card, { Name = "Saltar", Size = UDim2.fromOffset(104, 44), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0) }, "SALTAR", COLORS.grey, nil, acciones.saltar)
	self.saltar.frame.Selectable = false
	self.saltarTecla = chapa(self.saltar.frame, { Size = UDim2.fromOffset(26, 22), Position = UDim2.fromOffset(-5, -7) })
	self.barra = Barra.new(gui, acciones.barra, acciones.mantener)
	gui.Parent = player:WaitForChild("PlayerGui")
	local function coloca()
		self:coloca()
	end
	table.insert(self.cables, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(coloca))
	table.insert(self.cables, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		self:teclas()
	end))
	self:coloca()
	self:teclas()
	return self
end

function Hud:coloca()
	local size = self.gui.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return
	end
	local sitio = Hud.sitio(size.X, size.Y, #self.botones)
	for i, item in self.botones do
		local at = sitio.botones[i]
		item.boton.frame.Position, item.boton.frame.Size = UDim2.fromOffset(at.x, at.y), UDim2.fromOffset(at.w, at.h)
	end
	local t = sitio.tarjeta
	self.tarjeta.Position, self.tarjeta.Size = UDim2.fromOffset(t.x, t.y), UDim2.fromOffset(t.w, t.h)
	self.enana = sitio.enana == true
	local saltar = if self.enana then 60 else 104
	self.saltar.frame.Size = UDim2.fromOffset(saltar, 44)
	local derecha = if self.saltar.frame.Visible then 8 + saltar + 8 else 8
	local alto = if self.enana then 20 elseif sitio.baja then 24 else 30
	local cuenta = if self.cuenta.Text == "" then 0 elseif self.enana then 26 else 44
	self.titulo.Position, self.titulo.Size = UDim2.fromOffset(12, 6), UDim2.new(1, -derecha - cuenta - 18, 0, alto)
	self.cuenta.Position, self.cuenta.Size = UDim2.new(1, -derecha - cuenta - 4, 0, 6), UDim2.fromOffset(cuenta, alto)
	self.texto.Position, self.texto.Size = UDim2.fromOffset(12, 6 + alto + 2), UDim2.new(1, -derecha - 14, 1, -alto - 14)
end

-- Las teclas cambian solas al pasar de teclado a mando o a táctil.
function Hud:teclas()
	local tactil = aparato() == "Touch"
	for _, item in self.botones do
		item.tecla.Visible = not tactil
		item.tecla.Text = nombre(item.spec[4], item.spec[5])
	end
	self.saltarTecla.Visible = not tactil
	self.saltarTecla.Text = nombre(SALTAR[1], SALTAR[2])
	self.avisos = nil
	self.dicho = nil
	if self.ultimo then
		self:pon(self.ultimo)
	end
end

-- Lo que dice el letrero que sale sobre tu cabeza (AvisoAtaque), con la tecla de tu aparato.
function Hud:textos()
	if not self.avisos then
		self.avisos = { guardia = "Mantén {" .. Hud.mando(2) .. "}", esquiva = "Pulsa {" .. Hud.mando(3) .. "}", aguanta = "Sigue así" }
	end
	return self.avisos
end

function Hud:pon(e)
	self.ultimo = e
	for _, item in self.botones do
		local que = item.spec[1]
		local texto = if que == "rival" then "RIVAL: " .. e.modo.nombre elseif que == "ritmo" then "RITMO: " .. e.ritmo.nombre else item.spec[2]
		if item.dice ~= texto then
			item.dice = texto
			item.boton.setText(texto)
		end
	end
	local paso = e.paso
	local titulo, texto, cuenta
	if paso then
		titulo, cuenta = paso.titulo, if paso.veces and paso.veces > 1 then e.cuenta .. "/" .. paso.veces else ""
		texto = paso.texto
		if paso.boton then
			texto = string.gsub(texto, "{tecla}", "{" .. Hud.mando(paso.boton) .. "}")
		end
	elseif e.racha > 0 then
		titulo, texto, cuenta = "RACHA " .. e.racha, "Tu mejor racha: " .. e.mejor, ""
	end
	self.tarjeta.Visible = titulo ~= nil
	local dicho = (titulo or "") .. "|" .. (texto or "") .. "|" .. (cuenta or "")
	if titulo and dicho ~= self.dicho then
		self.dicho = dicho
		self.titulo.Text, self.texto.Text, self.cuenta.Text = titulo, BujiaDialogue.format(texto), cuenta
		self.saltar.frame.Visible = paso ~= nil and paso.boton ~= nil
		self:coloca() -- sin botón o sin cuenta, el texto usa todo el ancho
	end
end

function Hud:quita()
	for _, cable in self.cables do
		cable:Disconnect()
	end
	self.barra.quita()
	self.gui:Destroy()
end

Hud.BOTONES, Hud.SALTAR, Hud.chapa = BOTONES, SALTAR, chapa
return Hud
