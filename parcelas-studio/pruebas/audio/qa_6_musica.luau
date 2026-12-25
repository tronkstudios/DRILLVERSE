-- Música por zona (MusicController): qué suena en cada sitio, las dos mezclas, los descansos y la bajada por las
-- cuevas de verdad (cuevas_reales.luau, sacado del lugar guardado). El eco y el filtro solo guardan sus valores.
local REAL = loadstring(SOURCES["pruebas/cuevas_reales"])()
local ZONAS = { "pradera", "setas", "coral", "cantera", "cristal", "mina", "hielo", "volcan", "ruinas", "islas", "chatarra", "tormenta" }
local PLAZA = Vector3.new(0, 12, 0)

local function juego(o)
	o = o or {}
	local W = H.cliente({ posicion = o.desde or PLAZA })
	local mapa = Instance.new("Folder", W.workspace)
	mapa.Name = "Map"
	local campos = W.require("shared/Config/Fields")
	for id, campo in campos do
		local parcela = Instance.new("Model", mapa)
		parcela.Name = campo.name
		if not o.sinAtributo and id ~= 10 then
			parcela:SetAttribute("Cueva", 12) -- lo pone MinaNiveles; la zona 10 no tiene cueva
		end
	end
	if not o.sinCajas then
		for _, c in REAL.cajas do
			local caja = Instance.new("Part", mapa)
			caja.Name, caja.Position, caja.Size = "Zona", Vector3.new(c[3], c[4], c[5]), Vector3.new(c[6], c[7], c[8])
			caja:SetAttribute("Parcela", c[1])
			caja:SetAttribute("Galeria", c[2])
			caja:AddTag("CuevaZona")
		end
	end
	if o.antes then
		o.antes(W)
	end
	local M = W.control("MusicController")
	local J = { W = W, M = M, campos = campos }
	function J.ir(x, y, z)
		W.yo.Character.HumanoidRootPart.Position = if y then Vector3.new(x, y, z) else x
	end
	function J.zona(id, dy) -- de pie en el centro, dy studs por debajo del suelo de la puerta
		J.ir(campos[id].center + Vector3.new(0, 3 - (dy or 0), 0))
	end
	function J.suena()
		local lugar, sonido, lado = M.current()
		return lugar, if sonido then tostring(sonido.SoundId):match("([^/]+)%.%w+$") or sonido.SoundId else nil, lado, sonido
	end
	function J.pica(segundos)
		local roca = H.roca(W, { id = "Piedra", hp = 1e6 })
		local fin = CLOCK.now + segundos
		while CLOCK.now < fin do
			W.sonido.hit(roca)
			task.wait(0.22)
		end
	end
	-- Lo que se oye ahora mismo de música: { archivo = volumen }
	function J.mezcla()
		local r = {}
		for s in ABIERTOS do
			if s.IsPlaying and tostring(s.Name):find("^Musica") and s.Volume > 0.001 then
				local n = tostring(s.SoundId):match("([^/]+)%.%w+$") or s.SoundId
				r[n] = math.max(r[n] or 0, s.Volume)
			end
		end
		return r
	end
	M.start()
	task.wait(0.05)
	return J
end
local function cuantos(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

if INSTALADOS then
	H.case("cada zona pone la suya, en calma, y la plaza también", function()
		local J = juego()
		task.wait(4)
		local lugar, archivo = J.suena()
		igual(lugar, "hub", "sitio")
		igual(archivo, "mus_plaza", "plaza")
		for id = 1, 12 do
			J.zona(id)
			task.wait(6)
			lugar, archivo = J.suena()
			igual(archivo, "mus_" .. ZONAS[id] .. "_calma", "zona " .. id)
			local suena = J.mezcla()
			igual(cuantos(suena), 1, "pistas a la vez en la zona " .. id)
			H.near(suena[archivo], 0.38, 0.01, "volumen de la zona " .. id)
			J.ir(PLAZA)
			task.wait(12)
			igual(select(2, J.suena()), "mus_plaza", "de vuelta de la zona " .. id)
		end
		igual(#H.oido(0, "^01$"), 0, "la pista única de antes")
	end)

	H.case("al picar entra la viva por el mismo segundo y al parar vuelve la calma", function()
		local J = juego()
		J.zona(2)
		task.wait(20)
		J.pica(1.5)
		igual(select(3, J.suena()), "calma", "con seis golpes")
		J.pica(6)
		local _, archivo, lado, viva = J.suena()
		igual(archivo, "mus_setas_viva", "picando")
		igual(lado, "viva", "mezcla")
		H.near(viva.TimePosition, 26.2, 0.5, "segundo por el que va")
		J.pica(3)
		local suena = J.mezcla()
		igual(cuantos(suena), 1, "pistas a la vez")
		H.near(suena.mus_setas_viva, 0.44, 0.01, "volumen")
		task.wait(4)
		igual(select(3, J.suena()), "viva", "buscando la siguiente roca")
		task.wait(8)
		local _, otro, calma, sonido = J.suena()
		igual(otro, "mus_setas_calma", "paseando")
		igual(calma, "calma", "mezcla")
		H.near(sonido.TimePosition, CLOCK.now - 1000 - 1.1, 3, "segundo por el que va")
		task.wait(5)
		igual(cuantos(J.mezcla()), 1, "pistas a la vez")
	end)

	H.case("durante el cruce de calma a viva el volumen no se hunde ni las dos se separan", function()
		local J = juego()
		J.zona(8)
		task.wait(10)
		local minimo, desfase = 1, 0
		task.spawn(function()
			while CLOCK.now < 1022 do
				task.wait(0.05)
				local suma, pos = 0, {}
				for s in ABIERTOS do
					if s.IsPlaying and tostring(s.Name):find("^Musica") and s.Volume > 0.02 then
						suma += s.Volume
						table.insert(pos, s.TimePosition)
					end
				end
				if CLOCK.now > 1012 then
					minimo = math.min(minimo, suma)
				end
				if pos[2] then
					desfase = math.max(desfase, math.abs(pos[1] - pos[2]))
				end
			end
		end)
		J.pica(12)
		cierto(minimo > 0.3, "se hunde hasta " .. minimo)
		cierto(desfase < 0.02, "van separadas " .. desfase .. " s")
	end)

	H.case("entre zonas la nueva espera a que se vaya la vieja", function()
		local J = juego()
		J.zona(5)
		task.wait(15)
		J.zona(6)
		local peor = 0
		for _ = 1, 100 do
			task.wait(0.05)
			local a = J.mezcla()
			peor = math.max(peor, math.min(a.mus_cristal_calma or 0, a.mus_mina_calma or 0))
		end
		cierto(peor < 0.12, "suenan juntas a " .. peor)
		H.near(J.mezcla().mus_mina_calma, 0.38, 0.02, "la nueva")
	end)

	H.case("cada zona sigue por donde iba al volver", function()
		local J = juego()
		J.zona(3)
		task.wait(40)
		local antes = select(4, J.suena()).TimePosition
		J.zona(4)
		task.wait(10)
		J.zona(3)
		task.wait(3)
		H.near(select(4, J.suena()).TimePosition, antes + 1.5, 1.6, "segundo")
	end)

	H.case("al acabar descansa entre 20 y 40 s y vuelve a empezar", function()
		local J = juego()
		J.zona(1)
		task.wait(1)
		local dura = ARCHIVOS["rbxasset://sounds/drillverse_2512/mus_pradera_calma.ogg"]
		local fin
		for _ = 1, 4000 do
			task.wait(0.1)
			if cuantos(J.mezcla()) == 0 and CLOCK.now > 1020 then
				fin = CLOCK.now
				break
			end
		end
		cierto(fin and math.abs(fin - 1000 - dura) < 3, "no acaba a su hora")
		for _ = 1, 600 do
			task.wait(0.1)
			if cuantos(J.mezcla()) > 0 then
				break
			end
		end
		local callada = CLOCK.now - fin
		cierto(callada > 19 and callada < 42, "descansa " .. callada .. " s")
		cierto(select(4, J.suena()).TimePosition < 1.5, "no vuelve al principio")
		igual(select(2, J.suena()), "mus_pradera_calma", "pieza")
	end)

	H.case("las 11 cuevas de verdad: entrada, filtro por capas y pieza de cueva en el tono de la zona", function()
		local KEYS = { 0, -3, 2, 3, -5, -1, -6, -4, 4, -6, -2, 1 }
		for id = 1, 12 do
			local J = juego()
			local c = J.campos[id].center
			local filtro = J.W.sonido.musicOutput:FindFirstChild("Hondura")
			local lado = if J.campos[id].entry == "E" then 1 else -1
			for d = 100, 0, -4 do -- entra andando por la puerta
				J.ir(c + Vector3.new(lado * d, 3, 0))
				task.wait(0.25)
			end
			task.wait(4)
			local dentro, capa = J.M.mine()
			if id == 10 then
				igual(dentro, false, "la zona 10 no tiene cueva")
				igual(#H.oido(0, "^mina_entra"), 0, "entrada en la zona 10")
				J.zona(id, 24)
				task.wait(4)
				igual(select(2, J.suena()), "mus_islas_calma", "zona 10")
				continue
			end
			igual(dentro, true, "dentro de la " .. id)
			igual(capa, 1, "capa al entrar en la " .. id)
			igual(#H.oido(0, "^mina_entra"), 1, "golpe de la entrada en la " .. id)
			igual(select(2, J.suena()), "mus_" .. ZONAS[id] .. "_calma", "capa 1 de la " .. id)
			local agudos = filtro.HighGain
			for n = 2, 6 do
				J.zona(id, 12 * (n - 1))
				task.wait(6)
				local _, ahora = J.M.mine()
				igual(ahora, n, "capa en la " .. id)
				local lugar, archivo, _, sonido = J.suena()
				igual(lugar, if n >= 3 then "cueva" else J.campos[id].theme, "sitio, capa " .. n .. " de la " .. id)
				igual(archivo, if n >= 3 then "mus_cueva" else "mus_" .. ZONAS[id] .. "_calma", "pieza, capa " .. n .. " de la " .. id)
				if n >= 3 then
					H.near(sonido.PlaybackSpeed, 2 ^ (KEYS[id] / 12), 1e-6, "tono de la cueva " .. id)
				end
				cierto(filtro.HighGain < agudos - 0.5, "la capa " .. n .. " no suena más honda")
				agudos = filtro.HighGain
			end
			J.zona(id, 57) -- donde midió Codex
			task.wait(1)
			local _, fondo = J.M.mine()
			cierto(fondo >= 5, "a 57 studs marca " .. tostring(fondo))
			igual(#H.oido(0, "^mina_entra"), 1, "golpes de entrada bajando la " .. id)
			J.zona(id, 0)
			task.wait(8)
			igual(select(2, J.suena()), "mus_" .. ZONAS[id] .. "_calma", "de vuelta arriba en la " .. id)
			H.near(filtro.HighGain, -11 * 0.12, 0.2, "filtro arriba")
			J.ir(PLAZA)
			task.wait(10)
			H.near(filtro.HighGain, 0, 0.01, "filtro fuera")
		end
	end)

	H.case("saltar en una capa no cambia la música, y basta con las cajas o con el atributo", function()
		for _, o in { { sinCajas = true }, { sinAtributo = true } } do
			local J = juego(o)
			J.zona(7, 24)
			task.wait(5)
			igual(select(2, J.suena()), "mus_cueva", if o.sinCajas then "solo con el atributo" else "solo con las cajas")
			for i = 1, 40 do
				J.zona(7, 24 - (if i % 3 == 0 then 7.2 else 0))
				task.wait(0.2)
				igual(select(2, J.M.mine()), 3, "capa al saltar")
			end
		end
	end)

	H.case("abajo se turnan la de cueva y la de la zona, y la segunda sigue al subir", function()
		local J = juego()
		J.zona(9, 36)
		task.wait(5)
		local orden, ultimo, dentroDe = {}, nil, nil
		for _ = 1, 5000 do
			task.wait(0.1)
			local _, archivo, _, sonido = J.suena()
			if archivo ~= ultimo then
				ultimo = archivo
				if archivo then
					table.insert(orden, archivo)
				end
			end
			if #orden == 2 and archivo and sonido.TimePosition > 20 and not dentroDe then
				dentroDe = sonido
				J.zona(9, 0)
				task.wait(3)
				igual(select(4, J.suena()), sonido, "al subir se corta la pieza de la zona")
				cierto(sonido.TimePosition > 22, "vuelve a empezar")
				break
			end
		end
		cierto(dentroDe, "no llega a la segunda pieza")
		igual(table.concat(orden, " "), "mus_cueva mus_ruinas_calma", "orden")
		J.zona(9, 36)
		task.wait(5)
		igual(select(2, J.suena()), "mus_cueva", "al bajar otra vez")
	end)

	H.case("viajar de una cueva a otra afina la pieza; llegar de viaje no da el golpe de la entrada", function()
		local J = juego()
		J.zona(3, 36)
		task.wait(8)
		H.near(select(4, J.suena()).PlaybackSpeed, 2 ^ (2 / 12), 1e-6, "zona 3")
		J.zona(8, 36)
		task.wait(8)
		igual(select(2, J.suena()), "mus_cueva", "pieza")
		H.near(select(4, J.suena()).PlaybackSpeed, 2 ^ (-4 / 12), 1e-6, "zona 8")
		igual(cuantos(J.mezcla()), 1, "pistas a la vez")
		igual(#H.oido(0, "^mina_entra"), 0, "golpes de entrada")
	end)

	H.case("menú, hangar, jefe y zona nueva", function()
		local J = juego({ antes = function(W) W.control("MusicController").setScene("menu") end })
		task.wait(3)
		igual(select(2, J.suena()), "mus_menu", "menú")
		J.M.setScene(nil)
		task.wait(5)
		igual(select(2, J.suena()), "mus_plaza", "plaza")
		J.M.setRoom("hangar")
		task.wait(6)
		igual(select(2, J.suena()), "mus_hangar", "hangar")
		J.M.setRoom(nil)
		task.wait(6)
		igual(select(2, J.suena()), "mus_plaza", "al salir del hangar")
		J.M.welcome("coral")
		task.wait(6)
		igual(select(2, J.suena()), "mus_coral_calma", "zona recién abierta")
		J.zona(3)
		task.wait(3)
		cierto(select(4, J.suena()).TimePosition > 5, "al llegar vuelve a empezar")
		J.ir(PLAZA)
		task.wait(40)
		igual(select(2, J.suena()), "mus_plaza", "al volver")
	end)

	H.case("Navidad: la plaza cambia de pieza y las zonas siguen con la suya", function()
		local J = juego({ antes = function(W) W.service("ReplicatedStorage"):SetAttribute("NavidadActiva", true) end })
		task.wait(4)
		igual(select(2, J.suena()), "mus_navidad", "plaza en Navidad")
		J.zona(7)
		task.wait(6)
		igual(select(2, J.suena()), "mus_hielo_calma", "zona 7 en Navidad")
	end)

	H.case("con la música en cero se para, no cambia, y sigue por donde iba", function()
		local J = juego()
		J.zona(12)
		task.wait(20)
		J.W.sonido.setVolume("music", 0)
		task.wait(1)
		local antes = select(4, J.suena()).TimePosition
		igual(cuantos(J.mezcla()), 0, "suena algo")
		J.pica(6)
		task.wait(20)
		igual(cuantos(J.mezcla()), 0, "suena algo después")
		J.W.sonido.setVolume("music", 0.7)
		task.wait(1)
		H.near(select(4, J.suena()).TimePosition, antes + 1, 0.7, "segundo")
	end)

	H.case("un archivo que no carga no deja la zona muda ni se vuelve a pedir", function()
		local ruta = "rbxasset://sounds/drillverse_2512/mus_setas_calma.ogg"
		local dura = ARCHIVOS[ruta]
		ARCHIVOS[ruta] = nil
		local J = juego()
		J.zona(2)
		task.wait(40)
		local d = H.marca()
		task.wait(120)
		igual(#H.oido(d, "^mus_setas_calma"), 0, "vuelve a pedirla")
		ARCHIVOS[ruta] = dura
	end)

	-- El Studio local del 25-12 a las 06:51: 408 sonidos propios, el banco de Codex y ninguna de las 29 músicas.
	local LOCAL = "rbxasset://sounds/drillverse_arte_2412/01.mp3"
	local function conBancoDeAntes(faltan, fn)
		CODEX, H.faltan, ARCHIVOS[LOCAL] = true, faltan, 90
		local ok, fallo = pcall(fn)
		CODEX, H.faltan, ARCHIVOS[LOCAL] = false, nil, nil
		if not ok then
			error(fallo, 0)
		end
	end
	local function hasta(J, archivo, limite) -- segundos que tarda en ser esa la que suena
		local t0 = CLOCK.now
		while select(2, J.suena()) ~= archivo or not select(4, J.suena()).IsPlaying do
			if CLOCK.now - t0 > limite then
				error(archivo .. " no suena en " .. limite .. " s; suena " .. tostring(select(2, J.suena())), 0)
			end
			task.wait(0.05)
		end
		return CLOCK.now - t0
	end

	H.case("instalación de antes, sin las 29: la música anterior entra al momento, y no se piden las que no están", function()
		conBancoDeAntes("/mus_", function()
			local J = juego()
			local tarda = hasta(J, "01", 1)
			cierto(tarda < 0.5, "tarda " .. tarda)
			local sonido = select(4, J.suena())
			for id = 1, 12 do
				J.zona(id)
				task.wait(5)
				igual(select(4, J.suena()), sonido, "se corta en la zona " .. id)
			end
			J.zona(4, 36)
			task.wait(5)
			igual(select(4, J.suena()), sonido, "se corta en la cueva")
			J.ir(PLAZA)
			task.wait(5)
			local pedidas = 0
			for _, id in J.W.pedidos do
				if id:find("/mus_", 1, true) then
					pedidas += 1
				end
			end
			igual(pedidas, 1, "archivos de música pedidos (solo el testigo)")
			igual(#H.oido(0, "^mus_"), 0, "pistas que no existen")
			local d = H.marca()
			J.pica(1)
			cierto(#H.oido(d, "^muerde") == 1 and #H.oido(d, "^golpe_stone") > 0, "los golpes propios dejan de sonar")
			cierto(cuantos(J.mezcla()) == 1, "música")
		end)
	end)

	H.case("si falta una sola pista, la siguiente entra enseguida y las demás no cambian", function()
		conBancoDeAntes("mus_setas_calma", function()
			local J = juego()
			hasta(J, "mus_plaza", 1)
			J.zona(2)
			local tarda = hasta(J, "01", 4)
			cierto(tarda < 2.6, "tarda " .. tarda) -- 1,1 s son los de siempre entre zona y zona
			J.zona(3)
			hasta(J, "mus_coral_calma", 3)
		end)
		conBancoDeAntes("mus_setas_viva", function()
			local J = juego()
			J.zona(2)
			hasta(J, "mus_setas_calma", 4)
			local sonido = select(4, J.suena())
			J.pica(8)
			igual(select(4, J.suena()), sonido, "al picar se corta la única que hay")
			J.zona(3)
			task.spawn(J.pica, 12)
			hasta(J, "mus_coral_viva", 5)
			J.zona(2) -- llega picando: pediría la viva, que no está
			local tarda = hasta(J, "mus_setas_calma", 4)
			cierto(tarda < 2.6, "llegar picando tarda " .. tarda)
		end)
	end)

	H.case("si nadie contesta por el testigo, la música empieza igual", function()
		local function mudo(W)
			local content = W.service("ContentProvider")
			function content:PreloadAsync(lista)
				if tostring(lista[1].SoundId):find("/mus_", 1, true) then
					task.wait(1e6)
				end
			end
		end
		local tarda = hasta(juego({ antes = mudo }), "mus_plaza", 5)
		cierto(tarda < 2.1, "tarda " .. tarda)
		conBancoDeAntes("/mus_", function()
			hasta(juego({ antes = mudo }), "01", 15)
		end)
	end)

	H.case("el panel del hangar pone su música al abrirse y la quita al cerrarse, lo cierre quien lo cierre", function()
		local J = juego()
		local avisos = J.W.require("shared/Mecha/MecaEventos")
		hasta(J, "mus_plaza", 1)
		task.wait(20)
		avisos.emitir("hangar_abrir", { origen = "consola" })
		cierto(hasta(J, "mus_hangar", 4) < 2.1, "tarda en entrar")
		task.wait(10)
		avisos.emitir("hangar_cerrar", { origen = "consola" })
		cierto(hasta(J, "mus_plaza", 4) < 2.1, "tarda en volver")
		H.near(select(4, J.suena()).TimePosition, 20, 1.5, "la plaza sigue por donde iba")
		task.wait(3)
		local sonido = select(4, J.suena())
		avisos.emitir("hangar_abrir", { origen = "hud" }) -- abrir y cerrar sin querer
		task.wait(0.6)
		avisos.emitir("hangar_cerrar", { origen = "hud" })
		task.wait(5)
		igual(select(4, J.suena()), sonido, "abrir y cerrar deprisa cambia de pista")
		cierto(sonido.IsPlaying and sonido.Volume > 0.3, "se queda baja: " .. sonido.Volume)
		J.zona(4, 36)
		task.wait(6)
		igual(select(2, J.suena()), "mus_cueva", "cueva")
		avisos.emitir("hangar_abrir", { origen = "hud" })
		hasta(J, "mus_hangar", 4)
		task.wait(4)
		avisos.emitir("hangar_cerrar", { origen = "hud" })
		hasta(J, "mus_cueva", 4)
		conBancoDeAntes("/mus_", function()
			local K = juego()
			hasta(K, "01", 1)
			local otra = select(4, K.suena())
			K.W.require("shared/Mecha/MecaEventos").emitir("hangar_abrir", { origen = "hud" })
			task.wait(5)
			igual(select(4, K.suena()), otra, "con el banco de antes se corta")
			cierto(otra.IsPlaying and otra.Volume > 0.2, "con el banco de antes se calla")
		end)
	end)

	-- Bienvenida: 1,5 s después de abrir una zona suena 30 s su música aunque no estés en ella.
	local function panel(J, que)
		J.W.require("shared/Mecha/MecaEventos").emitir("hangar_" .. que, { origen = "hud" })
	end

	H.case("hangar durante la bienvenida: manda el hangar, y al cerrarlo sigue la bienvenida por donde iba", function()
		local J = juego()
		hasta(J, "mus_plaza", 1)
		J.M.welcome("coral")
		hasta(J, "mus_coral_calma", 6)
		task.wait(5)
		local iba = select(4, J.suena()).TimePosition
		panel(J, "abrir")
		cierto(hasta(J, "mus_hangar", 4) < 2.5, "tarda en entrar")
		task.wait(5)
		panel(J, "cerrar")
		cierto(hasta(J, "mus_coral_calma", 4) < 2.5, "tarda en volver")
		H.near(select(4, J.suena()).TimePosition, iba, 2.5, "sigue por donde iba")
		hasta(J, "mus_plaza", 25) -- a los 31,5 s se acaba
	end)

	H.case("hangar abierto antes de que empiece la bienvenida, y cerrado cuando ya ha pasado", function()
		local J = juego()
		hasta(J, "mus_plaza", 1)
		task.wait(4)
		J.M.welcome("coral")
		task.wait(0.5)
		panel(J, "abrir")
		cierto(hasta(J, "mus_hangar", 4) < 2.5, "tarda en entrar")
		local d = H.marca()
		task.wait(35)
		igual(H.nombres(d, "^mus_coral"), "", "la bienvenida pisa el hangar")
		igual(select(2, J.suena()), "mus_hangar", "hangar")
		panel(J, "cerrar")
		cierto(hasta(J, "mus_plaza", 4) < 2.5, "tarda en volver")
		igual(H.nombres(d, "^mus_coral"), "", "la bienvenida vuelve cuando ya había pasado")
		-- Y si mientras tanto has llegado a otra zona, manda la zona.
		J.M.welcome("coral")
		task.wait(3)
		panel(J, "abrir")
		hasta(J, "mus_hangar", 4)
		J.zona(7)
		task.wait(3)
		panel(J, "cerrar")
		hasta(J, "mus_hielo_calma", 4)
	end)

	H.case("aviso de zona nueva con el hangar ya abierto: no lo quita, llegue cuando llegue", function()
		local J = juego()
		hasta(J, "mus_plaza", 1)
		task.wait(3)
		panel(J, "abrir")
		hasta(J, "mus_hangar", 4)
		task.wait(6)
		local sonido, d = select(4, J.suena()), H.marca()
		local function sigue(segundos, que)
			for _ = 1, segundos * 10 do
				task.wait(0.1)
				cierto(select(4, J.suena()) == sonido and sonido.IsPlaying and sonido.Volume > 0.3, que .. ": suena " .. tostring(select(2, J.suena())))
			end
		end
		J.M.welcome("coral")
		sigue(12, "con el aviso")
		-- Se cierra con tiempo por delante: entra la de la zona nueva y, al acabar, la del sitio.
		panel(J, "cerrar")
		cierto(hasta(J, "mus_coral_calma", 4) < 3.5, "tarda en entrar la de la zona nueva")
		hasta(J, "mus_plaza", 24)
		-- Se cierra cuando ya casi no queda: directo a la del sitio, sin un trozo suelto de la otra.
		task.wait(4)
		panel(J, "abrir")
		hasta(J, "mus_hangar", 4)
		task.wait(4)
		sonido, d = select(4, J.suena()), H.marca()
		J.M.welcome("quarry")
		sigue(26, "con el segundo aviso")
		panel(J, "cerrar")
		cierto(hasta(J, "mus_plaza", 4) < 3.5, "tarda en volver la del sitio")
		task.wait(8)
		igual(H.nombres(d, "^mus_cantera"), "", "trozo suelto de la bienvenida")
		-- Dos avisos seguidos con el panel abierto: al cerrar manda el último.
		panel(J, "abrir")
		hasta(J, "mus_hangar", 4)
		task.wait(3)
		sonido = select(4, J.suena())
		J.M.welcome("quarry")
		sigue(3, "con el tercer aviso")
		J.M.welcome("ice")
		sigue(5, "con el cuarto aviso")
		panel(J, "cerrar")
		hasta(J, "mus_hielo_calma", 4)
	end)

	H.case("abrir y cerrar el hangar muchas veces seguidas en la bienvenida: acaba una sola pista", function()
		for _, final in { "abrir", "cerrar" } do
			local J = juego()
			hasta(J, "mus_plaza", 1)
			J.M.welcome("coral")
			hasta(J, "mus_coral_calma", 6)
			for i = 1, 14 do
				panel(J, if i % 2 == 1 then "abrir" else "cerrar")
				task.wait(0.15 + 0.11 * i)
				cierto(cuantos(J.mezcla()) <= 2, "más de dos pistas a la vez")
			end
			panel(J, final)
			hasta(J, if final == "abrir" then "mus_hangar" else "mus_coral_calma", 6)
			task.wait(3)
			igual(cuantos(J.mezcla()), 1, "pistas al acabar con " .. final)
		end
	end)

	H.case("con la música en silencio, abrir y cerrar el hangar en la bienvenida no hace sonar nada", function()
		local J = juego()
		hasta(J, "mus_plaza", 1)
		task.wait(3)
		J.W.sonido.setVolume("music", 0)
		task.wait(1)
		local d = H.marca()
		J.M.welcome("coral")
		for _, que in { "abrir", "cerrar", "abrir" } do
			task.wait(4)
			igual(cuantos(J.mezcla()), 0, "se oye algo antes de " .. que)
			panel(J, que)
		end
		task.wait(4)
		igual(cuantos(J.mezcla()), 0, "se oye algo")
		igual(H.nombres(d, "^mus_"), "", "pistas que arrancan en silencio")
		J.W.sonido.setVolume("music", 0.7) -- al devolverle el volumen, la del sitio en el que estás
		hasta(J, "mus_hangar", 4)
		J.W.sonido.setVolume("music", 0)
		task.wait(1)
		panel(J, "cerrar")
		task.wait(4)
		igual(cuantos(J.mezcla()), 0, "se oye algo al cerrar")
		J.W.sonido.setVolume("music", 0.7)
		hasta(J, "mus_coral_calma", 4)
	end)

	H.case("si falta solo mus_hangar, el panel no toca la música: ni se corta ni baja", function()
		conBancoDeAntes("mus_hangar", function()
			local J = juego()
			hasta(J, "mus_plaza", 1)
			local function sigue(donde)
				local sonido = select(4, J.suena())
				local d, minimo = H.marca(), 1
				panel(J, "abrir")
				for _ = 1, 100 do
					task.wait(0.1)
					minimo = math.min(minimo, sonido.Volume)
				end
				panel(J, "cerrar")
				task.wait(3)
				igual(select(4, J.suena()), sonido, "cambia de pista en " .. donde)
				cierto(sonido.IsPlaying and minimo > 0.33, "baja en " .. donde .. ": " .. minimo)
				igual(H.nombres(d, "^01") .. H.nombres(d, "^mus_hangar"), "", "suena otra en " .. donde)
			end
			task.wait(4)
			sigue("la plaza")
			J.zona(3)
			hasta(J, "mus_coral_calma", 4)
			task.wait(4)
			sigue("la zona")
			J.zona(3, 36)
			hasta(J, "mus_cueva", 4)
			task.wait(4)
			sigue("la cueva")
			J.ir(PLAZA)
			hasta(J, "mus_plaza", 12)
			J.M.welcome("quarry")
			hasta(J, "mus_cantera_calma", 6)
			task.wait(4)
			sigue("la bienvenida")
		end)
	end)

	H.case("dos horas por todo el mapa: siempre hay música o descanso, y no se amontonan pistas", function()
		local J = juego()
		local azar, muda, maxima, peor = Random.new(5), 0, 0, 0
		task.spawn(function()
			while CLOCK.now < 1000 + 7200 do
				task.wait(0.5)
				local n = cuantos(J.mezcla())
				maxima = math.max(maxima, n)
				muda = if n == 0 then muda + 0.5 else 0
				peor = math.max(peor, muda)
			end
		end)
		while CLOCK.now < 1000 + 7200 do
			local id = azar:NextInteger(0, 12)
			if id == 0 then
				J.ir(PLAZA)
			else
				J.zona(id, 12 * azar:NextInteger(0, 5))
			end
			if azar:NextNumber() < 0.6 then
				J.pica(azar:NextNumber(3, 60))
			end
			task.wait(azar:NextNumber(5, 130))
		end
		cierto(maxima <= 3, "pistas a la vez: " .. maxima)
		cierto(peor <= 42, "muda " .. peor .. " s seguidos")
		print("    dos horas: " .. #H.oido(0, "^mus_") .. " arranques, hasta " .. maxima .. " pistas en un cruce, silencio más largo " .. peor .. " s")
	end)

	H.case("menú, hangar, jefe, zona nueva, volumen, viajes, picar y muertes a la vez durante tres horas: nunca se queda colgada", function()
		local J = juego({ antes = function(W)
			local carpeta = Instance.new("Folder", W.service("ReplicatedStorage"))
			carpeta.Name = "CombatRemotes"
			local jefe = Instance.new("RemoteEvent", carpeta)
			jefe.Name = "Boss"
		end })
		local azar = Random.new(11)
		local jefe = J.W.service("ReplicatedStorage").CombatRemotes.Boss
		local cuerpo = J.W.yo.Character
		while CLOCK.now < 1000 + 10800 do
			local que = azar:NextInteger(1, 10)
			if que <= 4 then
				J.zona(azar:NextInteger(1, 12), 12 * azar:NextInteger(0, 6))
			elseif que == 5 then
				J.ir(PLAZA)
			elseif que == 6 then
				J.M.setRoom(if azar:NextNumber() < 0.5 then "hangar" else nil)
			elseif que == 7 then
				J.M.setScene(if azar:NextNumber() < 0.3 then "menu" else nil)
			elseif que == 8 then
				J.W.sonido.setVolume("music", if azar:NextNumber() < 0.4 then 0 else 0.7)
			elseif que == 9 then
				J.M.welcome(J.campos[azar:NextInteger(1, 12)].theme)
				jefe.OnClientEvent:Fire(if azar:NextNumber() < 0.5 then "start" else "end", azar:NextInteger(1, 12))
			else
				J.W.yo.Character = nil -- muere y reaparece
				task.wait(azar:NextNumber(0.1, 6))
				J.W.yo.Character = cuerpo
			end
			if azar:NextNumber() < 0.4 then
				J.pica(azar:NextNumber(1, 20))
			end
			task.wait(azar:NextNumber(0.05, 40))
			cierto(cuantos(J.mezcla()) <= 4, "se amontonan pistas")
		end
		-- Se deja todo en su sitio: tiene que volver a sonar lo que toca.
		J.M.setScene(nil)
		J.M.setRoom(nil)
		J.W.sonido.setVolume("music", 0.7)
		for id = 1, 12 do
			jefe.OnClientEvent:Fire("end", id)
		end
		J.ir(PLAZA)
		task.wait(40)
		J.zona(4)
		task.wait(8)
		igual(select(2, J.suena()), "mus_cantera_calma", "después de todo")
		H.near(J.mezcla().mus_cantera_calma, 0.38, 0.01, "volumen después de todo")
	end)
else
	H.case("sin las piezas propias: suena la lista de siempre, con descansos y sin repetirse sin fin", function()
		H.biblioteca, H.dura = not CODEX, 120
		local J = juego()
		J.zona(1)
		task.wait(6)
		local lugar, archivo, _, sonido = J.suena()
		igual(lugar, "meadow", "sitio")
		cierto(sonido, "no suena nada")
		igual(sonido.Looped, false, "se repite sin fin")
		if CODEX then
			igual(archivo, "01", "grabación local")
			J.zona(2)
			task.wait(6)
			igual(select(4, J.suena()), sonido, "la misma pista se corta al cambiar de zona")
		end
		J.zona(4, 36)
		task.wait(6)
		igual(J.suena(), "cueva", "cueva")
		cierto(select(2, J.M.mine()) == 4, "capa")
		-- El hangar no tiene música en la biblioteca: al abrir su panel sigue la que había, no se queda en silencio.
		J.ir(PLAZA)
		task.wait(8)
		sonido = select(4, J.suena())
		cierto(sonido and sonido.IsPlaying, "plaza")
		J.W.require("shared/Mecha/MecaEventos").emitir("hangar_abrir", { origen = "hud" })
		task.wait(5)
		igual(select(4, J.suena()), sonido, "el panel del hangar corta la música")
		H.biblioteca, H.dura = nil, nil
	end)

	H.case("si tampoco se descarga la biblioteca, cada pista se descarta en un segundo y no se vuelve a pedir", function()
		if CODEX then
			return
		end
		local J = juego()
		J.zona(1)
		task.wait(12)
		local d, pedidos = H.marca(), #J.W.pedidos
		task.wait(120)
		igual(H.nombres(d), "", "sigue intentándolo")
		igual(#J.W.pedidos, pedidos, "sigue pidiéndolas")
	end)
end
