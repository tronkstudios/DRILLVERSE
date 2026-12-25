-- LO QUE SABE EL HANGAR DE MECAS (no crea nada en pantalla: así se prueba solo). Qué mecas tienes, qué pone el
-- botón de cada uno, cuánto falta y a qué ritmo ganas. Aquí solo se decide lo que se ENSEÑA: quien mira el saldo,
-- cobra y equipa es el servidor (MechaService), y HangarController le pregunta.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Mecha.MechaConfig)
local Catalogo = require(Shared.Mecha.MecaCatalogo)
local Modelos = require(Shared.Mecha.MecaModelos)
local Fields = require(Shared.Config.Fields)
local NumberFormat = require(Shared.NumberFormat)

local Estado = {}

-- Los mecas de geoda son de otro lote: si su lista no está, aquí no se habla de ellos.
local moduloGeoda = Shared.Config:FindFirstChild("GeodaMecas")
local Geoda: any = if moduloGeoda then require(moduloGeoda) else nil
Estado.HAY_GEODA = Geoda ~= nil

------------------------------------------------------------------ LOS MECAS
-- Los del hangar tienen número (1 a 8) y los de geoda, un nombre («geo_granate»).
function Estado.deGeoda(id: any): boolean
	return type(id) == "string"
end
function Estado.def(id: any): any
	if type(id) == "string" then
		return Geoda and Geoda.def(id)
	end
	return Config.Mechas[id]
end
function Estado.nombre(id: any): string
	local def = Estado.def(id)
	return def and (def.name or def.nombre) or "Meca"
end
-- Los tres colores con los que sale su modelo.
function Estado.colores(id: any, pintura: number?): (Color3, Color3, Color3)
	local bote = Config.Paints[pintura or 1]
	if bote and bote.main then
		return bote.main, bote.accent, bote.glow
	end
	local d = if type(id) == "string" then Estado.def(id) else Modelos.DISENOS[id]
	return d.main, d.accent, d.glow
end
-- Con qué fuerza pica: los del hangar, con la suya; los de geoda, con la de tu mejor meca (o la del primero).
function Estado.fuerza(id: any, nivel: number): any
	return Catalogo.LISTA[if type(id) == "string" then math.max(nivel, 1) else id]
end
-- Precio de un meca. El del siguiente lo dice el servidor; si al comprar contesta con otro, manda ese.
local corregidos: { [number]: number } = {}
function Estado.precio(id: number): number
	local suyo = if player:GetAttribute("MecaSiguiente") == id then player:GetAttribute("MecaPrecio") else nil
	return corregidos[id] or suyo or Catalogo.LISTA[id].precio
end
function Estado.corregir(id: number, precio: number)
	corregidos[id] = precio
end
function Estado.olvidar() -- el servidor ha vuelto a decir el precio: lo corregido ya no cuenta
	corregidos = {}
end

------------------------------------------------------------------ TÚ, AHORA MISMO
-- extra = lo que el servidor ya ha contestado y sus atributos no dicen: { obra, fin, puesto, pintura = la de los ocho del
-- hangar, pinturas = { [id de geoda] = la suya }, duda = { id, texto } de una compra que aún está comprobando }.
function Estado.leer(extra: any?): any
	local datos = player:FindFirstChild("leaderstats")
	local monedas = datos and datos:FindFirstChild("Monedas")
	local nivel = player:GetAttribute("MecaNivel") or 0
	local siguiente = Catalogo.siguiente(nivel)
	local s = {
		monedas = if monedas then monedas.Value else 0,
		nivel = nivel,
		siguiente = siguiente and siguiente.id,
		puesto = extra and extra.puesto or player:GetAttribute("MecaEquipado"),
		obra = player:GetAttribute("MecaObra"),
		fin = player:GetAttribute("MecaObraFin") or 0,
		pintura = extra and extra.pintura or 1,
		pinturas = extra and extra.pinturas or {},
		duda = extra and extra.duda,
		mios = {},
	}
	if not s.obra and extra and extra.obra and workspace:GetServerTimeNow() < extra.fin + 3 then
		s.obra, s.fin = extra.obra, extra.fin
	end
	for id = 1, nivel do
		table.insert(s.mios, id)
	end
	if Geoda then
		for id in string.gmatch(player:GetAttribute("MecasGeoda") or "", "[^,%s]+") do
			if Geoda.def(id) then
				table.insert(s.mios, id)
			end
		end
	end
	return s
end
function Estado.tuyo(id: any, s): boolean
	return table.find(s.mios, id) ~= nil
end
-- Los ocho del hangar comparten pintura; cada meca de geoda lleva la suya (sin nada, la de fábrica).
function Estado.pintura(id: any, s): number
	return if type(id) == "string" then s.pinturas[id] or 1 else s.pintura
end
-- Con cuál se enseña: con la suya si es tuyo o se está montando; si no, con la de fábrica.
function Estado.tono(id: any, s): number
	return if s.obra == id or Estado.tuyo(id, s) then Estado.pintura(id, s) else 1
end
function Estado.quedan(s): number
	return math.max(0, math.ceil(s.fin - workspace:GetServerTimeNow()))
end
-- Parte de la obra que ya está hecha, de 0 a 1.
function Estado.hecho(s): number
	local ficha = Catalogo.LISTA[s.obra]
	local total = math.max(ficha and ficha.obra or 1, 1)
	return math.clamp(1 - (s.fin - workspace:GetServerTimeNow()) / total, 0, 1)
end
function Estado.reloj(segundos: number): string
	return string.format("%d:%02d", segundos // 60, segundos % 60)
end

------------------------------------------------------------------ TU RITMO
-- Monedas por segundo de los últimos cinco minutos, en cajas de diez segundos. Solo cuentan las subidas: comprar
-- no resta. Hasta tener un minuto de datos y dos ingresos no se dice nada.
local MEMORIA, MINIMO, CAJA = 300, 60, 10
local cajas: { [number]: number } = {}
local ultimo: number?, desde = nil, 0
function Estado.apuntar(monedas: number, ahora: number)
	if ultimo == nil then
		desde = ahora -- la primera cifra es la de tu partida al cargar, no algo que hayas ganado ahora
	elseif monedas > ultimo then
		local caja = ahora // CAJA
		cajas[caja] = (cajas[caja] or 0) + monedas - ultimo
	end
	ultimo = monedas
end
function Estado.ritmo(ahora: number): number?
	local suma, veces = 0, 0
	for caja, cuanto in cajas do
		if ahora - caja * CAJA > MEMORIA then
			cajas[caja] = nil
		else
			suma += cuanto
			veces += 1
		end
	end
	local tiempo = math.min(ahora - desde, MEMORIA)
	return if veces >= 2 and tiempo >= MINIMO then suma / tiempo else nil
end
-- «unos 6 min». Más allá de unas horas no ayuda a nadie: nil.
function Estado.rato(falta: number, ahora: number): string?
	local ritmo = Estado.ritmo(ahora)
	if not ritmo then
		return nil
	end
	local minutos = math.ceil(falta / ritmo / 60)
	if minutos <= 1 then
		return "menos de 1 min"
	elseif minutos <= 10 then
		return "unos " .. minutos .. " min"
	elseif minutos <= 90 then
		return "unos " .. math.ceil(minutos / 5) * 5 .. " min"
	elseif minutos <= 300 then
		return "unas " .. math.ceil(minutos / 60) .. " horas"
	end
	return nil
end
local function mina(): string
	local campo = Fields[player:GetAttribute("UltimaMina")]
	return if campo then campo.name else "la mina"
end

------------------------------------------------------------------ EL BOTÓN
-- Qué enseña y qué hace el botón de un meca. tramite = { seguro = id que espera el segundo toque, espera = id que se
-- le ha pedido al servidor }.
--   cual  = "comprar" o "equipar": cada uno tiene su dibujo y su marca para la guía.
--   hacer = "comprar", "equipar", "falta" (no te llega), "anterior" (lleva al que toca) o nil (nada que hacer).
function Estado.boton(id: any, s, tramite: any?): any
	local t = tramite or {}
	local ahora = os.clock()
	if s.obra == id then
		return { caso = "obra", cual = "equipar", texto = "MONTANDO " .. Estado.reloj(Estado.quedan(s)), color = "grey",
			ayuda = "Se está montando. Puedes cerrar y seguir jugando." }
	elseif s.puesto == id then
		return { caso = "puesto", cual = "equipar", texto = "EQUIPADO", color = "grey", ayuda = "Lo llevas puesto. Súbete a él en la mina." }
	elseif Estado.tuyo(id, s) then
		if t.espera == id then
			return { caso = "espera", cual = "equipar", texto = "UN MOMENTO", color = "grey", ayuda = "Equipando…" }
		end
		return { caso = "tuyo", cual = "equipar", texto = "EQUIPAR", color = "blue", hacer = "equipar", ayuda = "Ya es tuyo. Equípalo y pica con él." }
	elseif Estado.deGeoda(id) then
		return { caso = "geoda", cual = "equipar", texto = "SALE DE GEODAS", color = "grey", ayuda = "Este meca solo sale de las geodas." }
	elseif id ~= s.siguiente then
		return { caso = "orden", cual = "comprar", texto = "PRIMERO EL ANTERIOR", color = "grey", hacer = "anterior",
			ayuda = "Se consiguen en orden. Ahora toca: " .. Estado.nombre(s.siguiente) .. "." }
	elseif s.obra then
		return { caso = "ocupado", cual = "comprar", texto = "ESPERA LA OBRA", color = "grey",
			ayuda = "Antes tiene que acabar de montarse " .. Estado.nombre(s.obra) .. "." }
	end
	if s.duda and s.duda.id == id then -- ni «comprado» ni «no se ha cobrado»: aún no se sabe
		return { caso = "duda", cual = "comprar", texto = "COMPROBANDO…", color = "grey", ayuda = s.duda.texto }
	end
	local precio = Estado.precio(id)
	local falta = math.max(math.ceil(precio - s.monedas), 0)
	if t.espera == id then
		return { caso = "espera", cual = "comprar", texto = "COMPRANDO…", color = "grey", precio = precio, falta = falta, ayuda = "Un momento…" }
	elseif falta > 0 then
		local rato = Estado.rato(falta, ahora)
		return { caso = "falta", cual = "comprar", texto = "FALTAN " .. NumberFormat(falta), color = "grey", hacer = "falta", precio = precio, falta = falta,
			ayuda = "Pica y vende en " .. mina() .. (if rato then "; a tu ritmo, " .. rato .. "." else " para conseguirlas.") }
	elseif t.seguro == id then
		return { caso = "seguro", cual = "comprar", texto = "¿SEGURO?", color = "green", hacer = "comprar", precio = precio, falta = 0,
			ayuda = "Pulsa otra vez para gastar " .. NumberFormat(precio) .. " monedas." }
	end
	return { caso = "compra", cual = "comprar", texto = "COMPRAR " .. NumberFormat(precio), color = "green", hacer = "comprar", precio = precio, falta = 0,
		ayuda = "¡Ya te llega! Cómpralo y empieza la obra." }
end

------------------------------------------------------------------ PARA QUÉ SIRVE
local function tanto(veces: number): number
	return math.floor((veces - 1) * 100 + 0.5)
end
local function cifra(n: number): string
	return NumberFormat(n, true)
end
-- Las cuatro ventajas en la mina, con su dibujo, y con qué se comparan: tu mejor meca, o ir a mano.
function Estado.ventajas(id: any, s): { any }
	local f = Estado.fuerza(id, s.nivel)
	local tengo = if s.nivel > 0 and s.nivel ~= f.id then Catalogo.LISTA[s.nivel] else nil
	return {
		{ icono = "drill", largo = "Pica ×" .. cifra(f.pica) .. " más rápido", corto = "Pica ×" .. cifra(f.pica),
			antes = if tengo then "El tuyo: ×" .. cifra(tengo.pica) else "A mano: ×1" },
		{ icono = "gem", largo = "El mineral vale +" .. tanto(f.mineral) .. " %", corto = "Mineral +" .. tanto(f.mineral) .. " %",
			antes = if tengo then "El tuyo: +" .. tanto(tengo.mineral) .. " %" else "A mano: lo normal" },
		{ icono = "ore", largo = "Pica " .. f.rocas .. " rocas a la vez", corto = "Pica " .. f.rocas .. " rocas",
			antes = if tengo then "El tuyo: " .. tengo.rocas .. " rocas" else "A mano: 1 roca" },
		{ icono = "speed", largo = "Corre un " .. tanto(f.paso) .. " % más", corto = "Corre +" .. tanto(f.paso) .. " %",
			antes = if tengo then "El tuyo: +" .. tanto(tengo.paso) .. " %" else "A pie: lo normal" },
	}
end
-- Lo mismo en una línea, para «mis mecas». Los de geoda dicen de quién sacan la fuerza.
function Estado.resumen(id: any, s): string
	local f = Estado.fuerza(id, s.nivel)
	if Estado.deGeoda(id) then
		return if s.nivel > 0 then "Pica como tu mejor meca: " .. Estado.nombre(f.id) .. " (×" .. cifra(f.pica) .. ")"
			else "Pica como el primer meca (×" .. cifra(f.pica) .. ")"
	end
	return "Pica ×" .. cifra(f.pica) .. " · Mineral +" .. tanto(f.mineral) .. " % · " .. f.rocas .. " rocas · Corre +" .. tanto(f.paso) .. " %"
end
function Estado.lema(id: any): string
	return if type(id) == "string" then "Salió de una geoda: no hay otro igual en el hangar." else Catalogo.LISTA[id].lema
end

return Estado
