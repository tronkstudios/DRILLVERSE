-- MapService del mundo abierto. Mismo interfaz que el del juego principal (lo usan
-- GameService, MinerService, CombatService, MechanicsService...), pero el mapa es el de
-- WorldBuilder y las rocas salen al azar alrededor de los jugadores (más las vetas de
-- las cuevas de jefe y de las islas del cielo).
--   Cada veta es de una zona del juego principal (FieldId): hay que tenerla abierta para
--   picarla, y vale World.REWARD_MULT veces más.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared.Config.World)
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Layout = require(Shared.World.WorldLayout)
local WorldBuilder = require(script.Parent.WorldBuilder)

local V, RGB = Vector3.new, Color3.fromRGB

local MapService = {}
MapService.VERSION = World.VERSION
MapService.PLOT_SIZE = 48
MapService.PLOT_FLOOR = 0.6
MapService.spawnCFrame = CFrame.lookAt(World.CAMP.spawn + V(0, 4, 0), World.CAMP.center + V(0, 4, 0))
MapService.shops = {}
MapService.sellPoints = {}
MapService.sellPad = nil
MapService.water = {}      -- aquí el agua no devuelve a nadie: el río se cruza nadando
MapService.plots = {}      -- sin minas privadas en el mundo abierto
MapService.boards = {}
MapService.fields = {}     -- [id] = carpeta con su carpeta Rocks (las vetas de esa zona)
MapService.chests = {}
MapService.veins = {}      -- { position, fieldId, region }

local defs = setmetatable({}, { __mode = "k" })
local veinOf = setmetatable({}, { __mode = "k" }) -- [roca] = veta
local VEIN_REACH = 55 -- a esta distancia de una veta cuentas como "en su zona" (robots)
local wild = {}       -- [roca suelta] = id de su bioma
local WILD_REACH = 44 -- lo mismo para una roca suelta
local NO_ROCKS = { riverbed = true, swampbed = true, lagoonbed = true, lavabed = true, dirt = true, dirt2 = true, stone = true, stone2 = true }

------------------------------------------------------------------ SUELO
-- y (opcional): altura actual; por el cielo devuelve el suelo de la isla de debajo.
function MapService.groundAt(x, z, y)
	return WorldBuilder.heightAt(x, z, y)
end

function MapService.rescueCFrame(_position)
	return MapService.spawnCFrame
end

------------------------------------------------------------------ ROCAS (igual que el principal)
function MapService.pickRock(field)
	local total = 0
	for _, rock in field.rocks do
		total += rock.weight
	end
	local roll = math.random() * total
	for _, rock in field.rocks do
		roll -= rock.weight
		if roll <= 0 then
			return rock
		end
	end
	return field.rocks[1]
end

function MapService.updateRockLabel(rock)
	local gui = rock:FindFirstChild("Health")
	if not gui then
		return
	end
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	local ice = rock:GetAttribute("Ice") or 0
	gui.Bar.Fill.Size = UDim2.fromScale(math.clamp(ice > 0 and 1 or hp / maxHp, 0, 1), 1)
	gui.Bar.Fill.BackgroundColor3 = ice > 0 and RGB(120, 210, 255) or RGB(84, 214, 104)
	gui.Bar.Text.Text = ice > 0 and "Hielo  " .. NumberFormat(math.ceil(ice)) or string.format("%s  %s", rock:GetAttribute("RockId"), NumberFormat(math.ceil(hp)))
end

local function healthBar(rock)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Health"
	gui.Size = UDim2.fromOffset(130, 24)
	gui.StudsOffset = V(0, rock:GetAttribute("Height") - rock.Size.Y / 2 + 1.4, 0)
	gui.MaxDistance = 34
	gui.Parent = rock
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = RGB(38, 32, 50)
	bar.BorderSizePixel = 0
	bar.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = bar
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = RGB(84, 214, 104)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.2
	text.ZIndex = 2
	text.Parent = bar
end

-- Igual que en el principal; además las rocas del mundo valen REWARD_MULT veces más.
function MapService.spawnRock(field, position, folder, opts)
	opts = opts or {}
	local def = opts.def or MapService.pickRock(field)
	local mult = opts.mult or World.REWARD_MULT
	local hp, value = def.hp, def.value * mult
	if opts.stats then
		hp, value = opts.stats(def)
	end
	local rock = Models.rock(def, field.id, position, opts.scale)
	defs[rock] = def
	rock:SetAttribute("FieldId", field.id)
	rock:SetAttribute("RockId", def.id)
	rock:SetAttribute("MaxHP", hp)
	rock:SetAttribute("HP", hp)
	rock:SetAttribute("Value", value)
	rock:SetAttribute("SpawnPos", position)
	rock:SetAttribute("Temp", opts.temp)
	rock:SetAttribute("World", true)
	rock:SetAttribute("Mult", mult)
	healthBar(rock)
	MapService.updateRockLabel(rock)
	return rock, function()
		rock.Parent = folder
		CollectionService:AddTag(rock, "Rock")
	end
end

function MapService.defOf(rock)
	if not defs[rock] then
		for _, def in Fields[rock:GetAttribute("FieldId")].rocks do
			if def.id == rock:GetAttribute("RockId") then
				defs[rock] = def
			end
		end
	end
	return defs[rock]
end

function MapService.respawnLater(rock)
	if rock:GetAttribute("Planet") then -- bloque de planeta: no reaparece, lo lleva SpaceService
		if MapService.onPlanetBlock then
			MapService.onPlanetBlock(rock)
		else
			rock:Destroy()
		end
		return
	end
	local field = Fields[rock:GetAttribute("FieldId")]
	local position = rock:GetAttribute("SpawnPos")
	local folder, temp = rock.Parent, rock:GetAttribute("Temp")
	local vein = veinOf[rock]
	local mult = rock:GetAttribute("Mult")
	local regionId = wild[rock]
	wild[rock] = nil
	rock:Destroy()
	if temp then
		return
	end
	if regionId then -- las sueltas no vuelven: el mundo pone otras al azar cerca de quien pasa
		return
	end
	task.delay(World.ROCK_RESPAWN, function()
		if folder and folder.Parent then
			local new, place = MapService.spawnRock(field, position, folder, { mult = mult })
			veinOf[new] = vein
			place()
			if MapService.onRespawn then
				MapService.onRespawn(field, new)
			end
		end
	end)
end

-- Zona (del juego principal) de la veta más cercana, si estás cerca de una. La usan los
-- robots para saber qué rocas picar. Nunca devuelve nada en el campamento.
function MapService.fieldAt(position)
	if Layout.inCamp(position) then
		return nil
	end
	local best, bestDistance = nil, VEIN_REACH
	for _, vein in MapService.veins do
		local d = (Vector3.new(position.X, vein.position.Y, position.Z) - vein.position).Magnitude
		if d < bestDistance and math.abs(position.Y - vein.position.Y) < 40 then
			best, bestDistance = vein.fieldId, d
		end
	end
	if not best then
		bestDistance = WILD_REACH
		for rock in wild do
			if rock.Parent then
				local d = (rock.Position - position).Magnitude
				if d < bestDistance then
					best, bestDistance = rock:GetAttribute("FieldId"), d
				end
			end
		end
	end
	return best
end

------------------------------------------------------------------ MONTAJE
function MapService.build()
	return WorldBuilder.build()
end

local function fieldFolder(fieldId)
	local folder = MapService.fields[fieldId]
	if not folder then
		folder = Instance.new("Model")
		folder.Name = "Vetas " .. Fields[fieldId].name
		folder:SetAttribute("FieldId", fieldId)
		local rocks = Instance.new("Folder")
		rocks.Name = "Rocks"
		rocks.Parent = folder
		folder.Parent = workspace.Map
		MapService.fields[fieldId] = folder
	end
	return folder
end

-- Rocas de una veta: en corro, en casillas de la rejilla y sin pisarse.
local function fillVein(vein)
	local field = Fields[vein.fieldId]
	local folder = fieldFolder(vein.fieldId).Rocks
	for i = 1, World.VEIN_ROCKS do
		local angle = (i / World.VEIN_ROCKS) * math.pi * 2 + vein.position.X
		local r = 6 + (i % 2) * 4
		local x = math.floor((vein.position.X + math.cos(angle) * r) / 4) * 4 + 2
		local z = math.floor((vein.position.Z + math.sin(angle) * r) / 4) * 4 + 2
		local y = vein.inside and vein.position.Y or MapService.groundAt(x, z)
		local rock, place = MapService.spawnRock(field, V(x, y, z), folder, nil)
		veinOf[rock] = vein
		place()
	end
end

-- Sitio libre al azar cerca de un punto: llano, sin agua ni lava, fuera de las zonas de
-- extracción y sin nada encima (árboles, cuevas, otras rocas).
local function wildSpot(around)
	local g = WorldBuilder.grid()
	for _ = 1, 14 do
		local angle = math.random() * math.pi * 2
		local reach = 26 + math.random() * (World.ROCKS_RANGE - 26)
		local x = math.floor((around.X + math.cos(angle) * reach) / 4) * 4 + 2
		local z = math.floor((around.Z + math.sin(angle) * reach) / 4) * 4 + 2
		if x > World.X0 + 30 and x < World.X1 - 30 and z > World.Z0 + 30 and z < World.Z1 - 30 then
			local h, kind = g:at(x, z)
			if not NO_ROCKS[kind] and g:isFlat(x, z, 4) and not Layout.extractAt(V(x, h, z), 10) and not Layout.inYard(x, z, 10)
				and #workspace:GetPartBoundsInBox(CFrame.new(x, h + 3.5, z), V(9, 6, 9)) == 0 then
				return V(x, h, z)
			end
		end
	end
	return nil
end

-- Roca suelta de una de las zonas del bioma en el que cae, cerca de un punto.
function MapService.spawnWild(around)
	local position = wildSpot(around)
	if not position then
		return nil
	end
	local regionId = Layout.regionAt(position.X, position.Z)
	local fields = World.Regions[regionId].fields
	local field = Fields[fields[math.random(1, #fields)]]
	local rock, place = MapService.spawnRock(field, position, fieldFolder(field.id).Rocks)
	wild[rock] = regionId
	place()
	return rock
end

-- Mantiene rocas alrededor de cada jugador que va por el suelo y quita las que ya no
-- tienen a nadie cerca. Se llama cada poco.
local function stepWild()
	local spots = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root.Position.Y < World.Sky.CLOUD_BOTTOM and root.Position.Z > World.Z0 then
			table.insert(spots, { position = root.Position, count = 0 })
		end
	end
	for rock in wild do
		if not rock.Parent then
			wild[rock] = nil
			continue
		end
		local nearest = math.huge
		for _, s in spots do
			local d = (rock.Position - s.position).Magnitude
			nearest = math.min(nearest, d)
			if d < World.ROCKS_RANGE then
				s.count += 1
			end
		end
		if nearest > World.ROCKS_FORGET and rock:GetAttribute("HP") == rock:GetAttribute("MaxHP") then
			wild[rock] = nil
			rock:Destroy()
		end
	end
	local total = 0
	for _ in wild do
		total += 1
	end
	for _, s in spots do
		for _ = 1, math.min(3, World.ROCKS_AROUND - s.count, World.MAX_WILD_ROCKS - total) do -- de pocas en pocas
			if MapService.spawnWild(s.position) then
				total += 1
			end
		end
	end
end

function MapService.start()
	local map = workspace:FindFirstChild("Map")
	if not map or map:GetAttribute("Version") ~= MapService.VERSION then
		map = MapService.build()
	end
	WorldBuilder.grid() -- la altura del suelo para enemigos y rocas
	WorldBuilder.lighting()
	for _, list in { MapService.shops, MapService.sellPoints, MapService.fields, MapService.veins } do
		table.clear(list)
	end
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("Shop") == "Sell" then
				table.insert(MapService.sellPoints, d)
			elseif d.Name == "SellPad" then
				MapService.sellPad = d
			end
		end
	end
	-- Todas las zonas tienen su carpeta (MechanicsService las recorre todas).
	for _, field in Fields do
		fieldFolder(field.id)
	end
	for _, s in map.Spots:GetChildren() do
		if s.Name == "Vein" then
			local vein = {
				position = s.Position, fieldId = s:GetAttribute("FieldId"), region = s:GetAttribute("Region"), sky = s:GetAttribute("Sky") == true,
				-- la veta de la cueva está sobre el suelo de losas, no sobre el relieve
				inside = (s.Position - V(s.Position.X, MapService.groundAt(s.Position.X, s.Position.Z), s.Position.Z)).Magnitude > 2,
			}
			table.insert(MapService.veins, vein)
			fillVein(vein)
		end
	end
	-- No hay puesto de venta: se vende en el lobby. GameService espera una losa, así que
	-- lleva una escondida bajo el mapa que nadie puede pisar.
	if not MapService.sellPad then
		local pad = Instance.new("Part")
		pad.Name = "SellPad"
		pad.Anchored = true
		pad.CanCollide = false
		pad.CanQuery = false
		pad.Transparency = 1
		pad.Size = V(1, 1, 1)
		pad.Position = V(0, -600, 0)
		pad.Parent = map
		MapService.sellPad = pad
	end
	-- Rocas sueltas: aparecen al azar alrededor de los jugadores.
	table.clear(wild)
	task.spawn(function()
		while true do
			task.wait(1.5)
			local ok, problem = pcall(stepWild)
			if not ok then
				warn("[MapService] rocas sueltas:", problem)
			end
		end
	end)
end

return MapService
