-- Simula varios servidores con un almacén en memoria. Nunca usa partidas reales.
local V = H.Vector3
local far = V.new(-220,5,-210)
local store = "DrillversePlayerData_v2"
local function setup()
	local w = H.server({})
	local p,d = w.join({userId=7100,position=far})
	local s = w.require("server/Services/VentaRobotsService")
	local m = w.require("shared/Config/MochilasRobots")
	return w,p,d,s,m,w.Fields[1].rocks[1]
end
local function wealth(w,d,m)
	return d.coins+(m.total(d))*w.Formulas.sellBonus(d)*w.Formulas.coinMultiplier(d)+d.silo.rest
end

H.case("Sin puerta, guía, selector ni venta manual a través de la red", function()
	local w,p,d,s,m,def=setup()
	for _,name in {"CajaFuerte","CajaFuerteTuto"} do
		H.eq(w.remotes.Request.Parent:FindFirstChild(name),nil,"remoto retirado")
	end
	H.truthy(w.remotes.Request.Parent:FindFirstChild("RobotVenta"))
	H.eq(d.silo.mode,nil,"sin modo")
	H.eq(d.silo.ores,nil,"sin depósito manual")
	H.eq(d.silo.auto,nil,"sin depósito colectivo")
	H.eq(d.silo.trip,nil,"sin segundo lote")
	H.eq(s.summary(d).units,0)
end)

H.case("Dos robots iguales llevan mochilas independientes. Uno sale al llenarse", function()
	local w,p,d,s,m,def=setup()
	local a,b=m.key("Minibot",1),m.key("Minibot",2)
	local before=d.coins
	local mul=w.Formulas.coinMultiplier(d)*w.Formulas.sellBonus(d)
	for i=1,3 do H.eq(s.deposit(p,d,def,2,4,a),4) end
	H.eq(s.deposit(p,d,def,3,4,b),4)
	H.eq(m.load(d.silo,a),12) H.eq(m.load(d.silo,b),4)
	H.run(.3)
	H.eq(s.summary(d).delivering,1)
	H.eq(s.deposit(p,d,def,100,4,a),0,"sin picar de viaje")
	H.eq(d.coins,before,"aún en camino")
	H.run(3.2)
	H.eq(d.coins,before+math.floor(24*mul))
	H.eq(m.load(d.silo,a),0)
	H.eq(m.load(d.silo,b),4)
	H.run(m.EVERY-20)
	H.eq(m.load(d.silo,b),4,"la que no está llena espera")
	H.run(28)
	H.near(wealth(w,d,m),before+36*mul,.0001,"las dos cargas")
	H.eq(s.summary(d).trips,2)
	H.eq(s.summary(d).units,0)
	H.run(m.EVERY+30)
	H.eq(s.summary(d).trips,2,"ningún cobro repetido")
end)

H.case("Partida anterior con depósito, espera y lote saliente. Migra una sola vez",function()
	local w,p,d,s,m=setup()
	for _,mode in {"vender","caja"} do
		local original=d.coins
		d.silo={mode=mode,ores={Cobre={n=1,coins=5}},auto={Cobre={n=2,coins=10}},trip={id=4,ores={Cobre={n=3,coins=15},Arcilla={n=2,coins=2}}},rest=.25,sold=333}
		for _=1,8 do
			local c,n=m.total(d)
			H.eq(c,32,"valor")
			H.eq(n,8,"cantidad")
			H.eq(d.silo.trip,nil)
			H.eq(d.silo.sold,333)
		end
		local prev=wealth(w,d,m)
		H.run(70)
		H.eq(m.total(d),0)
		H.near(wealth(w,d,m),prev,.001,"cuadra con céntimos")
		H.truthy(d.coins>original)
	end
end)

H.case("Migración con viaje ya cobrado y lotes dañados",function()
	local w,p,d,s,m,def=setup()
	d.silo={trip={paid=true,ores={Oro={n=3,coins=900}}},auto={Oro={n=0/0,coins=3}},ores={Arcilla="mal"},rest=-2}
	H.eq(m.total(d),0)
	H.eq(d.silo.rest,0)
	for _,n in {-1,math.huge,0/0} do
		H.eq(s.deposit(p,d,def,n,1,"a"),0)
		H.eq(s.deposit(p,d,def,1,n,"a"),0)
	end
	H.run(30)
	H.eq(s.summary(d).trips,0)
	H.eq(#H.badNumbers(d),0)
end)

H.case("La Estirpe no hereda un lote en marcha ni céntimos de la generación anterior",function()
	local w,p,d,s,m,def=setup()
	d.legacy.gen=8
	m.state(d).rest=.87
	s.deposit(p,d,def,100,12,"a")
	H.run(.5)
	H.eq(s.summary(d).delivering,1)
	local before=d.coins
	d.legacy.gen=9
	H.run(45)
	H.eq(m.total(d),0)
	H.eq(d.coins,before)
	H.eq(d.silo.rest,0)
end)

H.case("Si falla el cobro, conserva las menas y las vende solo una vez al recuperarse",function()
	local w,p,d,s,m,def=setup()
	local add=w.GS.addCoins
	local tries=0
	local start=d.coins
	w.GS.addCoins=function() tries+=1 error("fallo simulado") end
	s.deposit(p,d,def,10,12,"b")
	local expected=wealth(w,d,m)
	H.run(40)
	assert(tries>0 and tries<9,"reintento espaciado")
	H.eq(d.coins,start) H.eq(m.load(d.silo,"b"),12)
	w.GS.addCoins=add
	H.run(140)
	H.near(wealth(w,d,m),expected,.0001)
	H.eq(s.summary(d).trips,1)
	H.eq(m.total(d),0)
end)

H.case("Salir en once momentos de dos viajes y volver sin duplicar ni perder",function()
	for _,wait in {0,.5,2,4.2,5.5,6.1,7,9,12,22,32} do
		local backend=H.newBackend()
		local a,b=H.server({backend=backend,name="A"}),H.server({backend=backend,name="B"})
		local p=a.newPlayer({userId=7272,position=far})
		H.run(20)
		local d=a.DS.get(p)
		local s=a.require("server/Services/VentaRobotsService")
		local m=a.require("shared/Config/MochilasRobots")
		s.deposit(p,d,a.Fields[1].rocks[1],5,4,"@Pumpum:1")
		s.deposit(p,d,a.Fields[1].rocks[1],2,12,"Minibot:1")
		local expected=wealth(a,d,m)
		H.run(wait)
		a.leave(p)
		local back=b.newPlayer({userId=7272,position=far})
		H.run(40)
		local r=b.DS.get(back)
		local m2=b.require("shared/Config/MochilasRobots")
		H.near(wealth(b,r,m2),expected,.001,"mismo saldo a los "..wait)
		H.eq(m2.total(r),0)
		H.run(80)
		H.near(wealth(b,r,m2),expected,.001,"pago irrepetible")
	end
end)

H.case("Sin ingresos de ventas al desconectarse",function()
	local backend=H.newBackend()
	local w=H.server({backend=backend})
	local p=w.newPlayer({userId=7373,position=far})
	H.run(20)
	local d=w.DS.get(p)
	w.require("server/Services/VentaRobotsService").deposit(p,d,w.Fields[1].rocks[1],10,4,"uno")
	w.leave(p)
	H.run(3600)
	local saved=backend.stores[store]["player_7373"]
	H.eq(saved.coins,0)
	H.truthy(saved.silo.bags.uno)
end)

H.case("Ventas fraccionarias conservan el valor sin crear monedas de más",function()
	local w,p,d,s,m,def=setup()
	local before=d.coins
	local mult=w.Formulas.sellBonus(d)*w.Formulas.coinMultiplier(d)
	for i=1,37 do
		s.deposit(p,d,def,.0017,12,"uno")
		H.run(6)
		H.near(wealth(w,d,m),before+.0017*12*i*mult,.0001)
	end
end)
H.finish("Mochilas y venta")
