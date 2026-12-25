-- Eventos de picar: lo que pasa entre la broca y la roca, contado una sola vez para todos (solo cliente).
-- Los lanzan DrillController, DrillAnimator, RockWearController y DropsController. Los escuchan Sonido,
-- Efectos, Mecas, Robots y Tutorial sin tocar el taladro. Campos, tiempos y escala de celebración:
-- entregas/minerales-2512/contratos.md
--   impacto     la broca toca la roca, en el mismo fotograma    fractura  la roca pierde una etapa
--   rotura      la roca se rompe (lo dice el servidor)          recogida  llega una gema
--   recompensa  lo que ha dado la roca, ya guardado             hallazgo  un premio de los que sacan tarjeta
--
--   conectar(evento, fn)          -> función para desconectar
--   atender("sonido", { evento }) -> «de estos me ocupo yo»: deja de llamarse a su función de siempre
--   golpe(roca, posicion, normal, { fuente = "meca", mio = true }) -> para quien también pica
--   motor                         -> estado del taladro, al día en cada fotograma (solo lectura)
--
-- Nada de aquí decide premios ni daño: lo que se adelanta al servidor (vida, etapa, último golpe) es solo
-- para verlo y oírlo antes.
local Shared = script.Parent
local Fields = require(Shared.Config.Fields)
local Looks = require(Shared.MineralLooks)

local PicarEventos = {}

PicarEventos.NOMBRES = { "impacto", "fractura", "rotura", "recogida", "recompensa", "hallazgo" }

local SERIE = 1.5 -- s sin tocar una roca para volver a contar sus golpes desde uno
local MEMORIA = 2 -- s que se recuerda quién golpeó cada roca
local PREVISTO = 0.6 -- s que vale una previsión sin que el servidor la confirme

-- Rocas que no son un mineral más: { atributo, nombre, rareza si su mineral no está en Fields }.
local ESPECIALES = {
	{ "Lucky", "prisma", 5 },
	{ "Megaveta", "megaveta", 5 },
	{ "Giant", "gigante", 5 },
	{ "Pearl", "perla", 3 },
	{ "Charged", "cargada" },
	{ "Explosive", "dinamita" },
	{ "Mini", "mini" },
}

-- Lo que solo sabe el cliente (RockFeel): se enchufa al arrancar para no requerir controladores desde Shared.
local usa = {
	material = function(_roca: Instance): string
		return "stone"
	end,
	materialDe = function(_id: string): string
		return "stone"
	end,
	calor = function(): number
		return 0
	end,
	golpeada = function(_info: any) end, -- la roca acusa el golpe: RockWearController
	pintar = function(_info: any) end, -- temblor, chispas, sonido y número de un golpe que no es de la mano
}
function PicarEventos.usar(funciones: any)
	for nombre, fn in funciones do
		usa[nombre] = fn
	end
end

------------------------------------------------------------------ OYENTES
local oyentes: { [string]: { (any) -> () } } = {}
for _, nombre in PicarEventos.NOMBRES do
	oyentes[nombre] = {}
end
local atendidos: { [string]: { [string]: boolean } } = { sonido = {}, efectos = {} }
local avisados: { [any]: boolean } = {}

local function avisar(clave: any, texto: string)
	if not avisados[clave] then
		avisados[clave] = true
		warn("[PicarEventos] " .. texto)
	end
end

function PicarEventos.conectar(nombre: string, fn: (any) -> ()): () -> ()
	if not oyentes[nombre] then
		avisar(nombre, "no existe el evento «" .. tostring(nombre) .. "»")
		return function() end
	end
	-- La lista se copia al cambiarla: un oyente puede desconectarse mientras se reparte un evento.
	local lista = table.clone(oyentes[nombre])
	table.insert(lista, fn)
	oyentes[nombre] = lista
	local puesto = true
	return function()
		if puesto then
			puesto = false
			local queda = table.clone(oyentes[nombre])
			local i = table.find(queda, fn)
			if i then
				table.remove(queda, i)
			end
			oyentes[nombre] = queda
		end
	end
end

function PicarEventos.atender(quien: string, eventos: { string })
	local suyos = atendidos[quien]
	if not suyos then
		avisar(quien, "solo pueden atender «sonido» y «efectos», no «" .. tostring(quien) .. "»")
		return
	end
	for _, nombre in eventos do
		suyos[nombre] = true
	end
end

function PicarEventos.atendido(quien: string, nombre: string): boolean
	return atendidos[quien] ~= nil and atendidos[quien][nombre] == true
end

-- Cada oyente va en su hilo: si falla o se pone a esperar, el golpe sigue y se avisa una vez.
function PicarEventos.emitir(nombre: string, info: any)
	for _, fn in oyentes[nombre] or {} do
		local hilo = coroutine.create(fn)
		local bien, problema = coroutine.resume(hilo, info)
		if not bien then
			avisar(fn, "un oyente de «" .. nombre .. "» ha fallado: " .. tostring(problema))
		elseif coroutine.status(hilo) ~= "dead" then
			avisar(fn, "un oyente de «" .. nombre .. "» espera dentro del evento: que use task.spawn")
		end
	end
end

------------------------------------------------------------------ FICHAS
export type Mineral = { zona: number?, rareza: number, color: Color3, piedra: Color3 }

local zonas: { [string]: number } = {}
for id, field in Fields do
	for _, def in field.rocks do
		zonas[def.id] = id
	end
end

-- Tu última roca rota { posicion, nivel, at }: para situar los hallazgos que llegan sin sitio.
PicarEventos.ultimaRotura = nil :: any

local minerales: { [string]: Mineral } = {}
-- Zona, rareza y colores de un mineral por su nombre, como se ven en la roca.
function PicarEventos.mineral(id: any): Mineral
	local clave = tostring(id)
	local dato = minerales[clave]
	if not dato then
		local def = Looks.def(clave) or { id = clave, color = Color3.fromRGB(170, 176, 190) }
		dato = {
			zona = zonas[clave],
			rareza = math.clamp(Looks.tier(clave), 1, 5),
			color = Looks.color(def),
			piedra = (Looks.body(def)),
		}
		minerales[clave] = dato
	end
	return dato
end

-- Cuánto se celebra. grado: 1 a 6. intensidad: 0 a 1, para escalar cantidades y volumen sin escalones.
function PicarEventos.medir(info: any, grado: number?)
	info.grado = math.clamp(grado or info.rareza + (if info.misteriosa then 1 else 0), 1, 6)
	info.intensidad = math.clamp(0.15 * (info.rareza - 1) + 0.05 * (info.nivel - 1) + 0.15 * info.calor, 0, 1)
	return info
end

function PicarEventos.especial(roca: Instance): (string?, number?)
	for _, fila in ESPECIALES do
		if roca:GetAttribute(fila[1] :: string) then
			return fila[2] :: string, fila[3] :: number?
		end
	end
	return if roca:FindFirstChild("Mark") then "marcada" else nil, nil
end

local function numero(roca: Instance, nombre: string, falta: number): number
	local valor = roca:GetAttribute(nombre)
	return if type(valor) == "number" then valor else falta
end

-- Lo que se sabe de una roca, con los campos comunes de todos los eventos.
function PicarEventos.ficha(roca: BasePart): any
	local id = roca:GetAttribute("RockId")
	local mineral = PicarEventos.mineral(id)
	local especial, propia = PicarEventos.especial(roca)
	local sitio, color = roca:GetAttribute("SpawnPos"), roca:GetAttribute("OreColor")
	return PicarEventos.medir({
		mio = false,
		fuente = "otro",
		mineral = id,
		zona = roca:GetAttribute("FieldId") or mineral.zona,
		rareza = if mineral.zona then mineral.rareza else propia or mineral.rareza,
		nivel = math.clamp(numero(roca, "Fila", 1), 1, 6),
		material = usa.material(roca),
		color = if typeof(color) == "Color3" then color else mineral.color,
		piedra = roca.Color,
		posicion = roca.Position,
		roca = roca,
		especial = especial,
		misteriosa = roca:GetAttribute("Vein") == true,
		helada = numero(roca, "Ice", 0) > 0,
		suelo = if typeof(sitio) == "Vector3" then sitio.Y else roca.Position.Y - roca.Size.Y / 2,
		alto = numero(roca, "Height", roca.Size.Y),
		radio = numero(roca, "Radius", math.max(roca.Size.X, roca.Size.Z) / 2),
		privada = roca:GetAttribute("OwnerId") ~= nil,
		calor = usa.calor(),
	})
end

------------------------------------------------------------------ GOLPES
type Autor = { posicion: Vector3, at: number, mio: boolean, fuente: string, golpe: number, vida: number, info: any }
local autores: { [BasePart]: Autor } = {} -- último golpe conocido de cada roca

-- Vida que tendrá la roca después de este golpe. El servidor contesta más tarde y puede haber golpes en
-- camino que todavía no se ven en HP; se cuentan como mucho `enCamino`, por si rechaza alguno.
function PicarEventos.pronostico(previa: number?, hp: number, golpe: number, enCamino: number): number
	local base = if previa then math.min(previa, hp) else hp
	return math.max(base - golpe, hp - golpe * enCamino, 0)
end

-- Quién dio el último golpe a esta roca (o a la que está en ese punto): { mio, fuente, info } o nil.
function PicarEventos.autor(donde: any, plazo: number?): Autor?
	local ahora, limite = os.clock(), plazo or SERIE
	if typeof(donde) == "Instance" then
		local autor = autores[donde :: BasePart]
		return if autor and ahora - autor.at < limite then autor else nil
	end
	local mejor: Autor? = nil
	for _, autor in autores do
		if ahora - autor.at < limite and (autor.posicion - donde).Magnitude < 1 and (not mejor or autor.at > mejor.at) then
			mejor = autor
		end
	end
	return mejor
end

-- Prepara la ficha de un golpe sin anunciarlo todavía. datos:
--   mio, fuente        de quién es (si no se dice: otro)
--   potencia           vida que quita (sirve para saber cuánto queda); fuerza si ya la sabes (0,7 a 2)
--   debil              ha dado en el punto débil        enCamino  golpes que pueden estar sin confirmar
function PicarEventos.fichaGolpe(roca: BasePart, posicion: Vector3, normal: Vector3, datos: any): any
	local info = PicarEventos.ficha(roca)
	local ahora = os.clock()
	for otra, autor in autores do
		if ahora - autor.at > MEMORIA then
			autores[otra] = nil
		end
	end
	local antes = autores[roca]
	if antes and (ahora - antes.at > SERIE or antes.fuente ~= (datos.fuente or "otro")) then
		antes = nil
	end
	local maxima = math.max(numero(roca, "MaxHP", 1), 1e-6)
	local hp = numero(roca, "HP", maxima)
	local potencia = tonumber(datos.potencia) or 0
	local vida = hp
	-- Con hielo, el golpe se lo lleva la capa. La Megaveta baja con el tiempo que se pica entre todos, no con
	-- la potencia: de ninguna de las dos se adelanta nada.
	local previsible = not info.helada and info.especial ~= "megaveta"
	if previsible then
		local previa = if antes and ahora - antes.at < PREVISTO then antes.vida else nil
		vida = PicarEventos.pronostico(previa, hp, potencia, datos.enCamino or 1)
	end
	info.mio = datos.mio == true
	info.fuente = datos.fuente or "otro"
	info.posicion = posicion
	info.normal = if normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	info.mordisco = if info.especial == "megaveta" then 0 else math.clamp(potencia / maxima, 0, 1)
	info.fuerza = datos.fuerza or 0.7 + 1.3 * math.sqrt(info.mordisco)
	info.golpe = if antes then antes.golpe + 1 else 1
	info.primero = info.golpe == 1
	info.vida = math.clamp(vida / maxima, 0, 1)
	info.ultimo = potencia > 0 and previsible and vida <= 1e-3
	info.debil = datos.debil == true
	autores[roca] = {
		posicion = roca.Position, at = ahora, mio = info.mio, fuente = info.fuente, golpe = info.golpe, vida = vida, info = info,
	}
	return info
end

-- Anuncia un golpe ya preparado y, después, la etapa que baje con él.
function PicarEventos.impacto(info: any)
	PicarEventos.emitir("impacto", info)
	usa.golpeada(info)
end

-- Un golpe de quien no es el taladro de la mano (mecas y robots): lo prepara, lo pinta como los demás y lo anuncia.
function PicarEventos.golpe(roca: BasePart, posicion: Vector3, normal: Vector3, datos: any): any
	local info = PicarEventos.fichaGolpe(roca, posicion, normal, datos or {})
	usa.pintar(info)
	PicarEventos.impacto(info)
	return info
end

-- La roca baja a la etapa `etapa` (1 a 3). `posicion` = borde roto.
function PicarEventos.fichaFractura(roca: BasePart, etapa: number, posicion: Vector3): any
	local info = PicarEventos.ficha(roca)
	local autor = PicarEventos.autor(roca, 0.8)
	if autor then
		info.mio, info.fuente = autor.mio, autor.fuente
	end
	info.etapa = etapa
	info.posicion = posicion
	return info
end

-- La roca se ha roto. `servidor` = tercer valor de Remotes.RockBroken (nil si lo manda alguien que aún no lo
-- pone): { mineral, rareza, nivel, de, privada, misteriosa }.
function PicarEventos.fichaRotura(posicion: Vector3, color: Color3, servidor: any, autor: Autor?): any
	local previa = autor and autor.info
	if previa and previa.roca then
		autores[previa.roca] = nil -- ya está rota: nadie más la rompe
	end
	servidor = if type(servidor) == "table" then servidor else {}
	local id = servidor.mineral or (previa and previa.mineral)
	local mineral = PicarEventos.mineral(id or "")
	local info = {
		mio = autor ~= nil and autor.mio,
		fuente = if autor then autor.fuente elseif servidor.privada then "robot" else "otro",
		mineral = id,
		zona = mineral.zona or (previa and previa.zona),
		rareza = math.clamp((previa and previa.rareza) or tonumber(servidor.rareza) or mineral.rareza, 1, 5),
		nivel = math.clamp(tonumber(servidor.nivel) or (previa and previa.nivel) or 1, 1, 6),
		material = if previa and not previa.helada then previa.material else usa.materialDe(id or ""),
		color = if previa then previa.color elseif id then mineral.color else color,
		piedra = if previa then previa.piedra else mineral.piedra,
		posicion = posicion,
		roca = previa and previa.roca,
		especial = previa and previa.especial,
		misteriosa = servidor.misteriosa == true or (previa ~= nil and previa.misteriosa),
		helada = false,
		suelo = if previa then previa.suelo else posicion.Y - 2,
		alto = if previa then previa.alto else 4,
		radio = if previa then previa.radio else 3,
		privada = servidor.privada == true or (previa ~= nil and previa.privada),
		calor = usa.calor(),
		de = servidor.de,
		racha = 0,
		gemas = false,
	}
	if info.mio then
		PicarEventos.ultimaRotura = { posicion = posicion, nivel = info.nivel, at = os.clock() }
	end
	return PicarEventos.medir(info)
end

-- Eventos sin roca delante (recogida, recompensa y hallazgo): solo los campos comunes.
function PicarEventos.fichaMineral(id: any, datos: any): any
	local mineral = PicarEventos.mineral(id or "")
	local info = {
		mio = true,
		fuente = "mano",
		mineral = id,
		zona = mineral.zona,
		rareza = mineral.rareza,
		nivel = 1,
		material = usa.materialDe(tostring(id)),
		color = mineral.color,
		piedra = mineral.piedra,
		calor = usa.calor(),
	}
	for campo, valor in datos do
		info[campo] = valor
	end
	info.nivel = math.clamp(tonumber(info.nivel) or 1, 1, 6)
	return PicarEventos.medir(info, info.grado)
end

------------------------------------------------------------------ MOTOR
-- Lo escribe DrillAnimator en cada fotograma. Es siempre la misma tabla: se lee, no se copia.
PicarEventos.motor = {
	activo = false, -- la broca gira
	carga = 0, -- 0 en vacío, 1 apretando contra la roca
	giro = 0, -- velocidad real de la broca, de 0 a 1
	golpes = 0, -- golpes por segundo
	calor = 0, -- ritmo de rocas seguidas, de 0 a 1
	dureza = 0, -- lo dura que es la roca que se toca, de 0 a 1
	taladro = nil :: number?, -- id del taladro equipado
}

return PicarEventos
