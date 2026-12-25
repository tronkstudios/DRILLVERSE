-- Cerrar o saltar una apertura: lo que faltaba por sonar no suena y la música vuelve.
local function musica(W)
	return W.sonido.musicOutput.Volume
end

H.case("cortar una sesión: ni una nota más y la música vuelve", function()
	local W = H.cliente()
	W.control("GeodaSound") -- deja en Assets.Sounds las melodías de reserva, con sus notas en fila
	local Assets = W.require("shared/Config/Assets")
	Assets.Sounds.marcha = Assets.Sounds.geoda_pose -- la versión con notas, también con los sonidos propios instalados
	local apertura = W.sonido.sesion()
	cierto(apertura.play("marcha"), "no suena")
	apertura.duck(7, 0.15)
	task.wait(0.045)
	apertura.cortar(0.15)
	local d = H.marca()
	task.wait(3)
	igual(#H.oido(d), 0, "notas después de cerrar")
	for s in ABIERTOS do
		cierto(not s.IsPlaying, "sigue sonando " .. s.SoundId)
	end
	H.near(musica(W), 1, 0.01, "música")
	cierto(not apertura.play("click"), "la sesión cortada sigue sonando")
end)

H.case("lo que se dejó con task.delay tampoco suena tras cortar", function()
	local W = H.cliente()
	local apertura = W.sonido.sesion()
	task.delay(0.12, apertura.play, "reveal_3")
	apertura.cortar()
	task.wait(1)
	igual(#H.oido(0), 0, "sonidos")
end)

H.case("cortar no toca lo que suena fuera de la sesión", function()
	local W = H.cliente()
	local apertura = W.sonido.sesion()
	W.sonido.play("level_up")
	local fuera = H.oido(0)
	local d = H.marca()
	apertura.play("reveal_4")
	local dentro = H.oido(d)
	task.wait(0.05)
	apertura.cortar(0.05)
	task.wait(0.2)
	for _, x in dentro do
		cierto(not x.sound.IsPlaying, "sigue algo de la sesión")
	end
	local vivos = 0
	for _, x in fuera do
		vivos += if x.sound.IsPlaying then 1 else 0
	end
	cierto(vivos > 0, "ha callado lo de fuera")
	cierto(musica(W) < 0.9, "la bajada de otro aviso se ha perdido")
end)

H.case("saltar deja una sola celebración", function()
	local W = H.cliente()
	local uno = W.sonido.sesion()
	uno.play("geoda_golpe")
	task.wait(0.1)
	uno.play("reveal_5")
	uno.duck(6, 0.15)
	task.wait(0.05)
	uno.cortar(0.1)
	local dos = W.sonido.sesion()
	dos.play("reveal_4")
	task.wait(0.4)
	local n = 0
	for s in ABIERTOS do
		if s.IsPlaying then
			n += 1
		end
	end
	cierto(n >= 1, "nada suena")
	if INSTALADOS then
		igual(n, 1, "suenan a la vez")
	end
end)

H.case("bajadas de la música: manda la más honda y al final vuelve sola", function()
	local W = H.cliente()
	W.sonido.duck(3, 0.35)
	W.sonido.duck(1, 0.15)
	task.wait(0.5)
	H.near(musica(W), 0.15, 0.01, "la más honda")
	task.wait(1.6)
	H.near(musica(W), 0.35, 0.01, "acaba la corta, sigue la larga")
	task.wait(2.5)
	H.near(musica(W), 1, 0.01, "vuelve")
end)

if INSTALADOS then
	-- La secuencia que pide el lote de geodas (entregas/geodas-2512/contratos.md, apartado 7), entera y saltada.
	H.case("apertura con meca: suena entera y al saltar queda un solo remate", function()
		local W = H.cliente()
		local a = W.sonido.sesion()
		for grieta = 0, 2 do
			for i = 1, 4 do
				cierto(a.play("geoda_contacto", nil, 1 + grieta * 0.08), "contacto " .. i)
				task.wait(0.18)
			end
			a.play("geoda_grieta")
		end
		a.play("geoda_dentro")
		task.wait(0.8)
		a.play("geoda_punta")
		task.wait(0.5)
		cierto(a.play("geoda_meca"), "meca")
		a.duck(6.5, 0.15)
		igual(#H.oido(0, "^geoda_contacto"), 12, "contactos")
		task.wait(1)
		a.cortar(0.15) -- saltar
		local b = W.sonido.sesion()
		b.play("geoda_robot")
		task.wait(0.4)
		local vivos = {}
		for s in ABIERTOS do
			if s.IsPlaying then
				table.insert(vivos, archivoDe(s.SoundId))
			end
		end
		igual(table.concat(vivos, " "), "geoda_robot", "lo que queda sonando")
		task.wait(2)
		H.near(musica(W), 1, 0.01, "música")
	end)
end
