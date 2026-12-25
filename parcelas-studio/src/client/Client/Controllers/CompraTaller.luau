-- Un toque, un cobro, en el taller y en la mochila (josemi, 25-12: con 960 monedas, dos toques en «COMPRAR 60» a
-- 180 ms cobraban el taladro de 60 y el de 900; con 12.000, dos niveles de Mochila).
-- Se manda lo que enseñaba el botón y el servidor no cobra otra cosa (GameService, con Shared/Compra):
--   taladro   Request("Drill", id, { precio })          mejora   Request("Upgrade", cuál, { precio, nivel })
-- El freno es de la acción, no de la oferta: un taladro cada vez, y un nivel cada vez de cada mejora. Va desde que se
-- manda hasta que contesta (o hasta ANSWER_SECONDS), se toque donde se toque: taller, móvil o mochila, ratón o mando.
-- El estado nuevo llega antes que la respuesta (GameService lo manda primero) y ya trae otro nivel y otro precio: eso
-- no suelta el freno. Antes la clave llevaba el precio, y un segundo toque compraba lo siguiente (5.400 y 5.670).
--   CompraTaller.pide(request, accion, que, visto, falla)       falla: que tiemble el botón que se ha tocado
--   CompraTaller.pidiendo(accion, que, visto) -> true mientras espera (el botón dice CompraTaller.ESPERA)
--   CompraTaller.alCambiar(pinta)   cada ventana que compra se apunta una vez: al empezar y al soltarse la espera se
--     repintan todas. Con la compra pedida en la mochila, el taller se quedaba en «Comprando…» si se rechazaba o vencía.
local ANSWER_SECONDS = 4 -- lo que se espera la respuesta antes de dejar pedir otra vez
-- Recién contestada, el botón ya enseña lo siguiente: el toque que venía de camino no lo compra.
local LOOK_SECONDS = { Drill = 1, Upgrade = 0.25 }

local CompraTaller = { ESPERA = "Comprando…" }
local hasta: { [string]: number } = {} -- acción -> hasta cuándo se espera su respuesta
local calma: { [string]: number } = {} -- acción recién cobrada -> hasta cuándo no se compra lo siguiente
local cobrada: { [string]: { oferta: string, hasta: number } } = {} -- lo ya comprado, por si su estado aún no ha llegado
local ventanas: { () -> () } = {}

local function freno(accion: string, que: any): string
	return if accion == "Drill" then accion else accion .. ":" .. tostring(que)
end
local function oferta(que: any, visto): string
	return string.format("%s:%s:%s", tostring(que), tostring(visto.nivel), tostring(visto.precio))
end

function CompraTaller.alCambiar(pinta: () -> ())
	table.insert(ventanas, pinta)
end
local function repinta()
	for _, pinta in ventanas do
		task.spawn(pinta) -- cada una por su cuenta: un fallo al pintar no deja a las demás esperando
	end
end

function CompraTaller.pidiendo(accion: string, que: any, visto): boolean
	local cosa, now = freno(accion, que), os.clock()
	local ya = cobrada[cosa]
	return (hasta[cosa] or 0) > now or (ya ~= nil and ya.hasta > now and ya.oferta == oferta(que, visto))
end

function CompraTaller.pide(request, accion: string, que: any, visto, falla: () -> ())
	local cosa, now = freno(accion, que), os.clock()
	if CompraTaller.pidiendo(accion, que, visto) then
		return
	elseif (calma[cosa] or 0) > now then
		falla()
		return
	end
	local fin = now + ANSWER_SECONDS
	hasta[cosa] = fin
	repinta()
	request(accion, que, visto, function(ok)
		if ok then
			calma[cosa] = os.clock() + (LOOK_SECONDS[accion] or 0)
			cobrada[cosa] = { oferta = oferta(que, visto), hasta = fin }
		end
		if hasta[cosa] ~= fin then
			return -- contesta fuera de plazo: el freno de ahora es de otra compra
		end
		hasta[cosa] = nil
		repinta()
		if not ok then
			falla()
		end
	end)
	task.delay(ANSWER_SECONDS, function()
		if hasta[cosa] == fin then
			hasta[cosa] = nil
		end
		repinta()
	end)
end

return CompraTaller
