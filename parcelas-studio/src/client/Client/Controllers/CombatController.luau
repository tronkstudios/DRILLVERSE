-- Combate de taladros a pie (cliente): entrada de ataque, estocada, medidor
-- de temblor, daño recibido y arranque del resto de módulos de combate.
--
-- El puntero distingue piedra y rival. Los cuatro botones comparten gestos y teclas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Combate = require(Shared.Config.Combate)
local Fields = require(Shared.Config.Fields)
local CombatFormulas = require(Shared.CombatFormulas)
local Target = require(script.Parent.Objetivo)

local CombatFolder = script.Parent.Parent:WaitForChild("Combat")
local VFX = require(CombatFolder.VFX)
local Clash = require(CombatFolder.Clash)
local Finisher = require(CombatFolder.Finisher)
local EnemyView = require(CombatFolder.EnemyView)
local Telegraphs = require(CombatFolder.Telegraphs)
local Moves = require(CombatFolder.Moves)
local Abilities = require(CombatFolder.Abilities)
local Poses = require(CombatFolder.Poses)
local AvisoAtaque = require(CombatFolder.AvisoAtaque)
local Ataques = require(CombatFolder.AtaquesEnemigos)
local Leccion = require(script.Parent.LeccionCombate)
local HudLayout = require(script.Parent.HudLayout)
local Bar = require(script.Parent.BarraCombate)

local Controls = require(script.Parent.Controles)
local player = Players.LocalPlayer
local CombatController = {}

local remotes
local lastAttack = -math.huge
local comboStep = 0
local lastDodge = -math.huge
local blocking = false
local stunnedUntil = 0
local guardBrokenUntil = 0
local savedWalkSpeed = 16
local ui = {}
local PURPLE = Combat.PLAYER_ENERGY

local function equippedDrill(character: Model?): Tool?
	if character then
		for _, item in character:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("DrillId") then
				return item
			end
		end
	end
	return nil
end

-- Estocada: el taladro sale hacia delante con una punta de energía morada.
local function swing(who: Player, step: number?)
 local heavy=step==3
 local char=who.Character
 local tool=equippedDrill(char)
 local handle=tool and tool:FindFirstChild("Handle")
 if not char or not handle or not handle:IsA("BasePart") then return end
 if who~=player and (workspace.CurrentCamera.CFrame.Position-handle.Position).Magnitude>105 then return end
 local energy=VFX.energyOf(char)
 local tint=if heavy then Color3.fromRGB(255,195,53) else energy
 local peak=if heavy then .369 elseif step==2 then .174 else .148
 local reduced=game:GetService("GuiService").ReducedMotionEnabled or player:GetAttribute("ReducedMotion")
 local z=tool:GetAttribute("BitTipZ") or -2.58
 local y=if tool:GetAttribute("ArmMounted") then 0 else .63
 local start=os.clock()
 tool:SetAttribute("GiroHasta",start+peak+.21)
 -- La herramienta queda cogida. La estela nace de dos anclajes reales y sigue el arco del brazo.
 Poses.play(char,if heavy then "Heavy" elseif step==2 then "Slash" else "Thrust")
 local debris=game:GetService("Debris")
 if not reduced then
  local a=Instance.new("Attachment") a.Name="CorteInterior" a.Position=Vector3.new(0,y,z*.45) a.Parent=handle
  local b=Instance.new("Attachment") b.Name="CorteExterior" b.Position=Vector3.new(0,y,z*1.024) b.Parent=handle
  local blade=Instance.new("Trail")
  blade.Name="ArcoTaladro"
  blade.Attachment0=a blade.Attachment1=b blade.FaceCamera=true
  blade.Color=ColorSequence.new(tint:Lerp(Color3.new(1,1,1),.7),tint)
  blade.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,.14),NumberSequenceKeypoint.new(.39,.48),NumberSequenceKeypoint.new(1,1)})
  blade.WidthScale=NumberSequence.new(1,.06)
  blade.LightEmission=.59 blade.Lifetime=if heavy then .176 else .126
  blade.MinLength=.075 blade.Enabled=false blade.Parent=handle
  task.delay(if heavy then .107 else .052,function() if blade.Parent then blade.Enabled=true end end)
  task.delay(peak+.083,function() if blade.Parent then blade.Enabled=false end end)
  debris:AddItem(blade,peak+.35) debris:AddItem(a,peak+.35) debris:AddItem(b,peak+.35)
 end
 task.delay(if heavy then .106 else .024,function()
  if not handle.Parent or tool.Parent~=char then return end
  VFX.sound("Slash",handle.Position,if heavy then .79 elseif step==2 then 1.12 else 1,if heavy then 1 else .78)
 end)
 task.delay(math.max(.01,peak-.082),function()
  if not handle.Parent or tool.Parent~=char or not char.Parent then return end
  local ghost=if not reduced then VFX.energyDrill(if heavy then 4.1 else 2.14,if heavy then 1.04 else .67,tint) else nil
  local shown=false
  local connection
  connection=RunService.RenderStepped:Connect(function()
   local dt=os.clock()-start-peak
   local active=handle.Parent and tool.Parent==char and char.Parent
   if not active or dt>.246 then
    connection:Disconnect()
    if ghost then ghost:destroy() end
    return
   end
   local tip=handle.CFrame*CFrame.new(0,y,z)
   local u=math.clamp((dt+.09)/.328,0,1)
   if ghost then ghost:update(tip*CFrame.new(0,0,.92-u*.87),.38+math.sin(u*math.pi)*.56,dt*32,u^1.25) end
   if dt>=-.018 and not shown then
    shown=true
    VFX.sparks(tip.Position,tint,if reduced then 3 elseif heavy then 13 else 6,22)
    VFX.ring(tip,tint,.35,if heavy then 5.18 else 2.65,.21)
    if heavy and not reduced then
     for i=1,2 do task.delay(i*.035,VFX.ring,tip*CFrame.new(0,0,-1.03*i),energy,.47,5.1-i,.286) end
     VFX.flash(tip.Position,tint,3.8,.184)
    end
    if not reduced then
     for i=1,5 do
      local a=i*math.pi*.4
      local startAt=tip:PointToWorldSpace(Vector3.new(math.sin(a),math.cos(a),1.72))
      VFX.streak(startAt,tip.LookVector,if i%2==0 then Color3.new(1,1,1) else tint,3.8,.144)
     end
    end
   end
  end)
 end)
end

-- Auto-apuntado (19-12, apto para niños): enemigo más cercano a menos de AIM_ASSIST_RANGE.
local function aimTarget(root: BasePart): (Model?, number)
	local model, distance = Target.pick(root.Position)
	if model and distance <= (Combat.AIM_ASSIST_RANGE or 0) then
		return model, distance
	end
	return nil, math.huge
end

-- Con el taladro en la mochila, equipar y atacar forman un solo gesto.
local equipping = false
local function ensureDrill(character: Model, humanoid: Humanoid): boolean
	if equippedDrill(character) then
		return true
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if equipping or not backpack or not root or not root:IsA("BasePart") then
		return false
	end
	for _, item in backpack:GetChildren() do
		if item:IsA("Tool") and item:GetAttribute("DrillId") then
			equipping = true
			humanoid:EquipTool(item)
			task.delay(0.25, function()
				equipping = false
			end)
			return equippedDrill(character)~=nil
		end
	end
	return false
end

local function attack(): boolean
	local now = os.clock()
	if now - lastAttack < Combat.ATTACK_COOLDOWN or Clash.isLocalActive() or Clash.cameraBusy then
		return false
	end
	if blocking or now < stunnedUntil then
		return false
	end
	if player:GetAttribute("CombatDisabled") then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not equippedDrill(character) then
		return false
	end
	comboStep = (now - lastAttack <= Combat.COMBO_RESET) and comboStep % 3 + 1 or 1
	lastAttack = now
	local root = character:FindFirstChild("HumanoidRootPart")
	-- Auto-apuntado: se gira hacia el enemigo más cercano y le dice al servidor a quién apunta.
	local target, distance = nil, math.huge
	if root and root:IsA("BasePart") then
		target, distance = aimTarget(root)
		if target then
			local at = target:GetPivot().Position
			local flatAt = Vector3.new(at.X, root.Position.Y, at.Z)
			if (flatAt - root.Position).Magnitude > 0.5 then
				root.CFrame = CFrame.lookAt(root.Position, flatAt)
			end
		end
	end
	remotes.Attack:FireServer(nil, target)
	swing(player, comboStep)
	local impulse = comboStep == 3 and 38 or 22
	if target and distance > 9 then
		impulse = math.max(impulse, Combat.AIM_LUNGE or impulse) -- lejos: saltito hasta él
	elseif target and distance < 5 then
		impulse = 8 -- pegado: casi sin impulso, para no atravesarlo
	end
	-- Pequeño impulso hacia delante (hacia el enemigo, si lo hay).
	if root and root:IsA("BasePart") and humanoid.FloorMaterial ~= Enum.Material.Air then
		root.AssemblyLinearVelocity += root.CFrame.LookVector * impulse
	end
	return true
end

-- Botón de ataque: según la situación sale un movimiento distinto.
--   en guardia -> Barrido · en el aire -> Caída en barrena · recién esquivado ->
--   Contraestocada · si no, golpe del combo. Mantenerlo tras el 1.er golpe carga
--   la Perforación; tras el 2.º, lanza el Sacacorchos.
local hold,queued=nil,nil
local perfectUntil = 0
local note,untilNote="",0
local function advise(value,seconds)
 note,untilNote=value,os.clock()+(seconds or 1.1)
end
local function free()
 local char=player.Character
 return char and Controls.foot() and not Clash.isLocalActive() and not Clash.cameraBusy
  and not player:GetAttribute("CombatDisabled") and not char:GetAttribute("OnRails")
end
local function turn(root,enemy)
 if not enemy then return end
 local pos=enemy.PrimaryPart.Position
 local to=Vector3.new(pos.X,root.Position.Y,pos.Z)
 if (to-root.Position).Magnitude>.2 then root.CFrame=CFrame.lookAt(root.Position,to) end
end
local function executeDown(retry,released)
 local now=os.clock()
 local character=player.Character
 local human=character and character:FindFirstChildOfClass("Humanoid")
 local root=character and character:FindFirstChild("HumanoidRootPart")
 if not free() or not root or not human or human.Health<=0 or now<stunnedUntil or Moves.isBusy() then return end
 if not ensureDrill(character,human) then
  if not retry and equipping then
   queued={ready=now+.10,expire=now+.35}
  else
   advise("Equipa un taladro")
  end
  return
 end
 local dt=now-lastAttack
 local airborne=human.FloorMaterial==Enum.Material.Air
 local dash=now-lastDodge<=Combat.Moves.Dash.window
 local needed=if blocking or airborne or dash then Combat.ATTACK_COOLDOWN*.5 else Combat.ATTACK_COOLDOWN
 if dt<needed then
  if needed-dt<=.21 then queued={ready=lastAttack+needed,expire=lastAttack+needed+.23,released=released} end
  return
 end
 local enemy,distance=Target.pick(root.Position)
 if distance<=Combat.AIM_ASSIST_RANGE then turn(root,enemy) end
 local move=nil
 if blocking then move="Sweep"
 elseif dash then move="Dash"
 elseif airborne then move="Plunge" end
 if move then
  local ok=false
  if move=="Sweep" then ok=Moves.sweep()
  elseif move=="Dash" then ok=Moves.dash(now<perfectUntil)
  elseif move=="Plunge" then ok=Moves.plunge() end
  if ok then
   lastAttack,comboStep=now,0
   if move=="Dash" then perfectUntil=0 end
   ui.bar.pulse(1)
   advise(Combat.Moves[move].name,.55)
  else
   advise("Recuperando "..Combat.Moves[move].name,.55)
  end
  return
 end
 if attack() then
  hold=if not released then {at=now,step=comboStep} else nil
  ui.bar.pulse(1)
  if enemy and distance>Target.reach() then advise("Acércate para golpear",.65) end
 end
end
local function attackDown()
 if not queued then executeDown(false,false) end
end
local function attackUp()
 if queued then queued.released=true end
 hold=nil
 if Moves.isCharging() then
  if not free() or os.clock()<stunnedUntil then Moves.cancelCharge() return end
  local root=player.Character:FindFirstChild("HumanoidRootPart")
  if root then
   local target,dist=Target.pick(root.Position)
   if dist<=Combat.Moves.Pierce.length[2] then turn(root,target) end
  end
  if Moves.releaseCharge() then
   lastAttack,comboStep=os.clock(),0
   ui.bar.pulse(1)
  else advise("Mantén hasta que diga SUELTA",1.3) end
 end
end
local function updateHold()
 local now=os.clock()
 if queued and now>=queued.ready then
  local q=queued queued=nil
  if now<=q.expire then executeDown(true,q.released) end
 end
 local state=hold
 if not state or now-state.at<Combat.HOLD_TIME then return end
 hold=nil
 if blocking or now<stunnedUntil or not free() then return end
 if state.step==1 and Moves.left("Pierce")<=0 then
  Moves.beginCharge()
 elseif state.step==2 and Moves.launcher() then
  lastAttack,comboStep=now,0
  advise("¡Sacacorchos!",.65)
 end
end

-- Imagen fantasma del personaje (estela de la esquiva).
local function afterimage(character: Model)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and part.Name ~= "HumanoidRootPart" then
			local ghost = VFX.part({ Size = part.Size, CFrame = part.CFrame, Color = PURPLE, Transparency = 0.45 })
			VFX.tween(ghost, 0.35, { Transparency = 1 })
			task.delay(0.4, ghost.Destroy, ghost)
		end
	end
end

local threat = nil -- golpe que viene hacia ti (AvisoAtaque)
local function dodgeFx(who: Player)
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	Poses.play(character, "Dodge")
	VFX.dust(root.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(200, 190, 220), 12)
	for i = 0, 3 do
		task.delay(i * 0.05, afterimage, character)
	end
end

local function dodge()
	if not free() or Moves.isBusy() then return end
	if blocking then advise("Suelta la guardia primero") return end
	local now = os.clock()
	if now - lastDodge < Combat.DODGE_COOLDOWN or Clash.isLocalActive() or Clash.cameraBusy or player:GetAttribute("CombatDisabled") then
		return
	end
	if blocking or now < stunnedUntil then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	lastDodge = now
	VFX.sound("Dodge",root.Position)
	hold,queued=nil,nil
	ui.bar.pulse(3)
	remotes.Dodge:FireServer()
	Leccion.hecho("esquiva")
	if threat then
		AvisoAtaque.bien()
	end
	-- Hacia donde te mueves; si estás quieto, hacia atrás.
	local direction = humanoid.MoveDirection
	if direction.Magnitude < 0.1 then
		direction = -root.CFrame.LookVector
	end
	direction = Vector3.new(direction.X, 0, direction.Z).Unit
	root.AssemblyLinearVelocity = direction * Combat.DODGE_SPEED + Vector3.new(0, 8, 0)
	dodgeFx(player)
	VFX.fovPunch(6, 0.3)
end

-- Guardia: se mantiene pulsada. Levantarla justo antes del golpe es una parada.
local GUARD_TURN = 24 -- studs
local function setBlocking(on: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	if on and (not free() or Moves.isBusy()) then return end
	if on and humanoid then ensureDrill(character,humanoid) end
	if on and (not humanoid or humanoid.Health <= 0 or not equippedDrill(character) or Clash.isLocalActive() or Clash.cameraBusy
		or now < stunnedUntil or now < guardBrokenUntil or player:GetAttribute("CombatDisabled")) then
		on = false
	end
	if on == blocking then
		return
	end
	blocking = on
	hold,queued=nil,nil
	if on then
		ui.bar.pulse(2)
		-- La guardia solo para de frente: te gira hacia el rival más cercano.
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local enemy, distance = nil, math.huge
		if root then enemy, distance = Target.pick(root.Position) end
		if enemy and distance <= GUARD_TURN then turn(root, enemy) end
	end
	remotes.Block:FireServer(on)
	if humanoid then
		if on then
			savedWalkSpeed = humanoid.WalkSpeed
			humanoid.WalkSpeed = Combat.BLOCK_WALKSPEED
		else
			humanoid.WalkSpeed = savedWalkSpeed
		end
	end
end

-- Escudo de energía que aparece delante de quien para o bloquea.
local function shieldFx(character: Model, color: Color3, size: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local front = root.CFrame * CFrame.new(0, 0.3, -2.2)
	for i = 1, 2 do
		local disc = VFX.part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, size * (0.6 + i * 0.2), size * (0.6 + i * 0.2)),
			CFrame = front * CFrame.Angles(0, math.rad(90), 0),
			Color = i == 1 and Color3.new(1, 1, 1) or color,
			Transparency = 0.35,
		})
		VFX.tween(disc, 0.3, { Size = Vector3.new(0.05, size * (1 + i * 0.5), size * (1 + i * 0.5)), Transparency = 1 })
		task.delay(0.35, disc.Destroy, disc)
	end
	VFX.sparks(front.Position, color, 16, 28)
end

local function onGuard(who: Player, kind: string, _attackerModel: Model?, attacker: Player?)
	if typeof(who) ~= "Instance" or not who:IsA("Player") or not who.Character then
		return
	end
	local character = who.Character
	local root = character:FindFirstChild("HumanoidRootPart")
	local position = root and root:IsA("BasePart") and (root.CFrame * CFrame.new(0, 0.3, -2.2)).Position or character:GetPivot().Position
	local energy = VFX.energyOf(character)
	if kind == "parry" then
		VFX.sound("Parry",position)
		Poses.play(character, "Parry")
		shieldFx(character, energy, 7)
		VFX.flash(position, Color3.new(1, 1, 1), 9, 0.3)
		VFX.star(position, Color3.new(1, 1, 1), 22, 0.35)
		VFX.ring(CFrame.lookAt(position, position + Vector3.yAxis), energy, 1, 14, 0.35)
		for _ = 1, 4 do
			VFX.lightning(position, position + Vector3.new(math.random(-6, 6), math.random(-1, 6), math.random(-6, 6)), energy, 4, 0.9, 0.14)
		end
		if typeof(attacker) == "Instance" and attacker:IsA("Player") then
			Poses.play(attacker.Character, "Stun")
		end
		if who == player then
			Leccion.hecho("guardia")
			AvisoAtaque.bien()
			VFX.slam("¡PARADA!", Color3.fromRGB(255, 240, 200), 0.7, 0.36)
			VFX.fovPunch(-7, 0.3)
			VFX.shake(0.5, 0.2)
		elseif attacker == player then
			stunnedUntil = os.clock() + Combat.PARRY_STUN
			comboStep = 0
			VFX.slam("¡TE HAN PARADO!", Color3.fromRGB(255, 90, 90), 0.8, 0.36)
			VFX.shake(0.8, 0.3)
		end
	elseif kind == "block" then
		VFX.sound("Parry",position,.77,.48)
		shieldFx(character, energy, 4.5)
		if who == player then
			Leccion.hecho("guardia")
			AvisoAtaque.bien()
			VFX.shake(0.3, 0.12)
		end
	elseif kind == "break" then
		Poses.play(character, "Stun")
		VFX.flash(position, Color3.fromRGB(255, 80, 80), 8, 0.3)
		VFX.sparks(position, Color3.fromRGB(255, 120, 90), 40, 45)
		VFX.ring(CFrame.lookAt(position, position + Vector3.yAxis), Color3.fromRGB(255, 80, 80), 1, 16, 0.4)
		VFX.cubeBurst(position, { energy, Color3.new(1, 1, 1) }, 10, 26, position.Y - 3)
		if who == player then
			guardBrokenUntil = os.clock() + Combat.GUARD_BREAK_TIME
			setBlocking(false)
			VFX.slam("¡GUARDIA ROTA!", Color3.fromRGB(255, 90, 90), 0.9, 0.36)
			VFX.shake(1, 0.35)
		elseif attacker == player then
			VFX.slam("¡GUARDIA ROTA!", Color3.fromRGB(255, 205, 60), 0.7, 0.36)
		end
	end
end

local function special()
 if not free() then return end
 local char=player.Character
 local root=char:FindFirstChild("HumanoidRootPart")
 local human=char:FindFirstChildOfClass("Humanoid")
 if not root or not human or human.Health<=0 or os.clock()<stunnedUntil then return end
 if blocking then advise("Suelta la guardia primero") return end
 if Moves.isBusy() then advise("Termina el movimiento") return end
 if not ensureDrill(char,human) then advise("Equipa un taladro") return end
 local def,left,pending=Abilities.status()
 if not def or pending then return end
 if left>0 then advise(string.format("%s en %.1f s",def.name,left),.55) return end
 local target,d=Target.pick(root.Position)
 if target and d>(def.radius or def.range or def.length or 0) then
  advise("Acércate para usar "..def.icon,1)
  return
 end
 turn(root,target)
 if Abilities.use(target) then
  hold,queued=nil,nil
  ui.bar.pulse(4)
 end
end
local function cycle()
 local char=player.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 if free() and root then
  local target=Target.pick(root.Position,true)
  if target then turn(root,target) end
 end
end
-- EnCombate en el jugador (solo en su cliente): hay un enemigo cerca, o lo ha habido hace un momento.
-- Lo usan la música (MusicController) y los avisos que esperan a que acabe la pelea (AvisoCentral).
local COMBAT_NEAR,COMBAT_HOLD=45,5
local combatUntil=0
local function noteCombat(near)
 local now=os.clock()
 if near then combatUntil=now+COMBAT_HOLD end
 local on=now<combatUntil
 if (player:GetAttribute("EnCombate")==true)~=on then player:SetAttribute("EnCombate",on or nil) end
end
local function updateActions()
 local character=player.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 local human=character and character:FindFirstChildOfClass("Humanoid")
 local alive=root and human and human.Health>0 and not character:GetAttribute("OnRails")
 local close=alive and select(2,Target.pick(root.Position))<COMBAT_NEAR
 noteCombat(close)
 Leccion.mira(close and free() and not player:GetAttribute("CercaPeana") or false)
 threat=AvisoAtaque.mira(if alive and free() then root else nil,blocking)
 if not free() or not root or not human or human.Health<=0 or player:GetAttribute("CercaPeana") then
  if character then Poses.setCombat(character,false,nil) end
  ui.bar.hide()
  return
 end
 local target,dist,count=Target.pick(root.Position)
 local near=dist<45 and equippedDrill(character)~=nil
 Poses.setCombat(character,near,if near and target then target.PrimaryPart.Position else nil)
 if not target and (player:GetAttribute("CombatField") or 0)==0 and not player:GetAttribute("OpenWorld") then
  ui.bar.hide()
  return
 end
 local def,left,pending,rejected=Abilities.status()
 local now=os.clock()
 local combo=if now-lastAttack<=Combat.COMBO_RESET then comboStep else 0
 local dodgeLeft=math.max(0,lastDodge+Combat.DODGE_COOLDOWN-now)
 local guardLeft=math.max(0,guardBrokenUntil-now)
 local charge=Moves.chargeTime()
 local charged=charge and charge>=Combat.Moves.Pierce.minCharge
 local ready=dist<=Target.reach()
 local tip="Mantén golpe para cargar"
 local warning=target and target:GetAttribute("State")=="Windup" and Combat.Attacks[target:GetAttribute("Attack") or "Thrust"]
 local danger=warning and (warning.radius or warning.range or warning.distance or 15)>=dist-2
 if warning and (warning.projectile or warning.minRange) then danger=true end
 local names={}
 local move=nil
 if blocking then move="Sweep" names[1]="BARRIDO" names[2]="CUBIERTO"
 elseif now-lastDodge<=Combat.Moves.Dash.window then move="Dash" names[1]="CONTRA"
 elseif human.FloorMaterial==Enum.Material.Air then move="Plunge" names[1]="CAÍDA" end
 names[4]=if pending then "..." elseif def then def.icon else "ESPECIAL"
 if now<stunnedUntil then tip="Aturdido · espera un momento"
 elseif charge then
  tip=if charged then (if charge>=Combat.Moves.Pierce.chargeTime then "¡SUELTA! Potencia máxima" else "SUELTA para perforar") else "Sigue manteniendo..."
  names[1]=if charged then "SUELTA" else "CARGA"
 elseif danger and not blocking then
  tip=if warning.unblockable then "¡ESQUIVA! Golpe imparable" else "¡Mantén GUARDIA!"
 elseif danger and blocking and warning.unblockable then tip="¡Suelta y ESQUIVA!"
 elseif pending then tip=def.name
 elseif rejected then tip="Vuelve a pulsar la especial"
 elseif now<untilNote then tip=note
 elseif move=="Sweep" then tip="Golpea sin soltar la guardia"
 elseif move=="Dash" then tip="¡Golpea para contraatacar!"
 elseif move=="Plunge" then tip="Golpea para caer en picado"
 elseif target and not ready then
  tip=if def and left==0 and dist<=(def.length or def.range or def.radius or 0) then "A tiro de "..def.name else "Acércate · faltan "..math.ceil(dist-Target.reach()).." pasos"
 elseif combo==1 then tip="Golpea otra vez · 2 de 3"
 elseif hold and combo==2 then tip="Mantén para lanzar al rival"
 elseif combo==2 then tip="¡Un golpe más para el remate!"
 elseif combo==3 then tip="¡Combo completo!"
 elseif (player:GetAttribute("Spin") or 0)>=100 then tip="Giro máximo · mantén golpe"
 elseif target and left==0 and def then tip=def.name.." · "..(if dist<=(def.length or def.range or def.radius or 0) then "listo" else "acércate")
 end
 local t=if move then math.max(Moves.left(move),lastAttack+Combat.ATTACK_COOLDOWN*.5-now) else math.max(0,lastAttack+Combat.ATTACK_COOLDOWN-now)
 ui.bar.render({target=target,count=count,inReach=ready,combo=combo,tip=tip,names=names,lesson=Leccion.boton(),danger=if danger and not charge then (if warning.unblockable then 3 else 2) else nil,pending=pending,blocking=blocking,
  charge=charge and math.min(1,charge/Combat.Moves.Pierce.chargeTime),charged=charged,
  left={if charge then 0 else t,guardLeft,dodgeLeft,left},
  duration={if move then Combat.Moves[move].cooldown else Combat.ATTACK_COOLDOWN,2,Combat.DODGE_COOLDOWN,if def then def.cooldown else 1}})
end

local function buildUi()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	-- Medidor de temblor (solo dentro de un campo que tiemble).
	local tremor = Instance.new("Frame")
	tremor.AnchorPoint = Vector2.new(0.5, 0)
	tremor.Name="Temblor"
	tremor.Position = UDim2.new(0.5, 0, 0, 78)
	tremor.Size = UDim2.fromOffset(300, 22)
	tremor.BackgroundColor3 = Color3.fromRGB(33,38,62)
	tremor.BorderSizePixel = 0
	tremor.Visible = false
	tremor.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = tremor
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(12,21,39)
	stroke.Parent = tremor
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 150, 40)
	fill.BorderSizePixel = 0
	fill.Parent = tremor
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 10)
	fillCorner.Parent = fill
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = "Temblor"
	label.ZIndex = 2
	label.Parent = tremor
	ui.tremor, ui.tremorFill, ui.tremorLabel = tremor, fill, label

	ui.bar=Bar.new(gui,{begin=attackDown,stop=attackUp,dodge=dodge,special=special,cycle=cycle,
		guard=function() setBlocking(true) end,lower=function() setBlocking(false) end})

	-- Interruptor de PvP (voluntario; solo cuenta dentro de los campos).
	local pvp = Instance.new("TextButton")
	pvp.AnchorPoint = Vector2.new(1, 0.5)
	pvp.Position = UDim2.new(1, -126, 0.5, 128)
	pvp.Size = UDim2.fromOffset(120, 44)
	pvp.Font = Enum.Font.FredokaOne
	pvp.TextScaled = true
	pvp.TextColor3 = Color3.new(1, 1, 1)
	pvp.Visible = false
	pvp.Parent = gui
	local pvpCorner = Instance.new("UICorner")
	pvpCorner.CornerRadius = UDim.new(0, 12)
	pvpCorner.Parent = pvp
	local pvpStroke = Instance.new("UIStroke")
	pvpStroke.Thickness = 3
	pvpStroke.Color = Color3.fromRGB(60, 40, 30)
	pvpStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pvpStroke.Parent = pvp
	local pvpPad = Instance.new("UIPadding")
	pvpPad.PaddingTop = UDim.new(0.15, 0)
	pvpPad.PaddingBottom = UDim.new(0.15, 0)
	pvpPad.Parent = pvp
	pvp.Activated:Connect(function()
		remotes.TogglePvP:FireServer()
	end)
	ui.pvp = pvp

	gui.Parent = player:WaitForChild("PlayerGui")
end

local lastTremor, lastAlarm = -1, -math.huge
local function updateHud()
	local fieldId = player:GetAttribute("CombatField") or 0
	local tremorOn= Fields[fieldId] ~= nil and not Combat.TREMOR.disabledFields[fieldId]
	local cinematic = player:GetAttribute("Cinematic") == true -- escenas: sin interfaz de combate
	-- Con una ventana abierta (Minas, Tienda...) la barra se esconde: antes se pintaba encima de su título.
	ui.tremor.Visible = tremorOn and not Clash.cameraBusy and not cinematic and not HudLayout.windowOpen() and not HudLayout.menuOpen()
	if tremorOn then
		local uiRoot=player.PlayerGui:FindFirstChild("DrillverseHUD")
		local band=uiRoot and uiRoot:FindFirstChild("Recursos")
		if band then
			local compact=HudLayout.compact()
			local bar=ui.tremor
			local top=band.AbsolutePosition+Vector2.new(band.AbsoluteSize.X*.5,band.AbsoluteSize.Y+5)
			local offset=top-bar.Parent.AbsolutePosition
			bar.Position=UDim2.fromOffset(math.round(offset.X),math.round(offset.Y))
			bar.Size=UDim2.fromOffset(math.floor(math.min(band.AbsoluteSize.X-16,if compact then 210 else 296)),if compact then 17 else 22)
		end
		local value = remotes.Parent:GetAttribute("Tremor" .. fieldId) or 0
		if value~=lastTremor then
			lastTremor=value
			VFX.tween(ui.tremorFill, 0.25, { Size = UDim2.fromScale(value / 100, 1) })
		end
		ui.tremorFill.BackgroundColor3 = Color3.fromRGB(255, 150, 40):Lerp(Color3.fromRGB(255, 50, 50), value / 100)
		ui.tremorLabel.Text = string.format("Temblor %d%% · Nv. %d", value, player:GetAttribute("CombatLevel") or 1)
		if value >= 85 and ui.tremor.Visible and os.clock()-lastAlarm>=3.5 then
			lastAlarm=os.clock()
			VFX.shake(0.12, 0.3)
		end
	end
	local pvpOn = player:GetAttribute("PvP") == true
	-- El botón de PvP solo sale en el mundo abierto (o si lo llevas activado).
	ui.pvp.Visible = Combat.PVP.enabled and (player:GetAttribute("OpenWorld") == true or pvpOn) and not Clash.cameraBusy and not cinematic
	ui.pvp.Text = pvpOn and "PvP: SÍ" or "PvP: NO"
	ui.pvp.BackgroundColor3 = pvpOn and Color3.fromRGB(230, 60, 60) or Color3.fromRGB(170, 165, 160)
end

function CombatController.start()
	if not Combate.ON then
		VFX.start() -- las sacudidas y destellos los usa todo el juego
		return -- combate en pausa: ni barra, ni teclas, ni avisos
	end
	remotes = ReplicatedStorage:WaitForChild("CombatRemotes")
	local map = {}
	for _, name in { "Attack", "Mash", "TogglePvP", "Dodge", "Ability", "Block", "Guard", "Swing", "Hit", "PlayerHit", "ClashStart", "ClashProgress", "ClashEnd", "Finisher", "Shatter", "Quake", "Telegraph", "Projectile", "Boss", "Move" } do
		map[name] = remotes:WaitForChild(name)
	end
	map.Parent = remotes
	remotes = map

	VFX.start()
	buildUi()
	EnemyView.start(remotes)
	Telegraphs.start(remotes)
	Moves.start(remotes)
	Clash.start(remotes)
	Finisher.start(remotes)
	Abilities.start(remotes)
	Poses.start()
	AvisoAtaque.start()
	Leccion.start(ui.bar.sitio)
	player:GetAttributeChangedSignal("PracticarCombate"):Connect(function()
		if player:GetAttribute("PracticarCombate") then AvisoAtaque.repasar() end
	end)
	remotes.Hit.OnClientEvent:Connect(function(_, _, who)
		if who == player then Leccion.hecho("golpe") end
	end)
	remotes.Guard.OnClientEvent:Connect(onGuard)

	local attacker, defender
	Controls.onCancel(function()
		attacker, defender, hold, queued = nil,nil,nil,nil
		Moves.cancelCharge()
		if blocking then setBlocking(false) end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not Controls.foot() then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonX then
			if not attacker and not player:GetAttribute("CercaPeana") then
				attacker=input
				attackDown()
			end
		elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonB then
			dodge()
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonY then
			if input.KeyCode ~= Enum.KeyCode.ButtonY or not player:GetAttribute("CercaPeana") then special() end
		elseif input.KeyCode==Enum.KeyCode.G or input.KeyCode==Enum.KeyCode.DPadUp then
			cycle()
		elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.ButtonL2 then
			defender=input
			setBlocking(true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local enemy=Target.pointer(input)
			if not attacker and enemy then
				Target.lock(enemy)
				attacker=input
				attackDown()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if Controls.same(defender,input) then
			defender=nil
			setBlocking(false)
		end
		if Controls.same(attacker,input) then
			attacker=nil
			attackUp()
		end
	end)
	local since=0
	RunService.RenderStepped:Connect(function(dt)
		updateHold()
		since+=dt
		if since>=.055 then
			since=0
			updateActions()
		end
	end)
	-- Esquiva perfecta: la Contraestocada siguiente sale reforzada.
	remotes.Move.OnClientEvent:Connect(function(who, move)
		if who == player and move == "Perfect" then
			perfectUntil = os.clock() + Combat.COUNTER_WINDOW
		end
	end)
	player.CharacterAdded:Connect(function()
		blocking = false
		hold,queued=nil,nil
		lastDodge,lastAttack=-math.huge,-math.huge
		stunnedUntil,guardBrokenUntil,perfectUntil=0,0,0
		Target.reset()
	end)

	-- Estocadas de los demás jugadores.
	remotes.Swing.OnClientEvent:Connect(function(who, step)
		if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
			swing(who, step)
		end
	end)
	remotes.Dodge.OnClientEvent:Connect(function(who)
		if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
			dodgeFx(who)
		end
	end)
	-- Racha de bajas.
	player:GetAttributeChangedSignal("KillStreak"):Connect(function()
		local streak = player:GetAttribute("KillStreak") or 0
		if streak >= 2 then
			VFX.slam("RACHA x" .. streak, Color3.fromRGB(255, 150, 40), 1, 0.42)
		end
	end)

	-- Un enemigo golpea a un jugador.
	remotes.PlayerHit.OnClientEvent:Connect(function(who, enemyModel, damage, guard)
		if typeof(who) ~= "Instance" or not who:IsA("Player") then
			return
		end
		if guard ~= "block" then
			Poses.play(who.Character, "Hit")
		end
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			VFX.sparks(root.Position, Combat.ENEMY_ENERGY, 26, 34)
			VFX.flash(root.Position, Combat.ENEMY_ENERGY, 6, 0.25)
			VFX.star(root.Position, Combat.ENEMY_ENERGY, 9, 0.25)
			VFX.ring(CFrame.lookAt(root.Position, root.Position + Vector3.yAxis), Combat.ENEMY_ENERGY, 1, 9, 0.3)
			if type(damage) == "number" then
				VFX.damageNumber(root.Position + Vector3.new(0, 3, 0), "-" .. math.floor(damage), Color3.fromRGB(255, 90, 90))
			end
		end
		if who == player then
			VFX.shake(0.8, 0.3)
			Ataques.herido(enemyModel) -- bordes rojos, más fuertes por donde ha venido el golpe
		end
	end)

	-- El taladro de alguien revienta (los pedazos los crea el servidor).
	remotes.Shatter.OnClientEvent:Connect(function(who, position)
		if typeof(position) ~= "Vector3" then
			return
		end
		VFX.flash(position, Color3.new(1, 1, 1), 12, 0.4)
		VFX.star(position, Color3.new(1, 1, 1), 22, 0.45)
		VFX.sparks(position, Color3.fromRGB(255, 200, 120), 70, 50)
		VFX.pillar(position + Vector3.new(0, 10, 0), Color3.fromRGB(255, 120, 80), 3, 34, 0.6)
		VFX.cubeBurst(position, { Color3.fromRGB(200, 200, 215), Color3.fromRGB(255, 140, 80), Color3.fromRGB(90, 90, 100) }, 18, 30, position.Y - 3)
		for _ = 1, 4 do
			VFX.lightning(position, position + Vector3.new(math.random(-8, 8), math.random(2, 9), math.random(-8, 8)), Color3.fromRGB(255, 160, 90), 5, 1.4, 0.2)
		end
		task.delay(0.1, VFX.ring, CFrame.lookAt(position, position + Vector3.yAxis), Color3.new(1, 1, 1), 1, 24, 0.5)
		VFX.scorch(position - Vector3.new(0, 2.8, 0), 9, 3)
		VFX.ring(CFrame.lookAt(position, position + Vector3.yAxis), Color3.fromRGB(255, 120, 80), 1, 16, 0.45)
		VFX.sound("Shatter", position)
		if who == player then
			VFX.shake(1.4, 0.5)
			VFX.screenFlash(Color3.fromRGB(255, 60, 60), 0.6, 0.5)
		end
	end)

	-- ¡Terremoto! en el campo en el que estás.
	remotes.Quake.OnClientEvent:Connect(function(fieldId)
		if fieldId == player:GetAttribute("CombatField") then
			VFX.slam("¡TERREMOTO!", Color3.fromRGB(255, 150, 40), 1.4)
			VFX.shake(1.2, 1.3)
			VFX.sound("Quake")
		end
	end)

	-- Cartel "⚔ PvP · Nv. X" sobre los jugadores que lo llevan activado.
	local function pvpTag(other: Player)
		local head = other.Character and other.Character:FindFirstChild("Head")
		if not head then
			return
		end
		local tag = head:FindFirstChild("PvpTag")
		if other:GetAttribute("PvP") ~= true then
			if tag then
				tag:Destroy()
			end
			return
		end
		if not tag then
			local billboard = Instance.new("BillboardGui")
			billboard.Name = "PvpTag"
			billboard.Size = UDim2.fromOffset(170, 30)
			billboard.StudsOffset = Vector3.new(0, 3.4, 0)
			billboard.LightInfluence = 0
			billboard.MaxDistance = 120
			local label = Instance.new("TextLabel")
			label.Name = "Label"
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextStrokeTransparency = 0
			label.Parent = billboard
			billboard.Parent = head
			tag = billboard
		end
		local label = tag:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			local level = other:GetAttribute("CombatLevel") or 1
			label.Text = "PvP · Nv. " .. level
			label.TextColor3 = other == player and Color3.fromRGB(255, 120, 120)
				or CombatFormulas.threatColor(player:GetAttribute("CombatLevel") or 1, level)
		end
	end

	for _, name in { "VentanaCentro", "MenuAbierto" } do -- al momento, sin esperar al repaso
		player:GetAttributeChangedSignal(name):Connect(updateHud)
	end
	task.spawn(function()
		while true do
			for _, other in Players:GetPlayers() do
				pvpTag(other)
			end
			updateHud()
			task.wait(0.25)
		end
	end)
end

return CombatController
