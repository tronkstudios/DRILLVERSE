-- Elementos comunes del cuadro de mando. Solo se animan con un cambio o una pulsación.
local TweenService = game:GetService("TweenService")
local Ui = require(script.Parent.Ui)
local Filigrana=require(script.Parent.Filigrana)
local RGB, at, size = Color3.fromRGB, UDim2.new, UDim2.fromOffset
local V, make = Vector2.new, Ui.make
local Cabina = {}
local edge, ink, white = RGB(72,113,145), RGB(8,18,33), RGB(242,251,255)
local ice, gold, violet = RGB(71,238,230), RGB(255,208,80), RGB(201,170,255)
local function rim(parent, color, width, fade)
	return make("UIStroke",parent,{Color=color,Thickness=width,Transparency=fade or 0,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
end
local function shape(parent, name, xy, wh, color, z, radius)
	local obj=make("Frame",parent,{Name=name,Position=xy,Size=wh,BackgroundColor3=color,BorderSizePixel=0,ZIndex=z})
	if radius then make("UICorner",obj,{CornerRadius=UDim.new(0,radius)}) end
	return obj
end
local function shade(frame, c1, c2, angle)
	local g=frame:FindFirstChildOfClass("UIGradient") or make("UIGradient",frame,{})
	g.Color=ColorSequence.new(c1,c2)
	g.Rotation=angle or 90
end
local function font(label, hi, lo)
	label.TextWrapped=false
	label.TextScaled=true
	label.TextStrokeTransparency=1
	label.Font=Enum.Font.GothamBold
	local limit=label:FindFirstChildOfClass("UITextSizeConstraint") or make("UITextSizeConstraint",label,{})
	limit.MaxTextSize=hi
	limit.MinTextSize=lo or 11
end
local function enamel(obj,radius,color,width)
 obj.BackgroundColor3=Color3.new(1,1,1)
 obj.BackgroundTransparency=0
 local curve=obj:FindFirstChildOfClass("UICorner") or make("UICorner",obj,{})
 curve.CornerRadius=UDim.new(0,radius)
 local line=obj:FindFirstChildOfClass("UIStroke") or rim(obj,color,width)
 line.Color=color line.Thickness=width line.Transparency=0
 line.LineJoinMode=Enum.LineJoinMode.Round
 shade(obj,RGB(40,76,138),RGB(8,19,50))
end
local function instrument(chip,title,tint)
 local icon=chip.Icon
 icon.ZIndex=4
 icon.Position=at(0,-5,0.5,0)
 icon.Size=size(46,46)
 local back=shape(chip,"Cristal",at(0,-9,0,-3),at(1,18,1,6),ink,1,22)
 enamel(back,22,RGB(255,195,40),2.6)
 local gloss=shape(back,"Reflejo",at(0,16,0,2),at(1,-32,0,3),white,1,2)
 gloss.BackgroundTransparency=.63
 local art=Filigrana.insignia(back,if chip.Name=="bag" then "r3" elseif chip.Name=="coin" then "r5" else "r4",1)
 if art then
  back.BackgroundTransparency=1
  back:FindFirstChildOfClass("UIStroke").Transparency=1
  gloss.Visible=false
  art.AnchorPoint=V(0,.5)
 end
 local titleLabel=make("TextLabel",chip,{Name="Rotulo",Position=size(42,1),Size=at(1,-40,0,13),
  Text=title,TextSize=11,Font=Enum.Font.GothamBlack,TextColor3=tint,TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1,ZIndex=3})
 font(chip.Valor,23)
 chip.Valor.Font=Enum.Font.FredokaOne
 chip.Valor.TextColor3=white
 chip.Valor.TextStrokeColor3=ink
 chip.Valor.TextStrokeTransparency=.28
 return function(compact)
  local r=if chip.Size.X.Offset<92 then .275 elseif compact then .331 else .392
  local l=if art then math.round(177*r)-14 else 40
  local right=if art then (if compact then 9 else 13) else 4
  local header=not compact and chip.Size.X.Offset-l-right>=39
  local key=chip.Name
  titleLabel.Visible=header
  titleLabel.AnchorPoint=V(0,.5)
  titleLabel.Position=at(0,l,.5,-10)
  titleLabel.Size=at(1,-l-right,0,12)
  titleLabel.TextXAlignment=Enum.TextXAlignment.Center
  titleLabel.TextScaled=true
  titleLabel.TextStrokeTransparency=.48
  titleLabel.TextStrokeColor3=ink
  local cap=titleLabel:FindFirstChildOfClass("UITextSizeConstraint") or make("UITextSizeConstraint",titleLabel,{})
  cap.MaxTextSize=10
  back.Position=at(0,-8,0,if compact then 0 else -3)
  back.Size=at(1,16,1,if compact then 0 else 6)
  icon.AnchorPoint=V(.5,.5)
  local center,diameter=17,34
  if art then
   -- El hueco del medallón se centra a 101 px de la izquierda. Las alas
   -- de arriba sobresalen más que las de abajo en las láminas originales.
   local offset=if key=="bag" then 3 else 10
   art.SliceScale=r
   art.Size=at(1,10,0,math.round((if key=="coin" then 180 else 183)*r))
   art.Position=at(0,-6,.5,-math.round(offset*r))
   center=math.round(101*r)-14
   diameter=math.round(r*(if key=="power" then 91 else 86))
  end
  icon.Size=size(diameter,diameter)
  icon.Position=at(0,center,.5,-1)
  chip.Valor.AnchorPoint=V(0,.5)
  chip.Valor.TextXAlignment=Enum.TextXAlignment.Center
  chip.Valor.Position=at(0,l,.5,if header then 6 else 0)
  chip.Valor.Size=at(1,-l-right,0,if header then 19 else 24)
  font(chip.Valor,if header then 18 else 20,9)
  chip.Valor.Font=Enum.Font.FredokaOne
  chip.Valor.TextStrokeTransparency=.32
  return l,right,header
 end
end

function Cabina.dials(ui,coin,bag,power,seps)
 local band=ui.band
 band.BackgroundTransparency=1
 band:FindFirstChildOfClass("UIStroke").Transparency=1
 for _,d in seps do
  d.BackgroundTransparency=1
  local link=shape(d,"Puente",at(0,-4,.5,-6),size(10,12),ice,0,3)
  rim(link,gold,2)
  shade(link,white,RGB(100,135,210))
 end
 local a=instrument(coin,"MONEDAS",gold)
 local b=instrument(bag,"MOCHILA",ice)
 local c=instrument(power,"FUERZA",RGB(255,225,129))
	local gauge=ui.bagFill.Parent
	gauge.Size=at(1,-78,0,4)
	gauge.ZIndex=3
	ui.bagFill.ZIndex=4
	gauge.Position=at(0,53,1,-6)
	ui.bagFill.Name="Carga"
	shade(ui.bagFill,RGB(182,224,255),white,0)
	for i=1,4 do
		shape(gauge,"Marca",at(i/5,-1,0,0),at(0,2,1,0),ink,3)
	end
	local cursor=shape(gauge,"Nivel",at(0,0,0.5,0),size(3,8),white,4,1)
	cursor.AnchorPoint=V(0.5,0.5)
	cursor.Visible=false
	font(ui.bagWorth,14,10)
	ui.bagWorth.TextColor3=gold
	font(ui.goalText,14)
	ui.goalText.TextXAlignment=Enum.TextXAlignment.Right
	local last
	function ui.indicarCarga(ratio)
		local atMax=ratio>=1
		bag.Rotulo.Text=if atMax then "LLENA" else "MOCHILA"
		bag.Rotulo.TextColor3=if atMax then gold else ice
		cursor.Visible=ratio>0.01 and ratio<0.99
		local fraction=math.clamp(ratio,0,1)
		local target=at(fraction,0,0.5,0)
		if last and not Ui.reducedMotion() then
			TweenService:Create(cursor,TweenInfo.new(0.2),{Position=target}):Play()
		else cursor.Position=target end
		last=fraction
	end
	return function(compact)
		a(compact) c(compact)
		local left,right,header=b(compact)
		ui.bagLeft,ui.bagRight=left,right
		ui.bag.Position=at(0,left,.5,if header then 3 else -2)
		ui.bagWorth.Position=at(1,-right,.5,if header then 3 else -2)
		gauge.Position=at(0,left+2,.5,if header then 12 else 10)
		gauge.Size=at(1,-left-right-4,0,3)
		cursor.Size=size(2,5)
	end
end

function Cabina.key(button,label,tone)
	local accent=({Taladros=gold,Vender=ice,Minas=gold,Robots=ice,Mochila=gold,Hub=ice,Menu=ice})[button.Name] or gold
 button.AutoButtonColor=false
 enamel(button,16,ink,3)
 local g=button:FindFirstChildOfClass("UIGradient")
 g.Color=ColorSequence.new({
  ColorSequenceKeypoint.new(0,RGB(76,125,179)),
  ColorSequenceKeypoint.new(.11,RGB(34,66,119)),
  ColorSequenceKeypoint.new(.67,RGB(21,38,77)),
  ColorSequenceKeypoint.new(.68,RGB(24,49,89)),
  ColorSequenceKeypoint.new(1,RGB(9,18,48)),
 })
 local line=shape(button,"Bisel",at(0,2,0,2),at(1,-4,1,-4),ink,1,14)
 line.BackgroundTransparency=1
 local inlay=rim(line,accent,2.4,0)
 local notch=shape(button,"Brillo",at(.22,0,0,4),at(.56,0,0,2),white,2,2)
 notch.BackgroundTransparency=.4
 local art=Filigrana.panel(button,2,.259)
 if art then
  notch.Visible=false
  inlay.Transparency=1
 end
 local icon=button:FindFirstChild("Icon")
 if icon then
  icon.ZIndex=3
  icon.Size=at(.83,0,.58,0) icon.AnchorPoint=V(.5,.5)
  icon.Position=at(.5,0,.365,0)
 end
 label.Size=at(1,-12,.27,0)
 label.Position=at(0,6,.64,0)
 label.ZIndex=4
 label.TextColor3=white
 font(label,17,10)
 label.Font=Enum.Font.FredokaOne
 label.TextXAlignment=Enum.TextXAlignment.Center
 label.TextStrokeTransparency=.08
 label.TextStrokeColor3=ink
 label.TextScaled=true
		local function focus(on)
		inlay.Color = if on then white else accent
		inlay.Thickness = if on then 3.2 else 2.4
		inlay.Transparency=if art and not on then 1 else 0
		if icon and not Ui.reducedMotion() then
			TweenService:Create(icon,TweenInfo.new(.16,Enum.EasingStyle.Quad),{Rotation=if on then -6 else 0,Position=at(.5,0,.365,if on then -3 else 0)}):Play()
		end
	end
	button.SelectionGained:Connect(function() focus(true) end)
	button.SelectionLost:Connect(function() focus(false) end)
	button.MouseEnter:Connect(function() focus(true) end)
	button.MouseLeave:Connect(function() focus(false) end)
end
function Cabina.level(frame,title,track,note)
 enamel(frame,20,RGB(255,193,35),2.6)
 local medal=Filigrana.insignia(frame,"r5",0)
 if medal then
  frame.BackgroundTransparency=1
  frame:FindFirstChildOfClass("UIStroke").Transparency=1
  medal.SliceScale=.443 medal.Position=at(0,-7,.5,-4) medal.Size=at(1,23,0,80) medal.AnchorPoint=V(0,.5)
 end
 Ui.icon(frame,"star",{Name="Estrella",AnchorPoint=V(.5,.5),Position=at(0,38,.5,-1),Size=size(39,39),ZIndex=3})
 title.Position=size(70,5) title.Size=at(1,-81,0,16)
 title.TextXAlignment=Enum.TextXAlignment.Center
 title.TextColor3=white title.TextStrokeTransparency=.22
 track.Position=size(72,22) track.Size=at(1,-84,0,6)
 rim(track,RGB(76,118,180),1)
 note.Position=size(70,30) note.Size=at(1,-81,0,12)
 note.TextXAlignment=Enum.TextXAlignment.Center
 note.TextColor3=RGB(221,241,255)
end
return Cabina
