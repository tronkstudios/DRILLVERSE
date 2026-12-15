-- Nubes al estilo de los juegos de bloques: nubes sueltas, planas y hechas de casillas,
-- con cielo entre ellas, que se desplazan despacio hacia el oeste y dan la vuelta sin fin. Solo existe
-- en el cliente (no cuesta nada al servidor) y se mueve todo de golpe con BulkMoveTo.
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared.Config.World)

local CloudController = {}

local CELL = 32          -- tamaño de cada casilla de nube
local HEIGHT = 340       -- por encima de los montes; se ven desde el suelo
local SPAN = 3000        -- lo que mide el dibujo, que se repite en X
local HALF_Z = 1500
local SPEED = 4          -- studs por segundo
local THICK = 12

local parts, bases, cframes = {}, {}, {}

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "NubesCliente"
	local y = HEIGHT
	local cols, rows = SPAN // CELL, (HALF_Z * 2) // CELL
	local function cloudy(i, j)
		-- nubes sueltas de unas 4 a 14 casillas, con mucho cielo entre ellas
		local n = math.noise((i % cols) / 5.3, j / 5.3, 4.2) + math.noise((i % cols) / 1.7, j / 1.7, 9.7) * 0.18
		return n > 0.3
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
				part.Transparency = 0.1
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
