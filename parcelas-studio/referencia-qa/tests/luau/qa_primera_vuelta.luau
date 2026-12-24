-- Bucle con vida y valor de la configuración real; no se inyectan monedas ni mochila.
local W = H.server({realMissions=true})
local player, data = W.join({position=H.Vector3.new(78,5,8)})
local rocks = W.require("shared/Config/Fields")[1].rocks
local drills = W.require("shared/Config/Drills")
local function mine(index)
    local def = rocks[index]
    local rock = W.rock(player, {index=index, hp=def.hp})
    rock:SetAttribute("Starter",true)
    local before = data.rocksBroken
    local hits=0
    repeat
        W.remotes.Drill.OnServerEvent:Fire(player,rock,false)
        H.run(0.5)
        hits+=1
        assert(hits<100)
    until data.rocksBroken>before
    H.eq(data.rocksBroken,before+1,"una rotura")
    return hits
end
local hits = mine(1)
for i=2,5 do mine(1) end
H.eq(data.quests.Bujia.step,2,"primer objetivo")
local function sell()
    W.sellPad.Touched:Fire(player.Character.HumanoidRootPart)
    H.run(1)
    local money=data.coins
    W.request(player,"Sell")
    H.run(0.5)
    H.eq(data.coins,money,"sin doble pago")
end
sell()
print("Cinco piedras",rocks[1].value,"golpes/roca",hits,"saldo",data.coins,"paso",data.quests.Bujia.step)
H.eq(data.quests.Bujia.step,3,"toca mejorar")
local money=data.coins
assert(money>=drills[2].price,"falta dinero para el primer taladro")
assert(W.request(player,"Drill"))
H.eq(data.drill,2,"taladro de mano")
H.eq(data.coins,money-drills[2].price,"coste exacto")
H.eq(data.quests.Bujia.step,4,"siguiente paso")
local faster=mine(1)
assert(faster<hits)
print("Nuevo taladro",faster,"golpes/roca")
