-- Potencia y Velocidad son del taladro: se reinician al comprar uno nuevo.
-- keep = true: son tuyas y se conservan. Para que no se compren enteras con el primer taladro,
-- cada taladro deja subirlas perDrill niveles más (taladro 2: hasta 8; taladro 5: hasta 20).
-- coste(n) = max(precioTaladro, 20) * costPct * 1.15^n
return {
	Power    = { name = "Potencia",  costPct = 0.10, maxLevel = 20, perLevel = 0.10,  order = 1 },
	Speed    = { name = "Velocidad", costPct = 0.08, maxLevel = 20, perLevel = 0.10,  order = 2 },
	Backpack = { name = "Mochila",   costPct = 0.05, maxLevel = 20, perLevel = 10,    order = 3, keep = true, perDrill = 4 },
	Luck     = { name = "Suerte",    costPct = 0.12, maxLevel = 20, perLevel = 0.004, order = 4, keep = true, perDrill = 4 },
}
