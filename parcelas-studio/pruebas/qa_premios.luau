-- PREMIOS al cambiar de era (josemi, 25-12): lo que estaba por cobrar en monedas vale lo de la era nueva. Código real de
-- PremiosService, LegacyService, MissionService, GameService y DataService; el relevo se da por su remoto.
local V = H.Vector3
local DIA = 86400
local MANANA = 20450 * DIA + 7 * 3600 -- las siete de un día cualquiera

local function mundo(o)
	o = o or {}
	local W = H.server({ realMissions = true, backend = o.backend, name = o.name })
	local folder = W.service("ReplicatedStorage").Remotes
	H.Instance.new("RemoteEvent", folder).Name = "Reveal"
	W.Legacy = W.require("server/Services/LegacyService")
	W.Legacy.start(W.GS)
	W.P = W.require("server/Services/PremiosService")
	W.E = W.require("shared/Config/Enganche")
	W.M = W.Missions
	local cero = H.CLOCK.now
	W.reloj = o.reloj or MANANA
	W.P.now = function() return math.floor(W.reloj + H.CLOCK.now - cero) end
	W.P.start(W.GS)
	local function llama(name)
		return function(player, ...)
			local args, result = table.pack(...), nil
			H.task.spawn(function()
				result = table.pack(folder:FindFirstChild(name).OnServerInvoke(player, table.unpack(args, 1, args.n)))
			end)
			H.run(0)
			return table.unpack(result or {}, 1, result and result.n or 0)
		end
	end
	W.premios, W.estirpe = llama("Premios"), llama("Legacy")
	return W
end
-- Entra y espera a que PremiosService lo haya atendido.
local function entra(W, id, cambia)
	local player, data = W.join({ userId = id, position = V.new(0, 5, 80) })
	rawset(player, "LoadCharacter", function() end)
	if cambia then
		cambia(data)
	end
	H.run(3)
	return player, data
end
local function veterano(data) -- el perfil de josemi: taladro 14, zona 12, primera casilla sin cobrar
	data.drill, data.zones, data.coins = 14, 12, 5e6
	data.rocksBroken, data.lifetimeEarned = 5000, 1e9
end
local function relevo(W, player)
	H.eq((W.estirpe(player, "Pass", { heir = 1, piece = 1 })), true, "el relevo se da")
end
local function ultimo(player) -- lo último que ha recibido su ventana
	local list = H.sent("PremiosEstado", player)
	return list[#list] and list[#list][1]
end

------------------------------------------------------------------ CALENDARIO
H.case("relevo con la casilla del día sin cobrar: paga 30, no 130 millones, y no se repite al volver", function()
	local backend = H.newBackend()
	local W = mundo({ backend = backend })
	local player, data = entra(W, 8801, veterano)
	H.eq(data.premios.calendarCoins.amount, 130e6, "lo que valía antes")
	relevo(W, player)
	H.eq(data.coins, 0) H.eq(data.legacy.era, 1)
	H.run(2)
	H.eq(ultimo(player).dias[1], "+30 monedas", "la ventana ya lo dice")
	H.eq((W.premios(player, "Cobrar")), true)
	H.eq(data.coins, 30, "lo de la era nueva")
	H.eq(data.premios.cobrados, 1) H.eq(data.premios.ultimo, MANANA // DIA)
	H.eq((W.premios(player, "Cobrar")), false, "una al día")
	W.leave(player)
	H.run(2)
	local otro = mundo({ backend = backend, name = "B", reloj = MANANA + 60 })
	local vuelve, suyo = entra(otro, 8801)
	H.eq(suyo.coins, 30, "al volver") H.eq((otro.premios(vuelve, "Cobrar")), false)
	H.eq(suyo.coins, 30)
end)

H.case("en la misma era el importe del día no se mueve, ni antes ni después del relevo", function()
	local W = mundo()
	local player, data = entra(W, 8802, function(d) d.drill = 2 end)
	local antes = data.premios.calendarCoins.amount
	data.drill, data.zones = 6, 4
	H.run(6)
	H.eq((W.premios(player, "Cobrar")), true)
	H.eq(data.coins, antes, "lo que ponía a primera hora")
	local otro, suyo = entra(W, 8803, veterano)
	relevo(W, otro)
	suyo.drill, suyo.zones = 7, 5 -- sube en la era nueva el mismo día
	H.run(6)
	H.eq((W.premios(otro, "Cobrar")), true)
	H.eq(suyo.coins, 30, "fija también en la era nueva")
end)

H.case("las siete casillas tras el relevo: ni cambian de número ni de fecha, y pagan lo de la era nueva", function()
	for casilla = 1, 7 do
		local W = mundo()
		local player, data = entra(W, 8810 + casilla, function(d)
			veterano(d)
			d.premios = { cobrados = casilla - 1, ultimo = MANANA // DIA - 1, mega = MANANA // DIA, tope = 0.25, visto = MANANA - 60 }
		end)
		relevo(W, player)
		local debe = W.E.resolve(data, W.E.CALENDAR[casilla])
		local s, tuercas, vales = data.premios, data.tuercas, data.tickets
		H.eq(s.cobrados, casilla - 1, "misma casilla") H.eq(s.ultimo, MANANA // DIA - 1, "misma fecha") H.eq(s.mega, MANANA // DIA, "el vale de la Megaveta, igual")
		H.eq((W.premios(player, "Cobrar")), true, "casilla " .. casilla)
		H.eq(data.coins, debe.coins or 0, "monedas de la casilla " .. casilla)
		H.truthy(data.coins <= 48, "y son pocas")
		H.eq(data.tuercas - tuercas, debe.tuercas or 0, "tuercas") H.eq(data.tickets - vales, debe.tickets or 0, "vales")
		H.eq((W.premios(player, "Cobrar")), false)
	end
end)

H.case("lo ya cobrado hoy no vuelve con el relevo", function()
	local W = mundo()
	local player, data = entra(W, 8820, veterano)
	H.eq((W.premios(player, "Cobrar")), true)
	relevo(W, player)
	H.run(6)
	H.eq((W.premios(player, "Cobrar")), false, "la casilla de hoy ya está")
	H.eq(data.coins, 0) H.eq(data.premios.cobrados, 1)
end)

------------------------------------------------------------------ MISIONES DEL DÍA
local function diarias(data, lista)
	data.premios.lista = lista
	data.premios.extra = false
end
H.case("dos brillantes a 1/2, relevo y uno más: paga 48, no 208 millones, y la hecha no se repite", function()
	local W = mundo()
	local player, data = entra(W, 8830, veterano)
	diarias(data, {
		{ kind = "break", goal = 35, progress = 35, done = true, text = "Rompe 35 rocas", reward = { coins = 78e6, tuercas = 18, xp = 40 } },
		{ kind = "megaveta", goal = 2, progress = 0, done = false, text = "Ayuda a romper 2 Megavetas", reward = { coins = 130e6, tuercas = 37, xp = 70 } },
		{ kind = "shiny", goal = 2, progress = 1, done = false, text = "Consigue 2 minerales brillantes", reward = { coins = 208e6, tuercas = 75, xp = 120 } },
	})
	relevo(W, player)
	local lista, tuercas = data.premios.lista, data.tuercas
	H.eq(lista[3].progress, 1, "el progreso sigue") H.eq(lista[3].goal, 2) H.eq(lista[1].done, true)
	W.M.event(player, data, "shiny", { amount = 1 })
	H.eq(lista[3].done, true)
	H.eq(data.coins, 48, "lo de la era nueva")
	H.eq(data.tuercas - tuercas, 75, "las tuercas prometidas, igual")
	W.M.event(player, data, "break", { amount = 50 })
	H.eq(data.coins, 48, "la que ya estaba cobrada no paga otra vez")
	W.M.event(player, data, "megaveta", { amount = 2 })
	H.eq(data.coins, 78, "la mediana: 30") H.eq(data.premios.extra, true)
end)

H.case("las misiones que salen de verdad: tras el relevo se pueden hacer y ninguna paga lo de antes", function()
	for semilla = 1, 60 do
		local W = mundo({ reloj = MANANA + semilla * DIA })
		local player, data = entra(W, 8900 + semilla, function(d)
			veterano(d)
			d.upgrades.Luck = 10
			d.enemiesBeaten = 20
		end)
		local s = data.premios
		H.eq(#s.lista, 3)
		local parte, meta = {}, {}
		for i, m in s.lista do
			m.progress = math.floor(m.goal / 2)
			parte[i], meta[i] = m.progress / m.goal, m.goal
			H.truthy(m.kind ~= "enemies", "con el combate en pausa no pide derrotar a nadie")
			H.truthy(m.reward.coins >= 78e6)
		end
		relevo(W, player)
		for i, m in s.lista do
			H.truthy(m.reward.coins <= 48, m.text .. " paga " .. m.reward.coins)
			H.truthy(m.progress < m.goal and not m.done, "sigue pendiente")
			H.truthy(m.goal <= meta[i], "nunca pide más que antes")
			H.truthy(math.abs(m.progress / m.goal - parte[i]) <= 1 / m.goal + 1e-9, m.text .. ": misma parte hecha")
			if m.kind == "sell" then
				H.eq(m.goal, W.E.MISSIONS[2].goals[i], "la meta, en monedas de esta era")
			end
		end
	end
end)

------------------------------------------------------------------ DEPÓSITO
H.case("el depósito se queda en 15 de verdad: al llegar al taladro 11 no vuelven los 24 millones", function()
	local backend = H.newBackend()
	local W = mundo({ backend = backend })
	local player, data = entra(W, 8840, veterano)
	data.premios.deposito, data.premios.segundos = 24624000, 3600
	relevo(W, player)
	H.eq(data.premios.deposito, 15, "limitado al momento")
	for _, saved in backend.stores do
		if type(saved) == "table" and saved.player_8840 then
			H.eq(saved.player_8840.premios.deposito, 15, "y así se guarda con el relevo")
		end
	end
	data.drill, data.zones = 11, 9
	H.run(6)
	H.eq((W.premios(player, "Deposito")), true)
	H.eq(data.coins, 15)
	H.eq((W.premios(player, "Deposito")), false)
end)

H.case("sin relevo no se toca nada: el 50 % heredado se respeta y lo nuevo llena hasta el 25 %", function()
	local W = mundo()
	-- Partida de antes de bajar el tope: 5.000 guardadas con taladro 3 (el siguiente cuesta 11.000).
	local player, data = entra(W, 8850, function(d)
		d.drill, d.zones, d.rocksBroken, d.lifetimeEarned = 3, 2, 200, 5000
		d.premios = { cobrados = 0, ultimo = 0, dia = 0, lista = {}, visto = MANANA - 60, deposito = 5000, segundos = 100, mega = 0 }
	end)
	H.eq(data.premios.deposito, 5000) H.eq(data.premios.tope, 0.5)
	H.eq((W.premios(player, "Deposito")), true)
	H.eq(data.coins, 5000, "lo prometido entonces")
	H.eq(data.premios.tope, 0.25, "desde aquí, el de ahora")
	-- Y con una era ya empezada, el que lo trae al entrar tampoco lo pierde.
	local otro, suyo = entra(W, 8851, function(d)
		d.drill, d.zones, d.rocksBroken, d.lifetimeEarned = 3, 2, 200, 5000
		d.legacy.era, d.legacy.gen = 1, 2
		d.premios = { cobrados = 0, ultimo = 0, dia = 0, lista = {}, visto = MANANA - 60, deposito = 5000, segundos = 100, mega = 0 }
	end)
	H.eq((W.premios(otro, "Deposito")), true)
	H.eq(suyo.coins, 5000)
end)

H.case("quien ya dio el relevo con la versión anterior también queda corregido al entrar", function()
	local W = mundo()
	local player, data = entra(W, 8860, function(d)
		d.legacy.era, d.legacy.gen = 1, 2
		d.rocksBroken, d.lifetimeEarned = 5000, 1e9
		d.premios = { cobrados = 0, ultimo = 0, dia = MANANA // DIA, visto = MANANA - 60, deposito = 24624000, segundos = 0, mega = 0, tope = 0.25, extra = false,
			calendarCoins = { day = MANANA // DIA, index = 1, amount = 130e6 },
			lista = { { kind = "shiny", goal = 2, progress = 1, done = false, text = "Consigue 2 minerales brillantes", reward = { coins = 78e6, tuercas = 18, xp = 40 } } } }
	end)
	H.eq(data.premios.deposito, 15)
	H.eq((W.premios(player, "Cobrar")), true)
	H.eq(data.coins, 30)
	W.M.event(player, data, "shiny", { amount = 1 })
	H.eq(data.coins, 48, "18 de la fácil")
end)

H.case("datos rotos: ni fallos ni monedas de más", function()
	for i, roto in { { calendarCoins = 7 }, { calendarCoins = { day = MANANA // DIA, index = 99, amount = 130e6 } }, { calendarCoins = { day = MANANA // DIA, index = 1, amount = "x" } },
		{ lista = { { kind = "nada", goal = 0, progress = 0, reward = {} }, { kind = "sell", goal = 0, progress = 0, reward = {} } }, dia = MANANA // DIA }, { deposito = "x" }, { era = "x" } } do
		local W = mundo()
		local player, data = entra(W, 8870 + i, function(d)
			veterano(d)
			d.premios = roto
		end)
		relevo(W, player)
		H.run(6)
		W.premios(player, "Cobrar")
		W.premios(player, "Deposito")
		W.M.event(player, data, "break", { amount = 200 })
		H.truthy(data.coins == data.coins and data.coins <= 200, "caso " .. i .. ": " .. tostring(data.coins))
	end
end)

------------------------------------------------------------------ AUSENCIA
-- josemi, 25-12: tras 8 h sin robots, comprar un Minibot a los 0,6 s daba 225; y comprar el eléctrico, 1.296 en vez de 225.
local function ausencia(id, cambia)
	local backend = H.newBackend()
	local A = mundo({ backend = backend })
	local player = entra(A, id, function(d)
		d.drill, d.coins, d.rocksBroken, d.lifetimeEarned = 2, 2000, 200, 5000
		d.silo.trips = 1
		cambia(d)
	end)
	A.leave(player)
	H.run(1)
	local B = mundo({ backend = backend, name = "B", reloj = MANANA + 8 * 3600 })
	local vuelve, data = B.join({ userId = id, position = V.new(0, 5, 80) })
	return B, vuelve, data
end
H.case("ocho horas sin robots: comprar uno nada más entrar no da nada de antes", function()
	local W, player, data = ausencia(9001, function() end)
	H.run(0.6)
	H.eq((W.request(player, "BuyMiner", "Minibot", { precio = 44 })), true, "se compra")
	H.run(5)
	H.eq(data.premios.deposito, 0)
	H.eq((W.premios(player, "Deposito")), false)
end)
H.case("ocho horas con un robot: el importe y el tope son los de la llegada, compres lo que compres", function()
	local W, player, data = ausencia(9002, function(d) d.miners.Minibot = 1 end)
	H.run(0.6)
	H.eq((W.request(player, "Drill", 3, { precio = 900 })), true, "se compra el eléctrico")
	H.run(5)
	H.eq(data.premios.deposito, 225, "un cuarto de los 900 que costaba el siguiente")
	local antes = data.coins
	H.eq((W.premios(player, "Deposito")), true)
	H.eq(data.coins - antes, 225)
	H.eq((W.premios(player, "Deposito")), false, "una vez")
end)
H.case("cuentan los de la parcela y los de tu mina; los que van contigo, no", function()
	local function gana(id, cambia)
		local _, _, data = ausencia(id, function(d)
			d.drill, d.zones = 6, 6
			cambia(d)
		end)
		return data.premios.deposito
	end
	H.truthy(gana(9003, function(d) d.miners.Minibot = 1 end) > 0, "en la parcela")
	H.truthy(gana(9004, function(d) d.miners.Minibot = 1 d.minasPrivadas.robots = { Minibot = 1 } end) > 0, "en tu mina")
	H.eq(gana(9005, function(d) d.miners.Minibot = 1 d.followers.Minibot = 1 end), 0, "contigo")
end)

------------------------------------------------------------------ PARTIDA CERRADA PARA VIAJAR
-- Con el guardado de 6 s, el origen decía 45 y 225 y no viajaban: se cobraban otra vez en el destino.
H.case("mientras viajas no se cobra ni se anuncia nada; al llegar se cobra, una vez", function()
	local datos, espera = {}, 0
	local function almacen(W)
		W.DS.useTestStore({ UpdateAsync = function(_, clave, cambia)
			local nuevo = cambia(H.deepCopy(datos[clave]), {})
			if nuevo == nil then
				return nil
			end
			datos[clave] = H.deepCopy(nuevo)
			if espera > 0 then
				H.task.wait(espera)
			end
			return H.deepCopy(nuevo)
		end })
	end
	local A = mundo()
	almacen(A)
	local player, data = entra(A, 9010, function(d)
		d.drill, d.rocksBroken, d.lifetimeEarned = 2, 200, 5000
	end)
	data.premios.deposito = 225
	data.premios.lista = { { kind = "break", goal = 35, progress = 34, done = false, text = "Rompe 35 rocas", reward = { coins = 27, tuercas = 5, xp = 40 } } }
	espera = 6
	local saveId
	H.task.spawn(function() saveId = A.DS.prepareTeleport(player) end)
	for _ = 1, 2 do -- guardando, y ya guardado
		H.run(3.5)
		local desde = H.mark()
		H.eq((A.premios(player, "Cobrar")), false)
		H.eq((A.premios(player, "Deposito")), false)
		A.M.event(player, data, "break", { amount = 5 })
		H.eq(#H.sent("Reveal", player, desde), 0, "ninguna tarjeta")
		H.eq(data.coins, 0) H.eq(data.premios.deposito, 225) H.eq(data.premios.lista[1].progress, 34)
	end
	H.truthy(saveId, "se guardó")
	espera = 0
	local B = mundo({ name = "B" })
	almacen(B)
	local llega, suyo = B.join({ userId = 9010, position = V.new(0, 5, 80), teleportData = { saveId = saveId } })
	H.run(3)
	H.eq((B.premios(llega, "Cobrar")), true)
	H.eq((B.premios(llega, "Deposito")), true)
	H.eq(suyo.coins, 270, "45 y 225")
	B.M.event(llega, suyo, "break", { amount = 1 })
	H.eq(suyo.coins, 297, "y la misión, aquí")
	H.eq((B.premios(llega, "Cobrar")), false) H.eq((B.premios(llega, "Deposito")), false)
	-- Un viaje que falla: donde estaba.
	local queda, d = entra(A, 9011, function(x) x.drill = 2 end)
	A.DS.prepareTeleport(queda)
	H.eq((A.premios(queda, "Cobrar")), false)
	A.DS.cancelTeleport(queda)
	H.eq((A.premios(queda, "Cobrar")), true)
	H.eq(d.coins, 45)
end)

------------------------------------------------------------------ LA VENTANA, AL DÍA
H.case("comprar un taladro pone al día el tope en un par de segundos, sin mandar la ventana sin parar", function()
	local W = mundo()
	local player, data = entra(W, 9020, function(d)
		d.drill, d.coins, d.rocksBroken, d.lifetimeEarned = 2, 900, 200, 5000
		d.premios = { deposito = 225, tope = 0.25, visto = MANANA - 60 }
	end)
	H.eq(ultimo(player).depositoTope, 225)
	H.eq((W.request(player, "Drill", 3, { precio = 900 })), true)
	H.run(2)
	H.eq(ultimo(player).depositoTope, 2750, "el tope de ahora") H.eq(ultimo(player).deposito, 225)
	local desde = H.mark()
	H.run(30)
	H.eq(#H.sent("PremiosEstado", player, desde), 0, "y luego calla")
	data.zones = 3 -- otra zona: cambian las tuercas y la caja
	H.run(2)
	H.eq(ultimo(player).dias[2], W.E.rewardText(W.E.resolve(data, W.E.CALENDAR[2])))
end)

H.case("una partida rota no deja sin ventana a los demás", function()
	local W = mundo()
	local rota, r = entra(W, 9030, function(d) d.drill = 2 end)
	local sana = entra(W, 9031, function(d) d.drill, d.coins = 2, 900 end)
	r.premios.lista, r.zones = { 5 }, 2
	H.eq((W.request(sana, "Drill", 3, { precio = 900 })), true)
	H.run(3)
	H.eq(ultimo(sana).depositoTope, 2750)
	H.truthy(rota.Parent)
end)

H.finish("Premios del día: era, ausencia, viajes y ventana")
