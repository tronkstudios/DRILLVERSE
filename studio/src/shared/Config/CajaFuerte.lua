-- Caja Fuerte: la gran reserva de minerales del jugador (idea de josemi, 19-12-2026: «los robots
-- recogen materiales y te los dejan en tu almacén maestro, una súper caja fuerte; tú accedes a ella
-- y desde ahí vendes, con un tutorial para que el jugador sepa»). Nombre y reglas: docs/regiones/PLAN.md §5.
--
-- Antes los robots pagaban monedas al romper cada roca. Ahora guardan los minerales aquí, con el
-- mismo valor (antes del multiplicador, como la mochila), y el jugador los vende junto a una puerta
-- de su Caja o en cualquier vendedor. Es UNA por jugador; cada campamento puede tener una puerta.
-- «Almacén» ya se llama donde se guardan los robots que no caben (data.stored): por eso otro nombre.
--
-- data.silo = { ores = { [mineral] = { n = unidades, coins = valor total } }, count, sold, tuto }
--   (el campo `silo` es el que proponía el hilo de combate: una sola reserva para todo)
--   tuto = paso del tutorial hecho (0 a #TUTORIAL). Al acabar se marca también regions.tips.vault.
-- Dónde está cada puerta lo pone el mapa (CajaFuerteService.bindDoor). Nada aquí depende del mapa.
local CajaFuerte = {}

CajaFuerte.ENABLED = true
CajaFuerte.NAME = "Caja Fuerte"
-- Capacidad en valor (monedas antes del multiplicador): MINUTES minutos de lo que pican tus robots,
-- y nunca menos de MIN_COINS x (1 + nivel de mina). Llena, los robots no guardan más hasta vender:
-- no se pierde nada de lo guardado.
CajaFuerte.MINUTES = 30
CajaFuerte.MIN_COINS = 500
CajaFuerte.REACH = 18 -- studs desde una puerta de la Caja (o un vendedor) a los que se puede vender
CajaFuerte.FULL_NOTICE = 60 -- segundos entre avisos de «Caja llena»
CajaFuerte.KEEP_ON_REBIRTH = true -- PLAN §9: al renacer la Caja se conserva (ver docs/minas-interiores/IMPLEMENTACION.md §7)

-- Tutorial (PLAN §5.3 y patrón «contextual» de la nota «Tutorial Step Design Patterns - Teach by
-- Doing»): cada paso empieza cuando pasa algo de verdad y lo cierra el servidor, sin «Siguiente».
-- Balbuceo y texto corto (decisión 6 de josemi). {palabra} sale en dorado.
--   done = qué lo termina: "now" (al momento), "arrive" (llegar a la Caja), "sell" (vender desde
--   la Caja), "map" (abrir el mapa o pasan 10 s; lo avisa el cliente, no da premio)
CajaFuerte.TUTORIAL = {
	{ who = "Bujía", lines = { { "¡Bip, bip! ¡Tu robot ha guardado minerales!", "alegre" } }, done = "now", icon = "vaultOres" },
	{ who = "Bujía", lines = { { "Están en la {Caja Fuerte}. ¡Ven!", "pensar" } }, done = "arrive",
		goal = "Ve a tu Caja Fuerte", hint = "Toca «Llévame» si está lejos", target = "caja" },
	{ who = "", lines = {}, done = "now" }, -- la puerta se abre sola al llegar (efecto del cliente)
	{ who = "Don Bellota", lines = { { "¡Eso lo compro yo!", "alegre" } }, done = "sell",
		goal = "Toca VENDER TODO", hint = "Cobras todo lo que guardaron tus robots", target = "venderTodo" },
	{ who = "Bujía", lines = { { "Pon más robots en más minas.", "pensar" } }, done = "map", target = "mapa" },
	{ who = "Bujía", lines = { { "Y {VENDER} te trae aquí.", "alegre" } }, done = "now", target = "vender" },
}

-- Capacidad de una partida. robotRate = monedas por segundo de los robots, sin multiplicador.
function CajaFuerte.capacity(robotRate, mineLevel)
	local floor = CajaFuerte.MIN_COINS * (1 + math.max(tonumber(mineLevel) or 0, 0))
	return math.max(floor, math.floor((tonumber(robotRate) or 0) * CajaFuerte.MINUTES * 60))
end

function CajaFuerte.state(data)
	local v = data.silo
	if type(v) ~= "table" then
		v = {}
		data.silo = v
	end
	for key, value in { count = 0, sold = 0, tuto = 0 } do
		if type(v[key]) ~= "number" or v[key] ~= v[key] or v[key] < 0 then
			v[key] = value
		end
	end
	if type(v.ores) ~= "table" then
		v.ores = {}
	end
	return v
end

-- Valor guardado (sin multiplicador) y unidades. Ignora entradas dañadas.
function CajaFuerte.total(data)
	local v = type(data.silo) == "table" and data.silo
	local coins, units = 0, 0
	for _, entry in v and type(v.ores) == "table" and v.ores or {} do
		local c, n = type(entry) == "table" and entry.coins, type(entry) == "table" and entry.n
		if type(c) == "number" and c == c and c >= 0 and c < math.huge and type(n) == "number" and n == n and n >= 0 then
			coins += c
			units += n
		end
	end
	return coins, units
end

return CajaFuerte
