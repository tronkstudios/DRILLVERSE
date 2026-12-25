-- El contacto con la roca: primer golpe, avance, último golpe, rotura, profundidad, rareza, racha y lo de otros.
if not INSTALADOS then
	return
end
local function golpes(W, roca, n, ritmo, info)
	local max = roca:GetAttribute("MaxHP")
	for i = 1, n do
		roca:SetAttribute("HP", max * (1 - i / n))
		W.sonido.hit(roca, nil, info and info(i))
		task.wait(1 / ritmo)
	end
end

H.case("doce golpes de Oro a 6,4 por segundo: suenan los doce", function()
	for _, id in { "Oro", "Piedra", "Cobre", "Diamante", "Magmita", "Ojo del huracán" } do
		local W = H.cliente()
		local voz = W.require("shared/Config/Sonidos").MINERAL[id][1]
		local roca = H.roca(W, { id = id, hp = 100 })
		golpes(W, roca, 12, 6.4)
		igual(#H.oido(0, "^golpe_" .. voz), 12, id)
	end
end)

H.case("el primer golpe muerde y es el más fuerte; los demás no repiten toma seguida", function()
	local W = H.cliente()
	golpes(W, H.roca(W, { id = "Piedra", hp = 30 }), 10, 5)
	local oido = H.oido(0, "^golpe_stone")
	igual(#H.oido(0, "^muerde"), 1, "mordiscos")
	cierto(math.abs(H.oido(0, "^muerde")[1].t - oido[1].t) < 0.001, "el mordisco no va con el primer golpe")
	for i = 2, #oido do
		cierto(oido[i].nombre ~= oido[i - 1].nombre, "toma repetida en el golpe " .. i)
	end
	local W2 = H.cliente()
	local suma1, suma2 = 0, 0
	for _ = 1, 40 do -- el volumen lleva un azar de ±9 %: se compara la media
		local r = H.roca(W2, { id = "Piedra", hp = 30 })
		local d = H.marca()
		golpes(W2, r, 2, 5)
		local x = H.oido(d, "^golpe_stone")
		suma1 += x[1].vol
		suma2 += x[2].vol
		task.wait(1)
	end
	cierto(suma1 > suma2 * 1.1, "el primero no destaca")
end)

H.case("según cede sube el tono y cruje", function()
	local W = H.cliente()
	golpes(W, H.roca(W, { id = "Granito", hp = 100 }), 16, 5)
	local oido = H.oido(0, "^golpe_stone")
	local a, b = 0, 0
	for i = 1, 4 do
		a += oido[i].tono
		b += oido[#oido - 4 + i].tono
	end
	cierto(b > a * 1.05, "no sube de tono")
	local g = H.oido(0, "^grieta_stone")
	cierto(#g >= 2, "no cruje")
	cierto(g[1].t > oido[7].t, "cruje demasiado pronto")
end)

H.case("el último golpe avisa si Minerales lo dice", function()
	local W = H.cliente()
	golpes(W, H.roca(W, { id = "Hierro", hp = 20 }), 5, 5, function(i)
		return { mineral = "Hierro", nivel = 1, vida = 1 - i / 5, ultimo = i == 5, debil = i == 3 }
	end)
	igual(#H.oido(0, "^cede"), 1, "cede")
	igual(#H.oido(0, "^debil"), 1, "punto débil")
end)

H.case("cada profundidad tiene su golpe, su rotura y su eco", function()
	local vistos = {}
	for nivel = 1, 6 do
		local W = H.cliente()
		local roca = H.roca(W, { id = "Piedra", hp = 10, fila = nivel })
		golpes(W, roca, 6, 5)
		W.sonido.rockBroken(roca.Position, Color3.new(1, 1, 1))
		task.wait(0.8)
		if nivel > 1 then
			cierto(#H.oido(0, "^hondo_golpe_" .. nivel .. "_") >= 2, "golpe de la capa " .. nivel)
		end
		igual(#H.oido(0, "^hondo_rotura_" .. nivel .. "_"), 1, "rotura de la capa " .. nivel)
		local eco = W.sonido.contactOutput:FindFirstChild("EcoCapa")
		cierto(not vistos[eco.WetLevel], "eco repetido en la capa " .. nivel)
		vistos[eco.WetLevel] = true
		cierto(eco.DecayTime >= 1 and eco.DecayTime <= 3, "cola")
	end
end)

H.case("la rareza se oye: brillo al picar y remate al romper, en el tono de la zona", function()
	local W = H.cliente()
	local Fields = W.require("shared/Config/Fields")
	for _, field in Fields do
		for r, rock in field.rocks do
			task.wait(1)
			local desde = H.marca()
			local roca = H.roca(W, { id = rock.id, hp = 10 })
			golpes(W, roca, 5, 5)
			W.sonido.rockBroken(roca.Position, rock.color)
			task.wait(2.5)
			igual(#H.oido(desde, "^rareza_" .. r .. "_"), if r >= 2 then 1 else 0, rock.id .. " rareza " .. r)
			cierto((#H.oido(desde, "^brillo_" .. r) > 0) == (r >= 3), rock.id .. " brillo")
			if r >= 2 then
				cierto(#H.oido(desde, "^inst_") > 0, rock.id .. " sin su melodía")
				H.near(H.oido(desde, "^rareza_")[1].tono, 2 ^ (W.require("shared/Firmas").keyOf(rock.id) / 12), 1e-6, "tono de " .. rock.id)
			end
			roca:Destroy()
			task.wait(6)
		end
	end
end)

H.case("la racha sube y cada diez remata", function()
	local W = H.cliente()
	local tonos = {}
	for i = 1, 12 do
		local roca = H.roca(W, { id = "Piedra", hp = 5 })
		golpes(W, roca, 2, 5)
		local desde = H.marca()
		W.sonido.rockBroken(roca.Position, Color3.new(1, 1, 1))
		igual(W.sonido.streak(), i, "racha")
		task.wait(0.5)
		local r = H.oido(desde, "^racha$")
		igual(#r, if i == 1 or i == 10 then 0 elseif i == 11 then 1 else 1, "nota de la racha " .. i)
		igual(#H.oido(desde, "^racha_10"), if i == 10 then 1 else 0, "remate " .. i)
		if r[1] then
			tonos[i] = r[1].tono
		end
	end
	for i = 3, 9 do
		cierto(tonos[i] > tonos[i - 1], "la racha no sube en " .. i)
	end
	cierto(tonos[11] < tonos[9], "tras el remate no vuelve a empezar")
end)

H.case("lo que rompen otros va bajo y no se amontona", function()
	local W = H.cliente()
	for i = 1, 20 do
		W.sonido.rockBroken(Vector3.new(i, 0, 30), Color3.new(1, 1, 1), { mio = false, mineral = "Piedra", material = "stone", nivel = 1 })
		task.wait(0.02)
	end
	local ajenas = H.oido(0, "^rotura_stone")
	cierto(#ajenas >= 3 and #ajenas <= 6, "ajenas: " .. #ajenas)
	for _, x in ajenas do
		cierto(x.vol < 0.56 * 0.45, "demasiado fuerte: " .. x.vol)
	end
	igual(#H.oido(0, "^hondo") + #H.oido(0, "^racha"), 0, "adornos de otro")
	igual(W.sonido.streak(), 0, "racha ajena")
end)

H.case("rocas especiales: helada, perla, gigante y mini", function()
	local W = H.cliente()
	golpes(W, H.roca(W, { id = "Cobalto", hp = 10, atributos = { Ice = 3 } }), 2, 5)
	igual(#H.oido(0, "^golpe_ice"), 2, "helada")
	task.wait(1)
	local d = H.marca()
	golpes(W, H.roca(W, { id = "Piedra", hp = 10, atributos = { Pearl = true } }), 2, 5)
	igual(#H.oido(d, "^golpe_shell"), 2, "perla")
	task.wait(1)
	local tono = {}
	for _, cual in { "Giant", "Mini" } do
		d = H.marca()
		golpes(W, H.roca(W, { id = "Piedra", hp = 10, atributos = { [cual] = true } }), 1, 5)
		tono[cual] = H.oido(d, "^golpe_stone")[1].tono
		task.wait(1)
	end
	cierto(tono.Giant < 0.9 and tono.Mini > 1, "tamaños")
end)

H.case("grietas de una etapa y gemas que llegan", function()
	local W = H.cliente()
	local roca = H.roca(W, { id = "Oro", hp = 30 })
	golpes(W, roca, 3, 5)
	local d = H.marca()
	for etapa = 1, 3 do
		W.sonido.stage("metal", etapa, roca.Position)
		task.wait(0.3)
	end
	igual(#H.oido(d, "^grieta_gold"), 3, "usa el material de tu roca")
	igual(#H.oido(d, "^etapa"), 3, "golpe grave")
	d = H.marca()
	for i = 1, 6 do
		W.sonido.collect(i, 1)
	end
	task.wait(1)
	local gemas = H.oido(d, "^recoge")
	igual(#gemas, 6, "gemas")
	for i = 2, 6 do
		cierto(gemas[i].tono > gemas[i - 1].tono, "no sube la gema " .. i)
	end
end)

H.case("motor y roce: entran, siguen el material y se callan", function()
	local W = H.cliente()
	local roca = H.roca(W, { id = "Hierro", hp = 100 })
	for i = 1, 60 do
		W.sonido.setDrilling(true, 5, "hand", { carga = 1, taladro = 9 })
		if i % 6 == 1 then
			roca:SetAttribute("HP", 100 - i)
			W.sonido.hit(roca)
		end
		task.wait(1 / 30)
	end
	igual(#H.oido(0, "^motor_3"), 1, "un solo motor")
	igual(#H.oido(0, "^roce_metal"), 1, "un solo roce")
	local motor = H.oido(0, "^motor_3")[1].sound
	cierto(motor.IsPlaying and motor.Volume > 0.1, "motor callado")
	for _ = 1, 30 do
		W.sonido.setDrilling(false, 5, "hand")
		task.wait(1 / 30)
	end
	cierto(not motor.IsPlaying, "el motor sigue sonando")
	igual(#H.oido(0, "^taladro_arranca"), 1, "arranque")
	igual(#H.oido(0, "^taladro_para"), 1, "parada")
end)

H.case("sin fatiga: tras un minuto sin parar baja y tras descansar vuelve", function()
	local W = H.cliente()
	local roca = H.roca(W, { id = "Piedra", hp = 1e6 })
	local function media(d)
		local s, l = 0, H.oido(d, "^golpe_stone")
		for _, x in l do
			s += x.vol
		end
		return s / #l
	end
	local d = H.marca()
	for _ = 1, 25 do W.sonido.hit(roca) task.wait(0.2) end
	local al_empezar = media(d)
	for _ = 1, 300 do W.sonido.hit(roca) task.wait(0.2) end
	d = H.marca()
	for _ = 1, 25 do W.sonido.hit(roca) task.wait(0.2) end
	local cansado = media(d)
	local agudos = W.sonido.contactOutput:FindFirstChild("Descanso").HighGain
	cierto(cansado < al_empezar * 0.8, "no baja")
	cierto(agudos <= -3.9, "los agudos siguen igual")
	task.wait(40)
	d = H.marca()
	for _ = 1, 10 do W.sonido.hit(roca) task.wait(0.2) end
	cierto(media(d) > cansado * 1.2, "no se recupera")
end)

-- Con el módulo de verdad del lote de Minerales, si está en su carpeta.
if SOURCES["shared/PicarEventos"] then
	H.case("con los eventos de Minerales: muerde, cede y no confunde los golpes de otros", function()
		local W = H.cliente()
		local Eventos = W.require("shared/PicarEventos")
		Eventos.usar({ pintar = function(info)
			W.sonido.hit(info.roca, info.posicion, info)
		end })
		local roca = H.roca(W, { id = "Hierro", hp = 20, fila = 3 })
		for i = 1, 5 do
			local info = Eventos.fichaGolpe(roca, roca.Position, Vector3.new(0, 0, 1), { mio = true, fuente = "mano", potencia = 4, debil = i == 2, enCamino = 1 })
			W.sonido.hit(info.roca, info.posicion, info)
			roca:SetAttribute("HP", 20 - i * 4)
			if i == 3 then -- un robot pica al lado
				Eventos.golpe(H.roca(W, { id = "Oro", hp = 50, posicion = Vector3.new(12, 4, 0) }), Vector3.new(12, 4, 0), Vector3.new(0, 0, 1), { fuente = "robot", mio = false, potencia = 1 })
			end
			task.wait(0.2)
		end
		igual(#H.oido(0, "^golpe_metal"), 5, "tus golpes")
		igual(#H.oido(0, "^muerde"), 1, "mordiscos")
		igual(#H.oido(0, "^cede"), 1, "último golpe")
		igual(#H.oido(0, "^debil"), 1, "punto débil")
		local otro = H.oido(0, "^golpe_gold")
		igual(#otro, 1, "golpe del robot")
		cierto(otro[1].vol < 0.4 * 0.45, "el robot suena igual de fuerte que tú")
		local autor = Eventos.autor(roca.Position)
		local info = Eventos.fichaRotura(roca.Position, Color3.new(1, 1, 1), { mineral = "Hierro", nivel = 3 }, autor)
		info.racha = 4
		local d = H.marca()
		W.sonido.rockBroken(roca.Position, Color3.new(1, 1, 1), info)
		task.wait(1)
		igual(#H.oido(d, "^rotura_metal"), 1, "rotura")
		igual(#H.oido(d, "^hondo_rotura_3"), 1, "rotura de la capa 3")
		igual(#H.oido(d, "^rareza_2"), 1, "remate de lo poco común")
	end)
end
