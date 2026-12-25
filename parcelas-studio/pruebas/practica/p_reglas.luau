-- Reglas del combate de práctica: puntería, carga, guardia, esquiva y el cerebro del rival.
local Combat = CARGA("shared/Config/Combat")
local Practica = CARGA("shared/Config/Practica")
local R = CARGA("shared/PracticaReglas")
local V = Vector3.new
local N, S, E, W = V(0, 0, -1), V(0, 0, 1), V(1, 0, 0), V(-1, 0, 0)
local O = V(0, 0, 0)

------------------------------------------------------------------ dirección
local d, clear = R.intencion(E, N, S, W)
ES("lo que señalas manda", d == E and clear)
d, clear = R.intencion(nil, N, S, W)
ES("si no señalas, hacia donde te mueves", (d - N).Magnitude < 1e-6 and clear)
d, clear = R.intencion(nil, V(0.1, 0, 0), S, W)
ES("un roce de la palanca no cuenta: la cámara", (d - S).Magnitude < 1e-6 and not clear)
d, clear = R.intencion(nil, nil, nil, W)
ES("sin nada, hacia donde miras", d == W and not clear)
CERCA("girar poco a poco", R.angulo(R.gira(N, E, 30), N), 30, 1e-3)
CERCA("girar sin pasarse", R.angulo(R.gira(N, E, 200), E), 0, 1e-3)
ES("gira por el lado corto", R.gira(N, V(-1, 0, 0.1), 40).X < 0)
CERCA("girar media vuelta exacta no da NaN", R.gira(N, S, 45).Magnitude, 1, 1e-6)

------------------------------------------------------------------ a quién
local function t(x, z, id) return { pos = V(x, 0, z), size = 4, id = id or 1 } end
local i, gap = R.elige(O, N, true, { t(0, -10) })
ES("de frente", i == 1)
CERCA("la distancia es al borde", gap, 8)
ES("en otra dirección clara y lejos: nadie", R.elige(O, S, true, { t(0, -15) }) == nil)
ES("alejándote, un golpe no te da la vuelta aunque esté pegado", R.elige(O, S, true, { t(0, -6) }) == nil)
ES("rodeándolo de lado (90°) sí le das", R.elige(O, E, true, { t(0, -6) }) == 1)
ES("sin elegir dirección, el que tengas pegado aunque esté detrás", R.elige(O, S, false, { t(0, -6) }) == 1)
ES("sin elegir dirección y lejos detrás: nadie", R.elige(O, S, false, { t(0, -16) }) == nil)
ES("el centrado gana al de al lado", R.elige(O, N, true, { t(6, -8, 1), t(0, -10, 2) }) == 2)
ES("el último lleva ventaja: no baila entre dos iguales", R.elige(O, N, true, { t(2, -9, 1), t(-2, -9, 2) }, 2) == 2)
ES("pero si señalas al otro, cambia", R.elige(O, V(1, 0, -0.6).Unit, true, { t(9, -5, 1), t(-7, -7, 2) }, 2) == 1)
ES("fuera de alcance", R.elige(O, N, true, { t(0, -40) }) == nil)
ES("justo encima no da NaN", R.elige(O, N, true, { t(0, 0) }) == 1)

------------------------------------------------------------------ acercarse
for step = 1, 3 do
	for g = 0, 30 do
		local move = R.avance(step, g)
		ES("nunca atraviesa al rival", move >= 0 and g - move >= math.min(g, Practica.GOLPE.tope) - 1e-9, step .. " " .. g)
	end
end
CERCA("a 9 studs, el primer golpe llega", 9 - R.avance(1, 9), Practica.GOLPE.tope)
ES("tras acercarse, la broca toca", R.toca(O, N, { pos = V(0, 0, -(Practica.GOLPE.tope + 2)), size = 4 }))
ES("de lejos no toca", not R.toca(O, N, t(0, -14)))
ES("a la espalda no toca", not R.toca(O, S, t(0, -5)))

------------------------------------------------------------------ combo y carga
ES("combo 1-2-3-1", R.paso(0, 9) == 1 and R.paso(1, 0.4) == 2 and R.paso(2, 0.4) == 3 and R.paso(3, 0.4) == 1)
ES("si tardas, vuelve al primero", R.paso(2, 3) == 1)
CERCA("carga a medias", R.carga(Practica.CARGA.llena / 2), 0.5)
CERCA("no pasa de llena", R.carga(10), 1)
local a, b = R.perfora(0.3), R.perfora(1)
ES("más carga: más largo, fuerte y con más empuje", b.largo > a.largo and b.fuerza > a.fuerza and b.empuje > a.empuje and b.aturde > a.aturde)
CERCA("llena vale lo de siempre", b.fuerza, Combat.Moves.Pierce.mult[2])
CERCA("con contraataque pega más", R.perfora(1, 1.5).fuerza, Combat.Moves.Pierce.mult[2] * 1.5)

------------------------------------------------------------------ defensa
local function me(over)
	local m = { guardia = false, guardiaDesde = 0, paradaLista = true, esquivaHasta = 0, graciaHasta = 0 }
	for k, v in over do m[k] = v end
	return m
end
ES("sin hacer nada, te da", R.juzga(me({}), 10, false, true) == "recibe")
ES("guardia larga: la para", R.juzga(me({ guardia = true, guardiaDesde = 8 }), 10, false, true) == "bloqueo")
ES("guardia a tiempo: parada", R.juzga(me({ guardia = true, guardiaDesde = 9.85 }), 10, false, true) == "parada")
ES("aporrear el botón no da paradas", R.juzga(me({ guardia = true, guardiaDesde = 9.85, paradaLista = false }), 10, false, true) == "bloqueo")
ES("por la espalda no cubre", R.juzga(me({ guardia = true, guardiaDesde = 9.85 }), 10, false, false) == "recibe")
ES("un golpe naranja no se para", R.juzga(me({ guardia = true, guardiaDesde = 9.85 }), 10, true, true) == "recibe")
ES("la esquiva vale para todo", R.juzga(me({ esquivaHasta = 10.1 }), 10, true, false) == "esquiva")
ES("un respiro tras un golpe", R.juzga(me({ graciaHasta = 10.5 }), 10, false, true) == nil)
ES("con 200 ms de conexión se perdonan 100", R.juzga(me({ guardia = true, guardiaDesde = 9.7 }), 10, false, true, 0.2) == "parada" and R.juzga(me({ guardia = true, guardiaDesde = 9.7 }), 10, false, true, 0) == "bloqueo")
ES("lo que se perdona tiene tope", R.juzga(me({ guardia = true, guardiaDesde = 9.6 }), 10, false, true, 2) == "bloqueo")
ES("la guardia cubre algo más de medio lado", R.deFrente(O, N, V(5, 0, -1.2)) and not R.deFrente(O, N, V(5, 0, 1)))

local out = R.salida(V(3, 0, 0), nil, N, { forma = "circulo", pos = O })
ES("quieto en un círculo: hacia fuera", out.X > 0.99)
out = R.salida(V(1, 0, -10), nil, S, { forma = "linea", pos = O, look = N })
ES("quieto en una línea: de lado y por el lado corto", out.X > 0.99, out)
out = R.salida(V(0, 0, -10), nil, S, { forma = "linea", pos = O, look = N })
ES("justo en medio de la línea también sale de lado", math.abs(out.X) > 0.99, out)
ES("la palanca manda", (R.salida(O, W, N, { forma = "circulo", pos = V(-3, 0, 0) }) - W).Magnitude < 1e-6)
ES("sin amenaza, hacia atrás", (R.salida(O, nil, N, nil) - S).Magnitude < 1e-6)

------------------------------------------------------------------ zonas = lo que cuenta el servidor
for name, def in Combat.Attacks do
	if name ~= "Volley" and name ~= "Fuse" and name ~= "Nova" and name ~= "Burrow" then
		local z = R.zona(name, 4.6)
		ES(name .. ": rojo o naranja como en Config/Combat", z.imparable == (def.unblockable == true))
		if def.radius then
			CERCA(name .. ": radio del servidor", z.radio, def.radius + 2.3)
		end
	end
end
CERCA("la embestida no se pinta más allá del muro", R.zona("Charge", 4.6, 12).largo, 12 + 2.3)
CERCA("hasta el borde, desde el centro", R.hasta(O, E, 38), 38)
CERCA("hasta el borde, desde un lado", R.hasta(V(20, 0, 0), E, 38), 18)
CERCA("y hacia el otro", R.hasta(V(20, 0, 0), W, 38), 58)

------------------------------------------------------------------ habilidades
local far, near = { pos = V(0, 0, -30), size = 4 }, { pos = V(0, 0, -8), size = 4 }
for name, def in Combat.Abilities do
	ES(name .. " alcanza a uno de cerca y delante", #R.habilidad(def, O, N, { near }) == 1)
end
ES("el rayo llega lejos y el sísmico no", #R.habilidad(Combat.Abilities.Laser, O, N, { far }) == 1 and #R.habilidad(Combat.Abilities.Quake, O, N, { far }) == 0)
ES("el rayo no da por detrás", #R.habilidad(Combat.Abilities.Laser, O, S, { far }) == 0)
ES("la cadena salta de uno a otro", #R.habilidad(Combat.Abilities.Chain, O, N, { near, { pos = V(0, 0, -30), size = 4 }, { pos = V(0, 0, -200), size = 4 } }) == 2)

------------------------------------------------------------------ el rival, en marcha
-- Jugador quieto: cuenta lo que hace el rival con cada modo durante un rato.
local function simulate(mode, pace, seconds, player, onHit)
	local seed = 7
	local function random() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
	local now = 0
	local r = R.rival(V(0, 0, -13), S, now)
	local log = { avisos = {}, golpes = 0, fallos = 0, disparos = 0, estados = {}, orden = {} }
	local ctx = { ahora = 0, dt = 1 / 60, jugador = O, libre = true, ataques = mode, aviso = pace.aviso, pausa = pace.pausa, limite = 38, azar = random }
	ctx.golpea = function(name, zone)
		log.golpes += 1
		return onHit and onHit(name, zone, r, now)
	end
	ctx.falla = function() log.fallos += 1 end
	while now < seconds do
		now += 1 / 60
		ctx.ahora = now
		ctx.jugador = if player then player(now, r) else O
		for _, e in R.anda(r, ctx) do
			if e.tipo == "aviso" then
				table.insert(log.avisos, { e.ataque, now, e.dura, r.pos })
				table.insert(log.orden, e.ataque)
			elseif e.tipo == "disparo" then
				log.disparos += 1
			elseif e.tipo == "estado" then
				log.estados[e.estado] = (log.estados[e.estado] or 0) + 1
			end
		end
		ES("dentro de la sala", r.pos.Magnitude <= 38, r.pos)
		if r.pos.X ~= r.pos.X then error("NaN") end
	end
	return log, r
end
local slow, normal, fast = Practica.RITMOS[1], Practica.RITMOS[2], Practica.RITMOS[3]
for _, mode in Practica.MODOS do
	local log = simulate(mode.ataques, normal, 40)
	if #mode.ataques == 0 then
		ES("quieto no ataca", #log.avisos == 0)
	else
		ES(mode.id .. ": ataca con ritmo", #log.avisos >= 9 and #log.avisos <= 26, #log.avisos)
		ES(mode.id .. ": a un jugador quieto le llegan", log.golpes + log.disparos >= #log.avisos - 1, log.golpes .. " de " .. #log.avisos)
	end
end
local log = simulate(Practica.MODOS[1].ataques, normal, 90)
local repeated, kinds = 0, {}
for k, name in log.orden do
	kinds[name] = true
	if name == log.orden[k - 1] then repeated += 1 end
end
ES("«Todo» no repite dos veces seguidas", repeated == 0, repeated)
local count = 0
for _ in kinds do count += 1 end
ES("«Todo» saca todos sus ataques", count == #Practica.MODOS[1].ataques, count)
local slowLog, fastLog = simulate({ "Thrust" }, slow, 60), simulate({ "Thrust" }, fast, 60)
ES("el ritmo lento da más tiempo", slowLog.avisos[1][3] > fastLog.avisos[1][3] and #slowLog.avisos < #fastLog.avisos)
CERCA("aviso lento de la estocada", slowLog.avisos[1][3], Combat.Attacks.Thrust.windup * slow.aviso)
-- Apartarse de verdad funciona: corriendo de lado a 16 studs/s en cuanto sale el aviso, la embestida no te da.
local strafe = O
log = simulate({ "Charge" }, normal, 40, function(now, r)
	if r.estado == "Windup" and r.hasta - now < 0.3 or r.estado == "Strike" then
		strafe += V(-r.look.Z, 0, r.look.X) * (50 / 60)
		if strafe.Magnitude > 34 then strafe = strafe.Unit * 34 end
	elseif strafe.Magnitude > 1 then
		strafe -= strafe.Unit * 16 / 60
	end
	return strafe
end)
ES("esquivando de lado al final del aviso, casi ninguna embestida te da", log.golpes <= #log.avisos * 0.2, log.golpes .. " de " .. #log.avisos)
-- Parar una embestida la frena en seco y deja al rival aturdido.
log = simulate({ "Charge" }, normal, 20, nil, function() return "parada" end)
ES("una parada lo aturde", (log.estados.Stagger or 0) >= 2)
-- Vida, caída y vuelta.
local r = R.rival(V(0, 0, -10), S, 0)
ES("recién llegado no se le puede dar", R.hiere(r, 5, 0, 0, N, 0.1) == nil)
r.estado = "Chase"
ES("golpe normal", R.hiere(r, 1, 0, 1, N, 2) == "golpe" and r.estado == "Chase" and r.vida == Practica.RIVAL.vida - 1)
ES("golpe fuerte lo aturde y corta su ataque", R.hiere(r, 2, 0.6, 5, N, 3) == "golpe" and r.estado == "Stagger" and r.zona == nil)
ES("y al acabar la vida, cae", R.hiere(r, 99, 1, 5, N, 4) == "cae" and r.estado == "Dying" and r.vida == 0)
ES("caído no recibe más", R.hiere(r, 1, 1, 5, N, 4.1) == nil)
local ctx = { ahora = 4, dt = 1 / 60, jugador = V(30, 0, 0), libre = true, ataques = {}, aviso = 1, pausa = 1, limite = 38, azar = math.random, golpea = function() end, falla = function() end }
local back
for k = 1, 60 * 6 do
	ctx.ahora = 4 + k / 60
	for _, e in R.anda(r, ctx) do
		if e.tipo == "vuelve" then back = ctx.ahora - 4 end
	end
end
ES("vuelve solo y entero", back and back < 2.6 and r.vida == Practica.RIVAL.vida, back)
ES("vuelve dentro de la sala y lejos de ti", r.pos.Magnitude <= 36 and (r.pos - V(30, 0, 0)).Magnitude > 8, r.pos)
-- Con el jugador aturdido no empieza otro ataque.
local r2 = R.rival(V(0, 0, -8), S, 0)
local attacked = false
for k = 1, 600 do
	for _, e in R.anda(r2, { ahora = k / 60, dt = 1 / 60, jugador = O, libre = false, ataques = { "Jab" }, aviso = 1, pausa = 1, limite = 38, azar = math.random, golpea = function() end, falla = function() end }) do
		if e.tipo == "aviso" then attacked = true end
	end
end
ES("no se ceba contigo mientras estás aturdido", not attacked)
-- El letrero dice la verdad: la hora que calcula Reglas.llegada es la del golpe de verdad.
local worst, checked, silent = 0, 0, 0
for _, name in { "Thrust", "Jab", "Charge", "Slam", "Spin" } do
	for _, aviso in { 1.5, 1, 0.8 } do
		for _, start in { V(0, 0, -7), V(6, 0, -14), V(-20, 0, -8), V(25, 0, 10) } do
			local foe = R.rival(start, S, 0)
			local said, landed = nil, nil
			for k = 1, 60 * 12 do
				local t = k / 60
				R.anda(foe, { ahora = t, dt = 1 / 60, jugador = O, libre = landed == nil, ataques = { name }, aviso = aviso, pausa = 1, limite = 38, azar = function() return 0 end,
					golpea = function() landed = landed or t end, falla = function() end })
				if foe.estado == "Windup" and foe.hasta - t < 0.28 and not landed then
					said = R.llegada(foe, O, t, 3) or said
				end
				if landed then break end
			end
			if landed then
				checked += 1
				if said then worst = math.max(worst, math.abs(said - landed)) else silent += 1 end
			end
		end
	end
end
ES("se han comparado golpes de todos los tipos", checked >= 50, checked)
ES("todo golpe que llega estaba anunciado", silent == 0, silent)
ES("la hora anunciada falla como mucho dos fotogramas", worst <= 0.035, worst)
ES("lejos de la zona no se avisa", (function()
	local foe = R.rival(V(0, 0, -10), S, 0)
	foe.estado, foe.ataque, foe.zona, foe.hasta = "Windup", "Slam", R.zona("Slam", foe.size), 2
	return R.llegada(foe, V(0, 0, 20), 1, 3) == nil and R.llegada(foe, V(0, 0, -4), 1, 3) ~= nil
end)())
RESUMEN()
