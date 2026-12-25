-- Exploración del mundo (josemi, 25-12): en cada bioma, un mirador, un hito fuera del camino y un secreto tras la
-- cascada. Aquí están los nombres, los sitios, las pistas y el camino desde la avenida. No mueve nada del mapa.
-- El progreso viaja en un texto de 12 cifras, una por bioma: 1 mirador + 2 hito + 4 secreto («700200000000»).
local Fields = require(script.Parent.Fields)

local Exploracion = {}
local V = Vector3.new

Exploracion.TIPOS = { "mirador", "hito", "secreto" }
Exploracion.BIT = { mirador = 1, hito = 2, secreto = 4 }
Exploracion.PREMIO = { mirador = 6, hito = 10, secreto = 16 } -- veces la fuerza que pide el bioma, una sola vez
Exploracion.ENTERO = 20 -- más esto al completar los tres
Exploracion.RADIO = { mirador = 9, hito = 15, secreto = 6.5 }

-- Mojón que marca cada desvío, al borde de la avenida.
local MOJON = {
	V(-18, 4, -359), V(18, 2, -344), V(-18, 4, -366), V(20, 1, -483), V(-18, -40, -887), V(18, -40, -882),
	V(-18, -40, -1302), V(15, -40, -1384), V(-18, 40, -1814), V(18, 40, -1766), V(-18, 40, -1824), V(18, 40, -1844),
}

-- Miradores, junto a la puerta de cada bioma: centro del tablero y lado de Z por el que baja la rampa. La torre la pone
-- ExploracionHitos, 9 studs sobre el suelo, solo si el mapa no trae ya la suya.
local MIRADOR = {
	{ V(-64, 15, -244), -1 }, { V(56, 19, -132), -1 }, { V(-60, 15, -654), -1 }, { V(62, 9, -566), 1 },
	{ V(-62, -31, -996), 1 }, { V(60, -27, -986), 1 }, { V(-28, -31, -1338), 1 }, { V(62, -31, -1314), 1 },
	{ V(-64, 49, -1734), 1 }, { V(56, 49, -1646), -1 }, { V(-42, 49, -1974), 1 }, { V(62, 49, -1974), -1 },
}

-- { nombre, frase al descubrirlo, pista para buscarlo }; el hito lleva además su sitio y la ruta a pie desde la avenida.
local SITIOS = {
	{
		mirador = { "Mirador del Prado", "Se ve hasta la playa", "Junto a la puerta de la pradera hay una rampa con buenas vistas" },
		hito = { "Piedras Cantarinas", "Cinco piedras, cinco notas", "Pasada la pradera, a la izquierda de la avenida, unas piedras cantan", V(-84, 8, -351), { V(-7, 4, -355) } },
		secreto = { "Nido de Pedruscos", "Tres pedruscos recién nacidos", "Detrás de la cascada de la pradera se oyen piedrecitas piar" },
	},
	{
		mirador = { "Mirador del Sombrero", "Un mar de sombreros", "Sube la rampa junto a la puerta del bosque y mira por encima de las setas" },
		hito = { "La Seta Abuela", "Lleva aquí más que nadie", "Frente a las piedras que cantan vive la abuela de todas las setas", V(76, 0, -350), { V(7, 3, -349) } },
		secreto = { "Baile de Esporas", "Bailan cuando nadie mira", "Tras la cascada del bosque hay música bajita y cinco sombreros bailando" },
	},
	{
		mirador = { "Mirador de las Olas", "Las olas vienen de siete en siete", "Desde la rampa de la playa se cuentan las olas" },
		hito = { "La Caracola Gigante", "Dentro suena el mar", "En la arena, antes de la playa, hay una caracola donde cabe el mar entero", V(-207, 1, -478), { V(-7, 4, -371), V(-49, 7, -371), V(-87, 8, -409), V(-87, 8, -423), V(-137, 8, -443) } },
		secreto = { "Botella con Mensaje", "«Sigue cavando», dice la nota", "La cascada de la playa guarda una botella que nadie ha abierto" },
	},
	{
		mirador = { "Mirador del Andamio", "Desde aquí parece pequeña", "Sube a la rampa de la cantera y busca la cara de piedra" },
		hito = { "El Gigante a Medias", "Un día tendrá el otro ojo", "Antes de la cantera, una cabeza enorme te sigue con un solo ojo", V(92, 1, -470), { V(7, 1, -481) } },
		secreto = { "La Primera Broca", "Con ella empezó todo", "Detrás de la cascada de la cantera duerme la broca más antigua" },
	},
	{
		mirador = { "Mirador de Destellos", "Brilla hasta lo más hondo", "Junto a la cueva de cristal hay una rampa para ver todos los destellos" },
		hito = { "El Cristal Arcoíris", "Una luz, siete colores", "Antes de la cueva, una subida lleva a un cristal que flota y reparte colores", V(-152, -28, -880), { V(-7, -39, -891), V(-59, -39, -839), V(-59, -39, -831), V(-65, -38, -831) } },
		secreto = { "La Geoda Dormida", "Se abre si no haces ruido", "Tras la cascada de cristal, una piedra redonda ronca flojito" },
	},
	{
		mirador = { "Mirador del Farolero", "Un farol por cada minero", "Sube a la rampa de la mina y mira hasta dónde llegan los faroles" },
		hito = { "La Vagoneta Perdida", "Sigue cargada hasta arriba", "Un farol encendido lejos de la vía señala una vagoneta que se perdió", V(86, -40, -846), { V(7, -39, -893), V(69, -39, -861) } },
		secreto = { "Diario del Minero", "«Hoy oí cantar a las piedras»", "Alguien dejó su diario tras la cascada de la mina, con la vela encendida" },
	},
	{
		mirador = { "Mirador de Escarcha", "El aire huele a nieve", "La rampa de la gruta es el mejor sitio para ver brillar el hielo" },
		hito = { "El Mamut de Hielo", "Saluda con la trompa", "Pasada la gruta, una trompa azul asoma entre la nieve", V(-124, -40, -1404), { V(-7, -39, -1307), V(-51, -40, -1307), V(-59, -40, -1295), V(-65, -40, -1295), V(-69, -40, -1345), V(-75, -40, -1373) } },
		secreto = { "El Iglú Diminuto", "Alguien te está mirando", "Detrás de la cascada helada hay una casita con dos ojos dentro" },
	},
	{
		mirador = { "Mirador de las Brasas", "Cuidado con las chispas", "Junto a la puerta del volcán hay una rampa para ver saltar las brasas" },
		hito = { "El Dragón Dormido", "No lo despiertes del todo", "Pasado el volcán, algo muy grande ronca con la cabeza fuera de la roca", V(54, -40, -1412), { V(7, -39, -1389), V(15, -40, -1389) } },
		secreto = { "Baño de Burbujas", "El pato no se quema", "Tras la cascada de lava alguien se está dando un baño" },
	},
	{
		mirador = { "Mirador de la Esfinge", "La arena no se acaba nunca", "Desde la rampa del desierto se ven las ruinas enteras" },
		hito = { "El Reloj de Sol", "Una piedra por cada bioma", "Pasado el desierto, un reloj de piedra recuerda dónde has estado", V(-104, 40, -1810), { V(-7, 41, -1819), V(-51, 40, -1819) } },
		secreto = { "El Gato de Oro", "Mueve la cola, pero es de oro", "Algo dorado se lava los bigotes tras la cascada de arena" },
	},
	{
		mirador = { "Mirador de las Nubes", "Las nubes quedan debajo", "Sube a la rampa de las islas y mira las nubes desde arriba" },
		hito = { "El Globo Perdido", "Lleva años soñando con volar", "Junto a la avenida de las islas hay un globo amarrado que quiere irse", V(46, 40, -1772), { V(7, 41, -1771) } },
		secreto = { "Nido de Nubes", "Chis, la estrella duerme", "En la última isla duerme una estrella sobre una cama de nube", u = -66 }, -- las islas no tienen cueva
	},
	{
		mirador = { "Mirador de Antenas", "Antenas hasta el horizonte", "La rampa de la chatarrería deja ver hasta la última antena" },
		hito = { "El Robot Jardinero", "Ahora es jardinero", "Más allá del reloj de sol, un robot viejo riega flores entre la chatarra", V(-172, 40, -1810), { V(-7, 41, -1819), V(-51, 40, -1819) } },
		secreto = { "El Taller Secreto", "Ya casi está terminado", "Tras la cascada de aceite, dos brazos trabajan sin descanso" },
	},
	{
		mirador = { "Mirador del Relámpago", "Cuenta hasta que suene el trueno", "Sube a la rampa de la cumbre y cuenta los relámpagos" },
		hito = { "Campana del Trueno", "Llama al trueno por su nombre", "Frente al reloj de sol cuelga una campana que llama al trueno", V(50, 40, -1850), { V(7, 41, -1849) } },
		secreto = { "Rayo Embotellado", "Todavía hace cosquillas", "Alguien guardó un rayo en un frasco, tras la cascada de chispas" },
	},
}

-- Si el mapa trae la pieza HitoExploracion de un sitio, manda la pieza. El hueco de detrás de la cascada está en u = -80.
local cache = {}
function Exploracion.sitio(bioma: number, tipo: string)
	local fila = SITIOS[bioma]
	local d = fila and fila[tipo]
	if not d then
		return nil
	end
	local key = tipo .. "_" .. bioma
	if not cache[key] then
		local field = Fields[bioma]
		local s = { clave = key, bioma = bioma, tipo = tipo, nombre = d[1], frase = d[2], pista = d[3], pos = d[4], ruta = d[5], radio = Exploracion.RADIO[tipo] }
		if tipo == "hito" then
			s.mojon = MOJON[bioma]
		elseif tipo == "mirador" then
			s.pos, s.lado = MIRADOR[bioma][1], MIRADOR[bioma][2]
			s.ruta = { s.pos + V(0, -9, 25 * s.lado) } -- el pie de la rampa
		else
			s.pos = field.center + V((d.u or -80) * (if field.entry == "E" then 1 else -1), 0, 0)
		end
		cache[key] = s
	end
	return cache[key]
end

-- Los 36, siempre la misma lista: solo para leer.
local todos = {}
for bioma = 1, #SITIOS do
	for _, tipo in Exploracion.TIPOS do
		table.insert(todos, Exploracion.sitio(bioma, tipo))
	end
end
function Exploracion.sitios(): { any }
	return todos
end

local function cifra(texto: any, bioma: number): number
	local n = type(texto) == "string" and tonumber(texto:sub(bioma, bioma)) or 0
	return if n <= 7 then n else 0
end
function Exploracion.tiene(texto: any, bioma: number, tipo: string): boolean
	return bit32.band(cifra(texto, bioma), Exploracion.BIT[tipo] or 0) ~= 0
end
-- Cuántos lleva en un bioma (de 3) o en todo el mundo (de 36).
function Exploracion.cuenta(texto: any, bioma: number?): number
	local total = 0
	for b = bioma or 1, bioma or #SITIOS do
		for _, tipo in Exploracion.TIPOS do
			total += if Exploracion.tiene(texto, b, tipo) then 1 else 0
		end
	end
	return total
end

-- Qué buscar después: lo que queda en este bioma, luego su pareja de región y luego los demás abiertos.
-- Nunca manda a un bioma cerrado; nil si ya está todo lo abierto.
function Exploracion.siguiente(texto: any, abierto: (number) -> boolean, aqui: number?)
	local orden = {}
	if aqui then
		orden = { aqui, if aqui % 2 == 1 then aqui + 1 else aqui - 1 }
	end
	for b = 1, #SITIOS do
		table.insert(orden, b)
	end
	for _, b in orden do
		if SITIOS[b] and abierto(b) then
			for _, tipo in Exploracion.TIPOS do
				if not Exploracion.tiene(texto, b, tipo) then
					return Exploracion.sitio(b, tipo)
				end
			end
		end
	end
	return nil
end

return Exploracion
