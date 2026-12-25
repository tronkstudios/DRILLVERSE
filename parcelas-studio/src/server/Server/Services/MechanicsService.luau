-- Lo que hace distinta a cada zona (campo mechanic de Config/Fields). Cada mecánica
-- puede tener:
--   dress(field, rock)  -> viste una roca recién puesta
--   broken(ctx)         -> al romper una roca; devuelve por cuánto se multiplica su valor
--                          (o false si el premio ya se ha dado aparte)
--   loop(field)         -> tarea propia de la zona (eventos); solo con jugadores dentro
-- ctx = { player, data, rock, def, value, field }
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Talla = require(Shared.Talla)
local Zonas = require(Shared.Zonas)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local MinaNiveles = require(script.Parent.MinaNiveles)
local MissionService = require(script.Parent.MissionService)

local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local box = Models.box
local NEON = { Material = Enum.Material.Neon, CastShadow = false }

local MechanicsService = {}
local GameService -- se enlaza en start para no requerirse en círculo
local M = {}

------------------------------------------------------------------ AYUDAS
local function rocksOf(field)
	return MapService.fields[field.id].Rocks
end

local function playersIn(field)
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and MapService.fieldAt(root.Position) == field.id then
			table.insert(list, player)
		end
	end
	return list
end

local function tell(field, text)
	for _, player in playersIn(field) do
		GameService.notify(player, text)
	end
end

local function progress(player, data, field, amount)
	MissionService.progress(player, data, field.id, "mechanic", nil, amount)
end

-- Centro de la zona a la altura del suelo que se pisa ahora: en las cuevas, el de la capa abierta.
local function middleOf(field): Vector3
	return V(field.center.X, MinaNiveles.suelo(field.id), field.center.Z)
end

-- Paisaje abierto: nada encima de ese suelo (ni montaña, ni lago, ni un puesto).
-- Dentro de la mina (inside) el rayo sale de debajo del techo de su planta.
local function openGround(p: Vector3, inside: boolean?): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Map") }
	local hit = workspace:Raycast(p + V(0, if inside then 14 else 60, 0), V(0, if inside then -24 else -70, 0), params)
	return hit ~= nil and math.abs(hit.Position.Y - p.Y) < 0.6
end

-- Sitio libre entre las rocas (o nil).
local function freeSpot(field, gap)
	if MinaNiveles.pozo(field.id) then -- en las cuevas, uno de los sitios de la capa: ni paredes ni repisas
		return MinaNiveles.sitio(field.id)
	end
	local rocks = rocksOf(field):GetChildren()
	-- En las zonas abiertas, alrededor de alguien que esté dentro: en el centro no lo vería nadie.
	local middle, planta = field.center, nil
	if field.area then
		local inside = playersIn(field)
		if #inside == 0 then
			return nil
		end
		local at = inside[math.random(#inside)].Character.HumanoidRootPart.Position
		planta = Zonas.planta(field.id, at)
		middle = V(at.X, field.area.center.Y - ((planta or 1) - 1) * Zonas.MINA.drop, at.Z)
	end
	for _ = 1, 40 do
		local p = middle + V(math.random(-42, 42), 0, math.random(-42, 42))
		local free = not field.area or (Zonas.at(p) == field.id and openGround(p, planta ~= nil))
		for _, rock in rocks do
			if (rock:GetAttribute("SpawnPos") - p).Magnitude < gap then
				free = false
				break
			end
		end
		if free then
			return p
		end
	end
	return nil
end

-- Roca que dura un rato y no vuelve a salir.
local function tempRock(field, position, life, opts)
	opts.temp = true
	local rock, place = MapService.spawnRock(field, position, rocksOf(field), opts)
	rock:SetAttribute("Hasta", os.clock() + life) -- si el suelo de la mina se rompe, baja y dura lo que le quede
	place()
	Debris:AddItem(rock, life)
	return rock
end

-- Da monedas al momento por algo que no es una roca.
local function reward(player, field, amount, text)
	local data = DataService.get(player)
	if not data or not Formulas.fieldUnlocked(data, field.id) then
		return
	end
	amount = GameService.addCoins(player, data, amount)
	GameService.notify(player, text .. " +" .. NumberFormat(amount) .. " monedas")
	progress(player, data, field)
	GameService.sync(player)
end

------------------------------------------------------------------ 1. RACHA
local marked = {}   -- [zona] = roca marcada
local streaks = {}  -- [Player] = { n, at }

local MARK_NEAR, MARK_FAR = 90, 170 -- en la Pradera abierta, la marcada sale cerca de alguien

local function near(field, position, distance): boolean
	for _, player in playersIn(field) do
		local d = player.Character.HumanoidRootPart.Position - position
		if d.Magnitude < distance and (not field.area or math.abs(d.Y) < 16) then -- en su misma planta
			return true
		end
	end
	return false
end

local function mark(field)
	local list = {}
	for _, rock in rocksOf(field):GetChildren() do
		if rock:HasTag("Rock") and rock ~= marked[field.id]
			and (not field.area or near(field, rock:GetAttribute("SpawnPos"), MARK_NEAR)) then
			table.insert(list, rock)
		end
	end
	local rock = list[math.random(1, math.max(#list, 1))]
	marked[field.id] = rock
	if rock then -- flecha dorada que flota sobre la roca (la anima AmbienceController)
		local at = C(rock:GetAttribute("SpawnPos") + V(0, rock:GetAttribute("Height") + 5, 0))
		local arrow = Instance.new("Model")
		arrow.Name = "Mark"
		for _, o in { { 1.9, 1.5, 1.7 }, { 3, 2.6, -0.8 } } do -- dos conos de punta hacia abajo: ancho, alto y altura
			Talla.shape(arrow, "Punta", "Broca", V(o[1], o[2], o[1]), at * C(0, o[3], 0) * CFrame.Angles(math.pi, 0, 0), RGB(255, 214, 60), Enum.Material.Neon)
		end
		arrow.WorldPivot = at
		arrow:SetAttribute("Speed", 4)
		arrow:AddTag("Bob")
		arrow.Parent = rock
	end
end

M.streak = {
	loop = function(field)
		while true do
			local rock = marked[field.id]
			if rock and rock.Parent and field.area and not near(field, rock:GetAttribute("SpawnPos"), MARK_FAR) then
				local arrow = rock:FindFirstChild("Mark") -- se han ido todos: la flecha va con ellos
				if arrow then
					arrow:Destroy()
				end
				rock = nil
			end
			if not rock or not rock.Parent then
				mark(field)
			end
			task.wait(1)
		end
	end,
	broken = function(ctx)
		if ctx.rock ~= marked[ctx.field.id] then
			return 1
		end
		local now, streak = os.clock(), streaks[ctx.player]
		local n = streak and now - streak.at < 8 and math.min(streak.n + 1, 6) or 1
		streaks[ctx.player] = { n = n, at = now }
		mark(ctx.field)
		progress(ctx.player, ctx.data, ctx.field)
		GameService.notify(ctx.player, string.format("¡Racha de %d! Valor x%.1f", n, 1 + n * 0.5))
		return 1 + n * 0.5
	end,
}

------------------------------------------------------------------ 2. ESPORAS
M.spores = {
	broken = function(ctx)
		if ctx.rock:GetAttribute("Mini") then
			progress(ctx.player, ctx.data, ctx.field)
			return 1
		end
		if math.random() < 0.35 then
			for i = 0, 2 do
				local turn = CFrame.Angles(0, math.rad(i * 120), 0):VectorToWorldSpace(V(0, 0, 4))
				local at = ctx.rock:GetAttribute("SpawnPos") + V(math.round(turn.X), 0, math.round(turn.Z))
				local mini = tempRock(ctx.field, at, 15, {
					def = ctx.def, scale = 0.42,
					stats = function(def)
						return math.max(def.hp * 0.2, 1), def.value * 0.4
					end,
				})
				mini:SetAttribute("Mini", true)
			end
		end
		return 1
	end,
}

------------------------------------------------------------------ 3. MAREA
local PEARL = { id = "Perla", shape = "geode", ore = "nuggets", color = RGB(250, 244, 255), stone = RGB(150, 220, 230), glow = true }
M.tide = {
	loop = function(field)
		while true do
			task.wait(45)
			if #playersIn(field) > 0 then
				tell(field, "¡Sube la marea! Rompe las perlas antes de que se las lleve")
				local pit = MinaNiveles.pozo(field.id)
				local sea = field.area and field.area.tide or { center = middleOf(field), size = if pit then pit * 2 - 1 else 138 }
				local water = box(MapService.fields[field.id], sea.size, 1, sea.size, C(sea.center + V(0, -1, 0)), RGB(60, 200, 240), {
					Name = "Tide", Transparency = 0.45, CastShadow = false, CanQuery = false,
				})
				TweenService:Create(water, TweenInfo.new(3), { Position = sea.center + V(0, 0.8, 0) }):Play()
				task.wait(2)
				for _ = 1, 8 do
					local at = freeSpot(field, 9)
					if at then
						local pearl = tempRock(field, at, 22, {
							def = PEARL, scale = 0.6,
							stats = function()
								return field.requiredPower * 3, field.requiredPower * 4
							end,
						})
						pearl:SetAttribute("Pearl", true)
					end
				end
				for _ = 1, 20 do
					task.wait(1)
					if pit then -- si el suelo se rompe, el agua baja con él
						sea.center = middleOf(field)
						water.Position = sea.center + V(0, 0.8, 0)
					end
				end
				TweenService:Create(water, TweenInfo.new(3), { Position = sea.center + V(0, -1, 0) }):Play()
				Debris:AddItem(water, 3.2)
			end
		end
	end,
	broken = function(ctx)
		if ctx.rock:GetAttribute("Pearl") then
			progress(ctx.player, ctx.data, ctx.field)
		end
		return 1
	end,
}

------------------------------------------------------------------ 4. DINAMITA
M.explosive = {
	dress = function(_, rock)
		if math.random() < 0.28 then
			rock:SetAttribute("Explosive", true)
			local at = C(rock:GetAttribute("SpawnPos") + V(0, rock:GetAttribute("Height") + 1, 0))
			for i = -1, 1 do
				-- Cartuchos redondos (el cilindro de Roblox va tumbado). Con nombre propio: el cliente los deja a la vista.
				box(rock, 2.6, 0.95, 0.95, at * C(i, i == 0 and 0.2 or 0, 0) * CFrame.Angles(0, 0, math.pi / 2), RGB(225, 50, 50), { Name = "Dinamita", Shape = Enum.PartType.Cylinder })
			end
			box(rock, 3.2, 0.5, 1.15, at, RGB(50, 46, 60), { Name = "Dinamita" })
			box(rock, 1, 0.26, 0.26, at * C(0, 1.9, 0) * CFrame.Angles(0, 0, math.pi / 2), RGB(240, 230, 200), { Name = "Dinamita", Shape = Enum.PartType.Cylinder })
			box(rock, 0.7, 0.7, 0.7, at * C(0, 2.5, 0), RGB(255, 190, 40), { Name = "Dinamita", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, CastShadow = false })
		end
	end,
	broken = function(ctx)
		if ctx.rock:GetAttribute("Explosive") then
			local center = ctx.rock:GetAttribute("SpawnPos")
			local blast = Instance.new("Explosion")
			blast.BlastPressure = 0
			blast.DestroyJointRadiusPercent = 0
			blast.BlastRadius = 12
			blast.Position = center + V(0, 3, 0)
			blast.Parent = workspace
			progress(ctx.player, ctx.data, ctx.field)
			for _, rock in rocksOf(ctx.field):GetChildren() do
				if rock:HasTag("Rock") and (rock:GetAttribute("SpawnPos") - center).Magnitude < 24 then
					local def, value = GameService.damageRock(rock, rock:GetAttribute("MaxHP") * 0.6, ctx.player)
					if def then
						GameService.collect(ctx.player, ctx.data, rock, def, value)
					end
				end
			end
		end
		return 1
	end,
}

------------------------------------------------------------------ 5. PUNTO DÉBIL
local function placeWeak(rock, weak)
	local turn = CFrame.Angles(0, math.rad(math.random(0, 3) * 90), 0)
	local out = turn:VectorToWorldSpace(V(0, 0, rock:GetAttribute("Radius") * 0.8))
	local at = rock:GetAttribute("SpawnPos") + out + V(0, rock:GetAttribute("Height") * (0.3 + math.random() * 0.4), 0)
	weak.CFrame = CFrame.lookAt(at, at + out) -- la cara tallada, hacia fuera
end

M.weakpoint = {
	dress = function(_, rock)
		local weak = box(rock, 2.3, 2.1, 1.6, C(), RGB(255, 240, 110), { Name = "Weak", Talla = "Diamante", Material = Enum.Material.Neon, CastShadow = false })
		placeWeak(rock, weak)
	end,
}

-- El cliente avisa de que el golpe ha dado en la gema brillante: triple de daño.
function MechanicsService.hitMultiplier(player, data, rock, weakHit)
	local weak = weakHit == true and rock:FindFirstChild("Weak")
	if not weak then
		return 1
	end
	placeWeak(rock, weak)
	progress(player, data, Fields[rock:GetAttribute("FieldId")])
	return 3
end

------------------------------------------------------------------ 6. VAGONETA
M.cart = {
	loop = function(field)
		local model = Instance.new("Model")
		model.Name = "Vagoneta"
		Models.cart(model, C(0, 0.6, 0), RGB(255, 206, 50), 0)
		local root = Instance.new("Part")
		root.Size, root.Transparency, root.CanCollide, root.Anchored = V(1, 1, 1), 1, false, true
		root.CFrame = C(0, 0, 0)
		root.Parent = model
		model.PrimaryPart = root
		for _, d in model:GetChildren() do -- solo se mueve la pieza raíz
			if d ~= root then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = root, d
				weld.Parent = d
				d.Anchored, d.Massless, d.CanCollide = false, true, false
			end
		end
		local corners = { V(46, 0, 46), V(46, 0, -46), V(-46, 0, -46), V(-46, 0, 46) }
		if MinaNiveles.pozo(field.id) then -- por dentro del pozo, sin pisar las repisas ni el hito de la esquina
			local side = if field.entry == "W" then -1 else 1
			corners = {}
			for i, p in { { 40, 24 }, { 40, -24 }, { 24, -38 }, { -18, -26 }, { -40, -16 }, { -40, 24 }, { -24, 40 }, { 24, 40 } } do
				corners[i] = V(p[1] * side, 0, p[2])
			end
		end
		local leg, along = 1, 0
		while true do
			local dt = task.wait(1 / 20)
			local inside = playersIn(field)
			if #inside == 0 then
				task.wait(1)
				continue
			end
			model.Parent = MapService.fields[field.id]
			along += 24 * dt
			if along >= (corners[leg % #corners + 1] - corners[leg]).Magnitude then
				along, leg = 0, leg % #corners + 1
			end
			local from, to = corners[leg], corners[leg % #corners + 1]
			local at = middleOf(field) + from:Lerp(to, along / (to - from).Magnitude)
			root.CFrame = CFrame.lookAt(at, at + (to - from))
			for _, player in inside do
				local who = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if who and (who.Position - at).Magnitude < 8 then
					reward(player, field, field.requiredPower * 70, "¡Has vaciado la vagoneta!")
					model.Parent = nil
					task.wait(25) -- vuelve cargada al cabo de un rato
					break
				end
			end
		end
	end,
}

------------------------------------------------------------------ 7. HIELO
M.frozen = {
	dress = function(_, rock)
		if math.random() < 0.5 then
			rock:SetAttribute("Ice", rock:GetAttribute("MaxHP") * 0.5)
			rock:SetAttribute("Value", rock:GetAttribute("Value") * 1.5)
			local r, h = rock:GetAttribute("Radius"), rock:GetAttribute("Height")
			box(rock, r * 2.1, h + 0.8, r * 2.1, C(rock:GetAttribute("SpawnPos") + V(0, h / 2 + 0.4, 0)), RGB(150, 226, 255), {
				Name = "IceShell", Talla = "Roca", Transparency = 0.5, CastShadow = false, -- témpano, no un cubo
			})
			MapService.updateRockLabel(rock)
		end
	end,
}

-- Lo llama GameService cuando el hielo de una roca se rompe.
function MechanicsService.thawed(player, rock)
	local shell = rock:FindFirstChild("IceShell")
	if shell then
		shell:Destroy()
	end
	local data = player and DataService.get(player)
	if data then
		progress(player, data, Fields[rock:GetAttribute("FieldId")])
	end
end

------------------------------------------------------------------ 8. GÉISERES
M.geyser = {
	loop = function(field)
		local holes = {}
		for _, d in MapService.fields[field.id]:GetDescendants() do
			if d:GetAttribute("Geyser") then
				table.insert(holes, d)
			end
		end
		while true do
			task.wait(11)
			if #playersIn(field) > 0 and #holes > 0 then
				local hole = holes[math.random(1, #holes)]
				local column = box(workspace, 3, 30, 3, C(hole.Position + V(0, 15, 0)), RGB(255, 150, 40), { Material = Enum.Material.Neon, Transparency = 0.25, CastShadow = false })
				TweenService:Create(column, TweenInfo.new(1.2), { Size = V(0.4, 44, 0.4), Transparency = 1 }):Play()
				Debris:AddItem(column, 1.3)
				for _ = 1, 5 do
					local gem = box(workspace, 2, 2, 2, C(hole.Position + V(0, 4, 0)), field.rocks[math.random(1, 4)].color, {
						Material = Enum.Material.Neon, Anchored = false, CanCollide = true, CastShadow = false,
					})
					local inward = (field.center - hole.Position) * V(1, 0, 1)
					gem.AssemblyLinearVelocity = inward * (0.25 + math.random() * 0.35) + V(math.random(-12, 12), 75, math.random(-12, 12))
					gem.Touched:Connect(function(hit)
						local player = Players:GetPlayerFromCharacter(hit.Parent)
						if player and gem.Parent then
							gem:Destroy()
							reward(player, field, field.requiredPower * 14, "¡Mineral del géiser!")
						end
					end)
					Debris:AddItem(gem, 12)
				end
			end
		end
	end,
}

------------------------------------------------------------------ 9. TORMENTA DE ARENA
local storms = {}
M.sandstorm = {
	loop = function(field)
		while true do
			task.wait(60)
			if #playersIn(field) > 0 then
				storms[field.id] = true
				tell(field, "¡Tormenta de arena! Todo vale el doble durante 30 segundos")
				local pit = MinaNiveles.pozo(field.id)
				local wide = if pit then pit * 2 - 1 else 138
				local cloud = box(MapService.fields[field.id], wide, 1, wide, C(middleOf(field) + V(0, 26, 0)), RGB(236, 196, 120), { Name = "Storm", Transparency = 1, CanQuery = false, CastShadow = false })
				local sand = Instance.new("ParticleEmitter")
				sand.Color = ColorSequence.new(RGB(240, 206, 136))
				sand.Size = NumberSequence.new(7, 11)
				sand.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) })
				sand.Lifetime = NumberRange.new(2, 3)
				sand.Rate = 70
				sand.Speed = NumberRange.new(6, 10)
				sand.Acceleration = V(26, 0, 6)
				sand.EmissionDirection = Enum.NormalId.Bottom
				sand.Parent = cloud
				for _ = 1, 27 do
					task.wait(1)
					if pit then
						cloud.Position = middleOf(field) + V(0, 26, 0)
					end
				end
				sand.Enabled = false
				task.wait(3)
				cloud:Destroy()
				storms[field.id] = nil
			end
		end
	end,
	broken = function(ctx)
		if storms[ctx.field.id] then
			progress(ctx.player, ctx.data, ctx.field)
			return 2
		end
		return 1
	end,
}

------------------------------------------------------------------ 10. ROCA GIGANTE
local GIANT = { id = "Geoda gigante", shape = "geode", ore = "shards", color = RGB(255, 120, 220), stone = RGB(120, 104, 160), glow = true }
local shares = setmetatable({}, { __mode = "k" }) -- [roca] = { [Player] = daño }

M.giant = {
	loop = function(field)
		while true do
			local side = field.entry == "E" and 1 or -1
			local rock, place = MapService.spawnRock(field, field.center + V(-2 * side, 0, 0), rocksOf(field), {
				def = GIANT, scale = 2.8, temp = true,
				stats = function()
					return field.requiredPower * 500, field.requiredPower
				end,
			})
			rock:SetAttribute("Giant", true)
			rock.Health.MaxDistance = 120
			shares[rock] = {}
			place()
			while rock.Parent do
				task.wait(1)
			end
			task.wait(45)
		end
	end,
	broken = function(ctx)
		local list = shares[ctx.rock]
		if not list then
			return 1
		end
		for player, damage in list do -- cada uno cobra lo que ha picado, más un premio
			reward(player, ctx.field, damage * 1.5 + ctx.field.requiredPower * 60, "¡Geoda gigante rota!")
		end
		return false
	end,
}

-- Lo llama GameService en cada golpe, también en los de los robots.
function MechanicsService.damaged(player, rock, damage)
	local list = shares[rock]
	if list and player then
		list[player] = (list[player] or 0) + math.min(damage, rock:GetAttribute("HP"))
	end
end

------------------------------------------------------------------ 11. COMBO
local combos = {} -- [Player] = { id, n }
M.combo = {
	broken = function(ctx)
		local combo = combos[ctx.player]
		if not combo or combo.id ~= ctx.def.id then
			combos[ctx.player] = { id = ctx.def.id, n = 1 }
			return 1
		end
		combo.n += 1
		if combo.n < 3 then
			GameService.notify(ctx.player, "¡Dos de " .. ctx.def.id .. "! Uno más y premio triple")
			return 1
		end
		combos[ctx.player] = nil
		progress(ctx.player, ctx.data, ctx.field)
		GameService.notify(ctx.player, "¡COMBO de " .. ctx.def.id .. "! Valor x3")
		return 3
	end,
}

------------------------------------------------------------------ 12. RAYOS
M.lightning = {
	loop = function(field)
		while true do
			task.wait(9)
			local at = #playersIn(field) > 0 and freeSpot(field, 11)
			if at then
				for i = 0, 5 do -- rayo en zigzag
					local bolt = box(workspace, 2, 11, 2, C(at + V(i % 2 * 2 - 1, 5.5 + i * 10, 0)), RGB(255, 246, 150), NEON)
					TweenService:Create(bolt, TweenInfo.new(0.5), { Transparency = 1 }):Play()
					Debris:AddItem(bolt, 0.6)
				end
				local def = table.clone(field.rocks[math.random(1, 4)])
				def.glow = true
				local rock = tempRock(field, at, 25, {
					def = def,
					stats = function(d)
						return d.hp, d.value * 3
					end,
				})
				rock:SetAttribute("Charged", true)
			end
		end
	end,
	broken = function(ctx)
		if ctx.rock:GetAttribute("Charged") then
			progress(ctx.player, ctx.data, ctx.field)
			GameService.notify(ctx.player, "¡Roca cargada! Valor x3")
		end
		return 1
	end,
}

------------------------------------------------------------------ ARRANQUE
function MechanicsService.broken(player, data, rock, def, value)
	local field = Fields[rock:GetAttribute("FieldId")]
	local mechanic = M[field.mechanic]
	if rock:GetAttribute("OwnerId") or not mechanic or not mechanic.broken then
		return 1 -- las minas privadas no tienen mecánica
	end
	return mechanic.broken({ player = player, data = data, rock = rock, def = def, value = value, field = field })
end

function MechanicsService.start(game_)
	GameService = game_
	local function dress(field, rock)
		local mechanic = M[field.mechanic]
		if mechanic and mechanic.dress then
			mechanic.dress(field, rock)
		end
	end
	MapService.onRespawn = dress
	for _, field in Fields do
		for _, rock in rocksOf(field):GetChildren() do
			dress(field, rock)
		end
		local mechanic = M[field.mechanic]
		if mechanic and mechanic.loop then
			task.spawn(mechanic.loop, field)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		streaks[player] = nil
		combos[player] = nil
	end)
end

return MechanicsService
