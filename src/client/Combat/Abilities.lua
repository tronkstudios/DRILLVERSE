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

-- Mayúsculas que también cambian las vocales con tilde y la ñ.
local ACCENTS = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ñ"] = "Ñ" }
local function upper(text: string): string
	local out = string.upper(text)
	for low, up in ACCENTS do
		out = string.gsub(out, low, up)
	end
	return out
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
local ROCK = Color3.fromRGB(112, 92, 72)
local ROCK_DARK = Color3.fromRGB(78, 64, 52)

-- Retrasa los efectos hasta el golpe de la animación (el servidor ya ha
-- aplicado el daño; esto solo es lo que se ve).
local IMPACT = {
	Quake = 0.3,  -- el taladro toca el suelo
	Charge = 0.06,
	Giga = 0.2,   -- tras recogerse como un muelle
	Chain = 0.22, -- tras levantar el taladro
	Whirl = 0.2,
	Laser = 0.17, -- tras cargar la punta
}

-- Silueta del personaje en su color, que se queda atrás y se apaga.
local function afterimage(character: Model?, color: Color3, time: number)
	if not character then
		return
	end
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 0.9 then
			local ghost = VFX.part({ Size = part.Size * 1.04, CFrame = part.CFrame, Color = color, Transparency = 0.5 })
			VFX.tween(ghost, time, { Transparency = 1, Size = part.Size * 0.8 })
			task.delay(time + 0.05, ghost.Destroy, ghost)
		end
	end
end

-- Grieta en el suelo: tramos oscuros quebrados con luz dentro, que se abren
-- uno detrás de otro desde el centro.
local function crack(from: Vector3, angle: number, length: number, color: Color3, life: number)
	local segments = 4
	local position = from
	for i = 1, segments do
		angle += (math.random() - 0.5) * 0.7
		local step = length / segments
		local finish = position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * step
		local middle = (position + finish) / 2 + Vector3.new(0, 0.06, 0)
		local width = 0.55 * (1 - (i - 1) / segments * 0.6)
		task.delay((i - 1) * 0.035, function()
			local gap = VFX.part({
				Size = Vector3.new(width, 0.1, 0.1),
				CFrame = CFrame.lookAt(middle, finish + Vector3.new(0, 0.06, 0)),
				Color = Color3.fromRGB(28, 22, 20),
				Material = Enum.Material.SmoothPlastic,
			})
			local glow = VFX.part({
				Size = Vector3.new(width * 0.35, 0.14, 0.1),
				CFrame = gap.CFrame + Vector3.new(0, 0.03, 0),
				Color = color,
			})
			VFX.tween(gap, 0.08, { Size = Vector3.new(width, 0.1, step + 0.1) })
			VFX.tween(glow, 0.08, { Size = Vector3.new(width * 0.35, 0.14, step) })
			task.delay(life * 0.4, function()
				VFX.tween(glow, life * 0.4, { Transparency = 1 })
				VFX.tween(gap, life * 0.6, { Transparency = 1 })
			end)
			task.delay(life + 0.1, function()
				gap:Destroy()
				glow:Destroy()
			end)
		end)
		position = finish
	end
end

-- Roca que sale del suelo de golpe, aguanta y se vuelve a hundir.
local function spike(spot: Vector3, color: Color3, height: number, width: number, delay: number, lean: Vector3?)
	task.delay(delay, function()
		local tilt = lean and CFrame.fromAxisAngle(Vector3.yAxis:Cross(lean).Unit, math.rad(18)) or CFrame.identity
		local yaw = CFrame.Angles(0, math.random() * math.pi * 2, 0)
		local up = CFrame.new(spot + Vector3.new(0, height * 0.32, 0)) * tilt * yaw
		local down = CFrame.new(spot - Vector3.new(0, height * 0.55, 0)) * tilt * yaw
		local rock = VFX.part({
			Size = Vector3.new(width, height, width),
			CFrame = down,
			Color = (math.random() < 0.5 and ROCK or ROCK_DARK):Lerp(color, 0.12),
			Material = Enum.Material.Slate,
		})
		-- Veta de energía en la cara de la roca.
		local vein = VFX.part({ Size = Vector3.new(width * 1.02, height * 0.18, width * 1.02), CFrame = down * CFrame.new(0, height * 0.2, 0), Color = color })
		VFX.tween(rock, 0.12, { CFrame = up }, Enum.EasingStyle.Back)
		VFX.tween(vein, 0.12, { CFrame = up * CFrame.new(0, height * 0.2, 0) }, Enum.EasingStyle.Back)
		VFX.dust(spot, Color3.fromRGB(160, 130, 100), 6)
		task.delay(0.75, function()
			VFX.tween(rock, 0.45, { CFrame = down, Transparency = 0.6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			VFX.tween(vein, 0.3, { Transparency = 1 })
			task.delay(0.5, function()
				rock:Destroy()
				vein:Destroy()
			end)
		end)
	end)
end

-- Motas de energía que se juntan en un punto (carga antes del golpe).
local function gather(point: Vector3, color: Color3, radius: number, time: number, count: number)
	for _ = 1, count do
		local away = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		away = away.Magnitude > 0.01 and away.Unit or Vector3.xAxis
		local size = 0.2 + math.random() * 0.25
		local mote = VFX.part({ Size = Vector3.one * size, CFrame = CFrame.new(point + away * radius * (0.6 + math.random() * 0.4)), Color = math.random() < 0.3 and WHITE or color })
		local t = time * (0.6 + math.random() * 0.4)
		VFX.tween(mote, t, { CFrame = CFrame.new(point), Size = Vector3.one * 0.05 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(t, mote.Destroy, mote)
	end
	VFX.ring(CFrame.lookAt(point, workspace.CurrentCamera.CFrame.Position), color, radius * 2, 0.3, time)
end

-- Golpe Sísmico: clava el taladro, el suelo se agrieta y salen rocas en dos oleadas.
function effects.Quake(who: Player, def, origin: Vector3, _dir: Vector3, _points, color: Color3)
	local floor = groundBelow(origin)
	local up = CFrame.lookAt(floor + Vector3.new(0, 0.3, 0), floor + Vector3.new(0, 5, 0))
	local tip = VFX.drillTip(who.Character)
	if tip then
		gather(tip.Position, color, 4, IMPACT.Quake, 10)
	end
	task.delay(IMPACT.Quake, function()
		VFX.flash(floor, color, 10, 0.3)
		VFX.flash(floor, WHITE, 5, 0.15)
		for i = 0, 2 do
			task.delay(i * 0.08, VFX.ring, up, i == 1 and WHITE or color, 2, def.radius * (1.6 + i * 0.4), 0.45 + i * 0.1)
		end
		VFX.scorch(floor + Vector3.new(0, 0.12, 0), def.radius * 0.9, 3)
		VFX.dust(floor, Color3.fromRGB(150, 120, 90), 40)
		local start = math.random() * math.pi * 2
		for i = 1, 7 do
			crack(floor, start + i / 7 * math.pi * 2, def.radius * (0.8 + math.random() * 0.35), color, 2.2)
		end
		-- Primera oleada cerca, segunda en el borde: se ve cómo avanza la onda.
		for wave, info in { { 0.45, 6, 2.4 }, { 0.9, 10, 3.4 } } do
			for i = 1, info[2] do
				local angle = start + (i + wave * 0.5) / info[2] * math.pi * 2
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local height = info[3] * (0.75 + math.random() * 0.5)
				spike(floor + out * def.radius * info[1], color, height, 0.9 + math.random() * 0.6, (wave - 1) * 0.1 + math.random() * 0.03, out)
			end
		end
		VFX.cubeBurst(floor + Vector3.new(0, 0.5, 0), { ROCK, ROCK_DARK, color }, 10, 24, floor.Y)
		if who == player or near(origin, 60) then
			VFX.shake(who == player and 1.4 or 0.6, 0.5)
		end
		if who == player then
			VFX.fovPunch(5, 0.3)
		end
	end)
end

-- Taladro de energía que recorre una línea (Embestida y Giga Taladro).
local function drillRun(who: Player, def, origin: Vector3, dir: Vector3, color: Color3, radius: number, length: number, time: number)
	local drill = VFX.energyDrill(length, radius, color)
	local distance = def.dash or def.length
	local nextFx, nextGhost = 0, 0
	local side = Vector3.yAxis:Cross(dir)
	animate(time, function(alpha)
		local eased = 1 - (1 - alpha) ^ 2
		local base = origin + dir * (distance * eased - length * 0.3)
		drill:update(CFrame.lookAt(base, base + dir), 0.6 + alpha * 0.4, alpha * 50, math.max(alpha - 0.75, 0) * 4)
		local now = os.clock()
		if now >= nextGhost then
			nextGhost = now + 0.05
			afterimage(who.Character, color, 0.28)
		end
		if now >= nextFx then
			nextFx = now + 0.05
			local tip = base + dir * length
			VFX.ring(CFrame.lookAt(tip, tip + dir), color, radius * 0.5, radius * 3.5, 0.3)
			local out = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * radius * 3
			VFX.lightning(tip, tip + out, color, 4, radius * 0.4, 0.12)
			for _, s in { -1, 1 } do
				VFX.streak(base + side * s * radius * 1.2, -dir, WHITE, radius * 5, 0.2)
			end
			local floor = groundBelow(base + dir * length * 0.5)
			VFX.dust(floor, Color3.fromRGB(170, 150, 130), 4)
			VFX.cubeBurst(floor, { ROCK, ROCK_DARK }, 1, 12, floor.Y, -dir)
		end
	end, function()
		drill:destroy()
		local finish = origin + dir * distance
		local floor = groundBelow(finish)
		VFX.flash(finish, color, radius * 7, 0.4)
		VFX.star(finish, WHITE, radius * 12, 0.4)
		VFX.sparks(finish, color, 50, 55)
		-- Frenazo: polvo hacia delante y surco en el suelo.
		VFX.dust(floor, Color3.fromRGB(170, 150, 130), 30)
		local groove = VFX.part({
			Size = Vector3.new(radius * 0.9, 0.08, distance),
			CFrame = CFrame.lookAt((groundBelow(origin) + floor) / 2 + Vector3.new(0, 0.08, 0), floor + Vector3.new(0, 0.08, 0)),
			Color = Color3.fromRGB(35, 28, 24),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.35,
		})
		task.delay(1.2, function()
			VFX.tween(groove, 0.8, { Transparency = 1 })
		end)
		task.delay(2.1, groove.Destroy, groove)
	end)
	if who == player then
		VFX.shake(radius * 0.5, time + 0.2)
		VFX.fovPunch(radius * 4, time + 0.25)
	end
end

function effects.Charge(who: Player, def, origin: Vector3, dir: Vector3, _points, color: Color3)
	local floor = groundBelow(origin)
	VFX.ring(CFrame.lookAt(origin, origin - dir), WHITE, 1, 9, 0.25)
	VFX.dust(floor, Color3.fromRGB(170, 150, 130), 18)
	task.delay(IMPACT.Charge, drillRun, who, def, origin, dir, color, 1.4, 6, 0.3)
end

function effects.Giga(who: Player, def, origin: Vector3, dir: Vector3, _points, color: Color3)
	-- Se recoge: la energía se junta en el taladro y el suelo tiembla.
	local tip = VFX.drillTip(who.Character)
	local charge = tip and tip.Position or origin
	gather(charge, color, 7, IMPACT.Giga, 22)
	for i = 0, 2 do
		task.delay(i * 0.05, VFX.ring, CFrame.lookAt(charge, charge + dir), i % 2 == 0 and color or WHITE, 14 - i * 3, 1.5, IMPACT.Giga)
	end
	VFX.dust(groundBelow(origin), Color3.fromRGB(170, 150, 130), 20)
	if who == player then
		VFX.shake(0.6, IMPACT.Giga)
	end
	task.delay(IMPACT.Giga, function()
		VFX.flash(charge, WHITE, 8, 0.2)
		VFX.ring(CFrame.lookAt(origin, origin - dir), color, 2, 22, 0.35)
		drillRun(who, def, origin, dir, color, 4.5, 18, 0.55)
	end)
	task.delay(IMPACT.Giga + 0.55, function()
		local finish = origin + dir * def.length
		local floor = groundBelow(finish)
		VFX.scorch(floor + Vector3.new(0, 0.1, 0), 18, 4)
		for _ = 1, 6 do
			VFX.lightning(finish, finish + Vector3.new(math.random(-16, 16), math.random(0, 14), math.random(-16, 16)), color, 6, 2, 0.22)
		end
		local start = math.random() * math.pi * 2
		for i = 1, 6 do
			crack(floor, start + i / 6 * math.pi * 2, 9 + math.random() * 4, color, 2.4)
		end
		for i = 1, 8 do
			local angle = start + i / 8 * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			spike(floor + out * 7, color, 3.5 + math.random() * 1.5, 1.2 + math.random() * 0.6, math.random() * 0.06, out)
		end
		VFX.cubeBurst(finish, { ROCK, ROCK_DARK, color, WHITE }, 14, 34, floor.Y, dir)
		for i = 0, 2 do
			task.delay(i * 0.07, VFX.ring, CFrame.lookAt(floor + Vector3.new(0, 0.3, 0), floor + Vector3.new(0, 5, 0)), i == 1 and WHITE or color, 3, 30 + i * 6, 0.55)
		end
		if who == player then
			VFX.screenFlash(WHITE, 0.35, 0.5)
			VFX.shake(1.6, 0.45)
		end
	end)
end

-- Rayo quebrado con ramitas que salen hacia los lados.
local function branchingBolt(from: Vector3, to: Vector3, color: Color3)
	VFX.lightning(from, to, color, 7, 1.1, 0.22)
	VFX.lightning(from, to, WHITE, 5, 0.5, 0.14)
	for _ = 1, 2 do
		local at = from:Lerp(to, 0.3 + math.random() * 0.4)
		local out = Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 6
		VFX.lightning(at, at + out, color, 3, 0.6, 0.16)
	end
end

-- Cadena Eléctrica: carga el taladro hacia el cielo y el rayo salta de enemigo en enemigo.
function effects.Chain(who: Player, _def, origin: Vector3, dir: Vector3, points: { Vector3 }, color: Color3)
	local tip = VFX.drillTip(who.Character)
	local charge = tip and tip.Position or origin
	-- Chispazos alrededor de la punta mientras se carga.
	for i = 0, 3 do
		task.delay(i * 0.05, function()
			local at = VFX.drillTip(who.Character)
			local center = at and at.Position or charge
			local out = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 4
			VFX.lightning(center, center + out, color, 3, 0.5, 0.1)
		end)
	end
	task.delay(IMPACT.Chain, function()
		local now = VFX.drillTip(who.Character)
		local from = now and now.Position or charge
		VFX.flash(from, color, 6, 0.25)
		VFX.star(from, WHITE, 10, 0.25)
		if #points == 0 then
			-- Sin objetivos: descarga hacia delante.
			for _ = 1, 3 do
				branchingBolt(from, from + dir * 12 + Vector3.new(math.random(-3, 3), math.random(-1, 4), math.random(-3, 3)), color)
			end
			return
		end
		for index, point in points do
			local start = from
			task.delay((index - 1) * 0.09, function()
				branchingBolt(start, point, color)
				VFX.flash(point, color, 8, 0.3)
				VFX.star(point, WHITE, 12, 0.3)
				VFX.sparks(point, color, 30, 40)
				-- Se queda chisporroteando un momento sobre el enemigo.
				for k = 1, 4 do
					task.delay(k * 0.08, function()
						local out = Vector3.new(math.random() - 0.5, math.random() - 0.2, math.random() - 0.5) * 3.5
						VFX.lightning(point + out, point - out, color, 3, 0.5, 0.08)
					end)
				end
			end)
			from = point
		end
		if who == player then
			VFX.shake(0.7, 0.4)
		end
	end)
end

-- Torbellino: dos taladros de energía orbitan al jugador y levantan un remolino.
function effects.Whirl(who: Player, def, origin: Vector3, _dir: Vector3, _points, color: Color3)
	local time = (def.ticks or 1) * (def.interval or 0.3) + 0.2
	local drills = { VFX.energyDrill(def.radius * 0.8, 1.3, color), VFX.energyDrill(def.radius * 0.8, 1.3, WHITE:Lerp(color, 0.5)) }
	local nextRing, nextGust = 0, 0
	animate(time, function(alpha)
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		local center = root and root:IsA("BasePart") and root.Position or origin
		-- Arranca despacio, gira a tope y frena (como la animación del cuerpo).
		local turn = alpha < 0.15 and (alpha / 0.15) ^ 2 * 0.15 or alpha
		local angle = turn * math.pi * 2 * 3.5
		for index, drill in drills do
			local a = angle + (index - 1) * math.pi
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local bob = math.sin(alpha * math.pi * 4 + index) * 0.6
			drill:update(CFrame.lookAt(center + out * 1.5 + Vector3.new(0, bob, 0), center + out * 10 + Vector3.new(0, bob, 0)), math.sin(alpha * math.pi) * 0.9 + 0.2, alpha * 60, math.max(alpha - 0.8, 0) * 5)
		end
		local now = os.clock()
		local floor = groundBelow(center)
		if now >= nextRing then
			nextRing = now + 0.12
			VFX.ring(CFrame.lookAt(floor + Vector3.new(0, 0.4, 0), floor + Vector3.new(0, 5, 0)), color, 3, def.radius * 2.1, 0.35)
			VFX.dust(floor, Color3.fromRGB(190, 180, 170), 8)
		end
		if now >= nextGust then
			nextGust = now + 0.04
			-- Rayas que suben en espiral (el remolino) y cascotes despedidos.
			local a = angle + math.random() * 0.6
			local r = def.radius * (0.35 + math.random() * 0.4)
			local spot = center + Vector3.new(math.cos(a) * r, -2 + math.random() * 4, math.sin(a) * r)
			local tangentDir = Vector3.new(-math.sin(a), 0.35, math.cos(a))
			VFX.streak(spot, tangentDir, math.random() < 0.5 and WHITE or color, 7, 0.22)
			if math.random() < 0.3 then
				VFX.cubeBurst(floor + Vector3.new(math.cos(a), 0.4, math.sin(a)) * 2, { ROCK, ROCK_DARK }, 1, 18, floor.Y, Vector3.new(-math.sin(a), 0.2, math.cos(a)))
			end
		end
	end, function()
		for _, drill in drills do
			drill:destroy()
		end
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		local center = root and root:IsA("BasePart") and root.Position or origin
		VFX.ring(CFrame.lookAt(center, center + Vector3.yAxis), WHITE, 3, def.radius * 2.4, 0.3)
		VFX.sparks(center, color, 30, 45)
	end)
	VFX.scorch(groundBelow(origin) + Vector3.new(0, 0.1, 0), def.radius * 1.5, 2.5)
	if who == player then
		VFX.shake(0.5, time)
	end
end

-- Rayo Perforador: carga la punta y suelta un haz que lo atraviesa todo.
function effects.Laser(who: Player, def, origin: Vector3, dir: Vector3, _points, color: Color3)
	local tip = VFX.drillTip(who.Character)
	local charge = tip and tip.Position or origin
	gather(charge, color, 5, IMPACT.Laser, 16)
	local ball = VFX.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.3, Position = charge, Color = WHITE })
	VFX.tween(ball, IMPACT.Laser, { Size = Vector3.one * 2.2 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(IMPACT.Laser, function()
		ball:Destroy()
		local now = VFX.drillTip(who.Character)
		local from = now and now.Position or charge
		local finish = from + dir * def.length
		local middle = (from + finish) / 2
		local beamFrame = CFrame.lookAt(middle, finish) * CFrame.Angles(0, math.rad(90), 0)
		for index, info in { { 3.2, color, 0.45 }, { 2.2, color, 0.15 }, { 0.9, WHITE, 0 } } do
			local beam = VFX.part({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(def.length, 0.2, 0.2),
				CFrame = beamFrame,
				Color = info[2],
				Transparency = info[3],
			})
			VFX.tween(beam, 0.08, { Size = Vector3.new(def.length, info[1], info[1]) })
			task.delay(0.3 + index * 0.03, function()
				VFX.tween(beam, 0.3, { Size = Vector3.new(def.length, 0.05, 0.05), Transparency = 1 })
				task.delay(0.35, beam.Destroy, beam)
			end)
		end
		VFX.flash(from, color, 9, 0.3)
		VFX.star(from, WHITE, 18, 0.35)
		VFX.ring(CFrame.lookAt(from, from + dir), WHITE, 1, 10, 0.3)
		-- Anillos que recorren el haz de punta a punta.
		for i = 0, 8 do
			local at = from + dir * def.length * i / 8
			task.delay(i * 0.025, function()
				VFX.ring(CFrame.lookAt(at, at + dir), i % 2 == 0 and color or WHITE, 1, 6, 0.3)
				VFX.sparks(at, color, 6, 22)
			end)
		end
		task.delay(0.2, function()
			VFX.flash(finish, color, 12, 0.4)
			VFX.star(finish, WHITE, 16, 0.35)
			VFX.sparks(finish, color, 40, 50)
		end)
		-- Surco quemado en el suelo bajo el haz.
		local floorFrom, floorTo = groundBelow(from), groundBelow(finish)
		local mark = VFX.part({
			Size = Vector3.new(1.2, 0.08, def.length),
			CFrame = CFrame.lookAt((floorFrom + floorTo) / 2 + Vector3.new(0, 0.08, 0), floorTo + Vector3.new(0, 0.08, 0)),
			Color = color:Lerp(Color3.new(0, 0, 0), 0.6),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.3,
		})
		task.delay(1, function()
			VFX.tween(mark, 1, { Transparency = 1 })
		end)
		task.delay(2.1, mark.Destroy, mark)
		if who == player then
			VFX.shake(1, 0.4)
			VFX.fovPunch(-7, 0.35)
		end
	end)
end

-- Animación del cuerpo de cada habilidad (ver Poses).
local POSE = {
	Quake = "AbilitySlam",
	Charge = "Rush",
	Giga = "GigaRush",
	Chain = "Cast",
	Whirl = "Whirl",
	Laser = "Beam",
}

local function onAbilityFx(who: Player, abilityName: string, origin: Vector3, dir: Vector3, points)
	local def = Combat.Abilities[abilityName]
	local effect = effects[abilityName]
	if typeof(who) ~= "Instance" or not who:IsA("Player") or not def or not effect
		or typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
		return
	end
	local style = Abilities.styleOf(who.Character)
	Poses.play(who.Character, POSE[abilityName] or "Point")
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
		if ui.scale then
			-- Aún recargando: el botón da un respingo.
			ui.scale.Scale = 0.94
			VFX.tween(ui.scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		return
	end
	lastUse = now
	ui.ready = false
	remotes.Ability:FireServer()
	VFX.slam(upper(def.name), style.energy, 0.7, 0.36)
	if ui.scale then
		ui.scale.Scale = 0.82
		VFX.tween(ui.scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	-- Las habilidades de embestida mueven al jugador (tras recogerse, si toca).
	if def.dash then
		local dir = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
		local time = 0.3
		local windup = IMPACT[style.ability] or 0
		task.delay(windup, function()
			if not root.Parent then
				return
			end
			animate(time, function()
				root.AssemblyLinearVelocity = dir * (def.dash / time) + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			end, function()
				root.AssemblyLinearVelocity = dir * 8
			end)
		end)
	end
end

------------------------------------------------------------------ ICONOS
-- Iconos en pixel art de 48 x 48 (estética de bloques del juego). Cada letra
-- es un color de ICON_COLORS; "." es transparente. E, F y G salen del color
-- de energía del taladro (claro, base y oscuro). Se dibujan con marcos: los
-- píxeles iguales que se tocan se juntan en rectángulos para usar pocos.
local ICON_SIZE = 48
local ICON_COLORS = {
	K = Color3.fromRGB(34, 22, 18),
	W = Color3.fromRGB(255, 255, 255),
	a = Color3.fromRGB(240, 244, 250),
	b = Color3.fromRGB(196, 204, 218),
	c = Color3.fromRGB(136, 146, 164),
	d = Color3.fromRGB(84, 92, 112),
	g = Color3.fromRGB(255, 216, 96),
	h = Color3.fromRGB(210, 152, 44),
	i = Color3.fromRGB(140, 96, 28),
	m = Color3.fromRGB(96, 84, 110),
	n = Color3.fromRGB(60, 52, 72),
	o = Color3.fromRGB(132, 120, 148),
	q = Color3.fromRGB(186, 160, 128),
	r = Color3.fromRGB(150, 120, 92),
	s = Color3.fromRGB(114, 90, 68),
	t = Color3.fromRGB(78, 60, 46),
	y = Color3.fromRGB(210, 205, 200),
	z = Color3.fromRGB(160, 152, 146),
}
local ICONS = {
	-- Taladro clavado en el suelo, grietas de energía y cascotes que saltan.
	Quake = {
		"..............KaaabccaabcccccdddcK..............",
		"..............KabbbabbbbccdddcdddK..............",
		"..............KbbaaabbbbdddbdddddK..............",
		"...............KaaaabbccbcccddddK...............",
		"...............KaaabccabccccdddcK...............",
		"...............KaabbabbbccdddcddK...............",
		"...............KbbaabbbbdddbddddK...............",
		"................KaaabbccdbccdddK....KKKK........",
		"................KaaacccaccccdddK...KqqqqK.......",
		".........KKKK...KaabbabbccdddcdK...KrrssK.......",
		"........KqqqqK..KbbaabbbcddcdddK...KrrssK.......",
		"........KrrssK...KaaabbcdbcdddK....KrrstK.......",
		"........KrrssK...KaaaccacccdddK.....KKKK........",
		"........KrrstK...KaabcabccddcdK.................",
		".........KKKK....KbbabbbcdddddK.................",
		".................KbaabbcdbcdddK.................",
		"..................KaabcccccddK..................",
		"..................KaacabccddcK..................",
		"..................KababbcdcddK..................",
		"..................KbaabbdbdddK........KKKKKK....",
		"...................KaabcbcddK........KqqqqqqK...",
		".....KKKKKK........KaacbccdcK........KqqqqqqK...",
		"....KqqqqqqK.......KabbbcdcdK........KrrrsssK...",
		"....KqqqqqqK.......KbabbdbddK........KrrrsssK...",
		"....KrrrsssK........KabcbcdK.........KrrrsssK...",
		"....KrrrsssK........KacaccdK.........KrrrsstK...",
		"....KrrrsssK........KabbcddK..........KKKKKK....",
		"....KrrrsstKFF......KbabdddK......FFF...........",
		".....KKKKKK...E......KacbdK......E...FF...KKK...",
		"..KKK..FF...EE.......KaccdK.......EE...FFKqqqK..",
		".KqqqKF...EE.........KabcdK.........EE...KrssK..",
		".KrssK...EE..........KabcdK..........EE..KrstK..",
		".KrstKKKKKKKKKKKKKKKKKKbcKKKKKKKKKKKKKKKKKKKKKK.",
		"KqKKKqqqqqqqqqqqqqqqFFKbcKqqqqqqqqqqqqqqqqqqqqqK",
		"KqqqqqqqqqqqqFFFEEEEEEKadKEFFFqqqqqqqqqqqqqqqqqK",
		"KqqqqqqqqqFFEFFFFFqqFEFKKFqFFFEEFFqqqqqqqqqqqqqK",
		"KrrrrrrFFEEFFrrrrrrFEFrrrFFrrrrFFEFrrrrrrrrrrrrK",
		"KrrrrFFEFFrrrrrrrFEFrrrrrrFFrrrrrrFEFrtrrrrrrrrK",
		"KrrrrFFsrrrrrrrrrEFrrrsrrrFEFrrrrrrFEFrrrrrrrrrK",
		"KrrrrrrrrrrrrrtrFFrstrrsrrtFFrsrrrrrrFEFFrrrrrrK",
		"KrrrrtrrrrrrrrrFFrsrtrrrrrrEFrrrrrtrrrFFEEEEFFrK",
		"KrtrrrrrrrrrrrFEssrrrstrrrFErtrrrrrrrrrrrrtFFFrK",
		"KrrrsrrrrsrrrFEFrrrrsrrrrtFFrrrrrrrrrrrstrrrrrrK",
		"KrrrrrsrrrrFEFrrrrrrrrrrrrFEFrrrrrrrrrrrrrrrrrrK",
		"KrrrsrrrrrFEFrrrrtrrsrrrrrrsFFrrrrrrrrrrrrtrrrrK",
		"KrrrrrrtFEFrrrrrrrrrrrrrrrrtrFEFrrrrrrrrrrrrrrrK",
		"KrrrrrrrFFrrrrrrrrrrrrrrrrrrrrFFrrrrrrrrrrrrrrrK",
		".KKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK.",
	},
	-- Taladro lanzado hacia delante con líneas de velocidad y polvo.
	Charge = {
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"FFFFFFFFFFFFFF..................................",
		"FFFFFFFFFFFFFF..................................",
		"............KKKKKKKK............................",
		"...........KgggggggbKKKK........................",
		"..........KggggggggbaaabKKKK....................",
		".FFFFFFFFFKggggggggaaaabaaabKKKK................",
		".FFFFFFFFFKgggggggggaabbaaabaaaaKKKK............",
		"..........KgggggggggaabaaabbaaabaaaaKKKK........",
		"......KKKKKgggggggggbbcaaabaaabbaaabbaaaKKKKE...",
		"KKKKKKccnccgggggggggbcabbccbbbcabbcbaaabaaaaEKK.",
		"ccnccnccnccgghhhhhhhbcabbcabbccbbbcbbbcabbEcWaEK",
		"ccnccnccncchhhhhhhhhccbbbcbbbcabbcabbcabcdcEWEdK",
		"ccnccnccncchhhhhhhhhcabbcabcddccddccdbccEEWWWWWE",
		"cdnddnddnddhhhhhhhhhdbccdbccdbccdcccdcdddddEWE..",
		"ddnddnddnddhhhhhhhhhdcccdccddccdbcdddddcKKE.W.E.",
		"ddnddnddnddhhhhhhhhhbccdbccdbcdddddcddKK....E...",
		"ddnddnddnddhhhhhhhhhbccdccdddddcddddKK......E...",
		"ddnddnddnddhhhiiiiiiccdddddcdddddKKK............",
		"ddnddndKKKKKiiiiiiiidddcdddddddKK...............",
		"KKKKKKKFFFFKiiiiiiiidddcddddKKK.................",
		".FFFFFFFFFFKiiiiiiiiidddddKK....................",
		"...........KiiiiiiiiidcKKK......................",
		"...........KiiiiiiiiiKK.........................",
		"...........KiiiKKKKKK...........................",
		"FFFFFFFFFFFFKKK.................................",
		"FFFFFFFFFFFFFFF.................................",
		"............................KKKK................",
		"...........................KyyyzK...............",
		"..........................KyyyyzzK..............",
		"..........................KyyyyyzK.KKKK.........",
		".....FFFFFFFFFFFFFF...KKKKKyyyyzzKKyyzzK........",
		".....FFFFFFFFFFFFFF..KyyzzKzzyzzzKKyyyzK........",
		".....................KyyyzKKzzzzK.KzyzzK........",
		".....................KzyzzK.KKKK..KzzzzK........",
		".....................KzzzzK........KKKK.........",
		"......................KKKK......................",
		"................................................",
	},
	-- Rayo que salta entre dos enemigos cubo.
	Chain = {
		"...............................KKKKKKK..........",
		"..............................KFFFFFFFK.........",
		".............................KFFFFFFFK..........",
		"............................KFFFFFFFK...........",
		"...KKKKKKKKKK..............KFFFEEEFFK...........",
		"..KooooooooooK.............KFFEWEEFK............",
		"..KooooooooooK............KFFFWEEFFK............",
		"..KooooooooooK...........KFFFEWEFFK.............",
		"..KmmmmmnnnnnK..........KFFFEWEEFK..............",
		"..KmmmmmnnnnnK..........KFFEWEEFFK..............",
		"..KmmWWmnWWnnK.........KFFFEWEFFK...............",
		"..KmmmKmnKnnnK........KFFFEWEEFFK...............",
		"..KmmmmmnnnnnEEE.....KFFFEWEEFFK................",
		"..KmmmmmnnnnnK.EEE...KFFEWWEEFK.................",
		"..KmmmmmnnnnnE......KFFEEWEEFFK.................",
		"...KKKKEKKKKEWE....KFFFEWEEFFK..................",
		".......E...EWWWE..KFFFEWEEEFFK..................",
		"......EE....EWE...KFFEEWEEFFK...................",
		"......E......E...KFFEEWEEEFKKKKKKKKKK...........",
		"......E.........KFFFEWEEEFFFFFFFFFFFFK..........",
		"...............KFFFEEWEEFFFFFFFFFFFFK...........",
		"...............KFFEEWEEEEEEEEEEEEFFK............",
		"..............KFFEEEEEEEWEEEEEEEFFK.............",
		".............KFFFFFFFFFFWFEEEEEFFK..............",
		"............KFFFFFFFFFFFWEEEEEEFK...............",
		".............KKKKKKKKKKFWEEEEEFFK...............",
		".....................KFWFEEEEFFK...........E....",
		".....................KFWEEEEEFK...........E.....",
		".....................KFWEEEEFK...........E......",
		"....................KFFWEEEFK..EEE......E.......",
		"....................KFWEEEFFK....EEE...E........",
		"...................KFFWEEEFK..........EWE.......",
		"...................KFFWEEFK........KKEWWWEKKK...",
		"...................KFFWEFK........KoooEWEooooK..",
		"..................KFFWEEK.........KooooEoooooK..",
		"..................KFFWEK..........KooooooooooK..",
		".................KFFFWFK..........KmmmmmnnnnnK..",
		".................KFFFWK...........KmmmmmnnnnnK..",
		"................KFFFFK............KmmWWmnWWnnK..",
		"................KFFFK.............KmmmKmnKnnnK..",
		"................KFFK..............KmmmmmnnnnnK..",
		"...............KFFFK..............KmmmmmnnnnnK..",
		"...............KFFK...............KmmmmmnnnnnK..",
		"..............KFFK.................KKKKKKKKKK...",
		"..............KFK...............................",
		"...............K................................",
		"................................................",
		"................................................",
	},
	-- Punta de taladro vista de frente con un remolino de energía y cascotes.
	Whirl = {
		"....................KKKFK.......................",
		"..................KKFFFFK.......................",
		"................KKFEFKKK........................",
		"...............KFFFKK...................KKKK....",
		".............KKFFKK....................KqqqqK...",
		"............KFEFK......................KrrssK...",
		"...........KFEFK.......................KrrssK...",
		"....KKK....KFFK........................KrrstK...",
		"...KqqqK..KFFK............KKKKK.........KKKK....",
		"...KrssK.KFEFK.........KKKFFFFFKKK..............",
		"...KrstKKFEFK........KKFFFFFEFFFFFKK............",
		"....KKK.KFFFK......KKFFFEEEEEEEEEEFFKK..........",
		".......KFEFK......KFFFEEEFFFFFFFFFEEFFK.........",
		".......KFEFK.....KFFFEEFFFKKKKKKKFFFEEFK........",
		".......KFEK......KFFKKKKKKKK.....KKKFEEFK.......",
		"......KFEFK.....KFKKbbaaaaaaKK......KFFEFK......",
		"......KFEFK.....KKbbbbbbbaabbbK......KFFEFK.....",
		"......KFEFK.....KbaaaaabbbabbbcK......KKFEFK....",
		"......KFEFK....KaaaaaaaaabcbbbbdK......KFEFK....",
		"......KFEFK....KaaaaaaaaaacbbbcdK.......KFEFK...",
		"......KFEFK...KaaaaaaaaaaacbbccddK.......KFFK...",
		"......KFEFK...KaaabbbbbbabcccccddKK......KFEFK..",
		"......KFEEFK..KaabbaaaaaaadccccdcKFK......KFFK..",
		"......KFFEFK..KabbaaaaaaaadcccddcKFFK.....KFFK..",
		".......KFEFFK.KabbaaabaaaaccccddcKFFK.....KFEK..",
		".......KFEEFK.KabaaaacaaaacccddccKEFK......KFK..",
		"........KFEFFKKbbabbbcccddddddcccKEFK......KFFK.",
		"........KFEEFFKbcbbbbdcccccccccccKEFK......KFFK.",
		".........KFEEFFKcbbbbdccccccccccKEEFK......KFFK.",
		".........KFFEEEKcbbbcddcccccccccKFEFK......KFFK.",
		"..........KFFEEEKcbcccdddcccccdKFEEFK......KFFK.",
		"...........KFFFEEKcccccdddddddKKFEEFK......KFK..",
		"............KKFFFFKKccccccddKK.KFEFFK......KEK..",
		"..............KKFFFFKKKKKKKK..KFFEFK.......KEK..",
		"....K...........KKKKK.........KFEEFK.......KFK..",
		"...KFK.......................KFEEFK........KFK..",
		"...KFFK.....................KFFEFFK.........K...",
		"...KKKKKK..................KFFEFFK........KKK...",
		"..KqqqqKFKK..............KKFFEFFK........KqqqK..",
		"..KrrssKFFFKK..........KKFFEEFFK.........KrssK..",
		"..KrrssKKFEEFKKKKKKKKKKFFEEFFKK..........KrstK..",
		"..KrrstK.KKFFEEFFFFFFFEEEFFFK.............KKK...",
		"...KKKK....KKKFFFEFEEFFFFKKK....................",
		"..............KKKKKKKKKKK.......................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
	},
	-- Taladro que dispara un haz con anillos y estallido al final.
	Laser = {
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"..........................F.......F.......F.....",
		"K.........................E.......E.......E.....",
		"aKKK......................E.......E.......E.....",
		"abbaKK............KKKKKKKKEKKKKKKKEKKKKKKKEKKKKK",
		"abaaaaKKK........KGGGGGGGGEGGGGGGGEGGGGGGGEGGGGG",
		"bbaaabbaaKK......EEEEFFFFFEFFFFFFFEFFFFFFFEEFFFF",
		"baaaabaaaabKKK.EEEEEEEEFFFEFFFFFFFEFFFFFFFEEFFFF",
		"cbbbcaaaabaaaaKKKEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEE",
		"abbccbbbcaaaabbaaKKWWEEEEEEEEEEEEEEEEEEEEEEWEEEE",
		"bbbcabbccbbbcabaabbKKWEEEWWWWWWWWWWWWWWWWEWWWEWW",
		"bbccbbbcbbbcabbccbbbaKEEEWWWWWWWWWWWWWWWWWEWEWWW",
		"ccdbccdbccdbccdbccdcdKEEEWWWWWWWWWWWWEEEWWWWWWWE",
		"ccdcccdcccdccdbddddKKWEEEWWWWWWWWWWWWWWWWWEWEWWW",
		"cdbccdbccdddddddcKKWWEEEWWWWWWWWWWWWWWWWWEWWWEWW",
		"cdcccddddcddddKKKEEEEEEEEEEEEEEEEEEEEEEEEEEWEEEE",
		"dcdddcdddddKKK.EEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEEE",
		"ddddddddcKK......EEEEFFFFFEFFFFFFFEFFFFFFFEEFFFF",
		"ddddcdKKK........KFFFFFFFFEFFFFFFFEFFFFFFFEEFFFF",
		"cdddKK...........KGGGGGGGGEGGGGGGGEGGGGGGGEGGGGG",
		"dKKK..............KKKKKKKKEKKKKKKKEKKKKKKKEKKKKK",
		"K.........................E.......E.......E.....",
		"..........................E.......E.......E.....",
		"..........................F.......F.......F.....",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
		"................................................",
	},
	-- Taladro enorme envuelto en su aura, con chispas.
	Giga = {
		"............................................EEEE",
		"..........................................EEEFFE",
		"........................................EEEKKFFE",
		"......................................EEEEKacKEE",
		"..............................E......EEEKWaEdKE.",
		".............................EWE...EEEKKEWEdKEE.",
		"............................EWWWEEEEFEEWWWWWEE..",
		".............................EWEEEFKKaacEWEKEE..",
		"..............................EEFKKababEcWKEE...",
		"............................EEEFKbaacbcbdEKEE...",
		"..........................EEEFKKababccccdEEE....",
		".........................EEFFKaaabbbdcddKFE.....",
		".......................EEEFKKbaaacbcdcddKEE.....",
		".....................EEEFFKaababbcccdddKFE......",
		"...................EEEFFKKbaababbdccdddKEE......",
		"..................EEFFFKaabaacabcdcdddKFE.......",
		"................EEEFFKKaaababccccdcddKFEE...E...",
		"..............EEEFFKKabaaacabbdccddddKEE...EWE..",
		".............EEFFFKaaabaabcabcdccdcdKFE...EWWWE.",
		"...........EEEFFKKbbaabbbbcaccdcddcKFEE....EWE..",
		".........EEEFFFKaaabaaacbbbdccdcdddKFE......E...",
		"........EEFFFKKbaaababbcabcdccddddKFEE..........",
		".....EEEEFFFKaabaaababbcaccdbcdddKFEE...........",
		"....EEEFFFKKaaabbaabcbbbdccddddddKFE............",
		"...EEFFFFKabbaaababbcabcdbccddddKFEE............",
		".EEEFFFKKaaabaaacabbcaccdbcddcdKFFE.............",
		"EEFFFFKabaaabaabccbbbdcccdcddcdKFEE.............",
		"FFFFKKaabaaabbbbbcabcdbccdcdddKFFE..............",
		"FFFKbaaabbaaacabbcaccddccdcdddKFEE..............",
		"FKKabbaaababbccbbbdcccdcdddddKFEE...............",
		"KbaaabaaabcbbbcabcdbccdcdddcKFFE................",
		"abaaabbaabcabbcaccddcccdddddKFEE................",
		"abaaaababbccbbbdcccdbcddcddKFFE.................",
		"aabaaabcbbbcabcdbccdddddddKFFEE.................",
		"aabaabbcabbcccccdcccddddddKFEE..................",
		"aaababbccbbbdbccdbcddcdddKFFE...................",
		"aaacabbbcabcdbccddcdddddKFFEE...................",
		"gabbcabbcccccdcccdcdddcdKFFE....................",
		"ggbbccbbbdbccdbccddddddKFFEE....................",
		"gggbbcabcddcccdcdddcddKFFEE.....................",
		"gghhbcccccdbccdcddddddKFFE......................",
		"ghhhhbdbccddccddddddcKFFEE......................",
		"hhhhhhddcccdbcddcdddKFFFE.......................",
		"hhhhhhhdbccdddddddddKFFEE.......................",
		"hhhhhhhhdcccdcdddcdKFFEE........................",
		"hhhhhhhhhbcdddddddKFFFE.........................",
		"hhhhhhhhhiddddcdddKFFEE.........................",
		"hhhhhhhhiiiddddddKFFFE..........................",
	},
}

local function drawIcon(canvas: Frame, name: string, energy: Color3)
	canvas:ClearAllChildren()
	local rows = ICONS[name]
	if not rows then
		return
	end
	-- Taladros de energía casi blanca (Titán, vapor): el aura del icono sale
	-- dorada para que no se pierda contra el fondo gris del botón.
	local _, saturation = energy:ToHSV()
	if saturation < 0.25 then
		energy = Color3.fromHSV(0.12, 0.75, 1)
	end
	local colors = table.clone(ICON_COLORS)
	colors.E = energy:Lerp(WHITE, 0.55)
	colors.F = energy
	colors.G = energy:Lerp(Color3.new(0, 0, 0), 0.4)
	local n = ICON_SIZE
	local used = {}
	local function at(x: number, y: number): string
		return string.sub(rows[y], x, x)
	end
	for y = 1, n do
		local x = 1
		while x <= n do
			local c = at(x, y)
			if c == "." or used[y * 100 + x] then
				x += 1
				continue
			end
			-- Rectángulo lo más ancho y luego lo más alto posible del mismo color.
			local x2 = x
			while x2 < n and at(x2 + 1, y) == c and not used[y * 100 + x2 + 1] do
				x2 += 1
			end
			local y2 = y
			while y2 < n do
				local same = true
				for k = x, x2 do
					if at(k, y2 + 1) ~= c or used[(y2 + 1) * 100 + k] then
						same = false
						break
					end
				end
				if not same then
					break
				end
				y2 += 1
			end
			for yy = y, y2 do
				for k = x, x2 do
					used[yy * 100 + k] = true
				end
			end
			local pixel = Instance.new("Frame")
			pixel.BorderSizePixel = 0
			pixel.BackgroundColor3 = colors[c] or WHITE
			pixel.Position = UDim2.fromScale((x - 1) / n, (y - 1) / n)
			-- Medio píxel de más para que no queden rendijas al escalar.
			pixel.Size = UDim2.new((x2 - x + 1) / n, 1, (y2 - y + 1) / n, 1)
			pixel.ZIndex = 3
			pixel.Parent = canvas
			x = x2 + 1
		end
	end
end

------------------------------------------------------------------ BOTÓN
local function buildUi()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbilityHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 1)
	-- En táctil deja libre el botón de saltar; en ordenador va abajo a la
	-- derecha, apartado de la columna de botones del borde (Misiones, etc.).
	local right, bottom = -205, -200
	if not UserInputService.TouchEnabled then
		right, bottom = -124, -40
	end
	button.Position = UDim2.new(1, right, 1, bottom)
	button.Size = UDim2.fromOffset(92, 92)
	button.Text = ""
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
	local scale = Instance.new("UIScale")
	scale.Parent = button
	-- Degradado: más claro arriba, como un bloque iluminado.
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
	gradient.Parent = button

	local canvas = Instance.new("Frame")
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.Size = UDim2.fromScale(0.8, 0.8)
	canvas.BackgroundTransparency = 1
	canvas.Parent = button

	-- Sombra de recarga que baja como una persiana y número de segundos.
	local shade = Instance.new("Frame")
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.4
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 0)
	shade.ZIndex = 20
	shade.Parent = button
	local count = Instance.new("TextLabel")
	count.AnchorPoint = Vector2.new(0.5, 0.5)
	count.Position = UDim2.fromScale(0.5, 0.5)
	count.Size = UDim2.fromScale(0.7, 0.55)
	count.BackgroundTransparency = 1
	count.Font = Enum.Font.FredokaOne
	count.TextScaled = true
	count.TextColor3 = WHITE
	count.TextStrokeTransparency = 0
	count.ZIndex = 21
	count.Parent = button

	-- Brillo que cruza el botón cuando vuelve a estar listo.
	local shine = Instance.new("Frame")
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.Size = UDim2.new(0.25, 0, 1.8, 0)
	shine.Position = UDim2.fromScale(-0.4, 0.5)
	shine.Rotation = 20
	shine.BackgroundColor3 = WHITE
	shine.BackgroundTransparency = 0.45
	shine.BorderSizePixel = 0
	shine.ZIndex = 22
	shine.Parent = button

	-- Tecla en la esquina (R en ordenador, Y en mando).
	local key = Instance.new("TextLabel")
	key.AnchorPoint = Vector2.new(1, 1)
	key.Position = UDim2.new(1, right + 6, 1, bottom + 6)
	key.Size = UDim2.fromOffset(28, 28)
	key.BackgroundColor3 = Color3.fromRGB(40, 26, 20)
	key.Font = Enum.Font.FredokaOne
	key.TextScaled = true
	key.TextColor3 = WHITE
	key.ZIndex = 30
	key.Parent = gui
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(0, 8)
	keyCorner.Parent = key
	local keyPad = Instance.new("UIPadding")
	keyPad.PaddingTop = UDim.new(0, 3)
	keyPad.PaddingBottom = UDim.new(0, 3)
	keyPad.Parent = key

	local name = Instance.new("TextLabel")
	name.AnchorPoint = Vector2.new(0.5, 0)
	name.Position = UDim2.new(1, right - 46, 1, bottom + 6)
	name.Size = UDim2.fromOffset(130, 22)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = WHITE
	name.TextStrokeTransparency = 0
	name.Parent = gui

	button.MouseButton1Down:Connect(Abilities.use)
	ui.gui, ui.button, ui.shade, ui.name, ui.count, ui.canvas = gui, button, shade, name, count, canvas
	ui.scale, ui.shine, ui.key, ui.ready = scale, shine, key, true
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- Vuelve a estar lista: brillo que cruza, rebote y aro que se abre.
local function becameReady(color: Color3)
	ui.shine.Position = UDim2.fromScale(-0.4, 0.5)
	VFX.tween(ui.shine, 0.45, { Position = UDim2.fromScale(1.4, 0.5) })
	ui.scale.Scale = 1.18
	VFX.tween(ui.scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 25
	ring.Parent = ui.button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 6
	stroke.Color = color:Lerp(WHITE, 0.5)
	stroke.Parent = ring
	VFX.tween(stroke, 0.4, { Thickness = 0, Transparency = 1 })
	task.delay(0.45, ring.Destroy, ring)
end

local function updateUi()
	local style, hasDrill = Abilities.styleOf(player.Character)
	local def = Combat.Abilities[style.ability]
	local inCombatArea = (player:GetAttribute("CombatField") or 0) ~= 0 or player:GetAttribute("OpenWorld") == true
	ui.gui.Enabled = hasDrill and def ~= nil and inCombatArea and not Clash.cameraBusy and not player:GetAttribute("CombatDisabled")
		and not player:GetAttribute("Cinematic") -- oculto durante las escenas
	if not def then
		return
	end
	-- El dibujo solo se rehace al cambiar de taladro.
	local look = style.ability .. "|" .. tostring(style.energy)
	if ui.look ~= look then
		ui.look = look
		drawIcon(ui.canvas, style.ability, style.energy)
	end
	local left = math.max(def.cooldown - (os.clock() - lastUse), 0)
	ui.button.BackgroundColor3 = style.energy:Lerp(Color3.new(0, 0, 0), 0.2)
	ui.count.Text = left > 0 and string.format("%d", math.ceil(left)) or ""
	ui.shade.Size = UDim2.fromScale(1, left / def.cooldown)
	ui.name.Text = def.name
	local gamepad = string.find(UserInputService:GetLastInputType().Name, "Gamepad") ~= nil
	ui.key.Visible = gamepad or not UserInputService.TouchEnabled
	ui.key.Text = gamepad and "Y" or "R"
	if left <= 0 and not ui.ready then
		ui.ready = true
		if ui.gui.Enabled then
			becameReady(style.energy)
		end
	end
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
