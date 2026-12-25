-- Un toque, un cobro (josemi, 25-12). Con 960 monedas, dos toques en COMPRAR 60 cobraban 60 y 900; con 12.000, dos en la
-- Mochila de 5.400 cobraban 5.400 y 5.670. Manejadores de verdad de GameService, con lo que manda el taller:
--   Request("Drill", id, { precio })     Request("Upgrade", mejora, { precio, nivel })
local V = H.Vector3
local function start(coins, o)
	local W = H.server({ realMissions = true })
	local p, d = W.join({ position = V.new(78, 5, 8) })
	d.coins = coins
	for k, v in o or {} do d[k] = v end
	return W, p, d
end
-- Lo que enseña el taller ahora mismo.
local function drillSeen(W, d)
	local drill = W.require("shared/Config/Drills")[d.drill + 1]
	return drill.id, { precio = drill.price }
end
local function upgradeSeen(W, d, kind)
	return kind, { precio = W.Formulas.upgradeCost(d, kind), nivel = d.upgrades[kind] or 0 }
end

H.case("960 monedas, seis capas y dos toques en COMPRAR 60: quedan 900, el taladro 2 y Setas cerrada", function()
	local W, p, d = start(960, { capas = { ["1"] = 6 } })
	local id, seen = drillSeen(W, d)
	H.eq(id, 2) H.eq(seen.precio, 60)
	local mark = H.mark()
	H.eq((W.request(p, "Drill", id, seen)), true, "el primero compra")
	local ok, text, info = W.request(p, "Drill", id, seen)
	H.eq(ok, false, "el segundo no") H.eq(text, nil, "ni riñe") H.eq(info.motivo, "repetida")
	H.eq(d.coins, 900, "saldo") H.eq(d.drill, 2, "taladro") H.eq(d.zones, 1, "Setas sigue cerrada")
	H.truthy(#H.sent("State", p, mark) >= 2, "y manda el estado también al que no compra")
	local id3, seen3 = drillSeen(W, d)
	H.eq((W.request(p, "Drill", id3, seen3)), true, "viendo el de 900, se compra")
	H.eq(d.coins, 0) H.eq(d.drill, 3) H.eq(d.zones, 2, "y ahora sí abre Setas")
end)

H.case("sin id, sin precio o con otros, no hay taladro ni cobro", function()
	local W, p, d = start(5000)
	for _, bad in {
		{}, { 2 }, { nil, { precio = 60 } }, { 2, {} }, { 2, 60 }, { 2, { precio = "60" } }, { 2, { precio = 59 } }, { 2, { precio = 0 / 0 } },
		{ 1, { precio = 60 } }, { 3, { precio = 900 } }, { 3, { precio = 60 } }, { "2", { precio = 60 } }, { true, { precio = 60 } }, { 0 / 0, { precio = 60 } }, { { id = 3, precio = 900 } },
	} do
		H.eq((W.request(p, "Drill", bad[1], bad[2])), false)
		H.eq(d.coins, 5000) H.eq(d.drill, 1)
	end
	d.coins = 59
	local ok, text, info = W.request(p, "Drill", 2, { precio = 60 })
	H.eq(ok, false) H.eq(info.motivo, "monedas") H.eq(info.falta, 1) H.truthy(text) H.eq(d.coins, 59)
	d.coins, d.drill = 1e15, #W.require("shared/Config/Drills")
	H.eq((W.request(p, "Drill", d.drill + 1, { precio = 1 })), false, "con el último no hay más") H.eq(d.coins, 1e15)
end)

H.case("Mochila de 5.400 con 12.000: dos toques, un nivel y quedan 6.600", function()
	local W, p, d = start(12000)
	-- La partida de josemi: el nivel de Mochila que cuesta 5.400.
	local found = false
	for drill = 1, 14 do
		d.drill = drill
		for level = 0, 60 do
			d.upgrades.Backpack = level
			if W.Formulas.upgradeCost(d, "Backpack") == 5400 then found = true break end
		end
		if found then break end
	end
	H.truthy(found, "hay un nivel de 5.400")
	local level = d.upgrades.Backpack
	print(string.format("        taladro %d, Mochila nivel %d", d.drill, level))
	local kind, seen = upgradeSeen(W, d, "Backpack")
	H.eq((W.request(p, "Upgrade", kind, seen)), true)
	local ok, text, info = W.request(p, "Upgrade", kind, seen)
	H.eq(ok, false, "el segundo no cobra") H.eq(text, nil, "ni riñe") H.eq(info.motivo, "repetida")
	H.eq(d.coins, 6600, "saldo") H.eq(d.upgrades.Backpack, level + 1, "un nivel")
end)

H.case("las cinco mejoras: un nivel por toque, y sin nivel o sin precio no se cobra", function()
	for _, kind in { "Power", "Speed", "Backpack", "Luck", "Botas" } do
		local W, p, d = start(1e6)
		local before = d.upgrades[kind] or 0
		local _, seen = upgradeSeen(W, d, kind)
		for _, bad in { { nil }, { { precio = seen.precio } }, { { nivel = seen.nivel } }, { { precio = seen.precio, nivel = seen.nivel + 1 } }, { { precio = seen.precio + 1, nivel = seen.nivel } }, { seen.precio }, { { precio = tostring(seen.precio), nivel = seen.nivel } } } do
			H.eq((W.request(p, "Upgrade", kind, bad[1])), false, kind)
			H.eq(d.coins, 1e6, kind) H.eq(d.upgrades[kind] or 0, before, kind)
		end
		H.eq((W.request(p, "Upgrade", kind, seen)), true, kind)
		H.eq((W.request(p, "Upgrade", kind, seen)), false, kind)
		H.eq(d.coins, 1e6 - seen.precio, kind) H.eq(d.upgrades[kind], before + 1, kind)
		local _, again = upgradeSeen(W, d, kind)
		H.eq((W.request(p, "Upgrade", kind, again)), true, kind .. ": el nivel siguiente, visto, sí")
		H.eq(d.upgrades[kind], before + 2, kind)
	end
end)

H.case("cambiar de taladro entre los dos toques no cobra una mejora con el precio del viejo", function()
	local W, p, d = start(1e6, { drill = 2 }) -- del 1 al 2 las mejoras cuestan lo mismo
	local kind, seen = upgradeSeen(W, d, "Power")
	H.eq((W.request(p, "Drill", drillSeen(W, d))), true)
	local coins = d.coins
	H.eq((W.request(p, "Upgrade", kind, seen)), false) H.eq(d.coins, coins) H.eq(d.upgrades.Power, 0)
end)
H.finish("Doble compra")
