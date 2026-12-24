-- Pruebas de recibos, sesión, pases y pack de inicio. Pegar en el servidor con Play en marcha (Studio).
-- Usa un DataStore de mentira: no toca datos reales ni cobra nada.
local Http = game:GetService("HttpService")
local Services = game.ServerScriptService.Server.Services
local Shared = game.ReplicatedStorage.Shared
local DS = require(Services.DataService)
local GS = require(Services.GameService)
local MS = require(Services.MissionService)
local Mon = require(Services.MonetizationService)
local Products = require(Shared.Config.Products)
local Formulas = require(Shared.Formulas)
local Legacy = require(Services.LegacyService)
local out, bad = {}, 0
local function check(name, cond, extra)
	if not cond then bad += 1 end
	table.insert(out, (cond and "OK    " or "FALLA ") .. name .. (extra ~= nil and ("  [" .. tostring(extra) .. "]") or ""))
end
local function copy(t) return t ~= nil and Http:JSONDecode(Http:JSONEncode(t)) or nil end
local function newStore()
	local s = { db = {}, fail = false, commitThenFail = false }
	function s:UpdateAsync(key, fn)
		if s.fail then error("caída simulada") end
		local new = fn(copy(s.db[key]))
		if new == nil then return nil end
		s.db[key] = copy(new)
		if s.commitThenFail then s.commitThenFail = false error("guardado pero sin respuesta") end
		return copy(new)
	end
	return s
end
local folder = game.ReplicatedStorage.Remotes
local before = {}
for _, c in folder:GetChildren() do before[c] = true end
local function quiet() end
GS.notify, GS.sync, GS.MinersChangedFire, GS.giveDrill = quiet, quiet, quiet, quiet
MS.start(GS)
for _, c in folder:GetChildren() do if not before[c] then c.Name ..= "_prueba" end end

local D = Enum.ProductPurchaseDecision
local real = game.Players:GetPlayers()[1]
local key = "player_" .. real.UserId
Products.DevProducts.MineSlot = 111 -- IDs falsos solo en la copia de esta prueba
local store = newStore()
DS.useTestStore(store)

-- RECIBOS
local data = DS.load(real)
local slots = data.mine.ExtraSlots
local function buy(id, product) return Mon.processReceipt({ PlayerId = real.UserId, PurchaseId = id, ProductId = product or 111 }) end
check("compra normal confirmada", buy("A") == D.PurchaseGranted)
check("entrega un hueco y lo guarda junto al recibo", data.mine.ExtraSlots == slots + 1 and store.db[key].receipts.A and store.db[key].mine.ExtraSlots == slots + 1)
check("recibo repetido: confirma sin dar otro", buy("A") == D.PurchaseGranted and data.mine.ExtraSlots == slots + 1)
store.fail = true
check("guardado caído: NO confirma", buy("B") == D.NotProcessedYet)
store.fail = false
check("reintento tras la caída: confirma y da uno solo", buy("B") == D.PurchaseGranted and data.mine.ExtraSlots == slots + 2 and store.db[key].receipts.B == true)
store.fail = true
buy("C")
DS.release(real) -- se va sin poder guardar
store.fail = false
store.db[key].session = nil
data = DS.load(real)
check("se fue sin guardar: al volver el recibo se entrega una vez", not data.receipts.C and buy("C") == D.PurchaseGranted and data.mine.ExtraSlots == slots + 3)
store.commitThenFail = true
check("guardado sin respuesta: reintenta y da uno", buy("D") == D.PurchaseGranted and data.mine.ExtraSlots == slots + 4)
check("pasado el tope de oferta, lo pagado se entrega igual", buy("E") == D.PurchaseGranted and data.mine.ExtraSlots == slots + 5)
check("contador de compras", data.bought.MineSlot == 5, data.bought.MineSlot)
check("producto desconocido no se confirma", buy("F", 999) == D.NotProcessedYet and not data.receipts.F)
check("ID 0 no se confunde con un producto", buy("G", 0) == D.NotProcessedYet)
check("jugador ausente no se confirma", Mon.processReceipt({ PlayerId = 1, PurchaseId = "H", ProductId = 111 }) == D.NotProcessedYet)
DS.release(real)
local early
task.spawn(function() early = buy("I") end)
task.wait(0.6)
check("recibo antes de cargar la partida: espera", early == nil)
data = DS.load(real)
task.wait(0.6)
check("y se entrega al cargar", early == D.PurchaseGranted and data.receipts.I == true)

-- PASES
local none = { SkinNeon = false, Starter = false, DoubleCoins = false, Vip = false }
data.passes = { Luck = true, TripleOpen = true }
Mon.applyPasses(real, data, none)
check("pases retirados se limpian", next(data.passes) == nil)
Mon.applyPasses(real, data, { SkinNeon = true })
check("aspecto comprado se estrena", data.skin == "Neon" and data.passes.SkinNeon)
Mon.applyPasses(real, data, {})
check("si Roblox no responde, se conserva", data.passes.SkinNeon == true and data.skin == "Neon")
Mon.applyPasses(real, data, none)
check("reembolso o fin de prueba: se retira", data.passes.SkinNeon == nil and data.skin == "")
local base = Formulas.mineSlots(data)
Mon.applyPasses(real, data, { Vip = true, DoubleCoins = true })
check("VIP suma 2 huecos y x2 monedas", Formulas.mineSlots(data) == base + 2 and data.doubleCoins == true)
Mon.applyPasses(real, data, none)
check("y se van al perderlo", Formulas.mineSlots(data) == base and data.doubleCoins == false)

-- PACK DE INICIO
local function tractors() return (data.miners.Tractoron or 0) + (data.stored.Tractoron or 0) end
local t0 = tractors()
check("prueba gratuita no regala el robot", not Mon.grantStarter(real, data, false) and tractors() == t0)
Mon.grantStarter(real, data, true)
Mon.grantStarter(real, data, true)
check("el robot del pack se da una sola vez", tractors() == t0 + 1)
data.passes.Starter = true; data.skin = "Pionera"
Legacy.reset(data, nil)
check("el relevo conserva robot, huecos y aspecto", tractors() == 1 and data.mine.ExtraSlots == slots + 6 and data.skin == "Pionera")
DS.release(real)

-- SESIÓN: dos servidores (copia del módulo = otro servidor)
local clone = Services.DataService:Clone()
clone.Name = "DataService_prueba"; clone.Parent = Services
local B = require(clone)
local store2 = newStore()
DS.useTestStore(store2); B.useTestStore(store2)
local function fake(id) local p = { UserId = id, Name = "Prueba" .. id, Parent = true, kicked = false } function p:GetJoinData() return {} end function p:Kick() self.kicked = true end return p end
local p1, p2 = fake(5), fake(5)
store2.db.player_5 = { coins = 70, daily = { lastDay = 3, streak = 2 }, saveId = 9, receipts = { viejo = true } } -- partida antigua, sin sesión
local a = DS.load(p1)
check("partida antigua carga entera", a.coins == 70 and a.receipts.viejo and a.bought ~= nil and a.skin == "")
check("racha separada de cápsula", a.daily == 0 and a.dailyStreak.streak == 2)
a.coins = 100
local b
task.spawn(function() b = B.load(p2) end)
task.wait(1)
check("segundo servidor espera a que suelte la partida", b == nil)
DS.release(p1)
task.wait(3)
check("al soltarla, entra con lo último", b ~= nil and b.coins == 100, b and b.coins)
b.coins = 250
check("guarda el segundo", B.save(p2) == true and store2.db.player_5.coins == 250)
B.release(p2)
check("al salir queda libre", store2.db.player_5.session == nil)
-- Una sesión viva no se roba al vencer ARRIVAL_WAIT. Simular después la caducidad.
local p3, p4 = fake(6), fake(6)
local old = DS.load(p3); old.coins = 1; DS.save(p3)
local owner = store2.db.player_6.session.id
local blocked = fake(6)
check("no roba sesión viva", B.load(blocked) == nil and blocked.kicked and store2.db.player_6.session.id == owner)
store2.db.player_6.session.t = os.time() - 181
local new = B.load(p4)
check("recupera sesión caducada", new and new.coins == 1)
new.coins = 500; B.save(p4)
old.coins = 2
check("el servidor viejo no pisa y avisa", DS.save(p3) == false and store2.db.player_6.coins == 500 and p3.kicked)
-- viaje a otro place: suelta, y si falla se recupera
local p5 = fake(7)
local d5 = DS.load(p5); d5.coins = 33
local id5 = DS.prepareTeleport(p5)
check("viaje: guarda y suelta", id5 ~= nil and store2.db.player_7.session == nil and store2.db.player_7.saveId == id5)
DS.cancelTeleport(p5); d5.coins = 34
check("viaje cancelado: vuelve a guardar", DS.save(p5) and store2.db.player_7.coins == 34 and store2.db.player_7.session ~= nil)
clone:Destroy()
for _, c in folder:GetChildren() do if c.Name:find("_prueba$") then c:Destroy() end end
table.insert(out, 1, string.format("%d pruebas, %d fallos", #out, bad))
return table.concat(out, "\n")
