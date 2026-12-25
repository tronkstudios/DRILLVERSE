-- Bujía enseña a jugar al empezar (pensado para niños de 5 años): frases cortísimas, cada una con
-- un dibujo grande, y un aro que late sobre el botón que hay que tocar.
--   Modo parcelas (el activo): ¡Sígueme! → ¡Pica aquí! → ¡A tu mochila! → ¡Vende tus piedras! →
--   ¡Mejora tu taladro! → ¡Prueba tu taladro! → ahorrar para el primer robot (picar o vender, con lo que
--   falta) → comprarlo → verlo picar, cargar y vender. Bujía se despide con su primera venta, no antes
--   (josemi, 25-12). Después, ayudas sueltas: una vez en la partida y solo cuando vienen a cuento.
-- No es una segunda guía: los pasos son la cadena de misiones de Bujía (MissionService) y la
-- tarjeta con flecha sigue siendo GuideController. Aquí Bujía solo explica lo que el servidor ya
-- ha confirmado (State y QuestState), así que al volver a entrar sigue donde iba, no repite lo hecho
-- y quien se adelanta no tiene que esperar. «Más sitio» y «Prueba tu taladro» salen en la tarjeta con
-- BujiaGuia.objetivo.
-- Se puede saltar (botón «Saltar» de la caja, dos toques, o la fila del menú de ajustes). Saltada o
-- terminada, se guarda en la partida (GuiaService) y no vuelve. Desde los ajustes se repite sin premios.
-- Piezas que reutiliza: BujiaDialogue (caja con su cara y el dibujo) y Spotlight (aro y cartel).
-- Bóveda: «First-Time User Experience and Onboarding» y «Tutorial Step Design Patterns» (una frase, un
-- destino y un señalador; dibujos antes que texto; si se atasca, primero se resalta el destino).
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tutorial = require(Shared.Config.Tutorial)
local Formulas = require(Shared.Formulas)
local Zonas = require(Shared.Zonas)
local Mapas = require(Shared.Config.Mapas)
local Parcelas = require(Shared.Config.Parcelas)
local BujiaDialogue = require(script.Parent.BujiaDialogue)
local Spotlight = require(script.Parent.Spotlight)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)
local HudLayout = require(script.Parent.HudLayout)
local Controls = require(script.Parent.Controles)
local Capitulos = require(script.Parent.GuiaCapitulos) -- viaje, cuevas, minas y mecas, y repetir lo básico

local player = Players.LocalPlayer
local GUIA, ROTULOS = Tutorial.GUIA, Tutorial.GUIA_ROTULOS

local BujiaGuia = {}
BujiaGuia.LAST_STEP = 4 -- paso de la cadena de Bujía con el que acaba (4 = abrir la segunda zona: la mina;
-- en modo parcelas, 4 = hazte un robot: la segunda parcela se abre sola con el taladro y no acaba la guía)

local state, quest = nil, nil -- últimos State y QuestState
local robotPrecio = nil -- último precio conocido del robot más barato (Tutorial.robotPrecio)

-- Cómo va el primer robot: picar, vender, comprar, pon, mira o vendido (Tutorial.ayudante).
local function robotPlan()
	local stored = 0
	for _, robot in if quest and type(quest.robots) == "table" then quest.robots else {} do
		stored += tonumber(robot.stored) or 0
	end
	return Tutorial.ayudante(state, Formulas.SHINY_MULTIPLIER, stored, robotPrecio, player:GetAttribute("RobotVendido"))
end

-- ¿Ya no hay nada básico que explicar? En modo parcelas la guía dura hasta la primera venta del robot: con el
-- paso ya cobrado y el robot trabajando (o guardado), Bujía sigue.
local function pasada(info, s)
	if (info.step or 0) > BujiaGuia.LAST_STEP then
		if Parcelas.ON and s ~= nil then
			local que = robotPlan().que
			return que ~= "mira" and que ~= "pon" and que ~= "vendido"
		end
		return true
	end
	return not Parcelas.ON and s ~= nil and (s.zones or 1) >= 2
end

local remote = nil
local status = nil -- "nueva", "saltada", "hecha" (atributo GuiaBujia que pone GuiaService)
local active = false
local said = {} -- momentos ya contados en esta sesión
local before = nil -- foto de lo que había en la vuelta anterior: { step, progress, count, backpack, drill }
local lastMove, reminded = os.clock(), {}
local guide = nil -- GuideController (para que lata el destino del mundo)
local aro = nil -- botón del HUD que se señala: { key, hasta }
local prueba = nil -- piedras que llevaba al estrenar el taladro (paso 4): con una más, ya lo ha probado
local estrenado = false -- ya ha picado con el taladro nuevo: ahora toca el primer robot
local mirando = 0 -- cuándo empezó a mirar a su primer robot
local esperando = false -- el robot tarda en cobrar: la tarjeta queda libre y Bujía solo espera para celebrarlo
local vistos = {} -- ayudas sueltas ya contadas (atributo GuiaVistos, más las de esta sesión)
local ayudaAt = 0 -- cuándo salió la última ayuda suelta
local mochilaHasta = 0 -- hasta cuándo pide la tarjeta «¡Más sitio!»
local llenaVista = false -- la mochila se ha llenado alguna vez en esta sesión
local settingsLabel = nil -- rehace el texto de la fila del menú de ajustes
-- El servidor atiende una petición por segundo y descarta las demás: aquí hacen cola.
local cola, enviado = {}, -10
local function despacha()
	if remote and cola[1] and os.clock() - enviado >= 1.1 then
		enviado = os.clock()
		remote:FireServer(table.remove(cola, 1))
	end
end
local function enviar(accion)
	table.insert(cola, accion)
	despacha()
end

------------------------------------------------------------------ REGLAS (sin pantalla: se prueban)
-- Paso de la cadena de Bujía que se está haciendo, o nil si la guía ya no tiene nada que decir.
local function bujia(questState)
	local info = questState and questState.npcs and questState.npcs.Bujia
	if not info or (info.status ~= "active" and info.status ~= "ready" and info.status ~= "new") then
		return nil
	end
	return info
end

-- ¿Toca enseñar la mejora Mochila? Después de la primera venta (paso 3 o 4), si aún no la tiene
-- y le llega el dinero. Con la mochila llena, primero se vende (lo dice la tarjeta).
function BujiaGuia.mochilaPendiente(info, s)
	if not info or not s or type(s.upgrades) ~= "table" or type(s.upgradeCosts) ~= "table" then
		return false
	end
	local step = info.step or 0
	-- Modo parcelas: primero el taladro y el robot (pasos 3 y 4 de la cadena); la mochila, después.
	if step < (if Parcelas.ON then BujiaGuia.LAST_STEP + 1 else 3) or (not Parcelas.ON and step > BujiaGuia.LAST_STEP) or (s.upgrades.Backpack or 0) > 0 then
		return false
	end
	local cost = s.upgradeCosts.Backpack
	return type(cost) == "number" and (s.coins or 0) >= cost and (s.backpackCount or 0) < (s.backpackCapacity or math.huge)
end

-- Gancho de GuideController.objective: el paso de la mochila en la tarjeta, con la flecha a la
-- tienda de taladros. Devuelve lo mismo que objective(), pero el destino como clave de tienda.
-- La clave «paso3m» mantiene el número del paso: la tarjeta no celebra al entrar ni al salir.
function BujiaGuia.objetivo(info, s, how)
	if Parcelas.ON then
		if active then
			if info.step ~= 4 or estrenado then
				return nil
			end
			return "paso4e", "¡Prueba tu taladro!", if how then how.pick else "", nil, "Roca", "Rocas"
		elseif os.clock() > mochilaHasta then
			return nil
		end
	elseif not active then
		return nil
	end
	if not BujiaGuia.mochilaPendiente(info, s) then
		return nil
	end
	local text = if how and how.shop then how.shop else "Acércate y pulsa E"
	if player:GetAttribute("OpenPanel") or player:GetAttribute("VentanaCentro") then
		text = Controls.texto("[[ELIGE]] la Mochila")
	end
	return "paso" .. tostring(info.step) .. "m", if Parcelas.ON then "¡Más sitio!" else "¡Mochila más grande!", text, nil, "Mochila", "Taller"
end

------------------------------------------------------------------ PANTALLA
local function say(key, options)
	local lines = GUIA[key]
	if lines then
		options = options or {}
		options.guia = true
		BujiaDialogue.say(lines, options)
	end
end

local function once(key, options)
	if said[key] then
		return false
	end
	said[key] = true
	say(key, options)
	return true
end

local function ring(key, seconds)
	pcall(Spotlight.show, key, ROTULOS[key], { seconds = seconds or 6, dim = false })
end

-- Aro que se queda hasta que se cumple el paso (o pasan los segundos). En pantallas bajas los botones
-- están en la bandeja «Menú»: mientras esté cerrada se señala el Menú.
local BAND = { coins = true, bag = true, power = true, miMeca = true }
local IN_SHOP = { buy = true, mochila = true, botas = true, robotComprar = true, robotTrabajar = true, robotCerrar = true,
	mecaPrecio = true, mecaComprar = true, mecaEquipar = true, minaPestana = true, minaEnviar = true, minaRecoger = true }
local function enVentana(key) -- botones de dentro de una ventana: no están en la bandeja «Menú»
	return IN_SHOP[key] or string.match(key, "^mina%d+$") ~= nil
end
-- Con mando, un botón de la pantalla no se toca: la cruceta abajo va derecha al que señala el aro (PanelNav).
local function rotulo(key)
	if Controls.pad() and not BAND[key] and not enVentana(key) and GuiService.SelectedObject == nil then
		return "¡Cruceta abajo!"
	end
	return ROTULOS[key] or ROTULOS[string.match(key, "^%a+")]
end
local pintado = nil -- clave que tiene ahora el aro puesta por aquí
local function soltar()
	aro = nil
	if pintado and Spotlight.current() == pintado then
		Spotlight.clear()
	end
	pintado = nil
end
local function senalar(key, seconds)
	soltar()
	aro = { key = key, hasta = os.clock() + (seconds or 6) }
end
local function pintarAro()
	if not aro then
		return
	end
	local puesto = aro.key == "viajeVender" and guide ~= nil and guide.puestoCerca ~= nil and guide.puestoCerca()
	if os.clock() > aro.hasta or puesto then -- junto al puesto ya se señala el puesto de verdad
		if not puesto or pintado then
			local keep = if puesto then aro else nil
			soltar()
			aro = keep
		end
		return
	end
	local now = Spotlight.current()
	if now and now ~= pintado then
		return -- otro módulo (la Caja Fuerte) está señalando algo suyo
	end
	local key = aro.key
	if HudLayout.compact() and not BAND[key] and not enVentana(key) and not player:GetAttribute("MenuAbierto") then
		key = "menu"
	end
	local ok, seen = pcall(Spotlight.show, key, rotulo(key), { seconds = 1, dim = false })
	pintado = if ok and seen then key else nil
end

-- Paseo por la pantalla: un círculo que parpadea sobre la pieza del HUD de la que habla la frase. En
-- pantallas bajas los botones están en la bandeja «Menú» (se abre sola) y la potencia no cabe en la
-- banda de arriba (se señala la meta del taladro siguiente, que es lo que la sube).
local touring, opened = false, false
local function onLine(line)
	local key = line and line[4]
	local small = HudLayout.compact()
	if key then
		touring = true
		local tray = small and not BAND[key]
		if tray or opened then
			opened = tray
			player:SetAttribute("MenuAbierto", tray or nil)
		end
		if key == "power" and small then
			key = "meta"
		end
		Spotlight.clear()
		Spotlight.show(key, line[5], { seconds = 30, dim = true, circle = true })
	elseif touring then
		touring = false
		if opened then
			opened = false
			player:SetAttribute("MenuAbierto", nil)
		end
		Spotlight.clear()
	end
end

local function shop()
	local hud = player.PlayerGui:FindFirstChild("DrillverseHUD")
	return hud and hud:FindFirstChild("DrillShop")
end

local function robotsAbierta()
	local hud = player.PlayerGui:FindFirstChild("DrillverseHUD")
	local frame = hud and hud:FindFirstChild("Miners")
	return frame ~= nil and frame.Visible
end

-- La tienda de taladros se abre en «MEJORAR» mientras toca la mochila (lo lee DrillShop).
local function shopOpensOn(tab)
	local frame = shop()
	if frame and frame:GetAttribute("AbrirEn") ~= tab then
		frame:SetAttribute("AbrirEn", tab)
	end
end

local function finish(how)
	active = false
	esperando = false
	prueba, estrenado = nil, false
	shopOpensOn(nil)
	soltar()
	pcall(Spotlight.clear)
	BujiaDialogue.allowSkip(false)
	player:SetAttribute("BujiaHabla", nil)
	enviar(how)
	status = how
	ayudaAt = os.clock()
	Capitulos.descansa()
	if settingsLabel then
		settingsLabel()
	end
end

-- ¿Está en el campamento? Las rocas y las minas están en otro mapa (Config/Mapas).
local function rootNow()
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end
local function atCamp()
	local root = rootNow()
	local map = root and Mapas.at(root.Position)
	return map ~= nil and map.id == "hub"
end

------------------------------------------------------------------ MOMENTOS (MODO PARCELAS)
local function price()
	local value = state and state.nextDrillPrice
	return if type(value) == "number" then value else nil
end

-- El primer robot: de ahorrar para él a verlo vender. La orden de cada momento la pone la tarjeta
-- (GuideController, con las mismas cuentas); aquí Bujía la dice una vez y el aro señala el botón. Con la
-- ventana abierta el aro va dentro; si se cierra sin comprar, vuelve al botón ROBOTS.
local function marcaRobots(dentro, fuera)
	local key = if robotsAbierta() then dentro else fuera
	if key and (not aro or aro.key ~= key) then
		senalar(key, 30)
	end
end
local MIRAR = 180 -- segundos mirándolo como mucho: si no ha cobrado, la tarjeta queda libre y Bujía espera al cobro
local function primerRobot()
	local plan = robotPlan()
	local que = plan.que
	if que == "vendido" then
		soltar()
		if once("ayudanteVende") then
			pcall(Spotlight.celebrate, "¡PRIMERA VENTA!", string.format("Tu robot ha ganado %s monedas", tostring(math.floor(plan.ganado))), "robot")
			once("fin", { append = true })
		end
		finish("hecha")
	elseif que == "mira" and guide and guide.robotContigo and guide.robotContigo() then
		-- Va de acompañante: así no gana solo. Se explica dónde se cambia.
		esperando = false
		mirando = os.clock()
		once("ayudanteContigo")
		if robotsAbierta() then
			soltar()
		else
			marcaRobots(nil, "shopRobots")
		end
	elseif que == "mira" then
		if once("ayudanteMira", { append = true }) then
			lastMove = os.clock()
			mirando = os.clock()
		end
		if os.clock() - mirando > MIRAR and not esperando then
			esperando = true
			once("ayudanteTarda")
		end
		if robotsAbierta() and not esperando then
			marcaRobots("robotCerrar", nil) -- que salga a verlo
		elseif aro then
			soltar()
		end
	elseif que == "pon" then
		esperando = false
		if once("robotPon") or robotsAbierta() or (aro and aro.key == "robotTrabajar") then
			marcaRobots("robotTrabajar", "shopRobots")
		end
	elseif que == "comprar" then
		if once("robotCompra") or robotsAbierta() or (aro and aro.key == "robotComprar") then
			marcaRobots("robotComprar", "shopRobots")
		end
	else
		said.robotCompra = nil -- si gasta y vuelve a llegarle, se lo dice otra vez
		if aro and (aro.key == "robotComprar" or aro.key == "shopRobots") then
			soltar()
		end
		once("ayudanteAhorra")
		if que == "vender" then
			if not said.robotVende then
				said.robotVende = true
				senalar("viajeVender", 20)
			end
		else
			said.robotVende = nil
		end
	end
end

-- Un momento cada vez, en el orden de la cadena y solo cuando el servidor lo confirma.
local function pasoParcelas(now, was, full)
	if now.step ~= was.step then
		soltar()
	end
	if now.step > BujiaGuia.LAST_STEP or (now.step == BujiaGuia.LAST_STEP and (estrenado or robotPlan().que == "mira")) then
		primerRobot()
		return
	end
	if now.step == 1 then
		if now.progress == 0 and now.count == 0 then
			local root = rootNow()
			if root and not said.llegada and Zonas.at(root.Position) == 1 then
				once("llegada", { append = BujiaDialogue.talking() })
				lastMove = os.clock()
			end
		elseif once("primeraRoca") then
			said.llegada = true
			senalar("bag", 5)
		end
		return
	end
	if now.step == 2 then
		if now.count > 0 and once("vende") then
			senalar("viajeVender", 30)
		end
		return
	end
	if full then
		if once("llena") then
			senalar("viajeVender", 20)
		end
		return
	end
	if now.step == 3 then
		local cost = price()
		if cost and (state.coins or 0) >= cost then
			local frame = shop()
			if frame and frame.Visible then
				if not aro or aro.key ~= "buy" then
					senalar("buy", 20)
				end
			elseif once("taladro") then
				senalar("drills", 30)
			end
		end
		return
	end
	-- Paso 4: de vuelta en la roca, la misma piedra se rompe antes. Con una basta: ahora, el primer robot.
	if not prueba or now.count < prueba then
		prueba = now.count
	end
	once("taladroHecho")
	estrenado = now.count > prueba
end

-- Atascado: la primera vez late el destino, sin más texto; la segunda, Bujía repite la orden.
local function ayudar(now, full)
	if os.clock() - lastMove <= Tutorial.GUIA_RECORDAR or BujiaDialogue.talking() or BujiaDialogue.busy() then
		return
	end
	local times = (reminded[now.step] or 0) + 1
	if times > 2 then
		return
	end
	reminded[now.step] = times
	lastMove = os.clock()
	local cost = price()
	local text
	if full or (now.step == 2 and now.count > 0) then
		text = "vende"
		senalar("viajeVender", 12)
	elseif now.step == 3 and cost and (state.coins or 0) >= cost then
		text = "taladro"
		senalar("drills", 12)
	elseif now.step >= 4 and robotPlan().que == "comprar" then
		text = "robotCompra"
		senalar("shopRobots", 12)
	elseif now.step >= 4 and robotPlan().que == "vender" then
		text = "vende"
		senalar("viajeVender", 12)
	elseif now.step > 4 then
		return -- mirando al robot: no hay nada que hacer deprisa
	else
		text = if now.step == 1 and atCamp() then "viajar" else "picar"
		if guide and guide.nudge then
			guide.nudge(8)
		end
	end
	if times == 2 then
		say(text)
	end
end

------------------------------------------------------------------ AYUDAS SUELTAS
local AYUDA_GAP = 8 -- segundos entre una ayuda y la siguiente
local Combate = Shared.Config:FindFirstChild("Combate")
local hayCombate = Combate == nil or require(Combate).ON ~= false -- en pausa no se enseña a luchar

local function cerca(tag, distance, accept)
	local root = rootNow()
	for _, item in if root then CollectionService:GetTagged(tag) else {} do
		if item:IsDescendantOf(workspace) and (not accept or accept(item)) then
			local at = if item:IsA("Model") then item:GetPivot().Position else item.Position
			if (at - root.Position).Magnitude <= distance then
				return true
			end
		end
	end
	return false
end

local function contar(key)
	if vistos[key] then
		return false
	end
	vistos[key] = true
	ayudaAt = os.clock()
	say(key)
	enviar("visto:" .. key)
	return true
end

local function ayudas()
	local info = bujia(quest)
	if not state or not info then
		return
	end
	local full = (state.backpackCount or 0) >= (state.backpackCapacity or math.huge)
	llenaVista = llenaVista or full
	-- «¡Más sitio!» sigue en la tarjeta y con su aro hasta comprarla o que pase su rato.
	if os.clock() < mochilaHasta then
		if not BujiaGuia.mochilaPendiente(info, state) then
			if (state.upgrades.Backpack or 0) > 0 or not full then
				mochilaHasta = 0
				soltar()
				shopOpensOn(nil)
			end
		else
			shopOpensOn("Upgrade")
			local frame = shop()
			local key = if frame and frame.Visible then "mochila" else "drills"
			if not aro or aro.key ~= key then
				senalar(key, 20)
			end
		end
		return
	elseif mochilaHasta ~= 0 then
		mochilaHasta = 0
		shopOpensOn(nil)
	end
	if os.clock() - ayudaAt < AYUDA_GAP or BujiaDialogue.talking() or BujiaDialogue.busy() or player:GetAttribute("Taladrando") then
		return
	end
	-- Las del sitio donde está el jugador, primero.
	if hayCombate and not vistos.combate and cerca("PuertaViaje", 22, function(pad)
		return pad:GetAttribute("Zona") == "salvaje"
	end) then
		contar("combate")
	elseif not vistos.geoda and cerca("GeodaMecanica", 16) then -- etiqueta del puesto; sin puesto, calla
		contar("geoda")
	elseif llenaVista and not vistos.mochila and BujiaGuia.mochilaPendiente(info, state) then
		contar("mochila")
		mochilaHasta = os.clock() + 40
	elseif info.step > 4 and not vistos.robotPon and quest.robots then
		local stored, working = 0, 0
		for _, robot in quest.robots do
			stored += robot.stored or 0
			working += robot.active or 0
		end
		if working > 0 then
			vistos.robotPon = true -- ya pica: no hace falta decirlo
		elseif stored > 0 and contar("robotPon") then
			senalar("shopRobots", 20)
		end
	end
end

------------------------------------------------------------------ MOMENTOS
-- Se mira cada cuarto de segundo. Cada momento se cuenta una vez y solo cuando ha pasado de
-- verdad (lo confirma el servidor); el orden es el de la cadena.
local function step()
	local info = bujia(quest)
	if not info or not state then
		return
	end
	if pasada(info, state) then
		-- Ya ha abierto la segunda zona (o, en modo parcelas, se ha adelantado): la guía ha cumplido.
		if said.mina then
			once("fin", { append = true })
		end
		finish("hecha")
		return
	end
	local now = {
		step = info.step or 0, progress = info.progress or 0, count = state.backpackCount or 0,
		backpack = state.upgrades and state.upgrades.Backpack or 0, drill = state.drill or 1,
	}
	local was = before or now
	before = now
	if now.step ~= was.step or now.progress ~= was.progress or now.count ~= was.count then
		lastMove = os.clock()
	end
	local full = now.count >= (state.backpackCapacity or math.huge)
	llenaVista = llenaVista or full
	if Parcelas.ON then
		pasoParcelas(now, was, full)
		if active and not esperando then
			ayudar(now, full)
		end
		return
	end

	-- Recién llegado a la Pradera: qué hay y cómo se pica.
	if now.step == 1 and now.progress == 0 and now.count == 0 and not said.llegada then
		local root = rootNow()
		if root and Zonas.at(root.Position) == 1 and once("llegada", { append = touring }) then
			lastMove = os.clock()
			return
		end
	end
	-- Paso 1: romper 5 rocas.
	if now.step == 1 and (now.progress > 0 or now.count > 0) and once("primeraRoca") then
		ring("bag")
		return
	end
	-- Mochila llena, en cualquier paso: a vender.
	if full and once("llena") then
		ring("viajeVender", 8)
		return
	end
	-- Paso 2: vender (acaba de llegar el Minibot).
	if now.step == 2 and once("robot") then
		if now.count > 0 then
			ring("viajeVender", 8)
		end
		return
	end
	-- Paso 3: primera venta hecha.
	if now.step >= 3 and was.step < 3 and once("monedas") then
		return
	end
	-- Mochila más grande (la mejora Mochila de la tienda de TALADROS).
	if BujiaGuia.mochilaPendiente(info, state) then
		shopOpensOn("Upgrade")
		local frame = shop()
		if frame and frame.Visible then
			ring("mochila", 2)
			once("mochilaTienda")
		elseif once("mochila") or not Spotlight.current() then
			ring("drills", 6)
		end
		return
	end
	shopOpensOn(nil)
	if now.backpack > was.backpack and said.mochila and once("mochilaHecha") then
		local capacity = state.backpackCapacity or 0
		pcall(Spotlight.celebrate, "¡MOCHILA MÁS GRANDE!", "Caben " .. tostring(capacity) .. " piedras", "bag")
		return
	end
	-- Paso 3: comprar el taladro.
	if now.step == 3 and once("taladro", { append = true }) then
		return
	end
	-- Paso 4: el taladro nuevo y la mina.
	if now.step >= 4 and was.step == 3 and once("taladroHecho") then
		return
	end
	if now.step == 4 then
		if atCamp() then
			once("volver", { append = true })
		elseif once("mina", { append = true }) then
			return
		end
		local root = rootNow()
		if root and said.mina and not said.dentro then
			local zone = Zonas.at(root.Position)
			if zone and Zonas.inMine(zone, root.Position) and once("dentro") then
				once("fin", { append = true })
				finish("hecha")
				return
			end
		end
	end
	-- Recordatorio si se atasca: una vez por paso, la orden de ese paso.
	if os.clock() - lastMove > Tutorial.GUIA_RECORDAR and not BujiaDialogue.talking() and not reminded[now.step] then
		reminded[now.step] = true
		lastMove = os.clock()
		if now.step == 1 and not full then
			say(if atCamp() then "viajar" else "picar")
		elseif full or (now.step == 2 and now.count > 0) then
			say("vender")
			ring("viajeVender", 6)
		end
	end
end

------------------------------------------------------------------ AJUSTES
-- Fila «Guía de Bujía» en el menú del engranaje (ComfortButton), sin tocar su código. Si el menú
-- no existe, no pasa nada.
local function addSettings()
	local gui = player.PlayerGui:WaitForChild("Comodidad", 30)
	local card = gui and gui:WaitForChild("Opciones", 10)
	if not card or card:FindFirstChild("GuiaBujia") then
		return
	end
	local y = card.Size.Y.Offset
	card.Size += UDim2.fromOffset(0, 48)
	local button = Ui.make("TextButton", card, {
		Name = "GuiaBujia", Size = UDim2.new(1, -16, 0, 44), Position = UDim2.fromOffset(8, y - 4), BackgroundColor3 = Color3.fromRGB(255, 140, 40),
		Font = Enum.Font.FredokaOne, TextSize = 18, TextColor3 = Color3.fromRGB(10, 16, 26), AutoButtonColor = true,
	})
	Ui.make("UICorner", button, { CornerRadius = UDim.new(0, 10) })
	local function label()
		button.Text = if active or Capitulos.activo() then "Saltar la guía de Bujía" else "Ver la guía de Bujía"
	end
	label()
	settingsLabel = label
	button.Activated:Connect(function()
		SoundController.play("click")
		card.Visible = false
		if active or Capitulos.activo() then
			BujiaGuia.skip()
		else
			BujiaGuia.restart()
		end
		label()
	end)
end

------------------------------------------------------------------ ARRANQUE
function BujiaGuia.skip()
	if not active then
		if Capitulos.activo() then -- un capítulo: se da por visto y no vuelve solo (en Ayuda se puede repetir)
			BujiaDialogue.clear()
			Capitulos.saltar()
			say("saltar")
		end
		return
	end
	BujiaDialogue.clear()
	finish("saltada")
	say("saltar")
end

-- Volver a verla desde los ajustes: empieza por el paso en que está la partida. Si ya va avanzada, un
-- repaso corto con círculos sobre cada botón (no toca la partida ni da premios).
function BujiaGuia.restart()
	if active or BujiaDialogue.talking() then
		return
	end
	local info = bujia(quest)
	if Parcelas.ON and (not info or pasada(info, state)) then
		say("repaso")
		return
	end
	enviar("volver")
	status = "nueva"
	said, reminded, before = {}, {}, nil
	BujiaGuia.begin()
end

function BujiaGuia.begin()
	local info = bujia(quest)
	if not info or pasada(info, state) then
		return false -- partida que ya va avanzada: no se le explica lo básico
	end
	Capitulos.aparta() -- una guía cada vez: si repetía una lección, se quita (se quedaba encima, con el único SALTAR)
	active = true
	lastMove = os.clock()
	BujiaDialogue.allowSkip(true)
	if settingsLabel then
		settingsLabel()
	end
	local fresh = (info.step or 0) <= 1 and (info.progress or 0) == 0 and (not state or (state.backpackCount or 0) == 0)
	if fresh then
		once("hola")
	else
		-- Vuelve a mitad: saludo corto. Lo ya hecho no se repite (se marca como contado).
		say("otraVez")
		said.hola, said.llegada, said.primeraRoca = true, true, true
		if (info.step or 0) == 1 then
			said.primeraRoca = (info.progress or 0) > 0 or nil
		end
		if (info.step or 0) >= 3 then
			said.robot, said.monedas = true, true
		end
		if (info.step or 0) >= 4 then
			said.taladro, said.taladroHecho = true, true
			estrenado = Parcelas.ON -- al reabrir no se repite la prueba del taladro: sigue con el robot
		end
	end
	return true
end

-- La lista de la ventana Ayuda y lo que hace el botón de cada fila (Controllers/GuiaCapitulos).
function BujiaGuia.capitulos()
	local info = bujia(quest)
	local curso = if status == "hecha" or not info or (not active and pasada(info, state)) then Capitulos.BASICOS + 1 else math.clamp(info.step or 1, 1, Capitulos.BASICOS)
	return Capitulos.lista(curso, active)
end
-- boton = lo que ponía el botón al tocarlo: si la lista se ha quedado vieja, no se hace otra cosa.
function BujiaGuia.capitulo(id: string, boton: string?)
	for _, fila in BujiaGuia.capitulos() do
		if fila.id == id and fila.boton and (boton == nil or boton == fila.boton) then
			if fila.boton == "SALTAR" then
				BujiaGuia.skip()
			elseif fila.boton == "SEGUIR" then
				BujiaDialogue.clear()
				BujiaGuia.restart()
			else
				BujiaDialogue.clear()
				Capitulos.empezar(id)
			end
			if settingsLabel then
				settingsLabel()
			end
			return
		end
	end
end

function BujiaGuia.isActive()
	return active
end
-- ¿Manda Bujía en la tarjeta? Mientras solo espera al primer cobro del robot, no.
function BujiaGuia.guiando()
	return active and not esperando
end

function BujiaGuia.start()
	task.spawn(function()
		-- Primero se escucha (el estado completo llega una sola vez, al acabar el arranque del cliente).
		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		remotes:WaitForChild("State").OnClientEvent:Connect(function(new)
			state = new
			robotPrecio = Tutorial.robotPrecio(new, robotPrecio) or robotPrecio
			Capitulos.pon(state, quest)
		end)
		remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(new)
			quest = new
			Capitulos.pon(state, quest)
		end)
		remote = ReplicatedStorage:WaitForChild("GuiaBujia", 30)
		-- Sin el servidor de la guía no se sabe si ya la saltó: no se enseña (nunca molesta dos veces).
		if not remote then
			return
		end
		Spotlight.start()
		BujiaDialogue.start()
		local okGuide, Guide = pcall(require, script.Parent:FindFirstChild("GuideController"))
		if okGuide and type(Guide) == "table" then
			guide = Guide
			Guide.extra = BujiaGuia.objetivo -- la tarjeta enseña los pasos propios de la guía
			Guide.guiando = BujiaGuia.guiando -- y acompaña al primer robot mientras Bujía siga
			Guide.capitulo = Capitulos.tarjeta -- después, los capítulos
		end
		Capitulos.usa = { decir = say, senalar = senalar, soltar = soltar, enviar = enviar }
		BujiaDialogue.onSkip = BujiaGuia.skip
		BujiaDialogue.onLine = onLine
		task.spawn(function()
			local ok, err = pcall(addSettings)
			if not ok then
				warn("[BujiaGuia] ajustes:", err)
			end
		end)
		-- Espera a la partida (atributo del servidor), al estado y a que acabe la intro o el menú.
		local deadline = os.clock() + 60
		while os.clock() < deadline and (player:GetAttribute("GuiaBujia") == nil or not state or not quest) do
			task.wait(0.25)
		end
		local okIntro, Intro = pcall(require, script.Parent:FindFirstChild("IntroController"))
		while okIntro and type(Intro) == "table" and Intro.isRunning and Intro.isRunning() do
			task.wait(0.25)
		end
		while not player.Character do
			task.wait(0.25)
		end
		task.wait(1) -- que se vea el mundo antes de hablar
		status = player:GetAttribute("GuiaBujia")
		for key in string.gmatch(player:GetAttribute("GuiaVistos") or "", "%a+") do
			vistos[key] = true
			Capitulos.visto(key)
		end
		Capitulos.descansa()
		local info = bujia(quest)
		if status == "hecha" and Parcelas.ON and info and info.step == BujiaGuia.LAST_STEP then
			status = "nueva" -- la guía de antes acababa sin robot: sigue desde ahí
		end
		if status == "nueva" and not BujiaGuia.begin() and info then
			finish("hecha") -- partida que ya va avanzada: que salgan las ayudas sueltas
		end
		local elapsed = 0
		RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed < 0.25 then
				return
			end
			elapsed = 0
			despacha()
			local talking = BujiaDialogue.talking()
			if (player:GetAttribute("BujiaHabla") == true) ~= talking then
				player:SetAttribute("BujiaHabla", talking or nil) -- GuideController calla su bocadillo y Toasts espera
			end
			-- Una sola explicación a la vez: espera a la Caja Fuerte, a los personajes y a los premios.
			if BujiaDialogue.foreign() or player:GetAttribute("DialogoNpc") or player:GetAttribute("DescubrimientoHUD") then
				return
			end
			if not active and not Capitulos.activo() and (not Parcelas.ON or status ~= "hecha") then
				return
			end
			local ok, err = pcall(function()
				if active then
					step()
				elseif not Capitulos.tick(status == "hecha" and os.clock() > mochilaHasta) then
					ayudas()
				end
				if not touring then
					pintarAro()
				end
			end)
			if not ok then -- un fallo de la guía nunca para el juego: se apaga y ya
				warn("[BujiaGuia]", err)
				active, status = false, "error"
				pcall(Spotlight.clear)
				player:SetAttribute("BujiaHabla", nil)
			end
		end)
	end)
end

return BujiaGuia
