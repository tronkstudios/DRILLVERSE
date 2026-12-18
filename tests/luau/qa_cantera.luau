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
