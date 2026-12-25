-- Cuentas del suceso cooperativo (la Megaveta). Aquí no hay mapa, instancias ni esperas: solo números.
--   * Se aporta TIEMPO picando, no fuerza ni cadencia: el primer taladro vale lo mismo que el último.
--   * Quien entra solo puede acelerar. Entrar tarde, pararse o irse nunca lo pone más difícil a los demás.
--   * Cada partida lleva su libro (data.eventos): un suceso se cobra una vez, aunque cambies de servidor,
--     y lo que has aportado se guarda aunque te vayas antes del final.
-- Los números están en Config/Enganche.MEGAVETA.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local M = require(ReplicatedStorage:WaitForChild("Shared").Config.Enganche).MEGAVETA

local EventoCoop = {}
EventoCoop.PASO = 0.25 -- s entre vueltas del servidor
local CUBO = M.RAIZ * 2 -- s de pico que se pueden tener a cuenta (dos raíces seguidas)

local function finito(n)
	return type(n) == "number" and n == n and n >= 0 and n < math.huge
end

------------------------------------------------------------------ LIBRO DE CADA PARTIDA
-- data.eventos = { ultimo = último suceso cobrado, rotas = cuántas ha ayudado a romper,
--                  curso = { id, aporte (s), raices } mientras quede uno por cobrar }
function EventoCoop.libro(data)
	local libro = data.eventos
	if type(libro) ~= "table" then
		libro = {}
		data.eventos = libro
	end
	if not finito(libro.ultimo) then
		libro.ultimo = 0
	end
	if not finito(libro.rotas) then
		libro.rotas = 0
	end
	local curso = libro.curso
	if curso ~= nil and (type(curso) ~= "table" or not finito(curso.id) or not finito(curso.aporte)) then
		libro.curso = nil
	elseif curso and not finito(curso.raices) then
		curso.raices = 0
	end
	return libro
end

-- Parte del premio, de 0 a 1, según los segundos aportados.
function EventoCoop.parte(aporte, rota)
	if aporte < M.MIN_SEGUNDOS then
		return 0
	end
	return math.clamp(aporte / M.PREMIO_ENTERO, M.MIN_SHARE, 1) * (rota and 1 or M.FAILED_SHARE)
end

-- Cierra el suceso que la partida tuviera a medias. Lo apunta como cobrado ANTES de que nadie dé nada.
-- nil = no había nada; 0 = no llegó al mínimo (no gasta su oportunidad).
function EventoCoop.cobrar(data, rota)
	local libro = EventoCoop.libro(data)
	local curso = libro.curso
	if not curso then
		return nil
	end
	libro.curso = nil
	local parte = EventoCoop.parte(curso.aporte, rota)
	if parte > 0 then
		libro.ultimo = math.max(libro.ultimo, curso.id)
		if rota then
			libro.rotas += 1
		end
	end
	return parte, curso
end

------------------------------------------------------------------ EL SUCESO
function EventoCoop.nuevo(id)
	return { id = id, hecho = 0, ritmo = 0, gente = 0, quien = {} }
end

-- true si esta partida puede cobrar este suceso; false si ya lo cobró (en otro servidor).
function EventoCoop.entrar(s, quien, data)
	local libro = EventoCoop.libro(data)
	if s.id <= libro.ultimo then
		return false
	end
	if not libro.curso or libro.curso.id ~= s.id then
		libro.curso = { id = s.id, aporte = 0, raices = 0 }
	end
	return true
end

local function aporta(s, quien, data, segundos)
	local e = s.quien[quien]
	e.cubo = math.min(e.cubo + segundos, CUBO)
	local antes = e.aporte
	e.aporte += segundos
	if antes < M.MIN_SEGUNDOS and e.aporte >= M.MIN_SEGUNDOS then
		s.gente += 1 -- ya participa de verdad
	end
	if not EventoCoop.entrar(s, quien, data) then
		return nil
	end
	local curso = data.eventos.curso
	curso.aporte += segundos
	return curso
end

local function entrada(s, quien)
	local e = s.quien[quien]
	if not e then
		e = { cubo = 0, aporte = 0 }
		s.quien[quien] = e
	end
	return e
end

-- Un golpe a la roca grande: vale el rato que llevas picando sin parar, nunca más de TOQUE.
function EventoCoop.golpe(s, quien, data, ahora)
	local e = entrada(s, quien)
	local segundos = if e.golpe then math.clamp(ahora - e.golpe, 0, M.TOQUE) else M.TOQUE / 2
	e.golpe = ahora
	return aporta(s, quien, data, segundos)
end

-- Una raíz rota en cualquier mina.
function EventoCoop.raiz(s, quien, data)
	entrada(s, quien)
	local curso = aporta(s, quien, data, M.RAIZ)
	if curso then
		curso.raices += 1
	end
	return curso
end

-- Avanza dt segundos. true = se acaba de romper. A solas va a 1 segundo por segundo; cada persona más
-- lo acelera un poco menos que la anterior, y nunca se baja de GRUPO segundos: da tiempo a llegar.
function EventoCoop.paso(s, dt)
	local suma = 0
	for _, e in s.quien do
		local gasto = math.min(e.cubo, dt)
		e.cubo -= gasto
		suma += gasto
	end
	local n = suma / dt
	s.ritmo = math.min(n, 1) + (M.SOLO / M.GRUPO - 1) * (1 - 0.5 ^ math.max(n - 1, 0))
	s.hecho = math.min(s.hecho + s.ritmo * dt, M.SOLO)
	return s.hecho >= M.SOLO - 1e-6
end

-- Segundos que le quedan al ritmo de ahora. Sin nadie picando, infinitos.
function EventoCoop.quedan(s)
	return if s.ritmo > 0 then (M.SOLO - s.hecho) / s.ritmo else math.huge
end

-- Lo que falta, de 100 a 0. Solo es 0 cuando está rota.
function EventoCoop.vida(s)
	if s.hecho >= M.SOLO - 1e-6 then
		return 0
	end
	return math.clamp(math.ceil(100 * (1 - s.hecho / M.SOLO)), 1, 100)
end

return EventoCoop
