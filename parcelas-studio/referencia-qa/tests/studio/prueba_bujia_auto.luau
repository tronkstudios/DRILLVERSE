local SSS = game:GetService("ServerScriptService")
local Services = SSS.Server.Services
local MissionService = require(Services.MissionService)
local GameService = require(Services.GameService)
local DataService = require(Services.DataService)
local player = game:GetService("Players"):GetPlayers()[1]
local remFolder = game.ReplicatedStorage.Remotes
local before = {}
for _, c in remFolder:GetChildren() do before[c] = true end
local fakeGame = {
	notify = function() end, sync = function() end, MinersChangedFire = function() end,
	addCoins = function(_, data, amount) amount = math.max(math.floor(amount), 1); data.coins += amount; data.lifetimeEarned += amount; return amount end,
}
MissionService.start(fakeGame)
for _, c in remFolder:GetChildren() do
	if not before[c] then c.Name = c.Name .. "_prueba" end -- que el cliente no los confunda
end
local real = DataService.get(player) or DataService.load(player)
local HttpService = game:GetService("HttpService")
local function copy(t) return HttpService:JSONDecode(HttpService:JSONEncode(t)) end
local out = {}
local function check(name, cond, extra) table.insert(out, (cond and "OK   " or "FALLA ") .. name .. (extra and ("  [" .. extra .. "]") or "")) end
-- Plantilla de cuenta nueva: los datos reales del jugador de prueba (sin guardado en Studio) "en blanco"
local base = copy(real)
local function fresh()
	local d = copy(base)
	d.quests = {}; d.rocksBroken = 0; d.lifetimeEarned = 0; d.coins = 0; d.drill = 1; d.zones = 1
	d.miners = {}; d.stored = {}; d.tuercas = 0; d.onboarding = nil; d.backpack = {}; d.backpackCount = 0
	d.missions = {}; d.boardLevels = {}; d.chispa = { done = 0 }; d.mythics = {}
	return d
end
local function step(d) return d.quests.Bujia and d.quests.Bujia.step end
local function robots(d) local n = 0 for _, c in d.miners do n += c end for _, c in d.stored do n += c end return n end

-- 1. Cuenta nueva: la cadena empieza sola y la quinta roca da el Minibot una vez
local d = fresh()
MissionService.playerLoaded(player, d)
check("1 cadena de Bujía empieza sola", step(d) == 1)
check("1 cuenta nueva medida", d.onboarding and d.onboarding.tracked == true)
for i = 1, 4 do MissionService.progress(player, d, 1, "break", "Piedra") end
check("1 cuatro rocas: sigue en paso 1", step(d) == 1, "progreso " .. tostring(d.quests.Bujia.progress))
MissionService.progress(player, d, 1, "break", "Piedra")
check("1 quinta roca: paso 2 sin volver a la plaza", step(d) == 2)
check("1 Minibot entregado una vez", (d.miners.Minibot or 0) + (d.stored.Minibot or 0) == 1, "robots " .. robots(d))
check("1 tuercas >= 10", d.tuercas >= 10, tostring(d.tuercas))
check("1 hito first_robot", d.onboarding.logged.first_robot ~= nil)
MissionService.progress(player, d, 1, "break", "Piedra")
check("1 más rocas no repiten el premio", (d.miners.Minibot or 0) + (d.stored.Minibot or 0) == 1)

-- 2. Venta baja y luego alta: se acumulan y el premio se cobra una vez
local coins0 = d.coins
MissionService.event(player, d, "sell", { amount = 25 })
check("2 venta de 25: sigue en paso 2", step(d) == 2, "progreso " .. tostring(d.quests.Bujia.progress))
MissionService.event(player, d, "sell", { amount = 30 })
check("2 venta de 30: acumula y pasa al paso 3", step(d) == 3)
check("2 premio de monedas cobrado", d.coins > coins0, coins0 .. " -> " .. d.coins)
local coins1 = d.coins
MissionService.event(player, d, "sell", { amount = 100 })
check("2 otra venta no repite el premio", d.coins == coins1 and step(d) == 3)

-- 3. Compra del taladro (estado): se cobra la caja y pasa al paso 4
local r0 = robots(d)
d.drill = 2
MissionService.tryUnlock(player, d)
check("3 taladro comprado: paso 4", step(d) == 4)
check("3 caja de Chatarra abierta una vez", robots(d) == r0 + 1, r0 .. " -> " .. robots(d))

-- 4. Taladro comprado ANTES de la misión
local e = fresh()
MissionService.playerLoaded(player, e)
e.drill = 2
for i = 1, 5 do MissionService.progress(player, e, 1, "break", "Piedra") end
MissionService.event(player, e, "sell", { amount = 40 })
check("4 compra anticipada reconocida: salta al paso 4", step(e) == 4, "paso " .. tostring(step(e)))
check("4 Minibot + caja = 2 robots", robots(e) == 2, tostring(robots(e)))

-- 5. Desconexión: volver a cargar los mismos datos no duplica nada
local saved = copy(d)
MissionService.playerLoaded(player, saved)
check("5 recarga tras comprar: mismo paso y robots", step(saved) == step(d) and robots(saved) == robots(d))
local mid = fresh(); MissionService.playerLoaded(player, mid)
for i = 1, 5 do MissionService.progress(player, mid, 1, "break") end
local again = copy(mid); MissionService.playerLoaded(player, again)
check("5 recarga tras la quinta roca: sin Minibot doble", robots(again) == 1 and step(again) == 2)

-- 6. Veterana: paso 2 cumplido con el sistema viejo (sin cobrar) -> se cobra una vez al entrar
local v = fresh(); v.rocksBroken = 300; v.lifetimeEarned = 5000; v.quests = { Bujia = { step = 2, progress = 40 } }
local vc = v.coins
MissionService.playerLoaded(player, v)
check("6 veterana con paso 2 cumplido: cobra y avanza", step(v) == 3 and v.coins > vc)
check("6 veterana no se mide como nueva", v.onboarding.tracked == false)
local w = fresh(); w.rocksBroken = 900; w.quests = { Bujia = { step = 6, progress = 0 } }; w.zones = 2
MissionService.playerLoaded(player, w)
check("6 veterana en paso 6: no se toca", step(w) == 6)
return table.concat(out, "\n")
