-- La tarjeta de la guía («Ir a vender») frente al salto y al joystick de Roblox en pantallas táctiles muy pequeñas.
-- Medidas de Codex en Play (25-12): a 480×244 el botón y el salto se pisaban 69×25; a 563×260, 69×9; a 480×270, la
-- tarjeta y el salto 70×9; a 320×480, la tarjeta y el joystick 62×29.
-- node pruebas/correr_ui.js mio hud:tarjeta_tactil
STUBS["shared/Talla"] = STUBS["shared/Talla"] or function() return { shape = function(parent) local p = make("Part"); p.Parent = parent; return p end } end
game.ReplicatedStorage = replicated
boot(true, Vector2.new(480, 244))
local Hud = load("client/Controllers/HudController")
local pedido = nil
Hud.goFromGuide = function(sitio) pedido = sitio end
local function hijo(root, name)
	for _, d in root and root:GetDescendants() or {} do if d.Name == name then return d end end
	return nil
end
local card = hijo(playerGui, "Objetivo")
local boton, barra, cifra, titulo = hijo(card, "Ruta"), hijo(card, "Barra"), hijo(card, "Cifra"), hijo(card, "Titulo")
local function caja(o) local x, y, w, h = real(o) return { x = x, y = y, w = w, h = h } end
local function pisa(a, b)
	local w = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
	local h = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
	return if w > 0 and h > 0 then string.format("%dx%d", w, h) else nil
end
local CASOS = {
	-- ancho, alto, joystick de tumbado en pantalla de pie, ¿cabe el botón?, ¿cabe la barra?
	{ 480, 244, false, false, true },
	{ 480, 270, false, false, true },
	{ 563, 260, false, false, true },
	{ 564, 260, false, true, true },
	{ 320, 480, false, true, true },
	{ 320, 480, true, false, false },
	{ 568, 320, false, true, true },
	{ 667, 375, false, true, true },
	{ 375, 667, false, true, true },
	{ 360, 800, false, true, true },
}
for _, c in CASOS do
	local nombre = string.format("%dx%d%s", c[1], c[2], if c[3] then " (joystick de tumbado)" else "")
	print("Tarjeta con «Ir a vender» · " .. nombre)
	setInput(true)
	setScreen(Vector2.new(c[1], c[2]))
	STICK_TUMBADO = c[3]
	placeTouch(true)
	load("client/Controllers/HudLayout").refresh()
	fire("QuestState", questState)
	fire("State", gameState({ bag = 25 }))
	advance(7) -- el aviso de «Mochila llena» ocupa un momento el sitio de la tarjeta
	check("la tarjeta pide vender", card.Visible and string.find(titulo.Text, "Vende", 1, true) ~= nil, titulo.Text)
	local t, salto, palanca = caja(card), caja(jump), caja(stick)
	check("no pisa el salto", pisa(t, salto) == nil, pisa(t, salto))
	check("no entra en el joystick", pisa(t, palanca) == nil, pisa(t, palanca))
	check("dentro de la pantalla", t.x >= 0 and t.x + t.w <= c[1] and t.y + t.h <= c[2], string.format("%d,%d %dx%d", t.x, t.y, t.w, t.h))
	check(if c[4] then "con su botón de 44" else "sin sitio para el botón, no sale", boton.Visible == c[4] and (not c[4] or caja(boton).h >= 44), tostring(boton.Visible))
	check(if c[5] then "con su barra" else "sin sitio ni para la barra", (barra.Visible and barra.Parent.Visible) == c[5])
	check("se puede tocar: 44 px o más", t.h >= 44 and t.w >= 44, t.h)
	pedido = nil
	if c[4] then boton.Activated:Fire() else card.Activated:Fire() end
	check(if c[4] then "el botón lleva a vender" else "la tarjeta entera lleva a vender", pedido == "Sell", tostring(pedido))
	if not c[4] and c[5] then
		check("y lo dice", string.find(cifra.Text, "Toca: ir a vender", 1, true) ~= nil, cifra.Text)
	end
	-- Sin atajo (picar), tocarla sigue abriendo Misiones.
	local antes = player:GetAttribute("AbrirMisiones") or 0
	fire("State", gameState({ bag = 3 }))
	advance(1)
	if not string.find(titulo.Text, "Vende", 1, true) then
		pedido = nil
		card.Activated:Fire()
		check("picando, tocarla abre Misiones", pedido == nil and (player:GetAttribute("AbrirMisiones") or 0) == antes + 1, tostring(pedido))
		local t2 = caja(card)
		check("picando, tampoco pisa nada", pisa(t2, salto) == nil and pisa(t2, palanca) == nil, tostring(pisa(t2, salto)) .. " " .. tostring(pisa(t2, palanca)))
	end
	-- Acabada la guía y con Setas cerrada: la puerta y lo que falta, sin estorbar tampoco.
	local q = table.clone(questState)
	q.npcs = { Bujia = { status = "active", step = 5, total = 10, goal = 1, progress = 0, text = "" } }
	fire("QuestState", q)
	local s = gameState({ bag = 3 })
	s.zones, s.capas = 1, { ["1"] = 1 }
	fire("State", s)
	advance(1)
	local t3 = caja(card)
	check("con Setas cerrada, su puerta", card.Visible and string.find(titulo.Text, "Abre el Bosque de Setas", 1, true) ~= nil, titulo.Text)
	check("y no pisa el salto ni el joystick", pisa(t3, salto) == nil and pisa(t3, palanca) == nil, tostring(pisa(t3, salto)) .. " " .. tostring(pisa(t3, palanca)))
end
-- Un error dentro de un módulo (render del HUD, por ejemplo) es un fallo, no un aviso.
check("ningún módulo da error por dentro", #ERRORS == 0, if ERRORS[1] then #ERRORS .. " · " .. string.sub(ERRORS[1], 1, 300) else nil)
print(string.format("\n%d bien, %d mal", passed, failed))
