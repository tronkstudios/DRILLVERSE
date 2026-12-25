-- Dos avisos que se perdían: la racha al saltar deprisa de una roca a otra y una grieta de la geoda corta cuando el
-- juego va a pocas imágenes por segundo. Vale para los tres bancos: el propio, el del 24 y el de la biblioteca.
H.case("Piedra, a los 160 ms Oro a 6 studs, y 40 ms después se confirma la Piedra: es tuya y la racha va a 1", function()
	local W = H.cliente()
	local piedra = H.roca(W, { id = "Piedra", hp = 10, posicion = Vector3.new(0, 4, -8) })
	local oro = H.roca(W, { id = "Oro", hp = 10, posicion = Vector3.new(6, 4, -8) })
	local color = Color3.fromRGB(120, 120, 120)
	piedra:SetAttribute("HP", 0)
	W.sonido.hit(piedra)
	task.wait(0.16)
	W.sonido.hit(oro)
	task.wait(0.04)
	local d = H.marca()
	W.sonido.rockBroken(piedra.Position, color, { mio = true, racha = 1, mineral = "Piedra", material = "stone", fuente = "mano" })
	igual(W.sonido.streak(), 1, "racha con la primera")
	local voz = H.oido(d)
	cierto(#voz >= 1, "la rotura no suena")
	if INSTALADOS then
		igual(#H.oido(d, "^rotura_stone"), 1, "rotura de Piedra")
		local antes = #H.oido(0, "^muerde")
		oro:SetAttribute("HP", 5)
		W.sonido.hit(oro)
		igual(#H.oido(0, "^muerde"), antes, "el Oro vuelve a sonar como primer golpe")
	end
	task.wait(0.3)
	W.sonido.rockBroken(oro.Position, color, { mio = true, racha = 2, mineral = "Oro", material = "gold", fuente = "mano" })
	igual(W.sonido.streak(), 2, "racha con la segunda")
	task.wait(0.3)
	W.sonido.rockBroken(Vector3.new(9, 4, 9), color, { mio = false, racha = 0, mineral = "Piedra", material = "stone", fuente = "otro" })
	igual(W.sonido.streak(), 2, "la de otro no cuenta")
	W.sonido.hit(piedra) -- sin ficha sigue valiendo lo de siempre: la última que picaste es tuya
	task.wait(0.1)
	W.sonido.rockBroken(piedra.Position, color)
	igual(W.sonido.streak(), 3, "racha sin ficha")
end)

-- La versión corta del meca, con los tiempos de GeodaEscena (DURA) y sus pasos: cada suceso sale en la primera imagen
-- que lo alcanza. hasta: segundo en que se salta o se cierra; nil = entera.
local function apertura(W, imagenes, hasta, cierre)
	local voz = W.control("GeodaSound").nueva(true)
	local grietas, remates = 0, 0
	local lista = {}
	local function en(t, hacer) table.insert(lista, { t = t, hacer = hacer }) end
	local cantado = false
	local function cantar()
		if not cantado then
			cantado = true
			remates += 1
			voz.meca()
		end
	end
	for i = 1, 6 do
		en((i - 1) * 0.12, function()
			voz.motor(true)
			local d = H.marca()
			voz.grieta(i)
			if H.marca() > d then
				grietas += 1
			end
		end)
	end
	en(0.72, function() voz.motor(false) end)
	en(1, function() voz.ojos() end)
	for i = 1, 3 do
		en(1.17 + (i - 1) * 0.25, function() voz.golpe(i) end)
	end
	en(1.97, cantar)
	local b, i = 0, 1
	while i <= #lista and not (hasta and b >= hasta) do
		task.wait(1 / imagenes)
		b += 1 / imagenes
		while lista[i] and lista[i].t <= b + 1e-9 do
			lista[i].hacer()
			i += 1
		end
	end
	if hasta and not cierre then -- saltar: se calla todo y queda un remate
		voz.motor(false)
		voz.callar()
		cantar()
	end
	return voz, grietas, remates
end

H.case("geoda corta con meca: suenan las 6 grietas a 10, 15, 24, 30, 45 y 60 imágenes por segundo", function()
	for _, imagenes in { 10, 15, 24, 30, 45, 60 } do
		local W = H.cliente()
		local voz, grietas, remates = apertura(W, imagenes)
		igual(grietas, 6, "grietas a " .. imagenes)
		igual(remates, 1, "remates a " .. imagenes)
		if INSTALADOS then
			igual(#H.oido(0, "^geoda_grieta"), 6, "grabaciones a " .. imagenes)
			igual(#H.oido(0, "^geoda_meca"), 1, "remate grabado a " .. imagenes)
		elseif CODEX then
			igual(#H.oido(0, "^07"), 6, "grabaciones a " .. imagenes)
		end
		task.wait(1)
		voz.parar()
		local d = H.marca()
		task.wait(4)
		igual(#H.oido(d), 0, "suena algo después de cerrar a " .. imagenes)
		H.near(W.sonido.musicOutput.Volume, 1, 0.01, "la música no vuelve a " .. imagenes)
		for s in ABIERTOS do
			cierto(not s.IsPlaying, "sigue sonando " .. tostring(s.SoundId))
		end
	end
end)

H.case("saltar a mitad de las grietas deja un solo remate, y cerrar a mitad no deja ninguno", function()
	local W = H.cliente()
	local primera, grietas, remates = apertura(W, 15, 0.4)
	cierto(grietas >= 3 and grietas < 6, "grietas antes de saltar: " .. grietas)
	igual(remates, 1, "remates al saltar")
	if INSTALADOS then
		igual(#H.oido(0, "^geoda_meca"), 1, "remate grabado")
	end
	primera.parar()
	local W2 = H.cliente()
	local voz, _, ninguno = apertura(W2, 15, 0.4, true)
	voz.parar()
	igual(ninguno, 0, "remates al cerrar")
	local d = H.marca()
	task.wait(4)
	igual(#H.oido(d), 0, "suena algo después de cerrar")
	H.near(W2.sonido.musicOutput.Volume, 1, 0.01, "música")
end)

H.case("golpear hielo justo antes no se come la primera grieta", function()
	local W = H.cliente()
	W.sonido.hit(H.roca(W, { id = "Piedra", hp = 10, atributos = { Ice = 3 } }))
	task.wait(0.02)
	local d = H.marca()
	W.control("GeodaSound").nueva(true).grieta(1)
	cierto(H.marca() > d, "no suena")
end)
