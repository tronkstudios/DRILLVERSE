-- node pruebas/correr_ui.js mio pruebas/ui/doble_compra.luau
-- Un toque, un cobro (josemi, 25-12): 960 monedas, taladro inicial y seis capas; dos toques a 180 ms y respuesta a los
-- 550 ms. DrillShop, Inventory y CompraTaller de verdad; el servidor es un doble con el mismo contrato que GameService
-- (el manejador de verdad se prueba en qa_doble_compra.luau). El mando pulsa por el mismo Activated que el dedo y el ratón.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local Drills = load("shared/Config/Drills")
local Upgrades = load("shared/Config/Upgrades")
local Formulas = load("shared/Formulas")
local NumberFormat = load("shared/NumberFormat")
STUBS["client/Controllers/Toasts"] = function() return { show = function() end } end
moduleFor("client/Controllers/Toasts")

-- GameService manda el estado antes de contestar (syncNow y luego la respuesta): por la red puede llegar mucho antes.
-- josemi, 25-12: estado a los 80 ms, segundo toque a los 180 y respuesta a los 550; salían Mochila 5400/nivel 0 y
-- 5670/nivel 1. Y también con estado a los 160 ms, toque a los 180 y respuesta a los 210.
-- ESTADO = cuándo llega el estado nuevo, ESPERA = cuándo llega la respuesta: todo se pasa con los tres tiempos.
local ESPERA, ESTADO = 0.55, 0.55
local partida, pedidos, modo, ventanas = nil, {}, "bien", {}
local function foto()
	local p = partida
	local s = {
		coins = p.coins, drill = p.drill, zones = 1, capas = { ["1"] = 6 }, multiplier = 1, sellBonus = 1, hitsPerSecond = 4, backpackCount = 0, backpackCapacity = 25, backpackNext = 35,
		miners = {}, mine = { Level = 0 }, mineCosts = {}, tuercas = 0, tickets = 0, boosts = {}, leap = false, backpack = {}, upgrades = table.clone(p.upgrades), upgradeCosts = {}, upgradeCaps = {},
		drillName = Drills[p.drill].name, power = Drills[p.drill].power,
	}
	for kind in Upgrades do
		s.upgradeCosts[kind] = Formulas.upgradeCost(p, kind) or nil
		s.upgradeCaps[kind] = Formulas.upgradeCap(p, kind)
	end
	return s
end
local function manda() for _, v in ventanas do v.render(foto()) end end
local function servidor(accion, que, visto)
	local p = partida
	if type(visto) ~= "table" then return false end
	if accion == "Drill" then
		local d = Drills[p.drill + 1]
		if not d or que ~= d.id or visto.precio ~= d.price or p.coins < d.price then return false end
		p.coins -= d.price p.drill += 1 p.upgrades.Power, p.upgrades.Speed = 0, 0
		return true
	end
	local precio = Formulas.upgradeCost(p, que)
	if not precio or visto.precio ~= precio or visto.nivel ~= p.upgrades[que] or p.coins < precio then return false end
	p.coins -= precio p.upgrades[que] += 1
	return true
end
local function request(accion, que, visto, hecho)
	table.insert(pedidos, { accion, que, visto })
	if modo == "mudo" then return end
	local comoVa, tarda = modo, ESPERA
	task.delay(ESTADO, function()
		local ok = comoVa ~= "falla" and servidor(accion, que, visto)
		manda()
		if comoVa == "cobra y calla" then return end -- la respuesta se pierde
		if tarda <= ESTADO then
			if hecho then hecho(ok) end
		else
			task.delay(tarda - ESTADO, function() if hecho then hecho(ok) end end)
		end
	end)
end
local shop = load("client/Controllers/DrillShop").create(newGui(), { request = request })
local inventory = load("client/Controllers/Inventory").create(newGui(), { request = request, ampliar = function() end })
ventanas = { shop, inventory }
local completa, compacta = shop.frame:FindFirstChild("Completa"), shop.frame:FindFirstChild("Compacta")

local function marca(root, clave)
	for _, d in root:GetDescendants() do if d:IsA("GuiButton") and d:GetAttribute("Tutorial") == clave then return d end end
end
local function dentro(root, nombre)
	for _, d in root:GetDescendants() do if d.Name == nombre and d:IsA("Frame") then return d end end
end
local function boton(root) return root:FindFirstChildWhichIsA("TextButton") end
local function empieza(coins, drill, modoNuevo)
	shop.frame.Visible = false
	inventory.frame.Visible = false
	advance(6) -- nada pendiente de la prueba anterior
	partida = { coins = coins, drill = drill or 1, upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0, Botas = 0 } }
	pedidos, modo = {}, modoNuevo or "bien"
	manda()
end
-- Los sitios desde los que se compra el taladro.
local PC, MOVIL = Vector2.new(1366, 768), Vector2.new(480, 270)
local SITIOS = {
	{ "botón superior (PC)", PC, function() shop.open("Buy") return boton(dentro(completa, "Siguiente")) end },
	{ "tarjeta (PC)", PC, function() shop.open("Buy") return marca(completa, "buy") end },
	{ "móvil 480x270", MOVIL, function() shop.open("Buy") return marca(compacta, "buy") end },
	{ "móvil de pie 375x700", Vector2.new(375, 700), function() shop.open("Buy") return marca(compacta, "buy") end },
	{ "mochila, pestaña TALADROS", PC, function()
		inventory.open(1)
		advance(0.5)
		for _, d in inventory.frame:GetDescendants() do -- la tarjeta del taladro 2
			if d:IsA("GuiButton") and shown(d) and textOf(d):find(Drills[2].name, 1, true) then d.Activated:Fire() break end
		end
		advance(0.1)
		for _, d in inventory.frame:GetDescendants() do if d:IsA("GuiButton") and shown(d) and textOf(d):find("COMPRAR", 1, true) then return d end end
	end },
}
local function abre(sitio)
	setScreen(sitio[2])
	local b = sitio[3]()
	flush()
	advance(0.6)
	return b
end

for _, tiempos in { { 0.55, 0.55 }, { 0.08, 0.55 }, { 0.16, 0.21 } } do
ESTADO, ESPERA = tiempos[1], tiempos[2]
local cuando = string.format(" · estado %d ms, respuesta %d ms", ESTADO * 1000, ESPERA * 1000)
for _, sitio in SITIOS do
	print("Taladro · " .. sitio[1] .. cuando)
	empieza(960)
	local b = abre(sitio)
	check("el botón enseña 60", b ~= nil and textOf(b):find("60", 1, true) ~= nil, b and textOf(b))
	b.Activated:Fire()
	advance(0.05)
	check("mientras espera ya no ofrece comprar", not textOf(b):find("60", 1, true), textOf(b))
	advance(0.13)
	check("tampoco el siguiente, aunque el estado ya haya llegado", not textOf(b):find("900", 1, true), textOf(b))
	b.Activated:Fire() -- a 180 ms
	check("dos toques, una petición", #pedidos == 1, tostring(#pedidos))
	check("con el id y el precio que enseñaba", pedidos[1][2] == 2 and type(pedidos[1][3]) == "table" and pedidos[1][3].precio == 60)
	advance(ESPERA + 0.05 - 0.18) -- recién contestado, con el taladro de 900 a la vista
	b.Activated:Fire()
	advance(0.1)
	b.Activated:Fire()
	advance(1)
	check("ni el toque que llega con el precio recién cambiado: quedan 900 y el taladro 2", partida.coins == 900 and partida.drill == 2 and #pedidos == 1, string.format("%d monedas, taladro %d, %d peticiones", partida.coins, partida.drill, #pedidos))

	empieza(960, 1, "falla")
	b = abre(sitio)
	b.Activated:Fire()
	advance(1)
	check("si falla, el botón vuelve a ofrecerlo", textOf(b):find("60", 1, true) ~= nil and partida.coins == 960, textOf(b))
	modo = "bien"
	b.Activated:Fire()
	advance(1)
	check("y se puede comprar", #pedidos == 2 and partida.coins == 900 and partida.drill == 2, string.format("%d peticiones, %d monedas", #pedidos, partida.coins))

	empieza(960, 1, "mudo")
	b = abre(sitio)
	b.Activated:Fire()
	advance(3)
	b.Activated:Fire()
	check("sin respuesta, espera", #pedidos == 1, tostring(#pedidos))
	advance(1.5)
	check("y al rato vuelve a ofrecerlo", textOf(b):find("60", 1, true) ~= nil, textOf(b))
	modo = "bien"
	b.Activated:Fire()
	advance(1)
	check("y compra una sola vez", #pedidos == 2 and partida.coins == 900 and partida.drill == 2, string.format("%d peticiones, %d monedas", #pedidos, partida.coins))
end

print("De una ventana a otra" .. cuando)
empieza(960)
abre(SITIOS[1]).Activated:Fire()
shop.frame.Visible = false
abre(SITIOS[2]).Activated:Fire()
check("el botón superior y la tarjeta comparten la espera", #pedidos == 1, tostring(#pedidos))
advance(1)
check("un cobro", partida.coins == 900 and partida.drill == 2)
advance(2)
local b = abre(SITIOS[1])
check("con 900 y viéndolo, el siguiente sí se compra", textOf(b):find("900", 1, true) ~= nil, textOf(b))
b.Activated:Fire()
advance(1)
check("0 monedas y taladro 3", partida.coins == 0 and partida.drill == 3 and #pedidos == 2, string.format("%d monedas, taladro %d", partida.coins, partida.drill))

for _, caso in { { "PC", PC, completa }, { "móvil 480x270", MOVIL, compacta } } do
	for _, kind in { "Backpack", "Power", "Speed", "Luck", "Botas" } do
		print("Mejora " .. kind .. " · " .. caso[1] .. cuando)
		local function abreMejoras()
			setScreen(caso[2])
			shop.open("Upgrade")
			flush()
			advance(0.6)
			for _, d in caso[3]:GetDescendants() do -- su fila
				if d.__props.ClassName == "TextLabel" and string.find(d.Text, Upgrades[kind].name .. "  ·  Nv.", 1, true) then return boton(d.Parent) end
			end
		end
		empieza(12000, 5) -- la partida de josemi: Mochila de 5.400
		local precio = Formulas.upgradeCost(partida, kind)
		local m = abreMejoras()
		check("enseña su precio", m ~= nil and textOf(m):find(NumberFormat(precio), 1, true) ~= nil, m and textOf(m))
		m.Activated:Fire()
		advance(0.18)
		check("mientras espera no enseña precio", textOf(m) == "Comprando…", textOf(m))
		m.Activated:Fire()
		check("dos toques, una petición con nivel y precio", #pedidos == 1 and type(pedidos[1][3]) == "table" and pedidos[1][3].precio == precio and pedidos[1][3].nivel == 0, tostring(#pedidos))
		advance(ESPERA + 0.05 - 0.18) -- recién contestado, con el precio nuevo recién puesto
		m.Activated:Fire()
		advance(1)
		check("un nivel y un cobro", partida.coins == 12000 - precio and partida.upgrades[kind] == 1 and #pedidos == 1, string.format("%d monedas, nivel %d", partida.coins, partida.upgrades[kind]))
		partida.coins = 1e6
		manda()
		m.Activated:Fire()
		advance(1)
		check("el nivel siguiente, con su precio a la vista, sí", partida.upgrades[kind] == 2, tostring(partida.upgrades[kind]))

		-- Falla: el botón vuelve a ofrecer lo mismo, y el reintento cobra una vez.
		empieza(12000, 5, "falla")
		m = abreMejoras()
		m.Activated:Fire()
		advance(0.18)
		m.Activated:Fire()
		check("mientras no contesta que no, tampoco se repite", #pedidos == 1, tostring(#pedidos))
		advance(0.5)
		check("si falla, vuelve a ofrecerla", textOf(m):find(NumberFormat(precio), 1, true) ~= nil and partida.coins == 12000, textOf(m))
		modo = "bien"
		m.Activated:Fire()
		advance(0.18)
		m.Activated:Fire()
		advance(1)
		check("y el reintento cobra una vez", #pedidos == 2 and partida.coins == 12000 - precio and partida.upgrades[kind] == 1, string.format("%d peticiones, %d monedas", #pedidos, partida.coins))

		-- Cobra y la respuesta se pierde: frenada hasta el límite, y luego se ofrece el nivel siguiente.
		empieza(1e6, 5, "cobra y calla")
		m = abreMejoras()
		m.Activated:Fire()
		advance(2)
		m.Activated:Fire()
		check("sin respuesta sigue frenada, aunque el estado haya llegado", #pedidos == 1 and textOf(m) == "Comprando…", string.format("%d, %s", #pedidos, textOf(m)))
		advance(2.2)
		local siguiente = Formulas.upgradeCost(partida, kind)
		check("al límite ofrece el nivel siguiente, con su precio", textOf(m):find(NumberFormat(siguiente), 1, true) ~= nil, textOf(m))
		check("con un solo cobro", partida.upgrades[kind] == 1 and partida.coins == 1e6 - precio, tostring(partida.upgrades[kind]))
	end
end
end
-- De la mochila al taller, o al revés, con la compra a medias: los dos botones esperan, y si se rechaza o vence la
-- espera, los dos vuelven a ofrecerla (josemi, 25-12: el segundo se quedaba en «Comprando…»).
ESTADO, ESPERA = 0.16, 0.21
for _, par in { { 5, 1 }, { 5, 2 }, { 1, 5 }, { 2, 5 }, { 5, 3 }, { 3, 5 }, { 5, 4 }, { 4, 5 } } do
	local uno, otro = SITIOS[par[1]], SITIOS[par[2]]
	for _, caso in { "falla", "mudo", "cobra y calla" } do
		print(string.format("De %s a %s · %s", uno[1], otro[1], caso))
		empieza(960, 1, caso)
		-- Las dos ventanas ya abiertas y pintadas antes de pedir: lo que se ve en la segunda no lo arregla abrirla.
		setScreen(par[1] == 5 and otro[2] or uno[2])
		if caso ~= "falla" then ESPERA = 0.21 end
		local primero = uno[3]()
		flush() advance(0.6)
		check("la primera la ofrece", primero ~= nil and textOf(primero):find("60", 1, true) ~= nil, primero and textOf(primero))
		primero.Activated:Fire()
		advance(0.05)
		local segundo
		if par[2] == 5 then
			inventory.open(1)
			flush() advance(0.05)
			for _, d in inventory.frame:GetDescendants() do
				if d:IsA("GuiButton") and shown(d) and textOf(d):find("Comprando", 1, true) then segundo = d end
			end
			if not segundo then -- la ficha abre por el taladro que llevas: se elige el siguiente
				for _, d in inventory.frame:GetDescendants() do
					if d:IsA("GuiButton") and shown(d) and textOf(d):find(Drills[2].name, 1, true) then d.Activated:Fire() break end
				end
				advance(0.02)
				for _, d in inventory.frame:GetDescendants() do
					if d:IsA("GuiButton") and shown(d) and textOf(d):find("Comprando", 1, true) then segundo = d end
				end
			end
		else
			segundo = otro[3]()
			flush() advance(0.05)
		end
		check("la segunda espera con ella", segundo ~= nil and textOf(segundo):find("Comprando", 1, true) ~= nil, segundo and textOf(segundo))
		if segundo then
			segundo.Activated:Fire()
			check("y no pide otra", #pedidos == 1, tostring(#pedidos))
			advance(if caso == "falla" then 0.3 else 4.2)
			if caso == "cobra y calla" and par[2] ~= 5 then -- comprado el taladro, el taller se ha apartado solo: se vuelve a abrir
				segundo = otro[3]()
				flush() advance(0.05)
			end
			local precio = if caso == "cobra y calla" then "900" else "60"
			if (par[2] == 5 or par[2] == 2) and caso == "cobra y calla" then -- la ficha y la tarjeta siguen en el taladro comprado
				check("al vencer, la ficha ya no espera", not textOf(segundo):find("Comprando", 1, true), textOf(segundo))
			else
				check("al soltarse, la segunda vuelve a ofrecerla", textOf(segundo):find(precio, 1, true) ~= nil, textOf(segundo))
			end
			if caso ~= "cobra y calla" then
				modo = "bien"
				segundo.Activated:Fire()
				advance(1.5)
				check("y desde ella se compra una vez", #pedidos == 2 and partida.coins == 900 and partida.drill == 2, string.format("%d peticiones, %d monedas", #pedidos, partida.coins))
			end
		end
	end
end
print("Una respuesta que llega tarde")
ESTADO, ESPERA = 0.08, 0.55
empieza(1e6, 5)
setScreen(PC)
shop.open("Upgrade")
flush()
advance(0.6)
local tardona = marca(completa, "mochila")
ESPERA = 4.6 -- la primera contesta después del límite
tardona.Activated:Fire()
advance(4.2)
check("pasado el límite se puede pedir el nivel siguiente", textOf(tardona) ~= "Comprando…", textOf(tardona))
ESPERA = 1.5
tardona.Activated:Fire()
advance(0.5) -- a 4,7 s: ha llegado la respuesta vieja, y la nueva todavía no
tardona.Activated:Fire()
check("la respuesta vieja no suelta el freno de la nueva", #pedidos == 2 and textOf(tardona) == "Comprando…", string.format("%d, %s", #pedidos, textOf(tardona)))
advance(3)
check("dos compras, dos niveles", partida.upgrades.Backpack == 2 and #pedidos == 2, tostring(partida.upgrades.Backpack))
ESPERA = 0.55
print("El taladro frena al taladro, y nada más")
empieza(1e9, 5)
shop.open("Buy")
flush()
advance(0.6)
boton(dentro(completa, "Siguiente")).Activated:Fire()
advance(0.1)
shop.open("Upgrade")
flush()
advance(0.05)
marca(completa, "mochila").Activated:Fire()
check("con el taladro pedido, la mejora sale", #pedidos == 2 and pedidos[2][1] == "Upgrade", tostring(#pedidos))
advance(0.05)
marca(completa, "mochila").Activated:Fire()
check("y cada una con su freno", #pedidos == 2, tostring(#pedidos))
advance(2)
check("un taladro y un nivel", partida.drill == 6 and partida.upgrades.Backpack == 1, string.format("taladro %d, nivel %d", partida.drill, partida.upgrades.Backpack))
print("Sin monedas")
for _, sitio in SITIOS do
	empieza(59)
	local corto = abre(sitio)
	if corto then corto.Activated:Fire() end
	advance(1)
	check(sitio[1] .. ": con 59 no se pide nada", corto ~= nil and #pedidos == 0 and partida.coins == 59, tostring(#pedidos))
end
print("Dos mejoras distintas no se estorban")
empieza(1e6, 5)
setScreen(PC)
shop.open("Upgrade")
flush()
advance(0.6)
marca(completa, "mochila").Activated:Fire()
marca(completa, "botas").Activated:Fire()
advance(1)
check("una de cada", partida.upgrades.Backpack == 1 and partida.upgrades.Botas == 1 and #pedidos == 2, tostring(#pedidos))

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
