-- AVISOS DE LOS MECAS EN EL CLIENTE. Quien anima, monta o compra un meca lo cuenta aquí; el sonido, los
-- efectos y el tutorial se apuntan a lo que les interesa. Es solo para lo que se ve y se oye: por aquí no
-- pasa nada que dé monedas ni que mire el servidor.
-- La lista de avisos y lo que lleva cada uno está en el contrato del lote (CONTRATO.md de mecas-2512).
--
--   local quitar = MecaEventos.conectar("meca_golpe", function(info) ... end)
--   MecaEventos.atender("sonido", { "meca_golpe", "meca_paso" }) -- «de estos me ocupo yo»
--   if not MecaEventos.atendido("sonido", "meca_paso") then ... end -- sonido de reserva
local MecaEventos = {}

type Info = { [string]: any }
type Fn = (Info) -> ()

local oyentes: { [string]: { Fn } } = {}
local dueno: { [string]: { [string]: boolean } } = { sonido = {}, efectos = {} }

-- fn(info) en cada aviso con ese nombre. Devuelve una función que lo quita.
function MecaEventos.conectar(nombre: string, fn: Fn): () -> ()
	local lista = oyentes[nombre]
	if not lista then
		lista = {}
		oyentes[nombre] = lista
	end
	table.insert(lista, fn)
	return function()
		local i = table.find(lista, fn)
		if i then
			table.remove(lista, i)
		end
	end
end

-- Cada oyente va en su propio hilo: si uno falla, los demás y la partida siguen.
function MecaEventos.emitir(nombre: string, info: Info?)
	local lista = oyentes[nombre]
	if not lista then
		return
	end
	local datos = info or {}
	for _, fn in table.clone(lista) do
		task.spawn(fn, datos)
	end
end

-- capa = "sonido" o "efectos". A partir de aquí esos avisos los pinta o los suena quien llama, y se calla
-- la versión mínima de reserva.
function MecaEventos.atender(capa: string, nombres: { string })
	local mapa = dueno[capa]
	if not mapa then
		mapa = {}
		dueno[capa] = mapa
	end
	for _, nombre in nombres do
		mapa[nombre] = true
	end
end

function MecaEventos.atendido(capa: string, nombre: string): boolean
	local mapa = dueno[capa]
	return mapa ~= nil and mapa[nombre] == true
end

return MecaEventos
