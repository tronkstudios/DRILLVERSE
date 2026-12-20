-- Brainbots: robots de combate de cubos que se pilotan (te subes y el Brainbot pasa a ser tu
-- personaje). Diseño: docs/combate-robots/PROPUESTA.md (sección 5) e IMPLEMENTACION.md.
--
-- Nombres y diseños PROPIOS, con el humor absurdo del estilo brainrot (objeto + animal + nombre
-- que rima), pero sin copiar nombre, cara ni silueta de ningún personaje concreto. No añadas
-- personajes del meme tal cual: algunos están en pleitos de derechos de autor.
--
-- Todo lo que decide el juego (precios, mejoras, daño, modos) se lee de aquí en el SERVIDOR.
-- El cliente solo lo usa para pintar la tienda.
local Brainbots = {}

-- Multiplicador de potencia por rareza (como los robots mineros: nunca se quedan viejos porque
-- van ligados a la potencia de tu taladro).
Brainbots.RARITY = {
	C  = { name = "Común",      mult = 1.00, color = Color3.fromRGB(200, 205, 215) },
	PC = { name = "Poco común", mult = 1.15, color = Color3.fromRGB(110, 220, 120) },
	R  = { name = "Raro",       mult = 1.30, color = Color3.fromRGB(80, 170, 255) },
	E  = { name = "Épico",      mult = 1.50, color = Color3.fromRGB(190, 100, 255) },
	L  = { name = "Legendario", mult = 1.80, color = Color3.fromRGB(255, 190, 50) },
	M  = { name = "Mítico",     mult = 2.20, color = Color3.fromRGB(255, 90, 160) },
}

-- Cada nivel de mejora suma esto a la potencia (nivel 5 = x1,6).
Brainbots.LEVEL_BONUS = 0.12
Brainbots.MAX_LEVEL = 5

-- Coste de la mejora n (de 1 a MAX_LEVEL):
--   monedas   = precio * COIN_FRACTION * COIN_GROWTH^(n-1)   (redondeado a 2 cifras)
--   chatarra  = SCRAP_PER_LEVEL * n            (solo sale del PvE: no se compra)
--   minerales = MINERALS_PER_LEVEL * n de la zona del robot, sacados del almacén maestro
--   núcleo    = 1 en el último nivel (solo sale de élites y jefes)
-- Medido con py tools/economia/sim_pve.py (19-12-2026, 6 bajas/min): una hora de caza da unas
-- 770 de chatarra y un núcleo. Subir un Brainbot del 1 al 5 pide 450 de chatarra (unos 35 min de
-- caza) y monedas por 1,5 veces su precio (de 3 a 10 min de picar en su zona).
Brainbots.UPGRADE = {
	COIN_FRACTION = 0.15,
	COIN_GROWTH = 1.35,
	SCRAP_PER_LEVEL = 30,
	MINERALS_PER_LEVEL = 15,
	CORES_AT_MAX = 1,
}

-- Enganche con el almacén maestro de minerales (lo hace otro hilo: «la gran caja fuerte» a la que
-- los robots de mina llevan lo que pican). BrainbotService NO lo implementa: busca este módulo
-- junto a él (ServerScriptService.Services.<module>) y llama a estas funciones si existen:
--   count(player, data, zoneId) -> número de minerales de esa zona guardados
--   take(player, data, zoneId, amount) -> true si los ha sacado
-- Si el módulo no está o no tiene las funciones, las mejoras NO piden minerales (solo monedas,
-- chatarra y núcleo) y la tienda lo dice. Cambia los nombres aquí si el otro hilo usa otros.
Brainbots.ALMACEN = {
	module = "AlmacenService",
	count = "countZone",
	take = "takeZone",
}

-- Tres modos (botón MODO, tecla T o L1 del mando). Mismas lecturas que el combate a pie:
-- rápido gana a carga, guardia gana a rápido y fuerte gana a guardia.
--   dealt  daño que haces (x)        taken  daño que recibes (x)
--   speed  velocidad al andar (x)    reach  studs de alcance extra del golpe
Brainbots.MODE_ORDER = { "Choque", "Lejos", "Escudo" }
Brainbots.MODES = {
	Choque = { name = "Choque", icon = "fistBump", hint = "Pegas más fuerte de cerca", dealt = 1.25, taken = 1.0, speed = 1.0, reach = 0 },
	Lejos  = { name = "Lejos",  icon = "target",   hint = "Pegas desde más lejos",     dealt = 0.9,  taken = 1.0, speed = 0.85, reach = 6 },
	Escudo = { name = "Escudo", icon = "shield",   hint = "Aguantas casi todo",        dealt = 0.7,  taken = 0.4, speed = 0.6, reach = 0 },
}
Brainbots.MODE_COOLDOWN = 0.6 -- s entre cambios de modo

-- Piloto: no se puede subir con un mecha puesto ni en la vagoneta.
Brainbots.PILOT_COOLDOWN = 1.5 -- s entre subir y bajar
-- Bonus de los trofeos del álbum de bichos (Config/Pve): +2 % de daño contra esa especie.
Brainbots.TROPHY_BONUS = 0.02

-- Los 9 Brainbots. price = monedas (≈ 2-7 min de picar y vender en la zona donde se abre,
-- simulado en docs/combate-robots/sim_brainbots.py y tools/economia/sim_pve.py).
--   ability  especial (Combat.Abilities, tecla R o botón ESPECIAL)
--   mode     modo con el que empieza (su "modo estrella"; con "Todos" cambia los tres al doble de ritmo)
--   body/accent/eye colores del modelo (shared/BrainbotModels)
Brainbots.List = {
	{
		id = "Pumpum", name = "Pumpum Pistón", rarity = "C", zone = 2, price = 950,
		ability = "BB_Redoble", mode = "Choque",
		blurb = "Un pistón saltarín con mazo de madera. ¡Pum, pum, pum!",
		body = Color3.fromRGB(196, 140, 86), accent = Color3.fromRGB(255, 150, 40), eye = Color3.fromRGB(40, 40, 50),
	},
	{
		id = "Cangrejillo", name = "Cangrejo Martillejo", rarity = "C", zone = 3, price = 3900,
		ability = "BB_Tenaza", mode = "Escudo",
		blurb = "Cangrejo cuadrado con pinzas de martillo y ojos en antenas.",
		body = Color3.fromRGB(240, 110, 80), accent = Color3.fromRGB(255, 205, 90), eye = Color3.fromRGB(30, 30, 40),
	},
	{
		id = "Tostavuela", name = "Tostadora Voladora", rarity = "PC", zone = 4, price = 17000,
		ability = "BB_Tostadas", mode = "Lejos",
		blurb = "Una tostadora con alas de gaviota que dispara tostadas.",
		body = Color3.fromRGB(205, 210, 220), accent = Color3.fromRGB(230, 170, 90), eye = Color3.fromRGB(30, 30, 40),
	},
	{
		id = "Capibarra", name = "Capibarra de Hierro", rarity = "R", zone = 5, price = 46000,
		ability = "BB_Siesta", mode = "Escudo",
		blurb = "Tranquila, con una barra al hombro y una naranja en la cabeza.",
		body = Color3.fromRGB(160, 110, 70), accent = Color3.fromRGB(255, 150, 40), eye = Color3.fromRGB(30, 25, 20),
	},
	{
		id = "Brocodrilo", name = "Brocodrilo Barrenero", rarity = "R", zone = 6, price = 140000,
		ability = "BB_Barrena", mode = "Choque",
		blurb = "Cocodrilo con hocico de broca y casco de minero.",
		body = Color3.fromRGB(90, 170, 90), accent = Color3.fromRGB(255, 205, 60), eye = Color3.fromRGB(30, 40, 30),
	},
	{
		id = "Saxofante", name = "Saxofante Turbina", rarity = "E", zone = 7, price = 390000,
		ability = "BB_Jazz", mode = "Lejos",
		blurb = "Elefante con trompa de saxofón. Su solo de jazz empuja a todos.",
		body = Color3.fromRGB(150, 160, 190), accent = Color3.fromRGB(255, 200, 70), eye = Color3.fromRGB(30, 30, 50),
	},
	{
		id = "Pinguidrino", name = "Pingüino Taladrino", rarity = "E", zone = 8, price = 1700000,
		ability = "BB_Tobogan", mode = "Choque",
		blurb = "Pingüino con taladro en el pico. Patina y congela.",
		body = Color3.fromRGB(45, 55, 80), accent = Color3.fromRGB(120, 220, 255), eye = Color3.fromRGB(255, 255, 255),
	},
	{
		id = "Bobinon", name = "Gallo Bobinón Galáctico", rarity = "L", zone = 10, price = 17000000,
		ability = "BB_Quiquiriqui", mode = "Lejos",
		blurb = "Gallo-bobina con casco de astronauta. Su quiquiriquí da calambre.",
		body = Color3.fromRGB(245, 240, 230), accent = Color3.fromRGB(90, 210, 255), eye = Color3.fromRGB(30, 30, 40),
	},
	{
		id = "Pizzapulpo", name = "Pizzapulpo Supremo", rarity = "M", zone = 12, price = 77000000,
		ability = "BB_Pizza", mode = "Choque", allModes = true,
		blurb = "Pulpo con ocho brazos-cortapizzas y una pizza de capa.",
		body = Color3.fromRGB(200, 90, 190), accent = Color3.fromRGB(255, 200, 80), eye = Color3.fromRGB(30, 20, 40),
	},
}

-- Modo parcelas (20-12-2026): los precios de arriba salían de la economía de regiones y en parcelas
-- costaban de 0,8 a 4 min de picar. Ahora cada uno cuesta PRICE_MINUTES (según rareza) minutos de
-- picar y vender en la parcela donde se abre (Pve.MINING_COINS_PER_MIN_PARCELAS, del hilo de balance).
-- Siempre menos que el taladro que estás ahorrando allí (en la parcela z se compra el taladro z + 2)
-- y la escalera sube. Comprobado en tests/luau/qa_brainbots.luau y qa_pve_balance.luau.
Brainbots.PRICE_MINUTES = { C = 3, PC = 4, R = 5, E = 6, L = 8, M = 10 }
local Parcelas = require(script.Parent.Parcelas)
if Parcelas.ON then
	local perMin = require(script.Parent.Pve).MINING_COINS_PER_MIN_PARCELAS
	local function round2(n: number): number
		if n < 100 then
			return math.max(math.floor(n + 0.5), 1)
		end
		local p = 10 ^ (math.floor(math.log10(n)) - 1)
		return math.floor(n / p + 0.5) * p
	end
	for _, def in Brainbots.List do
		def.price = round2(Brainbots.PRICE_MINUTES[def.rarity] * perMin[def.zone])
	end
end

Brainbots.byId = {}
for index, def in Brainbots.List do
	def.order = index
	Brainbots.byId[def.id] = def
end

return Brainbots
