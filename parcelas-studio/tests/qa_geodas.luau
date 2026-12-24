-- Geodas de Parcelas. Se usa el servicio de producción en el doble de servidor de tests/luau.
-- El generador de prueba se inyecta únicamente en el módulo de cada servidor de esta suite.
local function stage(zone,options)
	local w = H.server(options or {})
	w.STUBS["server/Services/MissionService"].addXp = function() end
	local p = w.newPlayer({userId=8420,position=H.Vector3.new(-9,5,39)})
	H.run(if options then 20 else 0)
	local d = w.DS.get(p)
	w.s = w.require("server/Services/GachaService")
	w.cfg = w.require("shared/Config/Gacha")
	w.draw=w.s.geodeRoll
	w.s.start(w.GS)
	H.run(0)
	d.zones = zone or 2
	w.require("shared/PveFormulas").ensure(d)
	local remote = w.remotes.Request.Parent:FindFirstChild("Gacha")
	function w.ask(action,arg)
		local response
		task.spawn(function()
			response=table.pack(remote.OnServerInvoke(p,action,arg))
		end)
		H.run(0)
		assert(response,"sin respuesta")
		return table.unpack(response,1,response.n)
	end
	function w.arg(op,cap)
		local ok,info=w.ask("Info")
		H.truthy(ok,"consultar geoda")
		cap=cap or 1
		return {op=op,capsule=cap,count=1,serial=info.serial,luck=info.luck,
			price=info.prices[cap],pool=table.concat(info.geodes[cap].pool,","),tickets=true}
	end
	return w,d,p
end

local function sample(percent)
	return {
		NextNumber=function(_,a,b) assert(a==0 and b==100) return percent end,
		NextInteger=function(_,a,b) assert(a==1 and b>=a) return a end,
	}
end

local function draw(w,d,point)
	local draft={gacha=table.clone(d.gacha)}
	local value=w.s.geodeRoll(d,draft,1,1,sample(point))
	H.eq(draft.gacha.rolls,d.gacha.rolls+1,"un avance de garantía")
	return value
end

local function choose(w,point)
	local original=w.draw
	w.s.geodeRoll=function(data,draft,cap,luck)
		return original(data,draft,cap,luck,sample(point))
	end
end

H.case("Las 10.000 centésimas de una tirada normal coinciden con la tabla",function()
	local w,d=stage(2)
	local counts={speed=0,ores=0,miner=0,combat=0}
	for i=0,9999 do
		local item=draw(w,d,i/100)
		local key=if item.kind=="boost" then item.id else item.kind
		counts[key]+=1
	end
	H.eq(counts.speed,3200)
	H.eq(counts.ores,3000)
	H.eq(counts.miner,3700)
	H.eq(counts.combat,100)
	H.eq(d.gacha.rolls,0,"sortear una copia no altera la partida")
end)

H.case("El robot especial solo entra en su región y si está pendiente",function()
	local w,d=stage(1)
	local first=w.cfg.geode(d,1)
	H.eq(first.combat,0)
	H.eq(first.miner,38)
	H.eq(draw(w,d,62).kind,"miner")
	d.zones=2
	local eligible=w.cfg.geode(d,1)
	H.eq(eligible.combat,1)
	H.eq(#eligible.pool,1)
	H.eq(eligible.pool[1],"Pumpum")
	H.eq(w.cfg.geode(d,2).combat,0)
	H.eq(draw(w,d,62).kind,"combat")
	H.eq(draw(w,d,63).kind,"miner")
	d.brainbots.owned.Pumpum={level=0}
	H.eq(w.cfg.geode(d,1).combat,0)
	H.eq(w.cfg.geode(d,1).miner,38)
end)

H.case("En los intentos 50 y 400 manda la garantía de rareza",function()
	local w,d=stage()
	local ranks=w.require("shared/Config/Miners").RARITY
	for _,key in {"E","L"} do
		d.gacha.sinceE=w.cfg.PITY.E-1
		d.gacha.sinceL=if key=="L" then w.cfg.PITY.L-1 else 0
		local odds=w.cfg.geode(d,1)
		H.eq(odds.speed+odds.ores+odds.combat,0)
		H.eq(odds.miner,100)
		for _,pt in {0,31.99,32,61.99,62,99.99} do
			local item=draw(w,d,pt)
			H.eq(item.kind,"miner")
			H.eq(item.forced,key)
			H.truthy(ranks[item.rarity].order>=ranks[key].order)
		end
	end
end)

H.case("Un único vale, una entrega y un solo ayudante sin cambiar de avatar",function()
	local w,d,p=stage()
	local character,coins=p.Character,d.coins
	d.tickets=2
	choose(w,62.3)
	local arg=w.arg("resultado-especial")
	local ok,info,receipt=w.ask("Roll",arg)
	H.truthy(ok)
	H.eq(receipt.results[1].id,"Pumpum")
	H.eq(receipt.results[1].chance,1)
	H.eq(d.brainbots.active,"Pumpum")
	H.truthy(d.brainbots.owned.Pumpum)
	H.eq(d.tickets,1)
	H.eq(d.coins,coins)
	H.eq(info.pending.op,arg.op)
	H.eq(info.geodes[1].combat,0)
	H.eq(info.geodes[1].miner,38)
	H.eq(p.Character,character)
	H.eq(w.ask("Roll",arg),true,"reintento devuelve el recibo")
	H.eq(d.tickets,1,"sin segundo cargo")
	H.eq(d.gacha.rolls,1)
	H.eq(w.ask("Roll",w.arg("siguiente")),false,"primero ver el resultado pendiente")
	H.eq(w.ask("Seen","otro"),false)
	H.eq(w.ask("Seen",arg.op),true)
	H.eq(w.ask("Seen",arg.op),false)
	local _,after=w.ask("Info")
	H.eq(after.pending,nil)
	H.eq(w.ask("Roll",arg),true)
	H.eq(d.tickets,1)
	H.eq(d.gacha.rolls,1)
end)

H.case("Los dos bonos se acreditan una vez y la compra con monedas cobra lo indicado",function()
	local w,d=stage()
	local arg=w.arg("turbo")
	arg.tickets=false
	d.coins=arg.price
	local tickets=d.tickets
	choose(w,31.99)
	local ok,_,result=w.ask("Roll",arg)
	H.truthy(ok)
	H.eq(d.coins,0)
	H.eq(d.tickets,tickets)
	H.eq(result.results[1].id,"speed")
	H.eq(d.boosts.speed,60)
	H.eq(w.ask("Roll",arg),true)
	H.eq(d.boosts.speed,60)
	H.eq(w.ask("Seen",arg.op),true)
	d.tickets=1
	choose(w,32)
	local opened,_,second=w.ask("Roll",w.arg("minerales"))
	H.eq(opened,true)
	H.eq(second.results[1].id,"ores")
	H.eq(d.boosts.speed,60)
	H.eq(d.boosts.ores,60)
	H.eq(d.tickets,0)
	H.eq(d.gacha.rolls,2)
end)

H.case("Un panel desactualizado o una región cerrada no consume monedas ni vales",function()
	local w,d=stage()
	local arg=w.arg("comprobar")
	d.tickets=1
	d.coins=arg.price
	for _,patch in {{count=10},{count=0},{capsule=99},{op=""},{serial=arg.serial+1},
		{pool="otro"},{luck=arg.luck+1},{tickets=false,price=arg.price+1}} do
		local a=table.clone(arg)
		for k,v in patch do a[k]=v end
		H.eq(w.ask("Roll",a),false)
	end
	H.eq(w.ask("Roll",w.arg("cerrada",2)),false)
	H.eq(d.tickets,1)
	H.eq(d.coins,arg.price)
	H.eq(d.gacha.rolls,0)
	d.coins=arg.price-1
	arg.tickets=false
	H.eq(w.ask("Roll",arg),false)
	H.eq(d.coins,arg.price-1)
	d.tickets=0
	arg.tickets=true
	H.eq(w.ask("Roll",arg),false)
	H.eq(d.tickets,0)
	H.eq(d.gacha.rolls,0)
end)

H.case("El vale diario no se cobra dos veces por abrir el panel",function()
	local w,d=stage()
	local n=d.tickets
	H.eq(w.ask("Daily"),true)
	H.eq(w.ask("Daily"),false)
	H.eq(d.tickets,n+1)
	local _,info=w.ask("Info")
	H.truthy(info.dailyIn>0)
	H.eq(info.tickets,n+1)
end)
H.case("Salir en plena revelación conserva el mismo premio y el vale gastado",function()
	local backend=H.newBackend()
	local a,d,p=stage(2,{name="primero",backend=backend})
	d.tickets=2
	choose(a,62.5)
	local arg=a.arg("pendiente")
	H.eq(a.ask("Roll",arg),true)
	a.leave(p)
	local b,back,returned=stage(2,{name="segundo",backend=backend})
	local _,info=b.ask("Info")
	H.eq(info.pending.op,"pendiente")
	H.eq(info.pending.results[1].id,"Pumpum")
	H.eq(back.tickets,1)
	H.eq(back.gacha.rolls,1)
	H.truthy(back.brainbots.owned.Pumpum)
	H.eq(b.ask("Roll",arg),true)
	H.eq(back.tickets,1)
	H.eq(b.ask("Seen",arg.op),true)
	b.leave(returned)
	local c,saved=stage(2,{name="tercero",backend=backend})
	local _,final=c.ask("Info")
	H.eq(final.pending,nil,"ya se había visto")
	H.eq(saved.tickets,1)
	H.eq(saved.gacha.rolls,1)
	H.truthy(saved.brainbots.owned.Pumpum)
end)

H.case("Con el bonus al máximo, la compensación de tuercas solo se concede una vez",function()
	local w,d=stage()
	local limit=w.require("shared/Config/LuckyBlock").MAX_BOOST
	local before=d.tuercas or 0
	d.tickets=2
	d.boosts={speed=limit}
	choose(w,10)
	local arg=w.arg("bonus-lleno")
	H.eq(w.ask("Roll",arg),true)
	H.eq(w.ask("Roll",arg),true)
	H.eq(d.boosts.speed,limit)
	H.eq(d.tuercas,before+5)
	H.eq(d.tickets,1)
end)

H.case("Cada cuarto de hora jugado acredita un único vale",function()
	local w,d=stage()
	local n=d.tickets
	d.playSeconds=0
	H.run(899)
	H.eq(d.tickets,n)
	H.run(1.5)
	H.eq(d.tickets,n+1)
	H.eq(d.playSeconds,0)
	H.run(900)
	H.eq(d.tickets,n+2)
	H.eq(d.playSeconds,0)
end)

H.finish("Geodas")
