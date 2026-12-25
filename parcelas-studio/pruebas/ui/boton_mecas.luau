-- Botón MECAS del juego: abre el hangar de verdad (HangarController), sale a su tiempo y avisa cuando te llega.
-- node pruebas/correr_ui.js mio hud:boton_mecas
STUBS["shared/Talla"] = STUBS["shared/Talla"] or function() return { shape = function(parent) local p = make("Part"); p.Parent = parent; return p end } end
game.ReplicatedStorage = replicated
moduleFor("client/Controllers/HangarController")
boot(false, Vector2.new(1280, 720))
local Hangar = load("client/Controllers/HangarController")
local abre, veces, desde = Hangar.abrir, 0, nil
Hangar.abrir = function(origen, ...) veces += 1 desde = origen return abre(origen, ...) end
local lado = playerGui:FindFirstChild("DrillverseHUD"):FindFirstChild("Accesos")
local boton = lado:FindFirstChild("Mecas")
local function con(drill, atributos)
	for _, n in { "MecaNivel", "MecaProgreso", "MecaObra", "MecaPrecio" } do player:SetAttribute(n, atributos[n]) end
	local s = gameState({ coins = 100 })
	s.drill = drill
	fire("State", s)
	advance(1)
end
local function aviso() local a = boton:FindFirstChild("Llena") return if a and a.Visible then a.Text else "" end
check("existe, con su dibujo y su nombre", boton ~= nil and string.find(textOf(boton), "Mecas", 1, true) ~= nil, boton and textOf(boton))
con(3, {})
check("sin mecas en el juego, no sale", not boton.Visible)
con(1, { MecaNivel = 0, MecaPrecio = 15000, MecaProgreso = 0 })
check("con el primer taladro, todavía no", not boton.Visible)
con(2, { MecaNivel = 0, MecaPrecio = 15000, MecaProgreso = 0.4 })
check("con el segundo taladro, sale", boton.Visible and aviso() == "", aviso())
con(2, { MecaNivel = 0, MecaPrecio = 15000, MecaProgreso = 1 })
check("cuando te llega, lo dice", aviso() == "¡TE LLEGA!", aviso())
player:SetAttribute("MecaObra", "1")
advance(0.3)
check("mientras lo montan, no insiste", aviso() == "", aviso())
con(1, { MecaNivel = 1, MecaPrecio = 60000, MecaProgreso = 0.1 })
check("quien ya tiene uno lo ve siempre", boton.Visible)
for _, p in { { false, 1280, 720 }, { true, 800, 360 }, { true, 375, 667 } } do
	setInput(p[1])
	setScreen(Vector2.new(p[2], p[3]))
	placeTouch(p[1])
	load("client/Controllers/HudLayout").refresh()
	advance(0.5)
	if p[1] then player:SetAttribute("MenuAbierto", true) advance(0.5) end
	local nombre = p[2] .. "x" .. p[3]
	local x, y, w, h = real(boton)
	check(nombre .. ": se ve entero y mide 44 o más", shownReal(boton) and x >= 0 and y >= 0 and x + w <= p[2] and y + h <= p[3] and w >= 44 and h >= 44, string.format("%d,%d %dx%d", x, y, w, h))
	veces = 0
	boton.Activated:Fire()
	advance(1)
	local gui = playerGui:FindFirstChild("HangarDeMecas")
	local marco = gui and gui:FindFirstChild("Mecas", true)
	check(nombre .. ": un toque abre el hangar", veces == 1 and desde == "hud" and marco ~= nil and marco.Visible, tostring(marco and marco.Visible))
	check(nombre .. ": y cierra la bandeja", player:GetAttribute("MenuAbierto") == nil)
	Hangar.cerrar()
	advance(1.5)
	check(nombre .. ": al cerrar vuelve el juego", marco ~= nil and not marco.Visible and player:GetAttribute("VentanaCentro") == nil, tostring(player:GetAttribute("VentanaCentro")))
end
-- Un error dentro de un módulo (render del HUD, por ejemplo) es un fallo, no un aviso.
check("ningún módulo da error por dentro", #ERRORS == 0, if ERRORS[1] then #ERRORS .. " · " .. string.sub(ERRORS[1], 1, 300) else nil)
print(string.format("\n%d bien, %d mal", passed, failed))
