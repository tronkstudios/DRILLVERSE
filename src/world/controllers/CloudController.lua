-- Nubes al estilo de los juegos de bloques: una capa plana de losas blancas a la altura del
-- mar de nubes que se desplaza despacio hacia el oeste y da la vuelta sin fin. Solo existe
-- en el cliente (no cuesta nada al servidor) y se mueve todo de golpe con BulkMoveTo.
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared.Config.World)

local CloudController = {}

local CELL = 48          -- tamaño de cada casilla de nube
local SPAN = 3000        -- lo que mide el dibujo, que se repite en X
local HALF_Z = 1500
local SPEED = 4          -- studs por segundo
local THICK = 10

local parts, bases, cframes = {}, {}, {}

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "NubesCliente"
	local y = (World.Sky.CLOUD_BOTTOM + World.Sky.CLOUD_TOP) / 2
	local cols, rows = SPAN // CELL, (HALF_Z * 2) // CELL
	local function cloudy(i, j)
		-- forma de bloques: ruido grueso y alguna casilla suelta
		local n = math.noise((i % cols) / 7.3, j / 7.3, 4.2) + math.noise((i % cols) / 2.1, j / 2.1, 9.7) * 0.25
		return n > 0.12
	end
	for j = 0, rows - 1 do
		local i = 0
		while i < cols do
			if cloudy(i, j) then
				local w = 1
				while i + w < cols and w < 12 and cloudy(i + w, j) do
					w += 1
				end
				local part = Instance.new("Part")
				part.Name = "Nube"
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.Material = Enum.Material.SmoothPlastic
				part.Color = Color3.fromRGB(255, 255, 255)
				part.Transparency = 0.15
				part.Size = Vector3.new(w * CELL, THICK, CELL)
				local x = -SPAN / 2 + (i + w / 2) * CELL
				local z = -HALF_Z + (j + 0.5) * CELL
				part.CFrame = CFrame.new(x, y, z)
				part.Parent = folder
				table.insert(parts, part)
				table.insert(bases, Vector3.new(x, y, z))
				i += w
			else
				i += 1
			end
		end
	end
	folder.Parent = workspace
end

function CloudController.start()
	build()
	local offset = 0
	RunService.RenderStepped:Connect(function(dt)
		offset = (offset + SPEED * dt) % SPAN
		for k, base in bases do
			local x = base.X - offset
			if x < -SPAN / 2 then
				x += SPAN
			end
			cframes[k] = CFrame.new(x, base.Y, base.Z)
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return CloudController
