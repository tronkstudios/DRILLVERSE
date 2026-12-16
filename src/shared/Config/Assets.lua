-- IDs de los sonidos de Drillverse.
-- Los archivos originales están en assets/sounds (OGG sintetizados para el juego).
-- Súbelos en Studio (Asset Manager > Bulk Import) y pega aquí el número de cada uno.
-- Mientras un ID sea 0 se usa un sonido incorporado de Roblox con el tono cambiado según el material.
-- También puedes poner aquí el ID de cualquier audio gratis de la biblioteca de Roblox.
local Assets = {}

-- id = ID del audio subido. Lo demás es la mezcla (volumen, tono y variación aleatoria de tono).
-- fallback/fallbackSpeed = sonido incorporado que suena mientras id sea 0.
local LAND = "rbxasset://sounds/action_jump_land.mp3"
local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local JUMP = "rbxasset://sounds/action_jump.mp3"

Assets.Sounds = {
	-- Golpes del taladro según el material (archivo assets/sounds/hit_*.ogg)
	hit_stone   = { id = 0, volume = 0.55, speed = 1, vary = 0.12, fallback = LAND, fallbackSpeed = 1.1 },
	hit_crystal = { id = 0, volume = 0.5,  speed = 1, vary = 0.15, fallback = LAND, fallbackSpeed = 2.4 },
	hit_metal   = { id = 0, volume = 0.5,  speed = 1, vary = 0.08, fallback = LAND, fallbackSpeed = 1.7 },
	hit_lava    = { id = 0, volume = 0.6,  speed = 1, vary = 0.1,  fallback = LAND, fallbackSpeed = 0.7 },
	hit_cosmic  = { id = 0, volume = 0.5,  speed = 1, vary = 0.2,  fallback = LAND, fallbackSpeed = 3 },
	-- Roca rota (assets/sounds/break_*.ogg)
	break_stone   = { id = 0, volume = 0.7, speed = 1, vary = 0.1, fallback = BOOM, fallbackSpeed = 1.6, fallbackVolume = 0.25 },
	break_crystal = { id = 0, volume = 0.7, speed = 1, vary = 0.1, fallback = BOOM, fallbackSpeed = 2.6, fallbackVolume = 0.2 },
	break_metal   = { id = 0, volume = 0.7, speed = 1, vary = 0.1, fallback = BOOM, fallbackSpeed = 2,   fallbackVolume = 0.22 },
	break_lava    = { id = 0, volume = 0.8, speed = 1, vary = 0.1, fallback = BOOM, fallbackSpeed = 1,   fallbackVolume = 0.3 },
	break_cosmic  = { id = 0, volume = 0.7, speed = 1, vary = 0.1, fallback = BOOM, fallbackSpeed = 3,   fallbackVolume = 0.2 },
	-- Interfaz y economía
	sell     = { id = 0, volume = 0.8, speed = 1, vary = 0.03, fallback = JUMP, fallbackSpeed = 1.8 },
	buy      = { id = 0, volume = 0.7, speed = 1, vary = 0.03, fallback = JUMP, fallbackSpeed = 1.4 },
	click    = { id = 0, volume = 0.5, speed = 1, vary = 0.05 },
	bag_full = { id = 0, volume = 0.7, speed = 1, vary = 0 },
	-- Motor del taladro: bucle mientras perforas (sin sonido incorporado equivalente).
	drill_loop = { id = 0, volume = 0.25, speed = 1, vary = 0 },
}

-- Qué material suena con cada mineral: stone, crystal, metal, lava o cosmic.
-- Se decide en este orden: por nombre del mineral, por tema de la zona y por forma del mineral.
Assets.RockMaterial = {
	["Oro"] = "metal",
	["Cobre"] = "metal",
	["Carbón"] = "stone",
}
Assets.ThemeMaterial = { crystal = "crystal", ice = "crystal", volcano = "lava", storm = "cosmic", scrap = "metal" }
Assets.OreMaterial = { nuggets = "stone", vein = "metal", shards = "crystal", blocks = "stone", rings = "metal" }

return Assets
