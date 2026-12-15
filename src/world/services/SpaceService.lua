-- Planetas del espacio (solo en el mundo abierto). Cada planeta es una bola hueca de
-- bloques que se taladran como rocas normales (etiqueta "Rock"): la corteza es de piedra
-- y por dentro asoman vetas de mineral. En el centro flota el núcleo; si alguien lo rompe,
-- el planeta estalla, sus bloques salen volando y al rato se vuelve a formar.
-- Un planeta a medio picar se rehace solo cuando ya no queda nadie cerca.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared.Config.World)
local Fields = require(Shared.Config.Fields)

local V, C = Vector3.new, CFrame.new
local Space = World.Space
local B = Space.BLOCK

local SpaceService = {}

local planets = {} -- [i] = { def, model, blocks = {[part]=true}, core, broken, busy }
local GameService, MapService

local function darker(c, k)
	return Color3.new(c.R * (1 - k), c.G * (1 - k), c.B * (1 - k))
end

local function pickRock(field, rng)
	local total = 0
	for _, rock in field.rocks do
		total += rock.weight or 1
	end
	local roll = rng:NextNumber() * total
	for _, rock in field.rocks do
		roll -= rock.weight or 1
		if roll <= 0 then
			return rock
		end
	end
	return field.rocks[1]
end

-- Un bloque: una pieza cúbica con los atributos que GameService espera de una roca.
local function block(planet, index, cf, size, def, fieldId, hp, value, color, material)
	local part = Instance.new("Part")
	part.Name = "Rock"
	part.Anchored = true
	part.Size = V(size, size, size)
	part.CFrame = cf
	part.Color = color
	part.Material = material or Enum.Material.Slate
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("FieldId", fieldId)
	part:SetAttribute("RockId", def.id)
	part:SetAttribute("MaxHP", hp)
	part:SetAttribute("HP", hp)
	part:SetAttribute("Value", value)
	part:SetAttribute("SpawnPos", cf.Position)
	part:SetAttribute("Temp", true)
	part:SetAttribute("World", true)
	part:SetAttribute("Mult", Space.REWARD_MULT)
	part:SetAttribute("Height", size)
	part:SetAttribute("Radius", size / 2)
	part:SetAttribute("OreColor", def.color)
	part:SetAttribute("Planet", index)
	CollectionService:AddTag(part, "PlanetBlock")
	part.Parent = planet.model
	CollectionService:AddTag(part, "Rock")
	return part
end

local function build(index)
	local planet = planets[index]
	local p = planet.def
	if planet.model then
		planet.model:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = p.name
	model:SetAttribute("AllowFloating", true)
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	planet.model = model
	planet.blocks = {}
	planet.broken = 0
	planet.lastNear = os.clock()
	local rng = Random.new(index * 97 + math.floor(os.clock()))
	local crust, inner = Fields[p.fields[1]], Fields[p.fields[2]]
	local center = V(p.x, p.y, p.z)
	local r = p.r
	-- Bola hueca: solo los bloques del cascarón (de grosor un bloque).
	for i = -r, r do
		for j = -r, r do
			for k = -r, r do
				local d = math.sqrt(i * i + j * j + k * k)
				if d <= r + 0.5 and d > r - 0.5 then
					local cf = C(center + V(i, j, k) * B)
					local ore = rng:NextNumber() < 0.22
					local field = ore and inner or crust
					local def = ore and pickRock(inner, rng) or crust.rocks[1]
					local hp = math.ceil(def.hp * 0.6)
					local value = def.value * Space.REWARD_MULT
					local top = j >= r - 1
					local color = ore and def.color or (top and p.color or darker(p.color, 0.25 + (i + k) % 2 * 0.06))
					local part = block(planet, index, cf, B, def, field.id, hp, value, color, ore and Enum.Material.Neon or nil)
					planet.blocks[part] = true
				end
			end
		end
	end
	-- Núcleo: un cubo brillante en el centro que vale como CORE_MULT bloques.
	local rare = inner.rocks[#inner.rocks]
	local half = (r - 0.5) * B / math.sqrt(3) - 4
	planet.core = block(planet, index, C(center) * CFrame.Angles(0.6, 0.8, 0), half * 2, rare, inner.id,
		math.ceil(rare.hp * 12), rare.value * Space.REWARD_MULT * Space.CORE_MULT, rare.color, Enum.Material.Neon)
	planet.core.Name = "Nucleo"
	planet.core:SetAttribute("Core", true)
	local glow = Instance.new("PointLight")
	glow.Color = rare.color
	glow.Range = 40
	glow.Brightness = 3
	glow.Parent = planet.core
	-- Anillo de bloques sueltos (solo decorado) en los planetas que lo tienen.
	if p.ring then
		local ringR = (r + 4) * B
		for a = 0, 35 do
			local ang = a / 36 * math.pi * 2
			local piece = Instance.new("Part")
			piece.Name = "Anillo"
			piece.Anchored = true
			piece.CanCollide = false
			piece.CanQuery = false
			piece.Size = V(B * 0.8, B * 0.3, B * 1.6)
			piece.CFrame = CFrame.Angles(0.25, 0, 0.12) * CFrame.new(math.cos(ang) * ringR, 0, math.sin(ang) * ringR) * CFrame.Angles(0, -ang, 0) + center
			piece.Color = a % 2 == 0 and p.color or Color3.new(0.9, 0.9, 0.95)
			piece.Material = Enum.Material.SmoothPlastic
			piece.Transparency = 0.2
			piece.Parent = model
		end
	end
	model.Parent = workspace.Map
end

local function playersNear(center, reach)
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - center).Magnitude < reach then
			table.insert(list, player)
		end
	end
	return list
end

-- El núcleo se ha roto: todo el planeta sale volando y al rato vuelve.
local function explode(index, breaker)
	local planet = planets[index]
	if planet.busy then
		return
	end
	planet.busy = true
	local p = planet.def
	local center = V(p.x, p.y, p.z)
	for part in planet.blocks do
		if part.Parent then
			part:RemoveTag("Rock")
			part.CanCollide = false
			part.Anchored = false
			local out = (part.Position - center)
			out = out.Magnitude > 0 and out.Unit or V(0, 1, 0)
			part.AssemblyLinearVelocity = out * math.random(60, 140) + V(0, 30, 0)
			part.AssemblyAngularVelocity = V(math.random() * 6 - 3, math.random() * 6 - 3, math.random() * 6 - 3)
			Debris:AddItem(part, 4)
		end
	end
	for _, part in planet.model:GetChildren() do
		if part.Name == "Anillo" then
			Debris:AddItem(part, 0.5)
		end
	end
	table.clear(planet.blocks)
	local who = breaker and breaker.DisplayName or "Alguien"
	for _, player in playersNear(center, 900) do
		GameService.notify(player, who .. " ha destruido " .. p.name .. ". Vuelve a formarse en un rato.")
	end
	task.delay(Space.REGEN, function()
		planet.busy = false
		build(index)
	end)
end

-- Llamado por MapService cuando un bloque de planeta se rompe (en vez de reaparecer).
function SpaceService.blockBroken(rock, player)
	local index = rock:GetAttribute("Planet")
	local planet = planets[index]
	if not planet then
		rock:Destroy()
		return
	end
	planet.blocks[rock] = nil
	planet.broken += 1
	if rock:GetAttribute("Core") then
		if not player then -- quien estaba más cerca del núcleo
			local best = math.huge
			for _, other in Players:GetPlayers() do
				local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
				if root and (root.Position - rock.Position).Magnitude < best then
					best, player = (root.Position - rock.Position).Magnitude, other
				end
			end
		end
		rock:Destroy()
		explode(index, player)
	else
		rock:Destroy()
	end
end

function SpaceService.start(game_, map_)
	GameService, MapService = game_, map_
	for i, def in Space.PLANETS do
		planets[i] = { def = def }
		build(i)
		task.wait()
	end
	-- Planetas a medio picar: se rehacen cuando ya no hay nadie cerca.
	task.spawn(function()
		while true do
			task.wait(10)
			for i, planet in planets do
				if not planet.busy then
					local p = planet.def
					if #playersNear(V(p.x, p.y, p.z), 500) > 0 then
						planet.lastNear = os.clock()
					elseif planet.broken > 0 and os.clock() - planet.lastNear > 60 then
						build(i)
					end
				end
			end
		end
	end)
	print("[SpaceService] " .. #planets .. " planetas listos")
end

return SpaceService
