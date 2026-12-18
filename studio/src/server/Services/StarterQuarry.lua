-- Cantera de bienvenida: unas rocas fáciles de la Pradera Pedrusca junto a la aparición, en la
-- plaza, camino de la tienda de taladros. El primer bucle (romper 5 rocas, vender, comprar el
-- Taladro de mano) se puede hacer sin cruzar el mapa (la bóveda: "Long walk to the first pad"
-- es el fallo típico de los simuladores). Cuentan como rocas de la zona 1 para misiones y
-- encargos. Vuelven a salir enseguida y en su sitio, así que nunca se agotan con 8 jugadores.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fields = require(ReplicatedStorage:WaitForChild("Shared").Config.Fields)
local MapService = require(script.Parent.MapService)

local V = Vector3.new
local StarterQuarry = {}

StarterQuarry.ENABLED = true
StarterQuarry.FIELD = 1
StarterQuarry.RESPAWN = 3 -- segundos
-- Al borde del camino entre Bujía y la tienda de taladros (suelo de la plaza a Y = 2).
StarterQuarry.SPOTS = { V(-30, 2, 26), V(-41, 2, 18), V(-45, 2, 32), V(-34, 2, 41), V(-24, 2, 37), V(-52, 2, 44) }
-- Qué sale: sobre todo piedra y arcilla, a veces carbón y, muy de vez en cuando, cobre (sorpresa).
StarterQuarry.POOL = { Piedra = 55, Arcilla = 27, ["Carbón"] = 12, Cobre = 6 }

StarterQuarry.CLEAR = 6 -- studs: no reaparece encima de alguien (se quedaba atrapado dentro)

local folder
local slots = {}
local rng = Random.new()

local function pick(field)
	local total = 0
	for _, weight in StarterQuarry.POOL do
		total += weight
	end
	local roll = rng:NextNumber(0, total)
	local chosen
	for id, weight in StarterQuarry.POOL do
		roll -= weight
		chosen = id
		if roll <= 0 then
			break
		end
	end
	for _, def in field.rocks do
		if def.id == chosen then
			return def
		end
	end
	return field.rocks[1]
end

local function occupied(spot)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and ((root.Position - spot) * Vector3.new(1, 0, 1)).Magnitude < StarterQuarry.CLEAR then
			return true
		end
	end
	return false
end

local function spawnAt(index)
	if not folder or not folder.Parent then
		return
	end
	local field = Fields[StarterQuarry.FIELD]
	local ok, err = pcall(function()
		-- temp: MapService no la repone al romperse; la repone esta cantera en el mismo sitio.
		local rock, place = MapService.spawnRock(field, StarterQuarry.SPOTS[index], folder, { def = pick(field), temp = true })
		rock:SetAttribute("Starter", true)
		slots[rock] = index
		place()
	end)
	if not ok then
		warn("[StarterQuarry]", err)
	end
end

function StarterQuarry.start()
	if (folder and folder.Parent) or not StarterQuarry.ENABLED or not Fields[StarterQuarry.FIELD] then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "CanteraBienvenida"
	folder.Parent = Workspace
	-- La carpeta sigue viva después de destruir la roca, incluso con señales diferidas.
	local owner = folder
	owner.ChildRemoved:Connect(function(rock)
		local index = slots[rock]
		slots[rock] = nil
		if index then
			local function respawn()
				if folder ~= owner or not owner.Parent then
					return
				end
				if occupied(StarterQuarry.SPOTS[index]) then
					task.delay(0.5, respawn) -- espera a que se aparte
				else
					spawnAt(index)
				end
			end
			task.delay(StarterQuarry.RESPAWN, respawn)
		end
	end)
	for i in StarterQuarry.SPOTS do
		spawnAt(i)
	end
end

return StarterQuarry
