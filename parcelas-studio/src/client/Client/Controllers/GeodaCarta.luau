-- La tarjeta del premio de una geoda: qué es, qué gana, dónde está y con qué probabilidad ha salido. La pone GeodaEscena.
--   GeodaCarta.datos(recibo) -> textos y colores, sin dibujar nada (se prueba aparte)
--   GeodaCarta.sitio(ancho, alto, dosBotones) -> { x, y, w, h, lado, juntos }   en píxeles; la escena encuadra el robot en lo que
--     queda libre. juntos = pantalla baja: los dos botones van en la misma fila
--   GeodaCarta.nueva(padre, datos, alPulsar) -> { marco, colocar(), pulsar(acción), quitar() }   alPulsar("seguir" | "trabajar" | "hangar")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Brainbots = require(Shared.Config.Brainbots)
local Gacha = require(Shared.Config.Gacha)
local LuckyBlock = require(Shared.Config.LuckyBlock)
local Miners = require(Shared.Config.Miners)
local NumberFormat = require(Shared.NumberFormat)
local Controles = require(script.Parent.Controles)
local Motion = require(script.Parent.Motion)
local UiKit = require(script.Parent.UiKit)

local GeodaCarta = {}
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local ORO, SUAVE, VERDE = RGB(255, 214, 90), UiKit.COLORS.soft, RGB(150, 240, 160)
local ESPERA = 0.35 -- s sin hacer caso: el toque que venía de antes no se lleva la tarjeta por delante
local BOTON = 48 -- alto de los botones, en píxeles de verdad
local FREDOKA, GOTHAM, FINA = Enum.Font.FredokaOne, Enum.Font.GothamBold, Enum.Font.GothamMedium

-- La ficha de un meca de geoda, si ese catálogo está.
local function mecaDe(id)
	local modulo = Shared.Config:FindFirstChild("GeodaMecas")
	local ok, def = pcall(function()
		return modulo and require(modulo).porId[id]
	end)
	return if ok then def else nil
end

------------------------------------------------------------------ TEXTOS
local function porcentaje(chance): string?
	return if type(chance) == "number" and chance > 0 then "Probabilidad: " .. Gacha.percent(chance) else nil
end

-- tipo: "robot", "meca", "mejora" o "guardado" (un premio que esta versión no conoce: ya está dado).
function GeodaCarta.datos(recibo)
	local r = recibo and recibo.results and recibo.results[1] or {}
	local d = { tipo = "guardado", nombre = "Tu premio está guardado", chapas = {}, lineas = {}, tinte = ORO, accion = nil, nota = porcentaje(r.chance) }
	local function linea(texto, color)
		table.insert(d.lineas, { texto = texto, color = color or WHITE })
	end
	if r.kind == "miner" and type(r.id) == "string" and Miners.byId[r.id] then
		local def = Miners.byId[r.id]
		local rareza = Miners.RARITY[def.rarity]
		local mutacion = def.mutation and Miners.MUTATIONS[def.mutation]
		d.tipo, d.nombre, d.tinte, d.orden, d.robot = "robot", def.name, if mutacion then mutacion.color else rareza.color, rareza.order, def.id
		table.insert(d.chapas, { UiKit.upper(rareza.name), rareza.color })
		if mutacion then
			table.insert(d.chapas, { UiKit.upper(mutacion.name), mutacion.color })
		end
		if r.new then
			table.insert(d.chapas, 1, { "¡NUEVO!", ORO })
		elseif type(r.cuantos) == "number" and r.cuantos > 1 then
			linea("Ya tienes " .. NumberFormat(r.cuantos), SUAVE)
		end
		if type(r.minuto) == "number" and r.minuto > 0 then
			linea("Gana " .. NumberFormat(r.minuto) .. " monedas por minuto", ORO)
		end
		linea(if r.where == "miners" then "Ya trabaja en tu mina" else "Te espera en el almacén")
		if r.swap ~= nil and r.where ~= "miners" then
			d.accion = "trabajar"
			local otro = type(r.swap) == "string" and Miners.byId[r.swap]
			if otro then
				d.relevo = "Si lo pones, descansa " .. otro.name
			end
		end
	elseif r.kind == "meca" then
		local def = mecaDe(r.id)
		if def then
			d.tipo, d.nombre, d.tinte, d.meca = "meca", def.nombre or def.name or "Meca de geoda", def.glow or ORO, r.id
			table.insert(d.chapas, { "MECA", UiKit.COLORS.purple })
			if r.new then
				table.insert(d.chapas, 1, { "¡NUEVO!", ORO })
			end
			linea("Te espera en el hangar")
			linea("Móntalo para picar: rinde como tu mejor meca", SUAVE)
			d.accion = "hangar"
		end
	elseif r.kind == "boost" and LuckyBlock.BOOSTS[r.id] then
		local boost = LuckyBlock.BOOSTS[r.id]
		d.tipo, d.mejora = "mejora", r
		if r.nuts then
			d.nombre = "+" .. NumberFormat(r.nuts) .. " tuercas"
			linea(boost.name .. " ya está al máximo", SUAVE)
		else
			d.nombre = boost.name
			linea((boost.short or boost.name) .. " · " .. (r.seconds or 60) .. " segundos")
		end
	elseif r.kind == "combat" and Brainbots.byId[r.id] then
		d.tipo, d.nombre, d.luchador = "luchador", Brainbots.byId[r.id].name, r.id
		table.insert(d.chapas, { "AYUDANTE ESPECIAL", UiKit.COLORS.purple })
		linea("Ya es tuyo")
	else
		linea("Lo tienes en tu colección")
	end
	if recibo and recibo.plaza then
		linea("+1 plaza de robot para siempre", VERDE)
	end
	if r.forced or r.seguro then
		d.nota = (if d.nota then d.nota .. " · " else "") .. "por garantía"
	end
	return d
end

------------------------------------------------------------------ SITIO
-- Tumbada, la tarjeta va a la derecha; de pie, abajo. Lo que queda libre es para el premio.
function GeodaCarta.sitio(ancho: number, alto: number, dos: boolean?)
	local escala = math.clamp(math.min(ancho / 1000, alto / 600), 1, 1.7)
	if ancho > alto * 1.15 then
		local h = math.min(alto - 16, (if dos then 330 else 276) * escala)
		local juntos = dos == true and h < 286
		local w = math.clamp(ancho * 0.36, if juntos then 270 else 244, 330 * escala)
		return { juntos = juntos, x = math.floor(ancho - w - math.max(10, ancho * 0.03)), y = math.floor((alto - h) / 2), w = math.floor(w), h = math.floor(h), lado = "derecha", escala = escala }
	end
	local w = math.min(ancho - 20, 420 * escala)
	local h = math.min(alto * 0.5, (if dos then 318 else 264) * escala)
	return { juntos = dos == true and h < 286, x = math.floor((ancho - w) / 2), y = math.floor(alto - h - 12), w = math.floor(w), h = math.floor(h), lado = "abajo", escala = escala }
end

------------------------------------------------------------------ DIBUJO
local function texto(padre, props, talla: number, fuente, color, borde: boolean?)
	local t = UiKit.new("TextLabel", {
		BackgroundTransparency = 1, Font = fuente, TextColor3 = color, TextScaled = true, TextWrapped = true, Text = "", ZIndex = 9,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	for k, v in props do
		t[k] = v
	end
	UiKit.new("UITextSizeConstraint", { MaxTextSize = math.floor(talla), MinTextSize = 12 }, t)
	if borde then
		UiKit.new("UIStroke", { Thickness = 2, Color = UiKit.COLORS.ink }, t)
	end
	t.Parent = padre
	return t
end
local function tope(etiqueta, talla: number)
	local t = etiqueta:FindFirstChildOfClass("UITextSizeConstraint")
	if t then
		t.MaxTextSize = math.floor(talla)
	end
end

function GeodaCarta.nueva(padre: GuiObject, d, alPulsar: (string) -> ())
	local listo, hecho = os.clock() + ESPERA, false
	local carta = {}
	function carta.pulsar(accion: string): boolean
		if hecho or os.clock() < listo then
			return false
		end
		hecho = true
		alPulsar(accion)
		return true
	end

	local marco = UiKit.box(nil, { Name = "GeodaCarta", ZIndex = 8, Active = true }, UiKit.COLORS.panel, 18)
	local borde = marco:FindFirstChildOfClass("UIStroke")
	if borde then
		borde.Color = d.tinte:Lerp(UiKit.COLORS.ink, 0.25)
	end
	local nombre = texto(marco, { Name = "Nombre", Text = d.nombre }, 30, FREDOKA, d.tinte:Lerp(WHITE, 0.45), true)
	local chapas = {}
	for i, c in d.chapas do
		chapas[i] = UiKit.tag(marco, { Name = "Chapa", ZIndex = 9, AutomaticSize = Enum.AutomaticSize.None, TextScaled = true }, c[1], c[2], c[2] == ORO)
		UiKit.new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 12 }, chapas[i])
	end
	local lineas = {}
	for i, l in d.lineas do
		lineas[i] = texto(marco, { Name = "Linea", Text = l.texto }, 17, GOTHAM, l.color)
	end
	local nota = d.nota and texto(marco, { Name = "Nota", Text = d.nota }, 13, FINA, SUAVE) or nil
	local botones = {}
	table.insert(botones, UiKit.button(marco, { Name = "Seguir", Size = UDim2.fromOffset(200, BOTON), ZIndex = 9, SelectionOrder = 1 }, "SEGUIR", UiKit.COLORS.green, nil, function()
		carta.pulsar("seguir")
	end))
	if d.accion then
		table.insert(botones, UiKit.button(marco, { Name = "Segundo", Size = UDim2.fromOffset(200, BOTON), ZIndex = 9, SelectionOrder = 2 }, if d.accion == "hangar" then "IR AL HANGAR" else "PONER A TRABAJAR", UiKit.COLORS.blue, nil, function()
			carta.pulsar(d.accion)
		end))
	end

	-- Todo en píxeles y de arriba abajo: el nombre, las chapas, lo que hay que saber y los botones, que no encogen.
	function carta.colocar(ancho: number, alto: number)
		local s = GeodaCarta.sitio(ancho, alto, d.accion ~= nil)
		marco.Position, marco.Size = UDim2.fromOffset(s.x, s.y), UDim2.fromOffset(s.w, s.h)
		local margen = math.floor(10 * s.escala)
		local dentro = s.w - margen * 2
		local boton = math.floor(math.clamp(BOTON * s.escala, 44, 66))
		local hueco = math.floor(6 * s.escala)
		local bajo = s.h - margen
		if s.juntos then
			bajo -= boton
			local cada = math.floor((dentro - hueco) / 2)
			for i, b in botones do
				b.frame.Position, b.frame.Size = UDim2.fromOffset(margen + (i - 1) * (cada + hueco), bajo), UDim2.fromOffset(cada, boton)
			end
			if d.accion == "trabajar" then
				botones[2].setText("A TRABAJAR") -- el largo no cabe con letra legible
			end
			bajo -= hueco
		else
			for i = #botones, 1, -1 do
				bajo -= boton
				botones[i].frame.Position, botones[i].frame.Size = UDim2.fromOffset(margen, bajo), UDim2.fromOffset(dentro, boton)
				bajo -= hueco
			end
		end
		if nota then
			-- En una tarjeta estrecha no cabe en una línea con letra legible: pasa a dos.
			local larga = (utf8.len(nota.Text) or #nota.Text) * 13 * 0.6 * s.escala > dentro
			local h = math.floor((if larga then 31 else 16) * s.escala)
			bajo -= h
			nota.Position, nota.Size = UDim2.fromOffset(margen, bajo), UDim2.fromOffset(dentro, h)
			tope(nota, 13 * s.escala)
		end
		local y = margen
		local h = math.floor(32 * s.escala)
		nombre.Position, nombre.Size = UDim2.fromOffset(margen, y), UDim2.fromOffset(dentro, h)
		tope(nombre, 28 * s.escala)
		y += h + hueco
		if #chapas > 0 then
			local alta, total = math.floor(22 * s.escala), 0
			local anchos = {}
			for i, c in chapas do
				anchos[i] = math.floor((utf8.len(c.Text) or #c.Text) * 9.5 * s.escala + 18)
				total += anchos[i] + (if i > 1 then hueco else 0)
			end
			local encoge = math.min(1, dentro / math.max(total, 1))
			local x = margen + (dentro - total * encoge) / 2
			for i, c in chapas do
				local w = math.floor(anchos[i] * encoge)
				c.Position, c.Size = UDim2.fromOffset(math.floor(x), y), UDim2.fromOffset(w, alta)
				tope(c, 15 * s.escala)
				x += w + hueco * encoge
			end
			y += alta + hueco
		end
		-- Las líneas se reparten lo que queda.
		local cada = math.min(math.floor((bajo - y) / math.max(#lineas, 1)), math.floor(34 * s.escala))
		local sobra = math.max(0, bajo - y - cada * #lineas)
		y += math.floor(sobra / 2)
		for _, l in lineas do
			l.Position, l.Size = UDim2.fromOffset(margen, y), UDim2.fromOffset(dentro, cada - 2)
			tope(l, 17 * s.escala)
			y += cada
		end
		return s
	end

	function carta.quitar()
		hecho = true
		local elegido = GuiService.SelectedObject
		if elegido and elegido:IsDescendantOf(marco) then
			GuiService.SelectedObject = nil
		end
		marco:Destroy()
	end

	carta.marco, carta.botones = marco, botones
	local talla = padre.AbsoluteSize
	carta.colocar(talla.X, talla.Y)
	marco.Parent = padre
	Motion.enter(marco)
	if Controles.pad() then
		GuiService.SelectedObject = botones[1].frame
	end
	return carta
end

return GeodaCarta
