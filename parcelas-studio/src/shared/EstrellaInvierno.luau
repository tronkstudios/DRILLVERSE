-- Fiesta de la espiral. Piezas compartidas sin subir mallas ni texturas.
local Tallado=require(script.Parent.Talla)
local Config=require(script.Parent.Config.Navidad)
local V,C,A,R=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local sin,cos,pi=math.sin,math.cos,math.pi
local Ice=R(237,249,255)
local Gold,DarkGold,Sun=R(255,191,34),R(197,100,14),R(255,242,158)
local Wine,Red,Navy=R(168,25,48),R(243,44,65),R(42,43,82)
local leaf={R(11,83,91),R(17,134,103),R(21,167,119),R(28,186,121)}
local gems={R(54,218,248),R(251,51,87),R(176,85,255),R(255,166,35)}
local M={}
local function group(name)
	local model=Instance.new("Model")
	model.Name=name
	return model
end
local function shape(m,name,kind,cf,w,h,d,c,lit)
	return Tallado.shape(m,name,kind,V(w,h,d),cf,c,if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
end
local function disk(m,cf,w,h,d,c,solid)
	local p=shape(m,"Escalón","Rueda",cf*A(0,0,pi/2),h,w,d,c)
	if solid then p.CanCollide=true p.CanQuery=true end
	return p
end
local function bar(m,a,b,width,h,color,up,lit)
	local diff=b-a
	if diff.Magnitude<.001 then return end
	local cf=CFrame.lookAt((b+a)/2,b,up or Vector3.yAxis)
	return shape(m,"Guirnalda","Bisel",cf,width,h,diff.Magnitude+.032,color,lit)
end
local function bulb(m,cf,d,index)
	local p=shape(m,"Luciérnaga","Bola",cf,d,d,d,if index then Config.LIGHTS[1+index%#Config.LIGHTS] else Sun,true)
	if index then
		p:SetAttribute("Luz",index%#Config.LIGHTS)
		p:AddTag("LuzNavidad")
	end
	return p
end
-- Cada punta se compone de dos caras de oro con un canto en relieve.
local function star(m,cf,r)
	for i=0,4 do
		local turn=cf*A(0,0,i*pi*.4)
		local h=r*(1-.425*cos(pi*.2))
		local w=r*.425*sin(pi*.2)
		for _,s in {-1,1} do
			local p=Instance.new("WedgePart")
			p.Name="Punta de estrella"
			p.Size=V(r*.178,h,w)
			p.CFrame=turn*C(s*w*.5,r-h*.5,0)*A(0,-s*pi/2,0)
			p.Color=if s<0 then Gold else R(255,224,79)
			p.Anchored=true
			p.CanCollide,p.CanTouch,p.CanQuery,p.CastShadow=false,false,false,false
			p.Material=Enum.Material.SmoothPlastic
			p.Parent=m
		end
		shape(m,"Reflejo","Cristal",turn*C(0,r*.5,-r*.093),r*.062,r*.82,r*.06,Sun,true)
	end
	shape(m,"Estrella","Sello",cf,r*.878,r*.874,r*.32,Gold)
	local c=shape(m,"Estrella","Diamante",cf*C(0,0,-r*.21),r*.51,r*.53,r*.35,Sun,true)
	shape(m,"Estrella","Diamante",cf*C(0,0,r*.21),r*.51,r*.53,r*.35,Sun,true)
	return c
end
local function bow(m,cf,k,color)
	for _,s in {-1,1} do
		shape(m,"Lazo","Suave",cf*C(s*.435*k,0,0)*A(0,0,s*.164),.86*k,.64*k,.46*k,color)
		shape(m,"Seda","Visor",cf*C(s*.402*k,.02*k,-.236*k)*A(0,0,s*.126),.51*k,.23*k,.038*k,color:Lerp(Wine,.62))
		shape(m,"Cinta","Bisel",cf*C(s*.28*k,-.49*k,.02*k)*A(0,0,s*.45),.34*k,1.08*k,.16*k,color)
	end
	shape(m,"Nudo","Suave",cf*C(0,0,-.17*k),.52*k,.52*k,.42*k,color:Lerp(Ice,.15))
end
local function present(m,cf,s,tint,ribbon)
	shape(m,"Regalo","Bisel",cf*C(0,.41*s,0),s,.82*s,s,tint)
	shape(m,"Tapa","Bisel",cf*C(0,.78*s,0),1.08*s,.24*s,1.08*s,tint:Lerp(Ice,.12))
	for j=0,1 do
		shape(m,"Lazo","Bisel",cf*C(0,.47*s,0)*A(0,j*pi*.5,0),.146*s,.92*s,1.09*s,ribbon)
	end
	bow(m,cf*C(0,1.04*s,-.035*s)*A(-.23,-.27,0),s*.36,ribbon)
end
local function pendant(m,cf,k,color)
	disk(m,cf*C(0,.71*k,0),.59*k,.27*k,.62*k,Gold)
	shape(m,"Joya","Diamante",cf,1.12*k,1.46*k,1.12*k,color)
	shape(m,"Brillo","Cristal",cf*C(-.19*k,.15*k,-.44*k),.12*k,.52*k,.109*k,color:Lerp(Ice,.68),true)
end
local function ribbon(m,cf,y1,y2,r1,r2,turns,start,n,width,lights)
	local prev
	for k=0,n do
		local v=k/n
		local a=start+turns*2*pi*v
		local r=r1+(r2-r1)*v
		local pos=cf*A(0,a,0)*C(0,y1+(y2-y1)*v,-r)
		local p=pos.Position
		if prev then
			bar(m,prev,p,width*.4,width,Gold)
			if width>.5 then
				local back=V(0,width*.45,0)
				bar(m,prev-back,p-back,width*.49,.14,DarkGold)
			end
		end
		if lights and k%2==0 then bulb(m,pos*C(0,.12*width,-width*.26),width*.46) end
		prev=p
	end
end
local function fir(m,cf,k,n,festive)
	-- La curva que envuelve las ramas también guía la cinta de luz.
	local function radius(y) return (42-y)*.532+.68 end
	for j=0,n-1 do
		local t=j/(n-1)
		local y=10+25.35*t
		local r=radius(y)
		local branches=if festive then math.round(14-6*t) else 7
		local height=if j==n-1 then 7.68 else 15.8-t*5
		local color=leaf[2+(j%3)]
		local base=cf*C(0,y*k,0)*A(0,t*3.59,0)
		shape(m,"Abeto","Broca",base*C(0,k*(height*.5-.51),0),r*1.94*k,height*k,r*1.94*k,color)
		for a=1,branches do
			local frame=base*A(0,2*pi*a/branches,0)
			local width=(2*pi*r/branches)*1.24
			local tip=frame*C(0,(.72+(a%2)*.24)*k,-r*.736*k)*A(.262,0,0)
			shape(m,"Rama","Domo",tip,width*k,(2.09+r*.134)*k,r*.498*k,leaf[1+(a+j)%3])
			if a%3~=2 or j==n-1 then
				shape(m,"Nieve","Domo",tip*C(0,(1.08+r*.045)*k,-r*.021*k),width*(.69+(a%4)*.07)*k,(1.29+r*.025)*k,r*.453*k,Ice)
			end
			if festive then
				if (a+j)%2==1 then
					pendant(m,frame*C(0,.27,-r+.06),1.27-t*.41,gems[(a+j*2)%4+1])
				else
					bulb(m,frame*C(0,.74,-r+.12),.724-t*.24,j+a)
				end
			end
		end
	end
	shape(m,"Cima nevada","Broca",cf*C(0,40.31*k,0),3.64*k,4.52*k,3.64*k,Ice)
	if festive then
		ribbon(m,cf,10.64,41.4,radius(10.64)+.25,radius(41.4)+.26,3.04,.05,114,1.05,true)
	end
end
function M.tree(parent,at)
	local m=group("GranAbeto")
	m.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
	local cf=C(at)
	disk(m,cf*C(0,.41,0),39,.82,39,Navy,true)
	disk(m,cf*C(0,.87,0),38.68,.22,38.68,Gold,true)
	disk(m,cf*C(0,1.09,0),37.08,.38,37.08,Ice,true)
	disk(m,cf*C(0,1.52,0),33,.67,33,R(101,108,151),true)
	disk(m,cf*C(0,1.92,0),32.76,.29,32.76,Ice,true)
	disk(m,cf*C(0,7.88,0),7.58,12.58,7.58,R(121,60,37),true)
	for i=0,9 do
		local turn=cf*A(0,.2*pi*i,0)
		shape(m,"Corteza","Bisel",turn*C(0,6.52,-3.56),1.33,9.3,.68,R(147,82,47))
		shape(m,"Raíz","Roca",turn*C(0,2.77,-4.05)*A(.26,0,0),2.65,2.08,3.95,R(110,49,26))
	end
	ribbon(m,cf,3.27,10.32,4.19,4.18,1.46,0,46,.37,true)
	fir(m,cf,1,6,true)
	local crown=group("Estrella")
	local core=star(crown,cf*C(0,45.10,0)*A(0,pi,0),4.91)
	local lg=Instance.new("PointLight")
	lg.Range,lg.Brightness,lg.Color,lg.Shadows=22,1.2,Gold,false
	lg.Parent=core
	crown.Parent=m
	for i=0,2 do
		local base=cf*A(0,pi+i*pi*2/3,0)
		for j=-1,1 do
			local t=base*A(0,.175*j,0)*C(0,1.24,-17.85)*A(0,.22*j,0)
			present(m,t,if j==0 then 2.64 else 2.07,gems[1+(j+i+1)%4],if j==1 then Ice else Gold)
		end
	end
	m.Parent=parent
	return m,50
end
function M.street(parent,at)
	local m=group("Festival")
	local cf=C(at)
	-- Farolas originales de la plaza en X ±16. Los enganches y colisiones siguen intactos.
	for _,s in {-1,1} do
		local base=cf*C(s*16,0,42)*A(0,pi,0)
		disk(m,base*C(0,1.53,0),2.03,1.12,2.03,Gold)
		disk(m,base*C(0,6.31,0),1.48,8.6,1.48,Navy)
		ribbon(m,base,1.84,8.45,.812,.818,1.89,0,30,.325,false)
		disk(m,base*C(0,9.73,0),2.42,.65,2.42,Gold)
		shape(m,"Fanal","Cristal",base*C(0,11.43,0),2.44,3.35,2.44,R(181,86,255))
		shape(m,"Destello","Cristal",base*C(-.41,11.56,-.96),.25,1.18,.27,Ice,true)
		bow(m,base*C(0,8.22,-.92),1.79,Red)
		local last
		for i=0,14 do
			local f=i/14
			local cap=base*C(-s*12.32*f,9.13-2.57*sin(pi*f),f*3.26)
			if last then bar(m,last,cap.Position,.115,.135,DarkGold) end
			if i%2==1 then bulb(m,cap*C(0,-.17,0),.48) end
			last=cap.Position
		end
		-- Pequeños abetos al margen del paso, enmarcando las entradas.
		local spot=base*C(-s*5.15,0,-1.63)
		disk(m,spot*C(0,.4,0),1.12,.97,1.12,R(131,60,29))
		fir(m,spot*C(0,-1.64,0),.226,4,false)
		star(m,spot*C(0,8.41,0),1.07)
		shape(m,"Ventisquero","Domo",spot*C(0,.22,0),8.36,.71,6.36,Ice)
		present(m,spot*C(-2.0,.41,-2.16),1.95,Red,Gold)
		present(m,spot*C(1.02,.37,-2.19)*A(0,.42,0),1.47,R(97,74,198),Ice)
		local post=base*C(-s*12.32,0,3.26)
		disk(m,post*C(0,4.6,0),.48,9.1,.48,Navy)
		disk(m,post*C(0,9.16,0),1.16,.41,1.16,Gold)
		shape(m,"Fanal","Cristal",post*C(0,10.03,0),1.25,1.67,1.25,R(90,224,255))
	end
	m.Parent=parent
	return m
end
return M
