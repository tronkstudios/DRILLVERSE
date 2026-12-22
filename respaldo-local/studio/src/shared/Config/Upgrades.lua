-- Mejoras del taladro actual. Se reinician al comprar un taladro nuevo.
-- coste(n) = max(precioTaladro, 20) * costPct * 1.15^n
return {
	Power    = { name = "Potencia",  costPct = 0.10, maxLevel = 20, perLevel = 0.10,  order = 1 },
	Speed    = { name = "Velocidad", costPct = 0.08, maxLevel = 20, perLevel = 0.10,  order = 2 },
	Backpack = { name = "Mochila",   costPct = 0.05, maxLevel = 20, perLevel = 10,    order = 3 },
	Luck     = { name = "Suerte",    costPct = 0.12, maxLevel = 20, perLevel = 0.004, order = 4 },
}
