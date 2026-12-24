-- Renacer apagado (josemi, 19-12-2026 23:54): sin botón y sin poder renacer ni gastar puntos.
-- Código real: shared/Config/Rebirth y server/Services/RebirthService. Para volver: Rebirth.ENABLED = true.
-- Ejecutar: py tests/luau/qa_correr.py renacer
H.case("renacer apagado: aunque cumplas la meta, no sale el botón", function()
	local W = H.world()
	local Rebirth = W.require("shared/Config/Rebirth")
	H.eq(Rebirth.ENABLED, false, "interruptor apagado")
	local data = { rebirth = { count = 0, points = 0, best = 0, at = 0, perks = {} } }
	Rebirth.deepest = function()
		return 12
	end
	H.eq((Rebirth.ready(data)), false, "ready() da false con la mina entera terminada")
end)

H.case("renacer apagado: el servidor no deja renacer ni mejorar, y no borra lo ganado", function()
	local W = H.world()
	local data = { coins = 500, rebirth = { count = 2, points = 3, best = 8, at = 0, perks = { Sell = 1 } } }
	W.STUBS["server/Services/DataService"] = { get = function() return data end }
	local notes = {}
	local Service = W.require("server/Services/RebirthService")
	Service.start({ notify = function(_, text) table.insert(notes, text) end, syncNow = function() end }, nil, nil, nil)
	local player = Instance.new("Player", W.service("Players"))
	H.eq((Service.request(player, "Renacer")), false, "renacer: no")
	H.eq((Service.request(player, "Mejorar", "Sell")), false, "gastar puntos: no")
	H.eq(data.rebirth.count, 2, "los renaceres de antes se quedan")
	H.eq(data.rebirth.points, 3, "los puntos no se gastan")
	H.eq(data.rebirth.perks.Sell, 1, "la mejora ganada se queda")
	H.eq(#notes, 0, "sin avisos raros")
	H.truthy((Service.request(player, "Info")) ~= false, "Info sigue respondiendo (no rompe al cliente)")
end)

H.finish("Renacer apagado")
