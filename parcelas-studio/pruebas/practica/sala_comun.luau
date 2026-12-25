-- Lo común a las pruebas de la sala: suelo, andar, cámara de Roblox, mezclador, moldes y teclas.
SUSTITUTOS["shared/Config/Combate"] = { ON = false, PRACTICA = true }
SONIDOS = {}
SUSTITUTOS["client/Controllers/SoundController"] = setmetatable({
	audible = function() return true end, hasSample = function() return true end,
	play = function(name) SONIDOS[name] = (SONIDOS[name] or 0) + 1 return true end,
}, { __index = function(_, k) return if k == "sfxOutput" then nil else function() end end })
DICHO = {}
SUSTITUTOS["client/Controllers/Toasts"] = { show = function(text) table.insert(DICHO, text) end }
local V = Vector3.new
local U, UIS = Enum.UserInputType, game:GetService("UserInputService")
local Practica = CARGA("shared/Config/Practica")
MEDIDA = function(o, key)
	if key == "AbsolutePosition" then return Vector2.zero end
	return if o:IsA("ScreenGui") then PANTALLA else Vector2.new(o.Size.X.Offset, o.Size.Y.Offset)
end
PANTALLA = Vector2.new(1280, 662)

-- Los moldes del juego (Talla): con ellos un taladro de energía son 3 piezas, no 71.
local moldes = Instance.new("Folder")
moldes.Name, moldes.Parent = "TallasDrillverse", game:GetService("ReplicatedStorage")
for _, name in { "Rosca", "Broca", "Roca", "Cristal", "Bola", "Cilindro" } do
	local m = Instance.new("Part")
	m.Name, m.Parent = name, moldes
end
-- Suelo del mundo de prueba, y andar como en Roblox: la velocidad mueve, el humanoide manda si no hay impulso.
local tierra = Instance.new("Part")
tierra.Name, tierra.Anchored, tierra.Size, tierra.CFrame, tierra.Parent = "Tierra", true, V(400, 2, 400), CFrame.new(0, -1, 0), workspace
CENTRO = nil
-- La pieza que pondría el mapa: invisible, con la cara de abajo en el suelo, mirando hacia quien llega.
function PUERTA(cf)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.Transparency, p.Size, p.CFrame = "PracticaEntrada", true, false, 1, Vector3.one, cf or CFrame.new(10, 0.5, 14) * CFrame.Angles(0, math.pi, 0)
	p.Parent = workspace
	p:AddTag("PracticaEntrada")
	return p
end
FISICA = function(dt)
	local c = JUGADOR.Character
	local root, h = c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
	if not root then return end
	local v = root.AssemblyLinearVelocity
	local goal = h.MoveDirection * h.WalkSpeed
	c:PivotTo(root.CFrame + V(v.X, 0, v.Z) * dt)
	if h.AutoRotate and h.MoveDirection.Magnitude > 0.1 then
		c:PivotTo(CFrame.lookAt(root.Position, root.Position + h.MoveDirection))
	end
	-- Los muros de la sala (el doble no tiene choques).
	local sala = workspace:FindFirstChild("PracticaCombate")
	if sala and CENTRO and math.abs(root.Position.Y - CENTRO.Y) < 20 then
		local d = V(root.Position.X - CENTRO.X, 0, root.Position.Z - CENTRO.Z)
		if d.Magnitude > Practica.SALA.limite and d.Magnitude < Practica.SALA.limite + 12 then
			c:PivotTo(root.CFrame - d.Unit * (d.Magnitude - Practica.SALA.limite))
		end
	end
	root.AssemblyLinearVelocity = V(v.X + (goal.X - v.X) * math.min(1, dt * 12), 0, v.Z + (goal.Z - v.Z) * math.min(1, dt * 12))
end
-- El guion de cámara de Roblox: se queda con el giro y recoloca el sitio, a la distancia que dejan los dos topes. La
-- distancia va con el muelle de su ZoomController (4,5 Hz, sin rebote). En Scriptable no toca nada.
ZOOM = 14
local muelle, ritmo = 14, 0
CAMARA = function(dt)
	local c, camera = JUGADOR.Character, workspace.CurrentCamera
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root and camera.CameraType == Enum.CameraType.Custom then
		ZOOM = math.clamp(ZOOM, JUGADOR.CameraMinZoomDistance, JUGADOR.CameraMaxZoomDistance)
		local paso, falta = 4.5 * 2 * math.pi * dt, ZOOM - muelle
		local baja = math.exp(-paso)
		muelle, ritmo = ZOOM + (ritmo * dt - falta * (paso + 1)) * baja, ((falta * paso / dt - ritmo) * paso + ritmo) * baja
		if muelle > JUGADOR.CameraMaxZoomDistance or muelle < 0.5 then
			muelle, ritmo = math.clamp(muelle, 0.5, JUGADOR.CameraMaxZoomDistance), 0
		end
		local zoom = muelle
		local focus, look = root.Position + V(0, 1.5, 0), camera.CFrame.LookVector
		camera.Focus = CFrame.new(focus)
		camera.CFrame = CFrame.lookAt(focus - look * zoom, focus)
	end
end

function TECLA(code, down)
	local input = { KeyCode = code, UserInputType = if string.find(code.Name, "Button") or string.find(code.Name, "DPad") then U.Gamepad1 else U.Keyboard, Position = Vector3.zero }
	if down then UIS.InputBegan:Fire(input, false) else UIS.InputEnded:Fire(input, false) end
end
function TOCA(code, seconds)
	TECLA(code, true)
	CORRE(seconds or 0.05)
	TECLA(code, false)
end

-- Mientras corre fn, el mayor número de piezas de efectos vivas y de conexiones.
function PICO(fn)
	local VFX = CARGA("client/Combat/VFX")
	local piezas, cables = 0, 0
	local paso = PASO
	PASO = function(dt)
		paso(dt)
		piezas, cables = math.max(piezas, #VFX.folder():GetChildren()), math.max(cables, CONEXIONES)
	end
	fn()
	PASO = paso
	return piezas, cables
end
