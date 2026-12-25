-- node pruebas/guia.js [mio|base]          todo: la partida seguida y cada forma de reabrirla, con un cliente nuevo
-- node pruebas/correr_ui.js mio hud:guia_ayudante    solo la partida seguida (ESCENARIO=nombre para una reapertura)
-- El fallo que josemi reprodujo en Play el 25-12: 19 monedas, mochila 7/25 (≈11), Minibot a 44, y la guía decía
-- «¡Elige tu robot! / ¡Toca ROBOTS!» con Bujía ya despedida. Aquí corre la guía de verdad (GuideController,
-- BujiaGuia, BujiaDialogue y Spotlight) con el HUD entero y se le mandan los mismos estados que manda el
-- servidor: completos, a trozos (sin `miners`), al reabrir y al cambiar de zona.
-- Qué NO comprueba: el 3D, la red ni un mando real.

------------------------------------------------------------------ DOBLES QUE FALTAN
os = setmetatable({ clock = function() return clock end }, { __index = os })
game.ReplicatedStorage = replicated
STUBS["shared/Talla"] = function()
	return { shape = function(parent, name, _, size, cf)
		local p = make("Part")
		p.Name, p.Size, p.CFrame, p.Position = name, size, cf, cf.Position
		p.Parent = parent
		return p
	end }
end
STUBS["client/Controllers/IntroController"] = function() return { isRunning = function() return false end } end
moduleFor("client/Controllers/IntroController")
workspace.WorldToScreenPoint = nil
camera.WorldToScreenPoint = function(_, p) return Vector3.new(SCREEN.X / 2 + p.X * 0, SCREEN.Y / 2, 0), true end
IS.Model = IS.Model or {}
I.GetBoundingBox = function(self) return self:GetPivot(), Vector3.new(2, 3, 2) end
-- Una pieza colocada solo con Position también tiene CFrame, como en Roblox.
local rawIndex = I.__index
I.__index = function(self, key)
	local value = rawIndex(self, key)
	if key == "CFrame" and value == nil then
		local at = rawIndex(self, "Position")
		return CFrame.new(if typeof(at) == "Vector3" then at else Vector3.new())
	end
	return value
end
-- En Roblox cada función conectada a un remoto recibe su propia copia de la tabla: lo que rellena el HUD no
-- lo ve la guía. (Con la tabla compartida del doble, este fallo quedaba escondido.)
local function copia(t)
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in t do
		out[k] = copia(v)
	end
	return out
end
local function reparte(name, value)
	for _, h in table.clone(remotesFolder:WaitForChild(name).OnClientEvent.handlers) do
		local ok, err = pcall(h, copia(value))
		if not ok then
			note(name .. ": " .. tostring(err))
		end
	end
end

local Tutorial = load("shared/Config/Tutorial")
local Miners = load("shared/Config/Miners")
local Formulas = load("shared/Formulas")
local PRECIO = Formulas.minerPrice(Miners.byId.Minibot, { zones = 1 })

------------------------------------------------------------------ MUNDO: PRADERA CON ROCAS, PUESTO Y ROBOT
local centro = Fields[1].center
local map = make("Model")
map.Name = "Map"
map.Parent = workspace
local function pieza(name, position, parent)
	local p = make("Part")
	p.Name, p.Position, p.CFrame, p.Size = name, position, CFrame.new(position), Vector3.new(4, 4, 4)
	p.Parent = parent or map
	return p
end
local roca = pieza("Roca", centro + Vector3.new(18, 2, 0))
roca:AddTag("Rock")
local puesto = pieza("PuestoVender", centro + Vector3.new(60, 2, 30))
puesto:SetAttribute("Shop", "Sell")
local robots = make("Folder")
robots.Name = "Miners"
robots.Parent = workspace
local function robotMio()
	local m = make("Model")
	m.Name = "Minibot"
	m:SetAttribute("OwnerId", player.UserId)
	m:SetAttribute("Mina", 1)
	m.Pivot = CFrame.new(centro + Vector3.new(-20, 2, 10))
	local p = make("Part")
	p.Name = "Cuerpo"
	p.Parent = m
	m.PrimaryPart = p
	m.Parent = robots
	return m
end

------------------------------------------------------------------ ESTADOS COMO LOS DEL SERVIDOR
local guiaRemote = make("RemoteEvent")
guiaRemote.Name = "GuiaBujia"
local ENVIADO = {}
rawset(guiaRemote, "FireServer", function(_, action) table.insert(ENVIADO, action) end)
guiaRemote.Parent = replicated

-- o: coins, piedras (n.º), valor (de todas), drill, zones, robots (trabajando), vendido, precio
--   parcial = true: sin `miners`, como manda GameService.syncNow cuando no ha cambiado
--   viejo = true: servidor sin robotPrice (el del punto 1)
local function estado(o)
	local s = gameState({ coins = o.coins, bag = o.piedras or 0 })
	s.drill, s.zones, s.multiplier, s.sellBonus = o.drill or 2, o.zones or 1, 1, 1
	s.drillName = Drills[s.drill].name
	s.nextDrillName, s.nextDrillPrice = Drills[s.drill + 1].name, Drills[s.drill + 1].price
	s.backpack = if (o.piedras or 0) > 0 then { { name = "Piedra", value = (o.valor or o.piedras) / o.piedras, normal = o.piedras, shiny = 0 } } else {}
	s.minerCount = o.robots or 0
	s.cargaRobots = { units = o.carga or 0, capacity = 12, sold = o.vendido or 0, trips = if (o.vendido or 0) > 0 then 1 else 0, delivering = 0 }
	s.upgrades.Backpack, s.upgradeCosts.Backpack = 0, 40
	local precio = o.precio or PRECIO
	s.miners = { Minibot = { count = o.robots or 0, price = precio, forSale = true }, Topo = { count = 0, price = precio * 4, forSale = true } }
	if o.parcial then
		s.miners = nil
	end
	if not o.viejo then
		s.robotId, s.robotName, s.robotPrice = "Minibot", "Minibot", precio
	end
	s.capas = o.capas and { ["1"] = o.capas } or nil -- las que lleva en la primera parcela (Config/Regiones)
	return s
end
local function mision(step, progress)
	local q = table.clone(questState)
	q.npcs = { Bujia = { status = "active", step = step, total = 10, goal = 1, progress = progress or 0, text = "" } }
	return q
end
local function hijo(root, name)
	for _, d in root:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
end
local function tarjeta()
	local card
	for _, g in playerGui:GetChildren() do
		card = card or hijo(g, "Objetivo")
	end
	local info = {}
	if card then
		info.visible = card.Visible
		info.titulo = hijo(card, "Titulo").Text
		local paso, detalle = hijo(card, "Paso"), hijo(card, "Detalle")
		info.texto = (if paso.Visible then paso.Text else "") .. " " .. (if detalle.Visible then detalle.Text else "")
		local boton = hijo(card, "Ruta")
		info.boton = if boton.Visible then boton.Text else ""
	end
	return info
end
local function dice(t, ...)
	for _, trozo in { ... } do
		if not string.find(t, trozo, 1, true) then
			return false
		end
	end
	return true
end
local function manda(o, step, segundos)
	reparte("QuestState", mision(step or 4))
	reparte("State", estado(o))
	advance(segundos or 0.6)
	return tarjeta()
end
local function txt(t)
	return string.format("«%s» / «%s» / botón «%s»", tostring(t.titulo), tostring(t.texto), tostring(t.boton))
end

------------------------------------------------------------------ CUENTAS PURAS
print("Cuentas del primer ayudante (Config/Tutorial)")
check("el Minibot cuesta 44 en la primera parcela", PRECIO == 44, PRECIO)
if Tutorial.ayudante then
	local function fase(o, extra)
		return Tutorial.ayudante(estado(o), Formulas.SHINY_MULTIPLIER, extra and extra.guardados, extra and extra.ultimo)
	end
	local f = fase({ coins = 19, piedras = 7, valor = 11 })
	check("19 monedas + 11 en la mochila: picar, faltan 14", f.que == "picar" and f.faltan == 14, f.que .. " " .. tostring(f.faltan))
	f = fase({ coins = 19, piedras = 7, valor = 11, parcial = true })
	check("igual con el estado a trozos", f.que == "picar" and f.faltan == 14, f.que .. " " .. tostring(f.faltan))
	f = fase({ coins = 19, piedras = 7, valor = 11, parcial = true, viejo = true }, { ultimo = 44 })
	check("servidor viejo y a trozos: vale el último precio conocido", f.que == "picar" and f.faltan == 14, f.que)
	f = fase({ coins = 19, piedras = 7, valor = 11, parcial = true, viejo = true })
	check("sin ningún precio nunca manda a comprar", f.que ~= "comprar", f.que)
	f = fase({ coins = 19, piedras = 16, valor = 25 })
	check("si con la mochila llega, vender", f.que == "vender" and f.faltan == 0, f.que)
	f = fase({ coins = 19, piedras = 25, valor = 20 })
	check("mochila llena aunque no llegue: vender", f.que == "vender" and f.faltan == 5, f.que .. tostring(f.faltan))
	f = fase({ coins = 44 })
	check("con 44 justas, comprar", f.que == "comprar", f.que)
	f = fase({ coins = 43 })
	check("con 43, no", f.que == "picar" and f.faltan == 1, f.que)
	f = fase({ coins = 0, robots = 1 })
	check("comprado y sin vender: mirarlo", f.que == "mira", f.que)
check("primer viaje de 0,8 monedas: aún no ha cobrado nada, seguir mirando", Tutorial.ayudante({ coins = 0, minerCount = 1, cargaRobots = { sold = 0.8 }, backpackCount = 0, backpackCapacity = 25, backpackValue = 0 }, 1, 0, 44, 0).que == "mira")
	f = fase({ coins = 0, robots = 1, vendido = 6 })
	check("ya ha vendido: cumplido", f.que == "vendido", f.que)
	f = fase({ coins = 100 }, { guardados = 1 })
	check("con uno guardado: ponerlo a trabajar", f.que == "pon", f.que)
else
	check("existe Tutorial.ayudante", false)
end

------------------------------------------------------------------ UN CLIENTE NUEVO
local BujiaGuia, Bujia, Spotlight
local dicho = {}
local function haDicho(key) return table.find(dicho, key) ~= nil end
-- guardado = lo que manda GuiaService al entrar; before() = lo que ya ha llegado del servidor antes de que
-- la guía arranque. touch y pantalla, para el móvil.
local function arranca(guardado, touch, pantalla, before)
	player:SetAttribute("GuiaBujia", guardado)
	player:SetAttribute("GuiaVistos", "")
	pantalla = pantalla or Vector2.new(1736, 752)
	boot(touch == true, pantalla)
	setScreen(pantalla) -- que las piezas ya creadas se coloquen con su tamaño real
	advance(1)
	Spotlight = load("client/Controllers/Spotlight")
	BujiaGuia = load("client/Controllers/BujiaGuia")
	Bujia = load("client/Controllers/BujiaDialogue")
	local rawSay = Bujia.say
	Bujia.say = function(lines, options)
		for key, l in Tutorial.GUIA do
			if l == lines then
				table.insert(dicho, key)
			end
		end
		return rawSay(lines, options)
	end
	BujiaGuia.start()
	if before then
		before()
	end
end

------------------------------------------------------------------ REABRIR LA PARTIDA
local REABRIR = {}
-- Se fue ahorrando para el robot. Al volver no se repite el taladro ni se despide Bujía.
function REABRIR.ahorrando()
	arranca("nueva")
	local t = manda({ coins = 19, piedras = 7, valor = 11 }, 4, 5)
	check("sigue la guía", BujiaGuia.isActive())
	check("dice picar y cuánto falta (14)", dice(t.titulo, "Pica") and dice(t.texto, "14"), txt(t))
	check("no repite el taladro ni se despide", haDicho("ayudanteAhorra") and not haDicho("taladroHecho") and not haDicho("fin"), table.concat(dicho, ","))
end
-- El primer estado llega a trozos y de un servidor que aún no manda el precio.
function REABRIR.sin_precio()
	arranca("nueva")
	local t = manda({ coins = 19, piedras = 7, valor = 11, parcial = true, viejo = true }, 4, 5)
	check("sin precio no manda a la tienda", dice(t.titulo, "Pica") and not dice(t.texto, "ROBOTS"), txt(t))
	t = manda({ coins = 19, piedras = 7, valor = 11, viejo = true }, 4, 1)
	check("en cuanto llega la tabla, la cuenta (14)", dice(t.texto, "14"), txt(t))
	t = manda({ coins = 21, piedras = 7, valor = 11, parcial = true, viejo = true }, 4, 1)
	check("y ya no la pierde (12)", dice(t.texto, "12"), txt(t))
end
-- Partida del punto 1: la guía se dio por hecha con el taladro, sin robot.
function REABRIR.hecha_sin_robot()
	arranca("hecha")
	local t = manda({ coins = 19, piedras = 7, valor = 11 }, 4, 5)
	check("la guía sigue desde el robot", BujiaGuia.isActive() and haDicho("ayudanteAhorra"), table.concat(dicho, ","))
	check("y la tarjeta dice cuánto falta (14)", dice(t.texto, "14"), txt(t))
end
-- Se fue con el robot comprado y sin haber vendido.
function REABRIR.robot_sin_vender()
	arranca("nueva")
	robotMio():SetAttribute("Venta", "vuelve")
	local t = manda({ coins = 3, robots = 1 }, 5, 6)
	check("sigue mirando a su robot", BujiaGuia.isActive() and dice(t.titulo, "Mira"), txt(t))
	t = manda({ coins = 9, robots = 1, parcial = true, vendido = 6 }, 5, 6)
	check("con su primera venta, acaba", haDicho("ayudanteVende") and haDicho("fin") and not BujiaGuia.isActive(), table.concat(dicho, ","))
end
-- Se fue sin ver la primera venta y su robot vendió: lo dice el total guardado (RobotVendido).
function REABRIR.vendio_antes()
	player:SetAttribute("RobotVendido", 31)
	arranca("nueva")
	manda({ coins = 40, robots = 1 }, 5, 8)
	check("la celebra una vez y acaba", haDicho("ayudanteVende") and not BujiaGuia.isActive(), table.concat(dicho, ","))
end
-- Guía hecha del todo: no vuelve a empezar.
function REABRIR.hecha_con_robot()
	arranca("hecha")
	local t = manda({ coins = 40, robots = 1 }, 5, 6)
	check("no vuelve a empezar", not BujiaGuia.isActive() and #dicho == 0, table.concat(dicho, ","))
	check("la tarjeta no manda mirar al robot", not dice(t.titulo, "Mira"), txt(t))
end
-- Acabada la guía, el encargo «Abre la parcela 3» con la 2 cerrada: se nombra la que toca y lo que falta.
function REABRIR.parcela_siguiente()
	arranca("hecha")
	local t = manda({ coins = 100, piedras = 7, valor = 11, robots = 1, vendido = 9 }, 5, 5)
	check("nombra la parcela que toca", dice(t.titulo, "Abre el Bosque de Setas"), txt(t))
	check("y nunca la que va después", not dice(t.titulo .. t.texto, "parcela 3"), txt(t))
	local plan = Tutorial.parcela(estado({ coins = 100, piedras = 7, valor = 11 }), Fields, Drills)
	check("dice el taladro y lo que falta (789)", dice(plan.texto, "Taladro eléctrico", "789"), plan.texto)
	plan = Tutorial.parcela(estado({ coins = 100, zones = 2, drill = 2 }), Fields, Drills)
	check("si queda más de un taladro, solo lo nombra", dice(plan.nombre, "la Playa de Coral") and dice(plan.texto, "Taladro marino") and not dice(plan.texto, "Faltan"), plan.texto)
	plan = Tutorial.parcela(estado({ coins = 1000, drill = 2 }), Fields, Drills)
	check("si ya le llega, a comprarlo", dice(plan.texto, "TALADROS"), plan.texto)
	-- Orden de desbloqueo del integrador (Config/Regiones): además del taladro, capas superadas en la anterior.
	local regiones = {
		falta = function(data, zona)
			if data.drill < 3 then return "taladro" elseif ((data.capas or {})[zona - 1] or 0) < 2 then return "capas", 2 end
			return nil
		end,
		texto = function() return "Baja a la capa 3 de Pradera Pedrusca" end,
	}
	plan = Tutorial.parcela(estado({ coins = 100, piedras = 7, valor = 11 }), Fields, Drills, 1, regiones)
	check("sin taladro, primero el taladro y sus monedas", dice(plan.texto, "Taladro eléctrico", "789"), plan.texto)
	local listo = estado({ coins = 100, drill = 3 })
	plan = Tutorial.parcela(listo, Fields, Drills, 1, regiones)
	check("con el taladro y sin capas, la frase de Regiones", plan.texto == "Baja a la capa 3 de Pradera Pedrusca", plan.texto)
	plan = Tutorial.parcela(listo, Fields, Drills, 1, { falta = function() error("roto") end, texto = function() error("roto") end })
	check("si Regiones falla, la tarjeta sigue", plan ~= nil and plan.texto ~= "", plan and plan.texto)
	plan = Tutorial.parcela(estado({ coins = 0, zones = 12, drill = 13 }), Fields, Drills)
	check("con todas abiertas no inventa otra", plan == nil)
end
-- Partida avanzada sin robots trabajando: no se le explica lo básico.
function REABRIR.avanzada()
	arranca("nueva")
	manda({ coins = 40, zones = 4, drill = 5 }, 7, 6)
	check("no empieza la guía básica", not BujiaGuia.isActive() and not haDicho("ayudanteAhorra") and not haDicho("fin"), table.concat(dicho, ","))
	check("y queda guardada como hecha", table.find(ENVIADO, "hecha") ~= nil)
end
-- La saltó: Bujía calla, pero la tarjeta no puede mentir.
function REABRIR.saltada()
	arranca("saltada")
	local t = manda({ coins = 19, piedras = 7, valor = 11, parcial = true }, 4, 5)
	check("Bujía calla", not BujiaGuia.isActive() and #dicho == 0, table.concat(dicho, ","))
	check("la tarjeta dice lo que falta (14)", dice(t.titulo, "Pica") and dice(t.texto, "14"), txt(t))
	t = manda({ coins = 60, parcial = true }, 4, 1)
	check("y ROBOTS solo cuando llega", dice(t.texto, "ROBOTS"), txt(t))
end
-- La ventana ROBOTS: el aro va del botón a COMPRAR, vuelve si la cierra y acaba en su robot.
function REABRIR.ventana()
	arranca("nueva")
	manda({ coins = 50 }, 4, 6)
	check("el aro señala ROBOTS", Spotlight.current() == "shopRobots", tostring(Spotlight.current()))
	local Hud = load("client/Controllers/HudController")
	Hud.goFromGuide("Miners")
	advance(1.5)
	local ventana = hijo(playerGui:FindFirstChild("DrillverseHUD"), "Miners")
	check("la tarjeta abre la ventana de robots", ventana ~= nil and ventana.Visible)
	check("dentro, el aro señala COMPRAR", Spotlight.current() == "robotComprar", tostring(Spotlight.current()))
	ventana.Visible = false
	advance(1.5)
	check("si la cierra sin comprar, vuelve a ROBOTS", Spotlight.current() == "shopRobots", tostring(Spotlight.current()))
	ventana.Visible = true
	advance(0.6)
	robotMio()
	manda({ coins = 6, robots = 1 }, 5, 6)
	check("comprado, señala la X para salir a verlo", Spotlight.current() == "robotCerrar", tostring(Spotlight.current()))
	ventana.Visible = false
	advance(1.5)
	local t = tarjeta()
	check("fuera ya no hay aro y la tarjeta manda mirarlo", Spotlight.current() == nil and dice(t.titulo, "Mira"), txt(t))
end
-- Compró desde la plaza: su robot está lejos y se le ofrece ir.
function REABRIR.robot_lejos()
	arranca("nueva")
	robotMio()
	rootPart.Position = centro + Vector3.new(0, 0, 400)
	rootPart.CFrame = CFrame.new(rootPart.Position)
	local t = manda({ coins = 6, robots = 1 }, 5, 6)
	check("dice dónde está y ofrece ir", dice(t.titulo, "Mira") and dice(t.boton, "verlo"), txt(t))
end
-- En su misma parcela, a la otra punta (josemi en Play, punto 20: en el puesto de Pradera, con el robot a 139 studs, «Ir a
-- verlo» contestaba «Ya estás en Pradera Pedrusca» y no movía a nadie): flecha y huellas hasta él, sin botón.
local function robotEnfrente(cargado, touch, pantalla)
	local estadoRobots = make("RemoteEvent") -- el doble no avisa de lo que llega después
	estadoRobots.Name = "RobotState"
	estadoRobots.Parent = remotesFolder
	arranca("nueva", touch, pantalla)
	workspace.Raycast = function(_, desde) return { Position = Vector3.new(desde.X, 8, desde.Z) } end
	local rincon = Fields[1].center + Vector3.new(-61, 1.8, 28)
	local m = robotMio()
	m.Pivot = CFrame.new(rincon)
	if not cargado then m.Parent = nil end
	local aqui = Fields[1].center + Vector3.new(49.7, 3.4, -55.6)
	rootPart.Position, rootPart.CFrame = aqui, CFrame.new(aqui)
	reparte("RobotState", { places = { { id = 1, zone = 1, robots = 1, perMinute = 10 } }, robots = {}, total = 10, used = 1, slots = 1, loads = {} })
	local t = manda({ coins = 6, robots = 1 }, 5, 6)
	check("dice que lo mire y cómo llegar", t.visible and dice(t.titulo, "Mira a tu robot") and dice(t.texto, "Sigue las huellas"), txt(t))
	check("sin un botón que no lleva a ningún sitio", t.boton == "", t.boton)
	local flecha, cartel = workspace:FindFirstChild("FlechaGuia"), nil
	for _, d in playerGui:GetDescendants() do if d.Name == "DistanciaGuia" then cartel = d end end
	cartel = cartel or (flecha and hijo(flecha, "DistanciaGuia"))
	check("con la flecha", flecha ~= nil)
	-- Las huellas van en línea hacia él: cada una avanza y ninguna se sale.
	local hacia = (rincon - aqui) * Vector3.new(1, 0, 1)
	local lado, vistas, atras = 0, 0, 0
	for _, p in workspace:FindFirstChild("RastroGuia"):GetChildren() do
		if p.Transparency < 1 then
			local v = (p.CFrame.Position - aqui) * Vector3.new(1, 0, 1)
			vistas += 1
			if v:Dot(hacia.Unit) <= 0 then atras += 1 end
			lado = math.max(lado, (v - hacia.Unit * v:Dot(hacia.Unit)).Magnitude)
		end
	end
	check("y huellas hasta él", vistas >= 20 and atras == 0 and lado < 2, string.format("%d huellas, %d hacia atrás, %.1f de lado", vistas, atras, lado))
	if not cargado then -- al acercarse aparece: la flecha pasa a él, esté donde esté
		m.Pivot = CFrame.new(rincon + Vector3.new(20, 0, 0))
		m.Parent = robots
		rootPart.Position = rincon + Vector3.new(45, 1, 0)
		rootPart.CFrame = CFrame.new(rootPart.Position)
		t = manda({ coins = 6, robots = 1 }, 5, 2)
		check("al cargar, ya es él", dice(t.texto, "Pica, carga y vende él solo") and t.boton == "", txt(t))
	end
	-- Al llegar, sin huellas.
	rootPart.Position = m:GetPivot().Position + Vector3.new(8, 1, 0)
	rootPart.CFrame = CFrame.new(rootPart.Position)
	t = manda({ coins = 6, robots = 1 }, 5, 2)
	local quedan = 0
	for _, p in workspace:FindFirstChild("RastroGuia"):GetChildren() do if p.Transparency < 1 then quedan += 1 end end
	check("a su lado, sin huellas", quedan == 0 and dice(t.texto, "Pica, carga y vende él solo"), quedan .. " " .. txt(t))
	check("ningún módulo da error por dentro", #ERRORS == 0, if ERRORS[1] then string.sub(ERRORS[1], 1, 260) else nil)
end
function REABRIR.robot_enfrente() robotEnfrente(true) end
function REABRIR.robot_enfrente_movil() robotEnfrente(true, true, Vector2.new(812, 375)) end
function REABRIR.robot_sin_cargar() robotEnfrente(false) end
-- Desde otra planta de la mina no hay huellas que seguir: solo la flecha, y la tarjeta no las nombra.
function REABRIR.robot_desde_abajo()
	arranca("nueva")
	workspace.Raycast = function(_, desde) return { Position = Vector3.new(desde.X, desde.Y - 11, desde.Z) } end
	robotMio().Pivot = CFrame.new(Fields[1].center + Vector3.new(-61, 1.8, 28))
	rootPart.Position = Fields[1].center + Vector3.new(0, -18, 0)
	rootPart.CFrame = CFrame.new(rootPart.Position)
	local t = manda({ coins = 6, robots = 1 }, 5, 6)
	local quedan = 0
	for _, p in workspace:FindFirstChild("RastroGuia"):GetChildren() do if p.Transparency < 1 then quedan += 1 end end
	check("flecha sin huellas, y no las nombra", workspace:FindFirstChild("FlechaGuia") ~= nil and quedan == 0 and t.boton == "" and not dice(t.texto, "huellas"), quedan .. " " .. txt(t))
end
-- Quien escondió la ruta antes la puede volver a poner: sin ella no habría flecha ni botón.
function REABRIR.robot_ruta_oculta()
	arranca("nueva")
	local boton = hijo(hijo(playerGui, "Objetivo"), "Ruta")
	rootPart.Position = centro
	rootPart.CFrame = CFrame.new(centro)
	local t = manda({ coins = 19, piedras = 7, valor = 11 }, 4, 1)
	check("picando se puede ocultar", t.boton == "Ocultar ruta", txt(t))
	boton.Activated:Fire()
	robotMio()
	t = manda({ coins = 6, robots = 1 }, 5, 6)
	check("con el robot, ofrece volver a verla", t.boton == "Ver ruta" and workspace:FindFirstChild("FlechaGuia") == nil, txt(t))
	boton.Activated:Fire()
	advance(1)
	check("y sale la flecha", workspace:FindFirstChild("FlechaGuia") ~= nil and tarjeta().boton == "", txt(tarjeta()))
end
-- En otra parcela, viajar a «la mía» tampoco mueve: se elige en la lista.
function REABRIR.robot_otra_parcela()
	arranca("nueva")
	robotMio()
	rootPart.Position = Fields[2].center + Vector3.new(0, 3, 0)
	rootPart.CFrame = CFrame.new(rootPart.Position)
	local t = manda({ coins = 6, robots = 1, zones = 2, drill = 3 }, 5, 6)
	check("dice en cuál está y deja elegirla", dice(t.titulo, "Mira a tu robot") and dice(t.texto, "Está en Pradera Pedrusca") and dice(t.boton, "Ver parcelas"), txt(t))
end
-- Si el robot tarda, Bujía ni se despide ni finge un cobro: deja la tarjeta libre y lo celebra cuando cobra.
function REABRIR.tarda()
	arranca("nueva")
	robotMio()
	manda({ coins = 6, robots = 1 }, 5, 100)
	check("a los 100 s sigue acompañando", BujiaGuia.isActive() and dice(tarjeta().titulo, "Mira"), txt(tarjeta()))
	advance(100)
	check("a los 200 s explica que tarda y no se despide", haDicho("ayudanteTarda") and not haDicho("fin") and not haDicho("ayudanteVende"), table.concat(dicho, ","))
	local t = manda({ coins = 6, robots = 1, piedras = 3, valor = 4 }, 5, 2)
	check("la tarjeta vuelve a lo que puede hacer", not dice(t.titulo, "Mira") and player:GetAttribute("GuiaNino") == nil, txt(t))
	t = manda({ coins = 12, robots = 1, parcial = true, vendido = 6 }, 5, 6)
	check("al cobrar de verdad, lo celebra y acaba", haDicho("ayudanteVende") and haDicho("fin") and not BujiaGuia.isActive(), table.concat(dicho, ","))
end
-- El robot va de acompañante: se explica cómo ponerlo a trabajar, sin esperar tres minutos.
function REABRIR.acompana()
	arranca("nueva")
	robotMio():SetAttribute("Escort", true)
	local t = manda({ coins = 6, robots = 1 }, 5, 6)
	check("dice que va contigo y dónde se cambia", dice(t.titulo .. t.texto, "contigo", "ROBOTS"), txt(t))
	check("trae el botón para abrir ROBOTS", dice(t.boton, "robots"), txt(t))
	check("Bujía lo explica y el aro lo señala", haDicho("ayudanteContigo") and Spotlight.current() == "shopRobots", table.concat(dicho, ",") .. " " .. tostring(Spotlight.current()))
	for _, m in robots:GetChildren() do m:SetAttribute("Escort", false) end
	t = manda({ coins = 6, robots = 1, parcial = true }, 5, 2)
	check("en cuanto trabaja, a mirarlo", dice(t.titulo, "Mira") and Spotlight.current() == nil, txt(t))
end
-- Encargo elegido por el jugador (lote 11): sale en la tarjeta cuando la guía ya no manda, y no se celebra al cambiar.
function REABRIR.encargo()
	arranca("hecha")
	local Guide = load("client/Controllers/GuideController")
	local paso = 1
	Guide.encargo = function(s, how)
		if s.backpackCount >= s.backpackCapacity then return nil end
		return "encargo:pradera_paseo:" .. paso, "Sube al mirador", "Sigue la flecha", 0.5, "Roca", "Mirador", paso .. " / 2"
	end
	local t = manda({ coins = 100, piedras = 7, valor = 11, robots = 1, vendido = 9 }, 5, 3)
	local cifra = hijo(hijo(playerGui, "Objetivo"), "Cifra")
	check("la tarjeta lleva el encargo", dice(t.titulo, "Sube al mirador") and dice(t.texto, "Sigue la flecha"), txt(t))
	check("con su cuenta en la barra", cifra ~= nil and cifra.Text == "1 / 2", cifra and cifra.Text)
	check("no cuenta como guía de Bujía", player:GetAttribute("GuiaNino") == nil)
	paso = 2
	t = manda({ coins = 100, piedras = 8, valor = 12, robots = 1, vendido = 9 }, 5, 0.5)
	check("al pasar de paso no celebra otra cosa", not dice(t.titulo, "completado"), txt(t))
	t = manda({ coins = 100, piedras = 25, valor = 40, robots = 1, vendido = 9 }, 5, 1)
	check("con la mochila llena manda vender", not dice(t.titulo, "mirador"), txt(t))
	Guide.encargo = function() error("roto") end
	t = manda({ coins = 100, piedras = 7, valor = 11, robots = 1, vendido = 9 }, 5, 1)
	check("si el encargo falla, la tarjeta sigue", t.titulo ~= nil and not dice(t.titulo, "mirador"), txt(t))
end
-- Lo que se dice, según el control que se usa: tocar solo es del dedo.
local function control(nombre, verbo)
	arranca("nueva")
	services.UserInputService.PreferredInput = Enum.PreferredInput[nombre]
	local t = manda({ coins = 44 }, 4, 4)
	check(nombre .. ": comprar", dice(t.texto, verbo .. " ROBOTS"), txt(t))
	local texto = hijo(playerGui:FindFirstChild("BujiaDialogo") or playerGui, "Texto")
	local todo = {}
	for key, lines in Tutorial.GUIA do
		for _, line in lines do table.insert(todo, Bujia.format(line[1], true)) end
	end
	local mal = {}
	for _, frase in todo do
		if (nombre ~= "Touch" and string.find(string.lower(frase), "toca ")) or string.find(frase, "[[", 1, true) then table.insert(mal, frase) end
	end
	check(nombre .. ": ninguna frase de Bujía manda tocar", #mal == 0, table.concat(mal, " | "))
	local rotulo = hijo(playerGui:FindFirstChild("BujiaFoco"), "Rotulo")
	local label = rotulo and rotulo:FindFirstChildWhichIsA("TextLabel")
	check(nombre .. ": el rótulo del aro tampoco", label ~= nil and not dice(label.Text, "Toca"), label and label.Text)
	services.UserInputService.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
end
function REABRIR.con_raton() control("KeyboardAndMouse", "Pulsa") end
function REABRIR.con_dedo() control("Touch", "Toca") end
function REABRIR.con_mando() control("Gamepad", "Cruceta abajo:") end
-- La roca que se va a picar la decide DrillController (RocaElegida): el aro y la flecha van a esa y no a otra.
function REABRIR.roca_elegida()
	arranca("nueva")
	local otra = pieza("Otra", centro + Vector3.new(0, 2, 9))
	otra:AddTag("Rock")
	local cerca = pieza("Cerca", centro + Vector3.new(6, 2, 0))
	cerca:AddTag("Rock")
	local elegida = make("ObjectValue")
	elegida.Name = "RocaElegida"
	elegida.Parent = player
	manda({ coins = 19, piedras = 7, valor = 11 }, 4, 1)
	local contorno = playerGui:FindFirstChild("DestinoGuia")
	check("sin elegir, la más cercana", contorno.Adornee == cerca, contorno.Adornee and contorno.Adornee.Name)
	elegida.Value = otra
	advance(0.6)
	check("elegida otra, la marca va a esa", contorno.Adornee == otra, contorno.Adornee and contorno.Adornee.Name)
	check("con ratón, el contorno es de la guía", contorno.Enabled == true)
	services.UserInputService.PreferredInput = Enum.PreferredInput.Gamepad
	advance(0.6)
	check("con mando ya la marca el taladro: un solo contorno", contorno.Enabled == false)
	elegida.Value = nil
	advance(0.6)
	check("sin roca elegida, vuelve el de la guía", contorno.Enabled == true)
	services.UserInputService.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
end
-- Junto al puesto (Codex en Play, 25-12: «Acércate y pulsa E» cuando el viaje ya te ha dejado delante): la orden
-- depende de si el botón ya responde ahí, y la marca del suelo está donde hay que ponerse, no rodeando el mostrador.
function REABRIR.puesto()
	-- El doble no gira: aquí hace falta para que el anillo sea un anillo.
	local quieto = CFrame.Angles
	CFrame.Angles = function(_, giro)
		local c = quieto()
		rawset(c, "VectorToWorldSpace", function(_, v)
			local cos, sen = math.cos(giro or 0), math.sin(giro or 0)
			return Vector3.new(v.X * cos + v.Z * sen, v.Y, v.Z * cos - v.X * sen)
		end)
		return c
	end
	arranca("nueva")
	local mostrador = pieza("Counter", centro + Vector3.new(0, 2, 40))
	mostrador.Size = Vector3.new(9.4, 3.6, 2.2)
	mostrador:SetAttribute("Shop", "Sell")
	local boton = make("ProximityPrompt")
	boton.MaxActivationDistance = 16
	boton.Parent = mostrador
	local function en(distancia) -- delante del mostrador, que mira a -Z
		rootPart.Position = mostrador.Position + Vector3.new(0, 1, -distancia)
		rootPart.CFrame = CFrame.new(rootPart.Position)
		return manda({ coins = 19, piedras = 25, valor = 40 }, 4, 1)
	end
	local anillo = nil
	local t = en(7.1) -- donde deja el viaje: 6 studs delante del borde
	check("ya delante: solo pulsar", dice(t.titulo, "Vende aquí") and dice(t.texto, "Pulsa E") and not dice(t.texto, "Acércate"), txt(t))
	for _, f in workspace:GetDescendants() do
		if f.Name == "AnilloGuia" then anillo = f end
	end
	check("(el anillo se ve)", anillo ~= nil and anillo.Parent == workspace)
	local x, z, n, lejos = 0, 0, 0, 0
	for _, p in if anillo then anillo:GetChildren() else {} do
		local at = p.CFrame.Position
		x, z, n = x + at.X, z + at.Z, n + 1
	end
	x, z = x / math.max(n, 1), z / math.max(n, 1)
	check("el anillo rodea el sitio donde ponerse", n > 0 and math.abs(x - mostrador.Position.X) < 0.5 and math.abs(z - (mostrador.Position.Z - 7.1)) < 0.5, string.format("%.1f, %.1f", x - mostrador.Position.X, z - mostrador.Position.Z))
	for _, p in if anillo then anillo:GetChildren() else {} do
		if p.CFrame.Position.Z > mostrador.Position.Z - 2 then lejos += 1 end -- la tarima acaba 1,7 por delante
	end
	check("y no se mete en la tarima", lejos == 0, lejos)
	-- La marca y el viaje van al mismo sitio: se compara con la regla del servidor, también con «Llegada» puesta.
	local Viaje = load("server/Services/TravelService")
	local Guide = load("client/Controllers/GuideController")
	local function mismo(texto)
		local deja = Viaje.standNear(mostrador, function() return true end, function() return 0 end)
		local marca = Guide.sitio and Guide.sitio(mostrador)
		check(texto, marca ~= nil and math.abs(deja.Position.X - marca.X) < 0.01 and math.abs(deja.Position.Z - marca.Z) < 0.01, marca and string.format("%.1f, %.1f", marca.X, marca.Z))
	end
	mismo("la marca está donde deja el viaje")
	mostrador:SetAttribute("Llegada", mostrador.Position + Vector3.new(5, 1, -9))
	mismo("y sigue al puesto si trae su propia llegada")
	mostrador:SetAttribute("Llegada", CFrame.lookAt(mostrador.Position + Vector3.new(-7, 1, -11), mostrador.Position))
	mismo("también si trae sitio y giro (CFrame, los 24 puestos del punto 19)")
	mostrador:SetAttribute("Llegada", nil)
	t = en(20)
	check("a 20 studs, que se acerque", dice(t.titulo, "Vende aquí") and dice(t.texto, "Acércate"), txt(t))
	services.UserInputService.PreferredInput = Enum.PreferredInput.Touch
	t = en(7.1)
	check("con el dedo, tocar el botón", dice(t.texto, "Toca") and not dice(t.texto, "Pulsa"), txt(t))
	services.UserInputService.PreferredInput = Enum.PreferredInput.Gamepad
	t = en(7.1)
	check("con mando, su botón", dice(t.texto, "Pulsa") and not dice(t.texto, "Pulsa E"), txt(t))
	services.UserInputService.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
end
-- El sitio medido en el mapa puede no estar delante del mostrador: el círculo y las huellas van a él, no al mueble.
function REABRIR.puesto_medido()
	local quieto = CFrame.Angles
	CFrame.Angles = function(_, giro)
		local c = quieto()
		rawset(c, "VectorToWorldSpace", function(_, v)
			local cos, sen = math.cos(giro or 0), math.sin(giro or 0)
			return Vector3.new(v.X * cos + v.Z * sen, v.Y, v.Z * cos - v.X * sen)
		end)
		return c
	end
	arranca("nueva")
	local function puesto(tienda, x, z)
		local m = pieza("Counter", centro + Vector3.new(x, 2, z))
		m.Size = Vector3.new(9.4, 3.6, 2.2)
		m:SetAttribute("Shop", tienda)
		m:SetAttribute("Llegada", CFrame.new(m.Position + Vector3.new(-9, 1, -8)))
		return m
	end
	local vende = puesto("Sell", 0, 40)
	-- El taller de la plaza, para las huellas.
	local taller = puesto("Drills", 0, 0)
	taller.Position = Vector3.new(20, 4, 30)
	taller.CFrame = CFrame.new(taller.Position)
	taller:SetAttribute("Llegada", CFrame.new(taller.Position + Vector3.new(-9, 1, -8)))
	local function ponte(at)
		rootPart.Position = at
		rootPart.CFrame = CFrame.new(at)
	end
	ponte(vende.Position + Vector3.new(-9, 1, -8))
	manda({ coins = 19, piedras = 25, valor = 40 }, 4, 1)
	local x, z, n = 0, 0, 0
	for _, f in workspace:GetDescendants() do
		if f.Name == "AnilloGuia" then
			for _, p in f:GetChildren() do x, z, n = x + p.CFrame.Position.X, z + p.CFrame.Position.Z, n + 1 end
		end
	end
	x, z = x / math.max(n, 1) - vende.Position.X, z / math.max(n, 1) - vende.Position.Z
	check("el círculo está donde deja el viaje", n > 0 and math.abs(x + 9) < 0.5 and math.abs(z + 8) < 0.5, string.format("%.1f, %.1f", x, z))
	-- Las huellas hasta el taller, en la plaza (en una parcela la tarjeta lleva el botón del viaje): la recta acaba en
	-- su sitio y no en el mueble. El doble necesita suelo.
	workspace.Raycast = function(_, desde) return { Position = Vector3.new(desde.X, 0, desde.Z) } end
	ponte(taller.Position + Vector3.new(-9, 1, -55))
	manda({ coins = 60, drill = 1 }, 3, 1)
	local huellas = workspace:FindFirstChild("RastroGuia", true)
	local fuera, vistas = 0, 0
	for _, p in if huellas then huellas:GetChildren() else {} do
		if p.Transparency < 1 then
			vistas += 1
			fuera = math.max(fuera, math.abs(p.CFrame.Position.X - (taller.Position.X - 9)))
		end
	end
	check("las huellas van a ese sitio", vistas > 4 and fuera < 1.5, string.format("%d huellas, %.1f studs fuera", vistas, fuera))
end
-- Un corte de conexión al comprar (josemi, 25-12: el error salía sin tratar). No se repite la petición ni se da por
-- rechazada: no se sabe si se cobró. El botón espera sus 4 segundos y vuelve a ofrecerlo.
function REABRIR.compra_cortada()
	arranca("hecha")
	manda({ coins = 960, drill = 1, robots = 1, vendido = 9 }, 5, 2)
	local pedidos = 0
	I.InvokeServer = function(remoto) if remoto.Name == "Request" then pedidos += 1 error("conexión cortada") end return nil end
	reparte("OpenShop", "Drills")
	advance(1)
	local ventana = playerGui:FindFirstChild("DrillverseHUD"):FindFirstChild("DrillShop")
	local function boton()
		local zona = hijo(ventana, "Siguiente")
		for _, d in if zona then zona:GetDescendants() else {} do if d:IsA("GuiButton") and shownReal(d) then return d end end
		return nil
	end
	local function pone() local b = boton() return if b then textOf(b) else "no hay botón" end
	check("la tienda lo ofrece", ventana.Visible and dice(pone(), "60"), pone())
	boton().Activated:Fire()
	advance(1)
	check("al cortarse, sigue esperando", pedidos == 1 and dice(pone(), "Comprando"), pone())
	boton().Activated:Fire()
	check("no se repite la petición", pedidos == 1, tostring(pedidos))
	advance(3.2)
	check("a los 4 segundos vuelve a ofrecerlo, sin haber pedido otra", pedidos == 1 and dice(pone(), "60"), pedidos .. " " .. pone())
	check("ningún error sin tratar", #ERRORS == 0, if ERRORS[1] then string.sub(ERRORS[1], 1, 200) else nil)
end
-- Móvil de pie y tumbado: la meta, lo que falta y la acción se leen siempre.
local function movil(pantalla)
	arranca("nueva", true, pantalla)
	local t = manda({ coins = 19, piedras = 7, valor = 11, parcial = true }, 4, 5)
	local cifra = hijo(hijo(playerGui, "Objetivo"), "Cifra")
	check("dice picar y cuánto falta (14)", dice(t.titulo, "Pica") and dice(t.texto, "14"), txt(t))
	check("la barra lleva la cuenta (30 / 44)", cifra ~= nil and cifra.Text == "30 / 44", cifra and cifra.Text)
	t = manda({ coins = 19, piedras = 16, valor = 25, parcial = true }, 4, 1)
	check("botón para ir a vender", dice(t.boton, "vender"), txt(t))
	t = manda({ coins = 44, parcial = true }, 4, 1)
	check("botón para ver los robots", dice(t.boton, "robots"), txt(t))
end
function REABRIR.movil_de_pie() movil(Vector2.new(360, 800)) end
function REABRIR.movil_tumbado() movil(Vector2.new(800, 360)) end

------------------------------------------------------------------ CAPÍTULOS: VIAJE, CUEVAS, AYUDANTES, MINAS Y MECAS
-- Reglas puras (Config/GuiaCapitulos): cada paso dice meta, cantidad y acción, y ninguno se queda atascado.
local function hechosDe(o)
	local h = {
		zona = 1, zonas = 1, monedas = 0, con = 0, mochila = 0, cabe = 25, drill = 2, mejoras = 0, taladroPrecio = 900, abrir = "Abre el Bosque de Setas",
		nivel = 1, quedan = 22, total = 22, cueva = true, capas = 6, robots = 1, trabajando = 1, robotPrecio = 44, porMinuto = 12, mecaNivel = 0, mecaPrecio = 15000,
		picadas = 0, ventas = 0, bajadas = 0, hondas = 0, robotVentas = 0, minaViajes = 0, picadasMeca = 0, abiertas = {},
	}
	for k, v in o or {} do h[k] = v end
	return h
end
function REABRIR.cap_reglas()
	local C = load("shared/Config/GuiaCapitulos")
	-- recorre un capítulo: cada foto es lo que cambia; devuelve los pasos vistos
	local function recorre(id, inicio, fotos)
		local cap, b = C.POR_ID[id], hechosDe(inicio)
		local h, pasos = hechosDe(inicio), {}
		for i = 0, #fotos do
			for k, v in fotos[i] or {} do h[k] = if v == "nada" then nil else v end
			local n = C.paso(cap, h, b)
			if n > #cap.pasos then table.insert(pasos, "fin") return pasos end
			local v = C.vista(cap, n, h, b)
			table.insert(pasos, v.titulo .. " / " .. v.detalle .. (if v.cuenta then " / " .. v.cuenta else ""))
		end
		return pasos
	end
	local function sale(texto, pasos, ...)
		local pide, bien = { ... }, true
		for i, trozo in pide do bien = bien and pasos[i] ~= nil and dice(pasos[i], trozo) end
		check(texto, bien and #pasos == #pide, table.concat(pasos, "  |  "))
	end
	sale("cuevas: cuenta las rocas que quedan, baja y pica más hondo", recorre("cuevas", {}, {
		{ quedan = 8 }, { quedan = 1 }, { quedan = 0 }, { nivel = 2, quedan = 24, total = 24, bajadas = 1 }, { hondas = 1, quedan = 23 },
	}), "Quedan 22 rocas para bajar / 0 / 22", "Quedan 8 rocas para bajar / 14 / 22", "¡Queda 1 roca!", "¡El suelo se rompe!", "¡Capa 2!", "fin")
	sale("cuevas: si se va a la plaza, dice cómo volver", recorre("cuevas", {}, { { zona = "nada", nivel = "nada", quedan = "nada", total = "nada" } }), "Quedan 22", "[[TOCA]] PARCELAS")
	sale("cuevas: en una mina sin hueco, sale otra capa", recorre("cuevas", { cueva = false }, { { quedan = 1 }, { quedan = 0 }, { nivel = 2, quedan = 24, total = 24, bajadas = 1 } }),
		"Quedan 22 rocas para otra capa", "¡Queda 1 roca!", "¡Sale otra capa!", "¡Capa 2!")
	sale("cuevas: en el fondo no espera a que se rompa", recorre("cuevas", { nivel = 6 }, { { quedan = 21, picadas = 1 } }), "¡Estás en el fondo! / Aquí sale lo más valioso", "fin")
	sale("cuevas: de la quinta al fondo, pica una allí", recorre("cuevas", { nivel = 5 }, { { quedan = 0, picadas = 9 }, { nivel = 6, quedan = 22, bajadas = 1 }, { quedan = 21, hondas = 1 } }),
		"para bajar", "¡El suelo se rompe!", "¡Capa 6!", "fin")
	sale("viaje: abrir PARCELAS, elegir y llegar", recorre("viaje", { zonas = 2 }, { { ventana = "Minas", abiertas = { Minas = 1 } }, { ventana = "nada" }, { zona = 2 } }),
		"[[TOCA]] PARCELAS", "[[ELIGE]]", "[[TOCA]] PARCELAS", "fin")
	sale("mecas: lo que falta y dónde se mira", recorre("mecas", { monedas = 100, con = 111 }, { { ventana = "Mecas", abiertas = { Mecas = 1 } }, { ventana = "nada" } }),
		"Te faltan 14.89K monedas / 111 / 15K", "Te faltan 14.89K monedas", "fin")
	sale("tu meca: comprarlo, esperar al montaje, subir y picar", recorre("tuMeca", { monedas = 15000, con = 15000 }, {
		{ ventana = "Mecas", abiertas = { Mecas = 1 } }, { mecaObra = "1", monedas = 0, con = 0 }, { mecaNivel = 1, mecaObra = "nada", mecaPuesto = true, ventana = "nada" }, { mecaMontado = 1 }, { picadasMeca = 1 },
	}), "[[TOCA]] MECAS", "[[ELIGE]] COMPRAR", "Sale enseguida", "[[SUBIR]]", "[[PICAR]]", "fin")
	sale("tu meca: si no lo lleva puesto, equiparlo antes", recorre("tuMeca", { monedas = 15000, con = 15000 }, {
		{ mecaNivel = 1, monedas = 0, con = 0 }, { ventana = "Mecas" }, { mecaPuesto = true, ventana = "nada" },
	}), "[[TOCA]] MECAS", "[[TOCA]] MECAS", "[[ELIGE]] EQUIPAR", "[[SUBIR]]")
	sale("tu meca: ir ya en uno de geoda no cuenta como comprarlo", recorre("tuMeca", { monedas = 15000, con = 15000, mecaMontado = "geo_granate", mecaPuesto = true }, {}), "[[TOCA]] MECAS")
	sale("mejorar: cuánto falta para el taladro", recorre("mejorar", { monedas = 100, con = 100 }, { { ventana = "Drills", abiertas = { Drills = 1 } } }), "Te faltan 800 monedas / 100 / 900", "fin")
	sale("mejorar: con la mochila ya llega", recorre("mejorar", { monedas = 800, con = 910 }, {}), "¡Vende y te llega!")
	sale("picar y vender se pueden repetir", recorre("vender", {}, { { mochila = 1 }, { mochila = 0, ventas = 1 } }), "¡Pica una roca!", "[[TOCA]] VENDER / 1 / 25", "fin")
	sale("minas privadas: enviar y recoger", recorre("minas", { minaPrivada = true, minaRobots = 0, minaBotin = 0 }, {
		{ ventana = "Miners" }, { ventana = "MinaPrivada" }, { minaEnviar = "LOS MEJORES" }, { minaRobots = 1 }, { minaBotin = 40 }, { minaRecoger = "RECOGER" },
		{ ventana = "Miners" }, { ventana = "nada" }, { minaBotin = 0, minaViajes = 1 },
	}), "[[TOCA]] ROBOTS", "[[ELIGE]] MI MINA", "[[ELIGE]] ENVIAR", "[[ELIGE]] LOS MEJORES", "Luego recoges", "[[ELIGE]] RECOGER TODO", "[[ELIGE]] RECOGER", "[[ELIGE]] MI MINA", "[[TOCA]] ROBOTS", "fin")
	-- Repetir no se da por hecho con lo de antes.
	local usado = { picadas = 40, ventas = 3, bajadas = 2, hondas = 5, robotVentas = 4, minaViajes = 2, picadasMeca = 9, mecaNivel = 1, mecaMontado = 1, abiertas = { Mecas = 3, Drills = 2, Miners = 4, Minas = 2 } }
	local mal = {}
	for _, cap in C.LISTA do
		local h = hechosDe(usado)
		h.minaPrivada, h.minaBotin, h.zonas = true, 0, 2
		if C.paso(cap, h, table.clone(h)) > #cap.pasos then table.insert(mal, cap.id) end
	end
	check("ninguno sale ya cumplido al repetirlo", #mal == 0, table.concat(mal, ","))
	-- Qué sale solo y qué no.
	local function toca(o, vistos) local c, s = C.siguiente(hechosDe(o), vistos or {}) return (c and c.id or "ninguno") .. ":" .. table.concat(s, ",") end
	check("acabada la guía, en su parcela: las cuevas", toca({}) == "cuevas:", toca({}))
	check("vistas las cuevas y con la segunda parcela cerrada: nada, manda su puerta", toca({}, { cuevas = true }) == "ninguno:", toca({}, { cuevas = true }))
	check("abierta la segunda y visto el viaje: su gran meta, el meca", toca({ zonas = 2 }, { cuevas = true, viaje = true }) == "mecas:", toca({ zonas = 2 }, { cuevas = true, viaje = true }))
	check("el meca se puede mirar antes, si lo pide en Ayuda", C.estado(C.POR_ID.mecas, hechosDe({}), {}, 5) == "listo")
	check("al abrir la segunda parcela: el viaje", toca({ zonas = 2 }, { cuevas = true }) == "viaje:", toca({ zonas = 2 }, { cuevas = true }))
	check("quien ya conoce cuatro parcelas no lo aprende", toca({ zonas = 4 }, { cuevas = true }) == "mecas:viaje", toca({ zonas = 4 }, { cuevas = true }))
	check("con las monedas del meca, comprarlo", toca({ monedas = 15000, con = 15000 }, { cuevas = true, mecas = true }) == "tuMeca:")
	check("sin el lote de minas, no se nombran", toca({ zonas = 2 }, { cuevas = true, viaje = true, mecas = true }) == "ninguno:", toca({ zonas = 2 }, { cuevas = true, viaje = true, mecas = true }))
	local sin = hechosDe({})
	sin.mecaNivel, sin.mecaPrecio = nil, nil
	local c = C.siguiente(sin, { cuevas = true })
	check("sin mecas en el juego, silencio", c == nil, c and c.id)
	-- La lista de Ayuda.
	local function como(id, o, vistos, curso, ahora, cadena)
		local e, por = C.estado(C.POR_ID[id], hechosDe(o), vistos or {}, curso, ahora, cadena)
		return e .. (if por then ": " .. por else "")
	end
	check("en plena guía: lo de antes hecho, lo suyo en marcha", como("picar", {}, {}, 2, "vender", true) == "hecho" and como("vender", {}, {}, 2, "vender", true) == "marcha")
	check("y lo siguiente, con lo que va antes", como("mejorar", {}, {}, 2, "vender", true) == "cerrado: Primero, VENDE", como("mejorar", {}, {}, 2, "vender", true))
	check("las cuevas esperan a la guía básica", como("cuevas", {}, {}, 2, "vender", true) == "cerrado: Primero, VENDE", como("cuevas", {}, {}, 2, "vender", true))
	check("si la saltó, puede ver lo demás", como("cuevas", {}, {}, 2, nil, false) == "listo")
	check("viaje sin otra parcela: qué abrir", como("viaje", {}, {}, 5) == "cerrado: Abre el Bosque de Setas", como("viaje", {}, {}, 5))
	check("tu meca sin dinero: cuánto falta", como("tuMeca", { monedas = 100, con = 100 }, {}, 5) == "cerrado: Te faltan 14.9K monedas", como("tuMeca", { monedas = 100, con = 100 }, {}, 5))
	check("visto: hecho", como("cuevas", {}, { cuevas = true }, 5) == "hecho")
	-- Frases que caben y dibujos que existen.
	local Icons = load("shared/Icons")
	local largas = {}
	for _, cap in C.LISTA do
		if not Icons.has(C.icono(cap)) then table.insert(largas, "sin dibujo " .. cap.id) end
		if utf8.len(cap.titulo) > 18 or utf8.len(cap.frase) > 40 then table.insert(largas, cap.id) end
		if not Tutorial.GUIA[cap.fin] then table.insert(largas, "sin frase final " .. cap.id) end
		for i, paso in cap.pasos do
			local v = C.vista(cap, i, hechosDe({ zonas = 2 }), hechosDe({ zonas = 2 }))
			for _, texto in { v.titulo or "", Tutorial.para(v.detalle or "", "KeyboardAndMouse") } do
				if utf8.len(texto) > 46 then table.insert(largas, texto) end
			end
			if v.linea and not Tutorial.GUIA[v.linea] then table.insert(largas, "sin frase " .. v.linea) end
		end
	end
	check("textos cortos, con su frase y su dibujo", #largas == 0, table.concat(largas, " | "))
	local Servidor = load("server/Services/GuiaService")
	local faltan = {}
	for _, clave in C.claves() do if not Servidor.VISTOS[clave] then table.insert(faltan, clave) end end
	check("el servidor guarda todos", #faltan == 0, table.concat(faltan, ","))
	local vieja = { zones = 5, quests = { Bujia = { step = 9 } } }
	local v = Servidor.vistos(vieja)
	check("una partida avanzada también los verá", not dice(v, "cuevas") and not dice(v, "mecas") and dice(v, "mochila"), v)
end

-- La mina con sus capas, como la pone MinaNiveles.
local function mina(id, nivel, quedan, total)
	local m = map:FindFirstChild(Fields[id].name)
	if not m then
		m = make("Model")
		m.Name = Fields[id].name
		m.Parent = map
	end
	m:SetAttribute("Nivel", nivel)
	m:SetAttribute("Quedan", quedan)
	m:SetAttribute("Total", total)
	m:SetAttribute("Cueva", 12)
	return m
end
local function cifra()
	local c = hijo(hijo(playerGui, "Objetivo"), "Cifra")
	return if c and c.Parent.Visible then c.Text else ""
end
local function en(id)
	rootPart.Position = Fields[id].center
	rootPart.CFrame = CFrame.new(rootPart.Position)
end
local CON_ROBOT = { coins = 40, robots = 1, vendido = 9 }
local function con(o)
	local out = table.clone(CON_ROBOT)
	for k, v in o do out[k] = v end
	return out
end
-- Acabada la guía básica, en su parcela: «¡Vacía la capa!», cuántas quedan, y la capa nueva.
function REABRIR.cap_cuevas()
	mina(1, 1, 22, 22)
	player:SetAttribute("CombatField", 0) -- el doble la pone a 1 para ver los botones de combate, y ahí la meta no sale
	arranca("hecha")
	local t = manda(con({}), 5, 6)
	check("no sale nada más entrar", player:GetAttribute("GuiaCapitulo") == nil, tostring(player:GetAttribute("GuiaCapitulo")))
	t = manda(con({}), 5, 20)
	check("luego, las cuevas", player:GetAttribute("GuiaCapitulo") == "cuevas" and haDicho("cuevas"), table.concat(dicho, ","))
	check("la tarjeta dice la meta y lo que falta", dice(t.titulo, "Vacía la capa") and dice(t.texto, "Quedan 22 rocas para bajar"), txt(t))
	check("con su cuenta en la barra", cifra() == "0 / 22", cifra())
	check("no cuenta como primeros minutos", player:GetAttribute("GuiaNino") == nil)
	local meta = hijo(playerGui:FindFirstChild("DrillverseHUD"), "Meta")
	check("una sola meta en pantalla", meta ~= nil and not meta.Visible)
	mina(1, 1, 8, 22)
	t = manda(con({ piedras = 7, valor = 11 }), 5, 1)
	check("sigue la cuenta", dice(t.texto, "Quedan 8 rocas") and cifra() == "14 / 22", txt(t) .. " " .. cifra())
	t = manda(con({ piedras = 25, valor = 40 }), 5, 1)
	check("con la mochila llena, primero vender", dice(t.titulo, "Vende") and dice(t.boton, "vender"), txt(t))
	t = manda(con({ coins = 80 }), 5, 1)
	check("vendida, vuelve a la capa", dice(t.titulo, "Vacía la capa"), txt(t))
	mina(1, 2, 24, 24)
	t = manda(con({ coins = 80 }), 5, 2.5)
	check("al bajar, la capa 2", dice(t.titulo, "Capa 2") and haDicho("cuevasHondo"), txt(t))
	t = manda(con({ coins = 80, piedras = 1, valor = 3 }), 5, 1)
	check("con la primera roca honda, hecho", player:GetAttribute("GuiaCapitulo") == nil and haDicho("capCuevas"), table.concat(dicho, ","))
	check("queda guardado", table.find(ENVIADO, "visto:cuevas") ~= nil, table.concat(ENVIADO, ","))
	check("sin premios ni pasos del servidor", table.find(ENVIADO, "volver") == nil and #ENVIADO == 1, table.concat(ENVIADO, ","))
	local meta2 = hijo(playerGui:FindFirstChild("DrillverseHUD"), "Meta")
	check("y vuelve la meta del taladro", meta2 ~= nil and meta2.Visible)
end
-- Segunda parcela abierta: PARCELAS, la que brilla y llegar.
function REABRIR.cap_viaje()
	arranca("hecha")
	player:SetAttribute("GuiaVistos", "cuevas")
	local t = manda(con({ zones = 2, drill = 3 }), 5, 28)
	check("empieza el viaje", player:GetAttribute("GuiaCapitulo") == "viaje", tostring(player:GetAttribute("GuiaCapitulo")))
	check("dice qué hay y qué tocar", dice(t.titulo, "otra parcela") and dice(t.texto, "Pulsa PARCELAS"), txt(t))
	check("el aro va a PARCELAS", Spotlight.current() == "viajeMinas", tostring(Spotlight.current()))
	check("y la tarjeta trae el botón", dice(t.boton, "parcelas"), txt(t))
	load("client/Controllers/HudController").goFromGuide("Minas")
	advance(1.5)
	local ventana = playerGui:FindFirstChild("DrillverseHUD"):FindFirstChild("Minas") -- la ventana, no el botón PARCELAS (se llaman igual)
	check("el botón abre la ventana", ventana ~= nil and ventana.Visible)
	check("dentro, el aro va a la parcela nueva", Spotlight.current() == "mina2", tostring(Spotlight.current()))
	ventana.Visible = false
	advance(1)
	check("si la cierra, vuelve a PARCELAS", Spotlight.current() == "viajeMinas", tostring(Spotlight.current()))
	en(2)
	manda(con({ zones = 2, drill = 3 }), 5, 1)
	check("al llegar, hecho", player:GetAttribute("GuiaCapitulo") == nil and haDicho("capViaje") and table.find(ENVIADO, "visto:viaje") ~= nil, table.concat(ENVIADO, ","))
	en(1)
end
-- El hangar del lote de Mecas, de mentira: solo lo que mira la guía.
local HANGAR = { veces = 0 }
local function hangar()
	local gui = make("ScreenGui")
	gui.Name = "HangarDeMecas"
	gui.Parent = playerGui
	local marco = make("Frame")
	marco.Name, marco.Visible = "Mecas", false
	marco.Size = UDim2.fromOffset(700, 400)
	marco.Parent = gui
	for _, clave in { "mecaPrecio", "mecaComprar", "mecaEquipar" } do
		local b = make("TextButton")
		b.Name, b.Size = clave, UDim2.fromOffset(120, 44)
		b:SetAttribute("Tutorial", clave)
		b.Parent = marco
	end
	HANGAR.marco = marco
	STUBS["client/Controllers/HangarController"] = function()
		return { abrir = function(desde) HANGAR.veces += 1 HANGAR.desde = desde marco.Visible = true return true end }
	end
	moduleFor("client/Controllers/HangarController")
	player:SetAttribute("MecaNivel", 0)
	player:SetAttribute("MecaPrecio", 15000)
	player:SetAttribute("MecaProgreso", 0)
end
local function botonHud(nombre)
	return hijo(playerGui:FindFirstChild("DrillverseHUD"):FindFirstChild("Accesos"), nombre)
end
function REABRIR.cap_mecas()
	arranca("hecha")
	hangar()
	player:SetAttribute("GuiaVistos", "cuevas,viaje")
	local t = manda(con({ coins = 100, piedras = 7, valor = 11, zones = 2, drill = 3 }), 5, 28)
	check("empieza el capítulo de los mecas", player:GetAttribute("GuiaCapitulo") == "mecas", tostring(player:GetAttribute("GuiaCapitulo")))
	check("dice la meta, lo que falta y qué tocar", dice(t.titulo, "meca") and dice(t.texto, "Te faltan 14.89K monedas") and dice(t.boton, "mecas"), txt(t))
	check("con la cuenta en la barra", cifra() == "111 / 15K", cifra())
	local boton = botonHud("Mecas")
	check("hay un botón MECAS", boton ~= nil and boton.Visible)
	check("y el aro lo señala", Spotlight.current() == "mecas", tostring(Spotlight.current()))
	boton.Activated:Fire()
	advance(1)
	check("abre el hangar", HANGAR.veces == 1 and HANGAR.desde == "hud", HANGAR.desde)
	check("dentro, el aro va al precio", Spotlight.current() == "mecaPrecio", tostring(Spotlight.current()))
	HANGAR.marco.Visible = false
	advance(1)
	check("al salir, hecho", player:GetAttribute("GuiaCapitulo") == nil and table.find(ENVIADO, "visto:mecas") ~= nil, table.concat(ENVIADO, ","))
end
function REABRIR.cap_tu_meca()
	arranca("hecha")
	hangar()
	player:SetAttribute("GuiaVistos", "cuevas,mecas")
	player:SetAttribute("MecaProgreso", 1)
	local t = manda(con({ coins = 15000 }), 5, 28)
	check("cuando le llega, lo dice", player:GetAttribute("GuiaCapitulo") == "tuMeca" and dice(t.titulo, "Te llega para un meca"), txt(t))
	local boton = botonHud("Mecas")
	local aviso = boton and boton:FindFirstChild("Llena")
	check("y el botón MECAS también", aviso ~= nil and aviso.Visible and aviso.Text == "¡TE LLEGA!", aviso and aviso.Text)
	load("client/Controllers/HudController").goFromGuide("Mecas")
	advance(1)
	check("dentro, COMPRAR", Spotlight.current() == "mecaComprar", tostring(Spotlight.current()))
	player:SetAttribute("MecaNivel", 1)
	player:SetAttribute("MecaObra", "1")
	HANGAR.marco.Visible = false
	t = manda(con({ coins = 0 }), 5, 1)
	check("mientras lo montan, espera", dice(t.titulo, "montando") and Spotlight.current() == nil, txt(t))
	player:SetAttribute("MecaObra", nil)
	player:SetAttribute("MecaEquipado", 1)
	t = manda(con({ coins = 0 }), 5, 1)
	check("montado, a subirse", dice(t.titulo, "Súbete") and dice(t.texto, "Pulsa H"), txt(t))
	player:SetAttribute("MecaMontado", 1)
	t = manda(con({ coins = 0 }), 5, 1)
	check("dentro del meca, a picar", dice(t.titulo, "Pica con tu meca"), txt(t))
	manda(con({ coins = 0, piedras = 2, valor = 5 }), 5, 1)
	check("con la primera roca, hecho", player:GetAttribute("GuiaCapitulo") == nil and haDicho("capTuMeca"), table.concat(dicho, ","))
end
-- Lo mismo con el hangar y el botón MI MECA de verdad: cada aro cae en un botón que se ve y que es el que toca.
function REABRIR.cap_hangar()
	arranca("hecha")
	moduleFor("client/Controllers/HangarController")
	local Hangar = load("client/Controllers/HangarController")
	local mudo = setmetatable({}, { __index = function() return function() end end })
	for _, n in { "MecaMinaCamara", "MecaMinaPiloto", "MecaMinaCuerpo", "MecaMinaRocas" } do STUBS["client/Controllers/" .. n] = function() return mudo end end
	local Meca = load("client/Controllers/MecaMinaController")
	task.spawn(function() Meca.start({ FireServer = function() end }) end)
	local cartera = player:FindFirstChild("leaderstats") or make("Folder")
	cartera.Name, cartera.Parent = "leaderstats", player
	local oro = cartera:FindFirstChild("Monedas") or make("IntValue")
	oro.Name, oro.Value, oro.Parent = "Monedas", 100, cartera
	local function pon(o) for _, n in { "MecaNivel", "MecaSiguiente", "MecaPrecio", "MecaProgreso", "MecaObra", "MecaObraFin", "MecaEquipado", "MecaMontado" } do player:SetAttribute(n, o[n]) end end
	local function aro(clave)
		local o = Spotlight.current() == clave and Spotlight.find(clave) or nil
		return o ~= nil and shownReal(o), tostring(Spotlight.current()) .. " " .. (if o then tostring(o.Name) else "sin botón")
	end
	pon({ MecaNivel = 0, MecaSiguiente = 1, MecaPrecio = 15000, MecaProgreso = 0 })
	player:SetAttribute("GuiaVistos", "cuevas,viaje")
	manda(con({ coins = 100, zones = 2, drill = 3 }), 5, 28)
	check("la meta del meca, en marcha", player:GetAttribute("GuiaCapitulo") == "mecas")
	botonHud("Mecas").Activated:Fire()
	advance(1.5)
	check("el aro, en el precio de verdad", aro("mecaPrecio"))
	Hangar.cerrar()
	advance(1.5)
	check("al cerrarlo, hecho", player:GetAttribute("GuiaCapitulo") == nil and table.find(ENVIADO, "visto:mecas") ~= nil, table.concat(ENVIADO, ","))
	oro.Value = 15000
	pon({ MecaNivel = 0, MecaSiguiente = 1, MecaPrecio = 15000, MecaProgreso = 1 })
	local t = manda(con({ coins = 15000 }), 5, 28)
	check("con las monedas, a comprarlo", player:GetAttribute("GuiaCapitulo") == "tuMeca" and dice(t.titulo, "Te llega"), txt(t))
	load("client/Controllers/HudController").goFromGuide("Mecas")
	advance(1.5)
	check("el aro, en COMPRAR de verdad", aro("mecaComprar"))
	oro.Value = 0
	pon({ MecaNivel = 0, MecaObra = 1, MecaObraFin = 1e9, MecaSiguiente = 2, MecaPrecio = 60000, MecaProgreso = 0 })
	Hangar.cerrar()
	t = manda(con({ coins = 0 }), 5, 1.5)
	check("en obra, a esperar sin aro", dice(t.titulo, "montando") and Spotlight.current() == nil, txt(t) .. " " .. tostring(Spotlight.current()))
	-- Al acabar la obra, el servidor lo deja equipado: solo falta subirse, con MI MECA.
	pon({ MecaNivel = 1, MecaSiguiente = 2, MecaPrecio = 60000, MecaProgreso = 0, MecaEquipado = 1 })
	t = manda(con({ coins = 0 }), 5, 1.5)
	check("montado: a subirse, con su tecla", dice(t.titulo, "Súbete") and dice(t.texto, "Pulsa H") and t.boton == "", txt(t) .. " " .. tostring(t.boton))
	check("el aro, en MI MECA", aro("miMeca"))
	setInput(true) advance(1)
	t = tarjeta()
	check("en táctil, por su nombre", dice(t.texto, "Toca MI MECA"), txt(t))
	setInput(false) advance(1)
	-- Si se lo ha quitado, antes va EQUIPAR.
	pon({ MecaNivel = 1, MecaSiguiente = 2, MecaPrecio = 60000, MecaProgreso = 0 })
	t = manda(con({ coins = 0 }), 5, 1.5)
	check("sin llevarlo puesto, al hangar", dice(t.texto, "MECAS") and Spotlight.current() == "mecas", txt(t))
	pon({ MecaNivel = 1, MecaSiguiente = 2, MecaPrecio = 60000, MecaProgreso = 0, MecaEquipado = 1, MecaMontado = 1 })
	t = manda(con({ coins = 0 }), 5, 1.5)
	check("arriba, a picar", dice(t.titulo, "Pica con tu meca"), txt(t))
	manda(con({ coins = 0, piedras = 2, valor = 5 }), 5, 1)
	check("con la primera roca, hecho", player:GetAttribute("GuiaCapitulo") == nil and table.find(ENVIADO, "visto:tuMeca") ~= nil, table.concat(ENVIADO, ","))
	check("ningún módulo da error por dentro", #ERRORS == 0, if ERRORS[1] then string.sub(ERRORS[1], 1, 260) else nil)
end
-- Sin los lotes de mecas y de minas privadas en el juego, ni se nombran ni hay botón.
function REABRIR.cap_sin_mecas()
	arranca("hecha")
	player:SetAttribute("GuiaVistos", "cuevas")
	manda(con({}), 5, 30)
	check("no empieza ninguno", player:GetAttribute("GuiaCapitulo") == nil, tostring(player:GetAttribute("GuiaCapitulo")))
	local boton = botonHud("Mecas")
	check("ni hay botón MECAS", boton == nil or not boton.Visible)
	local ids = {}
	for _, fila in BujiaGuia.capitulos() do ids[fila.id] = fila end
	check("la lista de Ayuda no promete lo que no hay", ids.mecas == nil and ids.tuMeca == nil and ids.minas == nil and ids.cuevas ~= nil)
end
-- Las minas privadas llegan en dos entregas: primero el servidor (atributos) y luego su pestaña en ROBOTS.
function REABRIR.cap_minas()
	arranca("hecha")
	player:SetAttribute("GuiaVistos", "cuevas,viaje,mecas,tuMeca")
	for nombre, valor in { MinaPrivada = true, MinaSitios = 1, MinaRobots = 0, MinaBotin = 0, MinaViajes = 0 } do player:SetAttribute(nombre, valor) end
	local function fila()
		for _, f in BujiaGuia.capitulos() do if f.id == "minas" then return f end end
		return nil
	end
	for nombre in { MinaPrivada = true, MinaSitios = 1, MinaRobots = 0 } do player:SetAttribute(nombre, nil) end
	manda(con({ zones = 2, drill = 3 }), 5, 40)
	check("sin el servidor de la mina, el capítulo no empieza", player:GetAttribute("GuiaCapitulo") == nil, tostring(player:GetAttribute("GuiaCapitulo")))
	check("ni se ofrece en Ayuda", fila() == nil)
	check("ni a petición", BujiaGuia.capitulo("minas") ~= true and player:GetAttribute("GuiaCapitulo") == nil)
	for nombre, valor in { MinaPrivada = true, MinaSitios = 1, MinaRobots = 0 } do player:SetAttribute(nombre, valor) end
	local ventana = playerGui:FindFirstChild("DrillverseHUD"):FindFirstChild("Miners")
	local botones = {}
	for _, clave in { "minaPestana", "minaEnviar", "minaRecoger" } do
		local b = make("TextButton")
		b.Name, b.Size, b.Visible = clave, UDim2.fromOffset(120, 44), clave == "minaPestana"
		b:SetAttribute("Tutorial", clave)
		b.Parent = ventana
		botones[clave] = b
	end
	local t = manda(con({ zones = 2, drill = 3 }), 5, 30)
	check("con la mina abierta, empieza", player:GetAttribute("GuiaCapitulo") == "minas", tostring(player:GetAttribute("GuiaCapitulo")))
	check("dice la meta y qué tocar", dice(t.titulo, "Tu mina privada") and dice(t.texto, "Pulsa ROBOTS"), txt(t))
	check("con el aro en ROBOTS", Spotlight.current() == "shopRobots", tostring(Spotlight.current()))
	ventana.Visible = true
	advance(1)
	check("dentro, el aro va a la pestaña", Spotlight.current() == "minaPestana", tostring(Spotlight.current()))
	botones.minaEnviar.Visible = true
	advance(1)
	check("en su pestaña, el aro va a ENVIAR", Spotlight.current() == "minaEnviar", tostring(Spotlight.current()))
	player:SetAttribute("MinaRobots", 1)
	advance(1)
	check("enviado: no hay nada que tocar todavía", Spotlight.current() == nil, tostring(Spotlight.current()))
	ventana.Visible = false
	t = manda(con({ zones = 2, drill = 3 }), 5, 1)
	check("y lo explica", dice(t.titulo, "Tu ayudante pica solo"), txt(t))
	player:SetAttribute("MinaBotin", 40)
	t = manda(con({ zones = 2, drill = 3 }), 5, 1)
	check("con botín, a recogerlo", dice(t.titulo, "Recoge el botín") and Spotlight.current() == "shopRobots", txt(t))
	player:SetAttribute("MinaBotin", 0)
	player:SetAttribute("MinaViajes", 1)
	manda(con({ zones = 2, drill = 3 }), 5, 1)
	check("recogido: hecho", player:GetAttribute("GuiaCapitulo") == nil and haDicho("capMinas") and table.find(ENVIADO, "visto:minas") ~= nil, table.concat(ENVIADO, ","))
end
-- Recién acabada la guía, con Setas cerrada (josemi en Play, punto 18: en la capa 2 salía ya el meca de 140.000 con cinco
-- capas y el taladro 3 por delante): manda la puerta de al lado, con lo que falta. El meca, después.
local function puertaAntes(touch, pantalla)
	mina(1, 2, 24, 24)
	player:SetAttribute("CombatField", 0)
	arranca("hecha", touch, pantalla)
	player:SetAttribute("GuiaVistos", "cuevas")
	player:SetAttribute("MecaNivel", 0)
	player:SetAttribute("MecaPrecio", 140000)
	local t = manda(con({ capas = 1 }), 5, 40)
	check("con Setas cerrada, el meca espera", player:GetAttribute("GuiaCapitulo") == nil and not haDicho("mecas"), tostring(player:GetAttribute("GuiaCapitulo")))
	local paso = hijo(hijo(playerGui, "Objetivo"), "Paso")
	-- Una línea sola y sin recortar: 14 px de FredokaOne son unos 0,52 por letra.
	local function cabe(cuando)
		local ancho = utf8.len(paso.Text) * 14 * 0.52
		check(cuando .. ", cabe en su línea", ancho <= paso.AbsoluteSize.X, string.format("%d de %d: %s", ancho, paso.AbsoluteSize.X, paso.Text))
	end
	check("la tarjeta dice la puerta y las dos cosas que faltan", t.visible and dice(t.titulo, "Abre el Bosque de Setas") and dice(t.texto, "5 capas y", "Taladro eléctrico"), txt(t))
	cabe("con las dos")
	t = manda(con({ capas = 5 }), 5, 2)
	check("con una por picar", dice(t.texto, "1 capa y", "Taladro eléctrico"), txt(t))
	cabe("con una")
	t = manda(con({ capas = 6, coins = 100 }), 5, 2)
	check("con las capas hechas, el taladro", dice(t.texto, "Taladro eléctrico") and not dice(t.texto, "capa"), txt(t))
	cabe("con el taladro solo")
	t = manda(con({ capas = 2, drill = 3 }), 5, 2)
	check("con el taladro, las capas", dice(t.texto, "4 capas más") and not dice(t.texto, "Taladro"), txt(t))
	cabe("con las capas solas")
	BujiaGuia.capitulo("mecas")
	advance(1)
	check("el meca se puede mirar si lo pide", player:GetAttribute("GuiaCapitulo") == "mecas", tostring(player:GetAttribute("GuiaCapitulo")))
	check("ningún módulo da error por dentro", #ERRORS == 0, if ERRORS[1] then string.sub(ERRORS[1], 1, 260) else nil)
end
function REABRIR.cap_puerta() puertaAntes(false) end
function REABRIR.cap_puerta_movil() puertaAntes(true, Vector2.new(812, 375)) end
-- Abierta Setas y visto el viaje, ya sale solo.
function REABRIR.cap_meca_despues()
	mina(1, 2, 24, 24)
	arranca("hecha")
	player:SetAttribute("GuiaVistos", "cuevas,viaje")
	player:SetAttribute("MecaNivel", 0)
	player:SetAttribute("MecaPrecio", 140000)
	local t = manda(con({ zones = 2, drill = 3 }), 5, 40)
	check("con Setas abierta, su gran meta", player:GetAttribute("GuiaCapitulo") == "mecas" and dice(t.titulo, "un meca"), txt(t))
end
-- La misma lección con la ventana ROBOTS de verdad (RobotShop y RobotMina), su lista y sus dos versiones.
-- o: dentro = robots en la mina, mejores = lo que suma LOS MEJORES (0 = no sale), botin
local function paqueteRobots(o)
	local function robot(poder, dentro)
		return { count = 1, stored = 0, followers = 0, level = 0, power = poder, price = 100 * poder, forSale = true, upgrade = false, perMinute = 10 * poder, each = 10 * poder,
			buyGain = 0, buyWeak = true, upWeak = false, place = 5, mina = if dentro then 1 else 0, mineGain = if (o.dentro or 0) < 2 then 5 else 0 }
	end
	local dentro = o.dentro or 0
	return {
		mina = { abierta = true, zona = 5, sitios = 2, usados = dentro, robots = {}, bonus = 1.2, siguiente = 8, libre = true, porMinuto = 12 * dentro, botin = o.botin or 0, viajes = 0, ganado = 0, mejores = o.mejores or 0 },
		robots = { Minibot = robot(1, dentro > 0), Topo = robot(2, dentro > 1) }, places = o.places or { { id = 5, name = "La mejor", zone = 5, robots = 2 - dentro, perMinute = 0 } }, zones = 5,
		used = 2, slots = 2, slotCost = 4000, slotGain = 0, slotWeak = true, escorts = 0, maxEscorts = 3, loads = { units = 0, delivering = 0, sold = 9 }, total = 12 * dentro,
	}
end
local function minaDeVerdad(touch, pantalla)
	remotesFolder:WaitForChild("RobotState") -- el servidor ya lo ha creado cuando entra el jugador
	arranca("hecha", touch, pantalla)
	player:SetAttribute("GuiaVistos", "cuevas,viaje,mecas,tuMeca")
	local function atributos(o) for nombre, valor in o do player:SetAttribute(nombre, valor) end end
	atributos({ MinaPrivada = true, MinaSitios = 2, MinaRobots = 0, MinaBotin = 0, MinaViajes = 0 })
	-- Una lista con desplazamiento mueve y corta lo de dentro, como en Roblox.
	local crudo = ABS_RECT
	ABS_RECT = function(object)
		local x, y, w, h = crudo(object)
		local node = object.__props.Parent
		while node and node.__props.ClassName ~= "ScreenGui" do
			if node.__props.ClassName == "ScrollingFrame" then
				node.ClipsDescendants = true
				y -= node.CanvasPosition.Y
			end
			node = node.__props.Parent
		end
		return x, y, w, h
	end
	local jugador = con({ zones = 5, drill = 6, robots = 2 })
	reparte("RobotState", paqueteRobots({ mejores = 30 }))
	local t = manda(jugador, 5, 28)
	check("empieza sin haber abierto antes ROBOTS", player:GetAttribute("GuiaCapitulo") == "minas", tostring(player:GetAttribute("GuiaCapitulo")))
	local ventana = playerGui:FindFirstChild("DrillverseHUD"):FindFirstChild("Miners")
	local foco = playerGui:FindFirstChild("BujiaFoco"):FindFirstChild("Foco")
	-- El aro está puesto en esa clave, se ve, y rodea un botón que está entero en pantalla y dentro de su lista.
	local function aro(clave)
		local o = Spotlight.current() == clave and Spotlight.find(clave) or nil
		if not o then
			return false, tostring(Spotlight.current())
		end
		local at, size = o.AbsolutePosition, o.AbsoluteSize
		local lista = o.Parent
		while lista and not lista:IsA("ScrollingFrame") and not lista:IsA("ScreenGui") do lista = lista.Parent end
		local dentro = true
		if lista and lista:IsA("ScrollingFrame") then
			dentro = at.Y >= lista.AbsolutePosition.Y - 1 and at.Y + size.Y <= lista.AbsolutePosition.Y + lista.AbsoluteSize.Y + 1
		end
		return shownReal(o) and foco.Visible and dentro, string.format("%s y=%d alto=%d a la vista=%s aro=%s", clave, at.Y, size.Y, tostring(dentro), tostring(foco.Visible))
	end
	local function visible(clave) -- lo que pone el botón que se ve en lo señalado
		local o = Spotlight.find(clave)
		if not o then return "nada" end
		if o:IsA("GuiButton") then return textOf(o) end
		for _, d in o:GetDescendants() do if d:IsA("GuiButton") and shownReal(d) then return textOf(d) end end
		return "nada"
	end
	load("client/Controllers/HudController").goFromGuide("Miners")
	advance(1.5)
	check("abre ROBOTS", ventana.Visible)
	check("el aro, en la pestaña de la mina que se ve", aro("minaPestana"))
	t = tarjeta()
	local regla = load("shared/Config/GuiaCapitulos")
	local function detalle() -- la tarjeta se aparta con la ventana abierta: se mira lo que diría
		local _, _, texto = load("client/Controllers/GuiaCapitulos").tarjeta()
		return tostring(texto)
	end
	check("y la llama por su nombre, MI MINA", dice(detalle(), "MI MINA"), detalle())
	-- Se cambia el tamaño con la ventana abierta: la pestaña que se señalaba ya no es la que se ve.
	local otra = if pantalla.X > 1000 then Vector2.new(480, 270) else Vector2.new(1366, 768)
	for _, tamano in { otra, pantalla } do
		setScreen(tamano)
		advance(1.5)
		local ok, por = aro("minaPestana")
		check(string.format("a %dx%d, el aro sigue en la pestaña que se ve", tamano.X, tamano.Y), ok, por)
	end
	Spotlight.find("minaPestana").Activated:Fire()
	advance(1)
	check("en MI MINA, el aro va al paso que toca", aro("minaEnviar"))
	check("y la guía dice lo que pone su botón", visible("minaEnviar") == "LOS MEJORES" and dice(detalle(), "LOS MEJORES"), visible("minaEnviar") .. " / " .. detalle())
	reparte("RobotState", paqueteRobots({}))
	advance(1)
	check("si el botón es ENVIAR, dice ENVIAR", visible("minaEnviar") == "ENVIAR" and dice(detalle(), "ENVIAR"), visible("minaEnviar") .. " / " .. detalle())
	-- Enviados; mientras pican baja por la lista, y llega el botín.
	reparte("RobotState", paqueteRobots({ dentro = 2 }))
	atributos({ MinaRobots = 2 })
	advance(1)
	check("enviados: nada que tocar", Spotlight.current() == nil, tostring(Spotlight.current()))
	local recoger = Spotlight.find("minaRecoger")
	local lista = recoger
	while lista and not lista:IsA("ScrollingFrame") and not lista:IsA("ScreenGui") do lista = lista.Parent end
	if lista and lista:IsA("ScrollingFrame") then lista.CanvasPosition = Vector2.new(0, 376) end
	reparte("RobotState", paqueteRobots({ dentro = 2, botin = 40 }))
	atributos({ MinaBotin = 40 })
	advance(1)
	check("con botín, el aro va al botón de recoger y se ve", aro("minaRecoger"))
	check("y lo llama como pone", dice(detalle(), visible("minaRecoger")), visible("minaRecoger") .. " / " .. detalle())
	if lista and lista:IsA("ScrollingFrame") then
		lista.CanvasPosition = Vector2.new(0, 376)
		advance(1.5)
		check("si el jugador vuelve a bajar la lista, no se la quita de las manos", lista.CanvasPosition.Y == 376, tostring(lista.CanvasPosition.Y))
	end
	atributos({ MinaBotin = 0, MinaViajes = 1 })
	advance(1)
	check("recogido: hecho", player:GetAttribute("GuiaCapitulo") == nil and table.find(ENVIADO, "visto:minas") ~= nil, table.concat(ENVIADO, ","))
	-- Con todos dentro de la mina privada, la parcela no gana nada, pero ellos sí.
	local hechos = load("client/Controllers/GuiaCapitulos").hechos()
	check("la guía cuenta lo que ganan en la mina", hechos.porMinuto == 24, tostring(hechos.porMinuto))
	ABS_RECT = crudo
	check("ningún módulo da error por dentro", #ERRORS == 0, if ERRORS[1] then string.sub(ERRORS[1], 1, 260) else nil)
end
function REABRIR.cap_minas_pc() minaDeVerdad(false, Vector2.new(1366, 768)) end
function REABRIR.cap_minas_chico() minaDeVerdad(true, Vector2.new(480, 270)) end
function REABRIR.cap_minas_movil() minaDeVerdad(true, Vector2.new(812, 375)) end
-- Repetir desde Ayuda, saltar y seguir.
function REABRIR.cap_repetir()
	arranca("hecha")
	player:SetAttribute("GuiaVistos", "cuevas,viaje,mecas,tuMeca,minas")
	local t = manda(con({}), 5, 4)
	local function fila(id)
		for _, f in BujiaGuia.capitulos() do if f.id == id then return f end end
		return {}
	end
	check("los básicos, hechos y repetibles", fila("picar").como == "hecho" and fila("picar").boton == "OTRA VEZ", fila("picar").boton)
	BujiaGuia.capitulo("picar")
	t = manda(con({}), 5, 1)
	check("repite PICA", dice(t.titulo, "Pica aquí") and player:GetAttribute("GuiaCapitulo") == "picar", txt(t))
	check("y en la lista se puede saltar", fila("picar").como == "marcha" and fila("picar").boton == "SALTAR", fila("picar").boton)
	manda(con({ piedras = 1, valor = 2 }), 5, 1)
	check("con una roca, hecho", player:GetAttribute("GuiaCapitulo") == nil and haDicho("capPicar"), table.concat(dicho, ","))
	BujiaGuia.capitulo("vender")
	t = manda(con({ piedras = 1, valor = 2 }), 5, 1)
	check("repite VENDE", dice(t.titulo, "Vende") and dice(t.boton, "vender"), txt(t))
	manda(con({ coins = 42 }), 5, 1)
	check("con la venta, hecho", player:GetAttribute("GuiaCapitulo") == nil and haDicho("capVender"), table.concat(dicho, ","))
	check("repetir no manda nada al servidor", #ENVIADO == 0, table.concat(ENVIADO, ","))
	BujiaGuia.capitulo("ayudantes")
	t = manda(con({}), 5, 1)
	check("repite AYUDANTES", dice(t.texto, "ROBOTS") and Spotlight.current() == "shopRobots", txt(t))
	BujiaGuia.capitulo("ayudantes")
	advance(1)
	check("el mismo botón la salta", player:GetAttribute("GuiaCapitulo") == nil and haDicho("saltar"), table.concat(dicho, ","))
end
function REABRIR.cap_saltar()
	mina(1, 1, 22, 22)
	arranca("hecha")
	manda(con({}), 5, 28)
	check("(las cuevas, en marcha)", player:GetAttribute("GuiaCapitulo") == "cuevas")
	BujiaGuia.skip()
	advance(3)
	check("se salta y no vuelve", player:GetAttribute("GuiaCapitulo") == nil and table.find(ENVIADO, "visto:cuevas") ~= nil, table.concat(ENVIADO, ","))
	manda(con({}), 5, 30)
	check("ni al rato", player:GetAttribute("GuiaCapitulo") == nil, tostring(player:GetAttribute("GuiaCapitulo")))
	check("queda como hecha en la lista", BujiaGuia.capitulos()[5].como == "hecho", BujiaGuia.capitulos()[5].id)
end
-- Si no le hace caso, la tarjeta no se queda para siempre.
function REABRIR.cap_parado()
	mina(1, 1, 22, 22)
	arranca("hecha")
	manda(con({}), 5, 28)
	check("(las cuevas, en marcha)", player:GetAttribute("GuiaCapitulo") == "cuevas")
	advance(250)
	check("sin avanzar 4 minutos, se aparta", player:GetAttribute("GuiaCapitulo") == nil)
	check("y no se da por vista", table.find(ENVIADO, "visto:cuevas") == nil, table.concat(ENVIADO, ","))
end
-- La guía básica en marcha: la lista lo refleja y el botón la salta y la sigue.
function REABRIR.cap_cadena()
	arranca("nueva")
	manda({ coins = 19, piedras = 7, valor = 11 }, 4, 5)
	local function fila(id)
		for _, f in BujiaGuia.capitulos() do if f.id == id then return f end end
		return {}
	end
	check("AYUDANTES en marcha", fila("ayudantes").como == "marcha" and fila("ayudantes").boton == "SALTAR", tostring(fila("ayudantes").como))
	check("lo anterior, hecho y sin botón", fila("mejorar").como == "hecho" and fila("mejorar").boton == nil, tostring(fila("mejorar").boton))
	check("las cuevas esperan", fila("cuevas").como == "cerrado" and dice(fila("cuevas").texto, "Primero"), tostring(fila("cuevas").texto))
	BujiaGuia.capitulo("ayudantes")
	advance(6)
	check("SALTAR la salta", not BujiaGuia.isActive() and table.find(ENVIADO, "saltada") ~= nil, table.concat(ENVIADO, ","))
	check("y ofrece SEGUIR", fila("ayudantes").como == "listo" and fila("ayudantes").boton == "SEGUIR", tostring(fila("ayudantes").boton))
	BujiaGuia.capitulo("ayudantes")
	advance(2)
	check("SEGUIR la retoma", BujiaGuia.isActive() and table.find(ENVIADO, "volver") ~= nil, table.concat(ENVIADO, ","))
end
-- Ayuda, pestaña LECCIONES, con el HUD entero y sus botones de verdad: repetir, saltar y empezar otra.
local function ventanaAyuda()
	local ventana = playerGui:FindFirstChild("DrillverseHUD"):FindFirstChild("Ayuda")
	local function abre()
		botonHud("Ayuda").Activated:Fire()
		advance(1)
	end
	local function fila(id)
		for _, d in ventana:GetDescendants() do if d.Name == "Leccion" .. id and shown(d) then return d end end
		return nil
	end
	local function pulsa(id)
		fila(id):FindFirstChild("Hacer").Activated:Fire()
		advance(1.5)
	end
	local function pone(id)
		local f = fila(id)
		local b = f and f:FindFirstChild("Hacer")
		return (f and f:FindFirstChild("Texto").Text or "no está") .. " / " .. (if b and b.Visible then textOf(b) else "sin botón")
	end
	local function pestana()
		for _, d in ventana:GetDescendants() do
			if d:IsA("GuiButton") and shown(d) and textOf(d) == "LECCIONES" then d.Activated:Fire() break end
		end
		advance(0.5)
	end
	return ventana, abre, fila, pulsa, pone, pestana
end
local function lecciones(touch, pantalla)
	mina(1, 1, 22, 22)
	arranca("hecha", touch, pantalla)
	player:SetAttribute("GuiaVistos", "viaje,mecas,tuMeca,minas")
	manda(con({}), 5, 4)
	local ventana, abre, fila, pulsa, pone, pestana = ventanaAyuda()
	local lista = hijo(ventana, "Lista")
	abre()
	check("AYUDA se abre por el principio", ventana.Visible and (if touch then lista.CanvasPosition.Y == 0 else fila("picar") == nil))
	pestana()
	check("la pestaña LECCIONES enseña las que hay", fila("picar") ~= nil and fila("cuevas") ~= nil, tostring(fila("picar")))
	check("las hechas se repiten y las cuevas se empiezan", dice(pone("picar"), "OTRA VEZ") and dice(pone("cuevas"), "EMPEZAR"), pone("picar") .. " | " .. pone("cuevas"))
	pulsa("picar")
	local t = manda(con({}), 5, 1)
	check("OTRA VEZ cierra la ventana y la empieza", not ventana.Visible and player:GetAttribute("GuiaCapitulo") == "picar" and dice(t.titulo, "Pica aquí"), txt(t))
	abre()
	check("con una en marcha, AYUDA abre por las lecciones", fila("picar") ~= nil and (not touch or lista.CanvasPosition.Y > 0))
	check("y dice por dónde va y cómo saltarla", dice(pone("picar"), "Ahora: ¡Pica aquí!") and dice(pone("picar"), "SALTAR"), pone("picar"))
	local GuiService = game:GetService("GuiService")
	local salta = fila("picar"):FindFirstChild("Hacer")
	GuiService.SelectedObject = salta -- con mando
	pulsa("picar")
	check("con mando, SALTAR no pierde el botón elegido", GuiService.SelectedObject == salta, tostring(GuiService.SelectedObject and GuiService.SelectedObject.Name))
	check("SALTAR la quita sin cerrar la ventana", ventana.Visible and player:GetAttribute("GuiaCapitulo") == nil and dice(pone("picar"), "OTRA VEZ"), pone("picar"))
	pulsa("cuevas")
	t = manda(con({}), 5, 1)
	check("EMPEZAR lleva a las cuevas", not ventana.Visible and player:GetAttribute("GuiaCapitulo") == "cuevas" and dice(t.titulo, "Vacía la capa"), txt(t))
	check("nada de esto pide pasos ni premios al servidor", #ENVIADO == 0, table.concat(ENVIADO, ","))
end
function REABRIR.cap_ayuda() lecciones(false) end
function REABRIR.cap_ayuda_movil() lecciones(true, Vector2.new(812, 375)) end
-- Una guía cada vez (josemi, 25-12): SALTAR en AYUDANTES, OTRA VEZ en PICA y SEGUIR en AYUDANTES. PICA se quedaba en
-- marcha encima de la guía básica, con el único SALTAR, y ese botón saltaba la básica y dejaba PICA.
local AHORRO = { coins = 19, piedras = 7, valor = 11 }
local function veces(que) local n = 0 for _, e in ENVIADO do if e == que then n += 1 end end return n end
local function cruce(touch, pantalla)
	mina(1, 1, 22, 22)
	arranca("nueva", touch, pantalla)
	player:SetAttribute("GuiaVistos", "cuevas,viaje,mecas,tuMeca,minas")
	manda(AHORRO, 4, 5)
	local ventana, abre, fila, pulsa, pone, pestana = ventanaAyuda()
	local function saltares()
		local n = 0
		for _, f in BujiaGuia.capitulos() do if f.boton == "SALTAR" then n += 1 end end
		return n
	end
	check("(la guía básica va por AYUDANTES)", BujiaGuia.isActive() and player:GetAttribute("GuiaCapitulo") == nil)
	abre() pestana()
	check("AYUDANTES se puede saltar, y nada más", dice(pone("ayudantes"), "SALTAR") and dice(pone("picar"), "sin botón") and saltares() == 1, pone("ayudantes") .. " | " .. pone("picar"))
	pulsa("ayudantes")
	check("SALTAR la quita", not BujiaGuia.isActive() and veces("saltada") == 1 and dice(pone("ayudantes"), "SEGUIR"), pone("ayudantes") .. " " .. table.concat(ENVIADO, ","))
	advance(3)
	pulsa("picar")
	local t = manda(AHORRO, 4, 1)
	check("OTRA VEZ en PICA la empieza", player:GetAttribute("GuiaCapitulo") == "picar" and dice(t.titulo, "Pica aquí"), txt(t))
	abre() pestana()
	check("AYUDANTES ofrece SEGUIR", dice(pone("ayudantes"), "SEGUIR"), pone("ayudantes"))
	pulsa("ayudantes")
	t = manda(AHORRO, 4, 1)
	check("SEGUIR retoma la básica y aparta PICA", BujiaGuia.isActive() and player:GetAttribute("GuiaCapitulo") == nil and saltares() == 1, tostring(player:GetAttribute("GuiaCapitulo")) .. " " .. saltares())
	check("la tarjeta es la del robot, con lo que falta", dice(t.titulo, "Pica más") and (dice(t.texto, "14") or (pantalla ~= nil and pantalla.Y < 310)), txt(t)) -- con menos de 310 px de alto, la tarjeta es solo la orden y su barra
	abre() pestana()
	check("el único SALTAR es el de AYUDANTES", dice(pone("ayudantes"), "SALTAR") and dice(pone("picar"), "sin botón"), pone("ayudantes") .. " | " .. pone("picar"))
	pulsa("ayudantes")
	check("y salta la básica, sin dejar otra debajo", not BujiaGuia.isActive() and player:GetAttribute("GuiaCapitulo") == nil and veces("saltada") == 2 and dice(pone("ayudantes"), "SEGUIR"), pone("ayudantes") .. " " .. table.concat(ENVIADO, ","))
	-- La inversa: con PICA en marcha, saltarla no toca la básica, que sigue ofreciéndose.
	advance(3)
	pulsa("picar")
	abre() pestana()
	check("con PICA en marcha, el único SALTAR es el suyo", dice(pone("picar"), "SALTAR") and dice(pone("ayudantes"), "SEGUIR") and saltares() == 1, pone("picar") .. " | " .. pone("ayudantes"))
	pulsa("picar")
	check("saltarla quita PICA y nada más", player:GetAttribute("GuiaCapitulo") == nil and not BujiaGuia.isActive() and veces("saltada") == 2, table.concat(ENVIADO, ","))
	check("y se puede seguir con AYUDANTES", dice(pone("ayudantes"), "SEGUIR") and dice(pone("picar"), "OTRA VEZ"), pone("ayudantes") .. " | " .. pone("picar"))
	pulsa("ayudantes")
	check("ningún módulo da error por dentro", #ERRORS == 0 and BujiaGuia.isActive(), if ERRORS[1] then string.sub(ERRORS[1], 1, 260) else nil)
end
function REABRIR.cap_cruce() cruce(false) end
function REABRIR.cap_cruce_movil() cruce(true, Vector2.new(812, 375)) end
function REABRIR.cap_cruce_chico() cruce(true, Vector2.new(480, 270)) end
-- Con AYUDA abierta la guía básica sigue: la lista se pone al día sola (la misión llega después del estado) y un botón
-- que se ha quedado viejo no hace otra cosa.
function REABRIR.cap_ayuda_viva()
	arranca("nueva")
	manda({ coins = 60, drill = 1 }, 3, 5)
	local ventana, abre, fila, pulsa, pone, pestana = ventanaAyuda()
	abre() pestana()
	check("(va por MEJORAR)", dice(pone("mejorar"), "SALTAR") and dice(pone("ayudantes"), "sin botón"), pone("mejorar") .. " | " .. pone("ayudantes"))
	local GuiService = game:GetService("GuiService")
	local elegido = fila("mejorar"):FindFirstChild("Hacer")
	GuiService.SelectedObject = elegido -- con mando
	reparte("State", estado({ coins = 19, piedras = 7, valor = 11 }))
	reparte("QuestState", mision(4))
	advance(1.2)
	check("con la ventana abierta pasa a AYUDANTES", dice(pone("ayudantes"), "SALTAR") and dice(pone("mejorar"), "sin botón"), pone("ayudantes") .. " | " .. pone("mejorar"))
	local ahora = GuiService.SelectedObject
	check("con mando, el elegido pasa a un botón que se ve", ahora ~= nil and ahora ~= elegido and shownReal(ahora), tostring(ahora and ahora.Name))
	check("la ventana sigue abierta y la guía también", ventana.Visible and BujiaGuia.isActive())
	-- Un SALTAR viejo: la básica acaba justo antes del toque.
	BujiaGuia.capitulo("ayudantes", "OTRA VEZ")
	advance(0.5)
	check("un botón viejo no hace lo que ya no pone", BujiaGuia.isActive() and player:GetAttribute("GuiaCapitulo") == nil and veces("saltada") == 0, table.concat(ENVIADO, ","))
	BujiaGuia.capitulo("picar", "OTRA VEZ")
	advance(0.5)
	check("ni empieza otra con la básica en marcha", BujiaGuia.isActive() and player:GetAttribute("GuiaCapitulo") == nil, tostring(player:GetAttribute("GuiaCapitulo")))
end
-- CUEVAS ya vista, se repite, se cambia a PICA y se acaba PICA: a los diez minutos CUEVAS volvía sola (josemi, 25-12).
function REABRIR.cap_aparcada()
	mina(1, 1, 22, 22)
	arranca("hecha")
	player:SetAttribute("GuiaVistos", "cuevas,viaje,mecas,tuMeca,minas")
	manda(con({}), 5, 4)
	BujiaGuia.capitulo("cuevas", "OTRA VEZ")
	manda(con({}), 5, 1)
	check("(CUEVAS, otra vez)", player:GetAttribute("GuiaCapitulo") == "cuevas")
	BujiaGuia.capitulo("picar", "OTRA VEZ")
	manda(con({}), 5, 1)
	check("se cambia a PICA", player:GetAttribute("GuiaCapitulo") == "picar")
	manda(con({ piedras = 1, valor = 2 }), 5, 1)
	check("y se acaba PICA", player:GetAttribute("GuiaCapitulo") == nil and haDicho("capPicar"), table.concat(dicho, ","))
	local volvio = nil
	for _ = 1, 66 do
		advance(10)
		volvio = volvio or player:GetAttribute("GuiaCapitulo")
	end
	check("pasados diez minutos no vuelve sola", volvio == nil, tostring(volvio))
	for _, f in BujiaGuia.capitulos() do
		if f.id == "cuevas" then check("y en la lista sigue vista", f.como == "hecho" and f.boton == "OTRA VEZ", f.como .. " " .. tostring(f.boton)) end
	end
end
-- La que nunca se ha visto y se apartó por no hacerle caso, esa sí vuelve.
function REABRIR.cap_aplazada()
	mina(1, 1, 22, 22)
	arranca("hecha")
	player:SetAttribute("GuiaVistos", "viaje,mecas,tuMeca,minas")
	manda(con({}), 5, 28)
	check("(CUEVAS, sola)", player:GetAttribute("GuiaCapitulo") == "cuevas")
	advance(250)
	check("sin hacerle caso se aparta", player:GetAttribute("GuiaCapitulo") == nil)
	advance(300)
	check("a los cinco minutos, no", player:GetAttribute("GuiaCapitulo") == nil, tostring(player:GetAttribute("GuiaCapitulo")))
	advance(340)
	check("a los diez, vuelve", player:GetAttribute("GuiaCapitulo") == "cuevas", tostring(player:GetAttribute("GuiaCapitulo")))
end
-- Primer taladro al alcance y la mochila llena a la vez: una sola orden, vender (josemi, 25-12).
local function llena(touch, pantalla)
	arranca("nueva", touch, pantalla)
	local t = manda({ coins = 79, drill = 1, piedras = 25, valor = 40 }, 3, 6)
	check("con la mochila llena, vender", dice(t.titulo, "Vende") and dice(t.boton, "vender"), txt(t))
	check("ni el aro ni Bujía mandan a comprar", Spotlight.current() ~= "drills" and Spotlight.current() ~= "buy" and not haDicho("taladro"), tostring(Spotlight.current()) .. " " .. table.concat(dicho, ","))
	advance(8)
	local aviso = playerGui:FindFirstChild("DrillverseAvisoCentral")
	local titulo = aviso and hijo(aviso, "Aviso") and hijo(hijo(aviso, "Aviso"), "Titulo").Text
	check("ni sale el aviso «Ir a comprarlo»", titulo ~= "¡YA TIENES PARA UN TALADRO!", titulo)
	t = manda({ coins = 119, drill = 1 }, 3, 2)
	check("vendida, a por el taladro", dice(t.titulo, "Mejora tu taladro"), txt(t))
end
function REABRIR.taladro_llena() llena(false) end
function REABRIR.taladro_llena_movil() llena(true, Vector2.new(812, 375)) end
-- Las rocas y el puesto, con nombre y metros en su marcador.
function REABRIR.cap_marcador()
	mina(1, 1, 22, 22)
	arranca("hecha")
	manda(con({}), 5, 28)
	rootPart.Position = roca.Position + Vector3.new(-40, 0, 0)
	rootPart.CFrame = CFrame.new(rootPart.Position)
	advance(1)
	local marcador = playerGui:FindFirstChild("DistanciaGuia")
	local texto = marcador and marcador:FindFirstChildWhichIsA("TextLabel")
	check("«Rocas · 40 m»", texto ~= nil and texto.Text == "Rocas · 40 m", texto and texto.Text)
	en(1)
end

if ESCENARIO ~= "" then
	print("Reabrir: " .. ESCENARIO)
	REABRIR[ESCENARIO]()
else
------------------------------------------------------------------ LA GUÍA ENTERA
print("La guía con el HUD entero")
arranca("nueva")

-- Paso 3 con dinero: el taladro de mano.
manda({ coins = 79, drill = 1, piedras = 0 }, 3, 4)
check("la guía está en marcha", BujiaGuia.isActive() == true)
-- Taladro comprado (quedan 19). Pica una roca para probarlo.
manda({ coins = 19, piedras = 0 }, 4, 1)
local t = manda({ coins = 19, piedras = 1, valor = 2 }, 4, 2)

print(" El caso de Play: 19 monedas, 7/25 (≈11), estado a trozos")
t = manda({ coins = 19, piedras = 7, valor = 11, parcial = true }, 4, 1)
check("no manda a la tienda sin dinero", not dice(t.titulo, "robot") and not dice(t.texto, "ROBOTS"), txt(t))
check("dice picar", dice(t.titulo, "Pica"), txt(t))
check("dice cuánto falta (14)", dice(t.texto, "14"), txt(t))
check("Bujía no se ha despedido", not haDicho("fin") and BujiaGuia.isActive() and not table.find(ENVIADO, "hecha"), table.concat(dicho, ","))

print(" Estados a trozos y completos, alternados")
local titulos = {}
for i = 1, 8 do
	t = manda({ coins = 19, piedras = 7, valor = 11, parcial = i % 2 == 0, viejo = i > 4 }, 4, 0.5)
	titulos[t.titulo .. t.texto] = true
end
local n = 0
for _ in titulos do n += 1 end
check("la tarjeta no baila (un solo texto)", n == 1, n)

print(" Vender y comprar")
t = manda({ coins = 19, piedras = 16, valor = 25, parcial = true }, 4, 1)
check("cuando con la mochila llega, dice vender", dice(t.titulo, "Vende"), txt(t))
check("la tarjeta trae el botón para vender", dice(t.boton, "vender"), txt(t))
t = manda({ coins = 44, parcial = true }, 4, 1)
check("con dinero, comprar en ROBOTS", dice(t.texto, "ROBOTS") and dice(t.titulo, "robot"), txt(t))
check("la tarjeta trae el botón para abrir la tienda", dice(t.boton, "robots"), txt(t))
check("Bujía avisa de que ya le llega", haDicho("robotCompra"), table.concat(dicho, ","))

print(" Gasta en otra cosa y vuelve a faltar")
t = manda({ coins = 10, parcial = true }, 4, 1)
check("vuelve a picar con lo que falta (34)", dice(t.titulo, "Pica") and dice(t.texto, "34"), txt(t))

print(" Al cambiar de zona")
rootPart.Position = Vector3.new(0, 6, 40)
rootPart.CFrame = CFrame.new(rootPart.Position)
t = manda({ coins = 19, piedras = 7, valor = 11, parcial = true }, 4, 1)
check("en la plaza no manda a comprar", not dice(t.titulo, "robot"), txt(t))
check("en la plaza sigue diciendo cuánto falta", dice(t.texto, "14"), txt(t))
t = manda({ coins = 19, piedras = 7, valor = 11, parcial = true, zones = 2, precio = 352 }, 4, 1)
check("al abrir otra parcela cambia el precio y la cuenta (322)", dice(t.texto, "322"), txt(t))
rootPart.Position = centro
rootPart.CFrame = CFrame.new(centro)

print(" De vuelta a la parcela")
manda({ coins = 19, piedras = 7, valor = 11, parcial = true }, 4, 1)
check("sigue en marcha tras volver a la parcela", BujiaGuia.isActive())

print(" El ayudante, hasta su primera venta")
t = manda({ coins = 0, robots = 1 }, 5, 4)
check("comprado: Bujía sigue", BujiaGuia.isActive() and not haDicho("fin"), table.concat(dicho, ","))
check("la tarjeta manda mirarlo", dice(t.titulo, "Mira"), txt(t))
local mio = robotMio()
mio:SetAttribute("Venta", "va")
t = manda({ coins = 0, robots = 1, parcial = true, carga = 4 }, 5, 1)
check("cuando va a vender, lo dice", dice(t.texto, "vender"), txt(t))
check("todavía no se despide", not haDicho("fin") and not table.find(ENVIADO, "hecha"))
t = manda({ coins = 6, robots = 1, parcial = true, vendido = 6 }, 5, 6)
check("primera venta vista: Bujía lo celebra y se despide", haDicho("ayudanteVende") and haDicho("fin"), table.concat(dicho, ","))
check("la guía queda guardada como hecha", table.find(ENVIADO, "hecha") ~= nil and not BujiaGuia.isActive(), table.concat(ENVIADO, ","))
end

if #ERRORS > 0 then
	print("\nAvisos del doble:")
	for _, e in ERRORS do
		print("  · " .. string.sub(e, 1, 600))
	end
end
print(string.format("\n%d bien, %d mal", passed, failed))
