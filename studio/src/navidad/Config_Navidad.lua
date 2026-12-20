-- Evento de Navidad: fechas, rocas, misión de copos y premios.
-- ENCENDER / APAGAR: atributo "Modo" del script ServerScriptService.Navidad:
--   "auto" = según las fechas de aquí,  "on" = siempre,  "off" = nunca.
-- Con el juego publicado manda, si existe, la clave "navidad_modo" de Configs (sin reiniciar servidores).
-- Al apagarlo, mapa, robots, rocas e interfaz vuelven a estar como siempre.
-- Todo es gratis y se gana jugando: aquí no se vende nada.
local Navidad = {}

Navidad.EDITION = "2026" -- cámbiala cada año: los copos empiezan de cero y lo ganado se conserva
Navidad.START = DateTime.fromUniversalTime(2026, 12, 16).UnixTimestamp
Navidad.FINISH = DateTime.fromUniversalTime(2027, 1, 7).UnixTimestamp -- 00:00 UTC
Navidad.FINISH_TEXT = "6 de enero"

-- Rocas de Navidad (con nieve y regalos).
-- 19-12-2026 (josemi: «salen muchísimas»): antes 1 de cada 12 rocas (1 de cada 6 en la cantera) con
-- 3 copos (1 en la cantera). Ahora salen menos y cada una da más copos: la misión de copos va al
-- mismo ritmo (unos 35 copos cada 100 rocas en las zonas y 28 en la cantera, como antes).
Navidad.ROCK_CHANCE = 1 / 30   -- parte de las rocas de las zonas
Navidad.QUARRY_CHANCE = 1 / 12 -- en la cantera de bienvenida, junto a la aparición
Navidad.ROCK_FLAKES = 7
Navidad.QUARRY_FLAKES = 2      -- vuelven a salir en 3 s: dan menos
Navidad.ROCK_COINS = 6         -- monedas = potencia de la zona x esto
Navidad.ROCKS_PER_FLAKE = 8    -- sin depender de la suerte: 1 copo cada tantas rocas normales

-- Misión: premios fijos al llegar a tantos copos. Se entregan solos, no hay que cobrarlos.
Navidad.REWARDS = {
	{ flakes = 15, icon = "🎅", text = "Gorro de Navidad", hat = true },
	{ flakes = 50, icon = "🔩", text = "20 tuercas", tuercas = 20 },
	{ flakes = 120, icon = "🎁", text = "1 vale de cápsula", tickets = 1 },
	{ flakes = 250, icon = "❄", text = "Estela de copos", trail = true },
}

Navidad.SNOW = Color3.fromRGB(224, 234, 246)

-- Cuánta nieve cuaja en cada zona (0 = nada, 1 = como en la plaza). Cada bioma conserva su paleta:
-- la playa sigue siendo arena y el volcán, lava. Lo que no sale aquí (plaza, valle, montañas) va a 1.
Navidad.SNOW_BY_ZONE = {
	["Bosque"] = 0.08, -- la región 1 entera: la Pradera se ve verde y las Setas, violetas (solo escarcha)
	["Plaza"] = 0.3, -- modo parcelas: la plaza y el campo, verdes con escarcha (josemi: «no tanta nieve»)
	["Superficie"] = 0.3,
	["Pradera Pedrusca"] = 0.45, -- hierba con escarcha: se ve verde
	["Bosque de Setas"] = 0.3,
	["Playa de Coral"] = 0,
	["Cantera Vieja"] = 0.35,
	["Cueva de Cristal"] = 0,
	["Mina Abandonada"] = 0,
	["Gruta Helada"] = 1,
	["Volcán Burbujeante"] = 0,
	["Desierto de Ruinas"] = 0,
	["Islas Flotantes"] = 0.3,
	["Chatarrería de Robots"] = 0.2,
	["Cumbre de la Tormenta"] = 0.8,
}
Navidad.RED = Color3.fromRGB(206, 44, 52)
Navidad.GREEN = Color3.fromRGB(44, 122, 72)
Navidad.GOLD = Color3.fromRGB(255, 206, 84)
Navidad.LIGHTS = { Color3.fromRGB(255, 92, 86), Color3.fromRGB(255, 210, 90), Color3.fromRGB(96, 226, 130), Color3.fromRGB(96, 180, 255) }

return Navidad
