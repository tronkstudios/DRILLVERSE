-- Primera cámara de la sesión: al aparecer por primera vez, la cámara normal (Custom) se coloca
-- detrás del jugador, mirando a la primera roca marcada de la cantera y algo más inclinada que la de
-- serie. Así la roca queda en el tercio central, por encima de la cabeza, en PC y en móvil.
-- Solo una vez: al reaparecer la cámara sigue como la dejó el jugador.
-- Tras un salto (botones TALADROS, VENDER y MINAS, rescate del agua) la cámara normal conserva su
-- giro anterior y podía quedar delante del personaje, dentro del puesto. Al detectar el salto se
-- pone detrás de él, mirando hacia donde mira, con la misma inclinación y a la distancia de serie como mucho: los sitios de
-- llegada están medidos con ella (mapa/9-llegadas). A los 20 de la primera vista quedaba al otro lado de la puerta.
-- El sitio lo publica el servidor en la aparición (atributo "Mira", MapSenderos.orientSpawn).
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local FirstView = {}

local BACK = 20 -- studs detrás de la cabeza: más lejos que los 12,5 de serie, el personaje tapa menos
local PITCH = 19 -- grados hacia abajo (la cámara de Roblox empieza a 15 y la cabeza tapaba la roca)
local NEAR_SPAWN = 16 -- si aparece lejos (otro sistema lo movió), no se toca

local function findSpawn(): SpawnLocation?
	local map = Workspace:FindFirstChild("Map")
	-- Con el Bosque Pedrusco se aparece en su campamento (BosqueBuilder).
	local bosque = map and map:FindFirstChild("Bosque")
	local camp = bosque and bosque:FindFirstChild("AparicionBosque", true)
	if camp and camp:IsA("SpawnLocation") then
		return camp
	end
	local plaza = map and map:FindFirstChild("Plaza")
	return plaza and plaza:FindFirstChildOfClass("SpawnLocation") or nil
end

-- Con la intro o el menú principal en pantalla la cámara es suya: se espera a que se pulse JUGAR.
local function waitForMenu()
	local module = script.Parent:FindFirstChild("IntroController")
	local ok, Intro = pcall(require, module)
	if not ok or type(Intro) ~= "table" or not Intro.isRunning then
		return
	end
	local from = os.clock()
	while Intro.started and not Intro.started() and os.clock() - from < 5 do
		task.wait(0.1)
	end
	while Intro.isRunning() do
		task.wait(0.1)
	end
end

local function place(character: Model)
	waitForMenu()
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

local ARRIVE = 12.5 -- la distancia de serie de Roblox: tras un viaje, nunca más lejos. Luego cada uno la aleja si quiere
local JUMP = 40 -- studs en un solo fotograma: eso no es andar ni caer, es un viaje
local SHORT = 12 -- con un viaje recién pedido basta con esto: el puesto de la misma parcela está a 25-60 studs
local asked = 0 -- hasta cuándo se espera el salto de un viaje pedido con un botón

-- Lo avisa quien pide el viaje (HudController). Sin esto, en un viaje de menos de JUMP studs la cámara
-- conservaba su giro y el puesto, con su E de vender, podía quedar a la espalda (josemi, 25-12).
function FirstView.viaje()
	asked = os.clock() + 4
end

-- El zoom lo lleva el módulo de cámara: se le da un máximo un instante y se devuelve el de antes (como en place).
local function closer(): boolean
	local player = Players.LocalPlayer
	local maxZoom, limit = player.CameraMaxZoomDistance, math.max(ARRIVE, player.CameraMinZoomDistance)
	if maxZoom <= limit then
		return false
	end
	player.CameraMaxZoomDistance = limit
	task.wait()
	if player.CameraMaxZoomDistance == limit then -- si entretanto lo ha cambiado otro (meca, práctica), manda él
		player.CameraMaxZoomDistance = maxZoom
	end
	return true
end

local function behind(root: BasePart)
	local camera = Workspace.CurrentCamera
	if camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local far = (camera.CFrame.Position - camera.Focus.Position).Magnitude > ARRIVE
	if far and closer() and (camera.CameraType ~= Enum.CameraType.Custom or not root.Parent) then
		return
	end
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.1 then
		return
	end
	local head = root.Position + Vector3.new(0, 1.5, 0)
	local offset = camera.CFrame.Position - camera.Focus.Position
	local distance = math.clamp(offset.Magnitude, 10, math.max(ARRIVE, Players.LocalPlayer.CameraMinZoomDistance))
	local pitch = math.clamp(math.asin(math.clamp(offset.Unit.Y, -1, 1)), math.rad(10), math.rad(35))
	local look = flat.Unit * math.cos(pitch) - Vector3.new(0, math.sin(pitch), 0)
	-- Con la cámara táctil no basta con mover camera.CFrame: el módulo recupera su giro al fotograma
	-- siguiente. Un fotograma en Scriptable y de vuelta a Custom hace que tome el nuevo (PC y móvil).
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(head - look * distance, head)
	task.wait()
	if camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function followJumps()
	local player = Players.LocalPlayer
	local lastRoot: BasePart? = nil
	local lastPos = Vector3.zero
	game:GetService("RunService").Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			lastRoot = nil
			return
		end
		local pos = root.Position
		if root == lastRoot and (pos - lastPos).Magnitude > (if os.clock() < asked then SHORT else JUMP) and not character:GetAttribute("OnRails") then
			asked = 0
			task.defer(behind, root)
		end
		lastRoot, lastPos = root, pos
	end)
end

function FirstView.start()
	followJumps()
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
