-- La guía activa usa Quests + MissionService, sin el prototipo TutorialService.
local backend = H.newBackend()
local W = H.server({ realMissions = true, backend = backend, name = "Cantera" })
local profile = { userId = 6294, position = H.Vector3.new(78, 5, 8) }
local player, data = W.join(profile)
local function step(n)
    H.eq(data.quests.Bujia.step, n, "paso de Bujía")
end
local function mine()
    local rock = W.rock(player, { value = 5 })
    rock:SetAttribute("Starter", true)
    W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
    H.run(0.5)
end
step(1)
for i = 1, 2 do mine() end
H.eq(data.quests.Bujia.progress, 2, "avance inicial")
W.leave(player)
W = H.server({ realMissions = true, backend = backend, name = "Reanudar" })
player, data = W.join(profile)
H.eq(data.quests.Bujia.progress, 2, "avance tras reconexión")
for i = 3, 5 do mine() end
step(2)
assert(W.request(player, "Sell"))
step(3)
assert(W.request(player, "Drill"))
step(4)
local coins = data.coins
W.leave(player)
W = H.server({ realMissions = true, backend = backend, name = "Bosque" })
player, data = W.join(profile)
step(4)
H.eq(data.coins, coins, "no repite el pago")
print("Bujía: cinco rocas, venta, mejora y dos reconexiones OK")
