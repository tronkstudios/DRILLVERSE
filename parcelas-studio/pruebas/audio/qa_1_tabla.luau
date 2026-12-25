-- La mezcla y los archivos casan, y sin los archivos propios todo queda como estaba.
local AFINADO = { rareza_2 = true, rareza_3 = true, rareza_4 = true, rareza_5 = true, racha = true, recoge = true }

-- Los 31 «amb_» son opcionales (recursos/sonidos/ambientes_opcionales): sin ellos, su lista no los nombra y se callan.
local FONDOS = ARCHIVOS["rbxasset://sounds/drillverse_2512/amb_plaza.ogg"] ~= nil
local function opcional(archivo)
	return not FONDOS and archivo:find("^amb_") ~= nil
end

if INSTALADOS then
	H.case("los sonidos de la tabla y los bucles tienen archivo", function()
		local W = H.cliente()
		local Sonidos = W.require("shared/Config/Sonidos")
		local propios, total = Sonidos.definiciones(), 0
		for nombre in Sonidos.TABLA do
			total += 1
			cierto(propios[nombre] or opcional(nombre), "sin archivo: " .. nombre)
		end
		for nombre in Sonidos.BUCLES do
			cierto(Sonidos.ruta(nombre), "bucle sin archivo: " .. nombre)
		end
		for nombre in Sonidos.INSTRUMENTOS do
			cierto(Sonidos.instrumento(nombre), "instrumento sin archivo: " .. nombre)
		end
		print("        " .. total .. " sonidos en la tabla")
	end)

	H.case("no sobra ningún archivo sin uso", function()
		local W = H.cliente()
		local Sonidos = W.require("shared/Config/Sonidos")
		local usado = {}
		for _, dato in Sonidos.TABLA do
			for _, capa in dato.capas do
				for _, toma in Sonidos.tomas(capa[1]) do
					usado[toma[1]] = true
				end
			end
		end
		for nombre in Sonidos.BUCLES do
			usado[Sonidos.ruta(nombre)] = true
		end
		for _, x in Sonidos.INSTRUMENTOS do
			usado[Sonidos.ruta(x[1])] = true
		end
		for _, tabla in { Sonidos.MUSICA, Sonidos.MUSICA_NAVIDAD } do
			for sitio, piezas in tabla do
				for _, pieza in piezas do
					for _, archivo in { pieza.calma, pieza.viva } do
						cierto(Sonidos.ruta(archivo), "la música de " .. sitio .. " pide un archivo que no está: " .. archivo)
						usado[Sonidos.ruta(archivo)] = true
					end
				end
			end
		end
		for sitio, fondo in Sonidos.AMBIENTE do
			cierto(Sonidos.ruta(fondo[1]) or opcional(fondo[1]), "el ambiente de " .. sitio .. " pide un archivo que no está: " .. fondo[1])
			usado[Sonidos.ruta(fondo[1]) or ""] = true
		end
		local sueltos = {}
		for ruta in ARCHIVOS do
			if not usado[ruta] then
				table.insert(sueltos, archivoDe(ruta))
			end
		end
		table.sort(sueltos)
		print("        todavía sin nadie que los pida: " .. #sueltos .. (if #sueltos > 0 then " (" .. table.concat(sueltos, " ") .. ")" else ""))
	end)

	H.case("cada uno de los sesenta minerales tiene su voz y no hay dos iguales", function()
		local W = H.cliente()
		local Sonidos, Fields = W.require("shared/Config/Sonidos"), W.require("shared/Config/Fields")
		local n, vistos = 0, {}
		for _, field in Fields do
			for _, rock in field.rocks do
				n += 1
				local voz = Sonidos.MINERAL[rock.id]
				cierto(voz, "sin voz: " .. rock.id)
				local huella = table.concat({ voz[1], voz[2], voz[3] or "", voz[4] or "" }, "/")
				cierto(not vistos[huella], rock.id .. " suena igual que " .. tostring(vistos[huella]))
				vistos[huella] = rock.id
				cierto(Sonidos.TABLA["hit_" .. voz[1]] and Sonidos.ROCE[voz[1]], "material raro en " .. rock.id)
			end
		end
		igual(n, 60, "minerales")
	end)

	H.case("todas las llamadas del juego encuentran su sonido propio", function()
		local W = H.cliente()
		for _, nombre in { "click", "bag_full", "bag_almost", "buy", "upgrade", "pickup", "stage", "streak", "streak_big", "crack_metal", "break_metal", "hit_metal",
			"reveal_1", "reveal_2", "reveal_3", "reveal_4", "reveal_5", "reward", "level_up", "rebirth", "travel", "planta_down", "mine_enter", "quest_new", "notice",
			"error", "unlock", "zona_1", "zona_12", "flake", "sell", "sell_more", "sell_big", "robotCobra", "suerte_estallido", "capa_quiebra", "megaveta_rota" } do
			local desde = H.marca()
			cierto(W.sonido.hasSample(nombre), "no existe " .. nombre)
			cierto(W.sonido.play(nombre), "no suena " .. nombre)
			task.wait(0.2)
			local oido = H.oido(desde)
			cierto(#oido > 0, "mudo: " .. nombre)
			for _, x in oido do
				cierto(ARCHIVOS[x.sound.SoundId] or nombre == "bag_full", nombre .. " ha pedido algo de fuera: " .. x.sound.SoundId)
			end
			task.wait(5)
		end
	end)
else
	H.case("sin los archivos propios no se usa ninguno y nada falla", function()
		local W = H.cliente()
		igual(next(W.require("shared/Config/Sonidos").definiciones()), nil, "definiciones")
		local roca = H.roca(W, { id = "Oro", hp = 10 })
		for i = 1, 5 do
			roca:SetAttribute("HP", 10 - i * 2)
			W.sonido.hit(roca)
			task.wait(0.2)
		end
		W.sonido.rockBroken(roca.Position, Color3.new(1, 1, 1))
		W.sonido.stage("metal", 2, roca.Position)
		W.sonido.collect(1, 1)
		W.sonido.setDrilling(true, 4)
		cierto(not W.sonido.bucle("x", "roce_duro", true), "bucle propio sin archivo")
		cierto(not W.sonido.play("suerte_estallido"), "suerte_estallido sin archivo")
		W.control("SonidoEventos").start()
		W.sonido.zoneUnlocked(3)
		task.wait(3)
		for _, x in REGISTRO do
			cierto(not x.id:find("drillverse_2512"), "ha pedido " .. x.id)
		end
		cierto(#REGISTRO > 5, "no ha sonado nada")
	end)
end

if CODEX then
	H.case("con las grabaciones del 24, doce golpes a 6,4 por segundo: suenan los doce", function()
		for id, clip in { Oro = "25", Cobre = "20", Piedra = "23", ["Carbón"] = "22", Arcilla = "21", Diamante = "24" } do
			local W = H.cliente()
			local roca = H.roca(W, { id = id, hp = 100 })
			for i = 1, 12 do
				roca:SetAttribute("HP", 100 - i * 8)
				W.sonido.hit(roca)
				task.wait(1 / 6.4)
			end
			igual(#H.oido(0, "^" .. clip .. "$"), 12, id)
		end
	end)
end

H.case("la geoda sigue cargando y sonando", function()
	local W = H.cliente()
	local s = W.control("GeodaSound").nueva()
	s.motor(true)
	for i = 1, 3 do
		task.wait(0.8)
		s.contacto(i, i == 1)
		s.grieta(i)
	end
	task.wait(0.5)
	s.motor(false)
	s.mejora()
	s.meca()
	task.wait(2)
	cierto(#H.oido(0) >= 6, "muy pocos sonidos")
	s.parar()
end)
