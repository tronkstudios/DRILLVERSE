-- Comprobación del Bosque Pedrusco en Play (docs/regiones/PRUEBAS_BOSQUE.md).
-- Ejecutar con execute_luau en el modelo Server, con un jugador dentro. Solo lee; no cambia nada.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local services = game:GetService("ServerScriptService").Server.Services
local MapService = require(services.MapService)

local fails, notes = {}, {}
local function check(ok, text)
	if not ok then
		table.insert(fails, text)
	end
end

local bosque = workspace.Map:FindFirstChild("Bosque")
check(bosque ~= nil, "no hay Workspace.Map.Bosque")
if not bosque then
	return "FALLA: " .. table.concat(fails, "; ")
end
local origin, half = bosque:GetAttribute("Origin"), bosque:GetAttribute("Half")
local function inside(p)
	return math.abs(p.X - origin.X) <= half and math.abs(p.Z - origin.Z) <= half
end

-- Aparición y rescate en el campamento.
check(MapService.bosque == bosque, "MapService no ha enlazado el bosque")
check(inside(MapService.spawnCFrame.Position), "spawnCFrame fuera del bosque: " .. tostring(MapService.spawnCFrame.Position))

-- Mostradores: los del bosque ganan; Don Bellota vende en la región 1.
for _, key in { "Drills", "Miners" } do
	local part = MapService.shops[key]
	check(part and part:IsDescendantOf(bosque), "la tienda " .. key .. " no es la del campamento")
end
local bellota = MapService.sellers[1]
check(bellota and bellota:IsDescendantOf(bosque) and bellota:GetAttribute("Bellota") == true, "Don Bellota no es el vendedor de la región 1")

-- Bocas de las minas 2 a 4 (la 1 y la 2 son cuevas; la 2 lleva barrera hasta abrirla), cada una con su aviso y su salida en la zona.
local bocas = CollectionService:GetTagged("BocaMina")
check(#bocas == 3, "bocas con etiqueta BocaMina: " .. #bocas .. " (esperaba 3)")
check(MapService.mouths[1] ~= nil and typeof(MapService.mouths[1]:GetAttribute("Salida")) == "CFrame", "falta la boca de la cueva de la mina 1")
-- La Pradera abierta es la zona 1: sus rocas, su cueva y sus huecos.
local Zonas = require(game:GetService("ReplicatedStorage").Shared.Zonas)
for id, minimo in { 70, 45 } do
	local zona = MapService.fields[id]
	check(zona and zona:IsDescendantOf(bosque), "la zona " .. id .. " no es la del bosque")
	if zona then
		local rocas = zona.Rocks:GetChildren()
		check(#rocas >= minimo, "rocas en la zona " .. id .. ": " .. #rocas .. " (esperaba " .. minimo .. " o más)")
		for _, roca in rocas do
			local en = Zonas.at(roca:GetAttribute("SpawnPos") or roca.Position)
			check(en == id, "roca de la zona " .. id .. " fuera de ella: " .. tostring(roca.Position))
		end
	end
end
check(Zonas.at(MapService.spawnCFrame.Position) == nil, "el campamento cuenta como zona 1")
for _, boca in bocas do
	check(boca:FindFirstChildOfClass("ProximityPrompt") ~= nil, "boca sin aviso: " .. boca:GetFullName())
	check(typeof(boca:GetAttribute("Salida")) == "CFrame", "boca sin CFrame de Salida: " .. boca:GetFullName())
end
local salidas = 0
for _, d in bosque:GetDescendants() do
	if d.Name == "Salida" and d:IsA("BasePart") and d:FindFirstChildOfClass("ProximityPrompt") then
		salidas += 1
	end
end
check(salidas == 2, "salidas con aviso en las zonas: " .. salidas .. " (esperaba 2)")

-- Caja Fuerte.
local caja
for _, d in bosque:GetDescendants() do
	if d:IsA("BasePart") and d:GetAttribute("CajaFuerte") then
		caja = d
	end
end
check(caja and caja:FindFirstChildOfClass("ProximityPrompt"), "falta la puerta de la Caja Fuerte con su aviso")

-- PvE y Brainbots.
check(#CollectionService:GetTagged("PveCamp") == 4, "PveCamp: " .. #CollectionService:GetTagged("PveCamp") .. " (esperaba 4)")
check(#CollectionService:GetTagged("PveSafeSpawn") >= 1, "falta PveSafeSpawn")
check(#CollectionService:GetTagged("BrainbotTaller") >= 1, "falta BrainbotTaller")

-- Jugadores: dentro del bosque al aparecer.
for _, player in Players:GetPlayers() do
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		table.insert(notes, string.format("%s en %s (%s)", player.Name, tostring(root.Position), inside(root.Position) and "bosque" or "fuera"))
	end
end

local parts = 0
for _, d in bosque:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
table.insert(notes, "piezas del bosque en el servidor: " .. parts)

local head = if #fails == 0 then "OK" else "FALLA (" .. #fails .. "): " .. table.concat(fails, "; ")
return head .. "\n" .. table.concat(notes, "\n")
