-- Lo que pasa cuando una mina se queda sin rocas y el suelo cede (josemi, 25-12). Solo en el cliente: lo lanza
-- Controllers/MinaNivel leyendo los atributos que pone el servidor (MinaNiveles), así que también cuadra para
-- quien entra tarde. Efectos, Sonido y Guía se conectan aquí.
--   local quitar = CapaEventos.conectar("suelo_roto", function(info) ... end)
--   CapaEventos.atender("efectos", { "suelo_roto" })  -- «de esto me ocupo yo»: se apaga lo que ponía MinaNivel
-- Nombres, en orden:
--   capa_agotada  última roca rota: el suelo cruje (dura info.dura segundos)
--   suelo_roto    el suelo cede ahora mismo: quien esté encima cae info.caida studs, sin daño
--   capa_llegada  tu personaje pisa la capa nueva (solo quien ha caído; info.mio = true)
--   capa_lista    ha salido la fila de rocas de la capa
--   capa_fondo    fila entera de la última capa: el suelo aguanta y las rocas vuelven a salir
--   capa_reinicio la mina se quedó vacía y vuelve a la capa 1
-- info = { parcela, nivel, destino, centro (Vector3 en el suelo que se rompe), medio (Vector3, media planta),
--          suelo (altura Y de la capa de destino), caida, dura, dentro (¿estás en esa mina?), mio }
local CapaEventos = {}

local oyentes: { [string]: { (any) -> () } } = {}
local atendidos: { [string]: { [string]: boolean } } = {}

function CapaEventos.conectar(nombre: string, fn: (any) -> ()): () -> ()
	oyentes[nombre] = oyentes[nombre] or {}
	table.insert(oyentes[nombre], fn)
	return function()
		local at = table.find(oyentes[nombre], fn)
		if at then
			table.remove(oyentes[nombre], at)
		end
	end
end

function CapaEventos.atender(quien: string, nombres: { string })
	atendidos[quien] = atendidos[quien] or {}
	for _, nombre in nombres do
		atendidos[quien][nombre] = true
	end
end

function CapaEventos.atendido(quien: string, nombre: string): boolean
	return atendidos[quien] ~= nil and atendidos[quien][nombre] == true
end

function CapaEventos.lanzar(nombre: string, info: any)
	for _, fn in table.clone(oyentes[nombre] or {}) do
		task.spawn(fn, info)
	end
end

return CapaEventos
