-- Ventana «Cómo se juega» (AyudaPanel + Config/Ayuda): contenido, medidas y botones, con el código real.
os = setmetatable({ clock = function() return clock end }, { __index = os })
STUBS["client/Controllers/BujiaDialogue"] = function()
	return { start = function() end, say = function() end, format = function(text) return (text:gsub("%[%[PICAR%]%]", "Mantén el clic sobre una roca"):gsub("[{}]", "")) end }
end
moduleFor("client/Controllers/BujiaDialogue")
local Ayuda = load("shared/Config/Ayuda")
local robotState = make("RemoteEvent")
robotState.Name = "RobotState"
robotState.Parent = remotesFolder

print("Contenido")
local seen, long, icons = {}, {}, {}
for _, page in Ayuda.PAGINAS do
	for _, item in page.tira do
		if not ICON_NAMES[item[1]] then table.insert(icons, item[1]) end
	end
	for _, def in page.tarjetas do
		table.insert(seen, def.id)
		if not ICON_NAMES[def.icono] and not def.icono:find("^drill") then table.insert(icons, def.icono) end
		for _, text in def.frases do
			local plain = text:gsub("%[%[PICAR%]%]", "X"):gsub("[{}]", "")
			if select(2, plain:gsub("%S+", "")) > 7 then table.insert(long, plain) end
		end
	end
end
check("ocho tarjetas en dos páginas", #seen == 8 and #Ayuda.PAGINAS == 2, table.concat(seen, ","))
check("frases cortas (7 palabras como mucho)", #long == 0, table.concat(long, " | "))
check("todos los dibujos existen", #icons == 0, table.concat(icons, ","))
local state = { backpackCount = 7, backpackCapacity = 25, upgradeCosts = { Backpack = 30 }, nextDrillName = "Taladro de mano", nextDrillPrice = 60 }
check("mochila: cuánto cabe y cuánto cuesta más", Ayuda.dato("mochila", state) == "Caben 25. Con 30 monedas, 35.", Ayuda.dato("mochila", state))
state.upgradeCosts.Backpack = false
check("mochila al tope: con otro taladro", Ayuda.dato("mochila", state) == "Caben 25. Más, con otro taladro.", Ayuda.dato("mochila", state))
state.upgradeCosts.Backpack = 30
check("robots: monedas por minuto", Ayuda.dato("robots", state, 340.7) == "Ganan 340 monedas por minuto", Ayuda.dato("robots", state, 340.7))
check("sin robots lo dice", Ayuda.dato("robots", state, 0):find("ninguno") ~= nil)

print("Ventana")
local gui = newGui()
local went = {}
local ayuda = load("client/Controllers/AyudaPanel").create(gui, { ir = function(id) table.insert(went, id) end })
ayuda.render(state)
local function fits(label, w, h)
	local size = label.TextSize
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if label.TextScaled then size = math.min(limit and limit.MaxTextSize or 100, h) end
	local lines = 0
	for _, part in string.split((label.Text:gsub("<.->", "")), "\n") do
		lines += math.max(1, math.ceil((utf8.len(part) or #part) * size * 0.54 / w))
	end
	return label.TextScaled or lines * size * 1.12 <= h + 1, lines, size
end
for _, size in { { "ordenador", 1366, 768 }, { "portátil bajo", 1280, 620 }, { "móvil", 812, 375 }, { "móvil bajo", 568, 320 }, { "vertical", 375, 700 } } do
	setScreen(Vector2.new(size[2], size[3]))
	ayuda.open(1)
	advance(1)
	-- Con otro picando en la mina privada: no está en places, pero total sí lo cuenta (MinerService).
	robotState.OnClientEvent:Fire({ places = { { perMinute = 200 }, { perMinute = 140 } }, robots = {}, total = 360 })
	local root = ayuda.frame:FindFirstChild("Compacta")
	local small = root.Visible
	check(size[1] .. ": " .. (if small then "versión de móvil" else "versión grande"), small == (size[2] < 900))
	for page = 1, if small then 1 else 2 do
		if not small then ayuda.open(page) end
		local cards = {}
		for _, d in ayuda.frame:GetDescendants() do
			if string.find(d.Name, "^Tarjeta") and shown(d) then table.insert(cards, d) end
		end
		check(size[1] .. ": tarjetas a la vista", #cards == (if small then 8 else 4), tostring(#cards))
		local bad, hit = {}, {}
		for i, c in cards do
			for _, wrong in overlapsIn(c) do table.insert(bad, c.Name .. ": " .. wrong) end
			for _, wrong in outside(c) do table.insert(bad, c.Name .. ": " .. wrong) end
			for j = i + 1, #cards do
				if overlap(c, cards[j]) then table.insert(bad, c.Name .. " / " .. cards[j].Name) end
			end
			for _, name in { "Frases", "Dato" } do
				local label = c:FindFirstChild(name)
				local _, _, w, h = rect(label)
				local ok, lines = fits(label, w, h)
				if not ok then table.insert(bad, string.format("%s no cabe: %s (%d líneas en %dx%d)", name, label.Text:gsub("\n", " / "), lines, w, h)) end
			end
			local s = if small then 1 else ayuda.frame:FindFirstChildOfClass("UIScale").Scale
			local _, _, bw, bh = rect(c:FindFirstChild("Ir"))
			if bh * s < 43.5 or bw * s < 44 then table.insert(hit, c.Name) end
		end
		check(size[1] .. ": nada se pisa, se sale ni se corta", #bad == 0, table.concat(bad, " | "))
		check(size[1] .. ": botones que se tocan bien", #hit == 0, table.concat(hit, ","))
	end
	local fact
	for _, d in ayuda.frame:GetDescendants() do
		if d.Name == "Tarjetarobots" and shown(d) then fact = d:FindFirstChild("Dato").Text end
	end
	if small then check(size[1] .. ": suma lo de todas las minas, también la privada", fact == "Ganan 360 monedas por minuto", tostring(fact)) end
	ayuda.frame.Visible = false
	advance(0.5)
end
setScreen(Vector2.new(1366, 768))
ayuda.open(1)
advance(1)
for _, d in ayuda.frame:GetDescendants() do
	if d.Name == "Tarjetamochila" and shown(d) then d:FindFirstChild("Ir").Activated:Fire() end
end
advance(1)
check("su botón te lleva y cierra la ventana", went[1] == "mochila" and not ayuda.frame.Visible, table.concat(went, ","))

-- Pestaña LECCIONES: las de la guía (Config/GuiaCapitulos), con lo que les da BujiaGuia.capitulos().
print("Lecciones")
local Capitulos = load("shared/Config/GuiaCapitulos")
local COMO = {
	picar = { "hecho", "OTRA VEZ" }, vender = { "hecho", "OTRA VEZ" }, mejorar = { "hecho", "OTRA VEZ" }, ayudantes = { "listo", "SEGUIR" },
	cuevas = { "marcha", "SALTAR", "Ahora: ¡Vacía la capa!" }, viaje = { "listo", "EMPEZAR" }, minas = { "cerrado", nil, "Compra antes un ayudante" },
	mecas = { "listo", "EMPEZAR" }, tuMeca = { "cerrado", nil, "Te faltan 14.89K monedas" },
}
local function filas(sin)
	local out = {}
	for _, cap in Capitulos.LISTA do
		local c = COMO[cap.id]
		if not (sin and sin[cap.id]) then
			table.insert(out, { id = cap.id, icono = Capitulos.icono(cap), titulo = cap.titulo, como = c[1], boton = c[2], texto = c[3] or cap.frase })
		end
	end
	return out
end
local quitadas, pedidas = nil, {}
local gui2 = newGui()
local guia = load("client/Controllers/AyudaPanel").create(gui2, {
	ir = function() end, lecciones = function() return filas(quitadas) end,
	leccion = function(id)
		table.insert(pedidas, id .. (if COMO[id][2] == "SALTAR" then "" else ":" .. tostring(VENTANA_ABIERTA())))
		if COMO[id][2] == "SALTAR" then COMO[id] = { "hecho", "OTRA VEZ" } end
	end,
})
function VENTANA_ABIERTA() return guia.frame.Visible end
guia.render(state)
local function vistas(prefijo)
	local out = {}
	for _, d in guia.frame:GetDescendants() do
		if string.find(d.Name, prefijo) and shown(d) then table.insert(out, d) end
	end
	return out
end
for _, size in { { "ordenador", 1366, 768 }, { "portátil bajo", 1280, 620 }, { "móvil", 812, 375 }, { "móvil 480x270", 480, 270 }, { "móvil bajo", 568, 320 }, { "vertical", 375, 700 }, { "vertical estrecho", 320, 480 } } do
	setScreen(Vector2.new(size[2], size[3]))
	guia.open(3)
	advance(1)
	local small = guia.frame:FindFirstChild("Compacta").Visible
	local rows = vistas("^Leccion%l")
	check(size[1] .. ": las nueve lecciones", #rows == 9, tostring(#rows))
	local bad = {}
	for i, c in rows do
		local id = string.sub(c.Name, 8)
		for _, wrong in overlapsIn(c) do table.insert(bad, c.Name .. ": " .. wrong) end
		for _, wrong in outside(c) do table.insert(bad, c.Name .. ": " .. wrong) end
		if not small then
			local page = c.Parent
			local _, y, _, h = rect(c)
			local _, py, _, ph = rect(page)
			if y + h > py + ph + 1 then table.insert(bad, c.Name .. " se sale por abajo") end
		end
		for j = i + 1, #rows do
			if overlap(c, rows[j]) then table.insert(bad, c.Name .. " / " .. rows[j].Name) end
		end
		local label = c:FindFirstChild("Texto")
		local _, _, w, h = rect(label)
		local ok, lines = fits(label, w, h)
		if not ok then table.insert(bad, string.format("no cabe «%s» (%d líneas en %dx%d)", label.Text, lines, w, h)) end
		local boton = c:FindFirstChild("Hacer")
		if boton.Visible ~= (COMO[id][2] ~= nil) then table.insert(bad, c.Name .. ": botón " .. tostring(boton.Visible)) end
		local s = if small then 1 else guia.frame:FindFirstChildOfClass("UIScale").Scale
		local _, _, bw, bh = rect(boton)
		if bh * s < 43.5 or bw * s < 44 then table.insert(bad, c.Name .. ": botón pequeño") end
	end
	check(size[1] .. ": nada se pisa, se sale ni se corta", #bad == 0, table.concat(bad, " | "))
	if small then
		local lista = guia.frame:FindFirstChild("Lista", true)
		local saltos = vistas("^Salto%d")
		check(size[1] .. ": tres botones para saltar a cada parte", #saltos == 3, tostring(#saltos))
		local malos = {}
		for i, b in saltos do
			local _, y, w, h = rect(b)
			local _, ly = rect(lista)
			if w < 44 or h < 43.5 or y + h > ly then table.insert(malos, b.Name .. string.format(" %dx%d", w, h)) end
			for _, wrong in outside(b.Parent) do table.insert(malos, wrong) end
			for _, o in { guia.frame:FindFirstChild("CerrarCompacta", true), guia.frame:FindFirstChild("TituloCompacto", true) } do
				if o and shown(o) and overlap(b, o) then table.insert(malos, b.Name .. " / " .. o.Name) end
			end
			for j = i + 1, #saltos do if overlap(b, saltos[j]) then table.insert(malos, b.Name .. " / " .. saltos[j].Name) end end
		end
		check(size[1] .. ": se tocan bien y no pisan nada", #malos == 0, table.concat(malos, " | "))
		check(size[1] .. ": abre ya en las lecciones", lista.CanvasPosition.Y > 200, tostring(lista.CanvasPosition.Y))
		local abajo = lista.CanvasPosition.Y
		guia.frame:FindFirstChild("Salto1", true).Activated:Fire()
		advance(0.5)
		check(size[1] .. ": el primero vuelve arriba", lista.CanvasPosition.Y == 0, tostring(lista.CanvasPosition.Y))
		guia.frame:FindFirstChild("Salto3", true).Activated:Fire()
		advance(0.5)
		check(size[1] .. ": y el tercero baja a las lecciones", lista.CanvasPosition.Y == abajo, tostring(lista.CanvasPosition.Y))
	end
	guia.frame.Visible = false
	advance(0.5)
end
local function leccion(id)
	for _, d in vistas("^Leccion" .. id .. "$") do return d end
	return nil
end
local function txt(id) local r = leccion(id) return r and r:FindFirstChild("Texto").Text or "" end
for _, size in { { "ordenador", 1366, 768 }, { "móvil", 812, 375 } } do
	COMO.cuevas = { "marcha", "SALTAR", "Ahora: ¡Vacía la capa!" }
	table.clear(pedidas)
	setScreen(Vector2.new(size[2], size[3]))
	guia.open(3)
	advance(1)
	check(size[1] .. ": la que está en marcha lo dice", txt("cuevas") == "Ahora: ¡Vacía la capa!", txt("cuevas"))
	check(size[1] .. ": la cerrada dice qué falta", txt("tuMeca") == "Te faltan 14.89K monedas", txt("tuMeca"))
	leccion("cuevas"):FindFirstChild("Hacer").Activated:Fire()
	advance(1)
	check(size[1] .. ": SALTAR deja la ventana abierta y la da por hecha", guia.frame.Visible and pedidas[1] == "cuevas" and txt("cuevas") ~= "Ahora: ¡Vacía la capa!", table.concat(pedidas, ","))
	leccion("viaje"):FindFirstChild("Hacer").Activated:Fire()
	advance(1)
	check(size[1] .. ": EMPEZAR cierra antes de empezar", not guia.frame.Visible and pedidas[2] == "viaje:false", table.concat(pedidas, ","))
end
-- Sin el lote de mecas ni el de minas privadas: siete, sin huecos.
quitadas = { mecas = true, tuMeca = true, minas = true }
setScreen(Vector2.new(1366, 768))
guia.open(3)
advance(1)
local menos = vistas("^Leccion%l")
check("sin mecas ni minas privadas quedan seis", #menos == 6, tostring(#menos))
quitadas = nil

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
