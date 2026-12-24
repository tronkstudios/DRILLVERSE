-- Cómo se mueve el Prisma de la Suerte (el modelo, en Shared/PrismaModel). Un Prisma por roca:
--   * nace: la costra índigo se abre y las puntas suben desde el suelo;
--   * vive: un barrido de arcoíris oblicuo recorre las puntas aunque nadie lo pique;
--   * golpe: una onda clara sale del punto donde pega la broca y corre por grietas y franjas;
--   * se gasta: pierde las puntas de fuera; la central aguanta hasta el final para poder picarla;
--   * se rompe: la luz se junta un instante y salen prismas en abanico.
-- Con menos movimiento: franjas quietas, misma silueta, y cada golpe solo aclara un momento.
-- No tiene bucle propio: SuerteController llama a update desde el suyo. No decide nada del juego.
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PrismaModel = require(ReplicatedStorage:WaitForChild("Shared").PrismaModel)
local Effects = require(script.Parent.Effects)
local RockFeel = require(script.Parent.RockFeel)

local PrismaVisual = {}

local TURN = 0.11 -- vueltas de arcoíris por segundo
local WAVE = 15 -- studs por segundo de la onda de un golpe
local WAVE_TIME = 0.24
local BIRTH = 1.05 -- s que tarda en nacer
local FALL = 0.55 -- s que tarda en caer una punta
local JOLT_TIME = 0.35
local STILL_AT = 115 -- más lejos no se anima
local WHITE = Color3.new(1, 1, 1)

local folder: Folder? = nil
local function container(): Folder
	if not folder or not folder.Parent then
		local new = Instance.new("Folder")
		new.Name = "Prismas"
		new.Parent = workspace
		folder = new
	end
	return folder :: Folder
end

local function ease(t: number): number
	return 1 - (1 - math.clamp(t, 0, 1)) ^ 3
end

-- ground = punto del suelo en el centro. mine = es tuyo: el de otro va sin luz ni astillas.
function PrismaVisual.new(ground: Vector3, yaw: number, mine: boolean)
	local data = PrismaModel.build(CFrame.new(ground) * CFrame.Angles(0, yaw, 0))
	local origin = data.origin
	local light: PointLight? = nil
	if mine then
		local core = data.tips[1].bands[2].part
		light = Instance.new("PointLight");
		(light :: PointLight).Range = 13;
		(light :: PointLight).Brightness = 1.4;
		(light :: PointLight).Shadows = false;
		(light :: PointLight).Parent = core
	else
		for _, shard in data.shards do
			shard.part:Destroy()
		end
		data.shards = {}
	end
	data.model.Parent = container()

	local rig = { model = data.model }
	local born = os.clock()
	local lastPaint, still = -math.huge, false
	local waveAt, waveFrom = -math.huge, ground
	local joltAt, joltAxis, joltPower = -math.huge, Vector3.zAxis, 0
	local stage = 0
	local falling: { [any]: number } = {} -- punta = cuándo empezó a caer
	local gone: { [any]: boolean } = {}
	local placed = false -- la postura quieta ya está puesta

	-- Un golpe confirmado en `point`. strength = cuánto sacude (0 a 2).
	function rig.hit(point: Vector3, from: Vector3?, strength: number?)
		waveAt, waveFrom = os.clock(), point
		if from and not RockFeel.reducedMotion() then
			local away = (ground - from) * Vector3.new(1, 0, 1)
			joltAxis = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
			joltAt, joltPower, placed = os.clock(), strength or 1, false
		end
	end

	function rig.setStage(new: number)
		if new <= stage then
			return
		end
		stage = new
		for _, tip in data.tips do
			if tip.spec.keep < stage and not falling[tip] and not gone[tip] then
				falling[tip] = os.clock()
				placed = false
				local top = (origin * tip.foot * CFrame.new(0, tip.spec.height * 0.6, 0)).Position
				for i = 1, 3 do
					Effects.chips(top, tip.bands[i * 2].part.Color, tip.bands[i * 2].part.Color, "crystal", 3, 13, { floor = ground.Y, size = 0.5 })
				end
			end
		end
	end

	-- Altura a la que queda ahora la punta más alta (para apuntar el taladro).
	function rig.topY(): number
		return ground.Y + data.tips[1].spec.height * (if stage >= 3 then 0.75 else 0.95)
	end

	local function place(now: number, reduced: boolean)
		local age = (now - born) / BIRTH
		local moving = age < 1 and not reduced
		local shakeT = (now - joltAt) / JOLT_TIME
		local shake = CFrame.identity
		if shakeT < 1 and not reduced then
			moving = true
			local wave = joltPower * math.exp(-shakeT * 5) * math.cos(shakeT * 18)
			shake = CFrame.new(joltAxis * wave * 0.13) * CFrame.new(ground) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(joltAxis), wave * 0.035) * CFrame.new(-ground)
		end
		local base = shake * origin
		for index, tip in data.tips do
			if gone[tip] then
				continue
			end
			local move = CFrame.identity
			if not reduced and age < 1 then
				-- Suben una tras otra, la central primero.
				local rise = ease((age - 0.28 - index * 0.06) / 0.42)
				move = tip.foot * CFrame.new(0, -tip.spec.height * (1 - rise), 0) * tip.foot:Inverse()
			end
			local fell = falling[tip]
			if fell then
				local t = if reduced then 1 else (now - fell) / FALL
				if t >= 1 then
					falling[tip], gone[tip] = nil, true
					tip.model:Destroy()
					continue
				end
				moving = true
				local out = CFrame.Angles(0, -tip.spec.toward, 0)
				move = tip.foot * CFrame.new(0, -tip.spec.height * t * t, 0) * tip.foot:Inverse() * CFrame.new(tip.spec.at) * out * CFrame.Angles(0, 0, -t * t * 1.1) * out:Inverse() * CFrame.new(-tip.spec.at)
			end
			for _, band in tip.bands do
				band.part.CFrame = base * move * band.base
			end
		end
		local open = if reduced then 1 else ease(age / 0.55)
		for _, rock in data.rocks do
			-- La costra empieza cerrada sobre el centro y se abre.
			rock.part.CFrame = base * CFrame.new(-rock.out * 1.15 * (1 - open) + Vector3.new(0, 0.5 * (1 - open), 0)) * rock.base
		end
		for _, crack in data.cracks do
			crack.part.CFrame = base * crack.base
		end
		placed = not moving
	end

	local function paint(now: number, frozen: boolean)
		local turn = if frozen then 0 else (now - born) * TURN
		local function wave(position: Vector3): number
			local age = now - waveAt - (position - waveFrom).Magnitude / (if frozen then math.huge else WAVE)
			return if age < 0 or age > WAVE_TIME then 0 else (1 - age / WAVE_TIME) * (if frozen then 0.3 else 0.5)
		end
		for _, tip in data.tips do
			if not gone[tip] then
				for _, band in tip.bands do
					local pulse = wave(band.part.Position)
					band.part.Color = PrismaModel.color(tip.spec.hue, band.fraction, -turn):Lerp(WHITE, pulse)
				end
			end
		end
		for _, crack in data.cracks do
			crack.part.Color = PrismaModel.color(crack.hue, 0, -turn):Lerp(WHITE, wave(crack.part.Position))
		end
		if light then
			light.Color = PrismaModel.color(0, 0.5, -turn):Lerp(WHITE, 0.45)
			light.Brightness = 1.4 + 1.6 * math.clamp(1 - (now - waveAt) / 0.25, 0, 1)
		end
	end

	-- Una vez por fotograma. distance = de la cámara al Prisma.
	function rig.update(now: number, reduced: boolean, distance: number)
		if not rig.model.Parent then
			return
		end
		if not placed then
			place(now, reduced)
		end
		local frozen = reduced or distance > STILL_AT
		local fresh = now - waveAt < 1.2
		if frozen and still and not fresh then
			return
		end
		-- Cerca, 30 veces por segundo; de lejos o si es de otro jugador, 10.
		if now - lastPaint < (if distance < 60 and mine then 1 / 31 else 0.1) then
			return
		end
		lastPaint, still = now, frozen
		paint(now, frozen)
		for i, shard in data.shards do
			local a = shard.angle + (if frozen then 0 else (now - born) * 0.8)
			local bob = if frozen then 0 else math.sin(now * 2 + i * 2) * 0.25
			shard.part.CFrame = origin * CFrame.Angles(0, a, 0) * CFrame.new(2.6, shard.height + bob, 0) * CFrame.Angles(0, if frozen then 0 else now * 1.5, 0.3)
			shard.part.Color = PrismaModel.color(i / 3, 0.2, if frozen then 0 else -now * TURN)
		end
	end

	function rig.destroy()
		rig.model:Destroy()
	end

	-- Rotura: la luz se concentra y estalla en un abanico de prismas. Se destruye solo.
	function rig.shatter()
		local top = ground + Vector3.new(0, 2.4, 0)
		local reduced = RockFeel.reducedMotion()
		if not reduced then
			for _, tip in data.tips do
				if not gone[tip] then
					for _, band in tip.bands do
						TweenService:Create(band.part, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = band.part.Color:Lerp(WHITE, 0.8), Size = band.part.Size * 0.72, CFrame = band.part.CFrame:Lerp(CFrame.new(top) * band.part.CFrame.Rotation, 0.35) }):Play()
					end
				end
			end
		end
		task.delay(if reduced then 0 else 0.14, function()
			rig.model:Destroy()
			local camera = workspace.CurrentCamera
			local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
			local count = if mine then 9 else 4
			for i = 1, count do
				local a = math.pi * (0.1 + 0.8 * (i - 1) / (count - 1)) -- abanico de lado a lado, hacia arriba
				local color = Color3.fromHSV((i - 1) / count, 0.8, 1)
				Effects.chips(top, color, color, "crystal", 2, 20, { floor = ground.Y, size = 0.75, direction = right * math.cos(a) * 1.4 + Vector3.new(0, math.sin(a) * 1.5, 0) })
			end
		end)
	end

	return rig
end

return PrismaVisual
