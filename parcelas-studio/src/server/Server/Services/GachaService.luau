-- GEODAS: comprar, sortear y entregar. Los números están en Config/Gacha y Config/GeodaMecas.
--   * De cada geoda sale SIEMPRE un robot minero o, muy de vez en cuando, un meca de combate.
--   * Se paga con monedas ganadas jugando o con un vale del juego. Nada de esto se vende con Robux.
--   * El precio depende de la zona más alta que has abierto: el mismo para todo el mundo.
--   * Garantías: épico a los 50 robots sin épico, legendario a los 400, y meca a los 50 intentos (Config/Gacha).
--   * Los vales se ganan con actividad (encargos, premios, sucesos). Ya no caen por estar conectado ni se recogen
--     gratis en el puesto (Codex, 25-12); los que cada uno tuviera siguen valiendo.
--
-- COMPRA SEGURA. El cliente manda un número de operación (op), el precio que ha visto y la firma de las
-- probabilidades que ha visto. Cobro, premio, garantía y recibo se hacen juntos sobre una copia de la partida y se
-- guardan antes de contestar que sí (DataService.confirmar). La misma op, repetida por lo que sea (respuesta perdida,
-- dos toques, dos ventanas, volver a entrar), devuelve el mismo recibo y no cobra: está en data.gacha.last.
-- Si el almacén no contesta, la compra queda EN DUDA (motivo "incierto", info.estado.guardando): ni se deshace ni se
-- repite. Se resuelve sola en cuanto se pueda guardar y entonces aparece como premio sin abrir.
--
-- Remotos: RemoteFunction "Gacha" (Info, Roll, Seen). Contesta ok, texto, info; info.estado trae lo que pinta la
-- ventana. RemoteEvent "GachaResult" (cuando el jugador ya ha visto su premio) y "GachaAnnounce" (nombre, id) a todos.
-- Atributos del jugador: GeodaPrecio, GeodaVales, GeodasAbiertas, MecasGeoda ("geo_granate,geo_rubi").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Compra = require(Shared.Compra)
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local Gacha = require(Shared.Config.Gacha)
local GeodaMecas = require(Shared.Config.GeodaMecas)
local Miners = require(Shared.Config.Miners)
local PveFormulas = require(Shared.PveFormulas)
local RobotWork = require(Shared.RobotWork)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)

local GachaService = {}
local GameService
local remotes = {}
local rng = Random.new()
local enCurso = setmetatable({}, { __mode = "k" }) -- [jugador] = { op, esperan } mientras se guarda su compra
local enDuda = setmetatable({}, { __mode = "k" }) -- [jugador] = { op, capsule } de la compra que el almacén no ha confirmado
local OP_MAX = 48
local REFRESCO = 2 -- segundos entre repasos de los atributos

local TEXTOS = {
	pendiente = "Tienes un premio sin abrir: míralo primero",
	region = "Aún no has llegado a esta colección",
	vales = "No te quedan vales de geoda",
	oferta = "Tus probabilidades han cambiado: míralas y pulsa otra vez",
	ocupado = "Espera: ya se está abriendo una geoda",
	cerrado = "Ahora no se puede abrir: espera a llegar a tu mina",
	guardado = "No se ha podido guardar. No has pagado nada: prueba otra vez",
	otra = "Espera un momento: se está guardando tu partida",
	incierto = "Tu geoda se está guardando. No la pagues otra vez: tu premio aparecerá aquí",
	error = "Algo ha fallado. No has pagado nada: prueba otra vez",
}

------------------------------------------------------------------ EL SORTEO
-- Un robot: id (con mutación si toca), rareza, el % que tenía entre los robots y la garantía que actuaba. Mueve los
-- contadores de épico y legendario de data.gacha. Los % son los de Gacha.outcomes, los mismos que enseña la ventana.
function GachaService.roll(data, coleccion, luck, random)
	random = random or rng
	local state = data.gacha
	local list, forced = Gacha.outcomes(coleccion, luck, state.sinceE, state.sinceL)
	local item = Gacha.pick(list, random:NextNumber(0, 100))
	local order = Miners.RARITY[item.rarity].order
	state.sinceE = if order >= Miners.RARITY.E.order then 0 else state.sinceE + 1
	state.sinceL = if order >= Miners.RARITY.L.order then 0 else state.sinceL + 1
	state.rolls += 1
	return item.id, item.rarity, item.chance, forced
end

-- Una geoda entera: robot o meca. Lee de data y apunta los contadores en draft (puede ser la misma tabla). Un meca
-- no mueve los contadores de los robots, y una garantía de robot no mueve el del meca.
function GachaService.geodeRoll(data, draft, coleccion, luck, random)
	random = random or rng
	local geoda = Gacha.geode(data, coleccion, luck)
	local cuenta = draft.geodas or {}
	if geoda.seguro or random:NextNumber(0, 100) < geoda.meca then
		cuenta.sinMeca = 0
		draft.gacha.rolls += 1
		return { kind = "meca", id = geoda.mecas[random:NextInteger(1, #geoda.mecas)], chance = geoda.meca / #geoda.mecas, seguro = geoda.seguro, new = true }
	end
	if geoda.elegible then -- solo cuentan las geodas en las que podía salir
		cuenta.sinMeca = (cuenta.sinMeca or 0) + 1
	end
	local id, rarity, chance, forced = GachaService.roll(draft, coleccion, luck, random)
	return { kind = "miner", id = id, rarity = rarity, chance = chance * geoda.miner / 100, forced = forced }
end

-- El peor de los que trabajan si el robot id, que está guardado, saca más que él (RobotWork.weakest).
function GachaService.swapFor(data, id)
	return if (data.stored[id] or 0) > 0 then RobotWork.weakest(data, id) else nil
end

------------------------------------------------------------------ LA COMPRA, ENTERA Y SOBRE UNA COPIA
-- Lo que identifica la geoda que se está enseñando: si cambia algo de lo que puede salir, o ya se ha abierto otra, la
-- petición no vale y no se cobra.
local function firma(data, coleccion, luck, geoda)
	return string.format("%d|%d|%s|%s|%.6f|%s", coleccion, data.gacha.rolls, geoda.forced or "-", geoda.seguro and "s" or "-", luck, table.concat(geoda.mecas, ","))
end

local function no(motivo, texto)
	return false, motivo, { texto = texto or TEXTOS[motivo] }
end

-- Comprueba, cobra, sortea, entrega y apunta el recibo, todo en data y sin ceder el turno. Devuelve el recibo, o
-- false, motivo, { texto, precio, falta }.
-- pide = { op, capsule, tickets, precio, firma }
function GachaService.comprar(data, pide, random)
	local coleccion, vale = pide.capsule, pide.tickets
	local ultimo = data.gacha.last
	if type(ultimo) == "table" then
		if ultimo.op == pide.op then
			return ultimo -- esta ya está hecha
		elseif not ultimo.seen then
			return no("pendiente")
		end
	end
	if not Formulas.capsuleUnlocked(data, coleccion) then
		return no("region")
	end
	local precio = Formulas.capsulePrice(data, coleccion)
	if vale then
		if data.tickets < 1 then
			return no("vales")
		end
	else
		local texto, info = Compra.revisar(pide, precio, data.coins)
		if texto then
			return false, info.motivo, { texto = texto, precio = info.precio, falta = info.falta }
		end
	end
	local luck = Formulas.gachaLuck(data)
	if pide.firma ~= firma(data, coleccion, luck, Gacha.geode(data, coleccion, luck)) then
		return no("oferta")
	end
	-- Cobrar.
	if vale then
		data.tickets -= 1
	else
		data.coins -= precio
	end
	-- La primera pagada con monedas trae una plaza de robot para siempre, y antes de entregar: así cabe el que sale.
	local plaza = not vale and data.geodas.plaza ~= true
	if plaza then
		data.geodas.plaza = true
		data.mine.ExtraSlots += 1
	end
	-- Sortear y entregar.
	local premio = GachaService.geodeRoll(data, data, coleccion, luck, random)
	if premio.kind == "meca" then
		data.geodas.mecas[premio.id] = true
	else
		premio.new = not data.dex[premio.id]
		data.dex[premio.id] = true -- su premio de cada 10, en asentar: aquí se cobraba dos veces
		local entrega = RobotWork.entregar(data, premio.id)
		assert(entrega, "robot desconocido: " .. tostring(premio.id))
		premio.where = if entrega.donde == "trabaja" then "miners" else "stored"
		premio.cuantos, premio.swap = entrega.cuantos, entrega.releva
		-- La misma cuenta que la tienda de robots (MinerService.state).
		premio.minuto = math.floor(RobotWork.each(data, premio.id) * 60 * Formulas.coinMultiplier(data) * Formulas.sellBonus(data) + 0.5)
	end
	local recibo = {
		op = pide.op, capsule = coleccion, seen = false, pagado = if vale then 0 else precio, vale = vale, plaza = plaza,
		results = { premio },
	}
	data.gacha.last = recibo
	return recibo
end

------------------------------------------------------------------ LO QUE PINTA LA VENTANA
function GachaService.estado(data)
	PveFormulas.ensure(data)
	local luck, parts = Formulas.gachaLuck(data)
	local precio, normal = Formulas.capsulePrice(data, 1)
	local unlocked, geodes, firmas = {}, {}, {}
	for id in Gacha.CAPSULES do
		geodes[id] = Gacha.geode(data, id, luck)
		firmas[id] = firma(data, id, luck, geodes[id])
		unlocked[id] = Formulas.capsuleUnlocked(data, id)
	end
	local ultimo, sinMeca = data.gacha.last, data.geodas.sinMeca
	return {
		coins = data.coins, tickets = data.tickets, serial = data.gacha.rolls,
		etapa = data.zones, precio = precio, precioNormal = normal,
		descuento = if precio < normal then 1 - precio / normal else nil,
		precioSiguiente = if data.zones < math.min(#Fields, #Gacha.PRECIOS) then math.floor(Gacha.precio(data.zones + 1) * precio / normal) else nil,
		unlocked = unlocked, geodes = geodes, firmas = firmas,
		luck = luck, luckParts = parts, usualOdds = Gacha.odds(luck), mutations = Gacha.mutationOdds(luck),
		sinceE = data.gacha.sinceE, sinceL = data.gacha.sinceL, sinMeca = sinMeca,
		pity = { E = Gacha.PITY.E - data.gacha.sinceE, L = Gacha.PITY.L - data.gacha.sinceL, meca = math.max(1, Gacha.MECA_SEGURO - sinMeca) },
		mecas = data.geodas.mecas, plaza = data.geodas.plaza ~= true,
		equipo = { dentro = Formulas.minerCount(data), huecos = Formulas.mineSlots(data), almacen = Formulas.storedCount(data) },
		-- El último premio si no llegó a verlo (se fue o se cortó a mitad): ya está entregado y guardado.
		pending = if type(ultimo) == "table" and not ultimo.seen then ultimo else nil,
		dex = Formulas.dexCount(data), dexOwned = data.dex,
	}
end

local function estadoDe(player, data)
	local e = GachaService.estado(data)
	e.guarda = not DataService.isTestSession(player)
	e.guardando = enDuda[player] -- { op, capsule }: lo pagado sigue apartado hasta que conste
	return e
end

local function atributos(player, data)
	player:SetAttribute("GeodaPrecio", (Formulas.capsulePrice(data, 1)))
	player:SetAttribute("GeodaVales", data.tickets)
	player:SetAttribute("GeodasAbiertas", data.gacha.rolls)
	player:SetAttribute("MecasGeoda", GeodaMecas.texto(data))
end

-- Vales por estar conectado y de regalo, si están encendidos en Config/Gacha. Devuelve los textos para contarlo.
function GachaService.porTiempo(data, segundos: number, ahora: number)
	local textos = {}
	if Gacha.VALE_CADA_MINUTOS > 0 then
		data.playSeconds += segundos
		if data.playSeconds >= Gacha.VALE_CADA_MINUTOS * 60 then
			data.playSeconds -= Gacha.VALE_CADA_MINUTOS * 60
			data.tickets += 1
			table.insert(textos, "¡Vale de geoda por jugar! Úsalo en cualquier puesto")
		end
	end
	if Gacha.VALE_DIARIO_HORAS > 0 and ahora >= data.daily + Gacha.VALE_DIARIO_HORAS * 3600 then
		data.daily = ahora
		data.tickets += 1
		table.insert(textos, "¡Vale de geoda diario conseguido!")
	end
	return textos
end

local function anunciar(player, premio)
	local def = Miners.byId[premio.id]
	if premio.kind == "meca" or def.mutation == "A" or Miners.RARITY[def.rarity].order >= Miners.RARITY.L.order then
		remotes.GachaAnnounce:FireAllClients(player.DisplayName, premio.id)
	end
end

------------------------------------------------------------------ ACCIONES
local actions = {}

function actions.Info(player, data)
	return true, "", { estado = estadoDe(player, data) }
end

local function valida(arg)
	return type(arg) == "table" and type(arg.capsule) == "number" and Gacha.CAPSULES[arg.capsule] ~= nil
		and (arg.count == nil or arg.count == 1) and type(arg.tickets) == "boolean"
		and type(arg.op) == "string" and #arg.op >= 1 and #arg.op <= OP_MAX
end

-- Lo que depende de cómo está la partida cuando la última geoda entra en ella, y no de la copia con la que se compró:
-- mientras se guardaba han podido llegar otros robots (la caja del día 7, un encargo, la tienda). DataService la pasa
-- sobre cada copia que escribe y sobre la partida viva: lo guardado es lo mismo que queda en juego. Sin esperas.
--   * Los premios del Robodéx se cobran solo aquí. Dentro de la compra, dos especies a la vez cobraban dos veces el mismo
--     hito y se perdía el siguiente (Codex, 25-12).
--   * Un sitio por robot: el que ya no cabe espera en el almacén, y el que trae el hueco del hito entra a trabajar.
-- Devuelve los textos para contarlo.
local function asentar(data)
	local recibo = data.gacha.last
	local premio = type(recibo) == "table" and recibo.results[1]
	if not premio or premio.kind ~= "miner" then
		return {}
	end
	local huecos = Formulas.mineSlots(data)
	local textos = Gacha.cobrarDex(data)
	local dentro, ahora = Formulas.minerCount(data), Formulas.mineSlots(data)
	local de, a, donde
	if premio.where == "miners" and dentro > ahora then
		de, a, donde = data.miners, data.stored, "stored"
	elseif premio.where == "stored" and ahora > huecos and dentro < ahora then
		de, a, donde = data.stored, data.miners, "miners"
	end
	if de and (de[premio.id] or 0) > 0 then
		de[premio.id] -= 1
		a[premio.id] = (a[premio.id] or 0) + 1
		premio.where, premio.swap = donde, nil
	end
	return textos
end

-- La geoda ya está guardada y asentada en la partida: contarlo (textos), dar la experiencia y sacar el robot al mundo.
-- Una vez por compra. Nada de esto puede deshacerla.
local function despues(player, data, recibo, textos)
	if enDuda[player] and enDuda[player].op == recibo.op then
		enDuda[player] = nil
	end
	local premio = recibo.results[1]
	local bien, fallo = pcall(function()
		local suyo = data.gacha.last
		if suyo and suyo.op == recibo.op then -- el que ve el jugador dice dónde ha quedado de verdad
			premio.where, premio.swap = suyo.results[1].where, suyo.results[1].swap
		end
		if not player.Parent then
			return
		end
		for _, texto in textos do
			GameService.notify(player, texto)
		end
		anunciar(player, premio)
		MissionService.addXp(player, data, Gacha.XP_PER_ROLL)
		MissionService.event(player, data, "roll", { amount = 1 })
		if premio.kind == "miner" then
			GameService.MinersChangedFire(player)
		end
		atributos(player, data)
		GameService.sync(player)
		MissionService.sync(player)
	end)
	if not bien then
		warn("[GachaService] después de entregar:", fallo)
	end
end

local function cobrar(player, data, pide)
	local nueva, textos = false, {}
	local ok, motivo, extra = DataService.confirmar(player, function(copia)
		local ultimo = copia.gacha.last
		nueva = not (type(ultimo) == "table" and ultimo.op == pide.op)
		return GachaService.comprar(copia, pide, rng)
	end, function(recibo) -- estaba en duda y ya consta
		despues(player, data, recibo, textos)
	end, function(partida)
		local dichos = asentar(partida)
		if partida == data then -- se cuenta lo que entra en la partida viva, no lo de la copia
			textos = dichos
		end
	end)
	if ok then
		if nueva then
			despues(player, data, extra, textos)
		end
		return true, "", { estado = estadoDe(player, data), recibo = extra }
	end
	if motivo == "incierto" then
		enDuda[player] = { op = pide.op, capsule = pide.capsule }
	elseif motivo == "ocupado" and enDuda[player] then -- sigue sin contestar la de antes
		motivo = "incierto"
	end
	extra = type(extra) == "table" and extra or {}
	-- "ocupado" aquí es otra cosa de su partida que se está guardando (el hangar, un relevo): dos geodas a la vez ya las para Roll.
	return false, extra.texto or TEXTOS[if motivo == "ocupado" then "otra" else motivo] or TEXTOS.error, {
		motivo = if TEXTOS[motivo] or extra.texto then motivo else "error", precio = extra.precio, falta = extra.falta, estado = estadoDe(player, data),
	}
end

-- arg = { op, capsule = 1..3, count = 1, tickets = true | false, precio = el que ha visto, firma = estado.firmas[capsule] }
function actions.Roll(player, data, arg)
	if not valida(arg) then
		return false, "Esa geoda no se puede abrir", { motivo = "error", estado = estadoDe(player, data) }
	end
	local ultimo = data.gacha.last
	if type(ultimo) == "table" and ultimo.op == arg.op then
		return true, "", { estado = estadoDe(player, data), recibo = ultimo } -- la misma operación: lo ya entregado
	end
	local curso = enCurso[player]
	if curso then
		if curso.op == arg.op then -- la misma pulsación por otro lado: espera a la primera y recibe lo mismo
			table.insert(curso.esperan, coroutine.running())
			return coroutine.yield()
		end
		return false, TEXTOS.ocupado, { motivo = "ocupado", estado = estadoDe(player, data) }
	end
	curso = { op = arg.op, esperan = {} }
	enCurso[player] = curso
	local pide = { op = arg.op, capsule = arg.capsule, tickets = arg.tickets, precio = arg.precio, firma = arg.firma }
	local bien, ok, texto, info = pcall(cobrar, player, data, pide)
	if not bien then
		warn("[GachaService] Roll:", ok)
		ok, texto, info = false, TEXTOS.error, { motivo = "error" }
	end
	enCurso[player] = nil
	for _, hilo in curso.esperan do
		task.defer(hilo, ok, texto, info)
	end
	return ok, texto, info
end

-- El cliente ya enseña lo que salió en la operación op.
function actions.Seen(player, data, op)
	local ultimo = data.gacha.last
	if type(ultimo) ~= "table" or ultimo.seen or ultimo.op ~= op then
		return false
	end
	ultimo.seen = true
	remotes.GachaResult:FireClient(player, ultimo.capsule, ultimo.results)
	-- El puesto más cercano lo celebra para quien esté mirando.
	pcall(function()
		local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local premio = ultimo.results[1]
		local talla = if premio.kind == "meca" then 3 elseif premio.kind == "miner" then math.clamp(Miners.RARITY[premio.rarity].order / 2, 1, 3) else 1
		require(script.Parent.GachaMachines).pulso(ultimo.capsule, talla, raiz and raiz.Position)
	end)
	return true
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = type(action) == "string" and actions[action]
	if not data or not handler then
		return false
	end
	local ok, bien, texto, info = pcall(handler, player, data, arg)
	if not ok then
		warn("[GachaService]", action, bien)
		return false, TEXTOS.error, { motivo = "error" }
	end
	return bien, texto, info
end

------------------------------------------------------------------ ARRANQUE
function GachaService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in { "GachaResult", "GachaAnnounce" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Gacha"
	fn.OnServerInvoke = onRequest
	fn.Parent = folder

	-- Partidas guardadas antes del arreglo de las 08:35 con una geoda sin ver y un robot de más: se colocan al entrar, con
	-- los huecos ya convertidos y antes de que PremiosService (arranca después) cuente la ausencia. Solo ese robot: a quien
	-- tenga más robots que huecos por otra cosa no se le toca el equipo.
	local cargada = MissionService.playerLoaded
	MissionService.playerLoaded = function(player, data)
		cargada(player, data)
		local ultimo = data.gacha.last
		if type(ultimo) == "table" and not ultimo.seen then
			local bien, fallo = pcall(asentar, data)
			if not bien then
				warn("[GachaService] al entrar:", fallo)
			end
		end
	end

	-- El precio y los vales cambian por muchos sitios (zonas, encargos, premios): se repasan de vez en cuando. Un
	-- atributo que no cambia no viaja al cliente.
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					local bien, textos = pcall(GachaService.porTiempo, data, REFRESCO, os.time())
					for _, texto in if bien then textos else {} do
						GameService.notify(player, texto)
						MissionService.sync(player)
					end
					pcall(atributos, player, data)
				end
			end
			task.wait(REFRESCO)
		end
	end)
end

return GachaService
