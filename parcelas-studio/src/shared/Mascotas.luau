-- Despiece de las tres láminas de Drillverse. Los perfiles, alturas, herramientas
-- y expresiones son los mismos en la mina, la geoda, la colección y el taller.
local Parts=require(script.Parent.RobotParts)
local Kinds=require(script.Parent.RobotKinds)
local Models=require(script.Parent.Models)
local Mascotas={}
local C,A,rad,rgb=CFrame.new,CFrame.Angles,math.rad,Color3.fromRGB
local J=Parts.J
local ink,navy,white,gray,alu=rgb(15,18,40),rgb(38,40,67),rgb(255,244,238),rgb(87,86,118),rgb(183,185,211)
local gold,lemon,orange,flame=rgb(255,174,16),rgb(255,222,42),rgb(255,108,14),rgb(244,64,15)
local aqua,sky,ocean,ice=rgb(18,225,249),rgb(62,183,250),rgb(18,80,201),rgb(169,255,255)
local wood,coffee,sand,pink=rgb(157,82,43),rgb(96,46,41),rgb(230,156,111),rgb(255,75,140)
local rose,leaf,coral=rgb(255,84,143),rgb(117,198,62),rgb(248,56,71)
local dirs={-1,1}
local function R(x,y,z) return A(rad(x),rad(y),rad(z)) end
local function part(style,x,y,z,w,h,d,color,r,name,material)
	local p=Parts.piece(C(x,y,z)*(r or CFrame.identity),w,h,d,color,material,style)
	p.Name=name or style
	p.CanQuery=false
	p.CastShadow=w*h*d>.17 and material~="N"
	return p
end
local function box(...) return part("Bisel",...) end
local function soft(...) return part("Suave",...) end
local function crystal(x,y,z,w,h,r,c)
	local p=part("Cristal",x,y,z,w,h,w*.85,c or aqua,r,"Cristal")
	p.Reflectance=.1
	return p
end
local function gem(x,y,z,s,c)
	part("Sello",x,y,z,s*1.17,s*1.06,s*.34,navy)
	part("Diamante",x,y,z-s*.18,s,s,s*.48,c or aqua,nil,"Gema")
	part("Diamante",x-.06*s,y+.04*s,z-.40*s,s*.42,s*.46,.055,ice,nil,"Brillo","N")
end
local function roll(x,y,z,d,t,color,rot,kind)
	return part("Rueda",x,y,z,t,d,d,color,rot,nil,kind)
end
local function button(x,y,z,d,t,col,mat,rollAngle)
	return roll(x,y,z,d,t,col,R(0,90,rollAngle or 0),mat)
end
local function eyes(y,z,w,h,color,expression)
	part("Visor",0,y,z,w,h,.22,ink,nil,"Pantalla")
	for _,s in dirs do
		local x=s*w*.234
		local open
		if expression=="firme" then
			open=part("Bisel",x,y+.03,z-.118,w*.218,h*.315,.076,color,R(0,0,s*21),"Eye","N")
		elseif expression=="faro" then
			open=part("Sello",x,y+.02,z-.122,h*.41,h*.46,.076,color,nil,"Eye","N")
		else
			open=part("Sonrisa",x,y+.052,z-.124,w*.188,h*.328,.073,color,nil,"Eye","N")
			for i=0,1 do
				soft(x+s*(w*.073+i*.064),y-h*.155,z-.123,.046,.09,.04,if color==lemon then orange else color,R(0,0,-18),"Mejilla","N")
			end
		end
		local happy=part("Sonrisa",x,y+.04,z-.125,w*.24,h*.40,.08,color,nil,"EyeHappy","N")
		happy.Transparency=1
	end
	if expression==nil then
		part("Sonrisa",0,y-.205*h,z-.119,w*.137,h*.158,.067,color,R(0,0,180),"Boca","N")
	end
end
local function suspension(s,x,y,z,w,h)
	J(if s>0 then "LegR" else "LegL",s*x,y,z,function()
		soft(s*x,y-h*.33,z,w*.73,h*.88,w*.74,navy)
		box(s*x,y-h*.61,z,w*1.08,h*.4,w*.91,gold)
		soft(s*x,y-h*.817,z-.125,w*1.26,h*.39,w*1.59,navy)
		box(s*x,y-h*.822,z-w*.738,w*.89,h*.255,w*.467,gold)
	end)
end
local function tracks(x,y,r,z,tint)
	for _,s in dirs do
		local w=r*1.12
		soft(x*s,y,z,w,r*1.83,r*3.86,ink)
		for _,i in dirs do
			local zz=z+i*r*1.07
			J("Wheel",x*s,y,zz,function()
				roll(x*s,y,zz,r*2,w*1.06,navy)
				roll((x+w*.49)*s,y,zz,r*1.49,w*.18,gray)
				roll((x+w*.595)*s,y,zz,r*1.095,w*.17,tint,nil,"N")
				roll((x+w*.68)*s,y,zz,r*.64,w*.12,ink)
			end):SetAttribute("Radius",r)
			for _,k in {-1,0,1} do
				box(x*s,y+k*r*.594,zz+i*(r*.979-math.abs(k)*r*.187),w*1.045,r*.305,r*.18,gray,R(-i*k*36,0,0))
			end
		end
		box(x*s,y,z,w*1.094,r*1.23,r*.99,gold)
	end
end
local function cap(y,z,w,c,trim)
	part("Domo",0,y+.23,z,w*.9,.76,w*.755,c)
	box(0,y+.30,z-.045,w*.30,.80,w*.79,trim)
	box(0,y+.038,z-.092,w,.185,w*.86,c)
	soft(0,y+.31,z-w*.41,.59,.46,.23,ink)
	box(0,y+.32,z-w*.46,.393,.29,.101,lemon,nil,"Faro","N")
end
local function pack(x,y,z,s)
	soft(x,y,z,.77*s,.91*s,.76*s,coffee)
	box(x,y+.22*s,z,.82*s,.23*s,.79*s,wood)
	part("Sello",x,y,z-.397*s,.25*s,.28*s,.12,gold)
	crystal(x-.1*s,y+.57*s,z,.39*s,.81*s,R(0,0,14))
	crystal(x+.14*s,y+.42*s,z,.31*s,.68*s,R(0,0,-19),sky)
end
local function wings(x,y,z,sign,scale)
	J(if sign>0 then "AlaR" else "AlaL",x*sign,y,z,function()
		for i=0,1 do
			local w=(.59-.12*i)*scale
			local r=R(-18,-10*sign,sign*(-36-i*42))
			local wing=part("Ala",sign*(x+(.51+i*.12)*scale),y+(.72-i*.65)*scale,z+.185,w,(1.94-.5*i)*scale,.24,aqua,r,"Ala")
			wing.Transparency=.09
			wing.Reflectance=.13
			part("Ala",wing.Position.X,wing.Position.Y+.04,wing.Position.Z-.103,w*.16,(1.56-.30*i)*scale,.066,ice,r,"Nervio","N")
		end
	end)
end
local function goggles(y,z,x,s)
	soft(0,y,z,x*2,.21*s,.17*s,ink)
	for _,i in dirs do
		local xx=i*x
		local rr=R(-15,-i*12,12*i)
		part("Sello",xx,y,z,.72*s,.72*s,.26*s,navy,rr)
		part("Sello",xx,y-.015,z-.12*s,.67*s,.67*s,.17*s,alu,rr)
		part("Sello",xx,y-.035,z-.213*s,.47*s,.47*s,.1*s,ink,rr)
		part("Sello",xx,y-.049,z-.266*s,.38*s,.38*s,.12*s,aqua,rr,"Lente")
		part("Diamante",xx-.05*s,y+.02,z-.334*s,.14*s,.18*s,.06,ice,rr,"Reflejo","N")
	end
end
local function scarf(y,z,w,col)
	soft(0,y,z,w,.3,w*.88,col,nil,"Bufanda")
	soft(-w*.26,y,z-w*.355,.54,.39,.39,col)
	J("Panuelo",-w*.42,y,z+.45,function()
		part("Cinta",-w*.96,y+.22,z+.68,1.53,.61,.163,col,R(-6,29,-17),"Cola")
		box(-w, y+.26,z+.57,.097,.40,.18,white,R(2,29,-13))
	end)
end
local function hat(y,w)
	local mount=box(0,y,0,.2,.2,.2,white,nil,"HatMount")
	mount.Transparency=1
	mount:SetAttribute("HatWidth",w)
end
local function hand(x,y,z,s,colour)
	soft(x,y,z,.66*s,.58*s,.57*s,navy)
	for i=-1,1 do
		box(x+i*s*.189,y-.068*s,z-.26*s,.18*s,.46*s,.25*s,colour,R(-15,0,-14))
	end
	soft(x+.295*s,y+.04*s,z-.15*s,.22*s,.25*s,.39*s,gray)
end
local function drill(x,y,z,s,tone,c,range,vertical)
	local opts={accent=tone,eye=c,body=navy,tool="drill",tier=1}
	local cf=C(x,y,z)
	if vertical then cf*=R(-90,0,0) end
	Kinds.tool(opts,cf,s,range)
	local lamp=cf*C(0,.768*s,.07*s)
	local light=Parts.piece(lamp,s*.40,s*.08,s*.34,aqua,"N","Sello")
	light.Name="BateriaLuz"
end
local function wrist(x,y,z,s,tint,rim)
	roll(x,y+.16*s,z+.68*s,s*.68,s*.57,tint)
	soft(x,y+.05*s,z+.34*s,s*.46,s*.49,s*.73,navy,R(-18,0,0))
	button(x,y,z+.25*s,s*.645,s*.25,rim)
end
local function worker(x,y,reach,tone,fist,scale,z)
	local s=scale or 1
	z=z or -1.08
	for _,dir in dirs do
		J(if dir==1 then "ArmR" else "ArmL",dir*x,y+.25,0,function()
			wrist(x*dir,y,z,s,tone,gold)
			if dir==1 then
				drill(x,y,z,s,orange,aqua,reach)
			elseif fist then fist(-x,y,z) else hand(-x,y,z,s,tone) end
		end)
	end
end

-- Referencia 01. Cabina de mensajero, doble rodaje, casco y bufanda de tela.
local function mini()
	tracks(.86,-1.05,.48,0,aqua)
	J("Body",0,-.55,0,function()
		box(0,-.89,0,1.83,.57,1.53,ocean)
		box(0,-1.08,-.78,1.22,.42,.29,orange)
		box(0,-1.08,-.96,.79,.142,.08,lemon,nil,"Faro","N")
		soft(0,-.39,0,1.72,.91,1.21,ocean)
		box(0,-.39,-.55,.93,.73,.32,gold)
		gem(0,-.40,-.73,.39)
		pack(-1.04,-.35,.61,.96)
		scarf(.025,0,1.81,flame)
		J("Head",0,.44,0,function()
			soft(0,.693,0,2.235,1.228,1.79,white)
			for _,i in dirs do box(i*1.045,.64,-.10,.17,.49,.5,orange) end
			eyes(.675,-.871,1.89,.91,aqua)
			box(0,1.27,0,2.35,.175,1.93,orange)
			soft(0,1.38,0,2.16,.22,1.65,gold)
			for _,i in dirs do box(i*.666,1.46,0,.37,.31,1.70,orange) end
			soft(0,1.47,-.72,.57,.45,.43,ink)
			box(0,1.485,-.942,.39,.246,.089,lemon,nil,"Luz","N")
			hat(1.63,2.15)
		end)
		worker(1.125,-.402,2.7,white,function(x,y,z) hand(x,y,z,.953,gray) end,.90,-.985)
	end)
end

-- Casco con frontal, belfo rosado, incisivos, mochila y dos taladros separados.
local function mole()
	for _,s in dirs do
		J(if s==1 then "LegR" else "LegL",s*.69,-.88,0,function()
			soft(s*.69,-1.232,-.227,.869,.568,1.116,coffee)
			for i=-1,1 do soft(s*.69+i*.217,-1.369,-.738,.214,.286,.337,white,R(15,0,0)) end
		end)
	end
	J("Body",0,-.38,0,function()
		soft(0,-.25,0,2.23,1.74,1.71,coffee)
		soft(0,-.395,-.68,1.31,1.21,.68,wood)
		box(0,-.57,-1.02,.872,.515,.085,alu)
		for _,x in dirs do for _,y in dirs do button(.32*x,-.57+.174*y,-1.073,.076,.058,gray) end end
		pack(-.12,.13,1.05,1.44)
		J("Head",0,.26,0,function()
			soft(0,.653,-.13,2.1,1.33,1.88,coffee)
			eyes(.818,-1.071,1.76,.64,lemon,"faro")
			soft(0,.339,-1.138,1.012,.44,.47,sand)
			soft(0,.48,-1.35,.55,.365,.306,pink)
			for _,s in dirs do
				roll(s*1.004,.886,-.44,.44,.24,coffee)
				roll(s*1.113,.886,-.44,.29,.1,pink)
				box(s*.109,.108,-1.265,.193,.24,.14,white)
			end
			cap(1.306,-.09,2.47,gold,lemon)
			hat(1.944,2.1)
		end)
		for _,s in dirs do
			J(if s==1 then "ArmR" else "ArmL",s*1.04,.01,0,function()
				wrist(1.201*s,-.30,-1.12,1.20,gold,orange)
				drill(1.201*s,-.37,-1.192,1.116,gold,aqua,3.027)
			end)
		end
	end)
end

local function bee()
	J("Body",0,0,0,function()
		soft(0,-.045,.391,2.12,1.92,2.14,ink)
		for i=0,1 do
			button(0,-.105,.51+.632*i,2.07-.286*i,.42,gold)
			soft((1-2*i)*.431,-.948,.072,.296,.495,.391,navy,R(17,0,0))
		end
		for _,s in dirs do
			wings(.809,.473,.78,s,1.259)
			pack(1.17*s,-.243,.137,.906)
		end
		J("Head",0,.106,-.33,function()
			soft(0,.274,-.348,2.132,1.57,1.748,gold)
			eyes(.124,-1.218,1.827,.754,lemon)
			for _,s in dirs do
				roll(s*1.026,.336,-.369,.81,.322,ink)
				roll(s*1.163,.336,-.369,.747,.212,orange)
				roll(s*1.259,.336,-.369,.433,.144,gold)
				box(s*.463,1.163,-.465,.122,.702,.137,navy,R(4,0,-24*s))
				part("Domo",s*.623,1.491,-.488,.392,.399,.41,lemon)
			end
			goggles(.818,-1.041,.409,.93)
			hat(1.15,1.622)
		end)
		J("ArmR",.57,-.461,-.47,function()
			for _,s in dirs do
				soft(s*.532,-.664,-.934,.414,.376,.897,navy,R(-20,-s*31,0))
				soft(s*.338,-.754,-1.203,.322,.295,.355,gold)
			end
			drill(0,-1.138,-1.076,.956,orange,lemon,2.867,true)
		end)
	end)
end

-- Pumpum y el gólem. La cresta y máscara rodean el visor. Al romper la
-- geoda se estiran alternadamente el pistón de la broca y los nudillos.
local function titan(royal)
	local shell=if royal then gold else flame
	local trim=if royal then lemon else orange
	for _,s in dirs do suspension(s,.621,-.57,.087,.871,1.259) end
	J("Body",0,-.21,0,function()
		soft(0,-.093,0,2.426,1.621,1.792,navy)
		soft(0,-.564,-.026,1.743,.877,1.53,shell)
		box(0,-.293,-.825,1.527,.94,.33,shell)
		for _,s in dirs do
			box(s*.798,.167,-.781,.83,.44,.49,gold,R(0,0,s*29))
			button(s*.896,.21,-1.03,.185,.092,alu)
			roll(s*1.01,-.54,0,.62,.21,trim)
			if royal then
				for i=0,3 do crystal(s*(.55+i*.43),1.885-i*.269,.814,.766,2.076,R(-14,0,-s*(14+i*12))) end
			end
		end
		part("Diamante",0,-.283,-1.025,1.489,1.278,.605,gold)
		gem(0,-.182,-1.269,.932)
		J("Head",0,.625,0,function()
			soft(0,1.154,-.172,2.152,1.527,1.707,shell)
			for _,s in dirs do
				roll(s*1.026,1.243,-.233,.825,.44,ink)
				roll(s*1.25,1.243,-.233,.74,.302,gold)
				roll(s*1.41,1.243,-.233,.50,.1,navy)
				roll(s*1.473,1.243,-.233,.321,.064,aqua,nil,"N")
			end
			local trimFace=if royal then gold else rgb(255,209,155)
			part("Visor",0,1.083,-1.035,1.995,.864,.24,trimFace)
			eyes(1.047,-1.148,1.787,.712,aqua,"firme")
			for _,s in dirs do box(s*.453,1.406,-1.219,1.057,.162,.213,trimFace,R(0,0,14*s)) end
			soft(0,.728,-1.311,.867,.422,.422,trimFace)
			if royal then
				for i=-1,1 do crystal(.571*i,1.9-.192*math.abs(i),-.53,.505,1.359,R(-8,0,-i*29),lemon) end
				gem(0,1.884,-.81,.346)
			else
				box(0,.948,-1.407,.46,.206,.28,sand)
				for _,s in dirs do box(s*.112,.976,-1.541,.099,.085,.064,coffee,R(0,0,s*24)) end
				for i=-1,1 do crystal(i*.503,2.038-.142*math.abs(i),-.004,.522,1.173,R(-18,0,-i*24)) end
				part("Ala",0,1.727,-.861,.527,.835,.56,orange,R(-16,0,0))
			end
			hat(2.346,2.04)
		end)
		for _,s in dirs do
			local x=s*1.72
			J(if s>0 then "ArmR" else "ArmL",s*1.396,.259,0,function()
				roll(s*1.46,.192,.044,1.091,.94,navy)
				soft(x,.503,0,1.21,.651,1.337,gold)
				button(x,.016,-.664,.907,1.074,gray)
				roll(x*1.183,.162,-.477,.535,.431,trim)
				if s>0 then
					button(x,.059,-1.153,1.412,.796,trim)
					button(x,.059,-1.496,1.266,.343,ink)
					button(x,.059,-1.691,1.171,.147,aqua,"N")
					drill(x,-.684,-1.479,1.55,trim,aqua,4.087)
				else
					soft(x,-.26,-1.146,1.46,1.36,1.461,shell)
					box(x,-.051,-1.539,1.49,.586,.943,gold,R(0,0,-13))
					for _,k in dirs do button(x+.503*k,-.05-.116*k,-2.015,.184,.089,alu) end
					hand(x,-.586,-1.893,2.075,alu)
				end
			end)
		end
	end)
end

-- Lámina 02. La versión con martillo sustituye la segunda pinza por un mazo.
local function crab(hammer)
	for _,s in dirs do
		J(if s>0 then "LegR" else "LegL",s*.99,-.38,0,function()
			for i=-1,1 do
				local x=(1.376-.17*math.abs(i))*s
				soft(x,-.335,i*.685,.89,.41,.42,navy,R(0,i*-19*s,-s*28))
				box(x+.354*s,-.578,i*.804,.36,.67,.429,coral,R(-i*19,0,s*21))
				part("Ala",x+.37*s,-.931,i*.87,.297,.641,.281,gold,R(-i*19,0,-s*11))
			end
		end)
	end
	J("Body",0,-.17,0,function()
		soft(0,-.114,0,2.526,1.203,1.991,navy)
		part("Domo",0,.283,.125,2.881,1.136,2.145,coral)
		part("Domo",0,.165,.034,2.96,.322,2.235,gold)
		for i=-1,1 do crystal(.479*i,.929-math.abs(i)*.143,.72,.426,1.212,R(-16,0,-i*29),if hammer then aqua else rose) end
		gem(0,-.435,-.988,.458)
		J("Head",0,.112,-.413,function()
			part("Visor",0,.158,-.933,1.88,.979,.41,if hammer then white else gold)
			eyes(.151,-1.074,1.68,.74,lemon)
			for _,s in dirs do
				box(s*.484,1.024,-.337,.189,.926,.179,navy,R(9,0,-s*24))
				button(s*.654,1.479,-.524,.664,.43,coral)
				button(s*.654,1.479,-.743,.527,.142,alu)
				button(s*.654,1.479,-.812,.429,.136,ink)
				part("Sonrisa",s*.654,1.483,-.89,.286,.179,.063,lemon,nil,"Periscopio","N")
			end
			hat(1.775,1.924)
		end)
		worker(1.491,-.016,2.94,coral,function(x,y,z)
			hand(x,y,z,1.04,coral)
			if hammer then
				box(x-.133,.236,z-.17,.177,1.844,.164,navy,R(0,0,15))
				roll(x-.357,1.135,z-.17,.845,1.143,gray,R(0,0,15))
				for _,s in dirs do roll(x-.357+.407*s,1.135+.11*s,z-.17,.934,.174,gold,R(0,0,15)) end
			else
				for _,s in dirs do
					soft(x+.183*s,y-.11,z-.526,.442,.58,.916,coral,R(-14,17*s,0))
					part("Ala",x+.144*s,y-.203,z-1.026,.294,.614,.479,gold,R(-89,20*s,0))
				end
			end
		end,1.025,-1.049)
	end)
end
local function shroom()
	for _,s in dirs do suspension(s,.445,-.581,0,.678,1.089) end
	J("Body",0,-.321,0,function()
		soft(0,-.236,.05,1.48,1.397,1.267,wood)
		box(0,-.49,0,1.507,.27,1.278,coffee)
		part("Sello",0,-.498,-.663,.392,.253,.149,gold)
		for i=0,8 do
			local a=i*math.pi*2/9
			part("Ala",math.sin(a)*.657,.23,-math.cos(a)*.692,.475,.972,.226,if i%3==0 then rose else leaf,A(.65,-a,0))
		end
		gem(0,.202,-.878,.34)
		J("Head",0,.535,0,function()
			soft(0,.831,-.057,1.786,1.079,1.613,white)
			eyes(.775,-.827,1.503,.69,aqua)
			for _,s in dirs do
				roll(s*.876,.836,-.131,.571,.27,gold)
				roll(s*1.019,.836,-.131,.35,.08,aqua,nil,"N")
			end
			part("Domo",0,1.712,.026,3.396,1.411,3.19,rose)
			part("Domo",0,1.192,.026,3.074,.34,2.948,sand)
			for i=0,6 do
				local a=i*math.pi*2/7
				part("Rueda",math.sin(a)*1.504,1.866,-math.cos(a)*1.437,.25,.5,.5,aqua,A(0,-a,0)*R(0,62,35))
			end
			for i=1,3 do crystal(-.582-i*.185,2.075-i*.076,.486,.345,.897,R(0,0,i*17)) end
			hat(2.436,2.912)
		end)
		pack(-.656,-.185,.703,.884)
		worker(1.022,-.379,2.653,white,function(x,y,z) hand(x,y,z,1.067,leaf) end,.939,-.977)
	end)
end
local function excavator()
	tracks(1.005,-1.025,.523,0,aqua)
	J("Body",0,-.56,0,function()
		soft(0,-.489,0,2.524,.808,2.147,gold)
		box(0,-.871,-1.037,1.483,.431,.273,orange)
		for _,s in dirs do box(s*.479,-.86,-1.185,.292,.169,.07,lemon,nil,"Faro","N") end
		for i=0,2 do crystal(-.95+i*.551,.08,.871,.422,1.114,R(-11,0,13-i*22)) end
		J("Head",0,.136,0,function()
			soft(0,.227,-.224,1.966,1.291,1.804,orange)
			eyes(.186,-1.126,1.728,.87,aqua)
			box(0,.784,-.389,2.117,.274,1.769,gold)
			soft(0,1.067,-.581,.519,.536,.571,orange)
			box(0,1.127,-.63,.454,.278,.556,lemon,nil,"Baliza","N")
			hat(1.359,1.83)
		end)
		J("ArmR",1.303,-.161,0,function()
			wrist(1.309,-.193,-1.203,1.096,orange,gold)
			drill(1.309,-.193,-1.203,1.023,gold,aqua,2.94)
		end)
		J("ArmL",-.89,.015,.595,function()
			box(-.93,1.03,.83,.49,2.139,.483,gold,R(3,0,-11))
			roll(-.73,2.084,.751,.618,.71,navy)
			box(-.72,2.35,-.091,.531,.457,1.927,gold,R(19,0,0))
			roll(-.72,2.624,-.918,.518,.659,navy)
			box(-.72,2.291,-1.15,1.11,.825,.524,gray,R(26,0,0))
			for i=-1,1 do box(-.72+i*.372,1.952,-1.426,.202,.19,.497,gold,R(-21,0,0)) end
		end)
	end)
end

-- Núcleo para los ayudantes bípedos de la tercera lámina.
local function mascot(id)
	local capy,croc,ele,peng,rooster,octo=id=="Capibarra",id=="Brocodrilo",id=="Saxofante",id=="Pinguidrino",id=="Bobinon",id=="Pizzapulpo"
	local skin=if capy then wood elseif croc then rgb(81,185,69) elseif ele then rgb(135,148,239) elseif peng then rgb(28,66,133) elseif rooster then white else rgb(162,61,209)
	local light=if capy or octo then lemon else aqua
	if not octo then
		for _,s in dirs do
			suspension(s,.492,-.539,0,.693,1.063)
			if peng then box(.489*s,-1.626,-.12,.311,.106,1.28,ice) end
		end
	else
		for _,s in dirs do
			J(if s==1 then "LegR" else "LegL",s*.512,-.558,0,function()
				for i=-1,1 do
					local x=s*(1.17-.36*math.abs(i))
					soft(x*.794,-.779,i*.716,.623,1.112,.442,skin,R(-i*33,0,46*s))
					soft(x,-1.245,i*.89,.387,.719,.41,skin,R(i*16,0,-11*s))
					button(x,-1.386,i*.89-.191,.168,.069,gold)
				end
			end)
		end
	end
	J("Body",0,-.275,0,function()
		soft(0,-.201,.024,1.84,1.524,1.562,skin)
		soft(0,-.252,-.531,1.336,1.167,.711,if capy then coffee elseif peng or rooster then white else navy)
		if peng then scarf(.206,-.07,1.881,sky)
		elseif octo then
			scarf(.296,-.106,1.896,coral)
			for _,s in dirs do
				box(s*1.032,-.147,.694,1.32,1.709,.157,gold,R(-27,-s*26,-s*17))
				for i=0,2 do button(s*(.971+.294*i),.063-i*.283,.509,.25,.107,coral) end
			end
		elseif rooster then
			for i=0,5 do part("Rueda",-.661,.198+.147*i,.917,.127,1.13,1.13,if i%2==0 then aqua else navy,R(0,0,90),nil,if i%2==0 then "N" else nil) end
			box(-.69,.99,.847,1.255,.148,1.092,gold)
			for _,s in dirs do soft(-.69+.38*s,1.315,.916,.19,.646,.187,gold,R(0,0,-s*23)) end
		elseif capy then
			box(0,-.585,0,1.928,.255,1.589,coffee)
			roll(0,.576,.286,.194,3.784,alu)
			for _,s in dirs do
				roll(s*1.513,.785,.269,1.137,.638,navy)
				roll(s*1.602,.785,.269,1.161,.089,gray)
				roll(s*1.857,.785,.269,.508,.1,aqua)
			end
		elseif croc then
			for i=1,4 do
				soft(-.18*i,-.498+i*.157,.545+i*.48,1.3-i*.171,1.12-i*.161,.988,skin,R(18,9*i,0))
				crystal(-.18*i,.1+i*.086,.545+i*.48,.382,.861,R(28,0,0))
			end
			pack(-.76,.223,.504,1.056)
		else pack(-.939,-.035,.662,1.103) end
		gem(0,-.21,-.896,.424)
		J("Head",0,.496,0,function()
			soft(0,.976,-.076,1.996,1.427,1.716,skin)
			part("Visor",0,if croc then 1.206 else .921,-.898,1.803,.871,.236,if peng or rooster then white else skin)
			eyes(if croc then 1.28 elseif capy then 1.196 else 1.022,-.969,1.676,.667,light,if croc then "firme" else nil)
			if capy then
				soft(0,.68,-1.048,1.361,.828,1.153,sand)
				soft(0,.794,-1.582,.614,.329,.251,coffee)
				for _,s in dirs do
					box(.105*s,.486,-1.553,.192,.28,.189,white)
					soft(.745*s,1.548,.175,.397,.578,.398,coffee)
				end
				part("Domo",0,1.845,0,.804,.656,.862,orange)
				part("Ala",-.206,2.207,0,.229,.534,.223,leaf,R(0,0,58))
			elseif croc then
				cap(1.615,-.026,2.325,gold,lemon)
				soft(0,.584,-1.354,1.686,.532,1.672,skin)
				box(0,.348,-1.356,1.576,.314,1.531,lemon)
				for _,s in dirs do
					box(.534*s,.842,-1.954,.213,.171,.264,leaf)
					for i=0,2 do part("Broca",s*.802,.505,-1.345-.263*i,.13,.243,.166,white,R(180,0,0)) end
					part("Broca",s*.492,.485,-2.152,.184,.314,.181,white,R(180,0,0))
				end
			elseif ele then
				cap(1.593,0,1.914,skin,gold)
				for _,s in dirs do
					part("Sello",s*1.228,1.065,-.145,1.392,1.323,.399,gold,R(0,s*32,0))
					part("Sello",s*1.229,1.065,-.24,1.154,1.113,.418,skin,R(0,s*32,0))
					crystal(1.457*s,1.014,-.522,.412,.764,R(0,0,-s*26))
				end
				for i=0,3 do button(0,.762-.152*i,-1.14-.213*i,.372+i*.058,.374,gold) end
				part("Cono",0,.385,-2.011,.776,.502,.776,gold,R(-142,0,0))
				part("Rueda",0,.547,-2.158,.085,.549,.549,coffee,R(0,0,90)*R(0,-40,0))
			elseif peng or rooster then
				if peng then
					goggles(1.574,-.716,.433,1.07)
					for i=-1,1 do crystal(i*.473,1.699,.323,.582,1.059,R(-18,0,-i*31)) end
				else
					soft(0,1.88,-.221,.408,.976,.876,coral,R(-27,0,0))
					soft(0,1.738,.406,.362,.806,.652,coral,R(-39,0,0))
					soft(0,.49,-1.082,.307,.439,.33,coral)
					for _,s in dirs do roll(s*1.01,1.073,-.03,.575,.324,gold) end
					local visor=part("Domo",0,1.053,-.06,2.283,2.251,2.323,ice)
					visor.Transparency=.88
				end
				part("Diamante",0,.787,-1.133,.561,.34,.631,gold)
			else
				soft(0,1.68,0,1.481,.703,1.198,white)
				for i=-1,1 do soft(.557*i,2.012,.013,.925,.91-.163*math.abs(i),1.136,white) end
				box(0,1.556,0,1.689,.218,1.312,gold)
			end
			hat(2.164,1.832)
		end)
		worker(1.172,-.286,if croc then 3.268 else 2.855,skin,function(x,y,z)
			hand(x,y,z,1.117,skin)
			if octo then
				box(x-.267,y+.569,z,.143,1.222,.171,navy,R(0,0,21))
				button(x-.486,y+1.179,z,.807,.224,gold)
				button(x-.486,y+1.179,z-.118,.222,.17,white)
			end
		end,1.036,if croc then -1.392 else -1.083)
	end)
end
local function toaster()
	J("Body",0,0,0,function()
		soft(0,0,0,2.294,1.946,1.674,white)
		for _,s in dirs do
			roll(1.169*s,.16,0,.685,.273,orange)
			roll(1.292*s,.16,0,.477,.134,gold)
			roll(1.367*s,.16,0,.237,.077,aqua,nil,"N")
			wings(1.011,.026,.562,s,.81)
			for j=0,1 do button(s*.719,-.429-.231*j,-.849,.178,.105,if j==1 then gold else flame) end
		end
		gem(0,-.49,-.861,.455)
		J("Head",0,.315,0,function()
			eyes(.272,-.813,1.902,.894,lemon)
			box(0,.961,0,1.768,.182,.867,ink)
			for _,s in dirs do
				soft(s*.392,1.223,s*.204,.897,1.108,.245,wood,R(0,0,-s*9))
				soft(s*.392,1.223,s*.204-.061,.782,.947,.241,lemon,R(0,0,-s*9))
			end
			hat(1.811,1.99)
		end)
		J("ArmL",-1,-.38,0,function()
			wrist(-1.222,-.655,-.85,.916,ocean,gold)
			hand(-1.222,-.655,-.85,.996,ocean)
		end)
		J("ArmR",.77,-.32,-.38,function()
			soft(.531,-.854,-.963,.483,.514,1.132,ocean,R(-19,-36,0))
			drill(0,-1.08,-.977,1.148,orange,aqua,3.04,true)
		end)
	end)
end

local designs={
	Esporatron={"walker",1.70,2.653,shroom},Cangrebot={"crawler",1.24,2.94,function() crab(false) end},
	Excavadora={"wheeler",1.561,2.94,excavator},
	["@Cangrejillo"]={"crawler",1.24,2.94,function() crab(true) end},
	["@Tostavuela"]={"flyer",4.125,3.04,toaster},
	Minibot={"tracked",1.533,2.70,mini},Abejorro={"flyer",3.9,2.867,bee},
	Topo={"mole",1.515,3.027,mole},MechaDorado={"big",1.857,4.087,function() titan(true) end},
	["@Pumpum"]={"big",1.857,4.087,function() titan(false) end},
}
for _,id in {"Capibarra","Brocodrilo","Saxofante","Pinguidrino","Bobinon","Pizzapulpo"} do
	designs["@"..id]={"walker",if id=="Pinguidrino" then 1.68 else 1.624,if id=="Brocodrilo" then 3.268 else 2.855,function() mascot(id) end}
end
Mascotas.designs=designs
function Mascotas.build(m,id,rank)
	local spec=designs[id]
	J("Base",0,0,0,spec[4])
	m:SetAttribute("Alcance",spec[3])
	m:SetAttribute("Cuerpo",spec[1])
	m:SetAttribute("Rareza",rank or 4)
	m:SetAttribute("Diseno",id)
end
return Mascotas
