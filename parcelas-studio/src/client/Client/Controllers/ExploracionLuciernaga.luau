-- La luciérnaga de la exploración: una sola, de este cliente, que enseña el camino sin mapas ni flechas nuevas.
--   * Invita: espera en el desvío del sitio que aún no conoces, o entra y sale de la cascada que esconde algo.
--   * Guía: va unos pasos por delante, siempre por el camino, y se para si te paras.
--   * Vuelve: cuando descubres algo fuera de la avenida, o si te pierdes, te lleva de regreso.
-- `caminos`, `proyecta`, `punto` y `elige` son cuentas puras (las prueba qa_exploracion); lo demás mueve el modelo.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Exploracion = require(Shared.Config.Exploracion)
local Fields = require(Shared.Config.Fields)
local Piezas = require(Shared.ExploracionPiezas)

local Luciernaga = {}

local V = Vector3.new
local ORO = Color3.fromRGB(255, 206, 92)
local DELANTE, ALTO = 11, 4.2 -- studs que va por delante y a qué altura del camino
local INVITA, SUELTA = 60, 74 -- a esa distancia del camino te ve; más lejos, te deja
local PISO = { mirador = 30, hito = 30, secreto = 12 } -- diferencia de altura: desde el fondo del pozo no llama nadie
local POZO, ISLAS = 50, 10 -- media anchura del pozo de cada mina (mapa/4-cuevas); las islas no tienen
local VELOCIDAD, SALTO = 26, 70 -- studs por segundo; si el sitio nuevo queda más lejos, aparece allí

------------------------------------------------------------------ CAMINOS
local function plano(a: Vector3, b: Vector3): number
	local d = a - b
	return math.sqrt(d.X * d.X + d.Z * d.Z)
end

-- Por dónde se va a un sitio: lista de puntos a ras de suelo. `cf` es donde está de verdad (ReplicatedStorage.Exploracion).
local function traza(sitio, cf: CFrame): { Vector3 }
	if sitio.tipo == "hito" then
		local list = table.clone(sitio.ruta)
		local viene = list[#list]
		local d = cf.Position - viene
		local largo = math.max(plano(cf.Position, viene), 0.1)
		table.insert(list, viene + d * math.max(1 - 9 / largo, 0.3)) -- se queda delante, no dentro
		return list
	elseif sitio.tipo == "secreto" then
		local fuera = V(cf.LookVector.X, 0, cf.LookVector.Z)
		if sitio.bioma ~= 10 and plano(cf.Position, Fields[sitio.bioma].center) < 74 then
			return { cf.Position + V(0, 0, 20), cf.Position } -- mapa sin hueco tras la cascada: está en la orilla del fondo
		end
		return { cf.Position + fuera * 25, cf.Position + fuera * 14, cf.Position + fuera * 3 } -- orilla, cascada y hueco
	end
	if plano(cf.Position, sitio.pos) < 4 then
		return { sitio.ruta[1], cf.Position } -- por la rampa
	end
	return { cf.Position } -- el mapa trae otra torre: la señala desde arriba
end

local hechos = {}
function Luciernaga.camino(sitio, cf: CFrame): { Vector3 }
	local h = hechos[sitio.clave]
	if not h or h.cf ~= cf then
		h = { cf = cf, camino = traza(sitio, cf) }
		hechos[sitio.clave] = h
	end
	return h.camino
end

-- El regreso: el mismo camino al revés, hasta la avenida.
function Luciernaga.regreso(sitio, cf: CFrame): { Vector3 }
	local list = {}
	if sitio.tipo == "hito" then
		local ida = Luciernaga.camino(sitio, cf)
		for i = #ida, 1, -1 do
			table.insert(list, ida[i])
		end
		return list
	end
	local field = Fields[sitio.bioma]
	local f = if field.entry == "E" then 1 else -1
	local function u(x: number, z: number): Vector3
		return field.center + V(x * f, 0, z)
	end
	if sitio.tipo == "secreto" then
		if sitio.bioma == 10 then -- por las islas
			return { cf.Position, u(-20, 0), u(20, 0), u(76, 0) }
		end
		-- sale por la cascada, rodea el pozo por donde no está la escalera y acaba en la puerta
		return { cf.Position + V(f * 3, 0, 0), cf.Position + V(f * 20, 0, 0), u(-57, 18), u(-57, 57), u(57, 57), u(57, 12), u(78, 0) }
	end
	return { cf.Position, u(110, 0) }
end

function Luciernaga.largo(list: { Vector3 }): number
	local total = 0
	for i = 2, #list do
		total += plano(list[i - 1], list[i])
	end
	return total
end

-- Cuánto llevas andado del camino y a qué distancia estás de él.
function Luciernaga.proyecta(list: { Vector3 }, p: Vector3): (number, number)
	local mejor, cerca, antes = 0, plano(list[1], p), 0
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local largo = math.sqrt(dx * dx + dz * dz)
		if largo > 0.01 then
			local k = math.clamp(((p.X - a.X) * dx + (p.Z - a.Z) * dz) / (largo * largo), 0, 1)
			local d = plano(a + (b - a) * k, p)
			if d < cerca then
				mejor, cerca = antes + k * largo, d
			end
			antes += largo
		end
	end
	return mejor, cerca
end

function Luciernaga.punto(list: { Vector3 }, s: number): Vector3
	for i = 2, #list do
		local largo = plano(list[i - 1], list[i])
		if s <= largo and largo > 0.01 then
			return list[i - 1]:Lerp(list[i], math.max(s, 0) / largo)
		end
		s -= largo
	end
	return list[#list]
end

------------------------------------------------------------------ A DÓNDE
-- Quien está en el pozo está picando, en la capa que sea.
function Luciernaga.enPozo(p: Vector3): boolean
	for b, field in Fields do
		if b ~= ISLAS and math.abs(p.X - field.center.X) < POZO and math.abs(p.Z - field.center.Z) < POZO then
			return true
		end
	end
	return false
end

-- e = { pos, texto, zona, guia, vuelve, perdido, lugar(clave) }. Devuelve { clave, modo, bioma, camino } o nil.
-- Nunca lleva a una zona cerrada, lo pida quien lo pida, ni sale dentro del pozo.
function Luciernaga.elige(e, ahora)
	if Luciernaga.enPozo(e.pos) then
		return nil
	end
	if e.guia then -- lo pide otro (GuiaRuta, el encargo de ruta)
		local tipo, bioma = string.match(tostring(e.guia), "^(%a+)_(%d+)$")
		local sitio = tipo and Exploracion.sitio(tonumber(bioma), tipo)
		local cf = sitio and sitio.bioma <= e.zona and e.lugar(sitio.clave)
		if cf then
			return { clave = sitio.clave, modo = "guia", bioma = sitio.bioma, camino = Luciernaga.camino(sitio, cf) }
		end
	end
	if e.vuelve then -- { sitio, camino }: acaba de descubrir algo
		return { clave = e.vuelve.sitio.clave, modo = "vuelve", bioma = e.vuelve.sitio.bioma, camino = e.vuelve.camino }
	end
	local mejor, cerca = nil, math.huge
	for _, sitio in Exploracion.sitios() do
		if sitio.bioma <= e.zona and not Exploracion.tiene(e.texto, sitio.bioma, sitio.tipo) then
			local cf = e.lugar(sitio.clave)
			if cf and math.abs(cf.Position.Y - e.pos.Y) < PISO[sitio.tipo] then
				local camino = Luciernaga.camino(sitio, cf)
				local _, d = Luciernaga.proyecta(camino, e.pos)
				local suyo = ahora and ahora.clave == sitio.clave and ahora.modo == "invita"
				if d < (if suyo then SUELTA else INVITA) then
					d -= if suyo then 14 else 0 -- no cambia de idea a cada paso
					if d < cerca then
						mejor, cerca = { clave = sitio.clave, modo = "invita", bioma = sitio.bioma, tipo = sitio.tipo, camino = camino }, d
					end
				end
			end
		end
	end
	if not mejor and e.perdido then
		return { clave = "avenida", modo = "vuelve", bioma = math.max(e.zona, 1), camino = e.perdido }
	end
	return mejor
end

-- Punto del camino en el que toca estar.
function Luciernaga.sitio(plan, p: Vector3, t: number): (Vector3, number)
	local s, d = Luciernaga.proyecta(plan.camino, p)
	local total = Luciernaga.largo(plan.camino)
	if plan.modo == "invita" and plan.tipo == "secreto" and d > 9 then
		-- desde cualquier parte de la orilla: sale del agua, se deja ver y vuelve a entrar
		local x = t % 5 / 5
		return Luciernaga.punto(plan.camino, 4 + 13 * (0.5 - 0.5 * math.cos(x * 2 * math.pi))), d
	end
	return Luciernaga.punto(plan.camino, math.min(s + DELANTE, total)), d
end

------------------------------------------------------------------ EL MODELO
local modelo: Model? = nil
local piezas = {}
local luz: PointLight? = nil
local donde, mira = nil :: Vector3?, V(0, 0, -1)
local tono = nil :: Color3?
local aparece = 0

local function crea()
	local lista = Piezas.luciernaga(ORO)
	local model = Piezas.monta("LuciernagaExplora", lista, CFrame.new())
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(piezas, { part = part, rest = part.CFrame, tr = part.Transparency, nombre = part.Name })
			if part.Name == "Luz" then
				local l = Instance.new("PointLight")
				l.Range, l.Brightness, l.Shadows, l.Color = 11, 0.9, false, ORO
				l.Parent = part
				luz = l
			end
		end
	end
	modelo = model
end

function Luciernaga.esconde()
	donde = nil
	if modelo then
		modelo.Parent = nil
	end
end
function Luciernaga.posicion(): Vector3?
	return donde
end

-- Un paso de animación. Devuelve true cuando acaba de aparecer (para el sonido).
function Luciernaga.mueve(plan, p: Vector3, dt: number, quieto: boolean): boolean
	if not modelo then
		crea()
	end
	local model = modelo :: Model
	local t = os.clock()
	local meta = Luciernaga.sitio(plan, p, t) + V(0, ALTO, 0)
	local nueva = not donde or (donde - meta).Magnitude > SALTO
	if nueva then
		donde, aparece = meta + V(0, 3, 0), 0
	end
	local d = meta - (donde :: Vector3)
	local paso = math.min(d.Magnitude, VELOCIDAD * dt, d.Magnitude * math.min(dt * 5, 1) + 0.02)
	if d.Magnitude > 0.05 then
		donde = (donde :: Vector3) + d.Unit * paso
	end
	-- Mira hacia donde vuela; parada, te mira a ti.
	local hacia = if paso > dt * 4 then d else p - (donde :: Vector3)
	hacia = V(hacia.X, 0, hacia.Z)
	if hacia.Magnitude > 0.5 then
		mira = mira:Lerp(hacia.Unit, math.min(dt * 6, 1))
	end
	aparece = math.min(aparece + dt * 2, 1)
	local color = Fields[plan.bioma].accent:Lerp(ORO, 0.45)
	tono = if tono then tono:Lerp(color, math.min(dt * 3, 1)) else color
	local flota = if quieto then V(0, 0, 0) else V(math.sin(t * 1.9) * 0.5, math.sin(t * 2.7) * 0.45, math.cos(t * 1.6) * 0.5)
	local base = CFrame.lookAt((donde :: Vector3) + flota, (donde :: Vector3) + flota + (if mira.Magnitude > 0.05 then mira else V(0, 0, -1)))
	local aleteo = if quieto then 12 else 34 * math.sin(t * 34)
	for _, pieza in piezas do
		local cf = pieza.rest
		if pieza.nombre == "Ala1" then
			cf = CFrame.new(-0.2, 0.4, 0.1) * CFrame.Angles(0, 0, math.rad(-aleteo)) * CFrame.new(0.2, -0.4, -0.1) * cf
		elseif pieza.nombre == "Ala2" then
			cf = CFrame.new(0.2, 0.4, 0.1) * CFrame.Angles(0, 0, math.rad(aleteo)) * CFrame.new(-0.2, -0.4, -0.1) * cf
		elseif pieza.nombre == "Luz" then
			pieza.part.Color = (tono :: Color3):Lerp(Color3.new(1, 1, 1), if quieto then 0.25 else 0.25 + 0.2 * math.sin(t * 4))
		end
		pieza.part.CFrame = base * cf
		pieza.part.Transparency = 1 - (1 - pieza.tr) * aparece
	end
	if luz then
		luz.Color, luz.Brightness = tono, 0.9 * aparece
	end
	if model.Parent ~= workspace then
		model.Parent = workspace
	end
	return nueva
end

return Luciernaga
