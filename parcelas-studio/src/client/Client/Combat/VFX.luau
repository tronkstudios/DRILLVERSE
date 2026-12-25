-- Efectos visuales del combate, todos hechos por código (sin assets):
-- chispas, destellos, anillos, taladros de energía, fragmentos de mineral con
-- cámara lenta de verdad (se simulan a mano), sacudidas de cámara y textos.
-- El dibujo suelto lo pone FxFondo (reservas y presupuesto comunes); aquí quedan los nombres de siempre.
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Combat = require(ReplicatedStorage:WaitForChild("Shared").Config.Combat)
local CombatFormulas = require(ReplicatedStorage:WaitForChild("Shared").CombatFormulas)

local player = Players.LocalPlayer
local VFX = {}
local Mixer = require(script.Parent.Parent.Controllers.SoundController)
local Talla = require(ReplicatedStorage.Shared.Talla)
local Controllers = script.Parent.Parent.Controllers
local FxFondo = require(Controllers.FxFondo)
local FxGrietas = require(Controllers.FxGrietas)
local FxPaleta = require(Controllers.FxPaleta)
local FloatingNumbers = require(Controllers.FloatingNumbers)
local RockFeel = require(Controllers.RockFeel)
local reduced = RockFeel.reducedMotion
local smallDevice=game:GetService("UserInputService").TouchEnabled
VFX.quiet,VFX.small=reduced,smallDevice
local samples={Hit="golpeTaller",Clash="paradaTaller",Finisher="sismoTaller",Shatter="fracturaTaller",Quake="sismoTaller",
 Slash="corteTaller",Dodge="esquivaTaller",Warn="avisoTaller",Parry="paradaTaller",Slam="sismoTaller"}

local folder: Folder
local gui: ScreenGui
local shakes = {}
local sims = {} -- cubos simulados a mano
local wasShaking = false
VFX.timeScale = 1 -- lo baja el remate para la cámara lenta

local function ensure()
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "CombatVFX"
		folder.Parent = workspace
	end
	if not gui or not gui.Parent then
		gui = Instance.new("ScreenGui")
		gui.Name = "CombatFxGui"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 50
		gui.Parent = player:WaitForChild("PlayerGui")
	end
end

function VFX.folder(): Folder
	ensure()
	return folder
end

function VFX.gui(): ScreenGui
	ensure()
	return gui
end

function VFX.part(props): Part
	ensure()
	local part = Talla.make(props.Talla)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	for key, value in props do
		if key~="Talla" then (part :: any)[key] = value end
	end
	if props.Talla then Talla.fit(part,props.Size,props.CFrame or CFrame.new()) end
	part.Parent = folder
	return part
end

function VFX.tween(object: Instance, time: number, goal, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local tween = TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

function VFX.sound(key: string, position: Vector3?, pitch: number?, gain: number?)
	if not Mixer.audible("sfx") then return end
	local clip=samples[key]
	if clip and Mixer.hasSample(clip) then
		Mixer.play(clip,position,pitch or 1,gain or 1,if key=="Warn" or key=="Parry" then 3 else 2)
		return
	end
	local id = Combat.Sounds[key] or (if key=="Parry" then Combat.Sounds.Clash elseif key=="Slam" then Combat.Sounds.Quake else nil)
	if not id or id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = 0.49*(gain or 1)
	sound.PlaybackSpeed=pitch or 1
	sound.SoundGroup=Mixer.sfxOutput
	if position then
		local holder = VFX.part({ Transparency = 1, Size = Vector3.one, Position = position })
		sound.Parent = holder
		Debris:AddItem(holder, 6)
	else
		sound.Parent = VFX.gui()
		Debris:AddItem(sound, 6)
	end
	sound:Play()
end

------------------------------------------------------------------ PARTÍCULAS
-- Todo lo que se lanza y se olvida sale de las reservas de FxFondo: no crea piezas ni emisores en cada golpe, respeta
-- el presupuesto del móvil y ya sabe qué hacer con «reducir destellos» y «reducir movimiento».
local ARRIBA = Vector3.yAxis
local MIO = FxFondo.MIO
local emite = FxFondo.emite
local energia = FxPaleta.energia

function VFX.sparks(position: Vector3, color: Color3, count: number?, speed: number?)
	emite("astilla", position, nil, energia(color), (count or 20) * 0.6, MIO, 1, math.clamp((speed or 30) / 24, 0.4, 2.4), 180)
end

function VFX.dust(position: Vector3, color: Color3, count: number?)
	emite("polvo", position, ARRIBA, color:Lerp(FxPaleta.COLOR.blanco, 0.25), (count or 25) * 0.5, MIO, 2, 1.2, 76)
end

-- Destello redondo con su luz. Como mucho tres por segundo, entre todos los efectos.
function VFX.flash(position: Vector3, color: Color3, size: number, time: number?)
	if RockFeel.reducedFlashes() or RockFeel.tryFlash() then
		emite("fogonazo", position, nil, energia(color), 1, MIO, size / 4.4)
		FxFondo.luz(position, color, 3, size * 3, time or 0.35)
	else
		emite("contacto", position, nil, energia(color), 1, MIO, size / 2)
	end
end

-- Onda expansiva: anillo plano perpendicular al eje Z del cframe.
function VFX.ring(cframe: CFrame, color: Color3, _fromSize: number, toSize: number, _time: number?)
	if emite("onda", cframe.Position, cframe.LookVector, energia(color), 1, MIO, toSize / 12) == 0 then
		emite("guino", cframe.Position, nil, energia(color), 1, MIO, 1.4) -- con «reducir movimiento», un guiño quieto
	end
end

-- Destello de cuatro puntas mirando a la cámara.
function VFX.star(position: Vector3, color: Color3, length: number, _time: number?)
	emite("destello", position, nil, energia(color), 1, MIO, length / 3)
end

-- Estela luminosa pegada a una pieza que se mueve.
function VFX.trail(part: BasePart, color: Color3, width: number, lifetime: number?)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, width / 2, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -width / 2, 0)
	a1.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	trail.Lifetime = lifetime or 0.35
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = part
	return trail
end

-- Rayo quebrado entre dos puntos (dura un parpadeo).
function VFX.lightning(from: Vector3, to: Vector3, color: Color3, _segments: number?, _jitter: number?, time: number?)
	FxFondo.rayo(from, to, energia(color), 0.3, math.max(time or 0.12, 0.16), MIO)
end

-- Raya de luz que sale disparada (líneas de velocidad en el mundo).
function VFX.streak(position: Vector3, direction: Vector3, color: Color3, length: number, time: number?)
	local h = if reduced() or direction.Magnitude < 0.01 or not FxFondo.seVe(position, MIO) then nil else FxFondo.haz(MIO)
	if not h then
		return
	end
	local hacia = direction.Unit
	h.a.WorldPosition, h.b.WorldPosition = position, position
	h.haz.Color = ColorSequence.new(energia(color))
	h.haz.Brightness, h.haz.Transparency = 1.6, NumberSequence.new(0.1)
	h.haz.Width0, h.haz.Width1 = 0, 0.3
	FxFondo.anima(time or 0.3, function(u)
		h.a.WorldPosition = position + hacia * length * u * u
		h.b.WorldPosition = position + hacia * length * math.min(0.3 + 1.1 * u, 1.2)
		h.haz.Width1 = 0.3 * (1 - u)
	end, function()
		FxFondo.deja(h)
	end)
end

-- Columna de luz vertical.
function VFX.pillar(position: Vector3, color: Color3, width: number, height: number, time: number?)
	FxFondo.columna(position, energia(color), height, width * 0.6, math.max(time or 0.6, 0.4), MIO)
end

-- El suelo se raja y queda la marca un momento.
function VFX.scorch(position: Vector3, size: number, time: number?)
	FxGrietas.raja(position, math.clamp(size / 2, 2, 16), Color3.fromRGB(96, 78, 104), math.min(time or 2.5, 2.5), MIO, 6)
end

-- Motas de luz flotando despacio alrededor de un punto (ambiente del choque).
function VFX.motes(position: Vector3, color: Color3, radius: number)
	local holder = VFX.part({ Transparency = 1, Size = Vector3.new(radius, radius * 0.6, radius), Position = position })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.28), NumberSequenceKeypoint.new(1, 0) })
	emitter.Speed = NumberRange.new(1, 5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(0.6, 1.4)
	emitter.Rate = 70
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.Parent = holder
	return holder
end

-- Golpe de zoom: el campo de visión se abre de golpe y vuelve.
function VFX.fovPunch(amount: number, time: number?)
	local camera = workspace.CurrentCamera
	if reduced() or not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local base = 70
	camera.FieldOfView = base + amount
	VFX.tween(camera, time or 0.25, { FieldOfView = base })
end

------------------------------------------------------------------ TALADRO DE ENERGÍA
-- Cono escalonado de neón con una espiral blanca. No tiene físicas: se
-- recoloca entero con :update(cframe, escala, giro, transparencia).
-- El cframe es la BASE del cono; la punta queda a `length` studs hacia -Z.
local EnergyDrill = {}
EnergyDrill.__index = EnergyDrill

function VFX.energyDrill(length: number, radius: number, color: Color3)
	local self = setmetatable({ parts = {}, length = length, radius = radius, alive = true }, EnergyDrill)
	if Talla.has("Rosca") then
		-- Un núcleo, una hélice y una sola punta. Conservar el eje de los moldes al escalarlos.
		local rz=CFrame.Angles(-math.pi*.5,0,0)
		local function add(style,z,diam,h,tint,fade)
			local part=VFX.part({Talla=style,Size=Vector3.new(diam,h,diam),Color=tint,Transparency=1,CFrame=CFrame.new(0,0,-z)*rz})
			table.insert(self.parts,{part=part,offset=part.CFrame,size=part.Size,base=fade})
		end
		add("Broca",length*.46,2*radius,length*.92,color,.51)
		add("Rosca",length*.46,2.1*radius,length*.913,color:Lerp(Color3.new(1,1,1),.64),.16)
		add("Broca",length*.911,radius*.439,length*.178,Color3.new(1,1,1),.08)
		return self
	end
	local slices = 9
	for i = 1, slices do
		local t = (i - 0.5) / slices
		local diameter = radius * 2 * (1 - t) + 0.15
		local thickness = length / slices + 0.02
		local part = VFX.part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(thickness, diameter, diameter),
			Color = color:Lerp(Color3.new(1, 1, 1), t * 0.5),
			Transparency = 0.35,
		})
		table.insert(self.parts, {
			part = part,
			offset = CFrame.new(0, 0, -length * t) * CFrame.Angles(0, math.rad(90), 0),
			size = part.Size,
			base = 0.35,
		})
	end
	-- Rosca en espiral (dos hélices de cubitos blancos).
	local turns, perTurn = 3, 10
	for helix = 0, 1 do
		for i = 0, turns * perTurn do
			local t = i / (turns * perTurn)
			local angle = t * turns * math.pi * 2 + helix * math.pi
			local r = radius * (1 - t) + 0.12
			local size = math.max(radius * 0.22 * (1 - t * 0.6), 0.12)
			local part = VFX.part({ Size = Vector3.new(size, size, size * 1.6), Color = Color3.new(1, 1, 1), Transparency = 0.1 })
			table.insert(self.parts, {
				part = part,
				offset = CFrame.new(math.cos(angle) * r, math.sin(angle) * r, -length * t) * CFrame.Angles(0, 0, angle),
				size = part.Size,
				base = 0.1,
			})
		end
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 8
	light.Brightness = 2
	light.Parent = self.parts[1].part
	return self
end

function EnergyDrill:update(cframe: CFrame, scale: number?, spin: number?, transparency: number?)
	if not self.alive then
		return
	end
	local s = math.max(scale or 1, 0.01)
	local rotated = cframe * CFrame.Angles(0, 0, spin or 0)
	local fade = math.clamp(transparency or 0, 0, 1)
	for _, entry in self.parts do
		local offset = entry.offset
		entry.part.Size = entry.size * s
		entry.part.CFrame = rotated * (offset.Rotation + offset.Position * s)
		entry.part.Transparency = entry.base + (1 - entry.base) * fade
	end
end

function EnergyDrill:destroy()
	self.alive = false
	for _, entry in self.parts do
		entry.part:Destroy()
	end
	table.clear(self.parts)
end

------------------------------------------------------------------ CUBOS DE MINERAL
-- El enemigo revienta en cubos. Se simulan a mano para que la cámara lenta
-- (VFX.timeScale) les afecte de verdad.
function VFX.cubeBurst(position: Vector3, colors: { Color3 }, count: number, power: number, groundY: number, axis: Vector3?)
	if reduced() then count=math.min(4,count) elseif smallDevice then count=math.ceil(count*.56) end
	for i = 1, count do
		local size = math.random(5, 13) / 10
		local color = colors[math.random(1, #colors)]
		local part = VFX.part({
			Talla=if i%3==0 then "Cristal" else "Roca",
			Size = Vector3.new(1,if i%3==0 then 1.65 else .87,.92) * size,
			Color = color,
			Material = (i % 3 == 0) and Enum.Material.Neon or Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(position + Vector3.new(math.random(-10, 10), math.random(-10, 10), math.random(-10, 10)) / 8)
				* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
		})
		local direction = Vector3.new(math.random(-100, 100), math.random(-20, 100), math.random(-100, 100))
		direction = direction.Magnitude > 1 and direction.Unit or Vector3.yAxis
		local velocity = direction * power * (0.5 + math.random())
		if axis then
			velocity += axis * power * 0.7 -- salen despedidos en la dirección del taladro
		end
		if i % 3 == 0 then
			VFX.trail(part, color, size * 0.8, 0.3)
		end
		table.insert(sims, {
			part = part,
			velocity = velocity,
			spin = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8)),
			groundY = groundY + size / 2,
			life = 3.2 + math.random(),
			age = 0,
		})
	end
end

------------------------------------------------------------------ PANTALLA
local velo: Frame? = nil
function VFX.screenFlash(color: Color3, time: number?, strength: number?)
	local frame = velo
	if not frame or frame.Parent ~= VFX.gui() then
		frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BorderSizePixel = 0
		frame.ZIndex = 20
		frame.Parent = VFX.gui()
		velo = frame
	end
	-- «Reducir destellos»: un velo tenue que se va despacio, nunca la pantalla entera de golpe.
	local suave = RockFeel.reducedFlashes()
	local f = frame :: Frame
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - math.min(strength or 1, if suave then 0.18 else 0.7)
	VFX.tween(f, if suave then 0.8 else time or 0.4, { BackgroundTransparency = 1 })
end

-- Texto grande que entra de golpe y se desvanece.
function VFX.slam(text: string, color: Color3, time: number?, yScale: number?)
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, yScale or 0.28)
	label.Size = UDim2.fromScale(0.9, 0.16)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromRGB(20, 10, 30)
	label.Text = text
	label.Rotation = -4
	label.ZIndex = 15
	label.Parent = VFX.gui()
	local scale = Instance.new("UIScale")
	scale.Scale = 2.6
	scale.Parent = label
	VFX.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	local t = time or 1.2
	task.delay(t, function()
		VFX.tween(label, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
		Debris:AddItem(label, 0.4)
	end)
	return label
end

-- Número de daño flotante en el mundo (los de FloatingNumbers, que ya tienen reserva).
function VFX.damageNumber(position: Vector3, text: string, color: Color3)
	FloatingNumbers.show(position, text, color, 1.6, 0.8)
end

-- Efecto de Lighting temporal (ColorCorrection, DepthOfField, Blur...).
function VFX.lighting(className: string, props)
	local effect = Instance.new(className)
	effect.Name = "Combat" .. className
	for key, value in props do
		(effect :: any)[key] = value
	end
	effect.Parent = Lighting
	return effect
end

------------------------------------------------------------------ SACUDIDA
function VFX.shake(magnitude: number, time: number)
	if reduced() then return end
	table.insert(shakes, { magnitude = magnitude, time = time, age = 0 })
end

-- Desplazamiento de sacudida actual (lo usan las cámaras de cinemática).
function VFX.shakeOffset(): Vector3
	local total = 0
	for _, shake in shakes do
		total += shake.magnitude * (1 - shake.age / shake.time)
	end
	if total <= 0 then
		return Vector3.zero
	end
	return Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * total
end

-- Color de energía del taladro que lleva un personaje.
function VFX.energyOf(character: Model?): Color3
	if character then
		for _, tool in character:GetChildren() do
			if tool:IsA("Tool") and tool:GetAttribute("DrillId") then
				return CombatFormulas.drillStyle(tool:GetAttribute("DrillId")).energy
			end
		end
	end
	return Combat.PLAYER_ENERGY
end

-- Punta del taladro que lleva un personaje (CFrame mirando hacia delante).
function VFX.drillTip(character: Model?): CFrame?
	if not character then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	for _, tool in character:GetChildren() do
		if tool:IsA("Tool") and tool:GetAttribute("DrillId") then
			local handle = tool:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local tip=tool:GetAttribute("BitTipZ")
				if typeof(tip)=="number" then return handle.CFrame*CFrame.new(0,if tool:GetAttribute("ArmMounted") then 0 else .75,tip) end
				local minZ = -1
				for _, part in tool:GetDescendants() do
					if part:IsA("BasePart") then
						local z = handle.CFrame:PointToObjectSpace(part.Position).Z - math.max(part.Size.X, part.Size.Z) / 2
						minZ = math.min(minZ, z)
					end
				end
				return handle.CFrame * CFrame.new(0, 0.75, minZ)
			end
		end
	end
	if root and root:IsA("BasePart") then
		return root.CFrame * CFrame.new(1.5, 0, -3)
	end
	return nil
end

function VFX.start()
	ensure()
	FxFondo.start()
	FxGrietas.start()
	RunService.RenderStepped:Connect(function(dt)
		-- Sacudidas: con la cámara normal se aplican al CameraOffset del humanoide.
		for i = #shakes, 1, -1 do
			shakes[i].age += dt
			if shakes[i].age >= shakes[i].time then
				table.remove(shakes, i)
			end
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		-- Solo se toca CameraOffset mientras hay sacudida (y una vez más para dejarlo a cero).
		if humanoid and (#shakes > 0 or wasShaking) then
			humanoid.CameraOffset = VFX.shakeOffset() * 0.5
		end
		wasShaking = #shakes > 0

		-- Cubos de mineral.
		local scaled = dt * VFX.timeScale
		for i = #sims, 1, -1 do
			local sim = sims[i]
			sim.age += scaled
			sim.velocity += Vector3.new(0, -70, 0) * scaled
			local position = sim.part.Position + sim.velocity * scaled
			if position.Y < sim.groundY then
				position = Vector3.new(position.X, sim.groundY, position.Z)
				sim.velocity = Vector3.new(sim.velocity.X * 0.6, -sim.velocity.Y * 0.45, sim.velocity.Z * 0.6)
				sim.spin *= 0.6
			end
			sim.part.CFrame = CFrame.new(position) * sim.part.CFrame.Rotation
				* CFrame.Angles(sim.spin.X * scaled, sim.spin.Y * scaled, sim.spin.Z * scaled)
			local left = sim.life - sim.age
			if left <= 0 then
				sim.part:Destroy()
				table.remove(sims, i)
			elseif left < 0.6 then
				sim.part.Size = Vector3.one * math.max(sim.part.Size.X - dt * 1.5, 0.05)
			end
		end
	end)
end

return VFX
