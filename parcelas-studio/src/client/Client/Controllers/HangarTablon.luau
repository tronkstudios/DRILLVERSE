-- EL TABLÓN DEL AHORRO Y LOS ESTANDARTES DEL HANGAR. El tablón dice cuál es tu siguiente meca, lo que cuesta y lo que te
-- falta, con letras que se leen desde la puerta. Cada estandarte se enciende con el color de su meca cuando es tuyo.
-- Cada jugador ve lo suyo: el dibujo está en su PlayerGui y el color de la tela solo cambia en su pantalla.
--   Tablon.start(leer, cerca)   Tablon.pintar()
local CollectionService = game:GetService("CollectionService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local Estado = require(script.Parent.HangarEstado)
local Theme = require(script.Parent.Theme)
local UiKit = require(script.Parent.UiKit)

local PUNTOS = 50 -- por stud: el tablón mide 12 x 6 y el lienzo sale de 600 x 300
local APAGADO = Color3.fromRGB(92, 98, 116)
local VERDE = Color3.fromRGB(130, 235, 150)

local Tablon = {}
local leer: any, cerca: any = nil, nil
local lienzo: any = nil

local function montar(pieza: BasePart)
	local gui = UiKit.new("SurfaceGui", {
		Name = "TablonDeMecas", Adornee = pieza, Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = PUNTOS,
		LightInfluence = 0, MaxDistance = 160, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	-- Letra grande que se encoge si no cabe.
	local function texto(nombre: string, x: number, y: number, w: number, h: number, color: Color3?, lado: Enum.TextXAlignment?): TextLabel
		local t = Theme.text(gui, "display", {
			Name = nombre, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), TextScaled = true,
			TextColor3 = color or Theme.COLORS.text, TextXAlignment = lado or Enum.TextXAlignment.Left,
		})
		UiKit.new("UITextSizeConstraint", { MaxTextSize = h, MinTextSize = 12 }, t)
		return t
	end
	local l: any = { gui = gui, pieza = pieza }
	l.rotulo = texto("Rotulo", 22, 16, 330, 40, Theme.COLORS.soft)
	l.precio = texto("Precio", 410, 10, 168, 54, Theme.COLORS.coins, Enum.TextXAlignment.Right)
	l.moneda = Icons.new(gui, "coin", { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(356, 12) })
	l.nombre = texto("Nombre", 22, 64, 556, 78)
	l.barra, l.poner = Theme.bar(gui, { Name = "Ahorro", Position = UDim2.fromOffset(22, 154), Size = UDim2.fromOffset(556, 34) }, UiKit.COLORS.gold)
	l.falta = texto("Falta", 22, 200, 556, 84)
	lienzo = l
end

function Tablon.pintar()
	if not cerca() then
		return
	end
	local s = leer()
	for _, tela in CollectionService:GetTagged("MecaEstandarte") do
		local id = tela:GetAttribute("Meca")
		if type(id) == "number" then
			tela.Color = if Estado.tuyo(id, s) then (Estado.colores(id)) else APAGADO
		end
	end
	local pieza = CollectionService:GetTagged("MecaTablon")[1]
	if lienzo and lienzo.pieza ~= pieza then
		lienzo.gui:Destroy()
		lienzo = nil
	end
	if not pieza then
		return
	elseif not lienzo then
		montar(pieza)
	end
	local id = s.obra or s.siguiente
	local cuesta = s.obra == nil and id ~= nil
	local l = lienzo
	l.precio.Visible, l.moneda.Visible = cuesta, cuesta
	if s.obra then
		l.rotulo.Text, l.nombre.Text = "EN OBRA", Estado.nombre(id)
		l.falta.Text, l.falta.TextColor3 = "LISTO EN " .. Estado.reloj(Estado.quedan(s)), UiKit.COLORS.orange
		l.poner(Estado.hecho(s), UiKit.COLORS.orange)
	elseif id then
		local precio = Estado.precio(id)
		local falta = math.max(math.ceil(precio - s.monedas), 0)
		l.rotulo.Text, l.nombre.Text, l.precio.Text = "TU SIGUIENTE MECA", Estado.nombre(id), NumberFormat(precio)
		l.falta.Text = if falta > 0 then "TE FALTAN " .. NumberFormat(falta) else "¡YA TE LLEGA!"
		l.falta.TextColor3 = if falta > 0 then Theme.COLORS.coins else VERDE
		if s.duda and s.duda.id == id then -- compra sin aclarar: las monedas de ahora no dicen nada
			l.falta.Text, l.falta.TextColor3 = "COMPROBANDO…", Theme.COLORS.soft
		end
		l.poner(math.clamp(s.monedas / math.max(precio, 1), 0, 1), if falta > 0 then UiKit.COLORS.gold else UiKit.COLORS.green)
	else
		l.rotulo.Text, l.nombre.Text = "HANGAR COMPLETO", "¡Tienes los ocho!"
		l.falta.Text, l.falta.TextColor3 = "ELIGE CON CUÁL PICAR", VERDE
		l.poner(1, UiKit.COLORS.green)
	end
end

function Tablon.start(comoLeer: () -> any, siCerca: () -> boolean)
	leer, cerca = comoLeer, siCerca
	for _, etiqueta in { "MecaTablon", "MecaEstandarte" } do -- si el edificio llega después que tú
		CollectionService:GetInstanceAddedSignal(etiqueta):Connect(function()
			task.defer(Tablon.pintar)
		end)
	end
end

return Tablon
