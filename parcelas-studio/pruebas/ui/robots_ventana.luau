-- Ventana de ROBOTS (RobotShop + shared/RobotGuia) con el código real: total en monedas por minuto, un solo
-- siguiente paso, qué pide cada botón y que nada se pise, se salga ni quede pequeño en ninguna pantalla.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local Miners = load("shared/Config/Miners")
local TOUCH, scale = 44, 1

local function textSize(labelObject)
	local _, _, w, h = rect(labelObject)
	local limit = labelObject:FindFirstChildOfClass("UITextSizeConstraint")
	local max = if limit then limit.MaxTextSize else 100
	local chars = math.max(1, utf8.len(labelObject.Text) or #labelObject.Text)
	if labelObject.TextWrapped then
		return math.min(max, math.sqrt(h * w / (chars * 0.6 * 1.2)))
	end
	return math.min(max, h, w / (chars * 0.6))
end

------------------------------------------------------------------ REMOTOS Y ESTADO
local calls, answer = {}, {}
local work = make("RemoteFunction")
work.Name = "RobotWork"
function work:InvokeServer(action, arg, visto)
	table.insert(calls, { action, arg, visto })
	return answer[action]
end
work.Parent = remotesFolder
local stateRemote = make("RemoteEvent")
stateRemote.Name = "RobotState"
stateRemote.Parent = remotesFolder
local saleRemote = make("RemoteEvent")
saleRemote.Name = "RobotVenta"
saleRemote.Parent = remotesFolder

-- Estado como el de MinerService.state. mine = { [id] = { count, followers, stored, perMinute, ... } }
local function packet(o)
	o = o or {}
	local zones = o.zones or 2
	local robots = {}
	for _, def in Miners.list do
		if def.currency == "coins" and def.zone <= zones + 1 then
			local big = o.big or 1
			robots[def.id] = {
				count = 0, stored = 0, followers = 0, level = 0, power = def.zone, price = (100 * def.zone + 10 * (def.order or 1)) * big,
				forSale = def.zone <= zones, upgrade = false, perMinute = 0, buyGain = 40 * def.zone * big, buyWeak = false, upWeak = false, place = zones,
			}
		end
	end
	local used, total, escorts = 0, 0, 0
	for id, extra in o.mine or {} do
		local r = robots[id] or { count = 0, stored = 0, followers = 0, level = 0, power = 1, upgrade = false, perMinute = 0, place = zones }
		robots[id] = r
		r.count = 1
		for key, value in extra do r[key] = value end
		used += r.count
		escorts += r.followers
		total += r.perMinute
		r.each = r.each or r.perMinute / math.max(r.count, 1)
	end
	-- Equipo lleno: lo que se compra releva a otro (o.swap = { [nuevo] = quién descansa }); los demás no mejoran nada.
	if used >= (o.slots or used + 2) then
		for id, r in robots do
			r.roomGain, r.swap = r.buyGain, o.swap and o.swap[id]
			if not r.swap then r.buyGain, r.buyWeak = 0, true end
		end
	end
	-- Lo que ganaría de más el equipo si se pone a trabajar uno del almacén.
	for _, r in robots do
		if r.stored > 0 then r.workGain = if used < (o.slots or used + 2) or r.swap then math.max(r.each or 0, 5) else 0 end
	end
	-- La mina privada: o.inside = { [id] = cuántos hay dentro }. Lo que suma enviar (mineGain) y los mejores, si se dan.
	local seats, nextZone = 0, nil
	for i, at in { 2, 5, 8, 11 } do
		if zones >= at then seats = i elseif not nextZone then nextZone = at end
	end
	local inMine, mineMinute = 0, 0
	for id, n in o.inside or {} do
		robots[id].mina = n
		inMine += n
		mineMinute += robots[id].perMinute
	end
	return {
		mina = {
			abierta = seats > 0, zona = zones, sitios = seats, usados = inMine, robots = o.inside or {}, bonus = 1.2, siguiente = nextZone,
			libre = o.libre ~= false, porMinuto = mineMinute, botin = o.botin or 0, viajes = 0, ganado = 0, mejores = o.mejores or 0,
		},
		robots = robots, places = { { id = zones, name = "La mejor", zone = zones, robots = used, perMinute = total } }, zones = zones,
		used = used, slots = o.slots or used + 2, slotCost = if o.slotCost == nil then 400 else o.slotCost, slotGain = o.slotGain or 60, slotWeak = o.slotWeak or false,
		escorts = escorts, maxEscorts = 3, loads = { units = 0, delivering = 0, sold = o.sold or 0 }, total = total, helper = o.helper,
		normal = o.normal or total, ventaja = o.ventaja, -- «Robots a tope»: { mult, segundos }
	}
end

-- El 3D de la escena, de mentira: aquí se mira la interfaz (el dibujo se ve con pruebas/ver).
STUBS["shared/MochilaMinero"] = function() return { mount = function() return {} end, refresh = function() end } end
STUBS["shared/Talla"] = function()
	return { shape = function(parent, name)
		local p = make("Part")
		p.Name, p.Parent = name, parent
		return p
	end }
end
STUBS["client/Controllers/EscenaRobot"] = function()
	return { new = function(model) return { model = model, height = 3, place = function() end, eyes = function() end } end }
end
local plainModels = STUBS["shared/Models"]
STUBS["shared/Models"] = function()
	local models = plainModels()
	models.rock = function() return make("Part") end
	return models
end
V3.Lerp = function(a, b, k) return a + (b - a) * k end
function I:GetPivot() return CFrame.new() end
local miners = make("Folder")
miners.Name = "Miners"
miners.Parent = workspace
local voices = {}
STUBS["client/Controllers/SoundController"] = function()
	return { play = function() end, ayudante = function(evento, rol) table.insert(voices, evento .. ":" .. tostring(rol)) end }
end
local openRemote = remotesFolder:FindFirstChild("OpenShop") or make("RemoteEvent")
openRemote.Name = "OpenShop"
openRemote.Parent = remotesFolder
local me = services.Players.LocalPlayer
local UiKit = load("client/Controllers/UiKit")
local RobotShop = load("client/Controllers/RobotShop")
setScreen(Vector2.new(1280, 720))
local gui = newGui()
local requests, bought, hints, trips = {}, {}, {}, {}
local held: any = nil -- si es una lista, las respuestas esperan en ella a que la prueba las dé
local reply: any = { true }
answer.State = packet()
local shop = RobotShop.create(gui, {
	request = function(action, arg, visto, hecho) -- el servidor de mentira contesta lo que diga «reply» (o nada: aún no)
		table.insert(requests, { action, arg, visto })
		if held then table.insert(held, hecho) elseif reply then hecho(table.unpack(reply)) end
	end,
	buyProduct = function(id) table.insert(bought, id) end,
	hint = function(easy) table.insert(hints, easy) end,
	ir = function(where) table.insert(trips, where) end,
})
local window = shop.frame
local compact = window:FindFirstChild("Compacta")
check("al crearse pide su estado", calls[1] and calls[1][1] == "State")

local function coins(n)
	shop.render({ coins = n })
	flush()
end
local function give(p)
	stateRemote.OnClientEvent:Fire(p)
	flush()
end
-- El elemento visible con ese nombre (dentro de `root`).
local function piece(name, root)
	for _, d in (root or window):GetDescendants() do
		if d.Name == name and shown(d) then return d end
	end
	return nil
end
local function textIn(name, root)
	local object = piece(name, root)
	if not object then return nil end
	if object.__props.ClassName == "TextLabel" then return object.Text end
	for _, d in object:GetDescendants() do
		if d.__props.ClassName == "TextLabel" then return d.Text end
	end
	return nil
end
-- La fila de ese robot.
local function row(name)
	for _, d in window:GetDescendants() do
		if d.Name == "Fila" and shown(d) then
			local title = d:FindFirstChild("Nombre")
			if title and string.sub(title.Text, 1, #name) == name then return d end
		end
	end
	return nil
end
local function press(object)
	assert(object, "no hay botón que pulsar")
	object.Activated:Fire()
	flush()
	advance(0.3)
end
local function doing(name)
	return piece("Hacer_" .. name)
end

------------------------------------------------------------------ QUÉ DICE Y QUÉ PIDE
print("Sin robots: tu primer ayudante")
local function firstText(name) return textIn(name, piece("Primero")) end
local function plays() -- lo que hace el robot de la escena, fotograma a fotograma
	local seen = {}
	for _ = 1, 100 do
		services.RunService.PreRender:Fire(0.1)
		for i = 1, 3 do
			local pill = piece("Paso" .. i)
			if pill and pill.BackgroundColor3 ~= UiKit.COLORS.row then seen[i] = true end
		end
		if piece("Venta") then seen.venta = textIn("Venta") end
	end
	return seen
end
-- Las cifras de la partida de josemi: gasta 60 en el taladro y le quedan 19, y 7 de 25 minerales por 11 monedas.
local function bag(worth, count) return { { value = worth, normal = 1, shiny = 0 } }, count or 7 end
local function game_(coinsNow, worth, count)
	local list, n = bag(worth or 0, count)
	shop.render({ coins = coinsNow, backpack = if worth then list else {}, backpackCount = if worth then n else 0, backpackCapacity = 25, sellBonus = 1, multiplier = 1 })
	flush()
end
local start = packet({ zones = 1 })
start.robots.Minibot.price, start.robots.Minibot.buyGain = 44, 10.8
give(start)
game_(19, 11)
shop.open(1)
flush()
advance(0.5)
scale = scaleOf(window)
check("en ordenador usa la ventana grande", not compact.Visible and math.abs(scale - 1.3) < 0.01, tostring(scale))
check("nada de «0 monedas por minuto»", piece("Total") == nil and piece("Cantidad") == nil)
check("presenta al primer ayudante", firstText("Rotulo") == "TU PRIMER AYUDANTE" and firstText("Quien") == "Minibot", tostring(firstText("Quien")))
check("dice lo que gana, más o menos", firstText("Ganara") == "Gana unas 10 monedas por minuto", tostring(firstText("Ganara")))
check("lo que llevas y lo que cuesta", firstText("Llevas") == "Tienes 19 de 44", tostring(firstText("Llevas")))
check("lo que falta cuenta la mochila, como la guía", firstText("Falta") == "Con tu mochila te faltan 14", tostring(firstText("Falta")))
check("y el botón sirve: a picar", doing("picar") ~= nil and doing("comprar") == nil and doing("vender") == nil)
local seen = plays()
check("el robot pica, carga y vende", seen[1] and seen[2] and seen[3], tostring(seen[1]) .. tostring(seen[2]) .. tostring(seen[3]))
check("y se ve lo que cobra", seen.venta == "+10", tostring(seen.venta))
press(doing("picar"))
advance(0.5)
check("A PICAR cierra y te lleva", trips[#trips] == "Mine" and not window.Visible)
shop.open(1)
flush()
advance(0.5)
game_(33, 11)
check("si con la mochila te llega, a vender", doing("vender") ~= nil and firstText("Falta") == "Vende tu mochila y te llega", tostring(firstText("Falta")))
game_(2, 11, 25)
check("mochila llena, también", doing("vender") ~= nil and firstText("Falta") == "Mochila llena: vende y sigue", tostring(firstText("Falta")))
press(doing("vender"))
advance(0.5)
check("VENDER cierra y te lleva al puesto", trips[#trips] == "Sell" and not window.Visible)
game_(44) -- vendida la mochila con la ventana cerrada
shop.open(1)
flush()
advance(0.5)
check("al volver a abrir está al día", doing("comprar") ~= nil and textIn("Hacer_comprar") == "COMPRAR 44" and firstText("Llevas") == "Tienes 44 de 44", tostring(textIn("Hacer_comprar")))
check("la guía encuentra el botón", doing("comprar"):GetAttribute("Tutorial") == "robotComprar")
game_(43)
check("una moneda, en singular", firstText("Falta") == "Te falta 1 moneda", tostring(firstText("Falta")))
requests = {}
game_(50)
press(doing("comprar"))
check("compra el más barato", #requests == 1 and requests[1][1] == "BuyMiner" and requests[1][2] == "Minibot", requests[1] and tostring(requests[1][2]))
check("con el precio que enseña el botón", requests[1][3] and requests[1][3].precio == 44)
start = packet({ zones = 2 })
start.robots.Minibot.price, start.robots.Minibot.buyGain = 44, 17.3
give(start)
check("al cambiar de zona sigue, con lo nuevo", firstText("Ganara") == "Gana unas 17 monedas por minuto" and piece("Escena") ~= nil, tostring(firstText("Ganara")))
shop.render({ coins = 6 }) -- instantánea recortada, sin mochila
flush()
check("con una instantánea recortada no falla", firstText("Falta") == "Te faltan 38 monedas", tostring(firstText("Falta")))
advance(1.2) -- la parcela nueva ha cambiado los precios: un segundo para verlos

print("Con robots")
coins(100)
give(packet({ mine = { Minibot = { perMinute = 340, upgrade = 40, upGain = 90, level = 2 }, Topo = { perMinute = 900, upgrade = 5000, upGain = 20 } }, sold = 1200 }))
check("suma lo de todos", textIn("Cantidad") == "1.24K", tostring(textIn("Cantidad")))
check("dice cuántos tienes", (textIn("Trabajan") or ""):find("^Robots 2 de 4") ~= nil, tostring(textIn("Trabajan")))
check("cada uno lo suyo, con todas las letras", textIn("Gana", row("Minibot")) == "Gana 340 monedas por minuto", tostring(textIn("Gana", row("Minibot"))))
check("y lo que sumaría mejorarlo", textIn("Detalle", row("Minibot")) == "Al mejorar, +90 más", tostring(textIn("Detalle", row("Minibot"))))
check("nivel y nombre", textIn("Nombre", row("Minibot")) == "Minibot · Nv. 2", tostring(textIn("Nombre", row("Minibot"))))
check("el que más gana, arriba", select(2, rect(row("Topo"))) < select(2, rect(row("Minibot"))))
check("siguiente paso: lo que antes se paga", textIn("Que") == "Mejora a Minibot" and textIn("Suma") == "+90 monedas por minuto", tostring(textIn("Que")) .. " / " .. tostring(textIn("Suma")))
advance(1)
calls = {}
press(doing("mejorar"))
check("su botón mejora", #calls == 1 and calls[1][1] == "Upgrade" and calls[1][2] == "Minibot")
calls = {}
press(piece("Mejorar", row("Topo")))
check("sin monedas, MEJORAR no pide nada", #calls == 0 and (textIn("Mejorar", row("Topo")) or ""):find("^Faltan") ~= nil, tostring(textIn("Mejorar", row("Topo"))))
answer.Work = true
press(piece("Conmigo", row("Minibot")))
check("CONMIGO lo pide", #calls == 1 and calls[1][1] == "Work" and calls[1][2].id == "Minibot" and calls[1][2].where == "conmigo")
check("y se ve al momento", piece("Picar", row("Minibot")) ~= nil and piece("Conmigo", row("Minibot")) == nil)
give(packet({ mine = { Minibot = { followers = 1, upgrade = 40, upGain = 0 } } }))
check("el que va contigo lo dice", textIn("Gana", row("Minibot")) == "Va contigo y pica a tu lado")
calls = {}
press(piece("Picar", row("Minibot")))
check("A PICAR lo manda a la mejor mina", calls[1] and calls[1][1] == "Work" and calls[1][2].where == "mejor")
answer.Work = false
give(packet({ mine = { Minibot = { perMinute = 10, upgrade = 40, upGain = 5 } } }))
press(piece("Conmigo", row("Minibot")))
check("si el servidor dice que no, vuelve a su sitio", piece("Conmigo", row("Minibot")) ~= nil)
give(packet({ mine = { Topo = { count = 0, stored = 1 } }, slots = 3 }))
check("el parado lo dice y es lo primero que toca", textIn("Gana", row("Topo")) == "Parado en el almacén" and doing("sacar") ~= nil, tostring(textIn("Que")))
calls = {}
press(piece("Trabajar", row("Topo")))
check("A TRABAJAR lo saca", calls[1] and calls[1][1] == "Relevo" and calls[1][2] == "Topo")
give(packet({ mine = { Minibot = { perMinute = 10, place = 1, upgrade = 40, upGain = 5 } } }))
check("si uno pica en una mina peor, se ofrece llevarlo", doing("mover") ~= nil)
calls = {}
press(doing("mover"))
check("y se lleva a la mejor", calls[1] and calls[1][1] == "Work" and calls[1][2].where == "mejor")
give(packet({ mine = { Minibot = { perMinute = 10, upgrade = 40, upGain = 5 } }, helper = { id = "@Chispa", name = "Chispa", perMinute = 77 } }))
check("el ayudante especial sale en la lista", row("Chispa") ~= nil and textIn("Gana", row("Chispa")) == "Gana 77 monedas por minuto")

print("Comprar")
coins(5000)
local two = { Minibot = { perMinute = 340, upgrade = 1e6, upGain = 1 } }
local p = packet({ mine = two })
p.robots.Topo.buyGain, p.robots.Topo.price = 500, 200
p.robots.Espantabot.buyWeak, p.robots.Espantabot.price = true, 50
give(p)
shop.open(2)
flush()
advance(0.3)
local first, top = nil, math.huge
for _, d in window:GetDescendants() do
	if d.Name == "Fila" and shown(d) then
		local x, y = rect(d)
		if y * 10000 + x < top then first, top = d, y * 10000 + x end
	end
end
check("el que más conviene, el primero y marcado", first and textIn("Nombre", first) == "Topo Mecánico" and piece("Mejor", first) ~= nil, first and tostring(textIn("Nombre", first)))
check("dice lo que suma", textIn("Gana", row("Topo")) == "+500 monedas" and textIn("Detalle", row("Topo")) == "por minuto")
check("el de una zona cerrada, con su zona", textIn("Comprar", row("Cangrebot")) == "ZONA 3")
advance(1) -- el precio acaba de cambiar: hay que verlo
requests = {}
press(piece("Comprar", row("Topo")))
check("compra", #requests == 1 and requests[1][1] == "BuyMiner" and requests[1][2] == "Topo" and requests[1][3].precio == 200)
requests = {}
press(piece("Comprar", row("Cangrebot")))
check("uno cerrado no se pide", #requests == 0)
press(piece("Comprar", row("Espantabot")))
check("el que casi no suma pregunta", #requests == 0 and textIn("Comprar", row("Espantabot")) == "¿SEGURO?", tostring(textIn("Detalle", row("Espantabot"))))
press(piece("Comprar", row("Espantabot")))
check("y al segundo toque se compra", #requests == 1 and requests[1][2] == "Espantabot")
requests = {}
press(piece("Comprar", row("Espantabot")))
advance(6)
check("si no lo confirmas, se olvida", #requests == 0 and textIn("Comprar", row("Espantabot")) == "50", tostring(textIn("Comprar", row("Espantabot"))))
requests = {}
press(piece("Sitio"))
check("un sitio más", #requests == 1 and requests[1][1] == "UpgradeMine" and requests[1][2] == "Slots" and requests[1][3].precio == 400)
-- Precio a la vista (josemi, 25-12: ponía 44 y cobraba 180).
requests, reply = {}, nil
press(piece("Comprar", row("Topo")))
press(piece("Comprar", row("Topo")))
check("mientras contesta, el segundo toque no pide otra vez", #requests == 1)
advance(3.5)
reply = { false, "El precio ha cambiado", { motivo = "precio", precio = 700 } }
requests = {}
press(piece("Comprar", row("Topo")))
local dear = packet({ mine = two })
dear.robots.Topo.buyGain, dear.robots.Topo.price = 500, 700
give(dear)
check("si ha cambiado, enseña el nuevo y lo dice", textIn("Comprar", row("Topo")) == "700" and textIn("Gana", row("Topo")) == "Precio nuevo" and textIn("Detalle", row("Topo")) == "Toca otra vez", tostring(textIn("Comprar", row("Topo"))) .. " / " .. tostring(textIn("Gana", row("Topo"))))
reply = { true }
press(piece("Comprar", row("Topo")))
check("el mismo doble toque no paga un precio que aún no se ha visto", #requests == 1, #requests .. " peticiones")
advance(1)
press(piece("Comprar", row("Topo")))
check("y al volver a tocar pide con el nuevo", #requests == 2 and requests[2][3].precio == 700)
check("sin repetir el aviso", textIn("Gana", row("Topo")) == "+500 monedas", tostring(textIn("Gana", row("Topo"))))
requests = {}
shop.render({ coins = 5000, zones = 3 }) -- se acaba de abrir otra parcela y los precios nuevos vienen de camino
flush()
press(piece("Comprar", row("Topo")))
check("con otra parcela recién abierta no se pide con el precio de antes", #requests == 0 and textIn("Gana", row("Topo")) == "Precio nuevo")
dear = packet({ mine = two, zones = 3 })
dear.robots.Topo.buyGain, dear.robots.Topo.price = 500, 900
give(dear)
press(piece("Comprar", row("Topo")))
check("el toque que ya iba de camino cuando cambia tampoco compra", #requests == 0 and textIn("Comprar", row("Topo")) == "900")
advance(1.2)
press(piece("Comprar", row("Topo")))
check("visto el nuevo, sí", #requests == 1 and requests[1][3].precio == 900)
shop.render({ coins = 5000, zones = 2 })
flush()
advance(1.2)
p = packet({ mine = two, slots = 1 })
give(p)
advance(1.2)
check("lleno: lo dice", textIn("Caben") == "Equipo completo", tostring(textIn("Caben")))
-- Uno que no tienes y que no subiría lo que ganas solo se vende para la colección, y avisando (josemi, 25-12).
check("lleno: el que no mejora tu equipo es para la colección", textIn("Gana", row("Topo")) == "Para tu colección" and textIn("Detalle", row("Topo")) == "No ganas más con él", tostring(textIn("Gana", row("Topo"))))
requests = {}
press(piece("Comprar", row("Topo")))
check("el primer toque no lo compra: dice adónde irá", #requests == 0 and textIn("Gana", row("Topo")) == "Al almacén" and textIn("Comprar", row("Topo")) == "¿SEGURO?", tostring(textIn("Gana", row("Topo"))))
press(piece("Comprar", row("Topo")))
check("el segundo sí, y el servidor sabe que es para la colección", #requests == 1 and requests[1][2] == "Topo" and requests[1][3].coleccion == true)
p = packet({ mine = { Minibot = two.Minibot, Topo = { count = 0, stored = 1 } }, slots = 1 })
give(p)
advance(1.2)
check("lleno: el que ya tienes y no mejora lo dice", textIn("Gana", row("Topo")) == "No mejora" and textIn("Detalle", row("Topo")) == "tu equipo", tostring(textIn("Gana", row("Topo"))))
requests = {}
press(piece("Comprar", row("Topo")))
press(piece("Comprar", row("Topo")))
check("y ese no se compra otra vez", #requests == 0)
p = packet({ mine = two, slots = 1 })
give(p)
advance(1.2)
shop.open(1)
flush()
advance(0.3)
check("lleno: el siguiente paso es hacer sitio", doing("sitio") ~= nil, tostring(textIn("Que")))
press(doing("sitio"))
check("y su botón lo pide", #requests == 1 and requests[1][1] == "UpgradeMine")
-- Un sitio vacío no gana nada (Codex, 25-12: anunciaba +12 y sumaba 0): dice con quién se llena y los dos precios.
advance(3)
p = packet({ mine = two, slots = 1 })
p.slotRobot, p.slotPrice, p.slotGain = "Topo", 210, 80
give(p)
coins(450) -- llega para el sitio, no para el robot
check("el sitio dice para quién es", textIn("Que") == "Sitio para Topo Mecánico", tostring(textIn("Que")))
check("y lo que cuestan los dos juntos", tostring(textIn("Suma")):find("+80 al minuto por 610", 1, true) ~= nil, tostring(textIn("Suma")))
check("sin para los dos, dice lo que falta", tostring(textIn("Hacer_sitio")):find("160", 1, true) ~= nil, tostring(textIn("Hacer_sitio")))
requests = {}
press(doing("sitio"))
check("y no deja pagar un sitio vacío", #requests == 0)
coins(610)
press(doing("sitio"))
check("con para los dos, sí", #requests == 1 and requests[1][3].precio == 400)
p = packet({ mine = two, slots = 1, swap = { Topo = "Minibot" }, slotCost = 1e9 })
p.robots.Topo.buyGain, p.robots.Topo.price = 500, 200
give(p)
check("lleno y con uno mejor a la venta: el siguiente paso es comprarlo", doing("comprar") ~= nil and textIn("Que") == "Compra a Topo Mecánico" and textIn("Suma") == "+500 monedas por minuto", tostring(textIn("Que")) .. " / " .. tostring(textIn("Suma")))
shop.open(2)
flush()
advance(0.3)
check("dice a quién releva", textIn("Detalle", row("Topo")) == "por minuto, por Minibot", tostring(textIn("Detalle", row("Topo"))))
advance(1)
requests = {}
press(piece("Comprar", row("Topo")))
check("y se compra sin más", #requests == 1 and requests[1][1] == "BuyMiner" and requests[1][2] == "Topo")
shop.open(1)
flush()
advance(0.3)
p = packet({ mine = { Minibot = { count = 0, stored = 1 }, Topo = { perMinute = 900, upgrade = false } }, slots = 1, slotCost = 1e9 })
give(p)
check("el que ha sido relevado descansa, sin regañar", textIn("Gana", row("Minibot")) == "Descansa en el almacén" and doing("sacar") == nil, tostring(textIn("Gana", row("Minibot"))))
calls = {}
press(piece("Trabajar", row("Minibot")))
check("ponerlo a trabajar lleva al sitio nuevo", #calls == 0 and piece("Sitio") ~= nil)
shop.open(1)
flush()
advance(0.3)
p = packet({ mine = { Dragon = { count = 0, stored = 1, each = 5000 }, Topo = { perMinute = 900, upgrade = false } }, slots = 1, slotCost = 1e9, swap = { Dragon = "Topo" } })
give(p)
check("uno guardado que gana más que los que pican: sácalo", doing("sacar") ~= nil and textIn("Detalle", row("Dragón")) == "Ganaría 5K monedas por minuto", tostring(textIn("Detalle", row("Dragón"))))
calls = {}
press(doing("sacar"))
check("y su botón hace el relevo", calls[1] and calls[1][1] == "Relevo" and calls[1][2] == "Dragon")
p = packet({ mine = { Minibot = { perMinute = 340, upgrade = false } }, slotWeak = true, slots = 1 })
give(p)
check("cuando nada compensa, felicita y nombra lo que toca", textIn("Rotulo") == "¡MUY BIEN!" and (textIn("Suma") or ""):find("^Ganarán más al abrir ") ~= nil, tostring(textIn("Suma")))

print("Dos toques seguidos")
-- josemi, 25-12: con la ficha refrescada muy deprisa, dos toques a 200 ms compraban dos sitios (100 y 1.500).
local function tap(object) -- pulsar y nada más: el reloj lo mueve cada prueba
	assert(object, "no hay botón que pulsar")
	object.Activated:Fire()
	flush()
end
local function lone(slots, cost) -- equipo lleno: el paso es un sitio más, para el Topo que descansa
	local new = packet({ mine = { Minibot = { count = slots, perMinute = 340 * slots, upgrade = 1e6, upGain = 1 }, Topo = { count = 0, stored = 2 } }, slots = slots, slotCost = cost, slotGain = 5000 })
	new.slotRobot, new.slotPrice = "Topo", 0
	return new
end
for _, where in { "la tarjeta", "COMPRAR" } do
	local button = if where == "COMPRAR" then function() return piece("Sitio") end else function() return doing("sitio") end
	reply = { true }
	give(lone(1, 100))
	coins(5000)
	shop.open(if where == "COMPRAR" then 2 else 1)
	flush()
	advance(1.5)
	requests = {}
	tap(button())
	check(where .. ": un toque pide un sitio, con su número y su precio", #requests == 1 and requests[1][3].precio == 100 and requests[1][3].sitio == 2, tostring(requests[1] and requests[1][3].sitio))
	give(lone(2, 1500)) -- llega la ficha nueva
	advance(0.2)
	tap(button())
	check(where .. ": a los 200 ms no compra el siguiente", #requests == 1, #requests .. " peticiones")
	advance(0.5)
	tap(button())
	check(where .. ": ni antes de poder leer el precio nuevo", #requests == 1, #requests .. " peticiones")
	advance(0.6)
	tap(button())
	check(where .. ": visto el nuevo, sí", #requests == 2 and requests[2][3].precio == 1500 and requests[2][3].sitio == 3, #requests .. " peticiones")
	advance(3)
	-- La ficha nueva llega antes que la respuesta (josemi, 25-12): la compra sigue en marcha aunque cambie la oferta.
	give(lone(1, 100))
	advance(1.5)
	requests, held = {}, {}
	tap(button())
	give(lone(2, 1500))
	for _ = 1, 8 do
		advance(0.2)
		tap(button())
	end
	check(where .. ": con la ficha adelantada, ni un sitio más hasta que contesta", #requests == 1, #requests .. " peticiones")
	held[1](true)
	flush()
	tap(button())
	check(where .. ": ni con la respuesta recién llegada", #requests == 1, #requests .. " peticiones")
	advance(0.6)
	tap(button())
	check(where .. ": después, el siguiente, a su precio", #requests == 2 and requests[2][3].precio == 1500 and requests[2][3].sitio == 3, #requests .. " peticiones")
	held[2](true)
	advance(3)
	-- La ficha llega tarde: el precio nuevo también hay que verlo.
	give(lone(1, 100))
	advance(1.5)
	requests = {}
	tap(button())
	held[3](true)
	advance(1.8)
	give(lone(2, 1500))
	advance(0.2)
	tap(button())
	check(where .. ": la ficha que llega tarde también hay que verla", #requests == 1, #requests .. " peticiones")
	advance(3)
	-- No contesta nadie: se deja de esperar y se puede volver a pedir lo mismo. El servidor solo cobra uno.
	give(lone(1, 100))
	advance(1.5)
	requests = {}
	tap(button())
	advance(2)
	tap(button())
	check(where .. ": sin respuesta, espera", #requests == 1, #requests .. " peticiones")
	advance(1.2)
	tap(button())
	check(where .. ": y al rato deja reintentar, con el mismo sitio y precio", #requests == 2 and requests[2][3].precio == 100 and requests[2][3].sitio == 2, #requests .. " peticiones")
	-- Contesta que no: el reintento sale al momento.
	held[5](false, "Te faltan monedas", { motivo = "monedas" })
	give(lone(1, 100)) -- el servidor manda además lo de ahora
	tap(button())
	check(where .. ": si falla, se puede volver a tocar enseguida", #requests == 3, #requests .. " peticiones")
	held[6](true)
	advance(3)
	-- Sin respuesta, se reintenta y entonces llega la vieja: solo suelta la suya (josemi, 25-12: salían tres órdenes).
	give(lone(1, 100))
	advance(1.5)
	requests, held = {}, {}
	tap(button())
	advance(3.1)
	tap(button())
	check(where .. ": a los 3,1 s reintenta", #requests == 2, #requests .. " peticiones")
	advance(0.1)
	held[1](false, "Te faltan monedas", { motivo = "monedas" })
	advance(0.1)
	tap(button())
	check(where .. ": la respuesta vieja no suelta la nueva", #requests == 2, #requests .. " peticiones")
	held[2](false, "Te faltan monedas", { motivo = "monedas" })
	tap(button())
	check(where .. ": la suya, sí", #requests == 3, #requests .. " peticiones")
	held[3](true)
	held = nil
	advance(3)
end
-- Un robot: el segundo toque de un doble toque no compra otro igual, ni al que se cuela en su sitio al reordenarse la lista.
do
	local function shelfs(topos)
		local new = packet({ mine = { Minibot = { perMinute = 340, upgrade = 1e6, upGain = 1 }, Topo = { count = topos, perMinute = 500 * topos, upgrade = 1e6, upGain = 1 } }, slots = 6 })
		new.robots.Topo.buyGain, new.robots.Topo.price = 500, 200
		new.robots.Espantabot.buyGain, new.robots.Espantabot.price, new.robots.Espantabot.buyWeak = 400, 210, false
		return new
	end
	give(shelfs(1))
	coins(5000)
	shop.open(2)
	flush()
	advance(1.5)
	requests, reply = {}, { true }
	tap(piece("Comprar", row("Topo")))
	give(shelfs(2))
	advance(0.2)
	tap(piece("Comprar", row("Topo")))
	check("dos toques: un robot, no dos", #requests == 1 and requests[1][2] == "Topo", #requests .. " peticiones")
	check("y dice cuántos tenía: un reintento no compra otro", requests[1][3].tengo == 1, tostring(requests[1][3].tengo))
	tap(piece("Comprar", row("Espantabot")))
	check("otro robot, en otro sitio, no espera", #requests == 2 and requests[2][2] == "Espantabot", #requests .. " peticiones")
	advance(0.6)
	tap(piece("Comprar", row("Topo")))
	check("queriendo, el segundo se compra enseguida", #requests == 3, #requests .. " peticiones")
	-- Mientras se espera a uno, los demás se pueden comprar.
	advance(3)
	requests, held = {}, {}
	tap(piece("Comprar", row("Topo")))
	tap(piece("Comprar", row("Espantabot")))
	tap(piece("Comprar", row("Topo")))
	check("esperar a uno no frena a los demás", #requests == 2 and requests[2][2] == "Espantabot", #requests .. " peticiones")
	held[1](true)
	held[2](true)
	held = nil
	advance(3)
	-- La lista se reordena y otro robot cae justo donde está el dedo.
	give(shelfs(1))
	advance(1.5)
	local x, y = rect(piece("Comprar", row("Topo")))
	requests = {}
	tap(piece("Comprar", row("Topo")))
	local turned = shelfs(2)
	turned.robots.Topo.buyGain, turned.robots.Espantabot.buyGain = 100, 900
	give(turned)
	advance(0.2)
	local u, v = rect(piece("Comprar", row("Espantabot")))
	check("(la prueba: Espantabot ocupa el sitio de Topo)", u == x and v == y, u .. "," .. v .. " y " .. x .. "," .. y)
	tap(piece("Comprar", row("Espantabot")))
	check("el que se pone bajo el dedo no se compra con el doble toque", #requests == 1, #requests .. " peticiones")
	advance(0.6)
	tap(piece("Comprar", row("Espantabot")))
	check("y luego sí", #requests == 2, #requests .. " peticiones")
	advance(3)
	-- «¿SEGURO?» hay que leerlo: el mismo doble toque no puede decir que sí.
	local weak = shelfs(1)
	weak.robots.Espantabot.buyWeak = true
	give(weak)
	advance(1.5)
	requests = {}
	tap(piece("Comprar", row("Espantabot")))
	advance(0.2)
	tap(piece("Comprar", row("Espantabot")))
	check("«¿SEGURO?» no se contesta con un doble toque", #requests == 0 and textIn("Comprar", row("Espantabot")) == "¿SEGURO?", #requests .. " peticiones")
	advance(0.3)
	tap(piece("Comprar", row("Espantabot")))
	check("y con otro toque, sí", #requests == 1, #requests .. " peticiones")
	-- Subir de nivel se hace de seguido: solo se descarta el doble toque.
	local function level(cost)
		return packet({ mine = { Minibot = { perMinute = 340, upgrade = cost, upGain = 90 } }, slots = 6 })
	end
	give(level(40))
	shop.open(1)
	flush()
	advance(1.5)
	calls, answer.Upgrade = {}, true
	tap(piece("Mejorar", row("Minibot")))
	give(level(46))
	advance(0.15)
	tap(piece("Mejorar", row("Minibot")))
	check("dos toques en MEJORAR: un nivel", #calls == 1 and calls[1][1] == "Upgrade" and calls[1][3].precio == 40, #calls .. " peticiones")
	advance(0.3)
	tap(piece("Mejorar", row("Minibot")))
	check("de seguido, el siguiente, con su precio", #calls == 2 and calls[2][3].precio == 46, #calls .. " peticiones")
	advance(3)
end

print("Mi mina")
local function see(p, state)
	if state then
		shop.render(state)
	end
	give(p)
	shop.open(3)
	flush()
	advance(0.3)
end
local GAME = { coins = 300, zones = 5, drill = 5, upgrades = { Power = 0 }, capas = { ["5"] = 3 } }
me:SetAttribute("MecaNivel", 0)
me:SetAttribute("MinaBotin", 132)
local team = { Minibot = { perMinute = 408, each = 408, upgrade = false }, Topo = { perMinute = 900, each = 900, upgrade = false, mineGain = 180 }, Espantabot = { followers = 1, each = 50, upgrade = false, mineGain = 60 } }
see(packet({ zones = 5, mine = team, inside = { Minibot = 1 } }), GAME)
local mina = piece("Resumen")
check("cuánto gana la mina, con su unidad", textIn("Cantidad", mina) == "408" and textIn("Unidad", mina) == "monedas por minuto", tostring(textIn("Cantidad", mina)))
check("cuántos hay y cuántos caben", textIn("Caben", mina) == "Robots 1 de 2", tostring(textIn("Caben", mina)))
check("por qué mandarlos allí", textIn("Ventaja", mina) == "Aquí ganan un 20 % más", tostring(textIn("Ventaja", mina)))
check("lo que llevan encima", textIn("Llevan", mina) == "Llevan encima 132 monedas", tostring(textIn("Llevan", mina)))
me:SetAttribute("MinaBotin", 140)
flush()
check("y sube solo, sin esperar otro estado", textIn("Llevan", mina) == "Llevan encima 140 monedas", tostring(textIn("Llevan", mina)))
check("siguiente paso: a quién enviar y lo que suma", textIn("Que") == "Envía a Topo Mecánico" and textIn("Suma") == "+180 monedas por minuto", tostring(textIn("Que")) .. " / " .. tostring(textIn("Suma")))
check("la guía sabe qué botón hay en la tarjeta", piece("PasoMina"):GetAttribute("Accion") == "enviar" and piece("PasoMina"):GetAttribute("Boton") == "ENVIAR", tostring(piece("PasoMina"):GetAttribute("Boton")))
-- «Robots a tope» (josemi, 25-12: producían 41 por minuto y ponía 20): se ve el doble, cuánto dura y no se promete más.
do
	local Guia = load("shared/RobotGuia")
	local double = { Minibot = { perMinute = 816, each = 408, upgrade = false }, Topo = { perMinute = 1800, each = 900, upgrade = false, mineGain = 180 }, Espantabot = { followers = 1, each = 50, upgrade = false, mineGain = 60 } }
	local boosted = packet({ zones = 5, mine = double, inside = { Minibot = 1 }, normal = 1308, ventaja = { mult = 2, segundos = 350 } })
	local near = table.clone(GAME) -- le faltan 30.000: unos 23 minutos sin premio, 12 si durase siempre
	near.coins += Guia.terreno(GAME, 1).falta - 30000
	see(boosted, near)
	check("con el premio, MI MINA dice lo que gana ahora", textIn("Cantidad", piece("Resumen")) == "816", tostring(textIn("Cantidad", piece("Resumen"))))
	check("y por qué, con lo que queda", textIn("Ventaja", piece("Resumen")) == "¡x2 durante 6 min!", tostring(textIn("Ventaja", piece("Resumen"))))
	local land = Guia.terreno(near, 1308, { mult = 2, segundos = 350 })
	local always, never = Guia.terreno(near, 2616), Guia.terreno(near, 1308)
	check("(la prueba distingue los tres tiempos)", Guia.tiempo(land.minutos) ~= Guia.tiempo(always.minutos) and Guia.tiempo(land.minutos) ~= Guia.tiempo(never.minutos), table.concat({ land.minutos, always.minutos, never.minutos }, " "))
	check("el tiempo cuenta el doble solo mientras dura", (textIn("Falta", piece("MetaParcela")) or ""):find(": " .. Guia.tiempo(land.minutos), 1, true) ~= nil, tostring(textIn("Falta", piece("MetaParcela"))))
	shop.open(1)
	flush()
	advance(0.3)
	check("en MIS ROBOTS, igual", textIn("Cantidad", piece("Total")) == load("shared/NumberFormat")(boosted.total) and textIn("Trabajan", piece("Total")) == "¡x2 durante 6 min!", tostring(textIn("Trabajan", piece("Total"))))
	advance(300) -- quedan 50 segundos
	shop.render(near)
	flush()
	check("se va contando", textIn("Trabajan", piece("Total")) == "¡x2 durante 1 min!", tostring(textIn("Trabajan", piece("Total"))))
	advance(51)
	shop.render(GAME)
	flush()
	check("y no se queda puesto", (textIn("Trabajan", piece("Total")) or ""):find("^Robots ") ~= nil, tostring(textIn("Trabajan", piece("Total"))))
	see(packet({ zones = 5, mine = team, inside = { Minibot = 1 } }), GAME)
end
answer.Enviar, answer.Recoger, answer.Mejores, answer.Work = true, true, true, true
calls, voices = {}, {}
press(doing("enviar"))
check("su botón lo envía", #calls == 1 and calls[1][1] == "Enviar" and calls[1][2].id == "Topo", calls[1] and tostring(calls[1][1]))
check("y se le oye salir", voices[1] == "sale:" .. Miners.byId.Topo.role, tostring(voices[1]))
local function marked(key)
	local list = {}
	for _, d in shop.frame:GetDescendants() do
		if d:GetAttribute("Tutorial") == key then table.insert(list, d) end
	end
	return if #list == 1 and shown(list[1]) then list[1] else nil
end
check("la guía encuentra dónde ENVIAR y RECOGER, uno de cada", marked("minaEnviar") == piece("PasoMina") and marked("minaRecoger") == piece("RecogerTodo") and doing("enviar"):IsDescendantOf(marked("minaEnviar")))
check("cada robot dice dónde está", textIn("Gana", row("Minibot")) == "En tu mina" and textIn("Gana", row("Topo")) == "En la parcela" and textIn("Gana", row("Espantabot")) == "Va contigo",
	tostring(textIn("Gana", row("Minibot"))) .. " / " .. tostring(textIn("Gana", row("Topo"))) .. " / " .. tostring(textIn("Gana", row("Espantabot"))))
check("el de dentro, lo que gana; el de fuera, lo que ganaría de más", textIn("Detalle", row("Minibot")) == "Gana 408 monedas por minuto" and textIn("Detalle", row("Topo")) == "En tu mina, +180 por minuto", tostring(textIn("Detalle", row("Topo"))))
check("los de dentro, los primeros", select(2, rect(row("Minibot"))) < select(2, rect(row("Topo"))))
check("cada uno, con su elección", piece("Recoger", row("Minibot")) and piece("Conmigo", row("Minibot")) and piece("Enviar", row("Topo")) and piece("Conmigo", row("Topo")) and true or false)
check("el que ya va contigo solo se envía", piece("Enviar", row("Espantabot")) ~= nil and piece("Conmigo", row("Espantabot")) == nil)
calls, voices = {}, {}
press(piece("Recoger", row("Minibot")))
check("RECOGER trae a ese", #calls == 1 and calls[1][1] == "Recoger" and calls[1][2].id == "Minibot")
check("y saluda", voices[1] == "recoge:" .. Miners.byId.Minibot.role, tostring(voices[1]))
calls = {}
press(piece("Conmigo", row("Topo")))
check("CONMIGO lo pone a tu lado", #calls == 1 and calls[1][1] == "Work" and calls[1][2].id == "Topo" and calls[1][2].where == "conmigo")
give(packet({ zones = 5, mine = team, inside = { Minibot = 1 } }))
calls = {}
press(piece("RecogerTodo"))
check("RECOGER TODO los trae a todos", #calls == 1 and calls[1][1] == "Recoger" and calls[1][2].id == nil)
-- Dos toques seguidos con el servidor lento: una sola petición.
do
	local real = work.InvokeServer
	local asked = 0
	work.InvokeServer = function()
		asked += 1
		task.wait(1)
		return true
	end
	press(piece("Recoger", row("Minibot")))
	press(piece("Recoger", row("Minibot")))
	check("mientras contesta, el segundo toque no pide otra vez", asked == 1, tostring(asked))
	advance(1.5)
	press(piece("Recoger", row("Minibot")))
	check("después, sí", asked == 2, tostring(asked))
	advance(1.5)
	work.InvokeServer = real
end
-- Para qué ahorran: con las mismas cuentas que la guía (RobotGuia, probado en qa_minas_privadas).
local Guia = load("shared/RobotGuia")
local Fields = load("shared/Config/Fields")
local plan = Guia.terreno(GAME, 1308)
check("la parcela siguiente, por su nombre", textIn("Cual", piece("MetaParcela")) == Fields[6].name, tostring(textIn("Cual", piece("MetaParcela"))))
check("lo que falta y lo que tardan ellos solos", (textIn("Falta", piece("MetaParcela")) or "") == "Faltan " .. load("shared/NumberFormat")(plan.falta) .. ": " .. Guia.tiempo(plan.minutos), tostring(textIn("Falta", piece("MetaParcela"))))
check("y las capas, que las picas tú", textIn("Tambien", piece("MetaParcela")) == "Y 3 capas por picar", tostring(textIn("Tambien", piece("MetaParcela"))))
local meca = Guia.meca(300, 0, 1308)
check("el próximo meca, por su nombre y con lo que falta", textIn("Cual", piece("MetaMeca")) == meca.nombre and (textIn("Falta", piece("MetaMeca")) or ""):find("^Faltan ") ~= nil, tostring(textIn("Falta", piece("MetaMeca"))))
shop.render({ coins = 1e15, zones = 5, drill = 5, upgrades = { Power = 0 }, capas = { ["5"] = 6 } })
flush()
check("con todo ahorrado lo celebra", textIn("Falta", piece("MetaMeca")) == "¡Ya te llega!" and textIn("Falta", piece("MetaParcela")) == "¡Compra ya el taladro!", tostring(textIn("Falta", piece("MetaParcela"))))
shop.render({ coins = 5, zones = 12, drill = 40, upgrades = { Power = 0 } })
flush()
check("con todas las parcelas abiertas, también", textIn("Cual", piece("MetaParcela")) == "¡Todas abiertas!", tostring(textIn("Cual", piece("MetaParcela"))))
me:SetAttribute("MecaNivel", nil)
shop.render(GAME)
flush()
check("sin mecas en el juego no se habla de ellos", piece("MetaMeca") == nil and piece("MetaParcela") ~= nil)
me:SetAttribute("MecaNivel", 0)
-- Mina llena, equipo lleno, uno que va contigo, varios de un tipo.
see(packet({ zones = 2, mine = { Minibot = { perMinute = 408 }, Topo = { perMinute = 900 } }, inside = { Minibot = 1 } }), GAME)
check("llena: lo dice y nombra la parcela que dará otro sitio", textIn("Que") == "¡Tu mina va a tope!" and textIn("Suma") == "Cabrá otro al abrir " .. Fields[5].name, tostring(textIn("Suma")))
check("y ENVIAR no miente", textIn("Enviar", row("Topo")) == "LLENA", tostring(textIn("Enviar", row("Topo"))))
check("la guía sigue sabiendo que estás en la pestaña", marked("minaEnviar") ~= nil and marked("minaRecoger") ~= nil)
calls = {}
press(piece("Enviar", row("Topo")))
check("ni pide nada", #calls == 0)
see(packet({ zones = 2, slots = 1, mine = { Minibot = { perMinute = 408 }, Topo = { count = 0, stored = 1 } }, inside = {} }), GAME)
check("equipo lleno: el del almacén no cabe", textIn("Enviar", row("Topo")) == "SIN SITIO", tostring(textIn("Enviar", row("Topo"))))
see(packet({ zones = 2, mine = { Minibot = { followers = 1, mineGain = 77 } } }), GAME)
check("si solo queda el que va contigo, lo eliges tú", textIn("Rotulo") == "TÚ ELIGES" and textIn("Que") == "¿Minibot a tu mina?", tostring(textIn("Que")))
see(packet({ zones = 5, mine = { Minibot = { count = 3, perMinute = 900, mineGain = 60 } }, inside = { Minibot = 1 }, mejores = 60 }), GAME)
check("varios iguales: cuántos hay dentro", textIn("Gana", row("Minibot")) == "En tu mina, 1 de 3", tostring(textIn("Gana", row("Minibot"))))
calls = {}
press(piece("Otro", row("Minibot")))
check("y se puede enviar otro", #calls == 1 and calls[1][1] == "Enviar" and calls[1][2].id == "Minibot")
see(packet({ zones = 5, mine = { Minibot = { count = 1, perMinute = 9, mineGain = 60 }, Topo = { perMinute = 900, mineGain = 180 } }, mejores = 240 }), GAME)
check("con varios sitios, los mejores de una vez", textIn("Que") == "Pon a los que más ganan" and textIn("Suma") == "+240 monedas por minuto", tostring(textIn("Que")))
calls = {}
press(doing("mejores"))
check("LOS MEJORES lo pide", #calls == 1 and calls[1][1] == "Mejores")
see(packet({ zones = 5, mine = { Minibot = { perMinute = 408 } }, inside = { Minibot = 1 } }), GAME)
check("con sitio y sin nadie más, a comprar", textIn("Que") == "Aquí cabe otro robot" and doing("robot") ~= nil, tostring(textIn("Que")))
press(doing("robot"))
check("y te lleva a la tienda", piece("Sitio") ~= nil and piece("Resumen") == nil)
see(packet({ zones = 1, mine = { Minibot = { perMinute = 408 } } }), { coins = 5, zones = 1, drill = 1, upgrades = { Power = 0 } })
check("cerrada: dice cómo se abre", textIn("Cantidad") == "Cerrada" and textIn("Caben") == "Se abre con la parcela 2" and piece("RecogerTodo") == nil and textIn("Que") == "Abre la parcela 2", tostring(textIn("Caben")))
trips = trips
press(doing("cerrada"))
advance(0.5)
check("y te lleva a picar", trips[#trips] == "Mine" and not window.Visible)
see(packet({ zones = 5, mine = team, inside = { Minibot = 1 } }), GAME)
press(piece("IrMina"))
advance(0.5)
check("IR A MI MINA cierra y te lleva", trips[#trips] == "Privada" and not window.Visible)
see(packet({ zones = 5, mine = team, inside = { Minibot = 1 }, libre = false }), GAME)
local count = #trips
press(piece("IrMina"))
check("si están todas ocupadas, lo dice y no viaja", textIn("IrMina") == "OCUPADAS" and #trips == count and window.Visible, tostring(textIn("IrMina")))
-- El taller de la mina: el HUD oye el mismo aviso y puede abrir antes la primera pestaña.
window.Visible = false
advance(0.3)
openRemote.OnClientEvent:Fire("Miners", "mina")
shop.open(1)
flush()
advance(0.3)
check("el taller de tu mina abre MI MINA", piece("Resumen") ~= nil and piece("Total") == nil)
window.Visible = false
advance(0.3)
openRemote.OnClientEvent:Fire("Miners")
flush()
advance(0.3)
check("y el aviso de siempre no cambia nada", not window.Visible)
shop.abrirMina()
flush()
advance(0.3)
check("abrirMina, también", piece("Resumen") ~= nil)
-- En MIS ROBOTS se ve quién está dentro.
shop.open(1)
flush()
advance(0.3)
check("en MIS ROBOTS, el que está en la mina lleva su letrero", piece("EnMina", row("Minibot")) ~= nil and piece("EnMina", row("Topo")) == nil)
check("y el siguiente paso puede ser enviar", textIn("Que") == "Topo Mecánico, a tu mina" and doing("enviar") ~= nil, tostring(textIn("Que")))
calls = {}
press(doing("enviar"))
check("con su botón", #calls == 1 and calls[1][1] == "Enviar" and calls[1][2].id == "Topo")
-- Un servidor sin minas privadas (o el primer estado a medias) no rompe la ventana.
local old = packet({ mine = team })
old.mina = nil
see(old, GAME)
check("sin datos de la mina no falla", window.Visible)
shop.open(1)
flush()
advance(0.3)

-- La etiqueta del botón ROBOTS del HUD: solo si el paso es gratis o cuesta como mucho un cuarto de lo que tienes.
hints = {}
p = packet({ mine = { Minibot = { perMinute = 340, upgrade = 40, upGain = 90 } } })
coins(100)
give(p)
check("un paso que se come el ahorro no se anuncia en el HUD", hints[#hints] ~= true, tostring(hints[#hints]))
coins(160)
check("uno barato, sí", hints[#hints] == true)
local told = #hints
coins(170)
coins(180)
check("y se dice una vez", #hints == told, tostring(#hints - told))
coins(50)
check("sin monedas se quita", hints[#hints] == false)
give(packet({ mine = { Topo = { count = 0, stored = 1 } }, slots = 3 }))
check("uno parado se anuncia aunque no tengas monedas", hints[#hints] == true)
give(packet({ mine = { Minibot = { perMinute = 340, upgrade = false } }, slotWeak = true, slots = 1 }))
coins(1e12)
check("a tope no se anuncia nada", hints[#hints] == false)
-- Un sitio de 100 con un robot de 2.900: «¡MEJORA!» salía con 400 monedas y la tarjeta decía «Faltan 2.6K» (josemi, 25-12).
p = packet({ mine = { Minibot = { perMinute = 340, upgrade = 1e6, upGain = 1 } }, slots = 1, slotCost = 100, slotGain = 5000 })
p.slotRobot, p.slotPrice = "Topo", 2900
for _, n in { 400, 439, 2999, 11999 } do
	coins(n)
	give(p)
	check("con " .. n .. " monedas, un sitio y su robot no se anuncian", hints[#hints] ~= true)
end
coins(12000)
check("cuando los dos caben en el cuarto, sí", hints[#hints] == true)
-- «Robots a tope» en marcha al abrir: el primer estado llega como respuesta, no como aviso.
do
	local prize = packet({ mine = { Minibot = { perMinute = 34, each = 17 } }, normal = 17, ventaja = { mult = 2, segundos = 350 } })
	answer.State = prize
	local second = newGui()
	local shown = RobotShop.create(second, { request = function() end, buyProduct = function() end })
	flush()
	shown.render({ coins = 50, zones = 1, drill = 2, upgrades = {} })
	shown.open(1)
	flush()
	advance(0.5)
	local found = nil
	for _, d in second:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and tostring(d.Text):find("x2 durante 6 min", 1, true) then found = d.Text end
	end
	check("el x2 se explica desde el primer estado", found ~= nil)
	second:Destroy()
	answer.State = packet()
end

local bare = {}
for _, d in window:GetDescendants() do
	if d.__props.ClassName == "TextLabel" and d.Text:find("/%s*min") then table.insert(bare, d.Text) end
end
check("ya no hay «/min» sin decir de qué", #bare == 0, table.concat(bare, " | "))

local red = piece("Cerrar")
press(red)
advance(0.5)
check("la X cierra", not window.Visible)
calls = {}
give(p)
coins(1)
check("cerrada no trabaja", #calls == 0)

------------------------------------------------------------------ TODAS LAS PANTALLAS
local SCREENS = {
	{ "ordenador 1366x768", 1366, 768 }, { "ordenador 1280x720", 1280, 720 }, { "tableta 1024x768", 1024, 768 }, { "portátil bajo 1280x620", 1280, 620 },
	{ "móvil 812x375", 812, 375 }, { "móvil 667x375", 667, 375 }, { "móvil bajo 568x260", 568, 260 }, { "móvil bajo 568x320", 568, 320 },
	{ "ordenador 1920x1080", 1920, 1080 }, { "móvil 705x338", 705, 338 }, { "vertical 360x696", 360, 696 }, { "vertical 375x700", 375, 700 }, { "vertical 320x560", 320, 560 }, { "vertical 317x560", 317, 560 },
	{ "ventana 1024x500", 1024, 500 }, { "ventana 640x300", 640, 300 }, { "ventana 515x280", 515, 280 }, { "ventana 480x270", 480, 270 }, { "ventana 430x300", 430, 300 }, { "ventana 400x400", 400, 400 },
}
local function scan(root)
	local out = {}
	local function look(container)
		for _, o in overlapsIn(container) do table.insert(out, container.Name .. ": " .. o) end
		if container.__props.ClassName ~= "ScrollingFrame" then
			for _, o in outside(container) do table.insert(out, "fuera: " .. o) end
		end
	end
	look(root)
	for _, d in root:GetDescendants() do
		local class = d.__props.ClassName
		if (class == "Frame" or class == "TextButton" or class == "ScrollingFrame") and shown(d) and d.Name ~= "Fill" and not d:FindFirstChildOfClass("UIListLayout") then
			look(d)
		end
	end
	return out
end
local CASES = {
	{ "sin robots", 0, function() return packet() end },
	{ "sin robots, con para comprar", 5000, function() return packet() end },
	{ "sin robots, precio enorme", 123456789, function() return packet({ big = 1e8 }) end },
	{ "tres robots", 100, function()
		return packet({ mine = { Minibot = { perMinute = 340, upgrade = 40, upGain = 90, level = 2 }, Topo = { count = 2, perMinute = 900, upgrade = 5000, upGain = 20 }, Espantabot = { followers = 1, upgrade = 300, upGain = 0 } }, sold = 1200 })
	end },
	{ "todo enorme", 123456789, function()
		return packet({ zones = 12, big = 1e6, slotCost = 5e9, slotGain = 5e7, mine = {
			Titan = { count = 12, perMinute = 912345678, upgrade = 8e9, upGain = 45678901, level = 25 }, MechaChatarra = { count = 3, perMinute = 12345678, upgrade = 9e9, upGain = 5678901, level = 14 },
			Esfinge = { followers = 1, upgrade = 1e9, upGain = 0, level = 9 }, LaserAmatista = { count = 0, stored = 2, level = 3 }, Dragon = { perMinute = 99999999, upgrade = false, level = 25 },
		}, helper = { id = "@Chispa", name = "Chispa", perMinute = 1234567 }, sold = 987654321, slots = 30 })
	end },
	{ "lleno, un sitio para otro", 100, function()
		local p = packet({ mine = { Minibot = { perMinute = 340, upgrade = false } }, slots = 1, slotGain = 1234567 })
		p.slotRobot, p.slotPrice, p.slotCost = "Excavadora", 45678901, 98765432
		return p
	end },
	{ "lleno, con relevo y uno que descansa", 5e6, function()
		return packet({ zones = 8, big = 1e3, mine = { Minibot = { count = 0, stored = 2, level = 10 }, Excavadora = { count = 3, perMinute = 123456, upgrade = 8e4, upGain = 4567, level = 7 } }, slots = 3,
			swap = { Dinamitero = "Excavadora", Forjador = "Excavadora", Termobot = "Excavadora", Yeti = "Excavadora" } })
	end },
	{ "lleno y sin nada que hacer", 5, function()
		return packet({ mine = { Minibot = { perMinute = 1, upgrade = false } }, slotWeak = true, slots = 1 })
	end },
	{ "mina a medias", 300, function()
		return packet({ zones = 5, mine = { Minibot = { count = 3, perMinute = 1234567, upgrade = 40, upGain = 90, mineGain = 987654, level = 25 }, Topo = { perMinute = 900, upgrade = false, mineGain = 180 }, Espantabot = { followers = 1, upgrade = 300, upGain = 0, mineGain = 50 },
			Excavadora = { count = 0, stored = 2, level = 3, mineGain = 12 } }, inside = { Minibot = 1 }, slots = 5, botin = 987654321 })
	end },
	{ "mina cerrada", 5, function()
		return packet({ zones = 1, mine = { Minibot = { perMinute = 11, upgrade = 40, upGain = 9 } } })
	end },
	{ "mina llena y todas ocupadas", 5, function()
		return packet({ zones = 8, libre = false, slots = 5, mine = { MechaChatarra = { count = 3, perMinute = 12345678, upgrade = false }, Leviatan = { perMinute = 345678901, upgrade = false }, Topo = { count = 0, stored = 1 } }, inside = { MechaChatarra = 3 } })
	end },
	{ "los mejores de una vez", 5, function()
		return packet({ zones = 12, mine = { MechaChatarra = { count = 3, perMinute = 12345678, upgrade = false }, Leviatan = { perMinute = 345678901, upgrade = false } }, mejores = 912345678 })
	end },
}
-- Cambiar el tamaño sin pasar de una versión a otra dejaba la ventana donde estaba (Codex, 25-12).
do
	local function where(w, h, from)
		setScreen(Vector2.new(from[1], from[2]))
		shop.open(1) flush() advance(0.4)
		setScreen(Vector2.new(w, h))
		flush() advance(0.4)
		local at = window.Position
		window.Visible = false
		advance(0.3)
		return string.format("%.3f %.1f %.3f %.1f", at.X.Scale, at.X.Offset, at.Y.Scale, at.Y.Offset)
	end
	for _, pair in { { { 1920, 1080 }, { 1280, 720 } }, { { 1280, 720 }, { 1366, 768 } }, { { 1366, 768 }, { 1920, 1080 } }, { { 1920, 1020 }, { 1024, 500 } }, { { 1920, 1020 }, { 480, 270 } }, { { 1024, 500 }, { 515, 280 } }, { { 480, 270 }, { 1920, 1020 } } } do
		local a, b = pair[1], pair[2]
		local fresh, resized = where(b[1], b[2], b), where(b[1], b[2], a)
		check(string.format("al pasar de %dx%d a %dx%d se recentra", a[1], a[2], b[1], b[2]), fresh == resized, resized .. " en vez de " .. fresh)
	end
end
-- El primer botón de compra, entero dentro de la pantalla y con su tamaño de dedo (josemi, 25-12: a 480x270 se veían 7
-- de sus 48 px, y al pasar de 1920x1020 a 1024x500 quedaba fuera aunque se volviera a abrir).
do
	local function whole(w, h)
		local b = doing("comprar") or doing("vender") or doing("picar")
		if not b then return false, "no hay botón" end
		local x, y, bw, bh = rect(b)
		local s = scaleOf(window)
		return x >= 0 and y >= 0 and x + bw * s <= w + 0.5 and y + bh * s <= h + 0.5 and bh * s >= TOUCH - 0.5,
			string.format("%.0f,%.0f %.0fx%.0f a escala %.2f", x, y, bw, bh, s)
	end
	setScreen(Vector2.new(1920, 1020))
	give(packet()) coins(5000)
	shop.open(1) flush() advance(0.4)
	for _, size in { { 1024, 500 }, { 515, 280 }, { 480, 270 }, { 430, 300 }, { 400, 400 }, { 320, 480 }, { 1920, 1020 } } do
		setScreen(Vector2.new(size[1], size[2])) flush() advance(0.4)
		local ok, why = whole(size[1], size[2])
		check(string.format("al cambiar a %dx%d el botón sigue entero", size[1], size[2]), ok, why)
		window.Visible = false advance(0.3)
		shop.open(1) flush() advance(0.4)
		ok, why = whole(size[1], size[2])
		check("y al volver a abrir", ok, why)
	end
	window.Visible = false advance(0.3)
end

-- La primera vez que se abre, con el estado ya recibido: en Roblox el aviso de Visible llega después de pintar.
for _, case in { { "con pantalla", 1280, 720 }, { "con la pantalla aún a cero", 0, 0 } } do
	setScreen(Vector2.new(case[2], case[3]))
	local other = RobotShop.create(newGui(), { request = function() end, buyProduct = function() end })
	other.renderRobots(packet())
	other.render({ coins = 47 })
	other.frame.__props.Visible = true -- ya se ve, pero nadie ha avisado todavía
	local ok, why = pcall(other.open, 1)
	check("primera vez, " .. case[1] .. ": se abre sin fallar", ok, tostring(why))
	setScreen(Vector2.new(480, 270)) flush() advance(0.4)
	local b
	for _, d in other.frame:GetDescendants() do
		if d.Name == "Hacer_picar" or d.Name == "Hacer_comprar" then b = if shown(d) then d else b end
	end
	local ready = false
	if b then
		local _, y, _, bh = rect(b)
		ready = y >= 0 and y + bh <= 270.5
	end
	check("primera vez, " .. case[1] .. ": y con su medida queda bien", ready)
	other.frame.Visible = false advance(0.3)
end

for _, screen in SCREENS do
	setScreen(Vector2.new(screen[2], screen[3]))
	for _, case in CASES do
		local p = case[3]()
		me:SetAttribute("MinaBotin", p.mina.botin)
		shop.render({ coins = case[2], zones = p.zones, drill = p.zones, upgrades = { Power = 0 }, capas = {} })
		give(p)
		advance(1.2)
		for tab = 1, 3 do
			shop.open(tab)
			flush()
			advance(0.4)
			local name = string.format("%s · %s · %s", screen[1], case[1], ({ "mis robots", "comprar", "mi mina" })[tab])
			local small = compact.Visible
			local s = scaleOf(window)
			local bad = {}
			for _, o in scan(window) do table.insert(bad, o) end
			local fx, fy, fw, fh = rect(window)
			if small and (s ~= 1 or fx < 0 or fy < 0 or fx + fw > screen[2] or fy + fh > screen[3]) then
				table.insert(bad, string.format("la ventana se sale: %d,%d %dx%d", fx, fy, fw, fh))
			end
			for _, d in window:GetDescendants() do
				if shown(d) then
					local _, _, w, h = rect(d)
					if d:IsA("GuiButton") and math.min(w, h) * s < TOUCH - 0.5 then
						table.insert(bad, string.format("botón pequeño %s %.0fx%.0f", textOf(d), w * s, h * s))
					elseif d.__props.ClassName == "TextLabel" and d.TextScaled and d.Text ~= "" and textSize(d) * s < (if piece("Primero") and d:IsDescendantOf(piece("Primero")) then 12 else 11) then
						table.insert(bad, string.format("letra de %.1f px «%s»", textSize(d) * s, d.Text))
					end
				end
			end
			check(name, #bad == 0, table.concat(bad, " | "):sub(1, 700))
		end
	end
	window.Visible = false
	advance(0.3)
end

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
