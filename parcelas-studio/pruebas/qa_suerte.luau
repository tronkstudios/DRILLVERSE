-- El Prisma de la Suerte (Bloque de la Suerte) en la última roca de una capa: el suelo se rompe con él encima.
-- LuckyService, GameService y MinaNiveles de verdad; la cueva y las rocas, de mentira.
local V = H.Vector3
local PASO, CAPAS = 12, 6

local function piece(parent, name, class)
	local p = H.Instance.new(class or "Part")
	p.Name = name
	p.Transparency, p.CanCollide, p.CanQuery = 0, true, true
	p.Parent = parent
	return p
end

local function game()
	local w, field, Minas
	local G = {}
	local map = {
		sellPoints = {}, shops = {}, chests = {}, plots = {}, water = {}, fields = {},
		updateRockLabel = function() end, rescueCFrame = function() return H.CFrame.new(0, 5, 0) end,
		defOf = function() return field.rocks[1] end,
		fieldAt = function() return if G.fuera then nil else field.id end,
		respawnLater = function(rock) if Minas.has(rock) then Minas.broken(rock) end end,
	}
	map.spawnRock = function(f, at, parent)
		local rock = piece(nil, "Rock")
		rock.Position = at
		for k, v in { FieldId = f.id, RockId = f.rocks[1].id, HP = 2, MaxHP = 2, Value = 1, SpawnPos = at, Radius = 5.3, Height = 9 } do rock:SetAttribute(k, v) end
		return rock, function() rock.Parent = parent rock:AddTag("Rock") end
	end
	w = H.server({ realMissions = true, extraStubs = { ["server/Services/MapService"] = map } })
	Minas = w.require("server/Services/MinaNiveles")
	field = w.Fields[1]
	local model = piece(w.workspace, field.name, "Model")
	local folder = piece(model, "Rocks", "Folder")
	local list = {}
	for i = 1, 30 do
		table.insert(list, string.format("%.1f,%.1f", field.center.X + (i - 1) % 6 * 14 - 35, field.center.Z + math.floor((i - 1) / 6) * 14 - 28))
	end
	folder:SetAttribute("Sitios", table.concat(list, ";"))
	map.fields[1] = model
	local cave = piece(piece(piece(w.workspace, "Map", "Folder"), "Cuevas", "Model"), "Cueva_1", "Model")
	cave:SetAttribute("Suelo1", field.center.Y)
	cave:SetAttribute("Paso", PASO)
	for n = 1, CAPAS do
		local layer = piece(cave, "Capa_" .. n, "Model")
		layer:SetAttribute("Capa", n)
		piece(piece(layer, "Suelo", "Model"), "Losa")
	end
	local player, data = w.join({ userId = 5, position = field.center + V.new(0, 3, 0) })
	data.drill, data.zones = 1, 1
	Minas.start(map)
	local Lucky = w.require("server/Services/LuckyService")
	local reveal = H.Instance.new("RemoteEvent") -- en el juego lo crea VeinService
	reveal.Name = "Reveal"
	reveal.Parent = w.service("ReplicatedStorage"):FindFirstChild("Remotes")
	local tirada = 1
	Lucky.rng = { NextNumber = function() return tirada end }
	G.w, G.player, G.data, G.folder, G.model, G.Lucky, G.Minas, G.floor = w, player, data, folder, model, Lucky, Minas, field.center.Y
	function G.block() return Lucky.blockOf(player) end
	function G.hit(rock, times)
		for _ = 1, times or 1 do
			w.moveTo(player, rock.Position + V.new(3, 0, 0))
			data.backpackCount, data.backpack = 0, {}
			w.remotes.Drill.OnServerEvent:Fire(player, rock, false)
			H.run(0.5)
		end
	end
	function G.row()
		local rows = {}
		for _, rock in folder:GetChildren() do if rock:HasTag("Rock") then table.insert(rows, rock) end end
		return rows
	end
	-- Pica la capa entera; el Prisma sale de la última roca. No espera a que se rompa el suelo.
	function G.layer(prize)
		local rows = G.row()
		for i, rock in rows do
			tirada = if prize and i == #rows then 0 else 1
			while rock.Parent and rock:HasTag("Rock") do
				w.moveTo(player, rock.Position + V.new(3, 0, 0))
				data.backpackCount, data.backpack = 0, {}
				w.remotes.Drill.OnServerEvent:Fire(player, rock, false)
				if rock.Parent then H.run(0.5) end
			end
		end
		tirada = 1
	end
	return G
end

local function prizes(player, from)
	local n = 0
	for _, args in H.sent("Reveal", player, from) do if args[1].kind == "lucky" then n += 1 end end
	return n
end

H.case("sale en la última roca, baja con el suelo con la vida que le queda y se abre una sola vez", function()
	local G = game()
	G.layer(true)
	local old = G.block()
	H.truthy(old, "ha salido") H.near(old:GetAttribute("SpawnPos").Y, G.floor, 1e-6, "en el suelo de arriba")
	local whole = old:GetAttribute("HP")
	G.hit(old)
	local left = old:GetAttribute("HP")
	H.truthy(left < whole and left > 0, "un golpe antes de que se rompa el suelo")
	H.run(3)
	local new = G.block()
	H.truthy(new and new ~= old and old.Parent == nil, "ahora es otra pieza")
	H.eq(G.model:GetAttribute("Nivel"), 2, "capa")
	H.near(new:GetAttribute("SpawnPos").Y, G.floor - PASO, 1e-6, "en el suelo de abajo")
	H.near(new.Position.Y - new.Size.Y / 2, G.floor - PASO, 1e-6, "ni flota ni se hunde")
	H.eq(new:GetAttribute("HP"), left, "vida") H.eq(new:GetAttribute("OwnerId"), G.player.UserId, "sigue siendo suyo")
	local rows = G.row()
	H.eq(#rows, G.model:GetAttribute("Total"), "la fila sale entera")
	for _, rock in rows do
		local d = (rock:GetAttribute("SpawnPos") - new:GetAttribute("SpawnPos")).Magnitude
		H.truthy(d > rock:GetAttribute("Radius") + new:GetAttribute("Radius"), "sin roca encima: a " .. d)
	end
	-- El cliente aún puede mandar un golpe a la pieza de antes.
	local from = H.mark()
	G.hit(old)
	H.eq(G.block(), new, "un golpe a la de antes no hace nada") H.eq(new:GetAttribute("HP"), left, "ni gasta la nueva")
	local n = 0
	while G.block() and n < 400 do G.hit(new) n += 1 end
	H.run(1)
	H.eq(prizes(G.player, from), 1, "un premio") H.eq(G.data.lucky.opened, 1, "abierto una vez")
	H.eq(new.Parent, nil, "ya no está")
end)

H.case("en la capa del fondo se queda donde está y la fila nueva no le sale encima", function()
	local G = game()
	for _ = 1, CAPAS - 1 do G.layer(false) H.run(3) end
	H.eq(G.model:GetAttribute("Nivel"), CAPAS, "fondo")
	G.layer(true)
	local block = G.block()
	H.run(3)
	H.eq(G.block(), block, "la misma pieza") H.eq(#G.row(), G.model:GetAttribute("Total"), "fila entera")
	for _, rock in G.row() do H.truthy((rock.Position - block.Position).Magnitude > 7, "sin roca encima") end
end)

H.case("si la mina se queda vacía y vuelve a la capa 1, sube con el suelo", function()
	local G = game()
	G.layer(true)
	H.run(3)
	H.near(G.block():GetAttribute("SpawnPos").Y, G.floor - PASO, 1e-6, "abajo")
	G.fuera = true
	G.w.moveTo(G.player, V.new(5000, 3, 5000))
	H.run(G.w.require("shared/Config/Niveles").VACIA + 6)
	H.eq(G.model:GetAttribute("Nivel"), 1, "capa 1")
	H.truthy(G.block(), "sigue vivo") H.near(G.block():GetAttribute("SpawnPos").Y, G.floor, 1e-6, "arriba")
end)

H.case("quien se va con el suelo crujiendo lo guarda para la próxima vez, sin dejar piezas sueltas", function()
	local G = game()
	G.layer(true)
	H.truthy(G.block(), "ha salido")
	G.Lucky.release(G.player)
	H.eq(G.data.lucky.waiting, 1, "apuntado")
	H.run(3)
	local loose = 0
	for _, rock in G.w.workspace:FindFirstChild("BloquesSuerte"):GetChildren() do loose += 1 end
	H.eq(loose, 0, "nada en el mapa")
	G.layer(false)
	H.truthy(G.block(), "vuelve a salir en la siguiente roca") H.eq(G.data.lucky.waiting, 0, "gastado")
end)

H.finish("Prisma en la última roca")
