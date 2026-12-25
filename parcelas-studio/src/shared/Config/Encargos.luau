-- Encargos de exploración (josemi, 25-12): cortos, opcionales, con el carácter de cada zona, y eliges uno.
--   * Cuatro por bioma: un paseo, un mineral, el truco de la zona y bajar de capa. Uno lleva al hangar.
--   * Se hacen una vez. Pagan solos: monedas de medio minuto largo de picar allí, tuercas y una pista.
--   * Ninguno abre zonas, pide enemigos, rachas o días, ni depende de otro. Si falta el sitio al que lleva, no sale.
-- Todo va por bioma (1 a 12, los de siempre) y con identificadores de texto, que son lo que se guarda: no cambiarlos.
-- Pasos: { que = "ir", a = "mirador" | "hito" | "hangar" }, { que = "mena", id, n }, { que = "truco", n },
--   { que = "hondo", n, capa } (rocas en esa capa o más abajo).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fields = require(script.Parent.Fields)
local Drills = require(script.Parent.Drills)
local hayExploracion, Exploracion = pcall(require, script.Parent:FindFirstChild("Exploracion")) -- lote 8: puede no estar

local Encargos = {}

-- { personaje que firma, truco = cuántos, hondo = { rocas, capa }, títulos y pistas }
local BIOMAS = {
	{ clave = "pradera", quien = "Azadon", truco = 3, hondo = { 5, 3 },
		paseo = { "El paseo del abuelo", "Detrás de la cascada se oye algo. ¿Vas a mirar?" },
		mena = { "Carbón para la lumbre", "El oro se esconde abajo. ¡Baja de capa!" },
		oficio = { "Caza la roca marcada", "Si ves un Bloque de la Suerte, ¡ábrelo!" },
		fondo = { "¿Qué hay debajo?", "Cuanto más bajas, mejores minerales salen." } },
	{ clave = "setas", quien = "Trufa", truco = 4, hondo = { 5, 3 },
		paseo = { "Saluda a la abuela", "Tras la cascada del bosque hay música bajita." },
		mena = { "Esporitas para el caldo", "El jade sale más en las capas hondas." },
		oficio = { "¡Que brotan!", "Donde caen esporas sale algo fácil de picar." },
		fondo = { "Raíces profundas", "Pasado el bosque huele a mar." } },
	{ clave = "playa", quien = "Percebe", truco = 3, hondo = { 6, 4 },
		paseo = { "El mar en una caracola", "La cascada de la playa guarda una botella." },
		mena = { "Aguamarinas a bordo", "La perla gigante duerme en el fondo." },
		oficio = { "Perlas de la marea", "Cuando sube la marea, mira la arena." },
		fondo = { "Bajo la arena", "En la cantera hay rocas que explotan. ¡Bum!" } },
	{ clave = "cantera", quien = "Barreno", truco = 3, hondo = { 6, 4 },
		paseo = { "El gigante te mira", "Tras la cascada duerme una broca muy vieja." },
		mena = { "Plata para mi broca", "Los diamantes están abajo. ¡Busca bien!" },
		oficio = { "¡Fuego en la mecha!", "Una roca con dinamita rompe a sus vecinas." },
		fondo = { "El pozo viejo", "Más allá hay una cueva que brilla sola." } },
	{ clave = "cristal", quien = "Lumi", truco = 12, hondo = { 6, 4 },
		paseo = { "Siete colores", "Tras la cascada, una piedra ronca flojito." },
		mena = { "Cuarzos que cantan", "El ópalo cambia de color en lo más hondo." },
		oficio = { "Justo en el punto", "La gema brillante de la roca hace triple daño." },
		fondo = { "Donde nace la luz", "En la mina vieja aún rueda una vagoneta." } },
	{ clave = "mina", quien = "Candil", truco = 2, hondo = { 7, 5 },
		paseo = { "La vagoneta que se perdió", "Alguien dejó su diario tras la cascada." },
		mena = { "Pirita, que no es oro", "El oro antiguo está en el fondo." },
		oficio = { "¡Al abordaje!", "La vagoneta siempre pasa por el mismo sitio." },
		fondo = { "Un farol abajo del todo", "Abrígate: lo siguiente es puro hielo." } },
	{ clave = "gruta", quien = "Nilo", truco = 8, hondo = { 7, 5 },
		paseo = { "Un mamut de verdad", "Tras la cascada helada hay dos ojitos." },
		mena = { "Topacios fríos", "Hay un corazón helado abajo del todo." },
		oficio = { "Rompe el hielo", "El mineral congelado vale la mitad más." },
		fondo = { "Más frío todavía", "Al otro lado hace calor. ¡Mucho calor!" } },
	{ clave = "volcan", quien = "Fragua", truco = 4, hondo = { 7, 5 },
		paseo = { "No despiertes al dragón", "Tras la cascada de lava alguien se baña." },
		mena = { "Rubíes recién hechos", "El corazón de lava late en el fondo." },
		oficio = { "¡Cógelo al vuelo!", "Lo que lanza el géiser se enfría pronto." },
		fondo = { "Cerca del fuego", "En el desierto picaban los faraones." } },
	{ clave = "desierto", quien = "Duna", truco = 4, hondo = { 7, 6 },
		paseo = { "¿Qué hora es?", "Algo dorado se esconde tras la cascada." },
		mena = { "Azul de faraón", "El ojo del faraón mira desde el fondo." },
		oficio = { "Pica en la tormenta", "Con la tormenta de arena todo vale el doble." },
		fondo = { "La cámara secreta", "Mira al cielo: hay islas esperándote." } },
	{ clave = "islas", quien = "Brisa", truco = 1, hondo = { 7, 6 },
		paseo = { "El globo que se escapó", "Desde el mirador se ve casi todo el mundo." },
		mena = { "Cuarzos de nube", "Una pluma de sol cayó en lo más hondo." },
		oficio = { "La roca gigante", "La roca gigante se rompe mejor con amigos." },
		fondo = { "Debajo de las nubes", "Hay robots viejos que quieren volver." } },
	{ clave = "chatarra", quien = "Chatarron", truco = 2, hondo = { 8, 6 },
		paseo = { "Un robot con flores", "Tras la cascada aún parpadea una luz." },
		mena = { "Piezas negras", "El chip cuántico está muy abajo." },
		oficio = { "Tres iguales", "Tres rocas iguales seguidas: premio triple." },
		fondo = { "La primera chatarra", "Después de mí solo queda la tormenta." } },
	{ clave = "cumbre", quien = "Voltio", truco = 3, hondo = { 8, 6 },
		paseo = { "La campana del trueno", "Tras la cascada los rayos se echan la siesta." },
		mena = { "Chispas de electrum", "El ojo del huracán está abajo, en calma." },
		oficio = { "Cargadas de rayos", "Donde cae un rayo queda energía." },
		fondo = { "El fondo de la cumbre", "¡Has llegado! Ahora, a por el mejor meca." } },
}

Encargos.LISTA = {}
Encargos.byId = {}
Encargos.QUIEN = {} -- bioma -> id del personaje que firma (Config/Quests)
local porBioma = {}

local function add(bioma, tipo, id, titulo, pista, pasos)
	local def = { id = id, bioma = bioma, tipo = tipo, titulo = titulo, pista = pista, pasos = pasos }
	table.insert(Encargos.LISTA, def)
	table.insert(porBioma[bioma], def)
	Encargos.byId[id] = def
end

for bioma, b in BIOMAS do
	porBioma[bioma] = {}
	Encargos.QUIEN[bioma] = b.quien
	add(bioma, "mena", b.clave .. "_mena", b.mena[1], b.mena[2], { { que = "mena", id = Fields[bioma].rocks[3].id, n = 3 } })
	add(bioma, "paseo", b.clave .. "_paseo", b.paseo[1], b.paseo[2], { { que = "ir", a = "mirador" }, { que = "ir", a = "hito" } })
	add(bioma, "oficio", b.clave .. "_oficio", b.oficio[1], b.oficio[2], { { que = "truco", n = b.truco } })
	if bioma == 1 then
		add(1, "hangar", "pradera_hangar", "Los mecas te esperan", "Ahorra monedas y el primer meca será tuyo.", { { que = "ir", a = "hangar" } })
	end
	add(bioma, "fondo", b.clave .. "_fondo", b.fondo[1], b.fondo[2], { { que = "hondo", n = b.hondo[1], capa = b.hondo[2] } })
end

function Encargos.deBioma(bioma: number)
	return porBioma[bioma] or {}
end

-- A dónde lleva un paso «ir»: { nombre, pista, pos, radio, ruta }, o nil si ese sitio no existe en el mapa.
Encargos.hangar = nil :: Vector3? -- en el cliente, lo que diga el servidor
function Encargos.destino(bioma: number, a: string)
	if a == "hangar" then
		local part = CollectionService:GetTagged("MecaCatalogo")[1]
		local pos = if part and part:IsA("BasePart") then part.Position else Encargos.hangar
		return if pos then { nombre = "el hangar", pos = pos, radio = 16 } else nil
	end
	if not hayExploracion or type(Exploracion) ~= "table" or not Exploracion.sitio then
		return nil
	end
	local ok, sitio = pcall(Exploracion.sitio, bioma, a)
	if not ok or type(sitio) ~= "table" or typeof(sitio.pos) ~= "Vector3" then
		return nil
	end
	-- Donde está de verdad: el mapa manda sobre lo previsto, y el servidor lo publica en ReplicatedStorage.Exploracion.
	local ficha = ReplicatedStorage:FindFirstChild("Exploracion")
	local cf = ficha and sitio.clave and ficha:GetAttribute(sitio.clave)
	if cf then
		sitio = table.clone(sitio)
		sitio.pos = cf.Position
	end
	return sitio
end

-- ¿Se puede hacer ahora mismo? Solo depende de que existan los sitios a los que manda.
function Encargos.posible(def): boolean
	for _, paso in def.pasos do
		if paso.que == "ir" and not Encargos.destino(def.bioma, paso.a) then
			return false
		end
	end
	return true
end

-- Los que enseña el tablón: el elegido y, después, los primeros sin hacer. Tres como mucho.
Encargos.A_LA_VISTA = 3
function Encargos.oferta(bioma: number, hechos, activo: string?)
	local out = {}
	local elegido = activo and Encargos.byId[activo]
	if elegido and elegido.bioma == bioma then
		table.insert(out, elegido)
	end
	for _, def in Encargos.deBioma(bioma) do
		if #out < Encargos.A_LA_VISTA and def.id ~= activo and not (hechos and hechos[def.id]) and Encargos.posible(def) then
			table.insert(out, def)
		end
	end
	return out
end

-- ¿Están hechos todos los del bioma? Los que no se pueden hacer (falta el sitio) no lo impiden.
function Encargos.completo(bioma: number, hechos): boolean
	local alguno = false
	for _, def in Encargos.deBioma(bioma) do
		if hechos[def.id] then
			alguno = true
		elseif Encargos.posible(def) then
			return false
		end
	end
	return alguno
end

-- Lo que cuenta un aviso de MissionService para un paso. info = { zone, ore, amount, fila }.
function Encargos.suma(def, paso, kind: string, info): number
	if info.zone ~= def.bioma then
		return 0 -- también las piedras de la plaza, que llegan con zona 0
	end
	local vale = (paso.que == "mena" and kind == "ore" and info.ore == paso.id)
		or (paso.que == "truco" and kind == "mechanic")
		or (paso.que == "hondo" and kind == "break" and (info.fila or 0) >= paso.capa)
	return if vale then info.amount or 1 else 0
end

-- Premio en monedas y tuercas. Las monedas son las de medio minuto largo de picar en esa zona; las del paseo,
-- menos, y las del fondo, más. Ninguno pasa del 6 % del segundo taladro que falta por comprar, ni el que más pesa:
-- el tope se reparte entre el peso mayor, así que las diferencias se mantienen también en las primeras zonas.
Encargos.TOPE = 0.06
local PESO = { paseo = 1, hangar = 1, mena = 1.25, oficio = 1.25, fondo = 1.5 }
local PESO_MAYOR = 1.5
function Encargos.premio(def): (number, number)
	local z = def.bioma
	local base = math.max(100 * Fields[z].requiredPower, 0.03 * Drills[math.min(z + 1, #Drills)].price)
	base = math.min(base, Encargos.TOPE / PESO_MAYOR * Drills[math.min(z + 2, #Drills)].price) * PESO[def.tipo]
	local step = 10 ^ math.max(math.floor(math.log10(base)) - 1, 0) -- dos cifras: 81, 820, 2500...
	return math.floor(base / step + 1e-6) * step, 4 + z
end
Encargos.VALES = 1 -- vales de geoda al completar los de un bioma, una vez

-- Lo que hay que hacer, en una frase para la ventana.
function Encargos.frase(def): string
	local paso = def.pasos[1]
	if paso.que == "mena" then
		return string.format("Consigue %d de %s", paso.n, paso.id)
	elseif paso.que == "truco" then
		return string.format("%s: %d", Fields[def.bioma].missions[3].text, paso.n)
	elseif paso.que == "hondo" then
		return string.format("Baja a la capa %d y pica %d rocas", paso.capa, paso.n)
	elseif paso.a == "hangar" then
		return "Visita el hangar de los mecas"
	end
	local hito = Encargos.destino(def.bioma, "hito")
	return "Ve al mirador y busca " .. (hito and hito.nombre or "su sitio escondido")
end

return Encargos
