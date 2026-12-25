-- Taller de Brainbots: un toque, un cobro (BrainbotService). La petición lleva lo que enseñaba el botón; sin eso, o si ya
-- está hecho, no se cobra. Código real sobre el banco de pruebas; la pantalla se prueba en ui/brainbots_cobro.luau.
local function stage()
	local W=H.server({})
	W.B=W.require("server/Services/BrainbotService")
	W.P=W.require("shared/PveFormulas")
	W.L=W.require("shared/Config/Brainbots")
	W.B.start(W.GS,{setModifier=function() end},W.DS)
	H.run(0)
	local p,d=W.join({userId=15784,position=H.Vector3.new(-200,5,-200)})
	d.zones=2
	W.P.ensure(d)
	return W,p,d
end
local function call(W,p,cmd,id,visto)
	H.run(.2)
	local r
	task.spawn(function() r=table.pack(W.B.remote.fn.OnServerInvoke(p,cmd,id,visto)) end)
	H.run(0)
	return table.unpack(r)
end
local function foto(d,id)
	local row=d.brainbots.owned[id]
	return table.concat({d.coins,d.pve.scrap,d.pve.cores,row and row.level or "no"}," ")
end
local ID="Pumpum"
H.case("Comprar: sin precio, con otro o con cosas raras no se cobra; con el suyo, una vez",function()
	local W,p,d=stage()
	local precio=W.L.byId[ID].price
	d.coins=precio*3
	for i,visto in {false,1,"hola",{},{precio=tostring(precio)},{precio=precio-1},{precio=precio+1},{precio=0/0},{precio=math.huge},{precio=-precio},{nivel=0}} do
		local antes=foto(d,ID)
		H.eq((call(W,p,"buy",ID,visto or nil)),false,"petición "..i)
		H.eq(foto(d,ID),antes,"petición "..i..": ni un cambio")
	end
	local _,mal=call(W,p,"buy",ID,{precio=precio-1})
	assert(mal and mal:find("El precio ha cambiado",1,true),"dice que ha cambiado")
	local ok,dicho,s=call(W,p,"buy",ID,{precio=precio})
	H.eq(ok,true,"compra") assert(dicho,"y lo dice")
	H.eq(d.coins,precio*2,"una vez")
	H.eq(s.bots[1].owned,true,"la respuesta ya lo trae")
	local dos,callado,s2=call(W,p,"buy",ID,{precio=precio})
	H.eq(dos,false,"segundo toque") H.eq(callado,nil,"sin reñir") assert(s2,"con el estado")
	H.eq(d.coins,precio*2,"y sin cobrar")
	H.eq(d.brainbots.active,ID,"sigue trabajando")
end)
H.case("Mejorar: del 0 al 5, cada nivel una vez aunque lleguen cuatro peticiones iguales",function()
	local W,p,d=stage()
	d.coins,d.pve.scrap,d.pve.cores=1e9,1e6,5
	d.brainbots.owned[ID]={level=0} d.brainbots.active=ID
	local def=W.L.byId[ID]
	for nivel=0,W.L.MAX_LEVEL-1 do
		local coste=W.P.upgradeCost(def,nivel+1)
		for i,visto in {false,{},{precio=coste.coins},{nivel=nivel},{precio=coste.coins,nivel=nivel+1},{precio=coste.coins,nivel=nivel-1},{precio=coste.coins+1,nivel=nivel},{precio=coste.coins,nivel=0/0}} do
			local antes=foto(d,ID)
			H.eq((call(W,p,"upgrade",ID,visto or nil)),false,"nivel "..nivel..", petición "..i)
			H.eq(foto(d,ID),antes,"nivel "..nivel..", petición "..i..": ni un cambio")
		end
		local monedas,chatarra,nucleos=d.coins,d.pve.scrap,d.pve.cores
		local bien=0
		for _=1,4 do if call(W,p,"upgrade",ID,{precio=coste.coins,nivel=nivel}) then bien+=1 end end
		H.eq(bien,1,"una de cuatro")
		H.eq(d.brainbots.owned[ID].level,nivel+1,"un nivel")
		H.eq(monedas-d.coins,coste.coins,"monedas") H.eq(chatarra-d.pve.scrap,coste.scrap,"chatarra") H.eq(nucleos-d.pve.cores,coste.cores,"núcleos")
	end
	local antes=foto(d,ID)
	H.eq((call(W,p,"upgrade",ID,{precio=1,nivel=5})),false,"al máximo")
	H.eq(foto(d,ID),antes,"sin cobrar")
end)
H.case("Sin monedas, sin chatarra o sin núcleo dice lo que falta y no cobra nada",function()
	local W,p,d=stage()
	d.brainbots.owned[ID]={level=0}
	local c=W.P.upgradeCost(W.L.byId[ID],1)
	d.coins,d.pve.scrap,d.pve.cores=c.coins-1,1e6,5
	local ok,falta=call(W,p,"upgrade",ID,{precio=c.coins,nivel=0})
	H.eq(ok,false) assert(falta:find("Te faltan",1,true),falta)
	d.coins,d.pve.scrap=1e9,c.scrap-1
	ok,falta=call(W,p,"upgrade",ID,{precio=c.coins,nivel=0})
	H.eq(ok,false) assert(falta:find("chatarra",1,true),falta) H.eq(d.coins,1e9,"sin cobrar")
	d.brainbots.owned[ID].level=4
	c=W.P.upgradeCost(W.L.byId[ID],5)
	d.pve.scrap,d.pve.cores=1e6,0
	ok,falta=call(W,p,"upgrade",ID,{precio=c.coins,nivel=4})
	H.eq(ok,false) assert(falta:find("núcleo",1,true),falta) H.eq(d.coins,1e9,"sin cobrar")
	H.eq((call(W,p,"upgrade","Tostavuela",{precio=1,nivel=0})),false,"uno que no es tuyo")
	H.eq((call(W,p,"upgrade",nil,{precio=1,nivel=0})),false,"sin id")
	H.eq((call(W,p,"buy",{},{precio=1})),false,"id raro")
end)
H.finish("Cobro del taller de Brainbots")
