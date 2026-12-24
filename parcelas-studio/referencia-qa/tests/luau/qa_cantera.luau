-- La señal se manda después de destruir cada roca, como en la entrega diferida del motor.
local W = H.world()
W.STUBS["server/Services/MapService"] = {
    spawnRock = function(field, position, folder, opts)
        assert(field and opts.temp and opts.def)
        local rock = Instance.new("Part")
        rock.Position = position
        return rock, function() rock.Parent = folder end
    end,
}
local quarry = W.require("server/Services/StarterQuarry")
local decor = W.require("server/Services/StarterQuarryDecor")
local spawn = H.Vector3.new(0, 2, 62)
local firstDistance = (decor.FIRST_SPOT - spawn).Magnitude
assert(firstDistance < 45, "la primera roca debe estar a distancia de acercamiento automático")
assert((decor.FIRST_SPOT - quarry.SPOTS[1]).Magnitude < 0.01, "el aro señala la primera roca")
for _, point in quarry.SPOTS do
    assert((point - spawn).Magnitude >= firstDistance, "la guía debe elegir la roca marcada")
    assert(point.X > decor.MIN.X and point.X < decor.MAX.X and point.Z > decor.MIN.Z and point.Z < decor.MAX.Z)
end
quarry.start()
quarry.start()
local folder = W.workspace:FindFirstChild("CanteraBienvenida")
assert(folder)
local function check()
    local items = folder:GetChildren()
    assert(#items == 6)
    local seen = {}
    for _, rock in items do
        assert(rock:GetAttribute("Starter"))
        local i = table.find(quarry.SPOTS, rock.Position)
        assert(i and not seen[i])
        seen[i] = true
    end
    return items
end
for cycle = 1, 10 do
    for _, rock in check() do
        rock:Destroy()
        folder.ChildRemoved:Fire(rock)
        folder.ChildRemoved:Fire(rock)
    end
    H.run(2.9)
    assert(#folder:GetChildren() == 0)
    H.run(0.2)
    check()
end
print("Cantera: 60 reposiciones, seis posiciones distintas, sin duplicados")
local rock = check()[1]
local spot = rock.Position
rock:Destroy()
folder.ChildRemoved:Fire(rock)
local first = W.newPlayer({position = spot + H.Vector3.new(0, 3, 0)})
local second = W.newPlayer({position = spot + H.Vector3.new(1, 3, 0)})
H.run(4)
assert(#folder:GetChildren() == 5, "la roca reapareció sobre jugadores")
first.Character.HumanoidRootPart.Position = spot + H.Vector3.new(20, 3, 0)
H.run(1)
assert(#folder:GetChildren() == 5, "aún queda un jugador")
W.removePlayer(second)
H.run(0.6)
check()
H.run(4)
check()
print("Cantera: espera a los dos jugadores y reaparece una vez al quedar libre")
