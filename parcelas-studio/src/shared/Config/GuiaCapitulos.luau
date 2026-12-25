-- Los capítulos de la guía de Bujía (josemi, 25-12: «enseña jugando, un paso cada vez desde la primera piedra y venta
-- hasta mejoras, viaje, cuevas, ayudantes, minas privadas y mecas; repetible y saltable»; «siempre meta, cantidad que
-- falta y acción posible»). Solo datos y reglas puras, sin pantalla ni servidor: se prueba sin Roblox. Lo mueve
-- Controllers/GuiaCapitulos; la tarjeta pinta el paso (GuideController) y la ventana Ayuda, la lista.
--
-- h (hechos) = lo que el servidor ha confirmado y lo que hay abierto en pantalla ahora mismo:
--   zona (parcela donde está, o nil), zonas (abiertas), monedas, con (monedas y lo que vale la mochila), mochila, cabe,
--   drill, mejoras (suma de niveles), taladroPrecio, abrir (qué falta para la parcela siguiente: Tutorial.parcela)
--   nivel, quedan, total (capa de la mina donde está), cueva (el suelo cae de verdad), capas (cuántas hay)      robots, trabajando, robotPrecio, porMinuto
--   minaPrivada, minaRobots, minaBotin (minaPrivada es nil si ese lote no está); minaEnviar, minaRecoger = lo que ponen
--   ahora sus botones, solo con su pestaña abierta
--   mecaNivel, mecaPrecio, mecaPuesto (lleva uno equipado), mecaMontado, mecaObra (nil si ese lote no está)
--   ventana = "Drills" | "Miners" | "Minas" | "MinaPrivada" | "Mecas" | otra | nil
--   Contadores que solo suben: picadas, ventas, bajadas, hondas (rocas desde la última bajada), robotVentas, minaViajes,
--   picadasMeca, abiertas[ventana]
-- b (base) = foto de h al empezar el capítulo. Todo se compara con ella: por eso se puede repetir.
--
-- Paso actual = el siguiente al ÚLTIMO cumplido, mirando desde el final: quien se adelanta no espera, y quien cierra
-- una ventana vuelve solo al paso de abrirla. Ningún paso puede quedarse atascado.
local NumberFormat = require(script.Parent.Parent.NumberFormat)

local GuiaCapitulos = {}

local function abierta(h, b, name: string): boolean
	return (h.abiertas[name] or 0) > (b.abiertas[name] or 0)
end
local function monedas(n: number): string
	return NumberFormat(math.floor(n)) .. (if math.floor(n) == 1 then " moneda" else " monedas")
end
-- «Te faltan 1.200 monedas», contando lo que vale la mochila.
local function faltan(h, precio: number): string
	local n = math.ceil(precio - (h.con or h.monedas or 0))
	if n <= 0 then
		return if (h.monedas or 0) >= precio then "¡Ya te llega!" else "¡Vende y te llega!"
	end
	return (if n == 1 then "Te falta " else "Te faltan ") .. monedas(n)
end
local function ahorro(h, precio: number?): (number?, string?)
	if not precio or precio <= 0 then
		return nil, nil
	end
	local con = math.min(h.con or h.monedas or 0, precio)
	return con / precio, NumberFormat(math.floor(con)) .. " / " .. NumberFormat(precio)
end

-- Parcela a la que mandar: la mejor abierta; si ya está en ella, la anterior.
function GuiaCapitulos.destino(h, b): number
	local best = math.max(h.zonas or 1, 1)
	return if best > 1 and b.zona == best then best - 1 else best
end

-- Empezó en la última capa: ahí el suelo aguanta y la fila vuelve a salir (MinaNiveles).
local function fondo(h, b): boolean
	return b.capas ~= nil and (b.nivel or 1) >= b.capas and h.nivel == b.nivel
end

-- Cada paso: listo(h, b); titulo, detalle (qué hacer o cuánto falta) y cuenta («8 / 22», va en la barra), texto o función;
-- progreso(h, b) de 0 a 1; foco (botón que late, por su atributo Tutorial); accion (lo que abre el botón de la tarjeta);
-- destino (sitio del mundo) y lugar (su nombre); linea (frase de Bujía al llegar al paso, en Config/Tutorial).
-- espera(h, b): va solo (un ayudante picando, un meca en obra): la tarjeta deja sitio a lo demás.
GuiaCapitulos.LISTA = {
	{
		id = "picar", basico = 1, icono = "drill", titulo = "PICA", frase = "Rompe rocas y guarda lo que sale.",
		pasos = {
			{
				id = "roca", titulo = "¡Pica aquí!", detalle = "[[PICAR]]", destino = "Roca", lugar = "Rocas", linea = "picar",
				listo = function(h, b) return h.picadas > b.picadas end,
			},
		},
		fin = "capPicar",
	},
	{
		id = "vender", basico = 2, icono = "sell", titulo = "VENDE", frase = "Cambia tus piedras por monedas.",
		pasos = {
			{
				id = "roca", titulo = "¡Pica una roca!", detalle = "Y luego la vendes", destino = "Roca", lugar = "Rocas", linea = "picar",
				listo = function(h) return h.mochila > 0 end,
			},
			{
				id = "vende", titulo = "¡Vende tus piedras!", detalle = "[[TOCA]] VENDER", foco = "viajeVender", destino = "Vender", lugar = "Vender", accion = "Sell", linea = "vende",
				cuenta = function(h) return h.mochila .. " / " .. h.cabe end,
				progreso = function(h) return h.mochila / math.max(h.cabe, 1) end,
				listo = function(h, b) return h.ventas > b.ventas end,
			},
		},
		fin = "capVender",
	},
	{
		id = "mejorar", basico = 3, icono = "up", titulo = "MEJORA", frase = "Un taladro mejor rompe antes.",
		pasos = {
			{
				id = "abre", titulo = "¡Mejora tu taladro!", foco = "drills", lugar = "Taladros", accion = "Drills", linea = "taladro",
				detalle = function(h) return if h.taladroPrecio then faltan(h, h.taladroPrecio) else "[[TOCA]] TALADROS" end, -- el botón ya dice dónde
				cuenta = function(h) return select(2, ahorro(h, h.taladroPrecio)) end,
				progreso = function(h) return (ahorro(h, h.taladroPrecio)) end,
				listo = function(h, b) return abierta(h, b, "Drills") or h.drill > b.drill or h.mejoras > b.mejoras end,
			},
		},
		fin = "capMejorar",
	},
	{
		id = "ayudantes", basico = 4, icono = "robot", titulo = "AYUDANTES", frase = "Pican y venden ellos solos.",
		falta = function() return "Primero, MEJORA" end,
		pasos = {
			{
				-- Sin ninguno trabajando, lo lleva la misma regla que la guía básica: ahorrar, comprar, ponerlo y verlo vender.
				id = "primero", robot = true, titulo = "¡Mira a tus ayudantes!", detalle = "[[TOCA]] ROBOTS", foco = "shopRobots", lugar = "Tienda de robots", accion = "Miners",
				listo = function(h, b) return b.trabajando > 0 or h.robotVentas > b.robotVentas end,
			},
			{
				id = "abre", titulo = "¡Mira lo que ganan!", detalle = "[[TOCA]] ROBOTS", foco = "shopRobots", lugar = "Tus ayudantes", accion = "Miners", linea = "ayudantes",
				listo = function(h, b) return b.trabajando == 0 or abierta(h, b, "Miners") end,
			},
			{
				id = "gana", titulo = "Tus ayudantes", lugar = "Tus ayudantes",
				detalle = function(h) return if (h.porMinuto or 0) >= 1 then "Ganan " .. monedas(h.porMinuto) .. " por minuto" else "Trabajan aunque no mires" end,
				listo = function(h, b) return b.trabajando == 0 or (abierta(h, b, "Miners") and h.ventana ~= "Miners") end,
			},
		},
		fin = "capAyudantes",
	},
	{
		id = "cuevas", clave = "cuevas", icono = "cueva", titulo = "CUEVAS POR CAPAS", frase = "Vacía la capa y el suelo se rompe.",
		puede = function(h) return h.zona ~= nil and h.nivel ~= nil end,
		falta = function() return "Entra en una parcela" end,
		pasos = {
			{
				id = "capa", lugar = "Rocas", linea = "cuevas",
				destino = function(h) return if h.zona then "Roca" else nil end,
				titulo = function(h, b) return if h.zona == nil then "¡Vuelve a la mina!" elseif fondo(h, b) then "¡Estás en el fondo!" else "¡Vacía la capa!" end,
				detalle = function(h, b)
					if h.zona == nil then
						return "[[TOCA]] PARCELAS"
					elseif fondo(h, b) then
						return "Aquí sale lo más valioso"
					end
					local n, cae = h.quedan or 0, h.cueva ~= false
					if n <= 0 then
						return if cae then "¡El suelo se rompe!" else "¡Sale otra capa!"
					end
					return if n == 1 then "¡Queda 1 roca!" else string.format("Quedan %d rocas para %s", n, if cae then "bajar" else "otra capa")
				end,
				foco = function(h) return if h.zona == nil then "viajeMinas" else nil end,
				accion = function(h) return if h.zona == nil then "Minas" else nil end,
				progreso = function(h) return if h.zona and (h.total or 0) > 0 then 1 - (h.quedan or 0) / h.total else nil end,
				cuenta = function(h) return if h.zona and (h.total or 0) > 0 then (h.total - (h.quedan or 0)) .. " / " .. h.total else nil end,
				listo = function(h, b) return h.bajadas > b.bajadas end,
			},
			{
				id = "hondo", destino = "Roca", lugar = "Rocas", linea = "cuevasHondo",
				titulo = function(h) return if (h.nivel or 1) > 1 then string.format("¡Capa %d! Pica aquí", h.nivel) else "¡Pica aquí!" end,
				detalle = "Más hondo, más valiosas",
				listo = function(h, b) return (h.bajadas > b.bajadas and h.hondas > 0) or (fondo(h, b) and h.picadas > b.picadas) end,
			},
		},
		fin = "capCuevas",
	},
	{
		id = "viaje", clave = "viaje", icono = "map", titulo = "VIAJA", frase = "Con PARCELAS llegas en un momento.",
		puede = function(h) return h.zonas > 1 and h.zona ~= nil and h.zona < h.zonas end,
		pide = function(h) return h.zonas > 1 or h.zona == nil end, -- desde Ayuda vale también con volver a la mina
		hecho = function(h) return h.zonas > 2 end,
		falta = function(h) return h.abrir or "Abre otra parcela" end,
		pasos = {
			{
				id = "abre", foco = "viajeMinas", lugar = "Parcelas", accion = "Minas", linea = "viaje",
				titulo = function(h) return if h.zonas > 1 then "¡Tienes otra parcela!" else "¡A la mina!" end,
				detalle = "[[TOCA]] PARCELAS",
				listo = function(h, b) return h.ventana == "Minas" or (h.zona ~= nil and h.zona ~= b.zona) end,
			},
			{
				id = "elige", titulo = "Elige la parcela", lugar = "Parcelas", detalle = "[[ELIGE]] la que brilla",
				foco = function(h, b) return "mina" .. GuiaCapitulos.destino(h, b) end,
				listo = function(h, b) return h.zona ~= nil and h.zona ~= b.zona end,
			},
		},
		fin = "capViaje",
	},
	{
		id = "minas", clave = "minas", icono = "minaPrivada", titulo = "MINA PRIVADA", frase = "Manda ayudantes y recoge su botín.",
		existe = function(h) return h.minaPrivada ~= nil end,
		puede = function(h) return h.minaPrivada == true and h.robots > 0 end,
		falta = function(h) return if h.robots == 0 then "Compra antes un ayudante" else "Aún no está abierta" end,
		pasos = {
			{
				id = "abre", titulo = "¡Tu mina privada!", linea = "minas", lugar = "Mina privada", destino = "minaPrivada", accion = "Miners",
				detalle = function(h) return if h.ventana == "Miners" then "[[ELIGE]] MI MINA" else "[[TOCA]] ROBOTS" end,
				foco = function(h) return if h.ventana == "Miners" then "minaPestana" else "shopRobots" end,
				listo = function(h) return h.ventana == "MinaPrivada" end,
			},
			{
				id = "envia", titulo = "Manda a un ayudante", lugar = "Mina privada", foco = "minaEnviar",
				detalle = function(h) return "[[ELIGE]] " .. (h.minaEnviar or "ENVIAR") end,
				listo = function(h, b) return (h.minaRobots or 0) > 0 or h.minaViajes > b.minaViajes end,
			},
			{
				id = "recoge", lugar = "Mina privada", linea = "minasRecoge", accion = "Miners",
				titulo = function(h) return if (h.minaBotin or 0) > 0 then "¡Recoge el botín!" else "Tu ayudante pica solo" end,
				detalle = function(h)
					if (h.minaBotin or 0) <= 0 then
						return "Luego recoges lo que saque"
					end
					return if h.ventana == "MinaPrivada" then "[[ELIGE]] " .. (h.minaRecoger or "RECOGER TODO") elseif h.ventana == "Miners" then "[[ELIGE]] MI MINA" else "[[TOCA]] ROBOTS"
				end,
				foco = function(h)
					if (h.minaBotin or 0) <= 0 then
						return nil
					end
					return if h.ventana == "MinaPrivada" then "minaRecoger" elseif h.ventana == "Miners" then "minaPestana" else "shopRobots"
				end,
				espera = function(h) return (h.minaBotin or 0) <= 0 end,
				listo = function(h, b) return h.minaViajes > b.minaViajes end,
			},
		},
		fin = "capMinas",
	},
	{
		id = "mecas", clave = "mecas", icono = "meca", titulo = "MECAS", frase = "Tu gran meta: ahorra y consigue uno.",
		existe = function(h) return h.mecaNivel ~= nil end,
		-- Sola, cuando ya se ha abierto otra parcela: antes, la meta es esa puerta, con sus capas y su taladro.
		puede = function(h) return h.zonas > 1 and h.mecaPrecio ~= nil and (h.robots > 0 or h.drill >= 3) end,
		pide = function() return true end,
		falta = function() return "Consigue antes un ayudante" end,
		pasos = {
			{
				id = "mira", foco = "mecas", destino = "hangar", lugar = "Hangar de mecas", accion = "Mecas", linea = "mecas",
				titulo = function(h) return if h.mecaPrecio then "¡Tu gran meta: un meca!" else "¡Mira tus mecas!" end,
				detalle = function(h) return if h.mecaPrecio then faltan(h, h.mecaPrecio) else "[[TOCA]] MECAS" end,
				cuenta = function(h) return select(2, ahorro(h, h.mecaPrecio)) end,
				progreso = function(h) return (ahorro(h, h.mecaPrecio)) end,
				listo = function(h, b) return abierta(h, b, "Mecas") end,
			},
			{
				id = "precio", titulo = "Ahorra para este", foco = "mecaPrecio", lugar = "Hangar de mecas",
				detalle = function(h) return if h.mecaPrecio then faltan(h, h.mecaPrecio) else "¡Ya los tienes todos!" end,
				cuenta = function(h) return select(2, ahorro(h, h.mecaPrecio)) end,
				progreso = function(h) return (ahorro(h, h.mecaPrecio)) end,
				listo = function(h, b) return abierta(h, b, "Mecas") and h.ventana ~= "Mecas" end,
			},
		},
		fin = "capMecas",
	},
	{
		id = "tuMeca", clave = "tuMeca", icono = "star", titulo = "TU PRIMER MECA", frase = "Cómpralo, súbete y pica con él.",
		existe = function(h) return h.mecaNivel ~= nil end,
		puede = function(h) return h.mecaNivel == 0 and h.mecaPrecio ~= nil and h.monedas >= h.mecaPrecio end,
		pide = function(h) return h.mecaNivel > 0 or (h.mecaPrecio ~= nil and h.monedas >= h.mecaPrecio) end,
		hecho = function(h) return h.mecaNivel > 1 end,
		falta = function(h) return if h.mecaPrecio then faltan(h, h.mecaPrecio) else "Muy pronto" end,
		pasos = {
			{
				id = "abre", titulo = "¡Te llega para un meca!", detalle = "[[TOCA]] MECAS", foco = "mecas", destino = "hangar", lugar = "Hangar de mecas", accion = "Mecas", linea = "tuMeca",
				listo = function(h) return h.ventana == "Mecas" end,
			},
			{
				id = "compra", titulo = "¡Compra tu meca!", lugar = "Hangar de mecas", accion = "Mecas",
				detalle = function(h) return if h.ventana == "Mecas" then "[[ELIGE]] COMPRAR" else "[[TOCA]] MECAS" end,
				foco = function(h) return if h.ventana == "Mecas" then "mecaComprar" else "mecas" end,
				listo = function(h, b) return h.mecaNivel > b.mecaNivel or h.mecaObra ~= nil or (b.mecaNivel > 0 and h.ventana == "Mecas") end,
			},
			{
				-- Al acabar la obra, el servidor lo deja equipado: solo falta subirse, con el botón MI MECA.
				id = "sube", lugar = "Tu meca", linea = "tuMecaSube",
				titulo = function(h) return if h.mecaObra ~= nil then "¡Están montando tu meca!" else "¡Súbete a tu meca!" end,
				detalle = function(h)
					return if h.mecaObra ~= nil then "Sale enseguida" elseif h.mecaPuesto then "[[SUBIR]]" elseif h.ventana == "Mecas" then "[[ELIGE]] EQUIPAR" else "[[TOCA]] MECAS"
				end,
				foco = function(h)
					return if h.mecaObra ~= nil then nil elseif h.mecaPuesto then "miMeca" elseif h.ventana == "Mecas" then "mecaEquipar" else "mecas"
				end,
				accion = function(h) return if h.mecaObra ~= nil or h.mecaPuesto then nil else "Mecas" end,
				espera = function(h) return h.mecaObra ~= nil end,
				listo = function(h, b) return h.mecaMontado ~= nil and (h.mecaNivel > b.mecaNivel or b.mecaNivel > 0) end,
			},
			{
				id = "pica", titulo = "¡Pica con tu meca!", detalle = "[[PICAR]]", destino = "Roca", lugar = "Rocas",
				listo = function(h, b) return h.mecaMontado ~= nil and h.picadasMeca > b.picadasMeca end,
			},
		},
		fin = "capTuMeca",
	},
}
GuiaCapitulos.BASICOS = 4 -- los cuatro primeros son la cadena de Bujía (BujiaGuia), que confirma el servidor

-- Dibujo de un capítulo; mientras el suyo no esté en Shared.Icons, el más parecido.
local PARECIDO = { cueva = "ore", minaPrivada = "mine", meca = "squad" }
function GuiaCapitulos.icono(capitulo): string
	local Icons = require(script.Parent.Parent.Icons)
	return if Icons.has(capitulo.icono) then capitulo.icono else PARECIDO[capitulo.icono] or "info"
end

GuiaCapitulos.POR_ID = {}
for i, capitulo in GuiaCapitulos.LISTA do
	capitulo.orden = i
	GuiaCapitulos.POR_ID[capitulo.id] = capitulo
end

-- Claves que guarda el servidor (GuiaService.VISTOS): una por capítulo que no es de la cadena de Bujía.
function GuiaCapitulos.claves(): { string }
	local out = {}
	for _, capitulo in GuiaCapitulos.LISTA do
		if capitulo.clave then
			table.insert(out, capitulo.clave)
		end
	end
	return out
end

-- Índice del paso que toca. #pasos + 1 = capítulo cumplido.
function GuiaCapitulos.paso(capitulo, h, b): number
	for i = #capitulo.pasos, 1, -1 do
		if capitulo.pasos[i].listo(h, b) then
			return i + 1
		end
	end
	return 1
end

local function valor(campo, h, b)
	if type(campo) == "function" then
		return campo(h, b)
	end
	return campo
end

-- El paso ya resuelto, listo para pintar. Los textos llevan [[TOCA]] y [[ELIGE]]: Controles.texto los dice según el control.
function GuiaCapitulos.vista(capitulo, index: number, h, b)
	local paso = capitulo.pasos[index]
	if not paso then
		return nil
	end
	local progreso = valor(paso.progreso, h, b)
	return {
		clave = "cap:" .. capitulo.id .. ":" .. paso.id, icono = GuiaCapitulos.icono(capitulo), robot = paso.robot == true,
		titulo = valor(paso.titulo, h, b), detalle = valor(paso.detalle, h, b), cuenta = valor(paso.cuenta, h, b),
		foco = valor(paso.foco, h, b), accion = valor(paso.accion, h, b), linea = valor(paso.linea, h, b),
		destino = valor(paso.destino, h, b), lugar = valor(paso.lugar, h, b),
		progreso = if type(progreso) == "number" then math.clamp(progreso, 0, 1) else nil,
		espera = paso.espera ~= nil and paso.espera(h, b) == true,
		numero = index, total = #capitulo.pasos,
	}
end

-- ¿Este capítulo tiene sentido en este juego? (los de otros lotes no salen hasta que su parte existe)
function GuiaCapitulos.existe(capitulo, h): boolean
	return capitulo.existe == nil or capitulo.existe(h) == true
end

-- ¿Se puede empezar a petición del jugador?
function GuiaCapitulos.puedePedir(capitulo, h): boolean
	if capitulo.basico then
		return true
	end
	return GuiaCapitulos.existe(capitulo, h) and (capitulo.pide or capitulo.puede)(h) == true
end

-- Cómo está un capítulo para la ventana Ayuda: "hecho", "marcha", "listo" o "cerrado" (con lo que falta).
--   curso = paso de la cadena de Bujía (1 a 4); 5 = guía básica terminada
--   vistos[clave] = ya contado; ahora = id en marcha (en la guía básica, el de su paso)
--   cadena = Bujía está enseñando lo básico: lo demás espera. Si la saltó, puede ver el capítulo que quiera.
function GuiaCapitulos.estado(capitulo, h, vistos, curso: number, ahora: string?, cadena: boolean?): (string, string?)
	if ahora == capitulo.id then
		return "marcha", nil
	end
	if capitulo.basico then
		if curso > capitulo.basico then
			return "hecho", nil
		elseif curso == capitulo.basico then
			return "listo", nil
		end
		return "cerrado", "Primero, " .. GuiaCapitulos.LISTA[capitulo.basico - 1].titulo
	end
	if cadena then
		return "cerrado", "Primero, " .. GuiaCapitulos.LISTA[math.clamp(curso, 1, GuiaCapitulos.BASICOS)].titulo
	elseif not GuiaCapitulos.puedePedir(capitulo, h) then
		return "cerrado", capitulo.falta(h)
	end
	return if vistos[capitulo.clave] then "hecho" else "listo", nil
end

-- El siguiente que sale solo: el primero sin contar que se puede hacer ahora. Los que ya sabe hacer (hecho) se apuntan
-- sin molestar: van en la segunda lista.
function GuiaCapitulos.siguiente(h, vistos): (any, { string })
	local sabidos = {}
	for _, capitulo in GuiaCapitulos.LISTA do
		if capitulo.clave and not vistos[capitulo.clave] and GuiaCapitulos.existe(capitulo, h) then
			if capitulo.hecho and capitulo.hecho(h) then
				table.insert(sabidos, capitulo.clave)
			elseif capitulo.puede(h) then
				return capitulo, sabidos
			end
		end
	end
	return nil, sabidos
end

return GuiaCapitulos
