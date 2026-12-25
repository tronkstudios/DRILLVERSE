-- Trozos de partida para oírlos y medirlos sin Studio: node pruebas/audio/correr.js --registro <archivo> escenas
-- y después node pruebas/audio/mezcla.js <archivo> <carpeta de WAV> <salida>. La cámara, a la distancia normal de juego.
local CAMARA = Vector3.new(0, 12, 14)
local function escena(nombre, fn, posicion)
	H.case(nombre, function()
		local W = H.cliente({ posicion = posicion or Vector3.new(0, 4, 0) })
		W.camara.CFrame = CFrame.new(CAMARA)
		H.curvas = {}
		H.escena(nombre)
		fn(W)
		H.graba(W)
		H.curvas = nil
	end)
end
-- Pica una roca hasta romperla: golpes a su ritmo, etapas, rotura, gemas y racha, como lo pide DrillController.
local racha = 0
local function pica(W, id, golpes, ritmo, nivel, o)
	o = o or {}
	local sitio = Vector3.new(0, 3, -6)
	local roca = H.roca(W, { id = id, hp = golpes, fila = nivel, posicion = sitio, atributos = o.atributos, padre = o.padre })
	local hasta = CLOCK.now
	for i = 1, golpes do
		local info = { mio = true, mineral = id, nivel = nivel, vida = 1 - i / golpes, ultimo = i == golpes, debil = o.debil and i % o.debil == 0 }
		W.sonido.hit(roca, sitio, info)
		roca:SetAttribute("HP", golpes - i)
		for etapa = 1, 3 do
			if i == math.floor(golpes * etapa / 4 + 0.5) and i < golpes then
				task.delay(0.06, function()
					W.sonido.stage("stone", etapa, sitio, { mio = true, mineral = id, nivel = nivel })
				end)
			end
		end
		hasta += 1 / ritmo
		while CLOCK.now < hasta - 1e-6 do
			W.sonido.setDrilling(true, ritmo, "hand", { carga = 1, taladro = o.taladro or 1 })
			task.wait(math.min(1 / 30, hasta - CLOCK.now))
		end
		if i == golpes - 1 then
			hasta = CLOCK.now
		end
	end
	racha += 1
	W.sonido.rockBroken(sitio, Color3.new(1, 1, 1), { mio = true, mineral = id, nivel = nivel, racha = racha })
	roca:Destroy()
	for g = 1, o.gemas or 3 do
		task.delay(0.35 + g * 0.07, function()
			W.sonido.collect(g, racha, sitio, { mineral = id })
		end)
	end
	local fin = CLOCK.now + (o.pausa or 0.7)
	while CLOCK.now < fin do
		W.sonido.setDrilling(CLOCK.now < fin - (o.suelta or 0), ritmo, "hand", { carga = 0, taladro = o.taladro or 1 })
		task.wait(1 / 30)
	end
end

escena("1_pradera", function(W)
	racha = 0
	for _, x in { { "Piedra", 6 }, { "Piedra", 6 }, { "Arcilla", 7 }, { "Carbón", 8 }, { "Cobre", 9 }, { "Oro", 13 } } do
		pica(W, x[1], x[2], 4, 1)
	end
	task.wait(2)
end)
escena("2_diamante_capa_5", function(W)
	racha = 2
	pica(W, "Granito", 9, 5.4, 5, { taladro = 9 })
	pica(W, "Hierro", 10, 5.4, 5, { taladro = 9 })
	pica(W, "Diamante", 18, 5.4, 5, { taladro = 9, debil = 4, gemas = 5, pausa = 3 })
end)
escena("3_bloque_de_la_suerte", function(W)
	racha = 0
	local carpeta = Instance.new("Folder", W.workspace)
	carpeta.Name = "BloquesSuerte"
	W.control("SonidoEventos").start()
	task.wait(0.2)
	pica(W, "Piedra", 5, 4.4, 1, { taladro = 3 })
	pica(W, "Piedra", 14, 4.4, 1, { taladro = 3, padre = carpeta, atributos = { Lucky = true, OwnerId = 77 }, gemas = 0, pausa = 4, suelta = 3.8 })
end)
escena("4_cae_la_capa", function(W)
	racha = 0
	local Capas = W.require("shared/CapaEventos")
	W.control("SonidoEventos").start()
	task.wait(0.1)
	pica(W, "Piedra", 5, 4.4, 1, { taladro = 3, pausa = 0.4 })
	local info = { nivel = 1, destino = 2, centro = Vector3.new(0, 0, 0), dentro = true, mio = true }
	Capas.lanzar("capa_agotada", info)
	task.wait(1.6)
	Capas.lanzar("suelo_roto", info)
	task.wait(0.55)
	info.nivel = 2
	Capas.lanzar("capa_llegada", info)
	task.wait(2.6)
	pica(W, "Cobre", 7, 4.4, 2, { taladro = 3 })
	task.wait(1)
end)
escena("5_un_minuto_seguido", function(W)
	racha = 0
	for i = 1, 26 do
		pica(W, ({ "Granito", "Hierro", "Granito", "Plata", "Malaquita" })[i % 5 + 1], 10, 5, 3, { taladro = 6, pausa = 0.35 })
	end
	task.wait(2)
end)
-- Apertura de geoda, con el orden que pide su lote (entregas/geodas-2512/contratos.md, apartado 7)
local function geoda(final)
	return function(W)
		local a = W.sonido.sesion()
		a.play("geoda_muerde")
		task.wait(0.5)
		for grieta = 1, 3 do
			for _ = 1, 5 do
				a.play("geoda_contacto", nil, 1 + (grieta - 1) * 0.08)
				task.wait(0.17)
			end
			a.play("geoda_grieta", nil, 1 + (grieta - 1) * 0.06)
			task.wait(0.45)
		end
		a.play("geoda_dentro")
		task.wait(1.1)
		if final == "geoda_robot" then
			a.play("geoda_punta")
			task.wait(0.9)
			a.play("geoda_abre")
			task.wait(0.55)
		end
		a.play(final)
		task.wait(if final == "geoda_meca" then 7 else 2.2)
	end
end
escena("6_geoda_robot", geoda("geoda_robot"))
escena("7_geoda_meca", geoda("geoda_meca"))
for zona = 1, 12 do
	escena(string.format("zona_%02d", zona), function(W)
		racha = 0
		for r, rock in W.require("shared/Config/Fields")[zona].rocks do
			pica(W, rock.id, 5 + r, 4.8, 1 + zona % 6, { taladro = zona, pausa = if r == 5 then 3 else 1.1 })
		end
	end)
end

-- El mundo sin picar (SonidoMundo): fondo, pasos, cascada y sonidos sueltos, sin la música.
local function paseo(nombre, zona, dy, o)
	escena(nombre, function(W)
		o = o or {}
		local campo = W.require("shared/Config/Fields")[zona]
		local mapa = Instance.new("Folder", W.workspace)
		mapa.Name = "Map"
		local parcela = Instance.new("Model", mapa)
		parcela.Name = campo.name
		parcela:SetAttribute("Cueva", 12)
		local cuerpo = W.yo.Character
		local raiz = cuerpo.HumanoidRootPart
		cuerpo:FindFirstChildOfClass("Humanoid").FloorMaterial = Enum.Material.SmoothPlastic
		local ini = campo.center + Vector3.new(0, 3 - dy, 0)
		local function ir(p)
			raiz.Position = p
			W.camara.CFrame = CFrame.new(p.X, p.Y + 6, p.Z + 12)
		end
		ir(ini)
		if o.cascada then
			local agua = Instance.new("Part", mapa)
			agua.Size, agua.Position = Vector3.new(14, 40, 1), ini + Vector3.new(34, 17, -8)
			for k, v in { Tipo = o.cascada, Ancho = 14, Alto = 40, Suelo = ini.Y - 3 } do
				agua:SetAttribute(k, v)
			end
			agua:AddTag("Cascada")
		end
		W.control("MusicController").start()
		W.sonido.setVolume("music", 0)
		W.control("SonidoMundo").start()
		task.wait(4)
		local x = 0
		for i = 1, 30 * 8 do -- 8 s andando, hacia la cascada si la hay
			task.wait(1 / 30)
			x += 16 / 30 * (if x > 26 then 0 else 1)
			ir(ini + Vector3.new(x, 0, 0))
		end
		task.wait(8)
	end)
end
paseo("mundo_1_pradera", 1, 0, { cascada = "agua" })
paseo("mundo_3_coral", 3, 0)
paseo("mundo_7_hielo", 7, 0, { cascada = "hielo" })
paseo("mundo_11_chatarra", 11, 0)
paseo("mundo_12_tormenta", 12, 0)
paseo("mundo_cueva_cristal", 5, 24)

-- Veinte segundos picando con el meca, con onda y dos pasos por segundo, y los mismos veinte a mano para comparar.
for _, meca in { true, false } do
	escena(if meca then "meca_picando" else "meca_a_mano", function(W)
		local avisos = W.require("shared/Mecha/MecaEventos")
		Instance.new("Folder", W.G.game:GetService("ReplicatedStorage")).Name = "MechaRemotes"
		W.sonido.preload(W.control("SonidoEventos").mecas)
		local sitio, golpe = Vector3.new(0, 3, -6), 0
		for _ = 1, 4 do
			local roca = H.roca(W, { id = "stone", hp = 16, fila = 1, posicion = sitio })
			for i = 1, 16 do
				golpe += 1
				W.sonido.hit(roca, sitio, { mio = true, mineral = "stone", nivel = 1, vida = 1 - i / 16, ultimo = i == 16 })
				if meca then
					avisos.emitir("meca_golpe", { mio = true, id = 4, posicion = sitio })
					avisos.emitir("meca_onda", { mio = true, id = 4, posicion = sitio })
					if golpe % 2 == 0 then
						avisos.emitir("meca_paso", { mio = true, id = 4, posicion = Vector3.new(0, 2, 0), escala = 1.1, pie = if golpe % 4 == 0 then "R" else "L" })
					end
				else
					W.sonido.setDrilling(true, 3.2, "hand", { carga = 1, taladro = 1 })
				end
				task.wait(1 / 3.2)
			end
			W.sonido.rockBroken(sitio, Color3.new(0.5, 0.5, 0.5), { mio = true, mineral = "stone", nivel = 1 })
		end
	end)
end
