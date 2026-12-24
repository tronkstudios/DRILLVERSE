-- Proyector de la sala de geodas. Todo vive en la capa de la tirada. Los anillos
-- y las partículas se animan con la línea de tiempo de la escena, sin bucles aparte.
local TweenService=game:GetService("TweenService")
local Ui=require(script.Parent.Ui)
local RockFeel=require(script.Parent.RockFeel)
local make=Ui.make
local rgb, at, sz=Color3.fromRGB, UDim2.fromScale, UDim2.fromOffset
local white=Color3.new(1,1,1)
local mid=Vector2.new(.5,.5)
local tau=math.pi*2
local function animate(i,d,props)
	TweenService:Create(i,TweenInfo.new(d,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),props):Play()
end
local function flat(root,name,pos,size,tint,alpha,z)
	return make("Frame",root,{Name=name,AnchorPoint=mid,Position=pos,Size=size,BackgroundColor3=tint,BackgroundTransparency=alpha,BorderSizePixel=0,ZIndex=z or 1})
end
local function gradient(f,vertical,a,b,c,alpha)
	return make("UIGradient",f,{Rotation=if vertical then 90 else 0,
		Color=ColorSequence.new({ColorSequenceKeypoint.new(0,a),ColorSequenceKeypoint.new(.5,b),ColorSequenceKeypoint.new(1,c)}),
		Transparency=alpha or NumberSequence.new(0)})
end
local fade=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.42,.14),NumberSequenceKeypoint.new(1,1)})
local function track(f)
	make("UICorner",f,{CornerRadius=UDim.new(1,0)})
	return f
end
local function fit(label,lo,hi,font)
	label.TextScaled=true
	label.Font=font
	label.TextStrokeColor3=rgb(7,11,36)
	label.TextStrokeTransparency=.48
	local limits=label:FindFirstChildOfClass("UITextSizeConstraint") or make("UITextSizeConstraint",label,{})
	limits.MaxTextSize=hi
	limits.MinTextSize=lo
end

return function(layer,view,title,detail,odds,calm)
	local ink=rgb(9,13,35)
	local teal=rgb(81,234,255)
	local violet=rgb(102,96,238)
	local quiet=calm or RockFeel.reducedFlashes()
	local back=flat(layer,"CamaraOscura",at(.5,.5),UDim2.new(1,400,1,400),ink,0,-1)
	gradient(back,true,rgb(55,58,139),white,rgb(20,19,64))
	local stage=flat(layer,"LuzDeFondo",at(.5,.46),at(1.05,1.3),white,.22,0)
	gradient(stage,false,rgb(19,24,76),rgb(53,61,132),rgb(12,21,63),fade)
	local rig=flat(layer,"Proyector",at(.5,.45),sz(100,100),white,1,0)
	local reflect=flat(layer,"Suelo",at(.5,.74),sz(100,7),teal,.50,0)
	gradient(reflect,false,violet,white,violet,fade)
	local gleam,beams,stars={},{},{}
	for i=1,5 do
		local width=1.64-i*.19
		local halo=track(flat(rig,"Halo",at(.5,.5),at(width,width),if i<3 then violet else teal,.925))
		gradient(halo,true,white,white,white,fade)
		table.insert(gleam,halo)
	end
	local count=if quiet then 6 else 12
	for i=1,count do
		local a=i*tau/count+.18
		local dist=.52+(.08*math.sin(11*i))
		local beam=flat(rig,"Haz",at(.5+math.cos(a)*dist,.5+math.sin(a)*dist),at(.91,.018+(i%3)*.0085),teal,.89)
		beam.Rotation=math.deg(a)
		gradient(beam,false,white,white,white,fade)
		table.insert(beams,beam)
	end
	for i=1,if calm then 0 else 17 do
		local a=(i*.618)%1*tau
		local d=.42+.39*((i*.29)%1)
		local w=3+i%3*1.6
		local f=flat(rig,"Mota",at(.5+d*math.cos(a),.5+d*math.sin(a)),sz(w,w),teal,.54)
		f.Rotation=45
		table.insert(stars,f)
	end
	local function layout()
		local w,h=layer.AbsoluteSize.X,layer.AbsoluteSize.Y
		if w<32 or h<32 then return end
		local tall=h>w*1.28
		local small=h<415
		local head=math.clamp(h*.115,28,82)
		local foot=if small then 100 elseif tall then 154 else math.clamp(h*.215,128,210)
		local height=math.min(h-head-foot-4,w*1.10)
		local start=head+math.max(0,h-head-foot-height)*.46
		local center=start+.5*height
		view.Position=sz(0,start)
		view.Size=UDim2.new(1,0,0,height)
		rig.Position=UDim2.new(.5,0,0,center)
		rig.Size=sz(height,height)
		reflect.Position=UDim2.new(.5,0,0,start+height*.83)
		reflect.Size=sz(height*1.28,math.max(3,.014*height))
		stage.Position=UDim2.new(.5,0,0,center)
		stage.Size=sz(math.min(height*2.85,w*1.4),h+420)
		title.Position=UDim2.new(.03,0,0,math.max(1,start-head+2))
		title.Size=UDim2.new(.94,0,0,head-3)
		local bottom=math.min(h-foot,start+height+6)
		local lineH=math.clamp(foot*.245,22,44)
		detail.Position=UDim2.new(.025,0,0,bottom)
		detail.Size=UDim2.new(.95,0,0,lineH)
		odds.Position=UDim2.new(.023,0,0,bottom+lineH)
		odds.Size=UDim2.new(.954,0,0,math.min(foot-lineH-61,lineH*.77))
	end
	fit(title,14,60,Enum.Font.FredokaOne)
	fit(detail,11,30,Enum.Font.GothamBold)
	fit(odds,11,21,Enum.Font.GothamMedium)
	layout()
	-- La vista se destruye con cada tirada, la capa se reutiliza. No dejar conexiones.
	local conn=layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	view.Destroying:Once(function() conn:Disconnect() end)

	local fx={}
	local time=0
	function fx.step(dt)
		if calm then return end
		time+=dt
		rig.Rotation=math.sin(time*.6)*4
		for i,p in stars do
			p.BackgroundTransparency=.63+.23*math.sin(time*(1.9+i%3*.55)+i)
		end
	end
	function fx.strike(tint,strength)
		if quiet then return end
		local s=math.clamp(strength,0,1)
		for i=1,5 do
			local f=gleam[i]
			f.BackgroundColor3=tint
			f.BackgroundTransparency=.92-s*.075
			animate(f,.27,{BackgroundTransparency=.935})
		end
	end
	function fx.prize(tint,combat,instant)
		local palette=if combat then {rgb(255,157,53),rgb(253,76,151),rgb(95,221,255),rgb(139,103,255)} else {tint,teal}
		for i,b in beams do
			local col=palette[(i-1)%#palette+1]
			b.BackgroundColor3=col
			if not instant and not quiet then
				b.BackgroundTransparency=if combat then .38 else .69
				animate(b,.78,{BackgroundTransparency=.865})
			end
		end
		for i,f in gleam do
			f.BackgroundColor3=palette[(i-1)%#palette+1]
		end
		for i,p in stars do p.BackgroundColor3=palette[(i-1)%#palette+1]:Lerp(white,.4) end
		reflect.BackgroundColor3=tint
		if instant or quiet then return end
		local n=if combat then 26 else 10
		for i=1,n do
			local a=i*tau/n+.035
			local ca,sa=math.cos(a),math.sin(a)
			local d=.71+.53*((i*.37)%1)
			local len=.17+.23*((i*.45)%1)
			local col=palette[(i-1)%#palette+1]
			local shard=flat(rig,"Chispa",at(.5+.18*ca,.5+.18*sa),at(len,.006+i%3*.003),col,.04,2)
			shard.Rotation=math.deg(a)
			gradient(shard,false,white,white,white,NumberSequence.new(1,0))
			local t=.38+.1*(i%4)
			animate(shard,t,{Position=at(.5+d*ca,.5+d*sa),BackgroundTransparency=1,Size=at(.036,.004)})
			task.delay(t,shard.Destroy,shard)
		end
	end
	return fx
end
