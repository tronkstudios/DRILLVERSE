-- Precios obtenidos del mismo módulo que cobra al jugador. Sin tocar una partida en Studio.
local V=H.Vector3
local function start()
	local W=H.server()
	local p,d=W.join({position=V.new(78,5,8)})
	return W,p,d
end
for _,kind in {"Power","Speed","Backpack","Luck","Botas"} do
	H.case(kind.." con una moneda menos, valor exacto y repetición",function()
		local W,p,d=start()
		local cost=W.Formulas.upgradeCost(d,kind)
		assert(cost>=1)
		local level=d.upgrades[kind] or 0
		local visto={precio=cost,nivel=level} -- lo que enseña el botón
		d.coins=cost-1
		H.eq(W.request(p,"Upgrade",kind,visto),false,"saldo insuficiente")
		H.eq(d.coins,cost-1,"sin cobro")
		H.eq(d.upgrades[kind] or 0,level,"sin regalar nivel")
		H.run(.3)
		d.coins=cost
		H.eq(W.request(p,"Upgrade",kind,visto),true,"precio exacto")
		H.eq(W.request(p,"Upgrade",kind,visto),false,"segundo toque sin saldo")
		H.eq(d.coins,0,"saldo final")
		H.eq(d.upgrades[kind],level+1,"una mejora")
		print("        " .. kind .. " cuesta " .. cost)
	end)
end
H.case("20 golpes juntos admiten dos tras latencia y el resto espera",function()
	local W=H.server()
	local p,d=W.join({position=V.new(-38,5,31)})
	local function hit()
		local rock=W.rock(p)
		W.remotes.Drill.OnServerEvent:Fire(p,rock,false)
	end
	for _=1,20 do hit() end
	H.run(0)
	H.eq(d.rocksBroken,2,"ráfaga")
	local hps=W.Formulas.hitsPerSecond(d)
	H.run(0.35/hps)
	hit()
	H.run(0)
	H.eq(d.rocksBroken,2,"todavía pronto")
	H.run(0.71/hps)
	hit()
	H.run(0)
	H.eq(d.rocksBroken,3,"un nuevo golpe")
	H.run(2)
	local far=W.rock(p,{position=V.new(90,5,90)})
	W.remotes.Drill.OnServerEvent:Fire(p,far,false)
	H.run(0)
	H.eq(d.rocksBroken,3,"fuera de alcance")
end)
H.finish("Precios y cadencia")
