-- Ayudantes especiales con los módulos del proyecto y el banco de pruebas local.
-- Las caras, contactos de broca y mandos se comprueban en Roblox Studio.
local function stage(zone)
	local W=H.server({})
	W.B=W.require("server/Services/BrainbotService")
	W.P=W.require("shared/PveFormulas")
	W.C=W.require("shared/Config/MochilasRobots")
	W.CF=W.require("server/Services/VentaRobotsService")
	W.R=W.require("shared/RobotWork")
	W.E=W.require("shared/Config/Enganche")
	W.B.start(W.GS,{setModifier=function(f) W.mod=f end},W.DS)
	H.run(0)
	local p,d=W.join({userId=15782,position=H.Vector3.new(-200,5,-200)})
	d.zones=zone or 2
	W.C.state(d)
	W.P.ensure(d)
	return W,p,d
end
local function call(W,p,cmd,id,visto)
	H.run(.18)
	local r
	task.spawn(function() r=table.pack(W.B.remote.fn.OnServerInvoke(p,cmd,id,visto)) end)
	H.run(0)
	return table.unpack(r)
end
local function equip(W,d,id,maxLevel)
	d.brainbots.owned[id]={level=maxLevel or 0}
	d.brainbots.active=id
end
H.case("Compra exacta, un único ayudante y ninguna montura ni modificador de combate",function()
	local W,p,d=stage()
	local _,_,snapshot=call(W,p,"state")
	local cost=snapshot.bots[1].price
	d.coins=cost-1
	H.eq(call(W,p,"buy","Pumpum",{precio=cost}),false,"una menos")
	d.coins=cost
	H.eq(call(W,p,"buy","Pumpum",{precio=cost}),true,"compra")
	H.eq(d.coins,0,"precio exacto")
	H.eq(call(W,p,"buy","Pumpum",{precio=cost}),false,"no repetir")
	H.eq(d.brainbots.active,"Pumpum","automático")
	H.eq(W.R.crews(d,false)[2]["@Pumpum"],1,"un puesto")
	H.eq(W.Formulas.minerCount(d),0,"sin consumir hueco")
	H.eq(call(W,p,"pilot","Pumpum"),false,"no se puede pilotar")
	H.eq(call(W,p,"mode","Lejos"),false,"no se cambia el ataque")
	H.eq(call(W,p,"work","Tostavuela"),false,"no asignar lo ajeno")
	H.eq(p:GetAttribute("Brainbot"),nil,"el avatar se queda")
	local m=W.mod(p,nil)
	H.eq(m.dealt,1,"daño") H.eq(m.taken,1,"defensa") H.eq(m.speed,1,"velocidad")
end)
H.case("100 relevos del puesto extra sin cobrar por el cambio ni ocupar más plazas",function()
	local W,p,d=stage(3)
	equip(W,d,"Pumpum",4) equip(W,d,"Cangrejillo",2)
	local before=d.coins
	for i=1,100 do
		H.run(.76)
		local id=if i%2==0 then "Cangrejillo" else "Pumpum"
		H.eq(call(W,p,"work",id),true,"relevo")
		local n=0 for _,crew in W.R.crews(d,false) do for _,count in crew do n+=count end end
		H.eq(n,1,"un solo puesto")
		H.eq(d.brainbots.active,id,"correcto")
	end
	H.eq(d.coins,before,"sin ingreso directo")
	H.run(1)
	H.eq(call(W,p,"work",""),true,"descanso")
	H.eq(W.R.helper(d),nil,"puesto libre")
	H.eq(d.brainbots.owned.Pumpum.level,4,"conserva nivel")
end)
H.case("Ocho horas fuera con y sin ayudante dan lo mismo y crece el trabajo en línea",function()
	local W,p,d=stage(12)
	d.miners.Minibot=1
	local a=W.E.offline(d,28800)
	local c=W.R.total(d,false)
	equip(W,d,"Pizzapulpo",5)
	local b=W.E.offline(d,28800)
	assert(a>0)
	H.eq(a,b,"sin duplicado por ausencia")
	assert(W.R.total(d,false)>c,"el equipo produce más")
	H.eq(d.brainbots.active,"Pizzapulpo","sigue trabajando")
end)
H.case("Sin perfil de especiales, perfil antiguo y dos jugadores independientes",function()
	local W,p,d=stage()
	local p2,d2=W.join({userId=15783})
	W.P.ensure(d2) equip(W,d2,"Pumpum",2)
	d.brainbots=nil
	H.eq(W.R.helper(d),nil)
	d.brainbots={active="Pumpum",owned={}}
	H.eq(W.R.helper(d),nil,"sin propiedad")
	equip(W,d,"Pumpum",3)
	W.P.ensure(d)
	H.eq(W.R.helper(d).id,"@Pumpum")
	H.eq(W.R.helper(d2).id,"@Pumpum")
	H.eq(W.R.helper(d2).zone,1)
	H.eq(W.R.helper(d).zone,2)
	H.eq(d.brainbots.owned.Pumpum.level,3)
end)
for _,zone in {2,6,12} do
	H.case("Una hora de producción, venta automática y cobro en zona "..zone,function()
		local W,p,d=stage(zone)
		local id=if zone==2 then "Pumpum" elseif zone==6 then "Brocodrilo" else "Pizzapulpo"
		equip(W,d,id,if zone==2 then 0 else 5)
		local R=W.R
		local rate=R.total(d,false)
		local speed=R.rate(d,zone,R.crews(d,false)[zone])
		local mult=W.Formulas.coinMultiplier(d)
		assert(rate>0)
		local key=W.C.key("@"..id,1)
		local rng=Random.new(327+zone)
		local carry,produced,rocks=0,0,0
		local start=d.coins
		for clock=1,3600 do
			carry+=speed
			while carry>=1 and not W.CF.trip(d,os.clock(),key) and W.C.load(d.silo,key)<W.C.CAPACITY do
				carry-=1
				local rock=R.pickRock(zone,rng:NextNumber())
				local _,worth=W.Formulas.mineRock(d,rock)
				local n=W.CF.deposit(p,d,rock,worth,R.ORES_PER_ROCK,key)
				assert(n>0,"mochila bloqueada")
				produced+=worth*R.ORES_PER_ROCK*mult
				rocks+=1
			end
			H.run(1)
		end
		local v=W.C.state(d)
		local stored=(W.C.total(d))
		local total=d.coins-start+stored*mult+v.rest
		local expected=rate*3600*mult
		print("zona",zone,"rocas",rocks,"esperado",expected,"depositado",produced,"cobrado",d.coins-start,"total",total)
		assert(math.abs(total-produced)<.01+produced*.00001,"no cuadra la venta")
		-- Las gemas raras valen mucho más que la arcilla. El saldo de cada
		-- hora tiene que cuadrar al céntimo. La tarifa anunciada es una media.
		local n=512
		local totalSim,low,high=0,math.huge,0
		local worth={}
		for _,rock in W.Fields[zone].rocks do
			local _,value=W.Formulas.mineRock(d,rock)
			worth[rock]=value*R.ORES_PER_ROCK*mult
		end
		for i=1,n do
			local gen=Random.new(i*23999+zone*371)
			local value=0
			for _=1,math.floor(speed*3600) do value+=worth[R.pickRock(zone,gen:NextNumber())] end
			totalSim+=value
			low=math.min(low,value)
			high=math.max(high,value)
		end
		local mean=totalSim/n
		print("muestra",n,"media",mean,"mínimo",low,"máximo",high,"desviación en %",100*(mean-expected)/expected)
		assert(math.abs(mean-expected)<expected*.02,"la media se desvía más del 2 %")
		assert(rocks+math.floor(carry)==math.floor(speed*3600),"no coincide la cantidad de rocas")
	end)
end
H.finish("Ayudantes en las minas")
