-- El inventario comparte tarjetas y acciones entre las vistas grande y pequeña.
-- En horizontal solo se desplaza la lista o su ficha. En vertical la tarjeta abre
-- la ficha a ancho completo y las pestañas principales se quedan en su sitio.
local Ui=require(script.Parent.Ui)
local Kit=require(script.Parent.UiKit)
local colors=Ui.COLORS
local size,at=UDim2.fromOffset,UDim2.new
return function(gui,window,pages,dots,footer,treasure,setTab,bagBar)
	window.ownCompact=true
	local frame=window.frame
	local zoom=frame:FindFirstChildOfClass("UIScale")
	local close=frame:FindFirstChild("Cerrar")
	local compact,single,drillIn=false,false,false
	local names={"Taladros","Robots","Mochila"}
	local tabs,desktops={},{}
	local function remember(f)
		if f and not desktops[f] then desktops[f]={f.Size,f.Position} end
	end
	remember(close)
	remember(footer)
	remember(treasure)
	-- «MÁS SITIO»: en la cabecera junto a la barra; en móvil no hay cabecera y baja al pie de la mochila.
	local grow=window.header:FindFirstChild("Ampliar")
	local growHome=grow and grow.Parent
	remember(grow)
	local caption=footer:FindFirstChild("Rotulo")
	local function balance(p)
		if compact then
			p.content.Size=if single or not p.detail.box.Visible then UDim2.fromScale(1,1) else at(1,-279,1,0)
		end
	end
	local function back()
		drillIn=false
		for _,p in pages do
			balance(p)
			p.content.Visible=true
			p.reader.Visible=compact and not single and p.detail.box.Visible
			p.back.frame.Visible=false
		end
	end
	for i,p in pages do
		local index=i
		tabs[i]=Kit.button(frame,{Name="Ver"..names[i],Visible=false,SelectionOrder=i,ZIndex=5},names[i],colors.blue,nil,function()
			setTab(index)
		end)
		local content=Kit.new("Frame",{Name="Lista",Size=UDim2.fromScale(1,1),BackgroundTransparency=1},p.frame)
		p.content=content
		for _,f in p.frame:GetChildren() do
			if f:IsA("GuiObject") and f~=p.detail.box and f~=content then
				remember(f)
				f.Parent=content
			end
		end
		remember(p.frame)
		remember(p.detail.box)
		local reader=Kit.new("ScrollingFrame",{Name="Detalle",BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=6,
			VerticalScrollBarInset=Enum.ScrollBarInset.ScrollBar,ScrollingDirection=Enum.ScrollingDirection.Y,Visible=false,
			CanvasSize=UDim2.new(0,0,0,478),Selectable=false},p.frame)
		p.reader=reader
		p.back=Kit.button(p.frame,{Name="Volver",Visible=false,Size=UDim2.new(1,0,0,44),Position=UDim2.new(0,0,1,-44)},"Volver a la lista",colors.blue,nil,back)
		p.inspect=function()
			reader.CanvasPosition=Vector2.zero
			if not compact or not single or not p.detail.box.Visible then return end
			drillIn=true
			content.Visible=false
			reader.Visible=true
			p.back.frame.Visible=true
		end
		p.detail.box:GetPropertyChangedSignal("Visible"):Connect(function()
			balance(p)
			if single and drillIn and not p.detail.box.Visible then back() end
			if not single then reader.Visible=compact and p.detail.box.Visible end
		end)
	end
	local function sync()
		for i,p in pages do
			tabs[i].frame.BackgroundColor3=if p.frame.Visible then colors.blue else colors.row
		end
		local label=bagBar:FindFirstChildWhichIsA("TextLabel",true)
		if label then tabs[3].setText(if label.Text~="" then "Mochila "..label.Text else "Mochila") end
	end
	local weight=bagBar:FindFirstChildWhichIsA("TextLabel",true)
	if weight then weight:GetPropertyChangedSignal("Text"):Connect(sync) end
	local function layout()
		local a=Ui.available(gui)
		if a.X<145 or a.Y<140 then return end
		compact=a.X<1020 or a.Y<590
		single=compact and a.X<608
		for i,d in dots do
			d.Parent.Visible=not compact
			tabs[i].frame.Visible=compact
		end
		window.header.Visible=not compact
		local w,h=math.min(952,a.X-18),math.min(584,a.Y-18)
		local scale=if compact then 1 else Ui.fitScale(gui,976,566,12,1.15)
		zoom:SetAttribute("Fija",scale)
		zoom:SetAttribute("Base",scale)
		zoom.Scale=scale
		frame.Position=if compact then UDim2.fromScale(.5,.5) else UDim2.new(.5,math.floor(40*scale),.5,2)
		frame.Size=if compact then size(w,h) else size(880,540)
		for f,d in desktops do
			f.Size,f.Position=d[1],d[2]
		end
		if compact then
			close.Size=size(44,44) close.Position=at(1,-8,0,8)
			local tabW=math.floor((w-78)/3)
			for i,t in tabs do t.frame.Size=size(tabW,44) t.frame.Position=size(8+(i-1)*(tabW+5),8) end
			Kit.even({tabs[1],tabs[2]},24)
		end
		for i,p in pages do
			local grid=p.grid:FindFirstChildWhichIsA("UIGridLayout")
			local width=w-20
			local left=if single then width else width-279
			local r=p.reader
			local chips=p.content:FindFirstChild("Filtros")
			if chips then
				local count=if i==2 then 4 else 3
				for _,chip in chips:GetChildren() do
					if chip:IsA("TextButton") then
						-- El texto va dentro (UiKit.chips) y se ajusta solo al ancho.
						chip.Size=if compact then at(1/count,-7,1,0) else at(0,chip:GetAttribute("Ancho") or 110,1,0)
					end
				end
			end
			if compact then
				p.frame.Size=at(1,-20,1,-72) p.frame.Position=size(10,62)
				p.content.Size=size(left,h-72)
				if chips then chips.Size=at(1,0,0,44) chips.Position=size(0,0) end
				local caption=p.content:FindFirstChild("Orden")
				if caption then caption.Size=at(1,-10,0,23) end
				local offset=if i==1 then 28 else 51
				local spare=if i==3 then 50 else 0
				p.grid.Position=size(0,offset)
				p.grid.Size=at(1,0,1,-offset-spare)
				local n=math.max(1,math.floor((left-6)/128))
				local cell=math.floor((left-18-(n-1)*10)/n)
				grid.CellSize=size(cell,math.clamp(h-72-offset-spare-10,116,150))
				p.empty.Position=size(5,offset+4)
				p.empty.Size=at(1,-10,1,-offset-spare-8)
				r.Position=if single then size(0,0) else at(1,-270,0,0)
				r.Size=if single then at(1,0,1,-50) else at(0,270,1,0)
				p.detail.box.Parent=r
				p.detail.box.Size=at(1,-4,0,476)
				p.detail.box.Position=size(0,0)
			else
				p.content.Size=UDim2.fromScale(1,1)
				p.detail.box.Parent=p.frame
				grid.CellSize=size(136,150)
			end
		end
		if caption then caption.Text=if compact then "Vale" else "Tu mochila vale" end
		if grow then grow.Parent=if compact then footer.Parent else growHome end
		if compact then
			-- Lo que vale, más sitio y tesoros, a partes iguales.
			local third=math.floor(((if single then w-20 else w-20-279)-12)/3)
			footer.Size=size(third,44)
			footer.Position=at(0,0,1,-44)
			if grow then
				grow.Size=size(third,44)
				grow.Position=at(0,third+6,1,-44)
			end
			treasure.Size=size(third,44)
			treasure.Position=at(1,-third,1,-44)
		end
		back()
		sync()
	end
	Ui.onResize(gui,layout)
	layout()
	return function()
		back()
		sync()
	end
end
