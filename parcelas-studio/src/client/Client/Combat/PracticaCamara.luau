-- La cámara de la práctica es la de siempre de Roblox, con tres ayudas suaves: si llevas un momento sin tocarla y
-- el rival se te sale del centro, gira despacio hasta tenerlo a la vista; mira algo hacia abajo, para que se vean
-- las marcas del suelo; y no se acerca tanto que tu personaje las tape. Mover la cámara manda siempre, y con
-- «reducir movimiento» no hace nada de esto: ni al entrar ni después se mueve sola. Al volver, el encuadre de antes.
-- El modo de cámara es el que haya elegido el jugador: Player.DevTouchCameraMode no se puede escribir desde un script.
--   Camara.start(function() return sitioDelRival end, sala)   Camara.stop(volver)   Camara.golpe(studs)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Practica = require(ReplicatedStorage:WaitForChild("Shared").Config.Practica)
local VFX = require(script.Parent.VFX)

local player = Players.LocalPlayer
local Camara = {}

local NOMBRE, REGRESO = "PracticaCamara", "PracticaCamaraRegreso"
local FIJA = 3 -- fotogramas que se sujeta un encuadre nuevo
local ALCANZA = 0.6 -- s como mucho hasta que el zoom de Roblox, que va con un muelle, llega a su distancia
local objetivo: (() -> Vector3?)? = nil
local cables: { RBXScriptConnection } = {}
local antes = nil
local tocada, empuje = -math.huge, 0
local corte, fijada = 0, false
local devuelveZoom: (() -> ())? = nil

local function quieta(): boolean
	return VFX.quiet() or player:GetAttribute("ReducirMovimiento") == true
end

local function vuelta(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
-- Cuánto girar en este fotograma para que `error` baje hasta `margen` (radianes). Pura, para poder probarla.
function Camara.corrige(error: number, margen: number, dt: number): number
	local C = Practica.CAMARA
	local sobra = math.max(0, math.abs(error) - margen)
	return math.sign(error) * math.min(sobra * (1 - math.exp(-C.rapidez * dt)), math.rad(C.tope) * dt)
end

local function paso(dt: number)
	local camera = workspace.CurrentCamera
	if not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local C, reducido = Practica.CAMARA, quieta()
	dt = math.min(dt, 1 / 15)
	local rival = objetivo and objetivo()
	if C.ayuda and rival and os.clock() - tocada > C.espera and not reducido then
		local foco = camera.Focus.Position
		local lejos = (camera.CFrame.Position - foco).Magnitude
		local pitch, yaw = camera.CFrame:ToOrientation()
		local hacia = Vector3.new(rival.X - foco.X, 0, rival.Z - foco.Z)
		local giro, baja = 0, 0
		if hacia.Magnitude > 4 then -- con el rival encima no hay hacia dónde girar
			giro = Camara.corrige(vuelta(math.atan2(-hacia.X, -hacia.Z) - yaw), math.rad(C.angulo), dt)
		end
		local tope = -math.rad(C.inclina)
		if pitch > tope then
			baja = Camara.corrige(tope - pitch, 0, dt)
		end
		if lejos > 1 and (math.abs(giro) > 1e-5 or math.abs(baja) > 1e-5) then
			local mira = CFrame.fromOrientation(pitch + baja, yaw + giro, 0)
			camera.CFrame = mira + (foco - mira.LookVector * lejos)
		end
	end
	-- Empujón al dar: solo de sitio, nunca de giro. El guion de Roblox recoloca la cámara en cada fotograma, así
	-- que no se acumula.
	if reducido then
		empuje = 0
	elseif empuje > 0.002 then
		camera.CFrame += camera.CFrame.LookVector * empuje
		empuje *= math.exp(-14 * dt)
	end
end

-- Un corte limpio: la cámara aparece ya puesta, sin girar. No basta con moverla: en táctil el guion de Roblox recupera
-- su giro, y FirstView la recoloca a tu espalda tras cada salto. Se sujeta unos fotogramas y se devuelve ya puesta.
local function encuadra(marco: CFrame, foco: CFrame, despues: (() -> ())?)
	local camera = workspace.CurrentCamera
	corte += 1
	local este = corte
	fijada = true
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame, camera.Focus = marco, foco
	task.spawn(function()
		for _ = 1, FIJA do
			task.wait()
		end
		if este ~= corte then
			return
		end
		fijada = false
		if camera.CameraType == Enum.CameraType.Scriptable then
			camera.CFrame = marco
			camera.CameraType = Enum.CameraType.Custom
		end
		if despues then
			despues()
		end
	end)
end

-- Mientras el muelle del zoom llega, la distancia se pone aquí: si no, la cámara saldría de donde estaba en la sala.
local function acompana(lejos: number, limites: () -> ())
	local este, hasta = corte, os.clock() + ALCANZA
	RunService:BindToRenderStep(REGRESO, Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		local foco = camera.Focus.Position
		if este ~= corte or os.clock() > hasta or camera.CameraType ~= Enum.CameraType.Custom
			or math.abs((camera.CFrame.Position - foco).Magnitude - lejos) < 0.05 then
			RunService:UnbindFromRenderStep(REGRESO)
			limites()
		else
			camera.CFrame = camera.CFrame.Rotation + (foco - camera.CFrame.LookVector * lejos)
		end
	end)
end

function Camara.golpe(studs: number)
	if not quieta() then
		empuje = math.max(empuje, studs)
	end
end

function Camara.start(target: () -> Vector3?, sala)
	if antes then
		return
	end
	if devuelveZoom then
		devuelveZoom()
	end
	local C, camera = Practica.CAMARA, workspace.CurrentCamera
	objetivo = target
	-- El personaje ya está en la sala, pero la cámara aún enseña lo que veías.
	antes = { min = player.CameraMinZoomDistance, max = player.CameraMaxZoomDistance, marco = camera.CFrame, foco = camera.Focus }
	if not quieta() then
		player.CameraMinZoomDistance = math.min(C.zoom, player.CameraMaxZoomDistance)
	end
	local function mano()
		tocada = os.clock()
	end
	table.insert(cables, UserInputService.InputChanged:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseMovement then
			if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then -- girando con el botón derecho o fijada
				mano()
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 and Vector2.new(input.Position.X, input.Position.Y).Magnitude > 0.2 then
			mano()
		end
	end))
	table.insert(cables, UserInputService.TouchMoved:Connect(function(_, processed)
		if not processed then
			mano()
		end
	end))
	-- El rival ya está delante (la sala se orienta como tu cámara): solo se inclina. Alejarse lo hace el zoom de Roblox.
	if fijada or camera.CameraType == Enum.CameraType.Custom then
		local cabeza, lejos = antes.foco.Position - sala.origen.Position, (antes.marco.Position - antes.foco.Position).Magnitude
		if cabeza.Magnitude > 6 then
			cabeza = Vector3.new(0, 1.5, 0)
		end
		local pitch, yaw, roll = antes.marco:ToOrientation()
		if not quieta() then
			pitch = math.min(pitch, -math.rad(C.inclina + 5))
		end
		local mira, foco = CFrame.fromOrientation(pitch, yaw, roll), sala.root.Position + cabeza
		encuadra(mira + (foco - mira.LookVector * lejos), CFrame.new(foco))
	end
	RunService:BindToRenderStep(NOMBRE, Enum.RenderPriority.Camera.Value + 1, paso)
end

-- volver = true: estás otra vez donde entraste, así que se ve lo mismo que entonces.
function Camara.stop(volver: boolean?)
	if not antes then
		return
	end
	RunService:UnbindFromRenderStep(NOMBRE)
	for _, cable in cables do
		cable:Disconnect()
	end
	table.clear(cables)
	local a, camera = antes, workspace.CurrentCamera
	antes, objetivo, empuje, tocada = nil, nil, 0, -math.huge
	-- La distancia la lleva el guion de Roblox: vuelve a la de antes si un momento no se le deja otra.
	local lejos = math.clamp((a.marco.Position - a.foco.Position).Magnitude, a.min, a.max)
	player.CameraMinZoomDistance = lejos
	player.CameraMaxZoomDistance = lejos
	local limites
	function limites()
		if devuelveZoom == limites then
			devuelveZoom = nil
			player.CameraMaxZoomDistance = a.max
			player.CameraMinZoomDistance = a.min
		end
	end
	devuelveZoom = limites
	if volver and (fijada or camera.CameraType == Enum.CameraType.Custom) then
		encuadra(a.marco, a.foco, function()
			acompana(lejos, limites)
		end)
		return
	end
	if fijada then
		corte += 1
		fijada = false
		camera.CameraType = Enum.CameraType.Custom
	end
	task.delay(0.1, limites)
end

return Camara
