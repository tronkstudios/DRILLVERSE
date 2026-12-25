-- Da vida a los robots (solo se ve, no cambia nada del juego).
-- El servidor mueve la raíz a 20 pasos por segundo; aquí se suaviza y se mueven las articulaciones
-- que crea RobotModels (Base, Body, Head, ArmL, ArmR, LegL, LegR, Bit, Wheel, Prop, Orbit).
-- Lee del modelo los atributos que pone MinerService:
--   Estado ("pica", "anda", "lucha", "mira"), Golpes y Rotas (suben de uno en uno) y Polvo (color).
-- También anima los robots de exposición (etiqueta RobotExpo).
-- Rendimiento: anima como mucho MAX robots, los más cercanos; los lejanos van a un tercio de pasos.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")

local Talla=require(game.ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Talla"))
local player = Players.LocalPlayer
local Bag = require(game.ReplicatedStorage.Shared:WaitForChild("MochilaMinero"))
local sounds
task.spawn(function()
	local ps=player:WaitForChild("PlayerScripts")
	local client=ps:WaitForChild("Client")
	sounds=require(client:WaitForChild("Controllers"):WaitForChild("SoundController"))
end)
local function clearBag(rig)
	if rig.bag then rig.bag.model:Destroy() rig.bag=nil end
end
local folder = workspace:WaitForChild("Miners")

local NEAR, FAR = 60, 150
local MAX, MAX_SLOW = 18, 8 -- con pocos FPS se animan menos
local CHEER = 0.95 -- segundos de celebración
local sin, cos, abs, exp, pi = math.sin, math.cos, math.abs, math.exp, math.pi
local C, A = CFrame.new, CFrame.Angles
local FLAT = Vector3.new(1, 0, 1)

local rigs = {} -- [Model] = rig
local baseOf = setmetatable({}, { __mode = "k" }) -- [Weld] = C0 de fábrica
local slow = false -- el dispositivo va justo

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do
		e[k] = v
	end
	e.Parent = parent
	return e
end

-- En las parcelas los robots fijos tienen un banco de trabajo. El montón del
-- decorado está al fondo. Cada herramienta necesita además su propia cara de
-- mineral: un volador muerde hacia abajo, un topo ataca de frente con dos manos.
-- Esta veta es local, no bloquea caminos ni rayos, no da recompensas por sí sola.
local function clearBank(rig)
	if rig.bank then rig.bank:Destroy() rig.bank=nil end
end

local function bankFor(rig)
	local model=rig.model
	local home=model:GetAttribute("Banco")
	local height=model:GetAttribute("AlturaBanco")
	if not home or not height or not next(rig.contacts) or not rig.root then return end
	local bank=Instance.new("Model")
	bank.Name="VetaDeTrabajo"
	local tint=model:GetAttribute("Polvo") or Color3.fromRGB(130,226,240)
	local base=Color3.fromRGB(65,65,91):Lerp(tint,.21)
	local white=Color3.new(1,1,1)
	local flyer=model:GetAttribute("Cuerpo")=="flyer"
	local V=Vector3.new
	local function part(name,size,cf,color,lit)
		local isGem=name=="Cristal" or name=="Esquirla"
		local p=Talla.make(if isGem then "Cristal" elseif name=="Canto" then "Diamante" else "Roca")
		p.Name=name
		p.Anchored=true
		p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=false,false,false,false
		p.Color=color
		p.Material=if lit then Enum.Material.Neon else Enum.Material.Slate
		p.Size=size
		Talla.fit(p,size,home*cf)
		p.Parent=bank
		return p
	end
	for joint,fx in rig.contacts do
		local offset=fx.at
		if not offset then continue end
		local sign=if offset.X<0 then -1 else 1
		local x=if flyer then offset.X else offset.X+sign*.14
		local z=if flyer then offset.Z else offset.Z-.68
		local tall=if flyer then math.max(.4,height+offset.Y-.08) else math.max(.85,height+offset.Y+.27-math.abs(offset.Z)*.115)
		local foot=C(x,-height,z)
		local target=foot*C(0,tall,0)
		part("Ganga",V(1.59,tall,1.52),foot*C(0,tall*.50,0)*A(0,.14*sign,0),base,false)
		part("Roca",V(1.04,tall*.76,1.13),foot*C(sign*.68,tall*.36,.16)*A(.14,1.12,-.21*sign),base:Lerp(white,.14),false)
		part("Roca",V(1.24,tall*.55,.96),foot*C(-sign*.54,tall*.24,-.34)*A(-.22,.25,.19*sign),base:Lerp(white,.08),false)
		local stratum=if flyer then target*C(0,-.045,0) else target*C(0,-.45,.64)*A(math.pi/2,0,0)
		local ore=part("Frente",V(.96,.24,.89),stratum*A(0,.63,0),tint,false)
		ore.Material=Enum.Material.SmoothPlastic
		local gem=target*C(sign*.58,-.08,-.32)*A(-.27,.1,-sign*.38)
		part("Cristal",V(.43,.88,.47),gem,tint,false)
		part("Canto",V(.37,.16,.41),gem*C(0,.45,0),tint:Lerp(white,.66),true)
		local sliver=target*C(-sign*.44,-.17,-.37)*A(.11,.75,sign*.40)
		part("Esquirla",V(.34,.75,.32),sliver,tint:Lerp(white,.37),false)
		fx.ore=ore
		fx.goal=ore.Position+(if flyer then Vector3.yAxis else -home.LookVector)*.12
		fx.tint=tint
	end
	bank.Parent=workspace
	rig.bank=bank
end

local function one(rig, name: string): BasePart?
	return rig.one[name] and rig.one[name].part
end

-- Busca articulaciones, ojos y adornos. Se repite si llegan o se van piezas (streaming, gorro).
local function collect(rig)
	clearBank(rig)
	rig.dirty = nil
	local model = rig.model
	rig.root = model:FindFirstChild("Root")
	rig.one, rig.bits, rig.wheels, rig.props, rig.orbits = {}, {}, {}, {}, {}
	rig.eyes, rig.happy, rig.auras = {}, {}, {}
	local hat = model:FindFirstChild("GorroNavidad") ~= nil
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		if part:GetAttribute("Joint") then
			local weld = part:FindFirstChild("Joint")
			if weld then
				baseOf[weld] = baseOf[weld] or weld.C0
				local item = { weld = weld, base = baseOf[weld], part = part, radius = part:GetAttribute("Radius") }
				local list = part.Name == "Bit" and rig.bits or part.Name == "Wheel" and rig.wheels or part.Name == "Prop" and rig.props or part.Name == "Orbit" and rig.orbits
				if list then
					table.insert(list, item)
				else
					rig.one[part.Name] = item
				end
			end
		elseif part.Name == "Eye" then
			table.insert(rig.eyes, part)
		elseif part.Name == "EyeHappy" then
			table.insert(rig.happy, part)
		elseif part.Name == "Tocado" then
			part.LocalTransparencyModifier = hat and 1 or 0
		end
		local aura = part:FindFirstChild("Aura") or part:FindFirstChild("Humo")
		if aura and not (hat and part.Name == "Tocado") then
			table.insert(rig.auras, aura)
		elseif aura then
			aura.Enabled = false
		end
	end
	rig.aurasOn = nil
	rig.faceNow = nil
	-- El adorno giratorio de Viviente es una broca de cabeza, no un punto de impacto.
	local contacts = {}
	if not rig.expo then
		for _,bit in rig.bits do
			local joint = bit.part
			local distance = joint:GetAttribute("Longitud")
			if not distance then continue end
			local fx = rig.contacts and rig.contacts[joint]
			if not fx or not fx.tip.Parent then
				local tip = Instance.new("Attachment")
				tip.Name = "Punta"
				tip.Position = Vector3.new(0, 0, -distance * model:GetScale())
				tip.Parent = joint
				fx = {tip = tip}
				fx.dust = emitter(tip, {
					Texture = "rbxasset://textures/particles/smoke_main.dds", Size = NumberSequence.new(0.5, 1.7), Transparency = NumberSequence.new(0.35, 1),
					Lifetime = NumberRange.new(0.35, 0.65), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(180, 180), Drag = 4, LightInfluence = 1,
				})
				fx.sparks = emitter(tip, {
					Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-0.67, -0.38),
					Color = ColorSequence.new(Color3.fromRGB(255, 240, 180), Color3.fromRGB(255, 138, 31)), LightEmission = 1, LightInfluence = 0,
					Size = NumberSequence.new(0.19, 0), Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(9, 16), SpreadAngle = Vector2.new(70, 70),
					Acceleration = Vector3.new(0, -40, 0), EmissionDirection = Enum.NormalId.Back,
				})
				fx.coins = emitter(tip, {
					Color = ColorSequence.new(Color3.fromRGB(255, 214, 70)), LightEmission = 0.7, LightInfluence = 0,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 0) }),
					Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(9, 14), SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(0, -22, 0),
					EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-200, 200),
				})
			end
			if not fx.at and rig.root then
				fx.at=rig.root.CFrame:PointToObjectSpace(fx.tip.WorldPosition)
			end
			fx.arm=bit.weld.Part0 and rig.one[bit.weld.Part0.Name]
			fx.localTip=bit.base:PointToWorldSpace(fx.tip.Position)
			contacts[joint] = fx
		end
	end
	rig.contacts = contacts
	rig.both = false -- un taladro en cada brazo
	for _, bit in rig.bits do
		rig.both = rig.both or one(rig, "ArmL") ~= nil and bit.weld.Part0 == one(rig, "ArmL")
	end
end

local function setFace(rig, mode)
	if rig.faceNow == mode then
		return
	end
	rig.faceNow = mode
	for _, part in rig.eyes do
		part.Transparency = mode == "open" and 0 or 1
	end
	local color = rig.eyes[1] and rig.eyes[1].Color
	for _, part in rig.happy do
		part.Transparency = mode == "happy" and 0 or 1
		if color then
			part.Color = color
		end
	end
end

local function adopt(model)
	if not model:IsA("Model") or rigs[model] or not model:IsDescendantOf(workspace) then
		return
	end
	local rig = {
		model = model, expo = model:HasTag("RobotExpo"), dirty = os.clock(), phase = math.random() * 10, owed = 0, hit = 0, cheer = 0, move = 0, drill = 0,
		speed = 0, stride = 0, roll = 0, spin = 0, look = 0, lookGoal = 0, nextLook = 0, nextBlink = 0, nextCheer = os.clock() + 4 + math.random() * 8,
		hits = model:GetAttribute("Golpes") or 0, broken = model:GetAttribute("Rotas") or 0, links = {},
	}
	rigs[model] = rig
	local function touched()
		rig.dirty = rig.dirty or os.clock()
	end
	table.insert(rig.links, model.ChildAdded:Connect(touched))
	table.insert(rig.links, model.ChildRemoved:Connect(touched))
end

local function drop(model)
	local rig = rigs[model]
	if rig then
		clearBank(rig)
		clearBag(rig)
		for _, link in rig.links do
			link:Disconnect()
		end
		rigs[model] = nil
	end
end

local function set(item, pose)
	if item then
		item.weld.C0 = item.base * pose
	end
end

local function rest(rig) -- lejos: todo vuelve a su sitio una vez y deja de gastar
	if rig.resting then
		return
	end
	rig.resting = true
	clearBag(rig)
	clearBank(rig)
	for _, item in rig.one do
		item.weld.C0 = item.base
	end
	for _, aura in rig.auras do
		aura.Enabled = false
	end
	rig.aurasOn = false
	rig.smooth = nil
end

local function approach(value, goal, rate, dt)
	return value + (goal - value) * (1 - exp(-rate * dt))
end

local function animate(rig, dt, now, distance, calm, flashes)
	local root, one, model = rig.root, rig.one, rig.model
	if not one.Base then
		return
	end
	rig.resting = false
	local kind = model:GetAttribute("Cuerpo")
	local flyer, walks = kind == "flyer", one.LegL ~= nil
	local t = now + rig.phase

	-- Posición suavizada (el servidor va a saltitos de 1/20 s).
	local goal = root.CFrame
	local last = rig.smooth
	if not last or (goal.Position - last.Position).Magnitude > 14 then
		last = goal
	end
	local smooth = last:Lerp(goal, 1 - exp(-15 * dt))
	rig.smooth = smooth
	local step = (smooth.Position - last.Position) * FLAT
	rig.speed = approach(rig.speed, step.Magnitude / dt, 10, dt)

	-- Qué está haciendo.
	local state = model:GetAttribute("Estado")
	if not rig.expo and one.Body and distance < 95 and model:GetAttribute("Reparto") then
		local body=one.Body.part
		if rig.bag and (rig.bag.body~=body or not rig.bag.model.Parent) then clearBag(rig) end
		if not rig.bag then rig.bag=Bag.mount(model,body,one.Body.base) end
		local rising=Bag.refresh(rig.bag,model:GetAttribute("Carga") or 0,model:GetAttribute("Capacidad") or 12,
			model:GetAttribute("Mena"),model:GetAttribute("Venta"),calm,now)
		if rising and sounds and distance<NEAR and model:GetAttribute("OwnerId")==player.UserId then
			if sounds.hasSample("robotGuarda") then sounds.play("robotGuarda",root.Position)
			else sounds.play("pickup",root.Position,1.3,.28) end
		end
	elseif rig.bag and distance>=115 then
		clearBag(rig)
	end
	if not rig.expo and distance<NEAR and not rig.bank and state=="pica" and model:GetAttribute("Banco") then
		bankFor(rig)
	end
	local moving = math.clamp((rig.speed - 1.5) / 5, 0, 1)
	local working = (state == "pica" or state == "lucha") and rig.speed < 5
	rig.move = approach(rig.move, moving, 9, dt)
	rig.drill = approach(rig.drill, working and 1 or 0, 8, dt)
	local move, drill = rig.move, rig.drill

	local hits, broken = model:GetAttribute("Golpes") or 0, model:GetAttribute("Rotas") or 0
	if hits ~= rig.hits then
		rig.hits = hits
		rig.hit = 1
		if distance < NEAR then
			local color = model:GetAttribute("Polvo") or Color3.new(0.7, 0.7, 0.72)
			local budget = if slow or calm or rig.both then 2 else 4
			for _,fx in rig.contacts do
				if fx.ore and fx.ore.Parent and not calm and not flashes then
					local surface=fx.ore
					surface.Color=fx.tint:Lerp(Color3.new(1,1,1),.43)
					task.delay(.14,function() if surface.Parent then surface.Color=fx.tint end end)
				end
				fx.dust.Color = ColorSequence.new(color:Lerp(Color3.new(1,1,1), 0.25))
				fx.dust:Emit(budget)
				if not flashes and not calm then fx.sparks:Emit(budget+2) end
			end
		end
	end
	if broken ~= rig.broken then
		rig.broken = broken
		rig.cheer = CHEER
		if distance < NEAR and not flashes then
			for _,fx in rig.contacts do fx.coins:Emit((slow or calm) and 2 or 5) end
		end
	elseif rig.expo and now > rig.nextCheer then -- en el escaparate saludan de vez en cuando
		rig.nextCheer = now + 6 + math.random() * 8
		rig.cheer = CHEER
	end
	rig.hit *= exp(-8 * dt)
	rig.cheer = math.max(0, rig.cheer - dt)
	local hit = rig.hit * (calm and 0.15 or 1)
	-- La muñeca recoge el golpe y vuelve a tensarse después del contacto.
	local kick = hit * (1 - hit) * 4
	local compression = if calm then 0 else math.sin(pi * math.min(1,rig.cheer / 0.21))
	local p = rig.cheer > 0 and 1 - rig.cheer / CHEER or 0
	local joy = rig.cheer > 0 and sin(pi * p) or 0
	joy *= if calm then 0.18 else 1
	local watch = state == "mira" and 1 or 0

	-- Cara: parpadea, y sonríe con los ojos al celebrar.
	if now > rig.nextBlink + 0.12 then
		rig.nextBlink = now + 1.6 + math.random() * 3.5
	end
	setFace(rig, (rig.cheer > 0 or watch == 1 and sin(t * 0.9) > 0.2) and "happy" or now > rig.nextBlink and "shut" or "open")
	if now > rig.nextLook then
		rig.nextLook = now + 1.2 + math.random() * 2.6
		rig.lookGoal = math.random() < 0.35 and 0 or (math.random() - 0.5) * 1.1
	end
	rig.look = approach(rig.look, rig.lookGoal * (1 - drill) * (1 - move * 0.7), 6, dt)

	-- Cuerpo.
	local stride = rig.stride + step.Magnitude * (kind == "crawler" and 2.4 or kind == "big" and 1 or 1.5)
	rig.stride = stride % (pi * 200)
	local shake = calm and 0 or drill * 0.028
	local y, lean, roll = sin(t * 2.1) * 0.05 * (1 - move), -move * 0.1 - drill * 0.13 - hit * 0.08, 0
	if flyer then
		y += sin(t * 1.7) * 0.16 - hit * 0.3
		lean = -move * 0.26
		roll = sin(t * 1.3) * 0.05
	elseif walks then
		y += abs(sin(stride)) * 0.13 * move
		roll = sin(stride) * 0.05 * move
	else
		y += sin(t * 31) * 0.015 * (calm and 0 or move)
	end
	local turn = not calm and p > 0 and (1 - (1 - p) ^ 2) * pi * 2 or 0
	one.Base.weld.C0 = root.CFrame:Inverse() * smooth * C(0, joy * (rig.expo and 0.5 or 1.12) - compression*0.12, 0) * A(0, turn, 0) * one.Base.base
	set(one.Body, C(sin(t * 61) * shake, y + cos(t * 53) * shake, flyer and 0 or -hit * 0.22 - drill * 0.05) * A(lean, 0, roll))
	set(one.Head, A(-drill * 0.11 + joy * 0.3 + kick * 0.09 - compression*0.13 + sin(t * 1.4) * 0.03, rig.look, sin(t * 0.8) * 0.04 + watch * sin(t * 6) * 0.12))

	if one.AlaR then
		local wave=if calm then 0 else sin(t*(if move>.2 then 26 else 19))
		for _,s in {-1,1} do
			local wing=if s>0 then one.AlaR else one.AlaL
			set(wing,A(0,s*(.13+.296*wave),s*(.169*wave+.19*joy)))
		end
	end
	if one.Panuelo then
		local flutter=if calm then 0 else .19*sin(6*t)+.18*move
		set(one.Panuelo,A(0,.03+flutter,.067+flutter*.54+.2*joy))
	end
	-- Brazos: los taladros empujan por turnos, uno aprieta mientras el otro coge aire; los dos suben al celebrar.
	local drive = if calm then 0 else drill * sin(t*14)
	local pump = drill * 0.09 + drive * 0.08 + hit*0.26 - kick*0.16
	local brace = drill * 0.12 + kick * 0.08
	if flyer then
		set(one.ArmR, C(0, -pump, 0) * A(0,0,kick * 0.13))
	else
		local swing = sin(stride) * 0.4 * move * (walks and 1 or 0.25)
		local up = math.max(joy * 1.5, watch * (0.5 + 0.4 * sin(t * 6)))
		set(one.ArmR, C(0, 0, -pump) * A(sin(t * 2.1 + 0.6) * 0.05 + swing + up * 0.7 - brace, -drill * 0.16, -brace))
		if rig.both then
			set(one.ArmL, C(0,0,-pump+drive*0.16) * A(-swing+up*0.7-brace,drill*0.16,brace))
		else
			set(one.ArmL, C(0,0,drill*0.1) * A(sin(t*2.1)*0.06-swing+up+drill*0.25-kick*0.12,0,-drill*0.16))
		end
	end

	-- Apuntar desde el hombro a la superficie real de la veta, conservando el
	-- pequeño avance longitudinal que da el pistón al taladrar.
	if drill>.01 and rig.bank and one.Body and not rig.expo and state=="pica" then
		local body=root.CFrame*one.Base.weld.C0*one.Body.weld.C0
		for _,fx in rig.contacts do
			local arm=fx.arm
			if arm and fx.goal and fx.localTip and arm.weld.Part0==one.Body.part then
				local rel=arm.weld.C0
				local target=(body*rel):PointToObjectSpace(fx.goal)
				local tip=fx.localTip
				local cross=tip:Cross(target)
				if cross.Magnitude>.001 and target.Magnitude>.05 and tip.Magnitude>.05 then
					local angle=math.atan2(cross.Magnitude,tip:Dot(target))
					arm.weld.C0=rel*CFrame.fromAxisAngle(cross.Unit,math.min(angle,.39)*drill)
				end
			end
		end
	end

	-- Patas y ruedas.
	if walks then
		for s, name in { "LegL", "LegR" } do
			local a = stride + (s - 1) * pi
			if kind == "crawler" then
				set(one[name], C(0, math.max(0, sin(a)) * 0.22 * move, cos(a) * 0.2 * move))
			else
				set(one[name], C(0, math.max(0, cos(a)) * 0.12 * move, 0) * A(sin(a) * (kind == "mole" and 0.3 or 0.6) * move + joy * 0.3, 0, 0))
			end
		end
	end
	rig.spin = (rig.spin + dt * ((calm and 0.5 or 1) + move * 3 + drill * (calm and 5 or 26) + hit*14)) % (pi * 2000)
	rig.roll = (rig.roll + step:Dot(smooth.LookVector)) % (pi * 2000)
	for _, item in rig.wheels do
		set(item, A(-rig.roll / item.radius, 0, 0))
	end

	-- Broca, hélices y adornos que giran.
	for i, item in rig.bits do
		-- La rosca del brazo izquierdo va al revés y gira al revés: las dos muerden hacia dentro.
		set(item, A(0, 0, (item.part:GetAttribute("Giro") or (i % 2 == 0 and -1 or 1)) * rig.spin))
	end
	for i, item in rig.props do
		set(item, A(0, (i % 2 == 0 and -1 or 1) * (t * 24 % (pi * 2)), 0))
	end
	for _, item in rig.orbits do
		set(item, A(0, t * 1.5 % (pi * 2), 0))
	end

	local auras = distance < NEAR and not slow
	if rig.aurasOn ~= auras then
		rig.aurasOn = auras
		for _, aura in rig.auras do
			aura.Enabled = auras
		end
	end
end

for _, model in folder:GetChildren() do
	adopt(model)
end
folder.ChildAdded:Connect(adopt)
folder.ChildRemoved:Connect(drop)
for _, model in CollectionService:GetTagged("RobotExpo") do
	adopt(model)
end
CollectionService:GetInstanceAddedSignal("RobotExpo"):Connect(adopt)
CollectionService:GetInstanceRemovedSignal("RobotExpo"):Connect(drop)

local frame, average = 0, 1 / 60
RunService.PreRender:Connect(function(dt)
	frame += 1
	dt = math.clamp(dt, 0.001, 0.1)
	average += (dt - average) * 0.02
	slow = if slow then average > 1 / 42 else average > 1 / 34
	local camera = workspace.CurrentCamera
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local calm = player:GetAttribute("ReducedMotion") == true or GuiService.ReducedMotionEnabled
	local flashes = player:GetAttribute("ReducedFlashes") == true
	local now = os.clock()

	local order = {}
	for _, rig in rigs do
		if rig.dirty and now - rig.dirty > 0.1 then
			collect(rig)
		end
		local root = rig.root
		if root and root.Parent then
			local offset = root.Position - eye
			rig.distance = offset.Magnitude
			if rig.distance > FAR then
				rest(rig)
			elseif rig.distance < 14 or offset:Dot(look) > rig.distance * 0.25 then
				table.insert(order, rig)
			else
				rig.smooth = nil -- fuera de la pantalla: no se anima
			end
		end
	end
	if #order > 1 then
		table.sort(order, function(a, b)
			return a.distance < b.distance
		end)
	end
	local limit = slow and MAX_SLOW or MAX
	for i, rig in order do
		if i > limit then
			rest(rig)
			continue
		end
		rig.owed += dt
		if rig.distance < NEAR or (frame + i) % 3 == 0 then
			local owed = math.min(rig.owed, 0.15)
			rig.owed = 0
			animate(rig, owed, now, rig.distance, calm, flashes)
		end
	end
end)
