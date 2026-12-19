-- Comprobación de los mapas de la región 1 en Play (docs/regiones/PRUEBAS_BOSQUE.md).
-- Ejecutar con execute_luau en el modelo Server, con un jugador dentro. Solo lee; no cambia nada.
-- Mira el mundo, no los módulos: execute_luau recibe su propia copia de MapService, sin enlazar.
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Mapas = require(Shared.Config.Mapas)
local Zonas = require(Shared.Zonas)

local fails, notes = {}, {}
local function check(ok, text)
	if not ok then
		table.insert(fails, text)
	end
end

local map = workspace.Map
local bosque = map:FindFirstChild("Bosque")
if not bosque then
	return "FALLA: no hay Workspace.Map.Bosque"
end
check(map:FindFirstChild("Plaza") == nil, "sigue la plaza antigua: hay dos hubs")

-- El campamento: aparición, tiendas, Don Bellota, Caja Fuerte y ninguna roca.
local function whereIs(part)
	local at = part and Mapas.at(part.Position)
	return at and at.id
end
local spawn = bosque:FindFirstChild("AparicionBosque", true)
check(whereIs(spawn) == "hub", "la aparición no está en el campamento")
local shops, vault, stalls = {}, nil, {}
for _, d in bosque:GetDescendants() do
	if d:IsA("BasePart") then
		local shop = d:GetAttribute("Shop")
		if shop == "Sell" then
			stalls[whereIs(d) or "?"] = d
		elseif shop then
			shops[shop] = whereIs(d)
		end
		vault = if d:GetAttribute("CajaFuerte") then d else vault
	end
end
check(shops.Drills == "hub" and shops.Miners == "hub", "faltan tiendas en el campamento")
check(vault and whereIs(vault) == "hub" and vault:FindFirstChildOfClass("ProximityPrompt"), "falta la Caja Fuerte con su aviso")
for _, id in { "hub", 1, 2, 3, 4 } do
	check(stalls[id], "sin puesto de VENDER en " .. tostring(id))
end

-- Puertas de viaje y llegadas.
local doors, arrivals = {}, {}
for _, door in CollectionService:GetTagged("PuertaViaje") do
	local id = door:GetAttribute("Zona")
	doors[tostring(whereIs(door)) .. ">" .. tostring(id)] = true
	check(door:FindFirstChildOfClass("ProximityPrompt"), "puerta sin aviso: " .. door:GetFullName())
end
for _, d in bosque:GetDescendants() do
	if d.Name == "Llegada" and d:IsA("BasePart") then
		arrivals[d:GetAttribute("Mapa")] = whereIs(d)
	end
end
for id = 1, 4 do
	check(doors["hub>" .. id] and doors[id .. ">hub"], "falta la ida o la vuelta de la zona " .. id)
end
check(doors["2>salvaje"] and doors["salvaje>hub"], "falta la ida o la vuelta del Bosque Salvaje")
for _, id in { 1, 2, 3, 4, "salvaje" } do
	check(arrivals[id] == id, "falta la llegada de " .. tostring(id))
end

-- Rocas: cada una en su zona, ninguna en el campamento, y algunas dentro de cada mina.
for id, least in { 70, 60, 60, 60 } do
	local model = bosque:FindFirstChild("Mapa" .. id)
	local rocks = model and model:FindFirstChild("Rocks", true)
	local list = rocks and rocks:GetChildren() or {}
	check(#list >= least, string.format("zona %d: %d rocas (esperaba %d)", id, #list, least))
	local inside = 0
	for _, rock in list do
		check(Zonas.at(rock.Position) == id, "roca fuera de la zona " .. id .. ": " .. tostring(rock.Position))
		inside += if Zonas.inMine(id, rock.Position) then 1 else 0
	end
	check(inside >= 25, string.format("zona %d: solo %d rocas en sus minas", id, inside))
	check(#Zonas.mines(require(Shared.Config.Fields)[id]) == 3, "la zona " .. id .. " no tiene tres minas")
end
for _, rock in CollectionService:GetTagged("Rock") do
	if rock:IsDescendantOf(workspace) and whereIs(rock) == "hub" then
		check(false, "hay una roca en el campamento: " .. rock:GetFullName())
	end
end

-- PvE y Brainbots, en el Bosque Salvaje.
check(#CollectionService:GetTagged("PveCamp") == 4, "PveCamp: " .. #CollectionService:GetTagged("PveCamp") .. " (esperaba 4)")
for _, tag in { "PveSafeSpawn", "BrainbotTaller" } do
	local part = CollectionService:GetTagged(tag)[1]
	check(part and whereIs(part) == "salvaje", "falta " .. tag .. " en el Bosque Salvaje")
end

-- Cada jugador carga solo el relieve de su mapa.
for _, player in game:GetService("Players"):GetPlayers() do
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local here = root and whereIs(root)
	local kept = {}
	for _, model in CollectionService:GetTagged("RelieveMapa") do
		if table.find(model:GetPersistentPlayers(), player) then
			kept[tostring(model:GetAttribute("Mapa"))] = true
		end
	end
	local names = {}
	for id in kept do
		table.insert(names, id)
	end
	if here then
		check(#names == 1 and names[1] == tostring(here), player.Name .. " está en " .. tostring(here) .. " y carga: " .. table.concat(names, ", "))
	end
	table.insert(notes, player.Name .. " en " .. tostring(here) .. ", relieve cargado: " .. table.concat(names, ", "))
end

local function parts(model)
	local n = 0
	for _, d in model:GetDescendants() do
		n += if d:IsA("BasePart") then 1 else 0
	end
	return n
end
table.insert(notes, "piezas de los mapas en el servidor: " .. parts(bosque))
return (if #fails == 0 then "OK" else "FALLA (" .. #fails .. "): " .. table.concat(fails, "; ")) .. "\n" .. table.concat(notes, "\n")
