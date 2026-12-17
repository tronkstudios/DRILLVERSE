-- IDs de Robux. Créalos en el Creator Dashboard (Monetización) y pega aquí los números.
-- Mientras valgan 0, los botones de Robux avisan de que falta configurar el ID.
--
-- NORMAS DE ROBLOX. Los vales de cápsula y las pociones de suerte cuentan como "objetos
-- aleatorios de pago": la máquina enseña siempre los % exactos y a los jugadores con
-- restricción (PolicyService.ArePaidRandomItemsRestricted) no se les ofrecen ni entregan.
-- Hay que marcarlo también en el cuestionario de Madurez de la experiencia.
-- No añadir nunca un producto que dé monedas: las tiradas con monedas pasarían a ser de pago.
local Products = {
	DevProducts = {
		MechaDorado = 0, -- 1 robot Mecha Dorado
		MineLevel = 0,   -- +1 nivel de mina
		MineSlot = 0,    -- +1 hueco extra de robot
		Tickets3 = 0,    -- 3 vales de cápsula (99 R$)
		Tickets10 = 0,   -- 10 vales de cápsula (279 R$)
		Tickets30 = 0,   -- 30 vales de cápsula (749 R$)
		Luck15 = 0,      -- poción de suerte, 15 minutos (79 R$)
		Luck60 = 0,      -- poción de suerte, 1 hora (199 R$)
		Starter = 0,     -- pack de inicio, una sola vez (99 R$): 10 vales + poción 15 min + robot épico fijo
	},
	GamePasses = {
		DoubleCoins = 0, -- x2 monedas para siempre
		Luck = 0,        -- suerte x1,5 para siempre (349 R$)
		TripleOpen = 0,  -- abrir 3 cápsulas de golpe (199 R$)
		AutoOpen = 0,    -- abrir cápsulas sin parar (149 R$)
		Vip = 0,         -- VIP: +2 huecos de robot, +1 vale diario y etiqueta (299 R$)
	},
	-- Suscripción (Creator Dashboard > Monetización > Suscripciones). Id tipo "EXP-123...".
	Subscriptions = {
		Club = "", -- Club del Taladro (4,99 $ al mes): vale diario extra, suerte x1,1 y skin mensual
	},
}

-- Lo que entrega cada producto de cápsulas (lo usa MonetizationService y lo enseña la tienda).
Products.GACHA = {
	Tickets3 = { tickets = 3, price = 99, random = true },
	Tickets10 = { tickets = 10, price = 279, random = true },
	Tickets30 = { tickets = 30, price = 749, random = true },
	Luck15 = { luckMinutes = 15, price = 79, random = true },
	Luck60 = { luckMinutes = 60, price = 199, random = true },
	-- El pack de inicio lleva vales, así que también es aleatorio de pago.
	Starter = { tickets = 10, luckMinutes = 15, robot = "Tractoron", price = 99, random = true, once = true },
}
Products.PASS_PRICES = { DoubleCoins = 0, Luck = 349, TripleOpen = 199, AutoOpen = 149, Vip = 299 }
Products.VIP_SLOTS = 2

return Products
