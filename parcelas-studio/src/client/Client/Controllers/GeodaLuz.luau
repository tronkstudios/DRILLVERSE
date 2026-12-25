-- El aire de la sala donde se abre la geoda: fondo de noche, resplandor detrás de la roca, reflejo en el suelo,
-- fogonazo y onda. Todo son marcos de interfaz detrás (y uno delante) de la vista en 3D.
--   local luz = GeodaLuz.nueva(capa)
--   luz.colocar(tono, tono2, fuerza, noche)   cada fotograma; fuerza y noche van de 0 a 1
--   luz.centro(x, y, alto)                    en píxeles: dónde está la roca y cuánto mide
--   luz.destello()                            fogonazo blanco, como mucho 3 por segundo y nunca con destellos reducidos
--   luz.onda(color, tamaño, segundos)         un aro que se abre
--   luz.paso(dt)
-- No tiene bucle propio: lo mueve la escena. Se va con la capa.
local Ui = require(script.Parent.Ui)
local RockFeel = require(script.Parent.RockFeel)

local GeodaLuz = {}
local make = Ui.make
local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local MID = Vector2.new(0.5, 0.5)
local TAU = math.pi * 2
local NOCHE, CIELO, TARDE = RGB(5, 6, 18), RGB(13, 17, 48), RGB(46, 48, 118)
local HALOS, HACES, ASTROS = 5, 10, 22
local GRIS = 0.004 -- por debajo de esto no se repinta: en el móvil cada cambio cuesta

local BORDES = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.1), NumberSequenceKeypoint.new(1, 1) })

function GeodaLuz.nueva(capa: GuiObject)
	local function pieza(padre, nombre, z, props)
		local f = make("Frame", nil, { Name = nombre, AnchorPoint = MID, BorderSizePixel = 0, ZIndex = z, BackgroundColor3 = WHITE })
		for k, v in props do
			f[k] = v
		end
		f.Parent = padre
		return f
	end
	local fondo = pieza(capa, "Noche", 1, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 400, 1, 400), BackgroundColor3 = CIELO })
	make("UIGradient", fondo, { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(120, 124, 170)), ColorSequenceKeypoint.new(0.55, WHITE), ColorSequenceKeypoint.new(1, RGB(96, 96, 140)) }) })
	-- Estrellas del fondo, siempre en el mismo sitio.
	local astros = {}
	for i = 1, ASTROS do
		local w = 2 + i % 3
		local a = pieza(capa, "Astro", 1, { Position = UDim2.fromScale((i * 0.618) % 1, 0.04 + (i * 0.371) % 0.62), Size = UDim2.fromOffset(w, w), Rotation = 45, BackgroundTransparency = 0.45 + (i % 4) * 0.12, BackgroundColor3 = RGB(190, 206, 255) })
		astros[i] = { f = a, base = a.BackgroundTransparency }
	end
	local suelo = pieza(capa, "Suelo", 1, { Size = UDim2.fromOffset(100, 6), BackgroundTransparency = 0.5 })
	make("UIGradient", suelo, { Transparency = BORDES })
	local rueda = pieza(capa, "Rueda", 1, { Size = UDim2.fromOffset(100, 100), BackgroundTransparency = 1 })
	local haces, halos = {}, {}
	for i = 1, HACES do
		local a = i * TAU / HACES
		local h = pieza(rueda, "Haz", 1, { Position = UDim2.fromScale(0.5 + math.cos(a) * 0.52, 0.5 + math.sin(a) * 0.52), Size = UDim2.fromScale(1, 0.03 + (i % 3) * 0.02), Rotation = math.deg(a), BackgroundTransparency = 1 })
		make("UIGradient", h, { Transparency = BORDES })
		haces[i] = h
	end
	for i = 1, HALOS do
		local s = 1.75 - i * 0.24
		local h = pieza(rueda, "Halo", 1, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(s, s), BackgroundTransparency = 1 })
		make("UICorner", h, { CornerRadius = UDim.new(1, 0) })
		halos[i] = h
	end
	-- Delante de la roca. El fogonazo no pasa de medio blanco: ilumina, no ciega.
	local fogonazo = pieza(capa, "Fogonazo", 5, { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 400, 1, 400), BackgroundTransparency = 1, Visible = false })
	local aros = {}
	for i = 1, 2 do
		local aro = pieza(capa, "Onda", 4, { BackgroundTransparency = 1, Visible = false })
		make("UICorner", aro, { CornerRadius = UDim.new(1, 0) })
		aros[i] = { f = aro, borde = make("UIStroke", aro, { Thickness = 4, Color = WHITE }), t = 1, dura = 1, talla = 1 }
	end

	local luz = {}
	local cx, cy, alto = 0, 0, 100
	local blanco, reloj, turno = 0, 0, 0
	local puesto = { fuerza = -1, noche = -1 }

	function luz.centro(x: number, y: number, h: number)
		if math.abs(x - cx) + math.abs(y - cy) + math.abs(h - alto) < 0.5 then
			return
		end
		cx, cy, alto = x, y, h
		rueda.Position = UDim2.fromOffset(x, y)
		rueda.Size = UDim2.fromOffset(h, h)
		suelo.Position = UDim2.fromOffset(x, y + h * 0.5)
		suelo.Size = UDim2.fromOffset(h * 1.7, math.max(3, h * 0.014))
	end

	function luz.colocar(tono: Color3, tono2: Color3, fuerza: number, noche: number)
		if tono == puesto.tono and tono2 == puesto.tono2 and math.abs(fuerza - puesto.fuerza) < GRIS and math.abs(noche - puesto.noche) < GRIS then
			return
		end
		puesto.tono, puesto.tono2, puesto.fuerza, puesto.noche = tono, tono2, fuerza, noche
		fondo.BackgroundColor3 = CIELO:Lerp(TARDE:Lerp(tono, 0.25), fuerza * 0.55):Lerp(NOCHE, noche)
		for i, h in halos do
			h.BackgroundColor3 = tono:Lerp(tono2, (i - 1) / HALOS)
			h.BackgroundTransparency = 1 - (0.035 + 0.075 * fuerza) * (1 - noche * 0.9)
		end
		for i, h in haces do
			h.BackgroundColor3 = if i % 2 == 0 then tono2 else tono
			h.BackgroundTransparency = 1 - 0.3 * fuerza * fuerza * (1 - noche)
		end
		suelo.BackgroundColor3 = tono
		suelo.BackgroundTransparency = 1 - (0.25 + 0.4 * fuerza) * (1 - noche * 0.8)
	end

	function luz.destello(): boolean
		if not RockFeel.tryFlash() then
			return false
		end
		blanco = 0.55
		return true
	end

	function luz.onda(color: Color3, talla: number, dura: number)
		turno = turno % #aros + 1
		local aro = aros[turno]
		aro.t, aro.dura, aro.talla = 0, dura, talla
		aro.borde.Color = color
	end

	function luz.paso(dt: number, quieta: boolean?)
		reloj += dt
		if blanco > 0 or fogonazo.Visible then
			blanco = math.max(0, blanco - dt * 2.2)
			fogonazo.Visible = blanco > 0
			fogonazo.BackgroundTransparency = 1 - blanco
		end
		for _, aro in aros do
			if aro.t < aro.dura then
				aro.t += dt
				local u = math.min(aro.t / aro.dura, 1)
				local abre = 1 - (1 - u) ^ 2
				local d = alto * (0.2 + aro.talla * abre)
				aro.f.Position = UDim2.fromOffset(cx, cy)
				aro.f.Size = UDim2.fromOffset(d, d)
				aro.borde.Thickness = 2 + alto * 0.018 * (1 - u)
				aro.borde.Transparency = u
				aro.f.Visible = u < 1
			end
		end
		if quieta then
			return
		end
		rueda.Rotation = reloj * 5
		for i, a in astros do
			a.f.BackgroundTransparency = math.clamp(a.base + 0.2 * math.sin(reloj * (0.8 + i % 3 * 0.4) + i), 0.2, 1)
		end
	end
	return luz
end

return GeodaLuz
