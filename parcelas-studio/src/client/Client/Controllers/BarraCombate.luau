-- Cabina de combate. Lienzo en unidades de diseño. Se ancla al área útil y a Salto.
local UIS=game:GetService("UserInputService")
local Tween=game:GetService("TweenService")
local Players=game:GetService("Players")
local S=game.ReplicatedStorage:WaitForChild("Shared")
local Icons=require(S.Icons)
local Controls=require(script.Parent.Controles)
local Layout=require(script.Parent.HudLayout)
local player=Players.LocalPlayer
local Bar={}
local C=Color3.fromRGB
local xy=UDim2.fromOffset
local white,ink,navy,gold,ice=C(255,255,255),C(12,21,49),C(33,62,107),C(255,195,37),C(106,237,255)
local specs={
 {"Golpe","attack","GOLPE","F",Enum.KeyCode.ButtonX,C(255,212,59),C(231,77,11)},
 {"Guardia","guard","GUARDIA","C",Enum.KeyCode.ButtonL2,C(59,255,222),C(4,132,161)},
 {"Esquiva","dodge","ESQUIVA","Q",Enum.KeyCode.ButtonB,C(54,211,255),C(32,98,218)},
 {"Especial","especial","ESPECIAL","R",Enum.KeyCode.ButtonY,C(246,102,255),C(114,44,222)}
}
local function round(obj,r)
 local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r) c.Parent=obj
end
local function rim(obj,tone,wide)
 local s=Instance.new("UIStroke")
 s.Color=tone s.Thickness=wide s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border s.Parent=obj
 return s
end
local function gradient(obj,a,b)
 local g=Instance.new("UIGradient")
 g.Rotation=90
 g.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,a:Lerp(white,.38)),ColorSequenceKeypoint.new(.14,a),ColorSequenceKeypoint.new(.83,b),ColorSequenceKeypoint.new(1,b:Lerp(ink,.3))})
 g.Parent=obj
 return g
end
local function box(parent,name,tone,x,y,w,h,z,r,button)
 local p=Instance.new(if button then "TextButton" else "Frame")
 p.Name=name
 p.Position=xy(x,y) p.Size=xy(w,h)
 p.BackgroundColor3=tone p.BorderSizePixel=0 p.ZIndex=z
 if button then p.Text="" p.AutoButtonColor=false p.Selectable=false end
 if r then round(p,r) end
 p.Parent=parent
 return p
end
local function label(parent,name,value,x,y,w,h,size,z)
 local t=Instance.new("TextLabel")
 t.Name=name t.Position=xy(x,y) t.Size=xy(w,h)
 t.BackgroundTransparency=1 t.Text=value t.TextColor3=white t.TextScaled=true
 t.Font=Enum.Font.FredokaOne t.ZIndex=z
 local cap=Instance.new("UITextSizeConstraint") cap.MaxTextSize=size cap.MinTextSize=8 cap.Parent=t
 local stroke=Instance.new("UIStroke") stroke.Color=ink stroke.Thickness=1.65 stroke.Parent=t
 t.Parent=parent
 return t
end
local function buildAction(root,i,spec)
 local x=9+(i-1)*86
 local b=box(root,spec[1],white,x,12,78,78,4,16,true)
 local edge=rim(b,spec[6]:Lerp(white,.44),2)
 gradient(b,spec[6],spec[7])
 local scale=Instance.new("UIScale") scale.Parent=b
 b.AnchorPoint=Vector2.new(.5,.5) b.Position=xy(x+39,51)
 local shine=box(b,"Brillo",white,9,5,60,8,5,5)
 shine.BackgroundTransparency=.69
 local icon=Icons.new(b,spec[2],{Name="Dibujo",Size=xy(56,56),Position=xy(11,2),ZIndex=6})
 local name=label(b,"Accion",spec[3],2,54,74,20,17,8)
 local dim=box(b,"Recarga",ink,0,0,78,78,7,16) dim.BackgroundTransparency=.36 dim.Visible=false
 local clock=label(b,"Segundos","",3,16,72,34,27,8)
 local progress=box(b,"Tiempo",white,10,49,58,4,9,3) progress.Visible=false
 local key=box(b,"Tecla",ink,19,-13,40,25,10,12)
 gradient(key,C(95,105,143),C(22,28,66))
 key.BackgroundColor3=white rim(key,white,1.8)
 local keytext=label(key,"Signo","",1,1,38,23,20,11)
 keytext.Font=Enum.Font.GothamBold
 local hover=false
 local function pulse()
  if player:GetAttribute("ReducedMotion") or player:GetAttribute("ReducirMovimiento") then return end
  scale.Scale=.90
  Tween:Create(scale,TweenInfo.new(.20,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Scale=if hover then 1.035 else 1}):Play()
 end
 b.MouseEnter:Connect(function()
  if UIS.PreferredInput==Enum.PreferredInput.KeyboardAndMouse then hover=true scale.Scale=1.035 end
 end)
 b.MouseLeave:Connect(function() hover=false scale.Scale=1 end)
 return {button=b,rim=edge,key=key,keytext=keytext,icon=icon,label=name,shade=dim,clock=clock,progress=progress,pulse=pulse}
end

-- mantener(boton, alPulsar, alSoltar): otra forma de atender los botones. La usa la sala de práctica, donde
-- Controles.hold no responde (el juego normal está apartado) y esquivar tiene que salir al tocar, no al soltar.
function Bar.new(gui,actions,mantener)
 local main=box(gui,"Mandos",ink,0,0,354,132,1)
 main.BackgroundTransparency=1 main.AnchorPoint=Vector2.one main.Visible=false
 local scale=Instance.new("UIScale") scale.Parent=main
 local base=box(main,"Acciones",white,0,34,354,100,2,23)
 gradient(base,navy,ink) rim(base,gold,3)
 local all={}
 for i,spec in specs do all[i]=buildAction(base,i,spec) end
 local hold=mantener or Controls.hold
 hold(all[1].button,actions.begin,actions.stop)
 hold(all[2].button,actions.guard,actions.lower)
 if mantener then
  local function nada() end
  hold(all[3].button,actions.dodge,nada)
  hold(all[4].button,actions.special,nada)
 else
  all[3].button.Activated:Connect(actions.dodge)
  all[4].button.Activated:Connect(actions.special)
 end
 local status=box(main,"Pista",ink,4,-4,346,32,3,14)
 rim(status,gold,2)
 local spin=box(status,"Medidor",navy,8,7,91,18,4,8)
 local fill=box(spin,"Giro",white,0,0,0,18,5,8)
 local glow=gradient(fill,C(248,90,255),C(130,53,206))
 local meter=label(spin,"Lectura","",2,0,87,18,14,7)
 local tip=label(status,"Consejo","",105,3,234,25,17,7)
 local lock=box(main,"Objetivo",ink,6,-41,342,32,3,14,true)
 local line=rim(lock,ice,2)
 local hp=box(lock,"Vida",C(31,157,122),0,0,0,32,4,14)
 local targetName=label(lock,"Nombre","",8,2,226,28,17,6)
 local change=label(lock,"Seleccion","",235,2,101,28,16,6)
 change.TextColor3=ice
 lock.Activated:Connect(actions.cycle)
 local marker=Instance.new("Highlight")
 marker.Name="ObjetivoLocal" marker.Enabled=false marker.DepthMode=Enum.HighlightDepthMode.Occluded
 marker.FillTransparency=.91 marker.OutlineTransparency=.07 marker.Parent=workspace
 local ui={sitio=main} -- LeccionCombate pone su tarjeta encima de «Objetivo»
 local lastMode,lastDim,lastJump,oldTarget,wasCharging
 local function layout()
  local size=gui.AbsoluteSize
  local mode=UIS.PreferredInput
  local touch=mode==Enum.PreferredInput.Touch
  local pad=mode==Enum.PreferredInput.Gamepad
  local jump,side=0,0
  if touch then
   local screen=player.PlayerGui:FindFirstChild("TouchGui")
   local frame=screen and screen.Enabled and screen:FindFirstChild("TouchControlFrame")
   local btn=frame and frame:FindFirstChild("JumpButton")
   if btn and btn.Visible and btn.AbsoluteSize.Y>0 then
    jump=gui.AbsolutePosition.Y+size.Y-btn.AbsolutePosition.Y+11
    side=gui.AbsolutePosition.X+size.X-btn.AbsolutePosition.X+11
   end
   if side<=0 then side=126 end
   if jump<=0 then jump=if math.min(size.X,size.Y)<=500 then 111 else 181 end
  end
  if size==lastDim and mode==lastMode and jump==lastJump then return end
  lastMode,lastDim,lastJump=mode,size,jump
  local compact=math.min(size.X,size.Y)<500
  local k=if touch then (if compact then .72 else .93) elseif pad then 1.12 else 1
  local limit=math.min((size.X-20)/354,math.max(.65,(size.Y-jump-68)/176))
  if size.X>size.Y then limit=math.min(limit,math.max(.64,size.X*.404/354)) end
  local inline=touch and compact and size.X>size.Y and size.X-side>=420
  if inline then
   scale.Scale=math.min(.74,math.max(.65,(size.X-side-202)/354))
   main.Position=UDim2.new(1,-side,1,-10)
   Layout.combatLeft=size.X-side-354*scale.Scale
  else
   scale.Scale=math.min(k,limit)
   main.Position=UDim2.new(1,if compact then -9 else -19,1,if touch then -jump else (if pad then -23 else -17))
   Layout.combatLeft=nil
  end
  for i,spec in specs do
   local item=all[i]
   item.key.Visible=not touch
   item.keytext.Text=if pad then Controls.label(spec[5]) else spec[4]
   item.icon.Position=xy(11,if touch then 0 else 4)
  end
  Layout.refresh()
 end
 function ui.pulse(index) if main.Visible then all[index].pulse() end end
 -- Lo que no cuelga de la pantalla (el contorno del rival) y el hueco reservado.
 function ui.quita() ui.hide() marker:Destroy() main:Destroy() end
 function ui.hide()
  marker.Enabled=false marker.Adornee=nil oldTarget=nil
  if main.Visible then main.Visible=false Layout.combatLeft=nil Layout.refresh() end
 end
 function ui.render(state)
  if not main.Visible then main.Visible=true lastDim=nil end
  layout()
  if lock.Visible~=(state.target~=nil) then lock.Visible=state.target~=nil Layout.refresh() end
  if state.target then
   local enemy=state.target
   local current,max=enemy:GetAttribute("HP") or 0,enemy:GetAttribute("MaxHP") or 1
   local ratio=math.clamp(current/math.max(max,1),0,1)
   hp.Size=UDim2.fromScale(ratio,1)
   hp.BackgroundColor3=if ratio<.26 then C(207,62,65) else C(20,130,114)
   local tint=if state.inReach then ice else gold
   line.Color=tint marker.OutlineColor=tint marker.FillColor=tint
   targetName.Text=(enemy:GetAttribute("EnemyName") or "Rival").." · "..math.ceil(ratio*100).."%"
   change.Text=if state.count>1 then (if Controls.pad() then "↑ Cambiar" elseif lastMode==Enum.PreferredInput.Touch then "Cambiar" else "G Cambiar") else (if state.inReach then "A tiro" else "Acércate")
   change.TextColor3=tint
  end
  if oldTarget~=state.target then
   oldTarget=state.target marker.Adornee=oldTarget marker.Enabled=oldTarget~=nil
  end
  local spinValue=math.clamp(player:GetAttribute("Spin") or 0,0,100)
  local pct=if state.charge then state.charge else spinValue/100
  fill.Size=UDim2.fromScale(pct,1)
  if wasCharging~=state.charged then
   wasCharging=state.charged
   glow.Color=if wasCharging then ColorSequence.new(gold,C(255,120,40)) else ColorSequence.new(C(248,90,255),C(130,53,206))
  end
  meter.Text=if state.charge then "CARGA "..math.floor(pct*100).."%" elseif state.combo>0 then "COMBO "..state.combo.."/3" else "GIRO "..math.floor(spinValue).."%"
  tip.Text=state.tip
  tip.TextColor3=if state.danger==3 then C(255,163,105) elseif state.danger==2 then ice elseif state.charged then gold else white
  for i,item in all do
   local left=state.left[i]
   local cooling=left>.025
   if item.shade.Visible and not cooling and i>=3 then item.pulse() end
   item.shade.Visible=cooling
   item.progress.Visible=cooling
   item.clock.Text=if cooling then (if left>=1 then string.format("%.0f",math.ceil(left)) else string.format("%.1f",math.ceil(left*10)/10)) else ""
   if cooling then item.progress.Size=xy(math.floor(58*math.clamp(1-left/math.max(.01,state.duration[i]),0,1)),4) end
   local on=(i==1 and state.charge~=nil) or (i==2 and state.blocking) or (i==4 and state.pending)
   -- El botón de la lección (LeccionCombate) late en dorado hasta que se usa.
   local lesson=state.lesson==i and state.danger~=i
   local beat=lesson and math.sin(os.clock()*7)*.5+.5
   item.rim.Color=if state.danger==i then gold elseif lesson then gold:Lerp(white,beat*.8) elseif on then white else specs[i][6]:Lerp(white,.44)
   item.rim.Thickness=if state.danger==i then 4 elseif lesson then 3.5+beat*2.5 elseif on then 3.5 else 2
   item.label.Text=state.names[i] or specs[i][3]
  end
 end
 return ui
end

return Bar
