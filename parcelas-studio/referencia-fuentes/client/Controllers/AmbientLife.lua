-- Vida ambiental ligera. Todo se crea en el cliente, solo en tu pantalla y solo cerca de la
-- cámara; en edición no existe nada de esto, así que no ensucia el mapa ni los verificadores.
--   * Mariposas de día por la superficie y el valle de las minas.
--   * Luciérnagas en el Subsuelo y de noche (con una luz pequeñita).
--   * Hojas que caen de los robles que tienes cerca (los que PlantSway mece, Sway = 1.1).
--   * El agua (piezas Water y Stream) brilla y se oscurece despacio, como si la moviera el aire.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local RGB = Color3.fromRGB

local BUGS = 9          -- mariposas o luciérnagas a la vez
local BUG_RANGE = 46    -- se recolocan si quedan más lejos de la cámara
local LEAVES = 10       -- hojas cayendo a la vez como mucho
local LEAF_RANGE = 70   -- robles más lejos no sueltan hojas
local LEAF_EVERY = 0.45 -- s entre hoja y hoja
local WATER_RANGE = 140

local AmbientLife = {}
local random = Random.new()
local folder
local bugs = {}
local leaves = {}
local oaks = {}   -- piezas de copa de roble
local waters = {} -- { part, color, phase }
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include

local WINGS = { RGB(236, 196, 92), RGB(226, 232, 238), RGB(206, 130, 160), RGB(132, 170, 220) }

local function newPart(size, color, material)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Size, part.Color, part.Material = size, color, material or Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = folder
	return part
end

local function night()
	local t = Lighting.ClockTime
	return t > 19 or t < 5.5
end

-- Punto del suelo cerca de la cámara (o nil si debajo no hay mapa).
local function spotNear(at, spread)
	local x, z = at.X + random:NextNumber(-spread, spread), at.Z + random:NextNumber(-spread, spread)
	local hit = workspace:Raycast(V(x, at.Y + 40, z), V(0, -140, 0), ground)
	return hit and hit.Position
end

------------------------------------------------------------------ BICHOS
local function makeBug(glow)
	local bug = { glow = glow, t = random:NextNumber(0, 10), speed = random:NextNumber(0.5, 0.9) }
	if glow then
		bug.body = newPart(V(0.3, 0.3, 0.3), RGB(214, 236, 120), Enum.Material.Neon)
		bug.body.Shape = Enum.PartType.Ball
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color = 6, 0.8, RGB(214, 236, 120)
		light.Parent = bug.body
		bug.light = light
	else
		local color = WINGS[random:NextInteger(1, #WINGS)]
		bug.left = newPart(V(0.5, 0.05, 0.42), color)
		bug.right = newPart(V(0.5, 0.05, 0.42), color)
	end
	return bug
end

local function destroyBug(bug)
	for _, key in { "body", "left", "right" } do
		if bug[key] then
			bug[key]:Destroy()
		end
	end
end

local function placeBug(bug, at)
	local spot = spotNear(at, BUG_RANGE * 0.7)
	if spot then
		bug.home = spot + V(0, bug.glow and random:NextNumber(1.5, 4) or random:NextNumber(1, 2.6), 0)
	end
end

local function moveBug(bug, dt)
	if not bug.home then
		return
	end
	bug.t += dt * bug.speed
	local t = bug.t
	-- Vuelo en ochos y algún saltito; las luciérnagas van más despacio y se encienden y apagan.
	local offset = V(math.sin(t * 1.1) * 3.4 + math.sin(t * 2.7) * 0.8, math.sin(t * 1.9) * 0.7 + math.sin(t * 4.3) * 0.25, math.sin(t * 0.8 + 1.3) * 3.4)
	local at = bug.home + offset
	local ahead = bug.home + V(math.sin((t + 0.1) * 1.1) * 3.4, 0, math.sin((t + 0.1) * 0.8 + 1.3) * 3.4)
	local face = CFrame.lookAt(at, V(ahead.X, at.Y, ahead.Z) + V(0.001, 0, 0))
	if bug.glow then
		bug.body.CFrame = face
		local pulse = math.clamp(math.sin(t * 2.3) * 1.4, 0, 1)
		bug.body.Transparency = 1 - pulse * 0.9
		bug.light.Brightness = pulse * 0.9
	else
		local flap = math.sin(t * 38) * 0.9
		bug.left.CFrame = face * C(-0.22, 0, 0) * A(0, 0, flap) * C(-0.22, 0, 0)
		bug.right.CFrame = face * C(0.22, 0, 0) * A(0, 0, -flap) * C(0.22, 0, 0)
	end
end

------------------------------------------------------------------ HOJAS
local function addOak(part)
	if part:IsA("BasePart") and part:GetAttribute("Sway") == 1.1 then
		table.insert(oaks, part)
	end
end

local function dropLeaf(at)
	if #leaves >= LEAVES or #oaks == 0 then
		return
	end
	for _ = 1, 6 do -- unos pocos intentos para dar con un roble cercano
		local source = oaks[random:NextInteger(1, #oaks)]
		if source.Parent and (source.Position - at).Magnitude < LEAF_RANGE then
			local size = source.Size
			local from = source.CFrame * C(random:NextNumber(-0.45, 0.45) * size.X, -size.Y / 2 - 0.2, random:NextNumber(-0.45, 0.45) * size.Z)
			local color = source.Color:Lerp(RGB(196, 160, 84), random:NextNumber(0.1, 0.6))
			local leaf = newPart(V(0.5, 0.06, 0.36), color)
			local hit = workspace:Raycast(from.Position, V(0, -60, 0), ground)
			table.insert(leaves, {
				part = leaf, from = from.Position, t = 0, spin = random:NextNumber(-3, 3),
				floor = hit and hit.Position.Y + 0.05 or from.Y - 30, drift = random:NextNumber(0, math.pi * 2),
			})
			return
		end
	end
end

local function moveLeaves(dt)
	for i = #leaves, 1, -1 do
		local leaf = leaves[i]
		leaf.t += dt
		local t = leaf.t
		local y = leaf.from.Y - t * 2.2
		if y <= leaf.floor then -- se posa un momento en el suelo y se va
			y = leaf.floor
			leaf.landed = leaf.landed or t
			leaf.part.Transparency = math.clamp((t - leaf.landed) / 2, 0, 1)
		end
		local sway = math.sin(t * 2.6 + leaf.drift)
		local pos = leaf.from + V(math.cos(leaf.drift) * t * 1.2 + sway * 0.9, y - leaf.from.Y, math.sin(leaf.drift) * t * 1.2)
		leaf.part.CFrame = C(pos) * A(sway * 0.6, t * leaf.spin, math.cos(t * 2.6 + leaf.drift) * 0.5)
		if leaf.landed and t - leaf.landed > 2 then
			leaf.part:Destroy()
			table.remove(leaves, i)
		end
	end
end

------------------------------------------------------------------ AGUA
local function addWater(part)
	if part:IsA("BasePart") and (part.Name == "Water" or part.Name == "Stream") then
		table.insert(waters, { part = part, color = part.Color, phase = random:NextNumber(0, 6) })
	end
end

local function shimmer(at)
	local t = os.clock()
	for _, water in waters do
		local part = water.part
		if part.Parent then
			local d = part.Position - at
			if math.abs(d.X) < WATER_RANGE + part.Size.X / 2 and math.abs(d.Z) < WATER_RANGE + part.Size.Z / 2 then
				local glint = (math.sin(t * 0.9 + water.phase) * 0.6 + math.sin(t * 2.3 + water.phase * 1.7) * 0.4) * 0.07
				part.Color = water.color:Lerp(if glint > 0 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0), math.abs(glint))
			end
		end
	end
end

------------------------------------------------------------------ BUCLE
function AmbientLife.start()
	folder = Instance.new("Folder")
	folder.Name = "VidaCliente"
	folder.Parent = workspace
	local map = workspace:WaitForChild("Map")
	ground.FilterDescendantsInstances = { map }
	for _, part in CollectionService:GetTagged("Sway") do
		addOak(part)
	end
	CollectionService:GetInstanceAddedSignal("Sway"):Connect(addOak)
	for _, part in map:GetDescendants() do
		addWater(part)
	end
	map.DescendantAdded:Connect(addWater)

	local leafClock, waterClock, checkClock = 0, 0, 0
	local glowing = nil
	RunService.RenderStepped:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local at = camera.CFrame.Position
		-- Bajo tierra o de noche, luciérnagas; si no, mariposas. Se cambian todas a la vez.
		checkClock -= dt
		if checkClock <= 0 then
			checkClock = 1
			local wantGlow = at.Y < -12 or night()
			if wantGlow ~= glowing then
				glowing = wantGlow
				for _, bug in bugs do
					destroyBug(bug)
				end
				table.clear(bugs)
				for i = 1, BUGS do
					bugs[i] = makeBug(glowing)
				end
			end
			for _, bug in bugs do
				if not bug.home or (bug.home - at).Magnitude > BUG_RANGE then
					placeBug(bug, at)
				end
			end
		end
		for _, bug in bugs do
			moveBug(bug, dt)
		end
		leafClock -= dt
		if leafClock <= 0 then
			leafClock = LEAF_EVERY
			dropLeaf(at)
		end
		moveLeaves(dt)
		waterClock -= dt
		if waterClock <= 0 then
			waterClock = 0.1
			shimmer(at)
		end
	end)
end

return AmbientLife
