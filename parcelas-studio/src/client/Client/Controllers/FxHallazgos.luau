-- Lo que te toca al romper una roca, visto en el mundo. La rotura ya la dibuja FxRoca con la rareza del mineral;
-- aquí se ve la SUERTE: qué ha salido y cómo llega hasta ti.
--   recompensa  desde «raro», una luz de su rareza sale de la roca, sube y se te mete en la mochila; una brillante
--               deja además un abanico de cuatro colores. Común y poco común no añaden nada: pasan dos por segundo
--   hallazgo    un segundo latido, distinto por tipo y reconocible sin color:
--      vein         el suelo se raja en línea y de la raja sale luz          (veta)
--      treasure     saltan monedas en fuente y van a ti                       (tesoro)
--      ore          la gema nueva sube despacio, gira arriba y baja a ti      (mineral nuevo)
--      shiny        abanico de colores que se abre en rueda                   (brillante)
--      profundidad  tres aros que se cierran, cada uno más abajo              (récord de hondura)
--      lo demás     papelillos                                               (premios, fiestas)
-- El dibujo de la tarjeta y su sonido son de RevealController: aquí no se repiten.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FxFondo = require(script.Parent.FxFondo)
local FxGrietas = require(script.Parent.FxGrietas)
local FxPaleta = require(script.Parent.FxPaleta)
local FxTrozos = require(script.Parent.FxTrozos)
local FxVuelos = require(script.Parent.FxVuelos)
local RockFeel = require(script.Parent.RockFeel)

local FxHallazgos = {}

local ARRIBA = Vector3.yAxis
local COLOR = FxPaleta.COLOR
local MIO = FxFondo.MIO
local LATIDO = 0.22 -- s tras la rotura: se lee como un segundo golpe, no como más polvo
-- Color de la suerte (no del mineral): el mismo orden que las tarjetas.
local SUERTE = { Color3.fromRGB(210, 214, 222), COLOR.bien, Color3.fromRGB(96, 176, 255), Color3.fromRGB(190, 116, 255), COLOR.oro }
FxHallazgos.SUERTE = SUERTE
local yo = Players.LocalPlayer
local ultimo = -10 -- cuándo llegó el último hallazgo: manda sobre la recompensa de esa misma roca

local function raiz(): BasePart?
	local cuerpo = yo.Character
	local r = cuerpo and cuerpo:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function piso(donde: Vector3): Vector3
	return Vector3.new(donde.X, FxFondo.suelo(donde, 3) + 0.12, donde.Z)
end

-- Colores repartidos en rueda: se ve que es «brillante» por el abanico, no por un color concreto.
local function abanico(donde: Vector3, cuantos: number, talla: number)
	for i = 0, cuantos - 1 do
		local a = i / cuantos * 6.28
		local fuera = Vector3.new(math.cos(a), 0.7, math.sin(a))
		FxFondo.luego(i * 0.045, FxFondo.emite, "copo", donde, fuera, Color3.fromHSV(i / cuantos, 0.5, 1), 4, MIO, talla, 1.7, 22)
	end
end

------------------------------------------------------------------ RECOMPENSA
function FxHallazgos.recompensa(info: any)
	local r = raiz()
	local suerte = math.clamp(tonumber(info.mejor) or 1, 1, 5)
	if not r or typeof(info.posicion) ~= "Vector3" or (suerte < 3 and not info.brillante) then
		return
	end
	local desde = info.posicion
	if info.brillante then
		FxFondo.luego(0.1, abanico, desde, if RockFeel.tier() == 1 then 3 else 4, 1)
	end
	if suerte < 3 then
		return
	end
	local color = SUERTE[suerte]
	FxFondo.luego(0.1, function()
		if not r.Parent then
			return
		end
		FxFondo.emite("brasa", desde, ARRIBA, color, 2 * suerte, MIO, 1, 1.3, 40)
		local luces = suerte - 2 -- una, dos o tres estelas
		FxVuelos.lanza({
			forma = "luz", color = color, desde = desde + ARRIBA * 0.5, hasta = r, cuantas = luces, salto = 3 + suerte, alto = 22 + suerte * 2, espera = 0.42, entre = 0.08,
			talla = 0.9 + 0.2 * suerte, clase = MIO,
			alLlegar = function(i, donde)
				if i < luces or FxFondo.ahora() - ultimo < 1 then
					return -- si además es un hallazgo, la fiesta es la suya
				end
				FxFondo.emite("aro", donde, nil, color, 1, MIO, 0.5 + 0.2 * (suerte - 2))
				if suerte >= 4 then
					FxFondo.emite("copo", donde, ARRIBA, color, 6, MIO, 1, 1.3, 130)
				end
				if suerte >= 5 then
					local pies = piso(donde)
					FxFondo.columna(pies, color, 13, 1.5, 1.3, MIO)
					FxFondo.emite("onda", pies, nil, color, 1, MIO, 1)
				end
			end,
		})
	end)
end

------------------------------------------------------------------ HALLAZGOS
-- c = { p (dónde), suelo (a ras de suelo), color, grado, r (tu cuerpo) }
local TIPOS: { [string]: (any) -> () } = {
	vein = function(c)
		FxGrietas.raja(c.suelo, 5 + c.grado, c.color, 1.5, MIO, 4)
		for i = 0, 2 do -- la luz sale de la raja a golpes
			FxFondo.luego(0.12 + i * 0.16, FxFondo.emite, "fuente", c.suelo, ARRIBA, c.color, 7, MIO, 1.4, 0.9 + 0.12 * i, 16)
		end
		FxFondo.luego(0.3, FxFondo.columna, c.suelo, c.color, 10 + 2 * c.grado, 1.2, 1.3, MIO)
	end,
	treasure = function(c)
		FxFondo.emite("destello", c.p, nil, COLOR.oro, 1, MIO, 1.4)
		FxFondo.emite("fuente", c.p, ARRIBA, COLOR.oro, 14, MIO, 1.4, 1, 30)
		FxFondo.emite("onda", c.suelo, nil, COLOR.oro, 1, MIO, 1)
		FxVuelos.lanza({
			forma = "moneda", color = COLOR.moneda, desde = c.p, hasta = c.r, cuantas = 6 + 2 * c.grado, salto = 9, alto = 27, espera = 0.75, entre = 0.03,
			talla = 1.15, clase = MIO, suelo = c.suelo.Y + 0.3,
		})
		if c.grado >= 5 then
			FxFondo.luego(0.15, FxFondo.columna, c.suelo, COLOR.oro, 16, 1.7, 1.6, MIO)
		end
	end,
	ore = function(c)
		FxFondo.emite("sello", c.suelo, nil, c.color, 1, MIO, 1)
		FxVuelos.lanza({ -- una sola gema, grande: sube, se para arriba y va a ti
			forma = "cristal", color = c.color, desde = c.p, hasta = c.r, cuantas = 1, salto = 0, alto = 30, espera = 0.72, talla = 2.1, clase = MIO, suelo = c.suelo.Y + 0.4,
			alLlegar = function(_, donde)
				FxFondo.emite("aro", donde, nil, c.color, 1, MIO, 1)
				FxFondo.emite("copo", donde, ARRIBA, c.color, 8, MIO, 1, 1.4, 150)
			end,
		})
		FxFondo.luego(0.36, FxFondo.emite, "destello", c.p + ARRIBA * 5.4, nil, c.color, 1, MIO, 1.4)
		FxFondo.luego(0.36, FxFondo.emite, "mota", c.p + ARRIBA * 5.4, nil, c.color, 10, MIO, 1, 0.7)
	end,
	shiny = function(c)
		abanico(c.p, if RockFeel.tier() == 1 then 4 else 7, 1.4)
		FxFondo.emite("destello", c.p, nil, COLOR.blanco, 1, MIO, 1.4)
		FxFondo.luego(0.3, FxFondo.emite, "aro", c.p, nil, c.color, 1, MIO, 1.4)
	end,
	profundidad = function(c)
		local pies = piso(c.r.Position)
		for i = 0, 2 do
			FxFondo.luego(i * 0.17, FxFondo.emite, "onda_dentro", pies + ARRIBA * (3.2 - i * 1.5), nil, c.color, 1, MIO, 1 - i * 0.15)
		end
		FxFondo.luego(0.62, function()
			FxFondo.emite("onda", pies, nil, c.color, 1, MIO, 1.4)
			FxFondo.emite("brasa", pies, ARRIBA, c.color, 12, MIO, 1.4, 1.6, 26)
			FxGrietas.raja(pies, 6, c.color, 0.9, MIO, 6)
		end)
	end,
}
FxHallazgos.TIPOS = TIPOS

local function papelillos(c: any)
	for i = 0, 3 do
		local color = Color3.fromHSV(i / 4 + 0.04, 0.66, 1)
		FxTrozos.suelta({ posicion = c.p, piedra = color, mineral = color, trozo = FxPaleta.PAPEL, cuantos = 5, fuerza = 18, talla = 0.36, hacia = ARRIBA, suelo = c.suelo.Y, vida = 1.6 })
	end
	FxFondo.emite("destello", c.p, nil, c.color, 1, MIO, 1.4)
	FxFondo.emite("onda", c.suelo, nil, c.color, 1, MIO, 1)
end

function FxHallazgos.hallazgo(info: any)
	local r = raiz()
	if not r then
		return
	end
	ultimo = FxFondo.ahora()
	local donde = if typeof(info.posicion) == "Vector3" then info.posicion else r.Position + ARRIBA * 1.5
	if not FxFondo.seVe(donde, MIO) then
		return
	end
	local c = {
		p = donde, suelo = piso(donde), r = r, grado = math.clamp(tonumber(info.grado) or 3, 1, 6),
		color = FxPaleta.energia(if typeof(info.color) == "Color3" then info.color else COLOR.oro),
	}
	FxFondo.luego(LATIDO, function()
		if r.Parent then
			(TIPOS[info.tipo] or papelillos)(c)
		end
	end)
end

function FxHallazgos.start()
	local picar = Shared:FindFirstChild("PicarEventos")
	if picar then
		local PicarEventos = require(picar) :: any
		PicarEventos.conectar("recompensa", FxHallazgos.recompensa)
		PicarEventos.conectar("hallazgo", FxHallazgos.hallazgo)
	end
end

return FxHallazgos
