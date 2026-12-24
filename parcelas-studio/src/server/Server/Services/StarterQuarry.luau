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
local Decor = require(script.Parent.StarterQuarryDecor)

local V = Vector3.new
local StarterQuarry = {}

-- Seis piedras a ambos lados de la llegada. El centro lleva directamente a
-- los puestos. Las dos primeras siempre son piedra de la primera zona.
local plaza = require(ReplicatedStorage:WaitForChild("Shared").Config.Parcelas).ON
StarterQuarry.ENABLED = true
StarterQuarry.FIELD = 1
StarterQuarry.RESPAWN = 3 -- segundos
-- Dentro del recinto de StarterQuarryDecor (suelo de la plaza a Y = 2). La primera es la más cercana
-- a la aparición y lleva el aro dorado; ninguna queda junto a farolas, bancos ni muros.
StarterQuarry.SPOTS = if plaza then {
	V(-5.4,2.1,76.8),V(5.4,2.1,76.8),
	V(-10.6,2.04,81.72),V(10.6,2.04,81.72),
	V(-12.2,2.04,88.6),V(12.2,2.04,88.6),
} else { V(-34, 2, 40), V(-36, 2, 24), V(-46, 2, 20), V(-46, 2, 34), V(-54, 2, 44), V(-55, 2, 27) }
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
		local rock, place = MapService.spawnRock(field, StarterQuarry.SPOTS[index], folder, {
			def = if plaza then field.rocks[if index<=4 then 1 else 2] else pick(field),
			temp = true,
			scale = if plaza then .89 else nil,
		})
		rock:SetAttribute("Starter", true)
		if plaza then
			rock:SetAttribute("Bienvenida",index)
			require(ReplicatedStorage.Shared.MineralLooks).seam(rock,rock:GetAttribute("RockId"))
		end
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
	-- Con los mapas de la región 1 horneados, estas rocas están en la llegada a la Pradera
	-- (BosqueBuilder.QUARRY) y no hay plaza que decorar.
	local map = Workspace:FindFirstChild("Map")
	local bosque = map and map:FindFirstChild("Bosque")
	if bosque and not plaza then
		StarterQuarry.SPOTS = require(script.Parent.BosqueBuilder).QUARRY
	end
	-- El recinto de cubos (suelo, muro, cartel, caminos a VENDER y TALADROS). Si fallara, la
	-- cantera sigue funcionando sin decorado.
	local ok, err = true, nil
	if not bosque and not plaza then
		ok, err = pcall(Decor.build)
	end
	if not ok then
		warn("[StarterQuarry] decorado:", err)
	end
	-- Farolas y carteles hacia las dos primeras zonas, y la aparición mirando a la primera roca.
	local Senderos = require(script.Parent.MapSenderos)
	ok, err = pcall(function()
		if bosque or plaza then
			return
		end
		Senderos.build()
		Senderos.orientSpawn(Decor.FIRST_SPOT)
	end)
	if not ok then
		warn("[StarterQuarry] senderos:", err)
	end
	-- VENDER en verde y TALADROS en naranja, con emblemas, banderines, nieve y vagonetas.
	if not bosque and not plaza then
		ok, err = pcall(require(script.Parent.PuestosDecor).build)
	end
	if not ok then
		warn("[StarterQuarry] puestos:", err)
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
