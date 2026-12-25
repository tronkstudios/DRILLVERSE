-- Convierte los minerales de Shared/FormasMineral en mallas de Roblox y las reparte entre las rocas (solo en el
-- cliente). Una plantilla son dos piezas: el cuerpo, con su color en cada esquina, y el brillo, de neón. Todas las
-- rocas con el mismo mineral, la misma capa y el mismo desgaste son copias de la misma plantilla.
--
-- Memoria: solo hay UNA malla editable a la vez. En cuanto se termina se guarda como contenido fijo (Shared/Fijo) y se
-- suelta. Se guardan como mucho MAXIMO plantillas; al pasarse se van las que llevan más tiempo sin usarse. Si el
-- dispositivo no deja hacer mallas fijas, aquí no se guarda nada y las rocas siguen con el aspecto de MineralHD.
--
-- Las cuentas se reparten: PASO segundos por fotograma, de una en una y por orden de urgencia.
local AssetService = game:GetService("AssetService")

local Formas = require(script.Parent.FormasMineral)
local Fijo = require(script.Parent.Fijo)

local Esculpido = {}

local PASO = 0.002 -- s de cada fotograma que puede gastar en esculpir
local PAUSA = 0.15 -- s entre una malla y la siguiente: cada una le cuesta al motor un fotograma largo
local MAXIMO = 90 -- plantillas guardadas (una zona entera con sus cuatro desgastes son 20)
local GUARDA = 8 -- s sin usarse antes de poder soltar una plantilla
local FALLOS = 3 -- fallos seguidos a partir de los que se deja de intentar
local REPETIR = 20 -- s antes de volver a probar una que ha fallado
local ANCHO = 1.6 -- ancho de la figura en radios de la roca (Models.rock cuenta con ello para la altura)
local CASILLA = 0.16 -- lado de las casillas en las que se reparten los triángulos de un contorno (1 = ancho de la figura)

local WHITE = Color3.new(1, 1, 1)

export type Pieza = { molde: BasePart, centro: Vector3, talla: Vector3 }
type Casillas = { lista: { [number]: { number } }, low: Vector3, nx: number, ny: number, nz: number }
type Plantilla = { piezas: { Pieza }, luz: Color3, usada: number, triangulos: number, puntos: { Vector3 }?, casillas: Casillas? }

local listas: { [string]: Plantilla } = {}
type Pedido = { clave: string, prisa: number, turno: number, hacer: (string, number, number) -> any, id: string, nivel: number, etapa: number }
local cola: { Pedido } = {}
local enCola: { [string]: any } = {}
local fallidas: { [string]: number } = {}
local seguidos, apagado, turno = 0, false, 0
local cuenta = { hechas = 0, soltadas = 0, copias = 0, fallos = 0, peor = 0 }

------------------------------------------------------------------ MALLAS

local arranque = 0
local function respira()
	local gastado = os.clock() - arranque
	if gastado > PASO then
		cuenta.peor = math.max(cuenta.peor, gastado)
		task.wait()
		arranque = os.clock()
	end
end

-- Pieza de Roblox con esos triángulos (tres puntos seguidos cada uno). La malla se centra en su caja, que es como la
-- coloca Roblox: por eso se guarda dónde cae el centro.
local function pieza(puntos: { Vector3 }, colores: { Color3 }?): Pieza?
	if #puntos < 3 then
		return nil
	end
	local low, high = puntos[1], puntos[1]
	for _, p in puntos do
		low, high = low:Min(p), high:Max(p)
	end
	local centro, talla = (low + high) / 2, high - low
	respira()
	local editable = (AssetService :: any):CreateEditableMesh()
	if not editable then
		error("sin memoria para mallas")
	end
	local molde: BasePart
	local bien, fallo = pcall(function()
		local puestos, tintes = {}, {}
		local blanco = if colores then nil else editable:AddColor(WHITE, 1)
		local function punto(p: Vector3)
			local v = puestos[p]
			if not v then
				local q = p - centro
				v = { editable:AddVertex(q), editable:AddUV(Vector2.new(q.X + 0.5 + q.Z * 0.43, 0.5 - q.Y + q.Z * 0.38)) }
				puestos[p] = v
			end
			return v
		end
		local function tinte(i: number)
			if not colores then
				return blanco
			end
			local c = colores[i]
			local clave = math.floor(c.R * 63 + 0.5) * 4096 + math.floor(c.G * 63 + 0.5) * 64 + math.floor(c.B * 63 + 0.5)
			local id = tintes[clave]
			if not id then
				id = editable:AddColor(c, 1)
				tintes[clave] = id
			end
			return id
		end
		for i = 1, #puntos, 3 do
			local a, b, c = puntos[i], puntos[i + 1], puntos[i + 2]
			local normal = (b - a):Cross(c - a)
			if normal.Magnitude > 1e-8 then
				local va, vb, vc = punto(a), punto(b), punto(c)
				local cara = editable:AddTriangle(va[1], vb[1], vc[1])
				local n = editable:AddNormal(normal.Unit)
				editable:SetFaceNormals(cara, { n, n, n })
				editable:SetFaceColors(cara, { tinte(i), tinte(i + 1), tinte(i + 2) })
				editable:SetFaceUVs(cara, { va[2], vb[2], vc[2] })
			end
			if i % 48 == 1 then
				respira()
			end
		end
		local fijo = Fijo.contenido(editable)
		if not fijo then
			error("sin contenido fijo")
		end
		molde = (AssetService :: any):CreateMeshPartAsync(fijo, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	end)
	editable:Destroy()
	task.wait(PAUSA)
	arranque = os.clock() -- lo que haya esperado al motor no cuenta como gastado
	if not bien then
		error(fallo, 0)
	end
	molde.Anchored = true
	molde.CanCollide, molde.CanQuery, molde.CanTouch = false, false, false
	molde.CastShadow = false
	molde.Color = WHITE
	molde.Material = Enum.Material.SmoothPlastic
	return { molde = molde, centro = centro, talla = talla }
end

local function suelta(p: Plantilla)
	for _, x in p.piezas do
		x.molde:Destroy()
	end
	cuenta.soltadas += 1
end

-- Deja sitio para una más: se va la que lleva más tiempo sin usarse.
local function haceSitio()
	local n, vieja, cuando = 0, nil, os.clock() - GUARDA
	for clave, p in listas do
		n += 1
		if p.usada < cuando then
			vieja, cuando = clave, p.usada
		end
	end
	if n >= MAXIMO and vieja then
		suelta(listas[vieja])
		listas[vieja] = nil
	end
end

local function esculpe(id: string, nivel: number, etapa: number): Plantilla
	local f = Formas.hacer(id, nivel, etapa, respira)
	local cuerpo = pieza(f.cuerpo, f.color) -- nil en las que son solo luz (Shared/FormasSuerte)
	local piezas = {}
	if cuerpo then
		cuerpo.molde.Name = "Cuerpo"
		piezas[1] = cuerpo
	end
	local bien, brillo = pcall(pieza, f.brillo)
	if not bien then
		if cuerpo then
			cuerpo.molde:Destroy()
		end
		error(brillo, 0)
	end
	if brillo then
		brillo.molde.Name = "Brillo"
		brillo.molde.Color = f.luz
		brillo.molde.Material = Enum.Material.Neon
		table.insert(piezas, brillo)
	end
	local puntos = table.move(f.brillo, 1, #f.brillo, #f.cuerpo + 1, f.cuerpo) -- para señalarla (Esculpido.rayo)
	return { piezas = piezas, luz = f.luz, usada = os.clock(), triangulos = #puntos / 3, puntos = puntos }
end

local function esculpeTrozos(id: string): Plantilla
	local piezas, triangulos = {}, 0
	local bien, fallo = pcall(function()
		for i, t in Formas.trozos(id, respira) do
			local p = pieza(t.cuerpo, t.color) :: Pieza
			p.molde.Name = "Trozo"
			piezas[i] = p
			triangulos += #t.cuerpo / 3
		end
	end)
	if not bien then
		for _, p in piezas do
			p.molde:Destroy()
		end
		error(fallo, 0)
	end
	return { piezas = piezas, luz = WHITE, usada = os.clock(), triangulos = triangulos }
end

------------------------------------------------------------------ COLA

-- Turno de trabajo: saca la petición con más prisa (y, a igualdad, la más antigua).
local function siguiente()
	local mejor = nil
	for i, p in cola do
		local q = mejor and cola[mejor]
		if not q or p.prisa > q.prisa or p.prisa == q.prisa and p.turno < q.turno then
			mejor = i
		end
	end
	return if mejor then table.remove(cola, mejor) else nil
end

local trabajando = false
local function trabaja()
	if trabajando then
		return
	end
	trabajando = true
	task.spawn(function()
		task.wait()
		arranque = os.clock()
		while not apagado do
			local p = siguiente()
			if not p then
				break
			end
			haceSitio()
			local bien, hecha = pcall(p.hacer, p.id, p.nivel, p.etapa)
			enCola[p.clave] = nil
			if bien then
				listas[p.clave] = hecha
				hecha.usada = os.clock()
				cuenta.hechas += 1
				seguidos = 0
			else
				cuenta.fallos += 1
				seguidos += 1
				fallidas[p.clave] = os.clock() + REPETIR
				if seguidos >= FALLOS then
					apagado = true
					warn("[Minerales] sin mallas en este dispositivo: " .. tostring(hecha))
				end
			end
		end
		if apagado then
			table.clear(cola)
			table.clear(enCola)
		end
		trabajando = false
	end)
end

local function pide(clave: string, prisa: number, hacer: (string, number, number) -> any, id: string, nivel: number, etapa: number): boolean
	local lista = listas[clave]
	if lista then
		lista.usada = os.clock()
		return true
	end
	if apagado or (fallidas[clave] or 0) > os.clock() then
		return false
	end
	local ya = enCola[clave]
	if ya then
		ya.prisa = math.max(ya.prisa, prisa)
	else
		turno += 1
		ya = { clave = clave, prisa = prisa, turno = turno, hacer = hacer, id = id, nivel = nivel, etapa = etapa }
		enCola[clave] = ya
		table.insert(cola, ya)
		trabaja()
	end
	return false
end

------------------------------------------------------------------ PARA LAS ROCAS

local function clave(id: string, nivel: number, etapa: number): string
	return id .. "/" .. nivel .. "/" .. etapa
end

local function capa(nivel: any): number
	return math.clamp(math.floor(tonumber(nivel) or 1), 1, Formas.NIVELES)
end

-- ¿Sale este mineral esculpido en este dispositivo?
function Esculpido.tiene(id: any): boolean
	return not apagado and Formas.tiene(id)
end

-- Pide la figura de un mineral en una capa y con un desgaste (0 a 3). prisa: cuanto más alta, antes se hace.
-- Devuelve true si ya está.
function Esculpido.pedir(id: string, nivel: any, etapa: number, prisa: number?): boolean
	local n = capa(nivel)
	return pide(clave(id, n, etapa), prisa or 0, esculpe, id, n, etapa)
end

-- Los trozos en los que se rompe un mineral.
function Esculpido.pedirTrozos(id: string, prisa: number?): boolean
	return pide("trozos/" .. id, prisa or 0, esculpeTrozos, id, 0, 0)
end

-- Ancho de la figura de una roca, en studs, y alto que tiene entera.
function Esculpido.lado(radio: number): number
	return radio * ANCHO
end
function Esculpido.alto(radio: number): number
	return radio * ANCHO * Formas.ALTO
end

-- Copia lista para poner en el mundo, o nil si todavía no está hecha. base = sitio en el suelo, mirando con +Z al jugador.
function Esculpido.crear(id: string, nivel: any, etapa: number, base: CFrame, lado: number, sombra: boolean?): Model?
	local lista = listas[clave(id, capa(nivel), etapa)]
	if not lista then
		return nil
	end
	lista.usada = os.clock()
	local model = Instance.new("Model")
	model.Name = "MenaHD"
	local punta = 0
	for i, p in lista.piezas do
		punta = math.max(punta, p.centro.Y + p.talla.Y / 2)
		local copia = p.molde:Clone()
		copia.Size = p.talla * lado
		copia.CFrame = base * CFrame.new(p.centro * lado)
		copia.CastShadow = sombra == true and i == 1
		copia.Parent = model
	end
	model.WorldPivot = base
	model:SetAttribute("Esculpida", true)
	model:SetAttribute("Lado", lado)
	model:SetAttribute("Mineral", id)
	model:SetAttribute("Capa", capa(nivel))
	model:SetAttribute("Desgaste", etapa)
	model:SetAttribute("Punta", punta * lado) -- studs del suelo a lo más alto
	cuenta.copias += 1
	return model
end

------------------------------------------------------------------ CONTORNO
-- Para señalar una figura con el ratón o el dedo: ¿la toca este rayo? Se miran los mismos triángulos con los que se ha
-- dibujado, que su plantilla guarda, repartidos en casillas: solo hay que probar los de las casillas por las que pasa el
-- rayo. El reparto se hace en un fotograma tranquilo (Esculpido.alista) o, si no ha dado tiempo, al señalarla.
local function reparte(puntos: { Vector3 }): Casillas
	local low, high = puntos[1], puntos[1]
	for _, p in puntos do
		low, high = low:Min(p), high:Max(p)
	end
	local n = (high - low) / CASILLA
	local nx, ny, nz = math.floor(n.X) + 1, math.floor(n.Y) + 1, math.floor(n.Z) + 1
	local lista: { [number]: { number } } = {}
	for i = 1, #puntos, 3 do
		local a, b, c = puntos[i], puntos[i + 1], puntos[i + 2]
		local desde, hasta = (a:Min(b):Min(c) - low) / CASILLA, (a:Max(b):Max(c) - low) / CASILLA
		for x = math.floor(desde.X), math.floor(hasta.X) do
			for y = math.floor(desde.Y), math.floor(hasta.Y) do
				for z = math.floor(desde.Z), math.floor(hasta.Z) do
					local k = (z * ny + y) * nx + x
					local casilla = lista[k]
					if casilla then
						table.insert(casilla, i)
					else
						lista[k] = { i }
					end
				end
			end
		end
	end
	return { lista = lista, low = low, nx = nx, ny = ny, nz = nz }
end

local huerfana: { clave: string, puntos: { Vector3 }, casillas: Casillas }? = nil -- la de una figura cuya plantilla ya se ha ido
local function contorno(id: string, nivel: number, etapa: number): ({ Vector3 }, Casillas)
	local k = clave(id, nivel, etapa)
	local lista = listas[k]
	local puntos = lista and lista.puntos
	if lista and puntos then
		lista.casillas = lista.casillas or reparte(puntos)
		return puntos, lista.casillas :: Casillas
	end
	if not huerfana or huerfana.clave ~= k then
		local f = Formas.hacer(id, nivel, etapa)
		local todos = table.move(f.brillo, 1, #f.brillo, #f.cuerpo + 1, f.cuerpo)
		huerfana = { clave = k, puntos = todos, casillas = reparte(todos) }
	end
	return (huerfana :: any).puntos, (huerfana :: any).casillas
end

local function contornoDe(model: Model): ({ Vector3 }, Casillas)
	return contorno(model:GetAttribute("Mineral") :: string, model:GetAttribute("Capa") :: number, model:GetAttribute("Desgaste") :: number)
end

-- Deja listo el contorno de una figura hecha con Esculpido.crear, para que señalarla no cueste nada.
function Esculpido.alista(model: Model)
	contornoDe(model)
end

-- Tramo del rayo (en múltiplos de `hacia`) que cruza la caja de la figura con `margen` studs de más, o nil si no la cruza.
function Esculpido.cruza(model: Model, desde: Vector3, hacia: Vector3, margen: number?): (number?, number)
	local enter, leave = math.huge, -math.huge
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local o, d = part.CFrame:PointToObjectSpace(desde), part.CFrame:VectorToObjectSpace(hacia)
			local half = part.Size / 2 + Vector3.one * (margen or 0)
			local a, b = 0, math.huge
			for _, eje in { { o.X, d.X, half.X }, { o.Y, d.Y, half.Y }, { o.Z, d.Z, half.Z } } do
				if math.abs(eje[2]) < 1e-9 then
					if math.abs(eje[1]) > eje[3] then
						b = -1
					end
				else
					local p, q = (-eje[3] - eje[1]) / eje[2], (eje[3] - eje[1]) / eje[2]
					a, b = math.max(a, math.min(p, q)), math.min(b, math.max(p, q))
				end
			end
			if a <= b then
				enter, leave = math.min(enter, a), math.max(leave, b)
			end
		end
	end
	if enter > leave then
		return nil, 0
	end
	return enter, leave
end

-- Cómo avanza el rayo por un eje: hacia qué casilla, cada cuánto y cuándo cruza la primera raya.
local function avance(desde: number, hacia: number, low: number, casilla: number): (number, number, number)
	if math.abs(hacia) < 1e-9 then
		return 1, math.huge, math.huge
	end
	local paso = if hacia > 0 then 1 else -1
	return paso, CASILLA / math.abs(hacia), (low + (casilla + math.max(paso, 0)) * CASILLA - desde) / hacia
end

-- A qué distancia (en múltiplos de `hacia`) toca el rayo la figura puesta en el mundo, tal como se ve, o nil.
function Esculpido.rayo(model: Model, desde: Vector3, hacia: Vector3): number?
	local enter, leave = Esculpido.cruza(model, desde, hacia)
	if not enter then
		return nil
	end
	local puntos, c = contornoDe(model)
	local base, lado = model:GetPivot(), model:GetAttribute("Lado") :: number
	local o, d = base:PointToObjectSpace(desde) / lado, base:VectorToObjectSpace(hacia) / lado
	local lista, low, nx, ny, nz = c.lista, c.low, c.nx, c.ny, c.nz
	-- De casilla en casilla desde que entra en la caja.
	local entra = (o + d * enter - low) / CASILLA
	local x = math.clamp(math.floor(entra.X), 0, nx - 1)
	local y = math.clamp(math.floor(entra.Y), 0, ny - 1)
	local z = math.clamp(math.floor(entra.Z), 0, nz - 1)
	local pasoX, saltoX, sigueX = avance(o.X, d.X, low.X, x)
	local pasoY, saltoY, sigueY = avance(o.Y, d.Y, low.Y, y)
	local pasoZ, saltoZ, sigueZ = avance(o.Z, d.Z, low.Z, z)
	local mejor = math.huge
	while x >= 0 and x < nx and y >= 0 and y < ny and z >= 0 and z < nz do
		local casilla = lista[(z * ny + y) * nx + x]
		if casilla then
			for _, i in casilla do
				local a = puntos[i]
				local lado1, lado2 = puntos[i + 1] - a, puntos[i + 2] - a
				local h = d:Cross(lado2)
				local det = lado1:Dot(h)
				if det > 1e-9 then -- las caras de espaldas no se ven
					local s = o - a
					local u = s:Dot(h) / det
					if u >= 0 and u <= 1 then
						local q = s:Cross(lado1)
						local v = d:Dot(q) / det
						if v >= 0 and u + v <= 1 then
							local t = lado2:Dot(q) / det
							if t > 0 and t < mejor then
								mejor = t
							end
						end
					end
				end
			end
		end
		local sale = math.min(sigueX, sigueY, sigueZ)
		if mejor <= sale or sale > leave then
			break
		elseif sale == sigueX then
			x += pasoX
			sigueX += saltoX
		elseif sale == sigueY then
			y += pasoY
			sigueY += saltoY
		else
			z += pasoZ
			sigueZ += saltoZ
		end
	end
	return if mejor < math.huge then mejor else nil
end

------------------------------------------------------------------ AL ROMPERSE
-- Trozos sueltos ocupando el sitio de la roca que se rompe (los lanza RockWearDespiece), o nil si no están hechos.
local dado = Random.new()
function Esculpido.trozos(id: string, base: CFrame, lado: number, etapa: number, cuantos: number): Model?
	local lista = listas["trozos/" .. id]
	if not lista or #lista.piezas == 0 then
		return nil
	end
	lista.usada = os.clock()
	local model = Instance.new("Model")
	model.Name = "Trozos"
	local alto = lado * Formas.ALTO * (Formas.CORTE[etapa] or 1)
	for i = 1, cuantos do
		local p = lista.piezas[(i - 1) % #lista.piezas + 1]
		local k = lado * (if i <= 3 then 1 else 0.72 - 0.34 * (i / cuantos)) * dado:NextNumber(0.85, 1.15)
		local a, r = i * 2.4, lado * 0.3 * math.sqrt((i - 0.5) / cuantos)
		local copia = p.molde:Clone()
		copia.Size = p.talla * k
		copia.CFrame = base * CFrame.new(math.sin(a) * r, alto * (0.18 + 0.7 * ((i * 5) % cuantos) / cuantos), math.cos(a) * r) * CFrame.Angles(a, a * 1.7, a * 0.6)
		copia.Parent = model
	end
	return model
end

function Esculpido.libre(): boolean -- no queda nada por esculpir
	return #cola == 0 and not trabajando
end

-- Para las pruebas y para mirar la memoria en Play (atributos de workspace.RockWear).
function Esculpido.cuentas()
	local n, triangulos = 0, 0
	for _, p in listas do
		n += 1
		triangulos += p.triangulos
	end
	return { guardadas = n, triangulos = triangulos, esperando = #cola, apagado = apagado, hechas = cuenta.hechas, soltadas = cuenta.soltadas, copias = cuenta.copias, fallos = cuenta.fallos, peor = cuenta.peor }
end

return Esculpido
