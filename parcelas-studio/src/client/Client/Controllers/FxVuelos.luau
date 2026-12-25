-- Cosas pequeñas que van de un sitio a otro: monedas a tu bolsa, mineral a la mochila de un robot, luces de guía.
-- Primero saltan y luego van hacia su destino cada vez más deprisa, aunque el destino se mueva.
--   lanza{ forma, color, desde, hasta, cuantas, salto, alto, espera, talla, clase, alLlegar(indice, posicion) }
--     forma   "moneda", "mena" (piedra tallada), "cristal" o "luz"
--     hasta   Vector3, BasePart, Attachment o una función que devuelve un Vector3
-- Salen de una reserva con tope. Con «reducir movimiento» no vuelan: se ve el destello en el destino y ya está.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Talla = require(Shared.Talla)
local FxFondo = require(script.Parent.FxFondo)
local RockFeel = require(script.Parent.RockFeel)

local FxVuelos = {}

FxVuelos.TOPE = { 10, 22, 40 } -- a la vez, por calidad
local azar = Random.new()

type Vuelo = {
	pieza: BasePart, forma: string, color: Color3, posicion: Vector3, vel: Vector3, hasta: any, edad: number, espera: number,
	giro: number, clase: number, indice: number, suelo: number, alLlegar: ((number, Vector3) -> ())?, cola: any, rabo: Vector3,
}
local vivos: { Vuelo } = {}
local libres: { [string]: { BasePart } } = {}
local piezas: { BasePart } = {}
local sitios: { CFrame } = {}

local function crea(forma: string): BasePart
	local p: BasePart
	if forma == "moneda" then
		local moneda = Instance.new("Part")
		moneda.Shape = Enum.PartType.Cylinder
		moneda.Material = Enum.Material.Metal
		moneda.Reflectance = 0.12
		p = moneda
	elseif forma == "luz" then
		local bola = Instance.new("Part")
		bola.Shape = Enum.PartType.Ball
		bola.Material = Enum.Material.Neon
		p = bola
	else
		local molde = if forma == "cristal" then "Cristal" else "Roca"
		p = Talla.make(molde)
		if not Talla.has(molde) then
			(p :: any).Shape = Enum.PartType.CornerWedge
		end
		p.Material = Enum.Material.SmoothPlastic
	end
	p.Name = "Vuelo"
	return FxFondo.pieza(p)
end

local function talla(forma: string, t: number): Vector3
	if forma == "moneda" then
		return Vector3.new(0.14, 0.78, 0.78) * t
	elseif forma == "luz" then
		return Vector3.one * 0.32 * t
	elseif forma == "cristal" then
		return Vector3.new(0.42, 0.8, 0.42) * t
	end
	return Vector3.new(0.55, 0.5, 0.52) * t
end

local function meta(hasta: any): Vector3?
	if typeof(hasta) == "Vector3" then
		return hasta
	elseif type(hasta) == "function" then
		return hasta()
	elseif typeof(hasta) == "Instance" and hasta.Parent then
		return if hasta:IsA("Attachment") then hasta.WorldPosition else (hasta :: BasePart).Position
	end
	return nil
end
FxVuelos.meta = meta

function FxVuelos.lanza(o: any): number
	local clase = o.clase or FxFondo.MIO
	if not FxFondo.seVe(o.desde, clase) then
		return 0
	end
	if RockFeel.reducedMotion() then
		local fin = meta(o.hasta)
		if fin then
			FxFondo.emite("guino", fin, nil, o.color, 1, clase)
			if o.alLlegar then
				o.alLlegar(1, fin)
			end
		end
		return 0
	end
	local tope = FxVuelos.TOPE[RockFeel.tier()] * (if clase == FxFondo.MIO then 1 else 0.6)
	local n = math.min(math.max(math.floor(o.cuantas or 1), 1), math.floor(tope) - #vivos)
	local salto, alto = o.salto or 7, o.alto or 20
	for i = 1, n do
		local lista = libres[o.forma]
		local p = lista and table.remove(lista)
		if not p or not p.Parent then
			p = crea(o.forma)
		end
		local pieza = p :: BasePart
		pieza.Size = talla(o.forma, o.talla or 1)
		pieza.Color = o.color
		pieza.Transparency = 0
		local a = i / n * 6.28 + azar:NextNumber(-0.4, 0.4)
		local cola = if o.forma == "luz" then FxFondo.haz(clase) else nil -- la luz deja estela
		if cola then
			cola.a.WorldPosition, cola.b.WorldPosition = o.desde, o.desde
			cola.haz.Color = ColorSequence.new(o.color)
			cola.haz.Brightness, cola.haz.Transparency = 1.4, NumberSequence.new(0.25)
			cola.haz.Width0, cola.haz.Width1 = 0, 0.26 * (o.talla or 1)
		end
		table.insert(vivos, {
			pieza = pieza, forma = o.forma, color = o.color, posicion = o.desde, hasta = o.hasta, edad = -(i - 1) * (o.entre or 0.04),
			vel = Vector3.new(math.cos(a) * salto, alto * azar:NextNumber(0.85, 1.15), math.sin(a) * salto),
			espera = o.espera or 0.34, giro = azar:NextNumber(5, 10), clase = clase, indice = i, suelo = o.suelo or -math.huge, alLlegar = o.alLlegar, cola = cola, rabo = o.desde,
		})
	end
	return math.max(n, 0)
end

local function mueve(dt: number)
	if #vivos == 0 then
		return
	end
	table.clear(piezas)
	table.clear(sitios)
	for i = #vivos, 1, -1 do
		local v = vivos[i]
		v.edad += dt
		local fin = meta(v.hasta)
		local llega = false
		if v.edad > 0 and fin then
			if v.edad < v.espera then
				v.vel -= Vector3.new(0, 80 * dt, 0)
				v.posicion += v.vel * dt
				if v.posicion.Y < v.suelo and v.vel.Y < 0 then
					v.posicion = Vector3.new(v.posicion.X, v.suelo, v.posicion.Z)
					v.vel = Vector3.new(v.vel.X * 0.6, -v.vel.Y * 0.4, v.vel.Z * 0.6)
				end
			else
				local d = fin - v.posicion
				local avanza = (12 + (v.edad - v.espera) * 210) * dt
				if d.Magnitude <= math.max(avanza, 0.6) then
					llega = true
				else
					v.posicion += d.Unit * avanza
				end
			end
		end
		if llega or not fin or v.edad > 2.6 or not v.pieza.Parent then
			vivos[i] = vivos[#vivos]
			vivos[#vivos] = nil
			if v.cola then
				FxFondo.deja(v.cola)
			end
			if v.pieza.Parent then
				v.pieza.Transparency = 1
				v.pieza.CFrame = FxFondo.FUERA
				libres[v.forma] = libres[v.forma] or {}
				table.insert(libres[v.forma], v.pieza)
			end
			if llega and fin then
				FxFondo.emite("guino", fin, nil, v.color, 1, v.clase, 0.7)
				if v.alLlegar then
					v.alLlegar(v.indice, fin)
				end
			end
		else
			if v.cola then
				v.rabo = v.rabo:Lerp(v.posicion, math.min(dt * 9, 1))
				v.cola.a.WorldPosition, v.cola.b.WorldPosition = v.rabo, v.posicion
			end
			table.insert(piezas, v.pieza)
			table.insert(sitios, if v.edad <= 0 then FxFondo.FUERA else CFrame.new(v.posicion) * CFrame.Angles(v.edad * v.giro, v.edad * v.giro * 0.8, 0))
		end
	end
	workspace:BulkMoveTo(piezas, sitios, Enum.BulkMoveMode.FireCFrameChanged)
end
FxVuelos.paso = mueve

function FxVuelos.vivos(): number
	return #vivos
end

local empezado = false
function FxVuelos.start()
	if not empezado then
		empezado = true
		FxFondo.cada("Vuelos", mueve)
	end
end

return FxVuelos
