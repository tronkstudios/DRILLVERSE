-- Las seis medallas y los minerales están en AtlasTaller. El mensaje y el
-- grado siempre vienen del servidor. Este aviso no captura toques ni el foco.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local TweenService=game:GetService("TweenService")
local Shared=ReplicatedStorage:WaitForChild("Shared")
local Firmas=require(Shared.Firmas)
local Minerals=require(Shared.Config.Minerals)
local MineralModels=require(Shared.MineralModels)
local IconosTexto=require(Shared.IconosTexto)
local Atlas=require(Shared.AtlasTaller)
local VitrinaModelo=require(Shared.VitrinaModelo)
local Ui=require(script.Parent.Ui)
local UiKit=require(script.Parent.UiKit)
local Juice=require(script.Parent.Juice)
local Hotbar=require(script.Parent.HotbarController)
local SoundController=require(script.Parent.SoundController)
local player=Players.LocalPlayer
local RevealController={}
local WIDTH,HEIGHT=486,162
local HOLD={1.85,1.98,2.14,2.65,3.2,3.9}
local MAX_QUEUE=8
local gui,queue,busy=nil,{},false
local compact=false
local RGB,V,D,S=Color3.fromRGB,Vector2.new,UDim2.fromOffset,UDim2.fromScale
local white,night,gold=RGB(250,254,255),RGB(7,14,39),RGB(255,215,96)
local mid=V(.5,.5)

local function sound(info)
	SoundController.play(Firmas.forReveal(info))
end

local function tween(object, time, goal, style, direction)
	local t = TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

-- Columna de luz donde estaba la roca (épico o mejor): se ve dónde ha salido.
local function beam(position, color, rarity)
	local high = 30 + rarity * 10
	local pillar = Ui.make("Part", nil, {
		Name = "LuzTesoro", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon,
		Color = color, Transparency = 0.35, Size = Vector3.new(3, high, 3), CFrame = CFrame.new(position + Vector3.new(0, high / 2 - 2, 0)),
	})
	pillar.Parent = workspace
	local time = 0.6 + rarity * 0.3
	tween(pillar, time, { Size = Vector3.new(0.2, high, 0.2), Transparency = 1 })
	task.delay(time + 0.1, pillar.Destroy, pillar)
end

local function shown(text)
	return tostring(text or "")
end


local function rect(parent,name,x,y,w,h,tint,z,round)
	local obj=Ui.make("Frame",parent,{Name=name,Position=D(x,y),Size=D(w,h),BackgroundColor3=tint,BackgroundTransparency=if tint then 0 else 1,BorderSizePixel=0,ZIndex=z,Active=false})
	if round then Ui.make("UICorner",obj,{CornerRadius=UDim.new(0,round)}) end
	return obj
end
local function words(parent,name,x,y,w,h,body,tint,cap,center)
	local t=Ui.make("TextLabel",parent,{Name=name,Position=D(x,y),Size=D(w,h),ZIndex=6,
		BackgroundTransparency=1,Font=Enum.Font.FredokaOne,TextColor3=tint,Text=body,TextScaled=true,
		TextXAlignment=if center then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,TextStrokeColor3=night,TextStrokeTransparency=.5})
	Ui.make("UITextSizeConstraint",t,{MaxTextSize=cap,MinTextSize=8})
	return t
end
local function border(parent,color,thickness)
	return Ui.make("UIStroke",parent,{Color=color,Thickness=thickness,ApplyStrokeMode=Enum.ApplyStrokeMode.Border})
end
local function glint(parent,x,y,color,size,angle,delay)
	local star=rect(parent,"Chispa",x,y,size,size,nil,8)
	star.AnchorPoint=mid
	star.Rotation=angle-38
	local scale=Ui.make("UIScale",star,{Scale=.01})
	for _,a in {0,90} do
		local shine=rect(star,"Filo",size*.5,size*.5,math.max(2,size*.175),size,color,8,7)
		shine.AnchorPoint=mid
		shine.Rotation=a
	end
	local dot=rect(star,"Luz",size*.5,size*.5,size*.36,size*.36,white,9,2)
	dot.AnchorPoint=mid dot.Rotation=45
	task.delay(delay,function()
		if not star.Parent then return end
		tween(star,.46,{Rotation=angle+19})
		tween(scale,.16,{Scale=1.08},Enum.EasingStyle.Back)
		task.wait(.21)
		if star.Parent then tween(scale,.31,{Scale=.01}).Completed:Wait() star:Destroy() end
	end)
end
local function copy(info)
	local ore=info.ore and tostring(info.ore)
	local name,detail=shown(info.title),shown(info.text)
	if info.kind=="ore" and ore then
		local album=name:find("álbum",1,true)
		return if album then "EN EL ÁLBUM" else "NUEVO MINERAL",ore,if album then detail else ""
	elseif info.kind=="treasure" and ore then
		return "TESORO OCULTO",ore,detail
	elseif info.kind=="shiny" and ore then
		return "BRILLANTE",ore,detail
	end
	local types={vein="VETA",navidad="NAVIDAD",premio="PREMIO",lucky="BLOQUE DE LA SUERTE",muestra="MUESTRA ÚNICA",zona="ZONA COMPLETA",
		explora="LUGAR DESCUBIERTO",profundidad="RÉCORD"}
	local label=types[info.kind] or "HALLAZGO"
	return label, name,detail
end
local function artwork(card,info)
	local ore=type(info.ore)=="string" and info.ore
	if info.kind=="muestra" and ore then -- muestra única de la colección: no tiene dibujo, sale su modelo
		UiKit.viewport(card,VitrinaModelo.muestra(ore),{Size=S(1,1),ZIndex=5},math.rad(35))
		return
	end
	local drawing=IconosTexto.texto(info.title) or IconosTexto.texto(info.text)
	local image=ore and Atlas.new(ore)
	if not image and ore then
		local def=MineralModels.find(ore)
		if def then UiKit.viewport(card,MineralModels.build(def),{Size=S(1,1),ZIndex=5},math.rad(35)) return end
	end
	if not image then
		local fallback=({navidad="snow",vein="megavein",premio="gift",lucky="capsule"})[info.kind] or "gem"
		if info.kind=="navidad" then drawing="snow" end
		image=Atlas.new(drawing or fallback) or Atlas.new(fallback)
		if not image then Ui.icon(card,drawing or fallback,{Size=S(1,1),ZIndex=5}) return end
	end
	image.Name="Pieza"
	image.Size=S(1,1)
	image.ZIndex=5
	image.Parent=card
end
local function show(info)
	local rarity=math.clamp(math.floor(tonumber(info.rarity) or 1),1,6)
	local tier=Minerals.RARITY[rarity]
	local reduced=Juice.reduced()
	local tint=tier.color:Lerp(white,.42)
	local category,headline,note=copy(info)
	local detailed=note~=""
	local card=rect(gui.Holder,"Hallazgo",WIDTH/2,HEIGHT/2,WIDTH,HEIGHT,nil,2)
	card.AnchorPoint=mid
	card:SetAttribute("Rareza",rarity)
	local scale=Ui.make("UIScale",card,{Scale=if reduced then 1 else .79})
	local center=({87,87,82,87,87,83})[rarity]
	local frame=Atlas.new("r"..rarity)
	if frame then
		frame.Name="Marco"
		frame.ScaleType=Enum.ScaleType.Stretch
		frame.Size=S(1,1) frame.ZIndex=2 frame.Parent=card
	else
		local outline=rect(card,"Marco",44,37,411,104,night,2,22)
		border(outline,tier.color,4)
		local circle=rect(card,"Medalla",19,center-66,132,132,night,3,68)
		border(circle,gold,6)
		border(rect(card,"Filigrana",28,center-57,114,114,night,3,60),tier.color,3)
	end
	local badgeWidth=math.clamp(utf8.len(category)*10.25+32,97,208)
	local badge=rect(card,"Tipo",164,center-64,badgeWidth,24,night,5,8)
	border(badge,gold,1.6)
	words(badge,"Categoria",5,0,badgeWidth-10,23,category,gold,16,true)
	local icon=rect(card,"Medalla",88,center-1,103,103,nil,5)
	icon.AnchorPoint=mid
	local pop=Ui.make("UIScale",icon,{Scale=if reduced then 1 else .07})
	artwork(icon,info)
	local label=words(card,"Titulo",164,center-(if detailed then 38 else 36),249,if detailed then 29 else 42,headline,white,if detailed then 28 else 38)
	Ui.make("UIGradient",label,{Rotation=90,Color=ColorSequence.new(white,tint:Lerp(white,.41))})
	if detailed then
		local line=words(card,"Detalle",164,center-9,249,21,note,white,17)
		if utf8.len(note)>32 then
			line.TextWrapped=true
			line.Size=D(247,32)
			line.Position=D(164,center-11)
			label.Size=D(247,26)
		end
	end
	local lineY=center+(if detailed then (if utf8.len(note)>32 then 22 else 13) else 9)
	local width=if detailed then 19 else 23
	local name=words(card,"Rareza",164+width*rarity+9,lineY,246-width*rarity-6,if detailed then 19 else 26,tier.name,tint,if detailed then 18 else 22)
	local stars={}
	for i=1,rarity do
		local star=Ui.icon(card,"star",{Name="Estrella"..i,Position=D(164+(i-.5)*width,lineY+width*.52),AnchorPoint=mid,Size=D(width,width),ZIndex=6})
		if star and not reduced then table.insert(stars,Ui.make("UIScale",star,{Scale=.001})) end
	end
	local line=rect(card,"Tiempo",165,center+39,229,3,night,4,3)
	local duration=HOLD[rarity] * (if #queue>2 then .78 else 1)
	local fill=rect(line,"Progreso",0,0,229,3,tier.color:Lerp(white,.19),5,3)
	if not reduced then
		card.Position=D(WIDTH/2,HEIGHT/2+14)
		tween(card,.235,{Position=D(WIDTH/2,HEIGHT/2)},Enum.EasingStyle.Quart)
		tween(scale,.24,{Scale=1},Enum.EasingStyle.Back)
		icon.Rotation=-19
		tween(icon,.34,{Rotation=0},Enum.EasingStyle.Back)
		tween(pop,.35,{Scale=1},Enum.EasingStyle.Back)
		for i,sc in stars do
			task.delay(.11+i*.057,function()
				if sc.Parent then tween(sc,.16,{Scale=1},Enum.EasingStyle.Back) end
			end)
		end
		glint(card,56,center-37,white,28,12,.18)
		glint(card,129,center+22,tint,23,-12,.34)
		if rarity>=3 then
			glint(card,454,center-3,tint,33,0,.25)
			glint(card,103,center-47,gold,27,24,.57)
		end
		if rarity>=4 and typeof(info.position)=="Vector3" then beam(info.position,tier.color,rarity) end
		if rarity>=4 and not compact then
			for i=1,rarity+2 do
				local turn=i*math.pi*2/(rarity+2)
				glint(card,88+math.cos(turn)*72,center+math.sin(turn)*62,if i%2==0 then gold else tint,12+i*1.35,turn*10,.07+i*.05)
			end
		end
	else
		line.Visible=false
	end
	sound(info)
	local elapsed=0
	local away=0
	while elapsed<duration and away<36 and card.Parent do
		local dt=task.wait(1/28)
		if gui.Enabled then
			elapsed+=dt
			if not reduced then fill.Size=S(math.max(0,1-elapsed/duration),1) end
		else
			away+=dt
		end
	end
	if not reduced and gui.Enabled then
		tween(card,.155,{Position=D(WIDTH/2,HEIGHT/2+15)})
		tween(scale,.15,{Scale=.001},Enum.EasingStyle.Quad,Enum.EasingDirection.In).Completed:Wait()
	end
	card:Destroy()
end

local function run()
	if busy then
		return
	end
	busy = true
	player:SetAttribute("DescubrimientoHUD", true)
	while #queue > 0 do
		-- La tarjeta sale en el mismo sitio que el bocadillo de Bujía: espera a que acabe de hablar.
		local since = os.clock()
		while (player:GetAttribute("BujiaHabla") or not gui.Enabled) and os.clock() - since < 20 do
			task.wait(0.1)
		end
		local ok, err = pcall(show, table.remove(queue, 1))
		if not ok then
			warn("[Reveal]", err)
			for _, child in gui.Holder:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
		end
	end
	busy = false
	player:SetAttribute("DescubrimientoHUD", nil)
end

-- Si se llena la cola, se cae la menos rara.
local function push(info)
	if type(info) ~= "table" then
		return
	end
	-- Un premio idéntico ya pendiente mantiene un solo espacio en la cola.
	for _,entry in queue do
		if info.kind=="ore" and entry.ore==info.ore and entry.kind==info.kind and info.title==entry.title then return end
	end
	table.insert(queue, info)
	if #queue > MAX_QUEUE then
		local lowest = 1
		for i, other in queue do
			if (other.rarity or 1) < (queue[lowest].rarity or 1) then
				lowest = i
			end
		end
		table.remove(queue, lowest)
	end
	task.spawn(run)
end

function RevealController.start()
	gui = Ui.make("ScreenGui", nil, { Name = "Revelacion", ResetOnSpawn = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local holder = Ui.make("Frame", gui, {
		Name = "Holder", Size = UDim2.fromOffset(WIDTH, HEIGHT), AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1), BackgroundTransparency = 1, Active = false,
	})
	local scale = Ui.make("UIScale", holder, {})
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	local function place()
		local view = gui.AbsoluteSize
		local m = Hotbar.metrics(view.X, view.Y)
		compact = m.compact
		scale.Scale = math.min(if compact then .79 else 1, math.max(1,m.prizeWidth-6)/WIDTH, math.max(1,view.Y)*.30/HEIGHT)
		holder.Position = UDim2.new(.5,0,1,-m.prizes+math.round(6*scale.Scale))
	end
	local function visibility()
		gui.Enabled = not player:GetAttribute("VentanaCentro")
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(visibility)
	visibility()
	place()
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Reveal").OnClientEvent:Connect(push)
end

return RevealController
