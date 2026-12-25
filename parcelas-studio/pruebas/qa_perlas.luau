-- Perlas de la marea (josemi, 25-12: «se quedan a 17 de vida y no te deja picarlas»).
-- La ficha de cada roca vive en una tabla débil de MapService: el recolector la vacía aunque la roca
-- siga en el mapa, y la búsqueda de reserva solo conocía los minerales de Config/Fields.
local V = H.Vector3
local PEARL = { id = "Perla", shape = "geode", ore = "nuggets", color = "blanco", stone = "azul", glow = true }

local function realMap()
	local w = H.world({})
	w.G.BillboardGui = nil
	w.STUBS["server/Services/MapBuilder"] = { LAND = { edge = V.new(0, 0, 0) }, HALF = 70 }
	w.STUBS["shared/Models"] = { rock = function(def)
		local part = H.Instance.new("Part")
		part.Name = "Rock"
		part:SetAttribute("Radius", 3)
		part:SetAttribute("Height", 4)
		return part
	end }
	return w.require("server/Services/MapService"), w
end

-- La misma roca vista por otra referencia (lo que queda cuando el recolector suelta la primera).
local function otherView(rock)
	local twin = H.Instance.new("Part", rock.Parent)
	twin.Position = rock.Position
	for name, value in rock:GetAttributes() do
		twin:SetAttribute(name, value)
	end
	twin:AddTag("Rock")
	return twin
end

H.case("Una perla se reconoce aunque se haya soltado su ficha", function()
	local map, w = realMap()
	local folder = H.Instance.new("Folder", w.workspace)
	local field = w.require("shared/Config/Fields")[3]
	local pearl, place = map.spawnRock(field, V.new(0, 5, 0), folder, { def = PEARL, temp = true, stats = function() return 60, 80 end })
	place()
	H.eq(map.defOf(pearl).id, "Perla", "recién puesta")
	local def = map.defOf(otherView(pearl))
	H.truthy(def, "ficha de la perla tras soltarla")
	H.eq(def.id, "Perla")
	H.eq(def.color, "blanco", "conserva su color")
end)

H.case("Los minerales de zona siguen saliendo de su zona", function()
	local map, w = realMap()
	local folder = H.Instance.new("Folder", w.workspace)
	local Fields = w.require("shared/Config/Fields")
	for id, field in Fields do
		for _, ore in field.rocks do
			local variant = table.clone(ore)
			variant.glow = true -- la roca cargada de la zona 12 es una copia del mineral normal
			local rock, place = map.spawnRock(field, V.new(0, 5, 0), folder, { def = variant, temp = true })
			place()
			H.eq(map.defOf(otherView(rock)), ore, "zona " .. id .. " " .. ore.id)
		end
	end
end)

H.case("El último golpe rompe la piedra y la paga aunque no haya ficha", function()
	local w = H.server({})
	local player, data = w.join({ userId = 9001, position = V.new(0, 5, 0) })
	w.STUBS["server/Services/MapService"].defOf = function() return nil end
	local rock = w.rock(player, { field = 3, hp = 17, value = 80 })
	rock:SetAttribute("RockId", "Perla")
	rock:SetAttribute("Temp", true)
	rock.Color = "blanco"
	local from = H.mark()
	local def, value = w.GS.damageRock(rock, 20, player)
	H.truthy(def, "la rompe")
	H.eq(def.id, "Perla")
	H.eq(value, 80)
	H.eq(#H.sent("RockBroken", nil, from), 1, "avisa a los clientes")
	local gone = false
	for _, call in w.calls do
		gone = gone or call.name == "respawnLater"
	end
	H.truthy(gone, "la piedra se quita del mapa")
	w.GS.collect(player, data, rock, def, value)
	H.truthy(data.backpackCount > 0, "entra en la mochila")
end)

H.finish("Perlas")
