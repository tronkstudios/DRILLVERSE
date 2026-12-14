-- Campos de minería del mapa (estilo "campos" alrededor de una plaza central).
-- angle = dónde está el campo alrededor de la plaza (grados).
-- Regla de equilibrio: valor del mineral ~= vida de la roca / 4.
return {
	{
		id = 1, name = "Pradera Pedrusca", requiredPower = 1, angle = 90,
		ground = Color3.fromRGB(120, 200, 80), accent = Color3.fromRGB(255, 220, 90), theme = "meadow",
		rocks = {
			{ id = "Piedra", hp = 4,  value = 1, weight = 60, color = Color3.fromRGB(170, 170, 175) },
			{ id = "Carbón", hp = 12, value = 3, weight = 30, color = Color3.fromRGB(45, 45, 55) },
			{ id = "Cobre",  hp = 30, value = 8, weight = 10, color = Color3.fromRGB(230, 130, 60) },
		},
	},
	{
		id = 2, name = "Cueva de Cristal", requiredPower = 6, angle = 162,
		ground = Color3.fromRGB(110, 90, 160), accent = Color3.fromRGB(200, 120, 255), theme = "crystal",
		rocks = {
			{ id = "Amatista", hp = 80,  value = 20,  weight = 60, color = Color3.fromRGB(170, 90, 255) },
			{ id = "Cuarzo",   hp = 180, value = 45,  weight = 30, color = Color3.fromRGB(255, 180, 230) },
			{ id = "Zafiro",   hp = 400, value = 100, weight = 10, color = Color3.fromRGB(60, 120, 255) },
		},
	},
	{
		id = 3, name = "Volcán Burbujeante", requiredPower = 18, angle = 234,
		ground = Color3.fromRGB(90, 60, 55), accent = Color3.fromRGB(255, 110, 30), theme = "volcano",
		rocks = {
			{ id = "Obsidiana", hp = 900,  value = 220,  weight = 60, color = Color3.fromRGB(40, 20, 60) },
			{ id = "Rubí",      hp = 2000, value = 500,  weight = 30, color = Color3.fromRGB(255, 40, 80) },
			{ id = "Magmita",   hp = 4500, value = 1100, weight = 10, color = Color3.fromRGB(255, 150, 0) },
		},
	},
	{
		id = 4, name = "Cráter Lunar", requiredPower = 50, angle = 306,
		ground = Color3.fromRGB(200, 205, 220), accent = Color3.fromRGB(120, 220, 255), theme = "moon",
		rocks = {
			{ id = "Roca lunar", hp = 10000, value = 2500, weight = 70, color = Color3.fromRGB(150, 160, 190) },
			{ id = "Meteorito",  hp = 25000, value = 6000, weight = 30, color = Color3.fromRGB(110, 255, 200) },
		},
	},
	{
		id = 5, name = "Grieta Cósmica", requiredPower = 140, angle = 18,
		ground = Color3.fromRGB(40, 30, 80), accent = Color3.fromRGB(255, 90, 220), theme = "cosmic",
		rocks = {
			{ id = "Polvo estelar",         hp = 60000,  value = 15000, weight = 70, color = Color3.fromRGB(255, 240, 140) },
			{ id = "Fragmento de realidad", hp = 150000, value = 37000, weight = 30, color = Color3.fromRGB(255, 255, 255) },
		},
	},
}
