-- Reglas del combate de práctica: solo cuentas, sin piezas, pantalla ni reloj propio (la hora entra por
-- parámetro), para poder probarlas fuera de Studio y llevarlas al combate de verdad cuando vuelva.
--   Puntería   Reglas.intencion, Reglas.elige, Reglas.gira, Reglas.avance, Reglas.toca
--   Tus golpes Reglas.paso, Reglas.carga, Reglas.perfora, Reglas.habilidad
--   Defensa    Reglas.juzga, Reglas.salida
--   El rival   Reglas.rival, Reglas.anda, Reglas.hiere, Reglas.zona, Reglas.dentro, Reglas.llegada
-- Todo va en el plano del suelo: Vector3 con Y = 0.
local Combat = require(script.Parent.Config.Combat)
local Practica = require(script.Parent.Config.Practica)

local Reglas = {}

local ZERO = Vector3.new(0, 0, 0)
local AHEAD = Vector3.new(0, 0, -1)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function unit(v: Vector3, default: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 1e-3 then f.Unit else default
end
local function lerp(range, u: number): number
	return range[1] + (range[2] - range[1]) * u
end
Reglas.plano, Reglas.unidad = flat, unit

-- Ángulo en grados entre dos direcciones del suelo.
function Reglas.angulo(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(unit(a, AHEAD):Dot(unit(b, AHEAD)), -1, 1)))
end

-- Gira `look` hacia `goal`, como mucho `degrees`. Nunca da la vuelta larga.
function Reglas.gira(look: Vector3, goal: Vector3, degrees: number): Vector3
	local from, to = unit(look, AHEAD), unit(goal, look)
	local angle = math.atan2(from.X * to.Z - from.Z * to.X, from:Dot(to))
	local step = math.clamp(angle, -math.rad(degrees), math.rad(degrees))
	local c, s = math.cos(step), math.sin(step)
	return Vector3.new(from.X * c - from.Z * s, 0, from.X * s + from.Z * c)
end

------------------------------------------------------------------ PUNTERÍA
-- Hacia dónde quieres pegar, por orden: lo que señalas, hacia donde te mueves y hacia donde mira la cámara.
-- El segundo valor dice si lo has elegido tú (señalando o moviéndote).
function Reglas.intencion(pointer: Vector3?, move: Vector3?, camera: Vector3?, facing: Vector3): (Vector3, boolean)
	if pointer and flat(pointer).Magnitude > 0.5 then
		return unit(pointer, facing), true
	end
	if move and flat(move).Magnitude > 0.25 then
		return unit(move, facing), true
	end
	if camera and flat(camera).Magnitude > 0.05 then
		return unit(camera, facing), false
	end
	return unit(facing, AHEAD), false
end

-- A quién va el golpe. targets = { { pos, size, id } }; last = id del último rival.
--   1. El que esté en tu dirección (cono), el más centrado y cercano; el último lleva algo de ventaja.
--   2. Uno pegado a ti, si no te está quedando a la espalda: rodearlo no te hace fallar.
--   3. Si no has elegido dirección, el más cercano de los que tienes pegados.
-- Así un golpe nunca te da la vuelta mientras te alejas. Devuelve el índice y la distancia a su borde.
function Reglas.elige(from: Vector3, dir: Vector3, clear: boolean, targets, last): (number?, number)
	local P = Practica.PUNTERIA
	local cone = if clear then P.cono else P.conoSuave
	local best, bestScore, bestGap = nil, math.huge, math.huge
	local near, nearGap, any, anyGap = nil, math.huge, nil, math.huge
	for i, target in targets do
		local delta = flat(target.pos - from)
		local gap = math.max(0, delta.Magnitude - target.size / 2)
		local angle = if delta.Magnitude < 0.5 then 0 else Reglas.angulo(delta, dir)
		if gap <= P.alcance and angle <= cone then
			local score = gap / P.alcance + 0.8 * angle / cone - (if last ~= nil and target.id == last then P.pega else 0)
			if score < bestScore then
				best, bestScore, bestGap = i, score, gap
			end
		end
		if gap <= P.cerca then
			if angle <= 115 and gap < nearGap then
				near, nearGap = i, gap
			end
			if gap < anyGap then
				any, anyGap = i, gap
			end
		end
	end
	if best then
		return best, bestGap
	elseif near then
		return near, nearGap
	elseif any and not clear then
		return any, anyGap
	end
	return nil, math.huge
end

-- Lo que te acerca un golpe: justo hasta quedar a tiro, sin atravesar al rival. Sin rival, un paso corto.
function Reglas.avance(step: number, gap: number?): number
	local G = Practica.GOLPE
	if not gap or gap == math.huge then
		return G.avance[step] * 0.35
	end
	return math.clamp(gap - G.tope, 0, G.avance[step])
end

-- ¿Toca la broca? Se mira en el instante del contacto, con el rival donde esté entonces.
function Reglas.toca(from: Vector3, look: Vector3, target, reach: number?): boolean
	local delta = flat(target.pos - from)
	local gap = delta.Magnitude - target.size / 2
	return gap <= (reach or Practica.GOLPE.tope + 2.4) and (delta.Magnitude < 1.5 or Reglas.angulo(delta, look) <= Practica.GOLPE.arco)
end

function Reglas.enLinea(from: Vector3, look: Vector3, length: number, width: number, point: Vector3, radius: number): boolean
	local delta = flat(point - from)
	local dir = unit(look, AHEAD)
	local along = delta:Dot(dir)
	return along >= -1 and along <= length + radius and (delta - dir * along).Magnitude <= width / 2 + radius
end

------------------------------------------------------------------ TUS GOLPES
-- Golpe del combo que toca: 1, 2, 3 y vuelta a empezar; si tardas, desde el 1.
function Reglas.paso(last: number, since: number): number
	return if last > 0 and since <= Combat.COMBO_RESET then last % 3 + 1 else 1
end

function Reglas.carga(held: number): number
	return math.clamp(held / Practica.CARGA.llena, 0, 1)
end

-- La Perforación según lo cargada que salga. boost = Giro al máximo o contraataque.
function Reglas.perfora(charge: number, boost: number?)
	local def, C = Combat.Moves.Pierce, Practica.CARGA
	return {
		largo = lerp(def.length, charge), ancho = def.width, fuerza = lerp(def.mult, charge) * (boost or 1),
		avance = lerp(def.dash, charge), empuje = lerp(C.empuje, charge), aturde = lerp(C.aturde, charge),
	}
end

-- ¿A cuáles alcanza una habilidad? Las mismas formas que CombatService.abilityTargets.
function Reglas.habilidad(def, from: Vector3, dir: Vector3, targets): { number }
	local hits = {}
	if def.shape == "chain" then
		local at, left = flat(from), table.clone(targets)
		local index = {}
		for i in targets do
			index[i] = i
		end
		while #hits < def.count and #left > 0 do
			local best, gap = nil, def.range
			for i, target in left do
				local d = flat(target.pos - at).Magnitude - target.size / 2
				if d <= gap then
					best, gap = i, d
				end
			end
			if not best then
				break
			end
			at = flat(left[best].pos)
			table.insert(hits, index[best])
			table.remove(left, best)
			table.remove(index, best)
		end
		return hits
	end
	for i, target in targets do
		local inside
		if def.shape == "line" then
			inside = Reglas.enLinea(from, dir, def.length, def.width, target.pos, target.size / 2)
		else
			inside = flat(target.pos - from).Magnitude <= (def.radius or def.range) + target.size / 2
		end
		if inside then
			table.insert(hits, i)
		end
	end
	return hits
end

------------------------------------------------------------------ DEFENSA
-- Te llega un golpe. me = { guardia, guardiaDesde, paradaLista, esquivaHasta, graciaHasta }. front = lo tienes
-- delante. rtt = ida y vuelta de la conexión (0 en la práctica): se perdona la mitad, con tope.
-- "esquiva" · "parada" · "bloqueo" · "recibe" · nil (te acaban de dar: un respiro)
function Reglas.juzga(me, now: number, unblockable: boolean, front: boolean, rtt: number?): string?
	local G = Practica.GUARDIA
	if now < me.esquivaHasta then
		return "esquiva"
	elseif now < me.graciaHasta then
		return nil
	elseif me.guardia and front and not unblockable then
		local late = math.min((rtt or 0) / 2, G.margenRed)
		return if me.paradaLista and now - me.guardiaDesde <= G.parada + late then "parada" else "bloqueo"
	end
	return "recibe"
end
function Reglas.deFrente(from: Vector3, look: Vector3, attacker: Vector3): boolean
	local delta = flat(attacker - from)
	return delta.Magnitude < 0.5 or unit(look, AHEAD):Dot(delta.Unit) >= Practica.GUARDIA.frente
end

-- Hacia dónde esquivas: a donde muevas la palanca. Quieto, hacia fuera de la marca que te amenaza (de lado
-- en una línea, alejándote del centro en un círculo); sin amenaza, hacia atrás.
function Reglas.salida(me: Vector3, move: Vector3?, look: Vector3, threat): Vector3
	if move and flat(move).Magnitude > 0.1 then
		return unit(move, look)
	end
	if threat then
		local delta = flat(me - threat.pos)
		if threat.forma == "linea" then
			local dir = unit(threat.look, AHEAD)
			local side = delta - dir * delta:Dot(dir)
			return unit(side, Vector3.new(-dir.Z, 0, dir.X))
		end
		return unit(delta, -unit(look, AHEAD))
	end
	return -unit(look, AHEAD)
end

------------------------------------------------------------------ EL RIVAL
-- La zona que ocupa cada ataque: lo que se pinta en el suelo es lo que pega.
function Reglas.zona(name: string, size: number, room: number?)
	local def = Combat.Attacks[name]
	if def.radius then
		return { forma = "circulo", radio = def.radius + size / 2, imparable = def.unblockable == true }
	elseif def.distance then
		return { forma = "linea", largo = math.min(def.distance, room or def.distance) + size / 2, ancho = def.width + size * 0.5, imparable = false }
	elseif def.speed then
		return { forma = "linea", largo = math.min(def.range, (room or def.range) + size), ancho = 1.6, fina = true, imparable = false }
	end
	return { forma = "linea", largo = size / 2 + 5.5, ancho = 5, imparable = false }
end
-- ¿Está dentro de la zona pintada? body = medio cuerpo que cuenta.
function Reglas.dentro(zone, pos: Vector3, look: Vector3, point: Vector3, body: number?): boolean
	if zone.forma == "circulo" then
		return flat(point - pos).Magnitude <= zone.radio
	end
	local delta, dir = flat(point - pos), unit(look, AHEAD)
	local along = delta:Dot(dir)
	return along >= -1 and along <= zone.largo + 0.5 and (delta - dir * along).Magnitude <= zone.ancho / 2 + (body or 0.8)
end

function Reglas.rival(pos: Vector3, look: Vector3, now: number)
	local R = Practica.RIVAL
	return {
		pos = flat(pos), look = unit(look, AHEAD), size = R.talla, vida = R.vida, vidaMax = R.vida,
		estado = "Rising", desde = now, hasta = now + 0.9, proximo = now + 1.6,
		ataque = nil :: string?, ultimo = nil :: string?, zona = nil :: any,
		empuje = ZERO, atras = 0, tocado = false, quieto = false,
	}
end

local function set(r, state: string, seconds: number, now: number)
	r.estado, r.desde, r.hasta = state, now, now + seconds
end

-- Le das. Devuelve "golpe", "cae" o nil si ahora no se le puede dar.
function Reglas.hiere(r, force: number, stagger: number, push: number, dir: Vector3, now: number): string?
	if r.estado == "Rising" or r.estado == "Dying" or r.estado == "Fuera" then
		return nil
	end
	r.vida = math.max(0, r.vida - force)
	r.empuje = unit(dir, r.look) * push
	if r.vida <= 0 then
		r.zona = nil
		set(r, "Dying", 0.75, now)
		return "cae"
	end
	if stagger > 0 then
		r.zona = nil
		set(r, "Stagger", math.max(stagger, if r.estado == "Stagger" then r.hasta - now else 0), now)
	end
	return "golpe"
end

local function clampRoom(pos: Vector3, limit: number): Vector3
	return if pos.Magnitude > limit then pos.Unit * limit else pos
end
-- Studs que hay desde `pos` hasta el borde de la sala (círculo centrado en el origen) en esa dirección.
function Reglas.hasta(pos: Vector3, dir: Vector3, limit: number): number
	local b = pos:Dot(dir)
	return math.max(0, -b + math.sqrt(math.max(0, b * b - (pos:Dot(pos) - limit * limit))))
end

-- Distancia (entre centros) desde la que lanza cada ataque.
local function wanted(name: string, size: number): (number, number)
	local def = Combat.Attacks[name]
	if def.distance then
		return 13, 30
	elseif def.speed then
		return 12, 32
	elseif def.radius then
		return 0, def.radius + size / 2 - 3.5
	end
	return 0, size / 2 + 4.6
end

local function choose(r, attacks: { string }, random: () -> number): string?
	if #attacks == 0 then
		return nil
	end
	local options = {}
	for _, name in attacks do
		if name ~= r.ultimo or #attacks == 1 then
			table.insert(options, name)
		end
	end
	return options[math.min(#options, math.floor(random() * #options) + 1)]
end

-- ¿Cuándo te llega lo que prepara (misma hora que ctx.ahora)? nil si no va hacia ti. Son las cuentas de Reglas.anda
-- puestas al revés, así que el letrero marca el instante exacto. margin = studs de más: mejor avisar que callar.
-- El disparo que ya vuela lo lleva quien mueve la broca.
function Reglas.llegada(r, point: Vector3, now: number, margin: number?): number?
	local state, zone = r.estado, r.zona
	if not zone or r.tocado or (state ~= "Windup" and state ~= "Strike") then
		return nil
	end
	local def = Combat.Attacks[r.ataque]
	local from = if state == "Strike" and not def.distance then r.sale or r.pos else r.pos
	if not Reglas.dentro(zone, from, r.look, point, 0.8 + (margin or 0)) then
		if zone.forma ~= "circulo" or flat(point - from).Magnitude > zone.radio + (margin or 0) then
			return nil
		end
	end
	local start = if state == "Windup" then r.hasta else r.desde
	local delta = flat(point - from)
	local along = delta:Dot(r.look)
	if def.distance then
		local reach = def.width / 2 + r.size / 2
		local side = (delta - r.look * along).Magnitude
		local run = along - math.sqrt(math.max(0, reach * reach - side * side))
		return (if state == "Windup" then start else now) + math.max(0, run) / (def.distance / def.strike)
	elseif def.speed then
		return start + 0.3 * def.strike + math.max(0, along - Reglas.boca(r.size)) / def.speed
	end
	return start + 0.5 * def.strike
end
-- De dónde sale la broca que dispara, por delante de su centro.
function Reglas.boca(size: number): number
	return size * 0.5 + 1.2
end

-- Un paso del rival. ctx = { ahora, dt, jugador, libre, ataques, aviso, pausa, limite, azar, golpea, falla }
--   jugador  posición respecto al centro de la sala       libre  se te puede atacar (no estás aturdido)
--   golpea(nombre, zona) -> "parada" si la has parado      falla(nombre, zona) no te ha dado      azar() de 0 a 1
-- Devuelve lo que ha pasado, para pintarlo: { { tipo = "estado" | "aviso" | "disparo" | "vuelve", ... } }
function Reglas.anda(r, ctx)
	local R = Practica.RIVAL
	local now, dt = ctx.ahora, ctx.dt
	local out = {}
	local before = r.estado
	local limit = ctx.limite - r.size / 2
	local delta = flat(ctx.jugador - r.pos)
	local distance = delta.Magnitude
	local toward = unit(delta, r.look)
	r.atras = 0

	-- Lo que le empujas se gasta en un par de décimas.
	if r.empuje.Magnitude > 0.05 then
		local move = r.empuje * math.min(1, dt * 11)
		r.pos = clampRoom(r.pos + move, limit)
		r.empuje -= move
	end

	local state = r.estado
	if state == "Rising" then
		if now >= r.hasta then
			set(r, "Chase", 0, now)
		end
	elseif state == "Chase" then
		r.look = Reglas.gira(r.look, toward, 300 * dt)
		if ctx.libre and now >= r.proximo and not r.plan then
			r.plan = choose(r, ctx.ataques, ctx.azar)
			r.planHasta = now + 1.8
		end
		local near, far = 0, math.max(R.cerca + r.size / 2, 0)
		if r.plan then
			near, far = wanted(r.plan, r.size)
		elseif #ctx.ataques == 0 then
			near, far = 0, math.huge -- quieto: solo te mira
		end
		if distance > far then
			r.pos = clampRoom(r.pos + toward * math.min(R.velocidad * dt, distance - far), limit)
		elseif distance < near then
			r.pos = clampRoom(r.pos - toward * math.min(R.velocidad * 0.8 * dt, near - distance), limit)
		end
		-- Dos cuerpos no se meten uno dentro de otro.
		local touch = r.size / 2 + 1.6
		if distance < touch and distance > 0.05 then
			r.pos = clampRoom(r.pos - toward * (touch - distance), limit)
		end
		local ready = r.plan and (distance <= far + 0.3 and distance >= near - 0.3 or now >= r.planHasta)
		if ready and ctx.libre and Reglas.angulo(r.look, toward) < 25 then
			local name = r.plan
			local def = Combat.Attacks[name]
			r.plan, r.ataque, r.ultimo, r.tocado = nil, name, name, false
			r.zona = Reglas.zona(name, r.size, Reglas.hasta(r.pos, r.look, limit))
			set(r, "Windup", def.windup * ctx.aviso, now)
			table.insert(out, { tipo = "aviso", ataque = name, zona = r.zona, dura = def.windup * ctx.aviso, golpe = def.strike })
		end
	elseif state == "Windup" then
		local def = Combat.Attacks[r.ataque]
		local left = r.hasta - now
		local lock = if r.zona.forma == "linea" and (def.distance or def.speed) then R.fijaPunteria else 0.14
		if left > lock and r.zona.forma == "linea" then
			r.look = Reglas.gira(r.look, toward, 200 * dt)
			if def.distance or def.speed then
				r.zona.largo = Reglas.zona(r.ataque, r.size, Reglas.hasta(r.pos, r.look, limit)).largo
			end
		end
		if not def.radius then
			r.atras = 1.5 * math.sin(math.clamp(1 - left / math.max(r.hasta - r.desde, 0.01), 0, 1) * math.pi / 2)
		end
		if now >= r.hasta then
			r.atras, r.sale = 0, r.pos
			set(r, "Strike", def.strike, now)
		end
	elseif state == "Strike" then
		local def = Combat.Attacks[r.ataque]
		local u = math.clamp((now - r.desde) / def.strike, 0, 1)
		local result = nil
		if def.distance then
			local move = math.min(def.distance / def.strike * dt, Reglas.hasta(r.pos, r.look, limit))
			r.pos = clampRoom(r.pos + r.look * move, limit)
			if not r.tocado and flat(ctx.jugador - r.pos).Magnitude <= def.width / 2 + r.size / 2 then
				r.tocado = true
				result = ctx.golpea(r.ataque, r.zona)
			end
			if move < 0.02 then
				r.hasta = now
			end
		elseif def.speed then
			if u >= 0.3 and not r.tocado then
				r.tocado = true
				table.insert(out, { tipo = "disparo", ataque = r.ataque, look = r.look, rapidez = def.speed, vida = r.zona.largo / def.speed })
			end
		else
			if def.radius == nil then
				r.pos = r.sale + r.look * math.sin(u * math.pi) * (if r.ataque == "Jab" then 2.5 else 3.5)
			end
			if u >= 0.5 and not r.tocado then
				r.tocado = true
				-- La zona es la que se ha pintado: sale de donde estaba, no de donde llega la estocada.
				if Reglas.dentro(r.zona, r.sale, r.look, ctx.jugador) then
					result = ctx.golpea(r.ataque, r.zona)
				else
					ctx.falla(r.ataque, r.zona)
				end
			end
		end
		if result == "parada" then
			r.pos = clampRoom(if def.distance then r.pos else r.sale, limit)
			r.zona = nil
			set(r, "Stagger", Combat.PARRY_STAGGER, now)
		elseif now >= r.hasta and r.estado == "Strike" then
			if def.distance and not r.tocado then
				ctx.falla(r.ataque, r.zona)
			end
			r.zona = nil
			if not def.distance and not def.speed and not def.radius then
				r.pos = r.sale
			end
			set(r, "Recover", def.recover * math.max(0.75, ctx.pausa), now)
		end
	elseif state == "Recover" or state == "Stagger" then
		if now >= r.hasta then
			set(r, "Chase", 0, now)
			r.proximo = now + (if state == "Stagger" then 0.5 else 0.35) * ctx.pausa
		end
	elseif state == "Dying" then
		if now >= r.hasta then
			set(r, "Fuera", R.vuelve, now)
		end
	elseif state == "Fuera" then
		if now >= r.hasta then
			r.vida, r.plan, r.ataque, r.empuje = r.vidaMax, nil, nil, ZERO
			-- Vuelve lejos de ti, al otro lado de la sala, mirando hacia ti.
			local away = unit(-flat(ctx.jugador), Vector3.new(1, 0, 0))
			r.pos = clampRoom(flat(ctx.jugador) + away * (Practica.SALA.rival + 3), limit)
			r.look = unit(ctx.jugador - r.pos, r.look)
			set(r, "Rising", 0.9, now)
			r.proximo = now + 1.4
			table.insert(out, { tipo = "vuelve" })
		end
	end
	if r.estado ~= before then
		table.insert(out, { tipo = "estado", estado = r.estado, antes = before })
	end
	return out
end

return Reglas
