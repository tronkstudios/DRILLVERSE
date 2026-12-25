-- LO QUE EL RELEVO DE ERA CONSERVA Y LO QUE VACÍA (josemi, 25-12). Se quedan los huecos de robot ganados con el Robodéx
-- (a los 40 y a los 80 robots, una sola vez en la vida); se van los de misión. Y nadie amanece en la mina privada por
-- haber enviado allí a los robots de la vida anterior. Relevo de verdad, por su remoto, y volviendo a entrar.
local V = H.Vector3

local function mundo(o)
	o = o or {}
	local W = H.server({ realMissions = true, backend = o.backend, name = o.name })
	local folder = W.service("ReplicatedStorage").Remotes
	H.Instance.new("RemoteEvent", folder).Name = "Reveal"
	W.Legacy = W.require("server/Services/LegacyService")
	W.Legacy.start(W.GS)
	W.Gacha, W.Miners = W.require("shared/Config/Gacha"), W.require("shared/Config/Miners")
	W.Formulas, W.Work = W.require("shared/Formulas"), W.require("shared/RobotWork")
	return W
end
local function entra(W, id, cambia)
	local player, data = W.join({ userId = id, position = V.new(0, 5, 80) })
	rawset(player, "LoadCharacter", function() end)
	if cambia then
		cambia(data)
	end
	H.run(3)
	return player, data
end
local function relevo(W, player, data, relic)
	data.drill, data.zones = 14, 12
	local args, ok, why = { heir = 1, piece = 1, relic = relic }, nil, nil
	H.task.spawn(function()
		ok, why = W.service("ReplicatedStorage").Remotes.Legacy.OnServerInvoke(player, "Pass", args)
	end)
	H.run(0)
	H.eq(ok, true, "el relevo se da: " .. tostring(why))
	H.run(35)
end
-- Descubre robots hasta tener n y cobra los premios que toquen, como en el juego.
local function descubre(W, data, n)
	local ids = {}
	for id in W.Miners.byId do
		table.insert(ids, id)
	end
	table.sort(ids)
	local have = W.Formulas.dexCount(data)
	for _, id in ids do
		if have >= n then
			break
		end
		if not data.dex[id] then
			data.dex[id] = true
			have += 1
		end
	end
	H.eq(W.Formulas.dexCount(data), n, "robots descubiertos")
	W.Gacha.cobrarDex(data)
end

for i, caso in { { 0, 0 }, { 40, 1 }, { 80, 2 } } do
	local robots, huecos = caso[1], caso[2]
	H.case(string.format("con %d robots en el Robodéx: %d huecos suyos, que aguantan dos relevos y volver a entrar", robots, huecos), function()
		local backend, id = H.newBackend(), 8900 + i
		local W = mundo({ backend = backend })
		local player, data = entra(W, id)
		if robots > 0 then
			descubre(W, data, robots)
		end
		H.eq(data.questSlots, huecos, "al descubrirlos")
		local cobrados = data.dexClaimed
		data.questSlots += 3 -- de misiones
		relevo(W, player, data)
		H.eq(data.questSlots, huecos, "tras el relevo: los del Robodéx sí, los de misión no")
		H.eq(data.dexClaimed, cobrados, "los premios cobrados siguen cobrados")
		H.eq(#W.Gacha.cobrarDex(data), 0, "y no se cobran otra vez")
		W.leave(player)
		H.run(2)
		local B = mundo({ backend = backend, name = "B" })
		local otro, suyo = entra(B, id)
		H.eq(suyo.questSlots, huecos, "al volver a entrar")
		suyo.questSlots += 1 -- una misión de la vida nueva
		relevo(B, otro, suyo)
		H.eq(suyo.questSlots, huecos, "segundo relevo: ni se pierden ni se doblan")
		B.leave(otro)
		H.run(2)
		local C = mundo({ backend = backend, name = "C" })
		local _, final = entra(C, id)
		H.eq(final.questSlots, huecos, "y al volver otra vez")
	end)
end

H.case("quien ya los perdió los recupera al entrar; al que no le falta ninguno no se le da nada", function()
	local backend = H.newBackend()
	local W = mundo({ backend = backend })
	local list = { { 8911, 80, 0, 2 }, { 8912, 80, 5, 5 }, { 8913, 40, 1, 1 }, { 8914, 0, 0, 0 }, { 8915, 0, 4, 4 } } -- quién, robots, huecos apuntados, huecos al volver
	for _, one in list do
		local player, data = entra(W, one[1])
		if one[2] > 0 then
			descubre(W, data, one[2])
		end
		data.questSlots = one[3]
		W.leave(player)
		H.run(1)
	end
	local B = mundo({ backend = backend, name = "B" })
	for _, one in list do
		local _, data = entra(B, one[1])
		H.eq(data.questSlots, one[4], string.format("%d robots y %d huecos apuntados", one[2], one[3]))
	end
end)

H.case("los robots enviados a la mina privada y su parcela no pasan a la vida nueva", function()
	for i, relic in { false, "Minibot" } do
		local backend, id = H.newBackend(), 8920 + i
		local W = mundo({ backend = backend })
		local player, data = entra(W, id, function(data)
			data.zones, data.miners, data.minerLevels = 3, { Minibot = 3 }, { Minibot = 4 }
			data.minasPrivadas = { robots = { Minibot = 3 }, viajes = 7, ganado = 1234 }
			data.robotMine = { Minibot = 2 }
		end)
		relevo(W, player, data, relic or nil)
		H.eq(select(2, W.Work.inside(data)), 0, "nadie dentro")
		H.eq(next(data.minasPrivadas.robots), nil, "ni apuntado")
		H.eq(data.minasPrivadas.viajes, 7, "sus cuentas de siempre se quedan") H.eq(data.minasPrivadas.ganado, 1234)
		-- La caja del día 7 da un Minibot y se reabre Setas.
		data.miners.Minibot = 1
		data.zones = 2
		W.leave(player)
		H.run(2)
		local B = mundo({ backend = backend, name = "B" })
		local _, suyo = entra(B, id)
		H.eq(select(2, B.Work.inside(suyo)), 0, "al volver a entrar no aparece allí sin ENVIAR")
		H.eq(B.Work.placeOf(suyo, "Minibot"), 2, "trabaja en su mejor parcela, no donde se le puso antes")
		local limpio = { zones = 2, miners = { Minibot = 1 }, followers = {}, stored = {}, minerLevels = suyo.minerLevels, legacy = suyo.legacy }
		for key, value in suyo do
			if limpio[key] == nil and key ~= "minasPrivadas" and key ~= "robotMine" then
				limpio[key] = value
			end
		end
		H.near(B.Work.each(suyo, "Minibot"), B.Work.each(limpio, "Minibot"), 1e-6, "y gana lo de un robot sin enviar")
	end
end)

H.finish("Relevo de era: huecos del Robodéx y mina privada")
