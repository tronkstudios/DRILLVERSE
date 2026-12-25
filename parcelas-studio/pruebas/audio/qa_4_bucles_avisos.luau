-- Bucles, voces de los ayudantes, avisos que podrían doblarse y límite de voces.
if not INSTALADOS then
	return
end
H.case("un bucle entra, sigue el volumen, se calla y se quita", function()
	local W = H.cliente()
	local pieza = H.roca(W, { id = "Piedra" })
	for _ = 1, 30 do
		cierto(W.sonido.bucle("robot_1", "ayudante_taladro", true, { en = pieza }), "no arranca")
		task.wait(1 / 30)
	end
	local s = H.oido(0, "^ayudante_taladro")[1].sound
	H.near(s.Volume, 0.1, 0.02, "volumen")
	W.sonido.bucle("robot_1", "ayudante_taladro", false)
	task.wait(1)
	cierto(not s.IsPlaying, "sigue sonando")
	task.wait(10)
	igual(rawget(s, "__destroyed"), true, "no se quita")
end)

H.case("si su pieza desaparece, se calla sola", function()
	local W = H.cliente()
	local pieza = H.roca(W, { id = "Piedra" })
	W.sonido.bucle("robot_1", "ayudante_taladro", true, { en = pieza })
	task.wait(0.5)
	local s = H.oido(0, "^ayudante_taladro")[1].sound
	cierto(s.IsPlaying, "no suena")
	pieza:Destroy()
	task.wait(1)
	cierto(not s.IsPlaying, "sigue sonando")
end)

H.case("con nueve ayudantes picando suenan los tres más cercanos", function()
	local W = H.cliente()
	for i = 1, 9 do
		W.sonido.bucle("robot_" .. i, "ayudante_taladro", true, { en = Vector3.new(i * 5, 5, 0) })
	end
	task.wait(1.5)
	local n = 0
	for _, x in H.oido(0, "^ayudante_taladro") do
		if x.sound.IsPlaying then
			n += 1
			cierto(x.donde.X <= 15, "suena uno lejano: " .. x.donde.X)
		end
	end
	igual(n, 3, "a la vez")
end)

H.case("cambiar de archivo con la misma clave no corta en seco", function()
	local W = H.cliente()
	W.sonido.bucle("motor", "motor_1", true)
	task.wait(0.5)
	W.sonido.bucle("motor", "motor_2", true)
	task.wait(0.05)
	local a, b = H.oido(0, "^motor_1")[1].sound, H.oido(0, "^motor_2")[1]
	cierto(b, "no entra el nuevo")
	cierto(a.IsPlaying and a.Volume > 0.01, "el viejo se corta de golpe")
	task.wait(1.5)
	igual(rawget(a, "__destroyed"), true, "el viejo no se quita")
end)

H.case("con Efectos a cero no suena ninguno y al subirlo vuelven", function()
	local W = H.cliente()
	W.sonido.bucle("m", "motor_1", true)
	task.wait(0.5)
	W.sonido.setVolume("sfx", 0)
	task.wait(1.5)
	local s = H.oido(0, "^motor_1")[1].sound
	cierto(not s.IsPlaying, "sigue")
	W.sonido.bucle("m", "motor_1", true)
	W.sonido.setVolume("sfx", 0.8)
	task.wait(0.6)
	local vivo = false
	for _, x in H.oido(0, "^motor_1") do
		vivo = vivo or x.sound.IsPlaying
	end
	cierto(vivo, "no vuelve")
end)

H.case("los ayudantes hablan de vez en cuando y cada oficio con su voz", function()
	local W = H.cliente()
	for _ = 1, 10 do
		W.sonido.ayudante("vende", "acarreador", Vector3.new(0, 5, -10), true)
		task.wait(1)
	end
	igual(#H.oido(0, "^ayudante_vende"), 10, "acciones")
	igual(#H.oido(0, "^voz_acarreador_si"), 2, "frases en diez segundos")
	W.sonido.ayudante("feliz", "oficio raro", nil, true)
	igual(#H.oido(0, "^voz_picador_alegre"), 1, "voz de reserva")
	local d = H.marca()
	W.sonido.ayudante("pica", "picador", Vector3.new(0, 5, -10), false)
	cierto(H.oido(d, "^ayudante_pica")[1].vol < 0.13 * 0.5, "el de otro, igual de fuerte")
end)

H.case("abrir una zona avisa una sola vez", function()
	local W = H.cliente()
	W.sonido.zoneUnlocked(3) -- ZoneController
	W.sonido.play("zona_3") -- Audio.client, con el aviso del servidor
	task.wait(0.2)
	W.sonido.play("zona_3")
	task.wait(3)
	igual(#H.oido(0, "^inst_"), 7, "notas") -- cinco del motivo, el adorno y la campana
	igual(#H.oido(0, "^desbloqueo"), 0, "otro aviso")
end)

H.case("la venta es una sola pieza según lo que ganas", function()
	local W = H.cliente()
	for i, v in { 100, 100, 130, 400, 100 } do
		W.sonido.sold(v)
		task.wait(3)
	end
	igual(H.nombres(0, "^venta"), "venta venta venta_buena venta_grande venta", "ventas")
end)

H.case("con mucho a la vez no se pasa del límite y tu rotura no se pierde", function()
	local W = H.cliente()
	local max = 0
	for i = 1, 60 do
		for k = 1, 4 do
			W.sonido.rockBroken(Vector3.new(k * 3, 0, 20), Color3.new(1, 1, 1), { mio = false, mineral = "Oro", nivel = 1 })
			W.sonido.ayudante("pica", "picador", Vector3.new(k, 5, -10), false)
			W.sonido.collect(k, 3)
		end
		if i % 10 == 0 then
			local roca = H.roca(W, { id = "Oro", hp = 5 })
			W.sonido.hit(roca)
			local d = H.marca()
			W.sonido.rockBroken(roca.Position, Color3.new(1, 1, 1))
			igual(#H.oido(d, "^rotura_gold"), 1, "tu rotura " .. i)
		end
		task.wait(0.05)
		local n = 0
		for s in ABIERTOS do
			if s.IsPlaying then
				n += 1
			end
		end
		max = math.max(max, n)
	end
	print("        voces a la vez como mucho: " .. max)
	cierto(max <= 40, "demasiadas voces: " .. max)
end)
