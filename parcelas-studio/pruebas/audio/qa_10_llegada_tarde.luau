-- El banco propio que contesta tarde o al que le falta justo el archivo de prueba (josemi, 25-12, 08:39, punto 23: con
-- golpe_stone_1.ogg a 1,28 s se quedaba fuera el banco entero, aunque estuviera instalado).
local AQUI = Vector3.new(0, 4, -8)
local PROPIO = "/drillverse_2512/"

local function propios(desde, patron)
	local n = 0
	for i = desde + 1, #REGISTRO do
		if REGISTRO[i].id:find(PROPIO, 1, true) and (not patron or archivoDe(REGISTRO[i].id):find(patron)) then
			n += 1
		end
	end
	return n
end
-- Arranca como Audio.client, en el mismo orden. patron = lo que tarda.
local function juego(patron, segundos)
	H.tarda = if patron then { patron, segundos, CLOCK.now } else nil
	local ini = CLOCK.now
	local W = H.cliente()
	local J = { W = W, S = W.sonido, ini = ini }
	local remotos = Instance.new("Folder", W.G.game:GetService("ReplicatedStorage"))
	remotos.Name = "MechaRemotes"
	Instance.new("RemoteEvent", remotos).Name = "Event"
	J.sonidos = W.require("shared/Config/Sonidos")
	J.avisos = W.require("shared/Mecha/MecaEventos")
	J.M, J.E, J.mundo = W.control("MusicController"), W.control("SonidoEventos"), W.control("SonidoMundo")
	J.listo = CLOCK.now - ini -- lo que ha tardado en arrancar
	task.spawn(J.S.preload, J.E.mecas)
	J.sonidos.alLlegar(J.E.start)
	J.M.start()
	J.sonidos.alLlegar(J.mundo.start)
	function J.hasta(t)
		task.wait(math.max(ini + t - CLOCK.now, 0))
	end
	function J.pica()
		local roca = H.roca(W, { id = "stone", hp = 10, posicion = AQUI })
		local d = H.marca()
		J.S.hit(roca, AQUI, { mio = true, mineral = "stone", nivel = 1, vida = 0.9 })
		roca:Destroy()
		return d
	end
	return J
end
local function caso(nombre, fn)
	if INSTALADOS then
		H.case(nombre, function()
			fn()
			H.tarda, H.faltan = nil, nil
		end)
	end
end

caso("las 18 combinaciones de josemi: a los 2,6 s y a los 5,6 s se pica con los propios", function()
	for _, que in { "banco", "testigo" } do
		for _, t in { 0, 0.5, 1.1, 1.23, 1.25, 1.26, 1.28, 1.5, 2 } do
			local J = juego(if que == "banco" then "^rbxasset://sounds/drillverse" else "/golpe_stone_1%.", t)
			local texto = que .. " a " .. t
			cierto(J.listo < 1.4, texto .. ": el arranque espera " .. J.listo)
			for _, cuando in { 2.6, 5.6 } do
				J.hasta(cuando)
				cierto(J.sonidos.listos(), texto .. ", a los " .. cuando .. ": sin banco")
				local d = J.pica()
				igual(propios(d, "^golpe_stone"), 1, texto .. ", a los " .. cuando .. ": golpes")
				igual(propios(d), #REGISTRO - d, texto .. ", a los " .. cuando .. ": suena algo de la reserva")
			end
		end
	end
end)

caso("si falta para siempre justo el archivo de prueba, el banco entra igual y suenan las otras tomas", function()
	H.faltan = "/golpe_stone_1%."
	local J = juego()
	J.hasta(8)
	cierto(J.sonidos.listos(), "sin banco")
	for _ = 1, 24 do
		local d = J.pica()
		igual(propios(d, "^golpe_stone_[2-9]"), 1, "golpe")
		task.wait(0.4)
	end
end)

caso("con el banco a 30 s: antes, la reserva; después, lo propio; nunca las dos cosas ni un hueco", function()
	local J = juego("^rbxasset://sounds/drillverse", 30)
	J.hasta(3)
	local d = H.marca()
	for _ = 1, 40 do
		local antes = J.pica()
		cierto(#REGISTRO > antes, "un golpe sin sonido antes de llegar")
		J.S.setDrilling(true, 4, "hand")
		task.wait(0.25)
	end
	igual(propios(d), 0, "propios antes de llegar")
	cierto(not J.avisos.atendido("sonido", "meca_golpe"), "mecas antes de llegar")
	while CLOCK.now < J.ini + 30.5 do -- llega con el motor en marcha
		J.S.setDrilling(true, 4, "hand")
		task.wait(1 / 30)
	end
	task.wait(0.5)
	J.S.setDrilling(true, 4, "hand")
	task.wait(0.5)
	local reserva, motor = 0, 0
	for s in ABIERTOS do
		if s.IsPlaying and s.Looped and s.Volume > 0.002 then
			if s.Name == "MotorTaladro" then
				reserva += 1
			elseif archivoDe(s.SoundId):find("^motor_") then
				motor += 1
			end
		end
	end
	igual(reserva, 0, "el motor de reserva")
	igual(motor, 1, "el motor propio")
	for _ = 1, 40 do
		d = J.pica()
		igual(propios(d, "^golpe_stone"), 1, "golpe")
		igual(propios(d), #REGISTRO - d, "reserva después de llegar")
		task.wait(0.4)
	end
	J.hasta(40)
	cierto(J.avisos.atendido("sonido", "meca_golpe"), "mecas después de llegar")
	d = H.marca()
	J.avisos.emitir("meca_golpe", { mio = true, posicion = AQUI })
	igual(#H.oido(d, "^meca_golpe"), 1, "meca")
	cierto(J.W.require("shared/CapaEventos").atendido("sonido", "quiebra") ~= false or J.S.hasSample("capa_quiebra"), "capas")
	J.S.setDrilling(false, nil, "hand")
end)

caso("música y melodías: al llegar entran las propias, una sola a la vez", function()
	local J = juego("^rbxasset://sounds/drillverse", 6)
	J.hasta(5)
	local function pistas()
		local propias, otras = 0, 0
		for s in ABIERTOS do
			if s.IsPlaying and s.Volume > 0.01 and (s.SoundGroup == J.S.musicOutput) then
				if s.SoundId:find("/mus_", 1, true) then
					propias += 1
				else
					otras += 1
				end
			end
		end
		return propias, otras
	end
	igual((pistas()), 0, "propias antes")
	local firmas = J.W.require("shared/Firmas")
	cierto(firmas.forPrize(3), "sin melodía") -- se escribe ahora, con los instrumentos de reserva
	J.hasta(30)
	local propias, otras = pistas()
	igual(propias, 1, "propias después")
	igual(otras, 0, "de reserva después")
	local d = H.marca()
	J.S.play(firmas.forPrize(3))
	task.wait(2)
	cierto(propios(d, "^inst_") > 0, "melodía con la reserva")
	igual(propios(d), #REGISTRO - d, "melodía a medias")
end)

caso("Audio.client arranca así", function()
	local texto = SOURCES["client/Audio"]
	for _, linea in { "task.spawn(SoundController.preload, SonidoEventos.mecas)", "Sonidos.alLlegar(SonidoEventos.start)", "Sonidos.alLlegar(SonidoMundo.start)", "MusicController.start()" } do
		cierto(texto:find(linea, 1, true), "falta " .. linea)
	end
end)

if not INSTALADOS then
	H.case("sin los archivos propios no llega nunca nada y se deja de mirar", function()
		local J = juego()
		J.hasta(90)
		cierto(not J.sonidos.listos(), "listos")
		local d = J.pica()
		cierto(#REGISTRO > d, "la reserva")
		igual(propios(0), 0, "propios")
		local quedan = 0
		for _, s in J.W.G.game:GetService("SoundService"):GetChildren() do
			if s.ClassName == "Sound" and tostring(s.SoundId):find(PROPIO, 1, true) then
				quedan += 1
			end
		end
		igual(quedan, 0, "sonidos de prueba sin borrar")
	end)
end
