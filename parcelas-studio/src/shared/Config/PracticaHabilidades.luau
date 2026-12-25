-- Habilidades de la sala de práctica (lote 12): en qué orden salen, qué se dice de cada una y cuánto cuestan. Lo que hace
-- cada una sigue en Config/Combat.Abilities. Solo monedas del juego: ni Robux ni ventana de compra de Roblox.
-- Regla del precio: la mitad, en redondo, de lo que cuesta el taladro de su escalón (el 3, 4, 5, 6 y 7 de Config/Drills). La primera es
-- gratis: todo el mundo tiene una que llevar.
local Habilidades = {}

Habilidades.GRATIS = "Quake"
Habilidades.LISTA = {
	{ id = "Quake", precio = 0, icono = "megavein", frase = "Golpea el suelo a tu alrededor" },
	{ id = "Charge", precio = 450, icono = "arrow", frase = "Embiste hacia delante" },
	{ id = "Whirl", precio = 5500, icono = "portal", frase = "Gira y pega tres veces" },
	{ id = "Chain", precio = 27000, icono = "power", frase = "Un rayo que salta de uno a otro" },
	{ id = "Laser", precio = 110000, icono = "speed", frase = "Atraviesa todo lo que tengas delante" },
	{ id = "Giga", precio = 400000, icono = "drill", frase = "La más fuerte: un taladro enorme" },
}
Habilidades.porId = {}
for orden, def in Habilidades.LISTA do
	def.orden = orden
	Habilidades.porId[def.id] = def
end

return Habilidades
