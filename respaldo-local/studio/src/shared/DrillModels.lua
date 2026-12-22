-- Taladros de brazo: van acoplados al antebrazo como un guantelete, sin mango.
-- 31 diseños originales hechos con bloques (estilo vóxel). TODOS tienen la misma idea clara:
--   · un guantelete que envuelve la mano y el antebrazo
--   · UNA broca cónica en espiral que gira (articulación "Bit"), ancha en la base y en punta
--   · adornos propios pegados al guantelete (tubos, aletas, gemas, cuernos...)
-- Lo que cambia de uno a otro es el guantelete, el número de tramos, la proporción del cono,
-- los colores, las bandas de luz y el tamaño. Ninguna pieza va suelta: todo toca a otra pieza.
-- Espacio del Handle: la mano está en el origen, -Z es hacia delante (punta),
-- +Z hacia el codo y +Y hacia arriba.
local DrillModels = {}

local RAD = math.rad
local C = CFrame.new
local A = CFrame.Angles
local V = Vector3.new
local rgb = Color3.fromRGB

-- Ajustes de colocación sobre el brazo (por si el guantelete queda descentrado en tu avatar).
DrillModels.ARM_OFFSET = V(0, 0, 0) -- desplaza todo el taladro respecto a la mano
DrillModels.FRONT = -0.45 -- z donde acaba el guantelete y empieza el cono

local STEEL = rgb(190, 195, 210)
local STEEL_LIGHT = rgb(228, 231, 242)
local STEEL_DARK = rgb(110, 116, 140)
local DARK = rgb(45, 45, 58)
local WHITE = rgb(255, 255, 255)
local NEON = { Material = Enum.Material.Neon }

-- Las piezas se crean con las funciones de Models (box y group), que Models.drillTool pasa
-- en `api`: así la articulación "Bit" y el arreglo de caras (Settle) funcionan igual que en
-- el resto de modelos. Todo son bloques rectos: ni cilindros ni bolas.
local api: any = nil
local handlePart: BasePart? = nil

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3, extra: { [string]: any }?): Part
	return api.box(parent, size.X, size.Y, size.Z, cf, color, extra)
end

type Cone = {
	length: number,
	base: number, -- ancho en la base
	tip: number, -- ancho en la punta
	segments: number,
	shape: string?, -- "square" (por defecto) o "star" (dos cuadrados cruzados, más redondo)
	twist: number?, -- grados que gira cada tramo respecto al anterior: da la espiral
	curve: number?, -- 1 = cono recto, >1 = panzudo (bala), <1 = afilado (lanza)
	colors: { Color3 },
	glow: Color3?, -- bandas de luz entre tramos
	groove: Color3?, -- ranuras oscuras entre tramos
	ridge: Color3?, -- nervio en espiral sobre los tramos
	ridgeNeon: boolean?,
	ridges: number?, -- nervios en espiral (1 por defecto; 2 o 3 = hélice doble o triple)
	helix: number?, -- grados que avanza el nervio en cada tramo (50 por defecto)
	tipColor: Color3?,
	tipNeon: boolean?,
	collar: Color3?, -- aro en la base del cono
	teeth: Color3?, -- dientes de engranaje en el aro
	extra: { [string]: any }?,
	spin: number?,
}

-- Broca cónica en espiral. Todas sus piezas van dentro de la articulación "Bit", que el
-- cliente hace girar sobre el eje Z. Devuelve la z de la punta.
local function cone(tool: Instance, o: Cone): number
	local axis = DrillModels.ARM_OFFSET
	local z0 = DrillModels.FRONT
	local n = o.segments
	local seg = o.length / n
	local twist = o.twist or 0
	local gap = o.glow or o.groove
	local function width(i: number): number
		local t = (i - 1) / math.max(n - 1, 1)
		return o.base + (o.tip - o.base) * t ^ (1 / (o.curve or 1))
	end
	local tipZ = z0 - o.length
	local joint = api.group(tool, "Bit", C(axis.X, axis.Y, z0), function()
		if o.collar then
			local cw = o.base + 0.3
			block(tool, V(cw, cw, 0.3), C(axis.X, axis.Y, z0 - 0.15), o.collar)
			if o.teeth then
				for k = 0, 7 do
					block(tool, V(0.34, 0.34, 0.3), C(axis.X, axis.Y, z0 - 0.15) * A(0, 0, RAD(k * 45)) * C(cw / 2, 0, 0), o.teeth)
				end
			end
		end
		if gap then
			-- Cuello: une el guantelete con el primer tramo.
			block(tool, V(o.base * 0.86, o.base * 0.86, seg * 0.3), C(axis.X, axis.Y, z0 - seg * 0.1), gap, if o.glow then NEON else nil)
		end
		for i = 1, n do
			local d = width(i)
			local cf = C(axis.X, axis.Y, z0 - (i - 0.5) * seg) * A(0, 0, RAD(twist * (i - 1)))
			local color = o.colors[(i - 1) % #o.colors + 1]
			local len = if gap then seg * 0.78 else seg * 1.02
			block(tool, V(d, d, len), cf, color, o.extra)
			if o.shape == "star" then
				block(tool, V(d, d, len), cf * A(0, 0, RAD(45)), color, o.extra)
			end
			if gap and i < n then
				-- Banda entre este tramo y el siguiente (rellena el hueco, así nada queda suelto).
				local bd = width(i + 1) * 0.86
				block(tool, V(bd, bd, seg * 0.3), C(axis.X, axis.Y, z0 - i * seg) * A(0, 0, RAD(twist * (i - 0.5))), gap, if o.glow then NEON else nil)
			end
			if o.ridge then
				local r = d * 0.24
				local count = o.ridges or 1
				for k = 0, count - 1 do
					-- Ángulo respecto al tramo (que ya va girado por twist): así el nervio sigue una
					-- hélice continua, y se coloca justo en la superficie para que siempre se vea.
					local angle = i * (o.helix or 50) + k * 360 / count - twist * (i - 1)
					local period = if o.shape == "star" then 45 else 90
					local a = angle % period
					local reach = (d / 2) / math.cos(RAD(math.min(a, period - a)))
					block(tool, V(r, r, len * 1.04), cf * A(0, 0, RAD(angle)) * C(reach, 0, 0), o.ridge, if o.ridgeNeon then NEON else nil)
				end
			end
		end
		local t = math.max(o.tip * 0.72, 0.18)
		block(tool, V(t, t, t * 1.6), C(axis.X, axis.Y, tipZ - t * 0.45) * A(0, 0, RAD(45)), o.tipColor or o.glow or o.colors[1], if o.tipNeon or (o.glow and not o.tipColor) then NEON else nil)
	end)
	if o.spin and o.spin ~= 1 then
		joint:SetAttribute("SpinSpeed", o.spin)
	end
	return tipZ - math.max(o.tip * 0.72, 0.18) * 1.2
end

-- Guantelete. Guarda su centro y sus medidas para colocar los adornos pegados a él.
type Sleeve = { cf: CFrame, w: number, h: number, l: number }

local function sleeve(tool: Instance, o: { [string]: any }): Sleeve
	local w, h, l = o.width, o.height or o.width, o.length
	local cf = C(DrillModels.ARM_OFFSET) * C(0, 0, DrillModels.FRONT + l / 2)
	local style = o.style or "box"
	if style == "cage" then
		-- Jaula: núcleo con cuatro raíles en las esquinas y dos aros.
		block(tool, V(w * 0.8, h * 0.8, l), cf, o.color, o.extra)
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				block(tool, V(0.24, 0.24, l), cf * C(x * (w / 2 - 0.1), y * (h / 2 - 0.1), 0), o.trim, o.trimExtra)
			end
		end
		block(tool, V(w + 0.12, h + 0.12, 0.26), cf * C(0, 0, -l / 2 + 0.13), o.rim or o.color)
		block(tool, V(w + 0.12, h + 0.12, 0.26), cf * C(0, 0, l / 2 - 0.13), o.rim or o.color)
	elseif style == "armor" then
		-- Armadura: tres placas solapadas arriba y a los lados.
		block(tool, V(w, h, l), cf, o.color, o.extra)
		for i = 0, 2 do
			local z = l / 2 - (i + 0.5) * l / 3
			block(tool, V(w + 0.24 - i * 0.06, 0.24, l / 3 + 0.2), cf * C(0, h / 2, z) * A(RAD(8), 0, 0), o.trim, o.trimExtra)
			for _, x in { -1, 1 } do
				block(tool, V(0.24, h * 0.72, l / 3 + 0.16), cf * C(x * w / 2, 0, z) * A(0, RAD(x * 8), 0), o.trim, o.trimExtra)
			end
		end
	elseif style == "bands" then
		-- Brazalete: núcleo liso con tres aros.
		block(tool, V(w * 0.88, h * 0.88, l), cf, o.color, o.extra)
		for i = -1, 1 do
			block(tool, V(w + 0.08, h + 0.08, 0.3), cf * C(0, 0, i * (l / 2 - 0.15)), o.trim, o.trimExtra)
		end
	else
		block(tool, V(w, h, l), cf, o.color, o.extra)
		block(tool, V(w + 0.2, h + 0.2, 0.28), cf * C(0, 0, -l / 2 + 0.14), o.trim, o.trimExtra)
		block(tool, V(w + 0.2, h + 0.2, 0.22), cf * C(0, 0, l / 2 - 0.11), o.trim, o.trimExtra)
	end
	-- Los adornos se pegan al núcleo, que en la jaula y el brazalete es más estrecho que los aros.
	local core = if style == "cage" then 0.8 elseif style == "bands" then 0.88 else 1
	return { cf = cf, w = w * core, h = h * core, l = l }
end

------------------------------------------------------------------ ADORNOS
-- Todos se apoyan en las medidas del guantelete y se hunden un poco en él, así que
-- siempre quedan pegados aunque cambies el tamaño.

-- Tubos de escape verticales en la parte de atrás.
local function pipes(tool: Instance, s: Sleeve, count: number, height: number, color: Color3, cap: Color3, capExtra: { [string]: any }?)
	for i = 1, count do
		local x = if count == 1 then 0 else (i - (count + 1) / 2) * (s.w * 0.62 / (count - 1))
		block(tool, V(0.32, height, 0.32), s.cf * C(x, s.h / 2 + height / 2 - 0.1, s.l * 0.25), color)
		block(tool, V(0.44, 0.2, 0.44), s.cf * C(x, s.h / 2 + height - 0.1, s.l * 0.25), cap, capExtra)
	end
end

-- Aleta dorsal escalonada.
local function dorsal(tool: Instance, s: Sleeve, height: number, color: Color3, edge: Color3?, edgeExtra: { [string]: any }?)
	block(tool, V(0.26, height, s.l * 0.75), s.cf * C(0, s.h / 2 + height / 2 - 0.08, 0.05), color)
	block(tool, V(0.26, height * 0.7, s.l * 0.4), s.cf * C(0, s.h / 2 + height * 1.2 - 0.1, s.l * 0.2), color)
	if edge then
		block(tool, V(0.14, 0.16, s.l * 0.4), s.cf * C(0, s.h / 2 + height * 1.55 - 0.06, s.l * 0.2), edge, edgeExtra)
	end
end

-- Alas o aletas a los lados.
local function wings(tool: Instance, s: Sleeve, span: number, color: Color3, tipColor: Color3?, tipExtra: { [string]: any }?, y: number?)
	for _, x in { -1, 1 } do
		block(tool, V(span, 0.22, s.l * 0.6), s.cf * C(x * (s.w / 2 + span / 2 - 0.1), y or 0, s.l * 0.12), color)
		block(tool, V(span * 0.55, 0.22, s.l * 0.35), s.cf * C(x * (s.w / 2 + span * 1.2 - 0.15), y or 0, s.l * 0.26), color)
		if tipColor then
			block(tool, V(0.2, 0.3, s.l * 0.35), s.cf * C(x * (s.w / 2 + span * 1.47 - 0.1), y or 0, s.l * 0.26), tipColor, tipExtra)
		end
	end
end

-- Depósitos laterales (bombonas, tanques).
local function tanks(tool: Instance, s: Sleeve, size: number, color: Color3, cap: Color3, extra: { [string]: any }?)
	for _, x in { -1, 1 } do
		local at = s.cf * C(x * (s.w / 2 + size / 2 - 0.08), -s.h * 0.1, s.l * 0.05)
		block(tool, V(size, size, s.l * 0.72), at, color, extra)
		block(tool, V(size + 0.12, size + 0.12, 0.2), at * C(0, 0, -s.l * 0.3), cap)
		block(tool, V(size + 0.12, size + 0.12, 0.2), at * C(0, 0, s.l * 0.3), cap)
	end
end

-- Gemas medio hundidas arriba y a los lados.
local function gems(tool: Instance, s: Sleeve, size: number, color: Color3, extra: { [string]: any }?)
	block(tool, V(size, size, size), s.cf * C(0, s.h / 2, 0) * A(RAD(45), 0, 0), color, extra)
	for _, x in { -1, 1 } do
		block(tool, V(size * 0.8, size * 0.8, size * 0.8), s.cf * C(x * s.w / 2, 0, 0) * A(RAD(45), 0, 0), color, extra)
	end
end

-- Fila de pinchos o cristales en el lomo, de menor a mayor hacia el codo.
local function spikes(tool: Instance, s: Sleeve, count: number, size: number, color: Color3, extra: { [string]: any }?)
	for i = 1, count do
		local k = size * (0.6 + 0.4 * i / count)
		local z = -s.l / 2 + (i - 0.5) * s.l / count
		block(tool, V(k * 0.6, k * 1.5, k * 0.6), s.cf * C(0, s.h / 2 + k * 0.45, z) * A(RAD(18), 0, 0), color, extra)
	end
end

-- Dos cuernos inclinados hacia atrás.
local function horns(tool: Instance, s: Sleeve, length: number, color: Color3, tipColor: Color3?, extra: { [string]: any }?)
	for _, x in { -1, 1 } do
		local base = s.cf * C(x * s.w * 0.3, s.h / 2 - 0.05, -s.l * 0.15) * A(RAD(40), 0, RAD(-x * 14))
		block(tool, V(0.36, length, 0.36), base * C(0, length / 2, 0), color, extra)
		block(tool, V(0.24, length * 0.45, 0.24), base * C(0, length * 1.15, 0), tipColor or color, extra)
	end
end

-- Franjas que rodean el guantelete.
local function stripes(tool: Instance, s: Sleeve, count: number, color: Color3, extra: { [string]: any }?)
	for i = 1, count do
		local z = -s.l / 2 + i * s.l / (count + 1)
		block(tool, V(s.w + 0.06, s.h + 0.06, s.l / (count * 2 + 1)), s.cf * C(0, 0, z), color, extra)
	end
end

-- Caja encima (batería, mochila, motor) con lucecitas.
local function pack(tool: Instance, s: Sleeve, color: Color3, lights: { Color3 }?)
	local pw, pl = s.w * 0.6, s.l * 0.62
	block(tool, V(pw, 0.5, pl), s.cf * C(0, s.h / 2 + 0.2, s.l * 0.1), color)
	for i, lightColor in lights or {} do
		local z = s.l * 0.1 - pl / 2 + i * pl / (#(lights :: { Color3 }) + 1)
		block(tool, V(pw * 0.7, 0.12, pl / (#(lights :: { Color3 }) * 2 + 1)), s.cf * C(0, s.h / 2 + 0.46, z), lightColor, NEON)
	end
end

-- Paneles de luz a los lados.
local function sidePanels(tool: Instance, s: Sleeve, color: Color3, extra: { [string]: any }?)
	for _, x in { -1, 1 } do
		block(tool, V(0.14, s.h * 0.45, s.l * 0.6), s.cf * C(x * (s.w / 2 + 0.02), 0, 0), color, extra)
	end
end

-- Ojos (uno a cada lado), para los taladros con cara.
local function eyes(tool: Instance, s: Sleeve, white: Color3, pupil: Color3, extra: { [string]: any }?)
	for _, x in { -1, 1 } do
		block(tool, V(0.14, 0.42, 0.42), s.cf * C(x * (s.w / 2 + 0.02), s.h * 0.18, -s.l * 0.22), white, extra)
		block(tool, V(0.14, 0.22, 0.22), s.cf * C(x * (s.w / 2 + 0.07), s.h * 0.18, -s.l * 0.26), pupil)
	end
end

-- Antena con bolita.
local function antenna(tool: Instance, s: Sleeve, height: number, color: Color3, ballColor: Color3, x: number?)
	block(tool, V(0.14, height, 0.14), s.cf * C(x or 0, s.h / 2 + height / 2 - 0.08, s.l * 0.3), color)
	block(tool, V(0.3, 0.3, 0.3), s.cf * C(x or 0, s.h / 2 + height, s.l * 0.3), ballColor, NEON)
end

-- Foco delantero.
local function lamp(tool: Instance, s: Sleeve, color: Color3)
	block(tool, V(0.6, 0.4, 0.5), s.cf * C(0, s.h / 2 + 0.15, -s.l * 0.28), DARK)
	block(tool, V(0.44, 0.28, 0.12), s.cf * C(0, s.h / 2 + 0.17, -s.l * 0.28 - 0.26), color, NEON)
end

-- Remaches en los lados.
local function rivets(tool: Instance, s: Sleeve, color: Color3)
	for _, x in { -1, 1 } do
		for _, z in { -0.28, 0.28 } do
			block(tool, V(0.14, 0.3, 0.3), s.cf * C(x * s.w / 2, 0, z * s.l), color)
		end
	end
end

local function light(color: Color3, range: number)
	if handlePart then
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = range
		l.Brightness = 1.5
		l.Parent = handlePart
	end
end

------------------------------------------------------------------ DISEÑOS
-- Cada función construye el taladro y devuelve la z de la punta.
-- Para añadir uno: guantelete (sleeve) + adornos + cone, y añade su nombre a la lista del final.
local DESIGNS: { [string]: (tool: Instance) -> number } = {}

DESIGNS.zanahoria = function(tool)
	local orange, green = rgb(255, 140, 40), rgb(70, 190, 80)
	local s = sleeve(tool, { width = 1.5, length = 1.5, color = rgb(235, 115, 30), trim = green, style = "bands" })
	for i, tilt in { -22, 0, 22 } do -- hojas
		block(tool, V(0.3, 1.1 - math.abs(tilt) * 0.012, 0.3), s.cf * C((i - 2) * 0.32, s.h / 2 + 0.4, s.l * 0.3) * A(RAD(18), 0, RAD(-tilt)), if i == 2 then green else rgb(50, 160, 70))
	end
	return cone(tool, { length = 2.8, base = 1.6, tip = 0.3, segments = 6, twist = 12, curve = 0.85, colors = { orange, rgb(255, 160, 60) }, groove = rgb(210, 95, 20), tipColor = rgb(255, 190, 90) })
end

DESIGNS.lapiz = function(tool)
	local yellow = rgb(255, 210, 60)
	local s = sleeve(tool, { width = 1.45, length = 1.9, color = yellow, trim = rgb(120, 190, 120) })
	block(tool, V(1.5, 1.5, 0.5), s.cf * C(0, 0, s.l / 2 + 0.2), rgb(255, 150, 170)) -- goma
	stripes(tool, s, 1, rgb(235, 180, 40))
	return cone(tool, { length = 2.6, base = 1.6, tip = 0.3, segments = 5, shape = "star", colors = { rgb(240, 205, 160), rgb(228, 190, 142) }, tipColor = rgb(50, 50, 60), curve = 1 })
end

DESIGNS.coral = function(tool)
	local pink, sand = rgb(255, 120, 150), rgb(245, 225, 180)
	local s = sleeve(tool, { width = 1.5, length = 1.6, color = sand, trim = rgb(90, 200, 210), style = "bands" })
	spikes(tool, s, 3, 0.55, pink)
	gems(tool, s, 0.5, rgb(250, 250, 255))
	return cone(tool, { length = 2.6, base = 1.75, tip = 0.35, segments = 5, twist = 22, colors = { pink, rgb(255, 160, 175) }, ridge = rgb(255, 235, 240), tipColor = rgb(250, 250, 255) })
end

DESIGNS.cactus = function(tool)
	local green, deep = rgb(80, 185, 90), rgb(50, 140, 70)
	local s = sleeve(tool, { width = 1.55, length = 1.7, color = rgb(190, 110, 70), trim = rgb(150, 80, 50) }) -- maceta
	block(tool, V(0.5, 0.9, 0.5), s.cf * C(-0.3, s.h / 2 + 0.35, 0.3), green) -- brazo del cactus
	block(tool, V(0.4, 0.4, 0.4), s.cf * C(-0.3, s.h / 2 + 0.9, 0.3), rgb(255, 130, 180)) -- flor
	return cone(tool, { length = 2.8, base = 1.8, tip = 0.4, segments = 5, shape = "star", twist = 10, colors = { green, deep }, ridge = rgb(245, 245, 220), tipColor = rgb(255, 130, 180) })
end

DESIGNS.ninja = function(tool)
	local black, red = rgb(38, 38, 48), rgb(230, 50, 60)
	local s = sleeve(tool, { width = 1.5, length = 1.8, color = black, trim = red, style = "bands" })
	wings(tool, s, 0.5, rgb(70, 72, 88), red, nil, 0)
	block(tool, V(0.9, 0.16, 0.9), s.cf * C(0, s.h / 2, 0) * A(0, RAD(45), 0), STEEL) -- estrella
	return cone(tool, { length = 3.1, base = 1.6, tip = 0.25, segments = 7, twist = 14, curve = 0.8, colors = { rgb(70, 72, 88), black }, groove = red, tipColor = STEEL_LIGHT })
end

DESIGNS.helado = function(tool)
	local wafer = rgb(225, 170, 100)
	local s = sleeve(tool, { width = 1.6, length = 1.4, color = rgb(255, 170, 200), trim = rgb(250, 240, 220) })
	block(tool, V(1.2, 0.6, 1), s.cf * C(0, s.h / 2 + 0.2, 0.05), rgb(250, 240, 220)) -- bola de nata
	block(tool, V(0.4, 0.4, 0.4), s.cf * C(0, s.h / 2 + 0.6, 0.05), rgb(225, 40, 60)) -- guinda
	return cone(tool, { length = 2.9, base = 1.85, tip = 0.3, segments = 6, twist = 45, colors = { wafer, rgb(205, 148, 80) }, tipColor = rgb(150, 100, 50) })
end

DESIGNS.abeja = function(tool)
	local yellow, black = rgb(255, 205, 40), rgb(35, 32, 30)
	local s = sleeve(tool, { width = 1.6, length = 1.8, color = yellow, trim = black })
	stripes(tool, s, 2, black)
	wings(tool, s, 0.6, rgb(215, 235, 255), nil, nil, s.h / 2 - 0.1)
	antenna(tool, s, 0.6, black, yellow, -0.35)
	antenna(tool, s, 0.6, black, yellow, 0.35)
	return cone(tool, { length = 2.6, base = 1.8, tip = 0.3, segments = 6, twist = 15, curve = 1.2, colors = { black, yellow }, tipColor = STEEL_LIGHT })
end

DESIGNS.caramelo = function(tool)
	local red, white = rgb(235, 50, 70), rgb(255, 250, 250)
	local s = sleeve(tool, { width = 1.55, length = 1.6, color = white, trim = red, style = "bands" })
	block(tool, V(0.5, 0.5, 0.9), s.cf * C(0, s.h / 2 + 0.15, 0), rgb(90, 220, 120)) -- lazo
	for _, x in { -1, 1 } do
		block(tool, V(0.6, 0.7, 0.5), s.cf * C(x * 0.5, s.h / 2 + 0.25, 0) * A(0, 0, RAD(x * 20)), rgb(60, 190, 100))
	end
	return cone(tool, { length = 3, base = 1.9, tip = 0.35, segments = 8, twist = 22, colors = { red, white }, tipColor = red })
end

DESIGNS.minero = function(tool)
	local orange, hazard = rgb(245, 140, 40), rgb(255, 220, 60)
	local s = sleeve(tool, { width = 1.75, length = 2, color = rgb(72, 76, 96), trim = hazard, style = "armor" })
	lamp(tool, s, rgb(255, 245, 190))
	tanks(tool, s, 0.5, orange, DARK)
	light(rgb(255, 240, 180), 12)
	return cone(tool, { length = 3.1, base = 2.3, tip = 0.5, segments = 5, twist = 20, curve = 1.3, colors = { STEEL_DARK, rgb(140, 146, 168) }, ridge = orange, tipColor = hazard, collar = DARK, teeth = hazard })
end

DESIGNS.fosil = function(tool)
	local bone, old = rgb(232, 224, 196), rgb(190, 180, 150)
	local s = sleeve(tool, { width = 1.6, length = 1.9, color = old, trim = bone, style = "cage", rim = bone })
	spikes(tool, s, 4, 0.5, bone) -- vértebras
	horns(tool, s, 0.7, bone)
	return cone(tool, { length = 3.2, base = 2, tip = 0.3, segments = 7, twist = 12, colors = { bone, rgb(214, 204, 172) }, groove = rgb(130, 118, 92), tipColor = rgb(255, 250, 235) })
end

DESIGNS.cohete = function(tool)
	local red, white = rgb(225, 50, 55), rgb(245, 245, 250)
	local s = sleeve(tool, { width = 1.6, length = 2.1, color = white, trim = red })
	wings(tool, s, 0.6, red, nil, nil, 0)
	dorsal(tool, s, 0.5, red)
	block(tool, V(1, 1, 0.4), s.cf * C(0, 0, s.l / 2 + 0.15), DARK) -- tobera
	block(tool, V(0.7, 0.7, 0.3), s.cf * C(0, 0, s.l / 2 + 0.45), rgb(255, 170, 40), NEON) -- llama
	block(tool, V(0.14, 0.5, 0.5), s.cf * C(s.w / 2 + 0.02, 0.1, -0.3), rgb(90, 200, 255), NEON) -- ventanilla
	block(tool, V(0.14, 0.5, 0.5), s.cf * C(-s.w / 2 - 0.02, 0.1, -0.3), rgb(90, 200, 255), NEON)
	return cone(tool, { length = 3.2, base = 1.8, tip = 0.3, segments = 6, twist = 15, curve = 1.35, colors = { red, rgb(200, 40, 48), white }, tipColor = STEEL_LIGHT })
end

DESIGNS.dragon = function(tool)
	local red, gold = rgb(190, 30, 40), rgb(255, 190, 50)
	local s = sleeve(tool, { width = 1.85, length = 2.1, color = red, trim = rgb(130, 20, 30), style = "armor" })
	horns(tool, s, 0.9, rgb(240, 228, 200))
	eyes(tool, s, gold, DARK, NEON)
	wings(tool, s, 0.55, rgb(130, 20, 30), gold, nil, 0.2)
	return cone(tool, { length = 3.8, base = 2.4, tip = 0.35, segments = 7, twist = 16, colors = { red, rgb(150, 24, 34) }, ridge = gold, tipColor = rgb(240, 228, 200), collar = gold, teeth = rgb(240, 228, 200) })
end

DESIGNS.dorado = function(tool)
	local gold, pale = rgb(255, 200, 50), rgb(255, 240, 170)
	local s = sleeve(tool, { width = 1.75, length = 2, color = pale, trim = gold })
	for i = -1, 1 do -- corona
		block(tool, V(0.34, 0.7 - math.abs(i) * 0.2, 0.34), s.cf * C(i * 0.5, s.h / 2 + 0.25 - math.abs(i) * 0.1, 0.2), gold)
	end
	block(tool, V(1.4, 0.24, 0.4), s.cf * C(0, s.h / 2 + 0.05, 0.2), gold)
	gems(tool, s, 0.5, rgb(230, 50, 70), NEON)
	return cone(tool, { length = 3.6, base = 2.2, tip = 0.35, segments = 6, shape = "star", twist = 15, colors = { gold, pale }, groove = rgb(200, 140, 20), tipColor = rgb(230, 50, 70), tipNeon = true, collar = gold, teeth = pale })
end

DESIGNS.toxico = function(tool)
	local green, black = rgb(140, 255, 60), rgb(34, 40, 36)
	local s = sleeve(tool, { width = 1.75, length = 2, color = black, trim = rgb(30, 90, 50), style = "cage", rim = rgb(30, 90, 50) })
	tanks(tool, s, 0.55, green, DARK, { Material = Enum.Material.Neon, Transparency = 0.15 })
	pipes(tool, s, 2, 0.6, rgb(30, 90, 50), green, NEON)
	light(green, 12)
	return cone(tool, { length = 3.4, base = 2.3, tip = 0.4, segments = 5, twist = 26, curve = 1.2, colors = { rgb(30, 90, 50), black }, glow = green })
end

DESIGNS.unicornio = function(tool)
	local rainbow = { rgb(255, 110, 130), rgb(255, 170, 90), rgb(255, 230, 110), rgb(130, 225, 140), rgb(110, 190, 255), rgb(170, 140, 255), rgb(240, 150, 240), rgb(255, 200, 230) }
	local s = sleeve(tool, { width = 1.6, length = 1.8, color = rgb(255, 240, 248), trim = rgb(255, 170, 215), style = "bands" })
	for i = 1, 4 do -- crin
		block(tool, V(0.4, 0.55, 0.42), s.cf * C(0, s.h / 2 + 0.15, -s.l / 2 + (i - 0.5) * s.l / 4) * A(RAD(15), 0, 0), rainbow[i * 2 - 1])
	end
	eyes(tool, s, rgb(70, 50, 90), WHITE)
	return cone(tool, { length = 4.2, base = 1.7, tip = 0.2, segments = 8, twist = 25, curve = 0.9, colors = rainbow, tipColor = rgb(255, 250, 200), tipNeon = true })
end

DESIGNS.neon = function(tool)
	local cyan, pink = rgb(60, 230, 255), rgb(255, 80, 200)
	local s = sleeve(tool, { width = 1.7, length = 2, color = rgb(30, 34, 52), trim = cyan, style = "cage", rim = rgb(70, 76, 105), trimExtra = NEON })
	antenna(tool, s, 0.8, rgb(70, 76, 105), pink)
	sidePanels(tool, s, pink, NEON)
	light(cyan, 12)
	return cone(tool, { length = 3.9, base = 2.2, tip = 0.3, segments = 7, twist = 20, colors = { rgb(30, 34, 52), rgb(52, 58, 86) }, glow = cyan, ridge = pink, ridgeNeon = true, tipColor = pink, tipNeon = true })
end

DESIGNS.militar = function(tool)
	local olive, camo = rgb(96, 118, 70), rgb(62, 82, 52)
	local s = sleeve(tool, { width = 1.85, length = 2.1, color = olive, trim = camo, style = "armor" })
	pack(tool, s, rgb(50, 56, 48), { rgb(120, 255, 90) })
	tanks(tool, s, 0.45, rgb(50, 56, 48), STEEL_DARK)
	antenna(tool, s, 0.9, DARK, rgb(255, 80, 80), 0.55)
	return cone(tool, { length = 3.8, base = 2.5, tip = 0.45, segments = 6, shape = "star", twist = 14, curve = 1.25, colors = { rgb(70, 76, 95), STEEL_DARK }, groove = DARK, tipColor = STEEL_LIGHT, collar = camo, teeth = rgb(50, 56, 48) })
end

------------------------------------------------------------------ PIEZAS DE MÁQUINA
-- Los 14 taladros de la tienda comparten la misma anatomía, para que se lean como una
-- familia que mejora: guantelete + motor encima (con rejillas y escape) + asa delantera
-- para la otra mano + portabrocas + broca en espiral. Lo que sube con el nivel es el
-- material: madera y hierro → acero → oro → cristal → energía.

local WOOD = { Material = Enum.Material.Wood }
local METAL = { Material = Enum.Material.Metal }
local PLATE = { Material = Enum.Material.DiamondPlate }
local RUBBER = { Material = Enum.Material.Fabric }
local function glass(transparency: number?): { [string]: any }
	return { Material = Enum.Material.Glass, Transparency = transparency or 0.15 }
end

type Motor = {
	color: Color3,
	extra: { [string]: any }?,
	trim: Color3,
	trimExtra: { [string]: any }?,
	vent: Color3, -- rejillas de los lados
	ventExtra: { [string]: any }?,
	height: number?,
	exhaust: number?, -- tubos de escape encima (0 = ninguno)
	exhaustColor: Color3?,
	capColor: Color3?,
	capExtra: { [string]: any }?,
	lights: { Color3 }?, -- pilotos en la tapa
}

-- Motor: caja encima del guantelete, en la mitad de atrás, con rejillas a los lados,
-- tapa con pilotos o escapes. Devuelve su centro y medidas.
local function motor(tool: Instance, s: Sleeve, o: Motor): (CFrame, number, number, number)
	local mw, mh, ml = s.w * 0.72, o.height or 0.55, s.l * 0.46
	local cf = s.cf * C(0, s.h / 2 + mh / 2 - 0.06, s.l * 0.24)
	block(tool, V(mw, mh, ml), cf, o.color, o.extra)
	-- Faja inferior y tapa: dos franjas más anchas que la caja.
	block(tool, V(mw + 0.12, 0.14, ml + 0.12), cf * C(0, -mh / 2 + 0.13, 0), o.trim, o.trimExtra)
	block(tool, V(mw * 0.84, 0.12, ml * 0.84), cf * C(0, mh / 2 + 0.04, 0), o.trim, o.trimExtra)
	-- Rejillas: tres lamas en cada costado.
	for _, x in { -1, 1 } do
		for k = -1, 1 do
			block(tool, V(0.08, mh * 0.42, ml * 0.13), cf * C(x * (mw / 2 + 0.02), 0.04, k * ml * 0.26), o.vent, o.ventExtra)
		end
	end
	for i, lightColor in o.lights or {} do
		local x = (i - (#(o.lights :: { Color3 }) + 1) / 2) * 0.26
		block(tool, V(0.18, 0.1, 0.18), cf * C(x, mh / 2 + 0.12, -ml * 0.2), lightColor, NEON)
	end
	for i = 1, o.exhaust or 0 do
		local count = o.exhaust :: number
		local x = if count == 1 then mw * 0.22 else (i - (count + 1) / 2) * (mw * 0.5 / (count - 1))
		local tall = 0.5 + 0.08 * (count - math.abs(i - (count + 1) / 2))
		block(tool, V(0.24, tall, 0.24), cf * C(x, mh / 2 + tall / 2 - 0.02, ml * 0.25), o.exhaustColor or o.trim, METAL)
		block(tool, V(0.34, 0.14, 0.34), cf * C(x, mh / 2 + tall, ml * 0.25), o.capColor or DARK, o.capExtra)
	end
	return cf, mw, mh, ml
end

-- Asa delantera: dos patas y una barra con funda, donde apoya la otra mano al taladrar.
local function grip(tool: Instance, s: Sleeve, color: Color3, wrap: Color3, extra: { [string]: any }?)
	local top = s.h / 2
	for _, z in { -s.l * 0.42, -s.l * 0.06 } do
		block(tool, V(0.2, 0.5, 0.2), s.cf * C(0, top + 0.2, z), color, extra or METAL)
	end
	block(tool, V(0.26, 0.22, s.l * 0.44), s.cf * C(0, top + 0.5, -s.l * 0.24), color, extra or METAL)
	block(tool, V(0.32, 0.28, s.l * 0.26), s.cf * C(0, top + 0.5, -s.l * 0.24), wrap, RUBBER)
end

-- Manivela a un lado (solo el taladro de madera, que va a mano).
local function crank(tool: Instance, s: Sleeve, color: Color3, knob: Color3)
	local x = s.w / 2
	block(tool, V(0.42, 0.24, 0.24), s.cf * C(x + 0.14, 0, s.l * 0.1), color, METAL)
	block(tool, V(0.18, 0.8, 0.24), s.cf * C(x + 0.39, -0.3, s.l * 0.1), color, METAL)
	block(tool, V(0.32, 0.24, 0.24), s.cf * C(x + 0.58, -0.6, s.l * 0.1), knob, WOOD)
end

-- Manómetro: esfera redonda (en bloques) en el costado del motor.
local function gauge(tool: Instance, at: CFrame, face: Color3, rim: Color3)
	block(tool, V(0.1, 0.36, 0.36), at, rim, METAL)
	block(tool, V(0.1, 0.36, 0.36), at * A(RAD(45), 0, 0), rim, METAL)
	block(tool, V(0.12, 0.26, 0.26), at * C(0.02, 0, 0), face)
	block(tool, V(0.14, 0.16, 0.04), at * C(0.04, 0.04, 0) * A(RAD(30), 0, 0), DARK)
end

------------------------------------------------------------------ LOS 14 DE LA TIENDA
-- De más humilde a más espectacular. Cada uno tiene su silueta además de su color.

-- 1 · Taladrito: madera y hierro, a manivela.
DESIGNS.madera = function(tool)
	local wood, iron = rgb(168, 116, 70), rgb(96, 98, 108)
	local s = sleeve(tool, { width = 1.4, length = 1.5, color = wood, extra = WOOD, trim = iron, trimExtra = METAL })
	grip(tool, s, iron, rgb(120, 80, 48))
	crank(tool, s, iron, rgb(200, 150, 90))
	return cone(tool, { length = 1.8, base = 1.45, tip = 0.4, segments = 3, twist = 20, colors = { rgb(140, 142, 150), rgb(112, 114, 124) }, extra = METAL, ridge = rgb(72, 74, 84), helix = 70, tipColor = rgb(90, 92, 102), collar = iron })
end

-- 2 · Taladro de mano: el primer motor, de taller.
DESIGNS.taller = function(tool)
	local yellow = rgb(255, 200, 55)
	local s = sleeve(tool, { width = 1.45, length = 1.7, color = yellow, trim = DARK })
	motor(tool, s, { color = yellow, trim = DARK, vent = DARK, height = 0.45, lights = { rgb(120, 255, 120) } })
	grip(tool, s, STEEL_DARK, DARK)
	rivets(tool, s, STEEL_DARK)
	return cone(tool, { length = 2.2, base = 1.6, tip = 0.38, segments = 4, twist = 18, colors = { STEEL, STEEL_DARK }, extra = METAL, ridge = DARK, helix = 60, tipColor = STEEL_DARK, collar = DARK })
end

-- 3 · Taladro eléctrico: batería con pilotos y luz cian entre tramos.
DESIGNS.bateria = function(tool)
	local orange, cyan = rgb(255, 125, 35), rgb(90, 235, 255)
	local s = sleeve(tool, { width = 1.5, length = 1.8, color = orange, trim = DARK })
	motor(tool, s, { color = DARK, trim = orange, vent = cyan, ventExtra = NEON, height = 0.55, lights = { rgb(90, 255, 120), rgb(90, 255, 120), rgb(255, 80, 80) } })
	grip(tool, s, STEEL_DARK, DARK)
	sidePanels(tool, s, cyan, NEON)
	light(cyan, 8)
	return cone(tool, { length = 2.7, base = 1.75, tip = 0.35, segments = 5, twist = 15, colors = { STEEL, STEEL_LIGHT }, extra = METAL, glow = cyan, ridge = STEEL_DARK, ridges = 2, helix = 45, collar = DARK })
end

-- 4 · Taladro marino: casco de submarino con aletas y ojo de buey.
DESIGNS.tiburon = function(tool)
	local blue, belly, navy = rgb(80, 125, 180), rgb(235, 240, 248), rgb(50, 80, 125)
	local s = sleeve(tool, { width = 1.6, length = 2, color = blue, extra = METAL, trim = navy, trimExtra = METAL })
	block(tool, V(s.w + 0.04, 0.5, s.l * 0.62), s.cf * C(0, -s.h / 2 + 0.2, 0), belly) -- barriga, entre los aros
	local cf, _, _, ml = motor(tool, s, { color = navy, extra = METAL, trim = belly, vent = rgb(120, 200, 255), height = 0.55 })
	block(tool, V(0.36, 0.36, 0.12), cf * C(0, 0.02, -ml / 2 - 0.04), rgb(120, 200, 255), glass(0.2)) -- ojo de buey
	wings(tool, s, 0.45, navy, nil, nil, -0.2)
	grip(tool, s, STEEL_DARK, navy)
	return cone(tool, { length = 2.9, base = 1.9, tip = 0.35, segments = 5, twist = 16, curve = 1.25, colors = { belly, rgb(205, 214, 230) }, ridge = navy, ridges = 2, helix = 45, collar = rgb(205, 60, 70), teeth = WHITE, tipColor = STEEL })
end

-- 5 · Perforadora: maquinaria de obra, chapa estriada, franjas de peligro y escapes.
DESIGNS.obra = function(tool)
	local red, hazard = rgb(220, 45, 50), rgb(255, 210, 50)
	local s = sleeve(tool, { width = 1.7, length = 2, color = red, extra = PLATE, trim = hazard })
	stripes(tool, s, 2, DARK)
	motor(tool, s, { color = rgb(70, 72, 84), extra = PLATE, trim = hazard, vent = DARK, height = 0.6, exhaust = 2, exhaustColor = STEEL_DARK })
	grip(tool, s, STEEL_DARK, DARK)
	tanks(tool, s, 0.45, hazard, DARK)
	return cone(tool, { length = 3.1, base = 2.1, tip = 0.45, segments = 6, twist = 18, colors = { STEEL_DARK, STEEL }, extra = METAL, ridge = hazard, ridges = 2, helix = 45, tipColor = hazard, collar = hazard, teeth = DARK })
end

-- 6 · Taladro de cuarzo: la broca ya es de cristal.
DESIGNS.amatista = function(tool)
	local purple, lilac = rgb(160, 90, 235), rgb(226, 200, 255)
	local s = sleeve(tool, { width = 1.65, length = 1.9, color = rgb(232, 226, 245), extra = METAL, trim = purple })
	motor(tool, s, { color = rgb(232, 226, 245), extra = METAL, trim = purple, vent = rgb(255, 170, 250), ventExtra = NEON, height = 0.55 })
	grip(tool, s, purple, rgb(90, 60, 130))
	gems(tool, s, 0.55, rgb(255, 170, 250), NEON)
	light(rgb(255, 170, 250), 8)
	return cone(tool, { length = 3.3, base = 2.1, tip = 0.35, segments = 5, twist = 30, colors = { purple, lilac }, extra = glass(), ridge = WHITE, ridges = 2, helix = 40, tipColor = rgb(255, 170, 250), tipNeon = true, collar = purple })
end

-- 7 · Taladro de vapor: caldera de cobre con chimeneas, manómetro y bombonas.
DESIGNS.vapor = function(tool)
	local copper, brass, brown = rgb(200, 120, 70), rgb(215, 170, 70), rgb(110, 80, 55)
	local s = sleeve(tool, { width = 1.7, length = 2, color = copper, extra = METAL, trim = brass, trimExtra = METAL })
	local cf, mw = motor(tool, s, { color = copper, extra = METAL, trim = brass, trimExtra = METAL, vent = brown, height = 0.65, exhaust = 2, exhaustColor = brown, capColor = brass })
	gauge(tool, cf * C(mw / 2 + 0.085, 0.1, -0.05), rgb(250, 245, 225), brass)
	tanks(tool, s, 0.45, brass, brown, METAL)
	grip(tool, s, brass, brown)
	return cone(tool, { length = 3, base = 2.2, tip = 0.5, segments = 5, shape = "star", twist = 12, curve = 1.2, colors = { brass, copper }, extra = METAL, groove = brown, ridge = brown, ridges = 2, helix = 40, tipColor = STEEL, collar = brown, teeth = brass })
end

-- 8 · Rompehielos: hielo macizo, aletas de escarcha y triple hélice.
DESIGNS.glaciar = function(tool)
	local ice, deep = rgb(170, 225, 255), rgb(60, 130, 210)
	local s = sleeve(tool, { width = 1.7, length = 2, color = rgb(235, 245, 255), extra = METAL, trim = deep, style = "bands" })
	motor(tool, s, { color = deep, extra = METAL, trim = rgb(235, 245, 255), vent = ice, ventExtra = NEON, height = 0.55, lights = { ice, WHITE, ice } })
	wings(tool, s, 0.4, ice, WHITE, NEON, 0)
	grip(tool, s, deep, rgb(40, 70, 120))
	light(ice, 8)
	return cone(tool, { length = 3.9, base = 2.1, tip = 0.25, segments = 7, twist = 12, curve = 0.8, colors = { ice, rgb(225, 240, 255) }, extra = glass(0.1), groove = deep, ridge = WHITE, ridges = 3, helix = 35, tipColor = WHITE, tipNeon = true, collar = deep })
end

-- 9 · Taladro de magma: roca negra con lava por dentro.
DESIGNS.magma = function(tool)
	local rock, lava = rgb(52, 34, 38), rgb(255, 120, 20)
	local s = sleeve(tool, { width = 1.8, length = 2, color = rock, extra = { Material = Enum.Material.Basalt }, trim = rgb(90, 50, 44), style = "armor" })
	motor(tool, s, { color = rock, extra = { Material = Enum.Material.Basalt }, trim = rgb(90, 50, 44), vent = lava, ventExtra = NEON, height = 0.6, exhaust = 3, exhaustColor = rgb(90, 50, 44), capColor = lava, capExtra = NEON })
	grip(tool, s, rgb(90, 50, 44), DARK)
	light(lava, 10)
	return cone(tool, { length = 3.5, base = 2.4, tip = 0.4, segments = 6, twist = 24, colors = { rock, rgb(84, 46, 42) }, glow = lava, ridge = lava, ridgeNeon = true, ridges = 2, helix = 45, tipColor = rgb(255, 220, 90), tipNeon = true, collar = rgb(90, 50, 44), teeth = lava })
end

-- 10 · Barrena del faraón: el primer taladro de oro, con lapislázuli y gema.
DESIGNS.piramide = function(tool)
	local gold, sand, lapis = rgb(255, 200, 55), rgb(225, 190, 120), rgb(50, 90, 200)
	local goldExtra = { Material = Enum.Material.Foil }
	local s = sleeve(tool, { width = 1.75, length = 2, color = sand, extra = { Material = Enum.Material.Sandstone }, trim = gold, trimExtra = goldExtra })
	stripes(tool, s, 2, lapis)
	local cf, mw = motor(tool, s, { color = gold, extra = goldExtra, trim = lapis, vent = lapis, height = 0.6 })
	block(tool, V(0.4, 0.4, 0.4), cf * C(0, 0.38, -0.05) * A(RAD(45), 0, RAD(45)), rgb(60, 220, 230), NEON) -- gema
	grip(tool, s, gold, lapis, goldExtra)
	gems(tool, s, 0.5, rgb(60, 220, 230), NEON)
	light(rgb(255, 210, 120), 9)
	return cone(tool, { length = 3.3, base = 2.3, tip = 0.45, segments = 6, colors = { gold, rgb(235, 175, 40) }, extra = goldExtra, groove = lapis, ridge = lapis, ridges = 3, helix = 40, tipColor = rgb(60, 220, 230), tipNeon = true, collar = gold, teeth = lapis })
end

-- 11 · Taladro láser: energía. Carcasa blanca y núcleo cian que se ve por las rejillas.
DESIGNS.laser = function(tool)
	local white, cyan = rgb(245, 246, 255), rgb(0, 230, 255)
	local s = sleeve(tool, { width = 1.55, length = 2, color = white, trim = cyan, trimExtra = NEON })
	local cf, mw, mh = motor(tool, s, { color = white, trim = rgb(205, 210, 230), vent = cyan, ventExtra = NEON, height = 0.55, lights = { cyan, cyan } })
	block(tool, V(mw * 0.5, 0.1, 0.5), cf * C(0, mh / 2 + 0.12, 0.2), cyan, NEON) -- núcleo
	sidePanels(tool, s, cyan, NEON)
	grip(tool, s, rgb(205, 210, 230), rgb(60, 64, 84))
	light(cyan, 12)
	return cone(tool, { length = 3.8, base = 1.6, tip = 0.2, segments = 8, twist = 10, curve = 0.75, colors = { white, rgb(215, 222, 240) }, glow = cyan, ridge = cyan, ridgeNeon = true, ridges = 2, helix = 40, collar = rgb(205, 210, 230) })
end

-- 12 · Barrena Titán: armadura de mecha, enorme, con tres escapes de energía.
DESIGNS.mecha = function(tool)
	local magenta, gun, gold = rgb(255, 60, 200), rgb(70, 74, 98), rgb(255, 200, 60)
	local s = sleeve(tool, { width = 1.9, length = 2.2, color = gun, extra = METAL, trim = gold, style = "armor" })
	motor(tool, s, { color = gun, extra = PLATE, trim = gold, vent = magenta, ventExtra = NEON, height = 0.7, exhaust = 3, exhaustColor = rgb(110, 116, 140), capColor = magenta, capExtra = NEON })
	sidePanels(tool, s, magenta, NEON)
	grip(tool, s, rgb(110, 116, 140), DARK)
	light(magenta, 12)
	return cone(tool, { length = 4.2, base = 2.7, tip = 0.4, segments = 7, twist = 20, curve = 0.9, colors = { rgb(92, 98, 125), rgb(120, 126, 155) }, extra = METAL, glow = magenta, ridge = gold, ridges = 3, helix = 40, collar = gun, teeth = gold })
end

-- 13 · Taladro de tormenta: nube cargada y hélices de rayo.
DESIGNS.tormenta = function(tool)
	local cloud, bolt = rgb(120, 128, 160), rgb(255, 240, 80)
	local s = sleeve(tool, { width = 1.8, length = 2.1, color = cloud, extra = METAL, trim = rgb(86, 92, 124), style = "bands" })
	local cf, mw, mh = motor(tool, s, { color = rgb(160, 168, 196), trim = rgb(86, 92, 124), vent = bolt, ventExtra = NEON, height = 0.6 })
	block(tool, V(mw * 0.7, 0.4, 0.7), cf * C(0.1, mh / 2 + 0.2, 0.1), rgb(190, 196, 220)) -- nube encima
	block(tool, V(0.14, 0.6, 0.14), cf * C(-0.25, mh / 2 + 0.35, -0.2) * A(0, 0, RAD(20)), bolt, NEON) -- pararrayos
	sidePanels(tool, s, bolt, NEON)
	grip(tool, s, rgb(86, 92, 124), DARK)
	light(bolt, 12)
	return cone(tool, { length = 3.8, base = 2.2, tip = 0.3, segments = 7, twist = 30, curve = 0.85, colors = { rgb(86, 92, 124), cloud }, extra = METAL, groove = DARK, ridge = bolt, ridgeNeon = true, ridges = 3, helix = 40, tipColor = bolt, tipNeon = true, collar = rgb(86, 92, 124) })
end

-- 14 · Barrena Infinita: el espacio en el brazo. Alas, estrellas y triple hélice de luz.
DESIGNS.cosmico = function(tool)
	local space, pink, violet = rgb(28, 20, 60), rgb(255, 90, 220), rgb(130, 90, 255)
	local s = sleeve(tool, { width = 1.9, length = 2.2, color = space, trim = pink, style = "cage", rim = violet, trimExtra = NEON })
	local cf, mw, mh = motor(tool, s, { color = space, trim = violet, vent = pink, ventExtra = NEON, height = 0.65, lights = { rgb(255, 240, 150), WHITE, rgb(255, 240, 150) } })
	block(tool, V(0.42, 0.42, 0.42), cf * C(0, mh / 2 + 0.3, 0.25) * A(RAD(45), RAD(45), 0), rgb(255, 240, 150), NEON) -- estrella
	wings(tool, s, 0.6, violet, pink, NEON, 0)
	grip(tool, s, violet, space)
	light(pink, 14)
	return cone(tool, { length = 4.6, base = 2.7, tip = 0.3, segments = 9, twist = 18, curve = 0.95, colors = { space, rgb(60, 40, 120), violet }, glow = pink, ridge = rgb(255, 240, 150), ridgeNeon = true, ridges = 3, helix = 40, tipColor = WHITE, tipNeon = true, collar = violet, teeth = pink })
end

-- Todos los diseños disponibles (31), de más sencillo a más espectacular.
DrillModels.designs = {
	"madera", "taller", "zanahoria", "bateria", "lapiz", "coral", "obra", "cactus", "ninja", "helado",
	"tiburon", "laser", "abeja", "piramide", "caramelo", "minero", "fosil", "cohete", "mecha", "vapor",
	"magma", "tormenta", "amatista", "dragon", "dorado", "glaciar", "toxico", "unicornio", "neon", "militar",
	"cosmico",
}

-- Diseño de cada taladro actual de Config/Drills.lua (por id). El 1 es el Taladrito inicial.
-- Si un taladro trae el campo `design` en Config/Drills.lua, manda ese.
DrillModels.BY_ID = {
	[1] = "madera", [2] = "taller", [3] = "bateria", [4] = "tiburon", [5] = "obra", [6] = "amatista", [7] = "vapor", [8] = "glaciar",
	[9] = "magma", [10] = "piramide", [11] = "laser", [12] = "mecha", [13] = "tormenta", [14] = "cosmico",
}

-- Devuelve la clave del diseño de brazo de un taladro, o nil si no tiene.
function DrillModels.designOf(drill: { id: number, design: string? }): string?
	if drill.design and DESIGNS[drill.design] then
		return drill.design
	end
	return DrillModels.BY_ID[drill.id]
end

-- Construye el taladro de brazo. `into` es el Tool (o el Model de exposición) y `handle` su
-- pieza Handle, que queda invisible en la mano. modelsApi = { box = box, group = group } de Models.
function DrillModels.build(into: Instance, handle: BasePart, design: string, modelsApi: any)
	api = modelsApi
	handlePart = handle
	handle.Size = V(0.4, 0.4, 0.4)
	handle.Transparency = 1
	local tipZ = DESIGNS[design](into)
	into:SetAttribute("ArmMounted", true)
	into:SetAttribute("BitTipZ", tipZ)
	api = nil
	handlePart = nil
end

return DrillModels
