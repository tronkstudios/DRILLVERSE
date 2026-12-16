-- Lo que hace legible el combate contra enemigos: avisos en el suelo de los
-- ataques de área y de línea (rojo = se puede parar, naranja = hay que
-- apartarse), las brocas que disparan y la barra de vida de los jefes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local VFX = require(script.Parent.VFX)

local player = Players.LocalPlayer
local Telegraphs = {}

local RED = Color3.fromRGB(255, 60, 60)
local ORANGE = Color3.fromRGB(255, 150, 30)
local GOLD = Color3.fromRGB(255, 205, 60)

local marks = {}       -- avisos activos
local shots = {}       -- [id] = { part, dir, speed, dieAt }
local bossUi = nil
local bossModel: Model? = nil

------------------------------------------------------------------ AVISOS
-- shape "circle": a = radio. shape "line": a = largo, b = ancho (sale del
-- enemigo hacia donde mira). Sin posición fija, el aviso sigue al enemigo.
local function onTelegraph(model, shape, duration, a, b, fixed, unblockable)
	if typeof(model) ~= "Instance" or type(duration) ~= "number" or type(a) ~= "number" then
		return
	end
	local color = unblockable and ORANGE or RED
	local circle = shape == "circle"
	local props = { Color = color, Transparency = 0.82, Material = Enum.Material.Neon }
	local outer = VFX.part(props)
	local inner = VFX.part({ Color = color, Transparency = 0.55, Material = Enum.Material.Neon })
	if circle then
		outer.Shape = Enum.PartType.Cylinder
		inner.Shape = Enum.PartType.Cylinder
		outer.Size = Vector3.new(0.2, a * 2, a * 2)
	else
		outer.Size = Vector3.new(b or 4, 0.2, a)
	end
	table.insert(marks, {
		model = model, circle = circle, a = a, b = b or 4,
		fixed = typeof(fixed) == "Vector3" and fixed or nil,
		start = os.clock(), duration = math.max(duration, 0.05),
		outer = outer, inner = inner, color = color,
	})
end

local function updateMarks(now: number)
	for i = #marks, 1, -1 do
		local mark = marks[i]
		local alpha = (now - mark.start) / mark.duration
		local model = mark.model
		local gone = not model.Parent or model:GetAttribute("State") == "Dying" or model:GetAttribute("State") == "Stagger"
		if alpha >= 1 or gone then
			if not gone and mark.circle then
				-- Estalla al terminar.
				local center = mark.outer.Position
				VFX.ring(CFrame.lookAt(center, center + Vector3.yAxis), mark.color, mark.a * 0.6, mark.a * 2.1, 0.3)
			end
			mark.outer:Destroy()
			mark.inner:Destroy()
			table.remove(marks, i)
			continue
		end
		local pivot = model:GetPivot()
		local origin = mark.fixed or pivot.Position
		local up = Vector3.new(0, 0.2, 0)
		if mark.circle then
			local turn = CFrame.Angles(0, 0, math.pi / 2)
			mark.outer.CFrame = CFrame.new(origin + up) * turn
			local radius = mark.a * math.clamp(alpha, 0.02, 1)
			mark.inner.Size = Vector3.new(0.25, radius * 2, radius * 2)
			mark.inner.CFrame = CFrame.new(origin + up * 1.2) * turn
		else
			local look = Vector3.new(pivot.LookVector.X, 0, pivot.LookVector.Z)
			look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
			mark.outer.CFrame = CFrame.lookAt(origin + up + look * mark.a / 2, origin + up + look * mark.a)
			local length = mark.a * math.clamp(alpha, 0.02, 1)
			mark.inner.Size = Vector3.new(mark.b, 0.25, length)
			mark.inner.CFrame = CFrame.lookAt(origin + up * 1.2 + look * length / 2, origin + up * 1.2 + look * mark.a)
		end
	end
end

------------------------------------------------------------------ PROYECTILES
local function onProjectile(action, id, position, dir, speed, life, reflected)
	if action == "spawn" and typeof(position) == "Vector3" and typeof(dir) == "Vector3" then
		local color = reflected and Combat.PLAYER_ENERGY or Combat.ENEMY_ENERGY
		local part = VFX.part({
			Size = Vector3.new(1.1, 1.1, 3.2), Color = color,
			CFrame = CFrame.lookAt(position, position + dir),
		})
		VFX.trail(part, color, 1.1, 0.25)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 10
		light.Parent = part
		shots[id] = { part = part, dir = dir, speed = speed, dieAt = os.clock() + (life or 2) + 0.5, spin = 0, color = color }
		VFX.flash(position, color, reflected and 7 or 4, 0.2)
		if reflected then
			VFX.star(position, Color3.new(1, 1, 1), 12, 0.25)
			VFX.slam("¡DEVUELTA!", GOLD, 0.6, 0.42)
		end
	elseif action == "end" then
		local shot = shots[id]
		if shot then
			shots[id] = nil
			local at = typeof(position) == "Vector3" and position or shot.part.Position
			VFX.sparks(at, shot.color, 14, 30)
			VFX.flash(at, shot.color, 4, 0.15)
			shot.part:Destroy()
		end
	end
end

local function updateShots(dt: number, now: number)
	for id, shot in shots do
		if now >= shot.dieAt then
			shot.part:Destroy()
			shots[id] = nil
		else
			shot.spin += dt * 30
			local position = shot.part.Position + shot.dir * shot.speed * dt
			shot.part.CFrame = CFrame.lookAt(position, position + shot.dir) * CFrame.Angles(0, 0, shot.spin)
		end
	end
end

------------------------------------------------------------------ JEFES
-- La barra y el contador del jefe van en su propia pantalla, por debajo de los
-- paneles del juego (altar, tienda, misiones...), para no taparlos.
local function bossGui(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "BossHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 0
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

local function buildBossUi()
	local hud = bossGui()
	local frame = Instance.new("Frame")
	frame.Name = "BossBar"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 200)
	frame.Size = UDim2.new(0.46, 0, 0, 46)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = hud
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0, 24)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = GOLD
	name.TextStrokeTransparency = 0
	name.Parent = frame
	local bar = Instance.new("Frame")
	bar.Position = UDim2.new(0, 0, 0, 26)
	bar.Size = UDim2.new(1, 0, 0, 18)
	bar.BackgroundColor3 = Color3.fromRGB(30, 20, 40)
	bar.BorderSizePixel = 0
	bar.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 70, 70)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	corner:Clone().Parent = fill
	-- Marcas de cambio de fase.
	for _, at in Combat.BOSS.phaseAt do
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0)
		tick.Position = UDim2.fromScale(at, 0)
		tick.Size = UDim2.new(0, 3, 1, 0)
		tick.BackgroundColor3 = Color3.new(1, 1, 1)
		tick.BorderSizePixel = 0
		tick.ZIndex = 3
		tick.Parent = bar
	end
	-- Contador hacia el próximo jefe (solo en las zonas que tienen uno).
	local progress = Instance.new("TextLabel")
	progress.Name = "BossProgress"
	progress.AnchorPoint = Vector2.new(0.5, 0)
	progress.Position = UDim2.new(0.5, 0, 0, 180)
	progress.Size = UDim2.new(0.3, 0, 0, 18)
	progress.BackgroundTransparency = 1
	progress.Font = Enum.Font.FredokaOne
	progress.TextScaled = true
	progress.TextColor3 = GOLD
	progress.TextStrokeTransparency = 0.3
	progress.Visible = false
	progress.Parent = hud
	return { frame = frame, name = name, fill = fill, progress = progress }
end

local function updateBossUi(folder: Instance)
	local ui = bossUi
	local fieldId = player:GetAttribute("CombatField") or 0
	local boss = bossModel
	if boss and (not boss.Parent or boss:GetAttribute("State") == "Dying") then
		bossModel = nil
		boss = nil
	end
	local mine = boss ~= nil and boss:GetAttribute("FieldId") == fieldId
	ui.frame.Visible = mine and not player:GetAttribute("Cinematic")
	if boss and mine then
		local hp = boss:GetAttribute("HP") or 0
		local maxHp = math.max(boss:GetAttribute("MaxHP") or 1, 1)
		ui.name.Text = string.format("%s  ·  Fase %d", boss:GetAttribute("EnemyName") or "Jefe", boss:GetAttribute("Phase") or 1)
		ui.fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	end
	local progress = folder:GetAttribute("Boss" .. fieldId)
	local def = Combat.Bosses[fieldId]
	if def and type(progress) == "number" and progress >= 0 and progress <= 1 and not mine then
		ui.progress.Visible = not player:GetAttribute("Cinematic")
		ui.progress.Text = string.format("Jefe %s: %d/%d", def.name, math.floor(progress * Combat.BOSS.killsToSummon + 0.5), Combat.BOSS.killsToSummon)
	else
		ui.progress.Visible = false
	end
end

local function onBoss(action, fieldId, model, extra)
	local here = (player:GetAttribute("CombatField") or 0) == fieldId
	local def = Combat.Bosses[fieldId]
	local name = def and def.name or "Jefe"
	if action == "start" then
		if typeof(model) == "Instance" and model:IsA("Model") then
			bossModel = model
		end
		if here then
			VFX.slam("JEFE: " .. string.upper(name), GOLD, 2.2)
			VFX.shake(1.2, 1.4)
			VFX.screenFlash(GOLD, 0.6, 0.35)
			VFX.sound("Quake")
		end
	elseif action == "phase" and here then
		VFX.slam("¡FASE " .. tostring(extra) .. "!", Color3.fromRGB(255, 90, 60), 1.4)
		VFX.shake(1, 0.9)
		if typeof(model) == "Instance" and model:IsA("Model") then
			local at = model:GetPivot().Position
			local size = model:GetAttribute("Size") or 12
			VFX.pillar(at + Vector3.new(0, size * 2, 0), Color3.fromRGB(255, 90, 60), size, size * 5, 1)
			for i = 0, 2 do
				task.delay(i * 0.35, VFX.ring, CFrame.lookAt(at + Vector3.new(0, 0.5, 0), at + Vector3.new(0, 5, 0)), Color3.fromRGB(255, 90, 60), size, size * 5, 0.7)
			end
		end
	elseif action == "end" then
		if bossModel == model then
			bossModel = nil
		end
		if here and extra == true then
			VFX.slam("¡" .. string.upper(name) .. " DERROTADO!", GOLD, 2.4)
			VFX.screenFlash(Color3.new(1, 1, 1), 0.8, 0.5)
		end
	end
end

function Telegraphs.start(remotes)
	bossUi = buildBossUi()
	remotes.Telegraph.OnClientEvent:Connect(onTelegraph)
	remotes.Projectile.OnClientEvent:Connect(onProjectile)
	remotes.Boss.OnClientEvent:Connect(onBoss)
	local folder = remotes.Parent
	-- Si entras con un jefe ya en pie, se le encuentra por su atributo.
	local enemyFolder = workspace:FindFirstChild("CombatEnemies")
	if enemyFolder then
		for _, model in enemyFolder:GetChildren() do
			if model:IsA("Model") and model:GetAttribute("Boss") then
				bossModel = model
			end
		end
	end
	local slow = 0
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		updateMarks(now)
		updateShots(dt, now)
		slow += dt
		if slow >= 0.2 then
			slow = 0
			updateBossUi(folder)
		end
	end)
end

return Telegraphs
