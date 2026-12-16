-- Códigos promocionales. Están en el servidor para que nadie los vea desde el juego.
-- Se escriben sin importar mayúsculas. Cada jugador puede usar cada código una vez.
--   reward  = premio (coins en veces la potencia de tu zona más alta, tuercas, crate)
--   expires = fecha en que deja de valer, "AAAA-MM-DD" (hora UTC), o nil para siempre
--   minZone = zona que hay que tener abierta (opcional)
return {
	LANZAMIENTO = { reward = { coins = 500, tuercas = 25 } },
	TRONKSTUDIOS = { reward = { coins = 300, tuercas = 15 } },
	TALADRO = { reward = { coins = 200, tuercas = 10 } },
	-- Ejemplo de código que caduca:
	-- NAVIDAD2026 = { reward = { coins = 800, tuercas = 40, crate = "region" }, expires = "2027-01-07" },
}
