-- Panel de geodas. La cuenta la hace Config.Gacha en el servidor.
-- La vista se redistribuye con la zona segura. Incluso en el teléfono se ven
-- los cuatro resultados antes de gastar y se puede consultar el desglose.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Gacha = require(Shared.Config.Gacha)
local Geo = require(Shared.GeodaModelo)
local Ui = require(script.Parent.Ui)
local Sound = require(script.Parent.SoundController)
local Controls = require(script.Parent.Controles)
local RGB, at, size = Color3.fromRGB, UDim2.new, UDim2.fromOffset
local V, make = Vector2.new, Ui.make
local Panel = {}
local PAPER, SUB, STEEL, BASE = RGB(245,249,255),RGB(177,208,232),RGB(39,62,90),RGB(11,23,42)
local SKY, AMBER, MINT, ROSE = RGB(107,212,255),RGB(255,208,81),RGB(93,246,203),RGB(255,146,188)
local function place(obj,x,y,w,h)
	obj.Position=size(math.floor(x),math.floor(y))
	obj.Size=size(math.max(1,math.floor(w)),math.max(1,math.floor(h)))
end
local function rim(obj,tint,fade,width)
	return make("UIStroke",obj,{Color=tint,Thickness=width or 1.4,Transparency=fade or 0,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
end
local function label(parent,name,value,c,max,alignment)
	local t=make("TextLabel",parent,{Name=name,Text=value,Font=Enum.Font.GothamBold,TextColor3=c,
		TextScaled=true,TextWrapped=false,TextXAlignment=alignment or Enum.TextXAlignment.Center,BorderSizePixel=0,BackgroundTransparency=1,ZIndex=3})
	make("UITextSizeConstraint",t,{MaxTextSize=max,MinTextSize=8})
	return t
end
local function button(parent,name,value,color,order,action)
	local b=make("TextButton",parent,{Name=name,BackgroundColor3=color,Text="",BorderSizePixel=0,SelectionOrder=order,AutoButtonColor=true,ZIndex=4})
	Ui.candy(b,11)
	local border=rim(b,RGB(131,171,210),.69)
	local t=label(b,"Texto",value,PAPER,18)
	t.Position=size(5,2) t.Size=at(1,-10,1,-7)
	t.TextStrokeColor3=BASE t.TextStrokeTransparency=.63
	b.SelectionGained:Connect(function() border.Color=AMBER border.Thickness=2.7 border.Transparency=0 end)
	b.SelectionLost:Connect(function() border.Color=RGB(131,171,210) border.Thickness=1.4 border.Transparency=.69 end)
	b.Activated:Connect(function() Sound.play("click") action() end)
	return {button=b,label=t}
end
local function scroller(parent,name,grid)
	local f=make("ScrollingFrame",parent,{Name=name,BackgroundTransparency=1,BorderSizePixel=0,Visible=false,
		CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollingDirection=Enum.ScrollingDirection.Y,
		ScrollBarThickness=6,ScrollBarImageColor3=SKY,Selectable=false})
	if grid then
		make("UIGridLayout",f,{CellSize=size(96,114),CellPadding=size(8,8),SortOrder=Enum.SortOrder.LayoutOrder})
	else
		make("UIListLayout",f,{Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder})
	end
	make("UIPadding",f,{PaddingTop=UDim.new(0,5),PaddingLeft=UDim.new(0,4),PaddingBottom=UDim.new(0,8)})
	return f
end
local function stage(panel)
	local bg=Ui.frame(panel,{Name="Geoda",BackgroundColor3=Color3.new(1,1,1)})
	bg:FindFirstChildOfClass("UIStroke").Color=RGB(44,68,109)
	make("UIGradient",bg,{Color=ColorSequence.new(RGB(31,60,101),RGB(24,18,55)),Rotation=54})
	local core=make("Frame",bg,{Name="Orbita",BackgroundTransparency=1,AnchorPoint=V(.5,.5),Position=at(.5,0,.5,-10)})
	for i=1,2 do
		local d=make("Frame",core,{Name="Aro",BackgroundTransparency=1,Size=UDim2.fromScale(i==1 and .85 or .98,i==1 and .85 or .98),AnchorPoint=V(.5,.5),Position=UDim2.fromScale(.5,.5)})
		make("UICorner",d,{CornerRadius=UDim.new(1,0)})
		rim(d,SKY,i==1 and .54 or .78,i==1 and 2 or 1)
	end
	for i=1,18 do
		local a=i*math.pi/9
		local big=i%3==0
		local point=make("Frame",core,{Name="Aguja",BackgroundColor3=if big then MINT else SKY,BackgroundTransparency=if big then .15 else .46,
			AnchorPoint=V(.5,.5),BorderSizePixel=0,Position=UDim2.fromScale(.5+.49*math.sin(a),.5+.49*math.cos(a)),
			Rotation=if big then 45 else -math.deg(a),Size=if big then size(6,6) else size(2,5)})
	end
	local view=make("ViewportFrame",bg,{Name="Muestra",Size=at(1,0,1,-28),BackgroundTransparency=1,ZIndex=2,BorderSizePixel=0,
		Ambient=RGB(150,161,201),LightDirection=Vector3.new(-.75,-1,-1),LightColor=RGB(255,249,255)})
	local cam=make("Camera",view,{CFrame=CFrame.new(0,0,11.8),FieldOfView=35})
	view.CurrentCamera=cam
	local rock=Geo.build(view,CFrame.Angles(.1,.45,.12))
	for _,part in Geo.crack(rock,1) do part.Transparency=0.07 end
	local t,acc=0,0
	local conn=RunService.PreRender:Connect(function(dt)
		if not panel.Visible or not bg.Visible or Ui.reducedMotion() or panel:GetAttribute("Revelando") then return end
		acc+=dt
		if acc<1/30 then return end
		t+=math.min(.1,acc)
		acc=0
		local pitch=math.sin(t*1.7)
		cam.CFrame=CFrame.Angles(0,t*.32,0)*CFrame.new(0,pitch*.13,11.8)
		core.Rotation=4*math.sin(t*1.2)
	end)
	panel.Destroying:Once(function() conn:Disconnect() end)
	local guide=label(bg,"Consejo","Elige tu geoda",AMBER,17)
	return bg,core,view,guide
end
function Panel.create(gui,panel,actions)
	local self = {}
	panel.Name="Taller"
	panel.BackgroundColor3=BASE
	panel:FindFirstChildOfClass("UIStroke").Color=RGB(72,107,149)
	panel:FindFirstChildOfClass("UICorner").CornerRadius=UDim.new(0,17)
	local header=label(panel,"Titulo","GEODA MECÁNICA",PAPER,22,Enum.TextXAlignment.Left)
	self.title=header
	local tabs={}
	for i,cap in Gacha.CAPSULES do
		local b=button(panel,"Region"..i,cap.name:gsub("Geoda · ",""),STEEL,10+i,function() actions.region(i) end)
		tabs[i]=b
	end
	local dex=button(panel,"Robodex","Robodéx",RGB(98,73,170),16,actions.dex)
	local close=button(panel,"Cerrar","×",RGB(169,57,80),20,actions.close)
	close.label:FindFirstChildOfClass("UITextSizeConstraint").MaxTextSize=30
	local stageBox,orbit,view,guide=stage(panel)
	self.preview=stageBox self.guide=guide
	self.grid=scroller(panel,"Coleccion",true)
	self.list=scroller(panel,"Probabilidades",false)
	local ledger=make("Frame",panel,{Name="Resultados",BackgroundTransparency=1})
	local headline=label(ledger,"Titulo","Al taladrar",SUB,16,Enum.TextXAlignment.Left)
	local specs={{"Turbo",AMBER},{"Minerales",SKY},{"Minirrobot",MINT},{"Especial",ROSE}}
	local rows={}
	for i,pair in specs do
		local f=make("Frame",ledger,{Name=pair[1],BackgroundColor3=RGB(27,44,68),BorderSizePixel=0})
		make("UICorner",f,{CornerRadius=UDim.new(0,9)})
		local t=label(f,"Tipo",pair[1],pair[2],16,Enum.TextXAlignment.Left)
		local v=label(f,"Porcentaje","…",PAPER,17,Enum.TextXAlignment.Right)
		local bar=make("Frame",f,{Name="Peso",BorderSizePixel=0,BackgroundColor3=pair[2],Position=at(0,9,1,-5),Size=size(1,3)})
		make("UICorner",bar,{CornerRadius=UDim.new(1,0)})
		rows[i]={box=f,title=t,value=v,bar=bar}
	end
	local info=label(ledger,"Condiciones","",SUB,14,Enum.TextXAlignment.Left)
	info.TextWrapped=true
	local pity=label(ledger,"Garantia","",MINT,14,Enum.TextXAlignment.Left)
	local details=button(ledger,"VerPorcentajes","Ver todos los porcentajes",RGB(39,101,164),2,actions.odds)
	self.wallet=label(panel,"Saldo","",AMBER,16,Enum.TextXAlignment.Left)
	self.message=label(panel,"Aviso","",ROSE,16)
	local bottom=make("Frame",panel,{Name="Mandos",BackgroundTransparency=1})
	self.roll=button(bottom,"Taladrar","Taladrar",Ui.COLORS.green,5,actions.roll)
	self.toggle=button(bottom,"Pago","Pagar con vales",Ui.COLORS.blue,4,actions.toggle)
	self.daily=button(bottom,"Vale","Vale diario",STEEL,3,actions.daily)
	local sub=make("Frame",panel,{Name="Navegar",BackgroundTransparency=1,Visible=false})
	local function scroll(direction)
		local list=if self.grid.Visible then self.grid else self.list
		local bottomY=math.max(0,list.AbsoluteCanvasSize.Y-list.AbsoluteWindowSize.Y)
		list.CanvasPosition=V(0,math.clamp(list.CanvasPosition.Y+direction*(list.AbsoluteWindowSize.Y-22),0,bottomY))
	end
	local back=button(sub,"Volver","Ver geoda",RGB(33,130,148),3,actions.back)
	local prev=button(sub,"Subir","Subir",STEEL,4,function() scroll(-1) end)
	local nextPage=button(sub,"Bajar","Bajar",STEEL,5,function() scroll(1) end)
	local subtitle=label(panel,"Subtitulo","",MINT,16,Enum.TextXAlignment.Left)
	local active=1
	local inDex,inOdds=false,false
	local zoom=make("UIScale",panel,{Scale=1})
	local function layout()
		local space=Ui.available(gui)
		local availW,availH=math.max(1,space.X-18),math.max(1,space.Y-16)
		local portrait=availW<490 and availH>availW
		local stretch=math.min(1.25,math.max(1,math.min(availW/960,availH/590)))
		local w=math.floor(math.min(918,availW/stretch))
		local h=math.floor(math.min(if portrait then 690 else 542,availH/stretch))
		if h<232 or w<300 then
			stretch=math.min(stretch,availH/232,availW/300)
			w=math.floor(math.min(918,availW/stretch)) h=math.floor(math.min(570,availH/stretch))
		end
		zoom.Scale=stretch
		panel.Size=size(w,h)
		local margin=if h<366 or w<660 then 8 else 16
		local room=w-margin*2
		local gap=if margin<10 then 6 else 10
		local head=44
		local closeWidth=math.max(40,head)
		local left=if w>=743 then math.max(185,room-557) else 0
		local tabW=math.floor((room-left-closeWidth-gap*4)/4)
		header.Visible=left>0
		place(header,margin+1,margin,left-9,head)
		for i,tab in tabs do
			place(tab.button,margin+left+(i-1)*(tabW+gap),margin,tabW,head)
			tab.label.Text=if tabW<70 then ({"Suelo","Subsuelo","Alturas"})[i] else ({"Superficie","Subsuelo","Alturas"})[i]
		end
		place(dex.button,margin+left+3*(tabW+gap),margin,tabW,head)
		dex.label.Text=if tabW<65 then "Robots" else "Robodéx"
		place(close.button,w-closeWidth-margin,margin,closeWidth,head)
		local subpage=inDex or inOdds
		bottom.Visible=not subpage sub.Visible=subpage
		stageBox.Visible=not subpage ledger.Visible=not subpage
		self.grid.Visible=inDex self.list.Visible=inOdds
		subtitle.Visible=subpage
		local y=margin+head+gap
		local height=if h<320 then 44 elseif h<460 then 47 else 54
		local lower=h-height-margin
		local doubleLine=portrait and h>=470
		local bottomY=lower-(if doubleLine then height+gap else 0)
		place(bottom,margin,bottomY,room,h-margin-bottomY)
		local walletH=if h<340 then 21 else 27
		self.wallet.Visible=not subpage and self.message.Text==""
		self.message.Visible=not subpage and self.message.Text~=""
		place(self.wallet,margin+4,bottomY-walletH-2,room-8,walletH-1)
		place(self.message,margin,bottomY-walletH-2,room,walletH-1)
		local bodyH=bottomY-walletH-y-gap
		local tw=math.floor((room-gap)/2)
		if doubleLine then
			place(self.daily.button,0,0,tw,height)
			place(self.toggle.button,tw+gap,0,room-tw-gap,height)
			place(self.roll.button,0,height+gap,room,height)
		else
			local first=math.floor((room-gap*2)*.28)
			local last=math.floor((room-gap*2)*.39)
			place(self.daily.button,0,0,first,height)
			place(self.toggle.button,first+gap,0,room-first-last-gap*2,height)
			place(self.roll.button,room-last,0,last,height)
		end
		local stack=portrait and bodyH>=245
		local stageW=if stack then room else math.floor((room-gap)*.46)
		local stageH=if stack then math.floor((bodyH-gap)*.49) else bodyH
		place(stageBox,margin,y,stageW,stageH)
		local tipH=if stageH<120 then 20 else 27
		local diam=math.floor(math.min(stageH-tipH,stageW-6)*.92)
		orbit.Position=at(.5,0,.5,-tipH/2)
		orbit.Size=size(diam,diam)
		place(view,(stageW-diam)/2,0,diam,stageH-tipH)
		place(guide,4,stageH-tipH-2,stageW-8,tipH-1)
		local sideW=if stack then room else room-stageW-gap
		local sideH=if stack then bodyH-stageH-gap else bodyH
		place(ledger,if stack then margin else margin+stageW+gap,if stack then y+stageH+gap else y,sideW,sideH)
		local short=sideH<250
		local detailsH=if short then 44 else 46
		local showTips=sideH>=193
		local showPity=sideH>=230
		headline.Visible=not short
		info.Visible=showTips pity.Visible=showPity
		local noteH=if showTips then (if sideH>=304 then 43 else 31) else 0
		local pityH=if showPity then 22 else 0
		local mark=if short then 0 else 24
		place(headline,4,0,sideW-8,21)
		local total=sideH-detailsH-mark-6-noteH-pityH
		local cols=if short then 2 else 1
		local cellW=math.floor((sideW-(cols-1)*5)/cols)
		local cellH=math.floor(total/(4/cols))-4
		for i,row in rows do
			local j=i-1
			place(row.box,(j%cols)*(cellW+5),mark+math.floor(j/cols)*(cellH+4),cellW,cellH)
			local leftPad=if short then 5 else 11
			local valueW=math.floor(cellW*.32)
			local split=cellW<145 and cellH>=37
			if split then
				place(row.title,5,1,cellW-10,cellH*.45)
				place(row.value,5,cellH*.42,cellW-10,cellH*.45)
				row.value.TextXAlignment=Enum.TextXAlignment.Left
			else
				place(row.title,leftPad,1,cellW-valueW-leftPad*2,cellH-4)
				place(row.value,cellW-valueW-leftPad,1,valueW,cellH-4)
				row.value.TextXAlignment=Enum.TextXAlignment.Right
			end
			row.bar.Visible=cellH>=28
		end
		place(info,5,sideH-detailsH-noteH-pityH-5,sideW-10,noteH)
		place(pity,5,sideH-detailsH-pityH-6,sideW-8,pityH)
		place(details.button,0,sideH-detailsH,sideW,detailsH)
		details.label.Text=if sideW<325 then "Ver % por robot" else "Ver todos los porcentajes"
		local subtitleH=if h<330 then 19 else 26
		place(subtitle,margin+2,y,room-4,subtitleH-1)
		for _,s in {self.grid,self.list} do place(s,margin,y+subtitleH,room,lower-y-gap-subtitleH) end
		local num=math.max(2,math.floor((room-8)/107))
		self.grid.UIGridLayout.CellSize=size(math.floor((room-16-8*(num-1))/num),if h<380 then 103 else 121)
		place(sub,margin,lower,room,height)
		local sideButton=math.floor((room-2*gap)*.26)
		place(prev.button,0,0,sideButton,height)
		place(nextPage.button,sideButton+gap,0,sideButton,height)
		place(back.button,2*sideButton+2*gap,0,room-2*sideButton-2*gap,height)
	end
	local detach=Ui.onResize(gui,layout)
	panel.Destroying:Once(detach)
	self.message:GetPropertyChangedSignal("Text"):Connect(layout)
	function self.page(region,collection,detail)
		active,inDex,inOdds=region,collection,detail
		for i,t in tabs do
			local selected=i==active and not inDex
			t.button.BackgroundColor3=if selected then Gacha.CAPSULES[i].color:Lerp(BASE,.3) else STEEL
			t.label.TextColor3=if selected then PAPER else SUB
		end
		dex.button.BackgroundColor3=if inDex then RGB(158,100,219) else RGB(82,60,137)
		layout()
	end
	function self.numbers(data)
		local geo=data.geodes[active]
		for i,pct in {geo.speed,geo.ores,geo.miner,geo.combat} do
			local row=rows[i]
			row.value.Text=Gacha.percent(pct)
			local ratio=math.clamp(pct/100,0,1)
			row.bar.Size=at(ratio, -18*ratio,0,3)
		end
		info.Text="+50 % durante 60 s  ·  1 vale cada "..Gacha.PLAYTIME_MINUTES.." min\nSin sitio para otro robot, recibes 5 tuercas."
		pity.Text=string.format("Épico o mejor en %d · Legendario en %d",math.max(1,data.pity.E),math.max(1,data.pity.L))
		subtitle.Text=if inDex then header.Text else "Probabilidades de tu próxima geoda"
	end
	return self
end
return Panel
