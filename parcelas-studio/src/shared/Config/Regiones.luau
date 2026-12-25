-- Las seis regiones grandes (josemi, 25-12: «6-8 regiones grandes con hitos internos, sin borrar zonas ni IDs de
-- guardados anteriores, aprovechad biomas como subzonas»). No cambia ninguna zona: solo agrupa las doce de siempre,
-- de dos en dos, que ya comparten su tramo de valle. data.zones sigue siendo el número de la última abierta.
--
-- Aquí está también lo que hace falta para abrir la zona siguiente (josemi, 25-12: «cero capas superadas permiten
-- pasar a Setas con taladro 3»): la anterior abierta, su taladro y las seis capas de la anterior. Las capas las cuenta
-- cada jugador (data.capas["<zona>"], de 0 a 6 con decimales; las apunta MinaNiveles). Lo ya abierto no se cierra.
-- Sirve igual para la partida (servidor) y para el estado del cliente: los dos llevan zones, drill, upgrades y capas.
local Regiones = {}

Regiones.CAPAS = 6 -- las de Config/Niveles

Regiones.LISTA = {
	{ id = 1, nombre = "Valle Verde", zonas = { 1, 2 } }, -- Pradera Pedrusca y Bosque de Setas
	{ id = 2, nombre = "Costa de la Cantera", zonas = { 3, 4 } }, -- Playa de Coral y Cantera Vieja
	{ id = 3, nombre = "Hondo de Cristal", zonas = { 5, 6 } }, -- Cueva de Cristal y Mina Abandonada
	{ id = 4, nombre = "Hielo y Fuego", zonas = { 7, 8 } }, -- Gruta Helada y Volcán Burbujeante
	{ id = 5, nombre = "Ruinas del Cielo", zonas = { 9, 10 } }, -- Desierto de Ruinas e Islas Flotantes
	{ id = 6, nombre = "Tormenta de Hierro", zonas = { 11, 12 } }, -- Chatarrería de Robots y Cumbre de la Tormenta
}

function Regiones.de(zona: number)
	return Regiones.LISTA[math.clamp(math.ceil(zona / 2), 1, #Regiones.LISTA)]
end

-- ¿Abrir esta zona es pasar de región? (la 3, la 5, la 7...)
function Regiones.frontera(zona: number): boolean
	return zona > 1 and Regiones.de(zona).zonas[1] == zona
end

------------------------------------------------------------------ CAPAS DE CADA JUGADOR
-- Capas que lleva en una zona, de 0 a CAPAS. Las de antes de la última abierta cuentan como hechas.
function Regiones.capas(data, zona: number): number
	if (tonumber(data.zones) or 1) > zona then
		return Regiones.CAPAS
	end
	local capas = data.capas
	return math.clamp(tonumber(type(capas) == "table" and capas[tostring(zona)] or 0) or 0, 0, Regiones.CAPAS)
end

-- Suma capas a la partida. Devuelve las que llevaba y las que lleva. 5,999999 es 6 en el texto y en la puerta.
function Regiones.sumar(data, zona: number, cuanto: number): (number, number)
	local antes = Regiones.capas(data, zona)
	local ahora = math.min(antes + math.max(cuanto, 0), Regiones.CAPAS)
	local entero = math.round(ahora)
	if math.abs(ahora - entero) < 1e-3 then
		ahora = entero
	end
	if type(data.capas) ~= "table" then
		data.capas = {}
	end
	data.capas[tostring(zona)] = ahora
	return antes, ahora
end

------------------------------------------------------------------ QUÉ FALTA PARA ABRIR UNA ZONA
-- nil = nada; "zona" (hay que abrir antes otra), "capas" o "taladro".
function Regiones.falta(data, zona: number): string?
	local abiertas = tonumber(data.zones) or 1
	if abiertas >= zona then
		return nil
	elseif abiertas < zona - 1 then
		return "zona"
	elseif Regiones.capas(data, zona - 1) < Regiones.CAPAS then
		return "capas"
	end
	local Fields = require(script.Parent.Fields)
	-- Formulas requiere este módulo: se busca al usarla, no al cargar.
	local Formulas = require(script.Parent.Parent.Formulas)
	return if Fields[zona] and Formulas.basePower(data) < Fields[zona].requiredPower then "taladro" else nil
end

-- La misma respuesta con palabras: «Pica 4 capas más de Pradera Pedrusca (2 de 6)».
function Regiones.texto(data, zona: number): string?
	local que = Regiones.falta(data, zona)
	local Fields = require(script.Parent.Fields)
	if que == "zona" then
		return "Abre antes " .. Fields[(tonumber(data.zones) or 1) + 1].name
	elseif que == "capas" then
		local llevas = Regiones.capas(data, zona - 1)
		local faltan = math.ceil(Regiones.CAPAS - llevas)
		return string.format("Pica %d %s más de %s (%d de %d)", faltan, if faltan == 1 then "capa" else "capas", Fields[zona - 1].name, math.floor(llevas), Regiones.CAPAS)
	elseif que == "taladro" then
		return require(script.Parent.Parcelas).lockText(Fields[zona].requiredPower)
	end
	return nil
end

-- Cartel de la puerta de una mina: «6 capas y Taladro eléctrico».
function Regiones.cartel(zona: number): string
	local pide = require(script.Parent.Parcelas).lockText(require(script.Parent.Fields)[zona].requiredPower)
	local taladro = string.gsub(pide, "^Necesitas %a+ ", "")
	return string.format("%d capas y %s", Regiones.CAPAS, taladro)
end

return Regiones
