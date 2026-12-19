-- Primera cámara de la sesión: al aparecer por primera vez, la cámara normal (Custom) se coloca
-- detrás del jugador, mirando a la primera roca marcada de la cantera y algo más inclinada que la de
-- serie. Así la roca queda en el tercio central, por encima de la cabeza, en PC y en móvil.
-- Solo una vez: al reaparecer o al volver de un viaje la cámara sigue como la dejó el jugador.
-- El sitio lo publica el servidor en la aparición (atributo "Mira", MapSenderos.orientSpawn).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local FirstView = {}

local BACK = 20 -- studs detrás de la cabeza: más lejos que los 12,5 de serie, el personaje tapa menos
local PITCH = 19 -- grados hacia abajo (la cámara de Roblox empieza a 15 y la cabeza tapaba la roca)
local NEAR_SPAWN = 16 -- si aparece lejos (otro sistema lo movió), no se toca

local function findSpawn(): SpawnLocation?
	local map = Workspace:FindFirstChild("Map")
	local plaza = map and map:FindFirstChild("Plaza")
	return plaza and plaza:FindFirstChildOfClass("SpawnLocation") or nil
end

local function place(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local spawn = findSpawn()
	local target = spawn and spawn:GetAttribute("Mira")
	if not root or not humanoid or typeof(target) ~= "Vector3" then
		return
	end
	if (root.Position - spawn.Position).Magnitude > NEAR_SPAWN then
		return
	end
	local camera = Workspace.CurrentCamera
	-- El módulo de cámara recoloca la cámara al aparecer: se espera a que tome al personaje.
	local deadline = os.clock() + 3
	while camera.CameraSubject ~= humanoid and os.clock() < deadline do
		task.wait()
	end
	task.wait(0.15)
	if camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local head = root.Position + Vector3.new(0, 1.5, 0)
	local flat = Vector3.new(target.X - head.X, 0, target.Z - head.Z)
	if flat.Magnitude < 1 then
		return
	end
	-- La cámara normal siempre centra la cabeza: lo que se elige es hacia dónde mira y cuánto baja.
	-- Mirando a la roca y PITCH grados hacia abajo, la roca sale por encima de la cabeza, en el
	-- tercio central (medido en PC a 1096x452: roca al 38 % de alto y la cabeza al 47 %).
	-- El zoom lo lleva el módulo de cámara: se le da un mínimo un instante y se devuelve el de antes.
	local player = Players.LocalPlayer
	local minZoom = player.CameraMinZoomDistance
	player.CameraMinZoomDistance = math.max(minZoom, BACK)
	task.wait()
	player.CameraMinZoomDistance = minZoom
	local pitch = math.rad(PITCH)
	local look = flat.Unit * math.cos(pitch) - Vector3.new(0, math.sin(pitch), 0)
	camera.CFrame = CFrame.lookAt(head - look * BACK, head)
end

function FirstView.start()
	local player = Players.LocalPlayer
	local done = false
	local function onCharacter(character)
		if done then
			return
		end
		done = true
		task.spawn(place, character)
	end
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
end

return FirstView
