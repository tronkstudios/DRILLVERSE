-- Habilidades especiales (cliente): una por taladro, con su botón, su tiempo
-- de recarga y su efecto. El daño lo decide el servidor.
--   Tecla R, botón Y del mando o el botón de la pantalla.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local CombatFormulas = require(Shared.CombatFormulas)
local VFX = require(script.Parent.VFX)
local Clash = require(script.Parent.Clash)
local Poses = require(script.Parent.Poses)

local player = Players.LocalPlayer
local Abilities = {}

local remotes
local lastUse = -math.huge
local ui = {}
local WHITE = Color3.new(1, 1, 1)

-- Estilo del taladro que lleva un personaje (o el de por defecto).
function Abilities.styleOf(character: Model?)
	if character then
		for _, item in character:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("DrillId") then
				return CombatFormulas.drillStyle(item:GetAttribute("DrillId")), true
			end
		end
	end
	return CombatFormulas.drillStyle(1), false
end

local function groundBelow(position: Vector3): Vector3
	return Vector3.new(position.X, position.Y - 2.9, position.Z)
end

-- Anima algo cada frame durante `time` segundos: fn(alpha 0..1). Al acabar, done().
local function animate(time: number, fn: (number) -> (), done: (() -> ())?)
	local startedAt = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - startedAt) / time, 0, 1)
		fn(alpha)
		if alpha >= 1 then
			connection:Disconnect()
			if done then
				done()
			end
		end
	end)
end

local function near(position: Vector3, distance: number): boolean
	return (workspace.CurrentCamera.CFrame.Position - position).Magnitude < distance
end

------------------------------------------------------------------ EFECTOS
local effects = {}

-- Golpe Sísmico: ondas por el suelo, columnas de cascotes y grieta.
function effects.Quake(who: Player, def, origin: Vector3, _dir: Vector3, _points, color: Color3)
	local floor = groundBelow(origin)
	local up = CFrame.lookAt(floor + Vector3.new(0, 0.3, 0), floor + Vector3.new(0, 5, 0))
	for i = 0, 2 do
		task.delay(i * 0.09, VFX.ring, up, i == 1 and WHITE or color, 2, def.radius * 2.2, 0.5)
	end
	VFX.scorch(floor + Vector3.new(0, 0.15, 0), def.radius * 1.6, 3.5)
	VFX.dust(floor, Color3.fromRGB(150, 120, 90), 50)
	VFX.flash(floor, color, 9, 0.3)
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2
		local spot = floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * def.radius * 0.7
		task.delay(0.08, function()
			VFX.pillar(spot + Vector3.new(0, 4, 0), color, 1.6, 12, 0.45)
			VFX.cubeBurst(spot, { Color3.fromRGB(120, 95, 70), Color3.fromRGB(90, 75, 60), color }, 4, 26, floor.Y)
		end)
	end
	if who == player or near(origin, 60) then
		VFX.shake(who == player and 1.3 or 0.6, 0.5)
	end
end

-- Taladro de energía que recorre una línea (Embestida y Giga Taladro).
local function drillRun(who: Player, def, origin: Vector3, dir: Vector3, color: Color3, radius: number, length: number, time: number)
	local drill = VFX.energyDrill(length, radius, color)
	local distance = def.dash or def.length
	local nextFx = 0
	animate(time, function(alpha)
		local eased = 1 - (1 - alpha) ^ 2
		local base = origin + dir * (distance * eased - length * 0.3)
		drill:update(CFrame.lookAt(base, base + dir), 0.6 + alpha * 0.4, alpha * 50, math.max(alpha - 0.75, 0) * 4)
		local now = os.clock()
		if now >= nextFx then
			nextFx = now + 0.05
			local tip = base + dir * length
			VFX.ring(CFrame.lookAt(tip, tip + dir), color, radius * 0.5, radius * 3.5, 0.3)
			local out = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * radius * 3
			VFX.lightning(tip, tip + out, color, 4, radius * 0.4, 0.12)
			VFX.streak(base + out * 0.5, -dir, WHITE, radius * 5, 0.2)
			VFX.dust(groundBelow(tip), Color3.fromRGB(190, 180, 200), 5)
		end
	end, function()
		drill:destroy()
		local finish = origin + dir * distance
		VFX.flash(finish, color, radius * 7, 0.4)
		VFX.star(finish, WHITE, radius * 12, 0.4)
		VFX.sparks(finish, color, 50, 55)
	end)
	if who == player then
		VFX.shake(radius * 0.5, time + 0.2)
		VFX.fovPunch(radius * 4, time + 0.25)
	end
end

function effects.Charge(who: Player, def, origin: Vector3, dir: Vector3, _points, color: Color3)
	drillRun(who, def, origin, dir, color, 1.4, 6, 0.3)
end

function effects.Giga(who: Player, def, origin: Vector3, dir: Vector3, _points, color: Color3)
	VFX.pillar(origin + Vector3.new(0, 14, 0), color, 4, 60, 0.6)
	for i = 1, 3 do
		task.delay(i * 0.05, VFX.ring, CFrame.lookAt(origin, origin + dir), i % 2 == 0 and WHITE or color, 12, 2, 0.3)
	end
	drillRun(who, def, origin, dir, color, 4.5, 18, 0.55)
	task.delay(0.55, function()
		local finish = origin + dir * def.length
		VFX.pillar(finish + Vector3.new(0, 16, 0), WHITE, 6, 70, 0.8)
		VFX.scorch(groundBelow(finish), 18, 4)
		for _ = 1, 8 do
			VFX.lightning(finish, finish + Vector3.new(math.random(-16, 16), math.random(0, 14), math.random(-16, 16)), color, 6, 2, 0.22)
		end
		if who == player then
			VFX.screenFlash(WHITE, 0.4, 0.6)
		end
	end)
end

-- Cadena Eléctrica: rayos que saltan de enemigo en enemigo.
function effects.Chain(who: Player, _def, origin: Vector3, dir: Vector3, points: { Vector3 }, color: Color3)
	local tip = VFX.drillTip(who.Character)
	local from = tip and tip.Position or origin
	VFX.flash(from, color, 5, 0.25)
	if #points == 0 then
		-- Sin objetivos: chispazo hacia delante.
		for _ = 1, 3 do
			VFX.lightning(from, from + dir * 10 + Vector3.new(math.random(-3, 3), math.random(-1, 4), math.random(-3, 3)), color, 6, 1.2, 0.18)
		end
		return
	end
	for index, point in points do
		local start = from
		task.delay((index - 1) * 0.09, function()
			for _ = 1, 3 do
				VFX.lightning(start, point, color, 7, 1.1, 0.2)
			end
			VFX.flash(point, color, 8, 0.3)
			VFX.star(point, WHITE, 12, 0.3)
			VFX.sparks(point, color, 30, 40)
			VFX.pillar(point + Vector3.new(0, 6, 0), color, 1.2, 18, 0.35)
		end)
		from = point
	end
	if who == player then
		VFX.shake(0.7, 0.4)
	end
end

-- Torbellino: dos taladros de energía orbitan al jugador.
function effects.Whirl(who: Player, def, origin: Vector3, _dir: Vector3, _points, color: Color3)
	local time = (def.ticks or 1) * (def.interval or 0.3) + 0.2
	local drills = { VFX.energyDrill(def.radius * 0.8, 1.3, color), VFX.energyDrill(def.radius * 0.8, 1.3, WHITE:Lerp(color, 0.5)) }
	local nextRing = 0
	animate(time, function(alpha)
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		local center = root and root:IsA("BasePart") and root.Position or origin
		local angle = alpha * math.pi * 2 * 3.5
		for index, drill in drills do
			local a = angle + (index - 1) * math.pi
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			drill:update(CFrame.lookAt(center + out * 1.5, center + out * 10), math.sin(alpha * math.pi) * 0.9 + 0.2, alpha * 60, math.max(alpha - 0.8, 0) * 5)
		end
		local now = os.clock()
		if now >= nextRing then
			nextRing = now + 0.12
			local floor = groundBelow(center)
			VFX.ring(CFrame.lookAt(floor + Vector3.new(0, 0.4, 0), floor + Vector3.new(0, 5, 0)), color, 3, def.radius * 2.1, 0.35)
			VFX.dust(floor, Color3.fromRGB(190, 180, 200), 10)
			local a = math.random() * math.pi * 2
			VFX.streak(center + Vector3.new(math.cos(a), 0, math.sin(a)) * def.radius * 0.5, Vector3.new(-math.sin(a), 0.1, math.cos(a)), color, 8, 0.2)
		end
	end, function()
		for _, drill in drills do
			drill:destroy()
		end
	end)
	if who == player then
		VFX.shake(0.5, time)
	end
end

-- Rayo Perforador: un haz de luz que lo atraviesa todo.
function effects.Laser(who: Player, def, origin: Vector3, dir: Vector3, _points, color: Color3)
	local tip = VFX.drillTip(who.Character)
	local from = tip and tip.Position or origin
	local finish = from + dir * def.length
	local middle = (from + finish) / 2
	for index, info in { { 2.6, color, 0.35 }, { 1.2, WHITE, 0 } } do
		local beam = VFX.part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(def.length, 0.2, 0.2),
			CFrame = CFrame.lookAt(middle, finish) * CFrame.Angles(0, math.rad(90), 0),
			Color = info[2],
			Transparency = info[3],
		})
		VFX.tween(beam, 0.1, { Size = Vector3.new(def.length, info[1], info[1]) })
		task.delay(0.22 + index * 0.03, function()
			VFX.tween(beam, 0.3, { Size = Vector3.new(def.length, 0.05, 0.05), Transparency = 1 })
			task.delay(0.35, beam.Destroy, beam)
		end)
	end
	VFX.flash(from, color, 8, 0.3)
	VFX.star(from, WHITE, 16, 0.35)
	VFX.flash(finish, color, 10, 0.4)
	for i = 0, 6 do
		local at = from + dir * def.length * i / 6
		task.delay(i * 0.02, VFX.ring, CFrame.lookAt(at, at + dir), color, 1, 7, 0.35)
		VFX.sparks(at, color, 8, 25)
	end
	if who == player then
		VFX.shake(0.9, 0.35)
		VFX.fovPunch(-6, 0.35)
	end
end

local function onAbilityFx(who: Player, abilityName: string, origin: Vector3, dir: Vector3, points)
	local def = Combat.Abilities[abilityName]
	local effect = effects[abilityName]
	if typeof(who) ~= "Instance" or not who:IsA("Player") or not def or not effect
		or typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
		return
	end
	local style = Abilities.styleOf(who.Character)
	-- Animación del personaje según la habilidad.
	if abilityName == "Quake" then
		Poses.play(who.Character, "Slam")
	elseif abilityName == "Whirl" then
		Poses.play(who.Character, "Whirl")
	elseif def.dash then
		Poses.holdFor(who.Character, "Lunge", abilityName == "Giga" and 0.6 or 0.35)
	else
		Poses.play(who.Character, "Point")
	end
	VFX.sound("Clash", origin)
	effect(who, def, origin, dir, type(points) == "table" and points or {}, style.energy)
end

------------------------------------------------------------------ USO
function Abilities.use()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local style, hasDrill = Abilities.styleOf(character)
	local def = Combat.Abilities[style.ability]
	local now = os.clock()
	if not def or not hasDrill or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	if now - lastUse < def.cooldown or Clash.isLocalActive() or Clash.cameraBusy or player:GetAttribute("CombatDisabled") then
		return
	end
	lastUse = now
	remotes.Ability:FireServer()
	VFX.slam(def.icon .. " " .. string.upper(def.name), style.energy, 0.7, 0.36)
	-- Las habilidades de embestida mueven al jugador.
	if def.dash then
		local dir = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
		local time = 0.3
		animate(time, function()
			root.AssemblyLinearVelocity = dir * (def.dash / time) + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		end, function()
			root.AssemblyLinearVelocity = dir * 8
		end)
	end
end

local function buildUi()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbilityHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 1)
	-- En táctil deja libre el botón de saltar; en ordenador va a la esquina.
	local right, bottom = -205, -200
	if not UserInputService.TouchEnabled then
		right, bottom = -28, -62
	end
	button.Position = UDim2.new(1, right, 1, bottom)
	button.Size = UDim2.fromOffset(92, 92)
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.AutoButtonColor = false
	button.ClipsDescendants = true
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(60, 40, 30)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.3, 0)
	pad.Parent = button

	-- Sombra de recarga que baja como una persiana.
	local shade = Instance.new("Frame")
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.Position = UDim2.new(0, 0, -0.12 / 0.58, 0)
	shade.Size = UDim2.fromScale(1, 0)
	shade.Parent = button

	local name = Instance.new("TextLabel")
	name.AnchorPoint = Vector2.new(0.5, 0)
	name.Position = UDim2.new(1, right - 46, 1, bottom + 6)
	name.Size = UDim2.fromOffset(130, 24)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0
	name.Parent = gui

	button.MouseButton1Down:Connect(Abilities.use)
	ui.gui, ui.button, ui.shade, ui.name = gui, button, shade, name
	gui.Parent = player:WaitForChild("PlayerGui")
end

local function updateUi()
	local style, hasDrill = Abilities.styleOf(player.Character)
	local def = Combat.Abilities[style.ability]
	local inCombatArea = (player:GetAttribute("CombatField") or 0) ~= 0 or player:GetAttribute("OpenWorld") == true
	ui.gui.Enabled = hasDrill and def ~= nil and inCombatArea and not Clash.cameraBusy and not player:GetAttribute("CombatDisabled")
	if not def then
		return
	end
	local left = math.max(def.cooldown - (os.clock() - lastUse), 0)
	ui.button.BackgroundColor3 = style.energy:Lerp(Color3.new(0, 0, 0), 0.15)
	ui.button.Text = left > 0 and string.format("%.0f", math.ceil(left)) or def.icon
	ui.shade.Size = UDim2.fromScale(1, left / def.cooldown / 0.58)
	ui.name.Text = def.name .. " [R]"
end

function Abilities.start(combatRemotes)
	remotes = combatRemotes
	remotes.Ability.OnClientEvent:Connect(onAbilityFx)
	buildUi()
	task.spawn(function()
		while true do
			updateUi()
			task.wait(0.1)
		end
	end)
end

return Abilities
