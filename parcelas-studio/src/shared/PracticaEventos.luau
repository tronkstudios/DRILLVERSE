-- Lo que pasa en el combate de práctica, para quien lo vista o lo haga sonar (solo cliente). Misma forma que
-- PicarEventos: conectar(evento, fn) devuelve cómo desconectar; atender(quien, eventos) dice «de estos me ocupo
-- yo» y apaga mi reserva. Los nombres y los campos, en entregas/combate-2512/contratos.md.
-- Reglas: los oyentes no esperan ni crean piezas sin tope, y no cambian `info` (la misma tabla va a todos).
local PracticaEventos = {}

local listeners = {} :: { [string]: { (any) -> () } }
local owners = {} :: { [string]: { [string]: boolean } }
local warned = {}

function PracticaEventos.conectar(event: string, fn: (any) -> ()): () -> ()
	local list = listeners[event]
	if not list then
		list = {}
		listeners[event] = list
	end
	table.insert(list, fn)
	return function()
		local at = table.find(list, fn)
		if at then
			table.remove(list, at)
		end
	end
end

-- quien = "sonido" o "efectos".
function PracticaEventos.atender(who: string, events: { string })
	owners[who] = owners[who] or {}
	for _, event in events do
		owners[who][event] = true
	end
end

function PracticaEventos.atendido(who: string, event: string): boolean
	return owners[who] ~= nil and owners[who][event] == true
end

-- Un oyente que falla avisa una vez y no para a los demás ni al golpe.
function PracticaEventos.emite(event: string, info: any?)
	local list = listeners[event]
	if not list then
		return
	end
	for _, fn in table.clone(list) do
		local ok, err = pcall(fn, info or {})
		if not ok and not warned[fn] then
			warned[fn] = true
			warn("[PracticaEventos] " .. event, err)
		end
	end
end

return PracticaEventos
