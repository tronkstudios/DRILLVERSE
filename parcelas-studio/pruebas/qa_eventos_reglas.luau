-- Reglas del suceso cooperativo (server/Services/EventoCoop): cuentas puras, sin mapa ni jugadores.
-- josemi, 25-12: «aporte útil de principiantes, llegada tardía, duración clara, premios proporcionados y
-- garantizados por participación, sin robo por último golpe o pagos duplicados».
local w = H.world({})
local Coop = w.require("server/Services/EventoCoop")
local M = w.require("shared/Config/Enganche").MEGAVETA

-- Pica un suceso entero. gente = lista de { desde, hasta, golpes (por segundo) }. Devuelve segundos y estado.
local function pica(gente, tope)
	local s, t = Coop.nuevo(1), 0
	local datos, toca = {}, {}
	for i, g in gente do
		datos[i], toca[i] = {}, g.desde or 0
	end
	local antes = Coop.vida(s)
	while t < (tope or M.LIMIT) do
		for i, g in gente do
			if t >= (g.desde or 0) and t < (g.hasta or math.huge) then
				while toca[i] <= t do
					Coop.golpe(s, i, datos[i], toca[i])
					toca[i] += 1 / g.golpes
				end
			end
		end
		t += Coop.PASO
		local rota = Coop.paso(s, Coop.PASO)
		H.truthy(Coop.vida(s) <= antes, "la vida nunca sube")
		antes = Coop.vida(s)
		if rota then
			return t, s, datos
		end
	end
	return nil, s, datos
end

H.case("a solas pide SOLO segundos de pico y cabe de sobra en el tiempo", function()
	local t = pica({ { golpes = 4 } })
	H.near(t, M.SOLO, 1, "segundos a solas")
	H.truthy(M.SOLO < M.LIMIT / 2, "se puede romper picando menos de la mitad del tiempo")
end)

H.case("en grupo va más deprisa, pero nunca menos de GRUPO: da tiempo a llegar", function()
	local uno, dos, doce = pica({ { golpes = 4 } }), pica({ { golpes = 4 }, { golpes = 4 } }), nil
	local muchos = {}
	for i = 1, 12 do
		muchos[i] = { golpes = 4 }
	end
	doce = pica(muchos)
	H.truthy(dos < uno - 2, "dos tardan menos que uno")
	H.truthy(doce <= dos, "doce no tardan más que dos")
	H.near(doce, M.GRUPO, 1, "segundos con doce")
end)

H.case("cuenta el tiempo que picas: el primer taladro aporta lo mismo que el último", function()
	local _, _, lento = pica({ { golpes = 4 } }, 20)
	local _, _, veloz = pica({ { golpes = 8 } }, 20)
	local _, _, suave = pica({ { golpes = 1 } }, 20) -- tocando una vez por segundo
	local a, b, c = Coop.libro(lento[1]).curso.aporte, Coop.libro(veloz[1]).curso.aporte, Coop.libro(suave[1]).curso.aporte
	H.near(a, 20, 1, "aporte del principiante")
	H.near(a, b, 0.6, "igual que el veterano")
	H.near(a, c, 1.1, "igual que quien toca una vez por segundo")
end)

H.case("un golpe suelto no vale por el rato que has estado parado", function()
	local s, data = Coop.nuevo(1), {}
	Coop.golpe(s, "a", data, 0)
	local primero = Coop.libro(data).curso.aporte
	Coop.golpe(s, "a", data, 60)
	H.truthy(primero <= M.TOQUE, "el primer golpe")
	H.near(Coop.libro(data).curso.aporte - primero, M.TOQUE, 1e-6, "tras un minuto parado")
end)

H.case("quien llega y pica poco nunca hace que los demás tarden más", function()
	local solo = pica({ { golpes = 4 } })
	for _, otro in { { desde = 5, golpes = 0.2 }, { desde = 5, hasta = 8, golpes = 4 }, { desde = 40, golpes = 4 }, { desde = 48, golpes = 1 } } do
		local t = pica({ { golpes = 4 }, otro })
		H.truthy(t <= solo + 1e-6, string.format("con otro desde %d a %.1f golpes/s: %.2f frente a %.2f", otro.desde, otro.golpes, t, solo))
	end
end)

H.case("sin nadie picando no avanza", function()
	local s = Coop.nuevo(1)
	for _ = 1, 400 do
		H.eq(Coop.paso(s, Coop.PASO), false)
	end
	H.eq(Coop.vida(s), 100, "vida")
end)

H.case("una raíz vale por RAIZ segundos de pico, para el equipo y para tu premio", function()
	local s, data = Coop.nuevo(1), {}
	Coop.raiz(s, "a", data)
	H.near(Coop.libro(data).curso.aporte, M.RAIZ, 1e-6, "aporte")
	H.eq(Coop.libro(data).curso.raices, 1, "raíces rotas")
	for _ = 1, 60 / Coop.PASO do
		Coop.paso(s, Coop.PASO)
	end
	H.near(100 - Coop.vida(s), M.RAIZ / M.SOLO * 100, 1.01, "lo que baja la barra")
end)

H.case("se puede romper solo con raíces, sin salir de tu mina", function()
	local s, data, t = Coop.nuevo(1), {}, 0
	local rota = false
	while not rota and t < M.LIMIT do
		if t % 8 < Coop.PASO then -- una raíz cada 8 s
			Coop.raiz(s, "a", data)
		end
		rota = Coop.paso(s, Coop.PASO)
		t += Coop.PASO
	end
	H.truthy(rota, "rota antes de que acabe el tiempo")
	print(string.format("        solo con raíces: %.0f s", t))
end)

H.case("el premio crece con el tiempo: nada por debajo del mínimo, entero con PREMIO_ENTERO", function()
	H.eq(Coop.parte(0, true), 0) H.eq(Coop.parte(M.MIN_SEGUNDOS - 0.1, true), 0, "por debajo del mínimo")
	H.near(Coop.parte(M.MIN_SEGUNDOS, true), M.MIN_SHARE, 1e-9, "nada más participar")
	H.near(Coop.parte(M.PREMIO_ENTERO * 0.7, true), 0.7, 1e-9, "a medias")
	H.eq(Coop.parte(M.PREMIO_ENTERO, true), 1) H.eq(Coop.parte(500, true), 1, "nunca más del entero")
	H.near(Coop.parte(M.PREMIO_ENTERO, false), M.FAILED_SHARE, 1e-9, "si no se rompe")
	local antes = 0
	for t = 0, 60, 0.5 do
		H.truthy(Coop.parte(t, true) >= antes, "nunca baja por picar más")
		antes = Coop.parte(t, true)
	end
	H.truthy(M.PREMIO_ENTERO < M.GRUPO, "el premio entero cabe en el suceso más corto")
end)

H.case("cada suceso se cobra una vez", function()
	local s, data = Coop.nuevo(77), {}
	for t = 0, 40, 0.25 do
		Coop.golpe(s, "a", data, t)
	end
	local parte = Coop.cobrar(data, true)
	H.eq(parte, 1, "la primera vez")
	H.eq(Coop.cobrar(data, true), nil, "la segunda, nada")
	H.eq(Coop.libro(data).ultimo, 77) H.eq(Coop.libro(data).rotas, 1)
	-- El mismo suceso en otro servidor: ayuda, pero no vuelve a apuntar nada.
	local otro = Coop.nuevo(77)
	H.eq(Coop.entrar(otro, "a", data), false, "ya cobrado")
	for t = 0, 40, 0.25 do
		Coop.golpe(otro, "a", data, t)
	end
	for _ = 1, 20 do
		Coop.paso(otro, Coop.PASO)
	end
	H.truthy(Coop.vida(otro) < 100, "ayuda igual")
	H.eq(Coop.cobrar(data, true), nil, "no cobra dos veces")
	-- El siguiente, sí.
	local nuevo = Coop.nuevo(78)
	H.eq(Coop.entrar(nuevo, "a", data), true)
	Coop.raiz(nuevo, "a", data)
	H.truthy(Coop.cobrar(data, true) > 0, "el siguiente suceso se cobra")
end)

H.case("quien no ha llegado al mínimo no gasta su oportunidad en ese suceso", function()
	local data = {}
	Coop.golpe(Coop.nuevo(5), "a", data, 0)
	H.eq(Coop.cobrar(data, true), 0, "sin premio")
	local otro = Coop.nuevo(5)
	H.eq(Coop.entrar(otro, "a", data), true, "en otro servidor puede participar de verdad")
end)

H.case("una partida antigua o con datos raros no rompe nada", function()
	for _, mala in { nil, 5, "x", { ultimo = "a" }, { ultimo = 3, curso = 7 }, { curso = { id = "z", aporte = 2 } }, { curso = { id = 4, aporte = 0 / 0 } }, { curso = { id = 4, aporte = math.huge } }, { curso = { id = 4, aporte = -5 } } } do
		local data = { eventos = mala }
		local libro = Coop.libro(data)
		H.eq(type(libro.ultimo), "number") H.eq(type(libro.rotas), "number") H.eq(libro.curso, nil, "curso inservible")
		H.eq(Coop.cobrar(data, true), nil)
	end
end)

H.finish("Reglas del suceso cooperativo")
