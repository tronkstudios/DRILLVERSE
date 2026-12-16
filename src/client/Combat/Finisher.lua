-- Remate: matar a un enemigo siempre es ATRAVESARLO.
-- El tiempo se frena, aparece un taladro gigante de energía tras el jugador,
-- una espiral de luz lo envuelve, el jugador cruza al enemigo de lado a lado y
-- este revienta en cubos de mineral. Todos lo ven; solo quien remata tiene la
-- cámara de cine.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Fields = require(Shared.Config.Fields)
local VFX = require(script.Parent.VFX)
local Clash = require(script.Parent.Clash)
local Poses = require(script.Parent.Poses)

local player = Players.LocalPlayer
local Finisher = {}

local PURPLE = Combat.PLAYER_ENERGY
local GOLD = Color3.fromRGB(255, 225, 120)

-- Tiempos (segundos reales) de la animación.
local CHARGE = 0.7   -- cámara lenta: crece el taladro y gira la espiral
local THRUST = 0.28  -- el jugador cruza al enemigo
local AFTER = 1.1    -- los cubos vuelan a cámara lenta y todo vuelve a la normalidad

local function mineralColors(model: Model): { Color3 }
	local colors = {}
	local field = Fields[model:GetAttribute("FieldId")]
	if field then
		for _, rock in field.rocks do
			table.insert(colors, rock.color)
		end
		table.insert(colors, field.accent)
	end
	local accent = model:GetAttribute("Accent")
	if typeof(accent) == "Color3" then
		table.insert(colors, accent)
	end
	if #colors == 0 then
		table.insert(colors, GOLD)
	end
	return colors
end

local function hide(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Transparency = 1
		elseif item:IsA("BillboardGui") or item:IsA("Light") or item:IsA("Highlight") then
			item.Enabled = false
		end
	end
end

-- Espiral de luz: bolitas de neón en hélice alrededor del eje jugador -> enemigo.
local function makeSpiral(count: number)
	local orbs = {}
	for i = 1, count do
		local color = (i % 2 == 0) and GOLD or Color3.new(1, 1, 1)
		orbs[i] = VFX.part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (0.5 + (i % 3) * 0.2),
			Color = color,
			Transparency = 0.1,
		})
		-- Cada bola deja una estela: juntas dibujan la espiral de luz.
		VFX.trail(orbs[i], i % 2 == 0 and GOLD or PURPLE, 0.6, 0.45)
	end
	return orbs
end

local function play(who: Player?, enemyModel: Model, from: Vector3, exit: Vector3)
	local pivot = enemyModel:GetPivot()
	local size = enemyModel:GetAttribute("Size") or 5
	local center = pivot.Position + Vector3.new(0, size * 0.8, 0)
	local groundY = pivot.Position.Y
	if enemyModel:FindFirstChildOfClass("Humanoid") then
		-- PvP: el atravesado es el personaje de otro jugador.
		size = 3.2
		center = pivot.Position
		groundY = pivot.Position.Y - 3
	end
	local colors = mineralColors(enemyModel)

	-- Sin jugador (muerte "ambiental"): solo revienta.
	if not who or (exit - from).Magnitude < 1 then
		hide(enemyModel)
		VFX.flash(center, Color3.new(1, 1, 1), size * 3, 0.4)
		VFX.cubeBurst(center, colors, 30, 32, groundY)
		return
	end

	local isLocal = who == player
	Poses.holdFor(who.Character, "Lunge", CHARGE + THRUST + 0.2)
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local dir = Vector3.new(exit.X - from.X, 0, exit.Z - from.Z)
	dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, -1)
	local side = Vector3.yAxis:Cross(dir)
	local axisY = center.Y
	local start = Vector3.new(from.X, axisY, from.Z)
	local finish = Vector3.new(exit.X, axisY, exit.Z)
	local total = (finish - start).Magnitude

	local drillLength = size * 2.6
	local drill = VFX.energyDrill(drillLength, size * 0.95, VFX.energyOf(who.Character))
	local orbs = makeSpiral(28)
	local camera = workspace.CurrentCamera
	local effects = {}
	local startCamera = camera.CFrame
	local startFov = camera.FieldOfView

	if isLocal then
		Clash.finisherTookCamera = true
		Clash.cameraBusy = true
		camera.CameraType = Enum.CameraType.Scriptable
		table.insert(effects, VFX.lighting("ColorCorrectionEffect", { Brightness = -0.12, Contrast = 0.5, Saturation = 0.45, TintColor = Color3.fromRGB(255, 235, 255) }))
		VFX.timeScale = 0.12
		if humanoid then
			humanoid.AutoRotate = false
		end
	end
	VFX.sound("Finisher", center)
	VFX.ring(CFrame.lookAt(start, finish), PURPLE, 2, size * 5, 0.6)
	-- La energía se concentra: anillos que se cierran sobre el jugador.
	for i = 1, 3 do
		task.delay(i * 0.13, VFX.ring, CFrame.lookAt(start, finish), i % 2 == 0 and GOLD or PURPLE, size * 6, 1, 0.35)
	end
	VFX.pillar(start + Vector3.new(0, 10, 0), PURPLE, 2.5, 36, CHARGE)
	local nextBolt = 0
	local speedGui: ScreenGui? = isLocal and VFX.gui() or nil

	local startedAt = os.clock()
	local spin = 0
	local pierced = false
	local connection
	local finished = false

	local function cleanup()
		if finished then
			return
		end
		finished = true
		connection:Disconnect()
		drill:destroy()
		for _, orb in orbs do
			orb:Destroy()
		end
		for _, effect in effects do
			effect:Destroy()
		end
		if isLocal then
			VFX.timeScale = 1
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
			Clash.cameraBusy = false
			Clash.finisherTookCamera = false
			if humanoid then
				humanoid.AutoRotate = true
			end
		end
	end

	local function pierce()
		pierced = true
		hide(enemyModel)
		VFX.sound("Hit", center)
		VFX.flash(center, Color3.new(1, 1, 1), size * 5, 0.5)
		VFX.star(center, Color3.new(1, 1, 1), size * 9, 0.6)
		VFX.sparks(center, GOLD, 80, 70)
		local facing = CFrame.lookAt(center, center + dir)
		VFX.ring(facing, Color3.new(1, 1, 1), size, size * 9, 0.55)
		task.delay(0.08, VFX.ring, facing, PURPLE, size * 0.5, size * 7, 0.6)
		task.delay(0.16, VFX.ring, facing, GOLD, size * 0.5, size * 5, 0.6)
		VFX.cubeBurst(center, colors, 60, 40, groundY, dir)
		VFX.pillar(center + Vector3.new(0, 14, 0), GOLD, size * 1.2, 60, 0.8)
		VFX.scorch(Vector3.new(center.X, groundY + 0.15, center.Z), size * 3.5, 4)
		for _ = 1, 8 do
			VFX.lightning(center, center + Vector3.new(math.random(-14, 14), math.random(-2, 12), math.random(-14, 14)), math.random() < 0.5 and GOLD or PURPLE, 6, 1.8, 0.22)
		end
		for _ = 1, 10 do
			local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * size
			VFX.streak(center + offset, dir, Color3.new(1, 1, 1), size * 4, 0.3)
		end
		-- Segunda explosión, más pequeña, un instante después.
		task.delay(0.22, function()
			VFX.flash(center, GOLD, size * 3, 0.4)
			VFX.sparks(center, Color3.new(1, 1, 1), 50, 50)
			VFX.ring(CFrame.lookAt(center, center + Vector3.yAxis), GOLD, 1, size * 8, 0.5)
		end)
		-- Estela de luz del agujero que deja el taladro.
		local beam = VFX.part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(total, size * 0.7, size * 0.7),
			CFrame = CFrame.lookAt((start + finish) / 2, finish) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.new(1, 1, 1),
			Transparency = 0.2,
		})
		VFX.tween(beam, 0.7, { Size = Vector3.new(total, 0.05, 0.05), Transparency = 1 })
		task.delay(0.8, function()
			beam:Destroy()
		end)
		if isLocal then
			VFX.screenFlash(Color3.new(1, 1, 1), 0.5, 1)
			VFX.shake(1.6, 0.6)
			VFX.slam("¡ATRAVESADO!", GOLD, 1.1)
		else
			local distance = (camera.CFrame.Position - center).Magnitude
			if distance < 80 then
				VFX.shake(0.5, 0.3)
			end
		end
	end

	connection = RunService.RenderStepped:Connect(function(dt)
		local elapsed = os.clock() - startedAt
		local travel -- 0..1 a lo largo del recorrido
		local charge = math.clamp(elapsed / CHARGE, 0, 1)
		if elapsed < CHARGE then
			travel = 0
			spin += dt * (6 + charge * 40)
		else
			local t = math.clamp((elapsed - CHARGE) / THRUST, 0, 1)
			travel = t * t * (3 - 2 * t)
			spin += dt * 60
		end
		local position = start:Lerp(finish, travel)

		-- Taladro gigante: nace detrás del jugador y avanza con él.
		local back = 1 - (1 - charge) ^ 3
		local scale = 0.15 + back * 0.85 + math.sin(charge * math.pi) * 0.15
		local fade = elapsed > CHARGE + THRUST and math.clamp((elapsed - CHARGE - THRUST) / 0.45, 0, 1) or 0
		local base = position - dir * (drillLength * 0.45 * scale) + dir * travel * drillLength * 0.2
		drill:update(CFrame.lookAt(base, base + dir), scale, spin, fade)

		-- Espiral de luz que se cierra sobre la punta.
		local tipPoint = base + dir * drillLength * scale
		for i, orb in orbs do
			local t = i / #orbs
			local angle = spin * 0.6 + t * math.pi * 6
			local radius = size * (1.6 - t * 1.3) * (1.4 - charge * 0.4)
			local along = base:Lerp(tipPoint, t)
			orb.Position = along + (side * math.cos(angle) + Vector3.yAxis * math.sin(angle)) * radius
			orb.Transparency = 0.1 + fade * 0.9
		end

		-- Rayos alrededor del taladro gigante y rayas de velocidad.
		local now = os.clock()
		if fade < 1 and now >= nextBolt then
			nextBolt = now + 0.06
			local along = base + dir * drillLength * scale * math.random()
			local out = (side * (math.random() - 0.5) + Vector3.yAxis * (math.random() - 0.49)).Unit * size * 1.3 * scale
			VFX.lightning(along, along + out, math.random() < 0.5 and PURPLE or GOLD, 4, 0.6, 0.1)
			if elapsed >= CHARGE then
				VFX.streak(position + out, -dir, Color3.new(1, 1, 1), size * 3, 0.2)
				if speedGui then
					for _ = 1, 3 do
						local line = Instance.new("Frame")
						local y = math.random()
						line.Size = UDim2.new(0, math.random(120, 320), 0, math.random(2, 5))
						line.Position = UDim2.fromScale(1.05, y)
						line.BackgroundColor3 = Color3.new(1, 1, 1)
						line.BackgroundTransparency = 0.25
						line.BorderSizePixel = 0
						line.Parent = speedGui
						VFX.tween(line, 0.22, { Position = UDim2.fromScale(-0.4, y), BackgroundTransparency = 0.8 }, Enum.EasingStyle.Linear)
						task.delay(0.25, line.Destroy, line)
					end
				end
			end
		end

		-- El jugador cruza al enemigo (solo lo mueve su propio cliente).
		if isLocal and root and root:IsA("BasePart") and elapsed <= CHARGE + THRUST + 0.05 then
			local rootPos = Vector3.new(position.X, from.Y, position.Z)
			root.CFrame = CFrame.lookAt(rootPos, rootPos + dir)
			root.AssemblyLinearVelocity = Vector3.zero
		end

		if not pierced and travel >= 0.5 then
			pierce()
		end

		if isLocal then
			-- Cámara: primero cerca y baja tras el jugador, luego plano lateral amplio.
			local goal
			if elapsed < CHARGE then
				local eye = start - dir * (7 - charge * 2) + side * 5 + Vector3.new(0, 1.5 - charge, 0)
				goal = CFrame.lookAt(eye, center + Vector3.new(0, 1, 0))
			else
				local middle = (start + finish) / 2
				local eye = middle - side * (size * 2.4 + 9) + Vector3.new(0, 2, 0)
				goal = CFrame.lookAt(eye, middle:Lerp(position, 0.35))
			end
			local blend = math.clamp(elapsed / 0.25, 0, 1)
			local current = startCamera:Lerp(goal, blend)
			if elapsed >= CHARGE then
				current = camera.CFrame:Lerp(goal, math.min(dt * 14, 1))
			end
			camera.CFrame = current + VFX.shakeOffset() * 0.3
			local fovGoal = elapsed < CHARGE and (startFov - 18 * charge) or 78
			camera.FieldOfView += (fovGoal - camera.FieldOfView) * math.min(dt * 10, 1)
			-- La cámara lenta se suelta poco a poco tras el impacto.
			if pierced then
				local release = math.clamp((elapsed - CHARGE - THRUST * 0.5) / AFTER, 0, 1)
				VFX.timeScale = 0.12 + 0.88 * release ^ 2
			end
		end

		if elapsed >= CHARGE + THRUST + AFTER then
			cleanup()
		end
	end)

	-- Si quien remata se va o muere a mitad, que no se quede nada colgado.
	task.delay(CHARGE + THRUST + AFTER + 0.5, cleanup)
end

function Finisher.start(remotes)
	remotes.Finisher.OnClientEvent:Connect(function(who, enemyModel, from, exit)
		if typeof(enemyModel) ~= "Instance" or not enemyModel:IsA("Model") or typeof(from) ~= "Vector3" or typeof(exit) ~= "Vector3" then
			return
		end
		play(who, enemyModel, from, exit)
	end)
end

return Finisher
