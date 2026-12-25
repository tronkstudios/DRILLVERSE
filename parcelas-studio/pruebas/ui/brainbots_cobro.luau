-- node pruebas/correr_ui.js mio brainbots_cobro
-- Taller de Brainbots: un toque, un cobro. BrainbotController y CompraTaller de verdad; el servidor es un doble con el
-- mismo contrato que BrainbotService (el de verdad, en qa_brainbots_cobro.luau). El estado llega antes que la respuesta.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local Brainbots = load("shared/Config/Brainbots")
local PveFormulas = load("shared/PveFormulas")
local function modelo() local m = make("Model") make("Part").Parent = m return m end
STUBS["shared/BrainbotModels"] = function() return { build = modelo } end
STUBS["client/Controllers/Toasts"] = function() return { show = function() end, start = function() end } end
moduleFor("client/Controllers/Toasts")
local function remoto(clase, nombre) local r = make(clase) r.Name = nombre r.Parent = remotesFolder return r end
local fn, fx = remoto("RemoteFunction", "Brainbot"), remoto("RemoteEvent", "BrainbotFx")
remoto("RemoteEvent", "OpenShop") remoto("RemoteEvent", "PveFx")

local ESTADO, ESPERA = 0.08, 0.55
local partida, pedidos, modo = nil, {}, "bien"
local ID, OTRO = Brainbots.List[1].id, Brainbots.List[2].id
local function coste(id, nivel) return PveFormulas.upgradeCost(Brainbots.byId[id], nivel + 1) end
local function foto()
	local lista = {}
	for _, def in Brainbots.List do
		local nivel = partida.mios[def.id]
		local nextCost = nivel and coste(def.id, nivel) or nil
		if nextCost then nextCost.minerals = 0 end
		table.insert(lista, { id = def.id, owned = nivel ~= nil, level = nivel or 0, unlocked = true, zoneName = "Setas", price = def.price, power = 1, gain = 1, nextCost = nextCost })
	end
	return { bots = lista, active = partida.activo, mine = "Pradera", coins = partida.coins, scrap = 1e5, cores = 9, trophies = 0, odds = {} }
end
local function hace(accion, id, visto)
	local p = partida
	if accion == "work" then p.activo = id return true end
	if type(visto) ~= "table" then return false end
	if accion == "buy" then
		local precio = Brainbots.byId[id].price
		if p.mios[id] or visto.precio ~= precio or p.coins < precio then return false end
		p.coins -= precio p.mios[id] = 0
		if p.activo == "" then p.activo = id end
		return true
	end
	local c = p.mios[id] and coste(id, p.mios[id])
	if not c or visto.nivel ~= p.mios[id] or visto.precio ~= c.coins or p.coins < c.coins then return false end
	p.coins -= c.coins p.mios[id] += 1
	return true
end
function fn:InvokeServer(accion, id, visto)
	if accion == "state" then return true, nil, foto() end
	table.insert(pedidos, { accion, id, visto })
	if modo == "mudo" then task.wait(60) return false end
	local como, tarda = modo, ESPERA - ESTADO
	task.wait(ESTADO)
	local ok = como ~= "falla" and hace(accion, id, visto)
	fx.OnClientEvent:Fire("state", foto())
	if tarda > 0 then task.wait(tarda) end
	return ok, nil, foto()
end

setScreen(Vector2.new(1366, 768))
local Controller = load("client/Controllers/BrainbotController")
Controller.start()
flush()
local function pieza(id, nombre)
	for _, d in game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
		if d.Name == id and d:FindFirstChild(nombre) then return d[nombre] end
	end
end
local function boton(id, nombre) local f = pieza(id, nombre) return f and (if f:IsA("GuiButton") then f else f:FindFirstChildWhichIsA("TextButton", true)) end
-- En Roblox cada pulsación corre en su propio hilo, así que puede esperar la respuesta.
local function toca(id, nombre) task.spawn(function() boton(id, nombre).Activated:Fire() end) end
local function dice(id, nombre) return textOf(pieza(id, nombre)) end
local function empieza(mios, activo, coins, como)
	advance(6)
	partida = { mios = mios, activo = activo or "", coins = coins or 1e9 }
	pedidos, modo = {}, como or "bien"
	Controller.open(foto())
	flush()
	advance(0.4)
end
local function cobrado(antes) return antes - partida.coins end

for _, tiempos in { { 0.55, 0.55 }, { 0.08, 0.55 }, { 0.16, 0.21 }, { 0.05, 0.1 } } do
	ESTADO, ESPERA = tiempos[1], tiempos[2]
	local cuando = string.format(" · estado %d ms, respuesta %d ms", ESTADO * 1000, ESPERA * 1000)
	-- Mejorar.
	empieza({ [ID] = 0 }, ID)
	check("se puede mejorar" .. cuando, dice(ID, "Mejorar"):find("Mejorar", 1, true) ~= nil, dice(ID, "Mejorar"))
	local antes = partida.coins
	toca(ID, "Mejorar")
	advance(0.04)
	check("mientras espera dice Comprando", dice(ID, "Mejorar"):find("Comprando", 1, true) ~= nil, dice(ID, "Mejorar"))
	advance(0.14)
	toca(ID, "Mejorar") -- a 180 ms
	check("dos toques, una petición", #pedidos == 1, tostring(#pedidos))
	check("con el precio y el nivel que enseñaba", pedidos[1][1] == "upgrade" and pedidos[1][2] == ID and pedidos[1][3].precio == coste(ID, 0).coins and pedidos[1][3].nivel == 0)
	advance(math.max(0, ESPERA + 0.03 - 0.18))
	toca(ID, "Mejorar") -- recién contestado
	advance(1.5)
	check("un nivel y un cobro", partida.mios[ID] == 1 and cobrado(antes) == coste(ID, 0).coins and #pedidos == 1, string.format("nivel %d, cobrado %s, %d peticiones", partida.mios[ID], tostring(cobrado(antes)), #pedidos))
	toca(ID, "Mejorar")
	advance(1.5)
	check("después, el siguiente sí", partida.mios[ID] == 2 and cobrado(antes) == coste(ID, 0).coins + coste(ID, 1).coins, tostring(partida.mios[ID]))
	-- Comprar: el mismo botón pasa a decir «Descansar».
	empieza({})
	antes = partida.coins
	toca(ID, "Accion")
	advance(0.04)
	check("al comprar, también espera", dice(ID, "Accion"):find("Comprando", 1, true) ~= nil, dice(ID, "Accion"))
	advance(0.14)
	toca(ID, "Accion")
	advance(math.max(0, ESPERA + 0.03 - 0.18))
	toca(ID, "Accion")
	advance(2)
	check("dos toques al comprar: un cobro, y se queda trabajando", #pedidos == 1 and partida.mios[ID] == 0 and partida.activo == ID and cobrado(antes) == Brainbots.byId[ID].price, string.format("%d peticiones, activo «%s»", #pedidos, partida.activo))
	check("con el precio que enseñaba", pedidos[1][1] == "buy" and pedidos[1][3].precio == Brainbots.byId[ID].price)
	check("y ya se puede poner a descansar", dice(ID, "Accion"):find("Descansar", 1, true) ~= nil, dice(ID, "Accion"))
	toca(ID, "Accion")
	advance(1.5)
	check("si se lo pides", partida.activo == "", partida.activo)
	-- Dos ayudantes a la vez: cada uno, lo suyo.
	empieza({ [ID] = 0, [OTRO] = 3 }, ID)
	antes = partida.coins
	toca(ID, "Mejorar")
	toca(OTRO, "Mejorar")
	advance(1.5)
	check("cada ayudante, su freno", partida.mios[ID] == 1 and partida.mios[OTRO] == 4 and cobrado(antes) == coste(ID, 0).coins + coste(OTRO, 3).coins, partida.mios[ID] .. " " .. partida.mios[OTRO])
	-- Si dice que no, se vuelve a ofrecer.
	empieza({ [ID] = 0 }, ID, nil, "falla")
	toca(ID, "Mejorar")
	advance(1.5)
	check("si dice que no, vuelve a ofrecerlo", partida.mios[ID] == 0 and dice(ID, "Mejorar"):find("Mejorar", 1, true) ~= nil, dice(ID, "Mejorar"))
	modo = "bien"
	toca(ID, "Mejorar")
	advance(1.5)
	check("y se puede", partida.mios[ID] == 1)
end
-- Si no contesta, a los 4 segundos se puede volver a pedir.
empieza({ [ID] = 0 }, ID, nil, "mudo")
toca(ID, "Mejorar")
advance(3.5)
toca(ID, "Mejorar")
check("sin respuesta, espera", #pedidos == 1 and dice(ID, "Mejorar"):find("Comprando", 1, true) ~= nil, #pedidos .. " " .. dice(ID, "Mejorar"))
advance(1)
check("y a los 4 segundos lo suelta", dice(ID, "Mejorar"):find("Mejorar", 1, true) ~= nil, dice(ID, "Mejorar"))
modo = "bien"
toca(ID, "Mejorar")
advance(1.5)
check("y se compra una vez", partida.mios[ID] == 1 and #pedidos == 2, partida.mios[ID] .. " " .. #pedidos)

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then error("hay pruebas que fallan", 0) end
