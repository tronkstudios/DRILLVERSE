-- Habilidades especiales (cliente): una por taladro, con su botón, su tiempo
-- de recarga y su efecto. El daño lo decide el servidor.
--   Tecla R, botón Y del mando o el botón de la pantalla.
local Players = game:GetService("Players")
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
local pendingAt,noticeUntil=nil,-math.huge
local WHITE = Color3.new(1, 1, 1)

-- Estilo del taladro que lleva un personaje (o el de por defecto).
function Abilities.styleOf(character: Model?)
	if character then
		for _, item in character:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("DrillId") then
				local style = CombatFormulas.drillStyle(item:GetAttribute("DrillId"))
				return style, true
			end
		end
	end
	return CombatFormulas.drillStyle(1), false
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

-- Menos piezas en móvil, y muchas menos con «reducir movimiento»: la forma del efecto se conserva.
local function amount(count: number): number
	return if VFX.quiet() then math.ceil(count * 0.3) elseif VFX.small then math.ceil(count * 0.5) else count
end
-- Tramos de una grieta o de un rayo: en móvil, la mitad y más largos.
local function pieces(count: number): number
	return if VFX.small or VFX.quiet() then math.ceil(count * 0.5) else count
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
		-- En móvil, solo las piezas grandes: la silueta se sigue leyendo.
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 0.9 and not (VFX.small and part.Size.Y < 0.9) then
			local ghost = VFX.part({ Size = part.Size * 1.04, CFrame = part.CFrame, Color = color, Transparency = 0.5 })
			VFX.tween(ghost, time, { Transparency = 1, Size = part.Size * 0.8 })
			task.delay(time + 0.05, ghost.Destroy, ghost)
		end
	end
end

-- Grieta en el suelo: tramos oscuros quebrados con luz dentro, que se abren
-- uno detrás de otro desde el centro.
local function crack(from: Vector3, angle: number, length: number, color: Color3, life: number)
	local segments = pieces(4)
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
		if not VFX.small then
			VFX.dust(spot, Color3.fromRGB(160, 130, 100), 6)
		end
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
	for _ = 1, amount(count) do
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
		local cracks = amount(7)
		for i = 1, cracks do
			crack(floor, start + i / cracks * math.pi * 2, def.radius * (0.8 + math.random() * 0.35), color, 2.2)
		end
		-- Primera oleada cerca, segunda en el borde: se ve cómo avanza la onda.
		for wave, info in { { 0.45, 6, 2.4 }, { 0.9, 10, 3.4 } } do
			local spikes = amount(info[2])
			for i = 1, spikes do
				local angle = start + (i + wave * 0.5) / spikes * math.pi * 2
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
		if now >= nextGhost and not VFX.quiet() then
			nextGhost = now + (if VFX.small then 0.3 else 0.05)
			afterimage(who.Character, color, 0.28)
		end
		if now >= nextFx then
			nextFx = now + (if VFX.small then 0.1 else 0.05)
			local tip = base + dir * length
			VFX.ring(CFrame.lookAt(tip, tip + dir), color, radius * 0.5, radius * 3.5, 0.3)
			local out = Vector3.new(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * radius * 3
			VFX.lightning(tip, tip + out, color, pieces(4), radius * 0.4, 0.12)
			for _, s in { -1, 1 } do
				VFX.streak(base + side * s * radius * 1.2, -dir, WHITE, radius * 5, 0.2)
			end
			local floor = groundBelow(base + dir * length * 0.5)
			VFX.dust(floor, Color3.fromRGB(170, 150, 130), 4)
			if not VFX.small then
				VFX.cubeBurst(floor, { ROCK, ROCK_DARK }, 1, 12, floor.Y, -dir)
			end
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
		for _ = 1, amount(6) do
			VFX.lightning(finish, finish + Vector3.new(math.random(-16, 16), math.random(0, 14), math.random(-16, 16)), color, pieces(6), 2, 0.22)
		end
		local start = math.random() * math.pi * 2
		local cracks, spikes = amount(6), pieces(amount(8))
		for i = 1, cracks do
			crack(floor, start + i / cracks * math.pi * 2, 9 + math.random() * 4, color, 2.4)
		end
		for i = 1, spikes do
			local angle = start + i / spikes * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			spike(floor + out * 7, color, 3.5 + math.random() * 1.5, 1.2 + math.random() * 0.6, math.random() * 0.06, out)
		end
		VFX.cubeBurst(finish, { ROCK, ROCK_DARK, color, WHITE }, if VFX.small then 6 else 14, 34, floor.Y, dir)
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
	VFX.lightning(from, to, color, pieces(7), 1.1, 0.22)
	VFX.lightning(from, to, WHITE, pieces(5), 0.5, 0.14)
	for _ = 1, pieces(2) do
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
			for _ = 1, pieces(3) do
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
			nextGust = now + (if VFX.small then 0.1 else 0.04)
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
		local rings = amount(8)
		for i = 0, rings do
			local at = from + dir * def.length * i / rings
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

local function onAbilityFx(who: Player, abilityName: string, origin: Vector3, dir: Vector3, points, color: Color3?)
	local def = Combat.Abilities[abilityName]
	-- Las especiales de los Brainbots reutilizan el efecto de una habilidad (def.fx).
	local effect = effects[abilityName] or (def and def.fx and effects[def.fx])
	if typeof(who) ~= "Instance" or not who:IsA("Player") or not def or not effect
		or typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
		return
	end
	local style = Abilities.styleOf(who.Character)
	Poses.play(who.Character, POSE[abilityName] or POSE[def.fx] or "Point")
	VFX.sound(if abilityName=="Quake" or abilityName=="Giga" then "Slam" else "Clash", origin)
	effect(who, def, origin, dir, type(points) == "table" and points or {}, color or style.energy)
end
-- Solo el dibujo, el gesto y el sonido (la sala de práctica: allí no hay servidor que confirme).
Abilities.dibuja = onAbilityFx
Abilities.sombra = afterimage
Abilities.IMPACTO = IMPACT -- segundos hasta que el golpe se ve

------------------------------------------------------------------ USO
-- Los efectos, el desplazamiento y la recarga arrancan con la confirmación del servidor.
function Abilities.status()
 local style,held=Abilities.styleOf(player.Character)
 if not held then
  local bag=player:FindFirstChildOfClass("Backpack")
  if bag then style=Abilities.styleOf(bag) end
 end
 local def=Combat.Abilities[style.ability]
 local now=os.clock()
 if pendingAt and now-pendingAt>1.2 then pendingAt=nil noticeUntil=now+1.4 end
 return def,math.max(0,lastUse+(def and def.cooldown or 0)-now),pendingAt~=nil,now<noticeUntil
end

function Abilities.use(target)
 local character=player.Character
 local human=character and character:FindFirstChildOfClass("Humanoid")
 local _,held=Abilities.styleOf(character)
 local def,left,pending=Abilities.status()
 if not def or not held or not human or human.Health<=0 or not character:FindFirstChild("HumanoidRootPart")
  or not remotes or left>0 or pending or Clash.isLocalActive() or Clash.cameraBusy or character:GetAttribute("OnRails")
  or player:GetAttribute("CombatDisabled") then return false end
 pendingAt=os.clock()
 noticeUntil=-math.huge
 remotes.Ability:FireServer(target)
 return true
end

local function accepted(abilityName,aim)
 local def=Combat.Abilities[abilityName]
 if not def then return end
 lastUse=os.clock()
 pendingAt=nil
 noticeUntil=-math.huge
 local character=player.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 if not root then return end
 local style=Abilities.styleOf(character)
 VFX.slam(upper(def.name),style.energy,0.7,0.36)
 if not def.dash then return end
 local dir=Vector3.new(aim.X,0,aim.Z)
 if dir.Magnitude<0.01 then return end
 dir=dir.Unit
 local time=.3
 task.delay(IMPACT[abilityName] or IMPACT[def.fx] or 0,function()
  if not root.Parent then return end
  animate(time,function()
   if root.Parent and not character:GetAttribute("OnRails") then
    root.AssemblyLinearVelocity=dir*(def.dash/time)+Vector3.new(0,root.AssemblyLinearVelocity.Y,0)
   end
  end,function()
   if root.Parent and not character:GetAttribute("OnRails") then root.AssemblyLinearVelocity=dir*8 end
  end)
 end)
end

function Abilities.start(combatRemotes)
 remotes=combatRemotes
 remotes.Ability.OnClientEvent:Connect(function(who,abilityName,origin,dir,points)
  if who==player and typeof(dir)=="Vector3" then accepted(abilityName,dir) end
  onAbilityFx(who,abilityName,origin,dir,points)
 end)
 player.CharacterRemoving:Connect(function() pendingAt=nil end)
end
return Abilities
