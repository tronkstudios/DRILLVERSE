-- Olas del mar a cubitos: una rejilla de bloques que suben y bajan, solo cerca de la cámara
-- y solo en este cliente (no se replican). También mece las barcas y boyas (atributo Mece).
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local WaveController = {}

local SEA = -8
local STEP, SIZE = 14, 9           -- separación y alcance de la rejilla (9 x 2 + 1 = 19 por lado)
-- Mar abierto: franjas alrededor de la parcela de mechas y el lago de las Islas Flotantes.
local WATER = {
	{ 488, -3570, 770, -2140 }, { -770, -3570, -488, -2140 }, { -770, -3570, 770, -3272 },
	{ 62, -1820, 268, -1602 },
}
local CREST, BODY = Color3.fromRGB(214, 236, 240), Color3.fromRGB(128, 184, 196)

local function inWater(x, z)
	for _, r in WATER do
		if x > r[1] and x < r[3] and z > r[2] and z < r[4] then
			return true
		end
	end
	return false
end

function WaveController.start()
	local folder = Instance.new("Folder")
	folder.Name = "Olas"
	folder.Parent = workspace.CurrentCamera
	local pool = {}
	for i = 1, (SIZE * 2 + 1) ^ 2 do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size = Vector3.new(10, 0.4, 2.6)
		p.Material = Enum.Material.SmoothPlastic
		p.Transparency = 1
		p.Parent = folder
		pool[i] = p
	end
	local rockers = {}
	local function track(model)
		if model:IsA("Model") and model:GetAttribute("Mece") then
			rockers[model] = model:GetPivot()
		end
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Mece") then
			track(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			task.defer(track, d)
		end
	end)
	_ = CollectionService

	-- Lejos del mar no hay nada que mover: se comprueba dos veces por segundo y, si no hay agua
	-- al alcance de la rejilla, el fotograma no hace nada (antes recorría las 361 casillas siempre).
	local reach = STEP * (SIZE + 1)
	local function waterInReach(cam)
		for _, r in WATER do
			if cam.X > r[1] - reach and cam.X < r[3] + reach and cam.Z > r[2] - reach and cam.Z < r[4] + reach then
				return true
			end
		end
		return false
	end
	local active, hidden, checkClock = false, true, 0

	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		local cam = workspace.CurrentCamera.CFrame.Position
		checkClock -= dt
		if checkClock <= 0 then
			checkClock = 0.5
			active = cam.Y < 260 and waterInReach(cam)
		end
		if active or not hidden then -- con el mar lejos, una última pasada las esconde y ya no se tocan
			hidden = not active
			local cx, cz = math.floor(cam.X / STEP) * STEP, math.floor(cam.Z / STEP) * STEP
			local i = 0
			for a = -SIZE, SIZE do
				for b = -SIZE, SIZE do
					i += 1
					local p = pool[i]
					local x, z = cx + a * STEP + (b % 2) * 7, cz + b * STEP
					if active and inWater(x, z) then
						local wave = math.sin(t * 1.4 + x * 0.045 + z * 0.03)
						p.CFrame = CFrame.new(x, SEA + 0.25 + wave * 0.45, z)
						p.Color = wave > 0.55 and CREST or BODY
						p.Transparency = 0.15 + (1 - math.abs(wave)) * 0.25
					elseif p.Transparency < 1 then
						p.Transparency = 1
					end
				end
			end
		end
		for model, base in rockers do
			if model.Parent then
				local away = base.Position - cam
				if away.X * away.X + away.Z * away.Z > 300 * 300 then
					continue -- barcas y boyas lejanas no se mecen
				end
				local k = base.Position.X * 0.1 + base.Position.Z * 0.07
				model:PivotTo(base * CFrame.new(0, math.sin(t * 1.3 + k) * 0.3, 0) * CFrame.Angles(math.sin(t * 1.1 + k) * 0.06, 0, math.sin(t * 0.9 + k) * 0.08))
			else
				rockers[model] = nil
			end
		end
	end)
end

return WaveController
