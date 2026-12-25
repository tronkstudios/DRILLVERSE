-- Lo que hace legible el combate contra enemigos: avisos en el suelo de los
-- ataques de área y de línea (rojo y liso = se puede parar, naranja y con dientes = hay que
-- apartarse), las brocas que disparan y la barra de vida de los jefes. El dibujo está en AtaquesEnemigos.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local VFX = require(script.Parent.VFX)
local AvisoAtaque = require(script.Parent.AvisoAtaque)
local Ataques = require(script.Parent.AtaquesEnemigos)

local player = Players.LocalPlayer
local Telegraphs = {}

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
	local circle = shape == "circle"
	if circle and typeof(fixed) == "Vector3" and model:GetAttribute("Attack") ~= "Burrow" then
		AvisoAtaque.zona(fixed, a, duration) -- segunda onda del pisotón doble: llega con el enemigo ya quieto
	end
	local place = typeof(fixed) == "Vector3" and fixed or nil
	local burrow = model:GetAttribute("Attack") == "Burrow"
	table.insert(marks, {
		model = model, circle = circle, radius = a, wave = circle and place ~= nil and not burrow,
		start = os.clock(), duration = math.max(duration, 0.05),
		-- El enemigo no se mueve mientras prepara un golpe de área: el círculo se queda donde sale.
		draw = if circle then Ataques.circulo(place or model:GetPivot().Position, a, unblockable == true, burrow) else Ataques.carril(a, b or 4, (b or 4) < 3),
	})
end

local function updateMarks(now: number)
	for i = #marks, 1, -1 do
		local mark = marks[i]
		local alpha = (now - mark.start) / mark.duration
		local model = mark.model
		local gone = not model.Parent or model:GetAttribute("State") == "Dying" or model:GetAttribute("State") == "Stagger"
		if alpha >= 1 or gone then
			if not gone and mark.wave then
				-- Segunda onda del pisotón doble: el enemigo ya descansa y nadie más la dibuja.
				Ataques.onda(mark.draw.center, mark.radius, ORANGE, true)
				VFX.sound("Slam", mark.draw.center)
			end
			mark.draw:quita()
			table.remove(marks, i)
			continue
		end
		local pivot = model:GetPivot()
		local look = Vector3.new(pivot.LookVector.X, 0, pivot.LookVector.Z)
		look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
		mark.draw:pinta(CFrame.lookAt(pivot.Position, pivot.Position + look), math.clamp(alpha, 0, 1), now)
	end
end

------------------------------------------------------------------ PROYECTILES
local function onProjectile(action, id, position, dir, speed, life, reflected)
	if action == "spawn" and typeof(position) == "Vector3" and typeof(dir) == "Vector3" then
		local color = reflected and Combat.PLAYER_ENERGY or Combat.ENEMY_ENERGY
		shots[id] = { draw = Ataques.broca(position, dir, color), dir = dir, speed = speed, dieAt = os.clock() + (life or 2) + 0.5, color = color }
		if reflected then
			VFX.flash(position, color, 7, 0.2)
			VFX.star(position, Color3.new(1, 1, 1), 12, 0.25)
			VFX.slam("¡DEVUELTA!", GOLD, 0.6, 0.42)
		end
	elseif action == "end" then
		local shot = shots[id]
		if shot then
			shots[id] = nil
			Ataques.impacto(typeof(position) == "Vector3" and position or shot.draw.at, shot.dir, shot.color)
			shot.draw:quita()
		end
	end
end

local function updateShots(dt: number, now: number)
	for id, shot in shots do
		if now >= shot.dieAt then
			shot.draw:quita()
			shots[id] = nil
		else
			shot.draw:mueve(shot.draw.at + shot.dir * shot.speed * dt, dt)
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
		Ataques.paso(dt, now)
		slow += dt
		if slow >= 0.2 then
			slow = 0
			updateBossUi(folder)
		end
	end)
end

return Telegraphs
