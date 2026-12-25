-- Modelos de la colección (josemi, 25-12-2026): las 12 muestras únicas, una por zona, y la urna para lucirlas.
--   muestra(id)                una muestra única sobre su piedra
--   pieza(id, variante)        lo mismo, o un mineral con su variante, o un tesoro ya encontrado
--   urna(id, variante, peana)  la pieza dentro de su urna. Como mucho URNA piezas: la lleva la gente encima
-- La pieza se apoya en y = 0 y mira a +Z. escala = 1 son unos 3,4 studs de alto.
-- Sin luces, partículas ni nada que se mueva. Los moldes son los de Talla; sin ellos, bloques.
local Coleccion = require(script.Parent.Config.Coleccion)
local Looks = require(script.Parent.MineralLooks)
local Talla = require(script.Parent.Talla)

local RGB, V, C, A = Color3.fromRGB, Vector3.new, CFrame.new, CFrame.Angles
local PI = math.pi
local NEON, METAL = Enum.Material.Neon, Enum.Material.Metal
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local ORO, CREMA, PIEDRA, OSCURA = RGB(255, 200, 64), RGB(255, 238, 208), RGB(126, 122, 142), RGB(66, 58, 88)
local DE_PIE = A(0, 0, PI / 2) -- la Rueda viene tumbada (eje X): así queda de pie
local DE_CARA = A(0, PI / 2, 0) -- y así mira a +Z

local VitrinaModelo = {}
VitrinaModelo.URNA = 11 -- piezas de una urna entera, como mucho

-- Quien dibuja: pon(molde, x, y, z, ancho, alto, fondo, color, giro, material).
local function banco(nombre: string, escala: number)
	local model = Instance.new("Model")
	model.Name = nombre
	return model, function(molde, x, y, z, sx, sy, sz, color, giro: CFrame?, material: Enum.Material?)
		local cf = C(x * escala, y * escala, z * escala)
		local part = Talla.shape(model, molde, molde, V(sx, sy, sz) * escala, if giro then cf * giro else cf, color, material)
		part.CastShadow = false
		return part
	end
end

------------------------------------------------------------------ LAS 12 MUESTRAS (7 piezas como mucho)
local function base(pon, color: Color3, ancho: number)
	pon("Roca", 0, 0.28, 0, ancho, 0.62, ancho * 0.8, color, A(0, 0.4, 0))
end

local DIBUJO = {}

DIBUJO["Trébol de piedra"] = function(pon, color)
	base(pon, PIEDRA, 2.2)
	pon("Suave", 0.1, 1.05, 0, 0.3, 1.5, 0.3, color:Lerp(BLACK, 0.35), A(0, 0, 0.13))
	for i = 0, 3 do
		local a = PI / 4 + i * PI / 2
		-- grueso distinto en las vecinas: donde se montan no parpadean
		pon("Rueda", math.cos(a) * 0.76, 2.3 + math.sin(a) * 0.76, 0, 0.5 - i % 2 * 0.1, 1.3, 1.3, if i % 2 == 0 then color else color:Lerp(WHITE, 0.22), DE_CARA)
	end
	pon("Bola", 0, 2.3, 0.2, 0.62, 0.62, 0.62, ORO)
end

DIBUJO["Seta fósil"] = function(pon, color)
	base(pon, PIEDRA, 2.7)
	pon("Rueda", -0.2, 1.15, 0, 1.6, 0.86, 0.86, CREMA, DE_PIE)
	pon("Domo", -0.2, 2.35, 0, 2.6, 1.36, 2.6, color)
	pon("Bola", 0.28, 2.6, 0.86, 0.6, 0.52, 0.34, CREMA, A(-0.5, 0.3, 0))
	pon("Bola", -0.86, 2.38, 0.86, 0.42, 0.38, 0.3, CREMA, A(-0.4, -0.6, 0))
	pon("Rueda", 1.2, 0.8, 0.5, 0.8, 0.4, 0.4, CREMA, DE_PIE)
	pon("Domo", 1.2, 1.36, 0.5, 1.16, 0.66, 1.16, color:Lerp(WHITE, 0.2))
end

DIBUJO["Amonita"] = function(pon, color)
	base(pon, PIEDRA, 2.4)
	local sombra = color:Lerp(RGB(168, 86, 62), 0.62)
	pon("Bola", -1.02, 0.98, 0, 1.05, 1.15, 0.9, color:Lerp(WHITE, 0.3), A(0, 0, 0.5))
	pon("Rueda", 0, 1.86, 0, 0.72, 2.7, 2.7, color, DE_CARA)
	pon("Rueda", 0.14, 1.8, 0, 0.94, 1.94, 1.94, sombra, DE_CARA)
	pon("Rueda", 0.24, 1.74, 0, 1.16, 1.3, 1.3, color:Lerp(WHITE, 0.12), DE_CARA)
	pon("Rueda", 0.3, 1.7, 0, 1.38, 0.62, 0.62, sombra, DE_CARA)
end

DIBUJO["Huella de dinosaurio"] = function(pon, color)
	base(pon, OSCURA, 2.5)
	local marca = color:Lerp(RGB(92, 52, 38), 0.78)
	pon("Bisel", 0, 1.86, -0.1, 2.7, 3.0, 0.56, color, A(-0.1, 0, 0.04))
	pon("Bola", 0, 1.3, 0.22, 1.02, 0.94, 0.3, marca, A(-0.1, 0, 0))
	for i = -1, 1 do
		pon("Bola", i * 0.62, 2.28 - math.abs(i) * 0.2, 0.14, 0.46, 1.3, 0.3, marca, A(-0.1, 0, -i * 0.5))
	end
end

DIBUJO["Geoda gemela"] = function(pon, color)
	base(pon, OSCURA, 2.6)
	for i = -1, 1, 2 do
		local giro = C(i * 0.8, 1.42, 0) * A(0, i * 0.36, i * -0.12)
		-- media bola con la cara plana hacia delante, su corazón de color y un cristal que asoma
		local cara = giro * A(-PI / 2, 0, 0)
		local x, y, z = cara.X, cara.Y, cara.Z
		pon("Domo", x, y, z, 1.72, 1.1, 1.8, RGB(112, 98, 128), giro.Rotation * A(-PI / 2, 0, 0))
		local corazon = giro * C(0, 0, 0.56)
		pon("Rueda", corazon.X, corazon.Y, corazon.Z, 0.14, 1.32, 1.32, color, giro.Rotation * DE_CARA, NEON)
		local cristal = giro * C(i * 0.08, -0.05, 0.78)
		pon("Cristal", cristal.X, cristal.Y, cristal.Z, 0.44, 1.02, 0.44, color:Lerp(WHITE, 0.5), giro.Rotation * A(0.5, 0, i * 0.25))
	end
end

DIBUJO["Farol de minero"] = function(pon, color)
	local hierro = RGB(74, 70, 92)
	pon("Rueda", 0, 0.24, 0, 0.48, 1.9, 1.9, hierro, DE_PIE, METAL)
	pon("Bola", 0, 1.28, 0, 1.16, 1.66, 1.16, color, nil, NEON)
	for i = -1, 1, 2 do
		pon("Suave", i * 0.72, 1.3, 0, 0.18, 1.86, 0.18, hierro, nil, METAL)
	end
	pon("Rueda", 0, 2.18, 0, 0.26, 1.9, 1.9, ORO, DE_PIE)
	pon("Cono", 0, 2.6, 0, 1.6, 0.74, 1.6, hierro, nil, METAL)
	pon("Aro", 0, 3.16, 0, 0.9, 0.9, 0.16, ORO)
end

DIBUJO["Colmillo de mamut"] = function(pon, color)
	base(pon, RGB(150, 188, 220), 2.4)
	-- Un arco: cada tramo sigue la curva y es más fino que el de abajo.
	local function tramo(molde, grados, largo, grueso, tono, giro)
		local a = math.rad(grados)
		local tangente = math.atan2(-math.cos(a), math.sin(a))
		pon(molde, 1.2 + math.cos(a) * 1.9, 2.14 + math.sin(a) * 1.9, 0, if molde == "Cono" then grueso else largo, if molde == "Cono" then largo else grueso, grueso, tono, A(0, 0, tangente + giro))
	end
	tramo("Rueda", 238, 0.94, 0.98, color:Lerp(RGB(196, 150, 104), 0.3), 0)
	tramo("Rueda", 214, 1.02, 0.86, color, 0)
	tramo("Rueda", 190, 0.96, 0.72, color:Lerp(WHITE, 0.3), 0)
	tramo("Cono", 160, 1.6, 0.64, WHITE, -PI / 2)
	tramo("Rueda", 227, 0.24, 1.1, ORO, 0)
end

DIBUJO["Lágrima de volcán"] = function(pon, color)
	base(pon, RGB(70, 52, 62), 2.8)
	pon("Rueda", 0, 0.58, 0, 0.16, 1.7, 1.7, RGB(255, 196, 60), DE_PIE, NEON)
	pon("Bola", 0, 1.44, 0, 1.82, 1.82, 1.82, color)
	pon("Cono", 0, 2.6, 0, 1.52, 1.7, 1.52, color)
	pon("Bola", -0.3, 1.52, 0.68, 0.62, 0.86, 0.46, RGB(255, 226, 120), A(-0.1, -0.35, 0.25), NEON)
end

DIBUJO["Rosa del desierto"] = function(pon, color)
	base(pon, RGB(196, 132, 90), 2.3)
	local claro, sombra = color:Lerp(WHITE, 0.35), color:Lerp(RGB(176, 96, 66), 0.4)
	pon("Rueda", 0, 1.7, -0.24, 0.3, 2.3, 2.3, sombra, DE_CARA)
	for i = 0, 3 do -- cuatro pétalos que se abren hacia fuera
		local a = PI / 4 + i * PI / 2
		local x, y = math.cos(a), math.sin(a)
		pon("Rueda", x * 0.66, 1.7 + y * 0.66, 0.36, 0.26 - i % 2 * 0.06, 1.24, 1.24, if i % 2 == 0 then color else claro, A(-y * 0.5, x * 0.5, 0) * DE_CARA)
	end
	pon("Bola", 0, 1.7, 0.58, 0.72, 0.72, 0.6, ORO)
end

DIBUJO["Trozo de meteorito"] = function(pon, color)
	pon("Roca", 0, 1.2, 0, 2.7, 2.3, 2.3, RGB(72, 58, 94), A(0.2, 0.5, 0.1))
	pon("Cristal", 0.5, 2.5, 0.1, 0.72, 1.8, 0.72, color, A(0.1, 0, -0.35))
	pon("Cristal", -0.35, 2.3, 0.2, 0.52, 1.24, 0.52, color:Lerp(WHITE, 0.4), A(0.15, 0, 0.4))
	pon("Cristal", 1.15, 1.5, 0.55, 0.46, 1.1, 0.46, color:Lerp(WHITE, 0.2), A(0.4, 0, -1.1))
	pon("Bola", -0.42, 1.18, 1.02, 0.76, 0.7, 0.36, RGB(255, 96, 176), A(0, -0.35, 0), NEON)
end

DIBUJO["Tuerca trilliza"] = function(pon, color)
	pon("Rueda", 0, 0.2, 0, 0.4, 2.3, 2.3, OSCURA, DE_PIE)
	pon("Aro", -0.62, 1.3, 0, 1.8, 1.8, 0.52, color, A(0, 0.5, 0))
	pon("Aro", 0.62, 1.3, 0, 1.8, 1.8, 0.52, color:Lerp(WHITE, 0.35), A(0, -0.9, 0))
	pon("Aro", 0, 2.36, 0.1, 1.8, 1.8, 0.52, ORO, A(0.35, 0.1, 0))
end

DIBUJO["Fulgurita"] = function(pon, color)
	pon("Domo", 0, 0.34, 0, 2.7, 0.7, 2.3, RGB(226, 178, 116))
	-- Un rayo de cristal: tramos en zigzag, cada vez más finos.
	local puntos = { V(-0.15, 0.4, 0), V(0.5, 1.2, 0), V(-0.3, 1.86, 0), V(0.38, 2.6, 0), V(0.1, 3.5, 0) }
	for i = 1, 4 do
		local a, b = puntos[i], puntos[i + 1]
		local centro, d = (a + b) / 2, b - a
		local grueso = 0.72 - i * 0.1
		pon(if i == 4 then "Cono" else "Bisel", centro.X, centro.Y, 0, grueso, d.Magnitude + 0.26, grueso, if i % 2 == 0 then color:Lerp(WHITE, 0.45) else color, A(0, 0, -math.atan2(d.X, d.Y)), NEON)
	end
	pon("Cono", 0.92, 1.58, 0, 0.34, 0.95, 0.34, color, A(0, 0, -0.95), NEON)
end

------------------------------------------------------------------ PIEZAS
-- Un mineral o un tesoro sobre su piedra: la honda, piedra oscura; la brillante, piedra dorada y una estrella.
local function mineral(model: Model, pon, def, variante: string, escala: number)
	local piedra = if variante == "honda" then OSCURA elseif variante == "brillante" then ORO else PIEDRA
	pon("Roca", 0, 0.3, 0, 2.3, 0.7, 1.9, piedra, A(0, 0.4, 0))
	Looks.put(model, def, C(0, 1.7 * escala, 0) * A(0, 0.3, 0), 2.3 * escala)
	if variante == "brillante" then
		Looks.spark(model, C(0.95 * escala, 2.75 * escala, 0.55 * escala) * A(0, 0.3, 0.2), 0.95 * escala)
	end
end

local function dibuja(model: Model, pon, id: string, variante: string, escala: number): boolean
	local pieza = Coleccion.pieza[id]
	if pieza and pieza.unica then
		DIBUJO[id](pon, pieza.unica.color)
		return true
	end
	local def = Looks.def(id)
	if def then
		mineral(model, pon, def, variante, escala)
	end
	return def ~= nil
end

function VitrinaModelo.pieza(id: string, variante: string?, escala: number?): Model?
	local model, pon = banco(id, escala or 1)
	return if dibuja(model, pon, id, variante or "normal", escala or 1) then model else nil
end

function VitrinaModelo.muestra(id: string): Model?
	return VitrinaModelo.pieza(id)
end

-- La urna: zócalo de la peana que toca, ribete, cúpula y pomo. En la cúpula no se usa el material Glass:
-- detrás de él Roblox no dibuja otras piezas transparentes y la gema desaparecería.
function VitrinaModelo.urna(id: string, variante: string?, peana: number, escala: number?): Model?
	local k = escala or 1
	local model, pon = banco("Urna", k)
	local tipo = Coleccion.PEANAS[math.clamp(peana, 1, #Coleccion.PEANAS)]
	local dentro = Instance.new("Model")
	dentro.Name = "Pieza"
	local ALTO = 0.7 -- la pieza, encogida para caber en la cúpula
	local suelo = 0.62 * k
	local function ponDentro(molde, x, y, z, sx, sy, sz, color, giro: CFrame?, material: Enum.Material?)
		local cf = C(x * ALTO * k, suelo + y * ALTO * k, z * ALTO * k)
		local part = Talla.shape(dentro, molde, molde, V(sx, sy, sz) * ALTO * k, if giro then cf * giro else cf, color, material)
		part.CastShadow = false
		return part
	end
	if not dibuja(dentro, ponDentro, id, variante or "normal", ALTO * k) then
		return nil
	end
	-- Los minerales los coloca Looks desde y = 0: se suben al zócalo.
	for _, part in dentro:GetChildren() do
		if part:GetAttribute("Gem") then
			part.CFrame += Vector3.yAxis * suelo
		end
	end
	dentro.Parent = model
	pon("Rueda", 0, 0.24, 0, 0.48, 3.1, 3.1, tipo.color, DE_PIE)
	pon("Rueda", 0, 0.54, 0, 0.16, 2.84, 2.84, tipo.color:Lerp(WHITE, 0.5), DE_PIE)
	local cupula = pon("Domo", 0, 2.27, 0, 2.7, 3.4, 2.7, RGB(214, 240, 255))
	cupula.Name = "Cupula"
	cupula.Transparency = 0.8
	pon("Bola", 0, 4.08, 0, 0.46, 0.46, 0.46, ORO)
	return model
end

return VitrinaModelo
