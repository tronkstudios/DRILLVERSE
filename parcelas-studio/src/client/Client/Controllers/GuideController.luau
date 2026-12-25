-- Guía de los primeros minutos: un objetivo claro arriba de la pantalla, una flecha sobre el
-- sitio al que hay que ir y un rastro de luces en el suelo hasta allí. Sigue la cadena de la
-- Jefa Bujía (MissionService: misiones de "Bujia") sin cambiarla:
--   hablar con ella → romper 5 rocas → cobrar (primer robot) → vender → comprar el Taladro de
--   mano → abrir el Bosque de Setas → tener 3 robots. Después se esconde.
-- Al cumplir cada paso: tarjeta en verde, sonido y aviso corto.
-- Primeros minutos (cantera lateral, StarterQuarry): UNA indicación cada vez, en pocas palabras y
-- con el control que de verdad se usa: «¡Pica aquí!», «¡Vende aquí!», «¡Compra el taladro!»,
-- «¡Abre la segunda zona!». El sitio real se resalta (contorno) y Bujía lo dice en su bocadillo
-- moviendo los brazos; las demás marcas de misión se atenúan hasta que sirvan. Se celebra la
-- primera roca, las primeras monedas y el taladro nuevo. Todo avanza con lo que confirma el
-- servidor (misiones de Bujía y State), así que lo ya hecho no se repite.
-- De lejos guían las huellas del suelo y la flecha; a menos de NEAR studs desaparecen y queda un
-- anillo alrededor de la roca (o del puesto) con el gesto de mantener: nada tapa el destino.
-- Una sola meta: durante la guía manda esta tarjeta; después manda la fila de la meta (HudController)
-- y la tarjeta se queda breve, en una línea.
-- Bóveda: «Tutorial Step Design Patterns - Teach by Doing» (verbo + sitio, un puntero, Highlight
-- con DepthMode Occluded) y «Onboarding Accessibility and Cross-Device Prompts» (texto por
-- dispositivo, movimiento reducido, colores con forma y palabras).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui)
local Filigrana=require(script.Parent.Filigrana)
local HudLayout = require(script.Parent.HudLayout)
local Quests = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Quests"))
local Mapas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Mapas"))
local Tutorial = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Tutorial"))
local Formulas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Formulas"))
local Parcelas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Parcelas"))
local Zonas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Zonas"))
local Fields = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fields"))
local Drills = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Drills"))
local SoundController = require(script.Parent.SoundController)
local NumberFormat = require(ReplicatedStorage:WaitForChild("Shared").NumberFormat)

local Controls = require(script.Parent.Controles)
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GLOW = RGB(255, 202, 56) -- monedas / objetivo (#FFCA38)
local DONE = RGB(69, 206, 112) -- disponible / hecho (#45CE70)
local BASE = RGB(22, 36, 61) -- fondo tinta (#16243D)
local NAV = RGB(50, 140, 255) -- navegación (#328CFF)
local OK = DONE
local SOFT = RGB(170, 190, 220)
local hideTrailSoon -- se define más abajo

local LAST_STEP = if Parcelas.ON then 4 else 5 -- después de "Ten 3 robots" (parcelas: "Hazte un robot") ya se juega solo
local KID_STEPS = 4 -- hasta abrir la segunda zona: bocadillo de Bujía, contorno y marcas atenuadas
local SELL_GREEN = RGB(44, 186, 84)
local SHOP_ORANGE = RGB(255, 140, 40)
local DOTS = 14 -- luces del rastro
local DOT_GAP = 5 -- studs entre luces
local REFRESH = 0.25 -- s entre cálculos del objetivo
local NEAR, FAR = 12, 17 -- studs: por debajo, anillo; por encima, flecha y huellas (con margen para no parpadear)
local RING_PARTS = 10

local GuideController = {}
GuideController.extra = nil -- gancho de BujiaGuia: un paso propio en la tarjeta (ver objective)
GuideController.encargo = nil -- gancho de EncargosController: el encargo elegido, cuando la guía ya no manda
GuideController.guiando = nil -- gancho de BujiaGuia: ¿sigue Bujía enseñando? (acompaña al primer robot)
GuideController.capitulo = nil -- gancho de GuiaCapitulos: el capítulo en marcha (viaje, cuevas, minas, mecas o repetir uno)
local robotPrecio = nil -- último precio conocido del robot más barato (Tutorial.robotPrecio)
local LEJOS = 130 -- studs: a más distancia (la plaza) no se ve a su robot y se ofrece ir
local HUELLAS = 40 -- studs: a más distancia, además de la flecha, huellas hasta el robot
local robotZona = nil -- parcela donde pican sus robots (RobotState): adónde ir si su modelo no ha cargado. false = en ninguna
local siguiendo = nil -- robot al que sigue la flecha: { model, alto } (se mueve, así que va fotograma a fotograma)
local state, quest = nil, nil -- State (monedas, mochila, taladro) y QuestState (misiones)
local gui, card, title, detail, meta, bar, fill, barText, routeButton
local BAR_H = 17 -- alto de la barra: cabe su cifra a 13 px
local cuenta = false -- la segunda línea dice cuánto falta: se ve también en el móvil de pie
-- Segunda línea de la tarjeta. En la tarjeta fina (móvil de pie) solo sale si lleva una cantidad; en pantallas
-- muy bajas, ni eso: la cifra ya va dentro de la barra.
local function lineaVisible()
	return not HudLayout.folded and HudLayout.profile().height >= 310 and (cuenta or not HudLayout.stacked)
end
local shortcut = nil
local ponDibujo = nil -- se define con la tarjeta
local apretada = false -- sin sitio para el botón: la tarjeta entera hace de atajo (ver ajusta)
local routeHidden = false -- en compacto, al taladrar sin parar (HudLayout.folded)
local routeOn = true -- la ruta (flecha y rastro) se puede quitar sin abrir Misiones
local celebrating = 0 -- turno del «¡Encargo completado!»: cancela restauraciones viejas
local arrow, label, labelText, edgeArrow
local ringFolder, ringParts, ringFor = nil, {}, nil -- anillo del suelo y destino que rodea
local quick,quickText,gesturePlate
local gesture, gestureScale, gestureText = nil, nil, nil -- mano que enseña a mantener
local far = true -- lejos del destino: flecha y huellas; cerca: anillo
local insist = 0 -- hasta cuándo se insiste con el destino (BujiaGuia, si se atasca)
local goalAt = nil -- punto encima del sitio, donde flota la flecha
local dots = {}
local target = nil -- Instance a la que se apunta
local lastKey = nil -- para saber cuándo se ha cumplido un paso
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
-- Camino por donde se puede andar (rodea casas y vallas); se recalcula cada poco y en segundo plano.
local route = nil -- lista de puntos
local routeGoal, routeAt, routing = nil, 0, false
local REROUTE = 2 -- s
local pathfinder = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4 })

------------------------------------------------------------------ SITIOS
local function bujia()
	for _, model in CollectionService:GetTagged("QuestNpc") do
		if model:GetAttribute("NpcId") == "Bujia" and model:IsDescendantOf(workspace) then
			return model
		end
	end
end

local function nearest(list)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local best, bestDistance = nil, math.huge
	for _, item in list do
		local at = if item:IsA("Model") then item:GetPivot().Position else item.Position
		local away = at - root.Position
		-- Otra planta de la mina cuenta como lejos, aunque esté justo debajo.
		local distance = away.Magnitude + (if math.abs(away.Y) > 14 then 120 else 0)
		if distance < bestDistance then
			best, bestDistance = item, distance
		end
	end
	return best
end

-- Índice de mostradores (atributo Shop) del mapa: se rellena una vez y se mantiene al cargar
-- y descargar partes (streaming). Antes se recorría todo el mapa en cada refresco (0,25 s).
local shopIndex = {} -- parte -> clave de tienda
local indexedMap
local function indexPart(item)
	if item:IsA("BasePart") then
		local key = item:GetAttribute("Shop")
		if key then
			shopIndex[item] = if item:GetAttribute("AbrirEn") then "Mochila" else key
		end
	end
end
local function indexMap(map)
	if not map or indexedMap == map then
		return
	end
	indexedMap = map
	table.clear(shopIndex)
	for _, item in map:GetDescendants() do
		indexPart(item)
	end
	map.DescendantAdded:Connect(indexPart)
	map.DescendantRemoving:Connect(function(item)
		shopIndex[item] = nil
	end)
end
local function shops(key)
	indexMap(workspace:FindFirstChild("Map"))
	local found = {}
	for item, shop in shopIndex do
		if shop == key and item.Parent then
			table.insert(found, item)
		end
	end
	return found
end

-- skipStarter = sin las rocas de la cantera de bienvenida de la plaza (para mandar a la Pradera).
-- Las de una zona cerrada no cuentan: desde fuera de su puerta pueden ser las más cercanas (josemi, punto 16).
local function rocks(skipStarter)
	local found = {}
	local open = state and tonumber(state.zones) or 1
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:IsA("BasePart") and rock:IsDescendantOf(workspace) and not rock:GetAttribute("OwnerId") and not (skipStarter and rock:GetAttribute("Starter"))
			and (tonumber(rock:GetAttribute("FieldId")) or 0) <= open then
			table.insert(found, rock)
		end
	end
	return found
end

-- Cómo se hace cada cosa con el control que se está usando (se mira en cada refresco, así que
-- cambia solo si el jugador pasa del ratón al mando o al dedo).
local DEVICE = {
	KeyboardAndMouse = { pick = "Mantén el clic sobre la roca", sell = "Acércate y pulsa E", shop = "Acércate y pulsa E", travel = "Acércate y pulsa E", vende = "Pulsa E para vender" },
	Touch = { pick = "Mantén el dedo sobre la roca", sell = "Acércate al puesto", shop = "Toca el botón de la tienda", travel = "Acércate y toca Viajar", vende = "Toca el botón del puesto" },
	Gamepad = { pick = "", sell = "", shop = "", travel = "", vende = "" },
}
local function device()
	local ok, name = pcall(function()
		return UserInputService.PreferredInput.Name
	end)
	if not ok or not name then
		local last = UserInputService:GetLastInputType()
		name = if last == Enum.UserInputType.Touch then "Touch" elseif last.Name:find("Gamepad") then "Gamepad" else "KeyboardAndMouse"
	end
	if name == "Touch" then
		return DEVICE.Touch
	elseif name == "Gamepad" or name == "MicroGamepad" then
		local press = "Acércate y pulsa " .. Controls.label(Enum.KeyCode.ButtonX)
		DEVICE.Gamepad.pick = "Mantén " .. Controls.label(Enum.KeyCode.ButtonR2) .. " ante la roca"
		DEVICE.Gamepad.sell, DEVICE.Gamepad.shop, DEVICE.Gamepad.travel = press, press, press
		DEVICE.Gamepad.vende = "Pulsa " .. Controls.label(Enum.KeyCode.ButtonX) .. " para vender"
		return DEVICE.Gamepad
	end
	return DEVICE.KeyboardAndMouse
end

-- La guía señala la roca más cercana y no cambia de una a otra mientras la suya siga ahí, salvo que
-- otra quede claramente más a mano (si no, el anillo saltaba entre dos rocas al andar).
local rockNow = nil
-- La roca que se pica o, sin pulsar, la que se picaría: la decide DrillController (RocaElegida). La marca de la
-- guía va siempre a esa: nunca se señala una y se pica otra.
local function rocaElegida(root)
	local value = player:FindFirstChild("RocaElegida")
	local rock = value and value:IsA("ObjectValue") and value.Value
	if rock and rock:IsA("BasePart") and rock:HasTag("Rock") and rock:IsDescendantOf(workspace) and root and (rock.Position - root.Position).Magnitude <= 40 then
		return rock
	end
	return nil
end
local function rockTarget()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local chosen = rocaElegida(root)
	if chosen then
		rockNow = chosen
		return chosen
	end
	local best
	local zone = workspace:FindFirstChild("CanteraBienvenida")
	if root and zone and Parcelas.ON then
		local score=23
		for _,p in zone:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Bienvenida") and p:HasTag("Rock") then
				local v=(p.Position-root.Position)*Vector3.new(1,0,1)
				local distance=v.Magnitude
				local cost=distance+(if distance>.1 and root.CFrame.LookVector:Dot(v.Unit)<.28 then 9 else 0)+(if p:GetAttribute("Bienvenida")>2 then 4 else 0)
				if cost<score then best,score=p,cost end
			end
		end
	end
	if best then
		if rockNow and rockNow.Parent==zone and rockNow:HasTag("Rock") and (rockNow:GetAttribute("Bienvenida")<=2 or best:GetAttribute("Bienvenida")>2) and (rockNow.Position-root.Position).Magnitude<math.min(19,(best.Position-root.Position).Magnitude+2) then return rockNow end
		rockNow=best
		return best
	end
	best = nearest(rocks())
	if root and best and rockNow and rockNow ~= best and rockNow:IsDescendantOf(workspace) and rockNow:HasTag("Rock") then
		if (rockNow.Position - root.Position).Magnitude < (best.Position - root.Position).Magnitude + 6 then
			return rockNow
		end
	end
	rockNow = best
	return best
end

-- Marca invisible para los sitios sin pieza propia: los tramos del camino y el rincón de los robots.
local routeMark: BasePart? = nil
local function marca(at: Vector3): BasePart
	if not routeMark or not routeMark.Parent then
		local part = Instance.new("Part")
		part.Name = "CaminoParcela"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency = 1
		part.Size = Vector3.new(2, 1, 2)
		-- En una carpeta: si cuelga de workspace, que cuenta como Model, el contorno del destino
		-- (kidGuide) pintaría el mundo entero.
		local folder = Instance.new("Folder")
		folder.Name = "GuiaCamino"
		part.Parent = folder
		folder.Parent = workspace
		routeMark = part
	end
	(routeMark :: BasePart).Position = at
	return routeMark :: BasePart
end

-- Al fondo de la parcela, lejos de su puerta, donde pican los robots (PuntoRobots de cada cueva; MinerService.zoneSpot).
local function rincon(zona: number): Vector3
	local field = Fields[zona]
	return field.center + Vector3.new(if field.entry == "W" then 61 else -61, 2, 28)
end
-- ¿Se le ponen huellas? De lejos sí; desde otra planta de la mina no, porque irían por dentro de la roca.
local function conHuellas(root, at: Vector3): boolean
	return (at - root.Position).Magnitude > HUELLAS and math.abs(at.Y - root.Position.Y) < 14
end
local function enParcela(): number?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root then Zonas.at(root.Position) else nil
end

-- Mi robot más cercano (MinerService pone OwnerId en cada modelo). nil si no hay o no está cargado.
local function robotMio()
	local folder = workspace:FindFirstChild("Miners")
	local mine = {}
	for _, model in if folder then folder:GetChildren() else {} do
		if model:IsA("Model") and model:GetAttribute("OwnerId") == player.UserId then
			table.insert(mine, model)
		end
	end
	return nearest(mine)
end

-- ¿Va de acompañante? Contigo pica a tu lado: para que gane solo hay que ponerlo a trabajar en la mina.
function GuideController.robotContigo()
	local model = robotMio()
	return model ~= nil and model:GetAttribute("Escort") == true
end

-- Robots guardados sin trabajar (QuestState).
local function guardados()
	local stored = 0
	for _, robot in if quest and type(quest.robots) == "table" then quest.robots else {} do
		stored += tonumber(robot.stored) or 0
	end
	return stored
end

-- Puesto de vender a mano (22 studs), o nil.
local function sellSpot()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local point = nearest(shops("Sell"))
	return if root and point and (point.Position - root.Position).Magnitude <= 22 then point else nil
end
-- Dónde ponerse para usar un mostrador: donde deja el viaje (TravelService.standNear), en su «Llegada» (medida en el
-- mapa, con giro o sin él) o a 6 studs del borde de delante. Ahí van la marca del suelo y las huellas: rodeando el mueble
-- quedaba debajo de la tarima y del toldo.
local STAND = 6
function GuideController.sitio(counter)
	local at = counter:GetAttribute("Llegada")
	if typeof(at) == "CFrame" then
		return at.Position
	elseif typeof(at) == "Vector3" then
		return at
	end
	local look = counter.CFrame.LookVector * Vector3.new(1, 0, 1)
	return if look.Magnitude > 0.01 then counter.Position + look.Unit * (counter.Size.Z / 2 + STAND) else counter.Position
end
-- ¿Ya responde su botón desde aquí?
local function alcanza(counter)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local prompt = counter:FindFirstChildOfClass("ProximityPrompt")
	return root ~= nil and prompt ~= nil and (counter.Position - root.Position).Magnitude <= prompt.MaxActivationDistance - 1
end
-- Para BujiaGuia: junto al puesto se señala el puesto y no el botón VENDER.
function GuideController.puestoCerca()
	return sellSpot() ~= nil
end

------------------------------------------------------------------ OBJETIVO ACTUAL
-- Devuelve clave (cambia al cumplir el paso), título, detalle, progreso 0-1 o nil y a dónde ir.
local function objective()
	local info = quest and quest.npcs and quest.npcs.Bujia
	if not info or not state then
		return nil
	end
	local full = state.backpackCount >= state.backpackCapacity
	local how = device()
	-- «30 / 44»: lo que ya tiene (monedas y lo que vale la mochila) y lo que cuesta. Va dentro de la barra.
	local function juntado(plan, price)
		return if price then string.format("%s / %s", NumberFormat(math.floor(plan.con * price + 0.5)), NumberFormat(price)) else nil
	end
	-- Vender no se guía con flecha ni huellas hasta el puesto (encargo de Josemi, 19-12): el botón
	-- VENDER del HUD te lleva. Ya junto al puesto, el anillo marca el puesto y la tarjeta dice cómo.
	-- Devuelve título, detalle y destino.
	local function selling(why)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local near = sellSpot()
		if near then
			return "¡Vende aquí!", if alcanza(near) then how.vende else how.sell, near
		end
		-- Dentro de la mina (puestos con Alcance) el botón vende sin llevarte a ningún sitio.
		local point = nearest(shops("Sell"))
		if root and point and (point.Position - root.Position).Magnitude <= (point:GetAttribute("Alcance") or 0) then
			return "¡Vende tus piedras!", why or Controls.texto("[[TOCA]] VENDER. Aquí vendes sin moverte")
		end
		return "¡Vende tus piedras!", why or "Ve al puesto de Don Bellota"
	end
	-- Ahorrar para algo: picar, o vender si con la mochila ya llega. nil si ya hay monedas.
	local function saving(key, price)
		local plan = Tutorial.ahorro(state, price, Tutorial.valorMochila(state, Formulas.SHINY_MULTIPLIER))
		if plan.que == "comprar" then
			return nil
		elseif plan.que == "vender" then
			local head, text, where = selling(if plan.llega then "Con tu mochila ya te llega" else "Mochila llena")
			return key .. "v", head, text, plan.con, where, "Vender", juntado(plan, price)
		end
		return key .. "p", "¡Pica más rocas!", string.format("Te faltan %s monedas", NumberFormat(plan.faltan)), plan.con, rockTarget(), "Rocas", juntado(plan, price)
	end
	-- El primer robot (Tutorial.ayudante): ahorrar para él, comprarlo y verlo vender. La orden es siempre algo
	-- que se puede hacer ahora mismo. nil = ya ha vendido, o no hay nada que decir.
	local function primerRobot(key)
		local plan = Tutorial.ayudante(state, Formulas.SHINY_MULTIPLIER, guardados(), robotPrecio, player:GetAttribute("RobotVendido"))
		if plan.que == "picar" then
			local text = if plan.faltan then string.format("Faltan %s monedas para tu robot", NumberFormat(plan.faltan)) else "Junta monedas para tu robot"
			return key .. "p", "¡Pica más rocas!", text, plan.con, rockTarget(), "Rocas", juntado(plan, plan.precio)
		elseif plan.que == "vender" then
			local head, text, where = selling(if plan.llega then "¡Con esto te llega para tu robot!"
				elseif plan.faltan then string.format("Mochila llena. Luego faltarán %s", NumberFormat(plan.faltan)) else "Mochila llena")
			return key .. "v", head, text, plan.con, where, "Vender", juntado(plan, plan.precio)
		elseif plan.que == "comprar" then
			return key .. "c", "¡Compra tu robot!", Controls.texto("¡Ya te llega! [[TOCA]] ROBOTS"), 1, nil, "Tienda de robots", juntado(plan, plan.precio)
		elseif plan.que == "pon" then
			return key .. "t", "¡Pon a picar a tu robot!", Controls.texto("[[TOCA]] ROBOTS"), nil, nil, "Tienda de robots"
		elseif plan.que == "mira" and GuideController.robotContigo() then
			return key .. "t", "¡Pon a picar a tu robot!", Controls.texto("Va contigo. [[TOCA]] ROBOTS"), nil, nil, "Tienda de robots"
		elseif plan.que == "mira" then
			local model = robotMio()
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local at = model and model:GetPivot().Position
			local away = if at and root then (at - root.Position).Magnitude else math.huge
			local aqui = enParcela()
			local suya = if at then Zonas.at(at) elseif robotZona == nil then aqui else robotZona
			if not root or (away > LEJOS and (not aqui or aqui ~= suya)) then
				local donde = if aqui and suya then "Está en " .. Fields[suya].name else "Está picando en tu parcela"
				return key .. "r", "¡Mira a tu robot!", donde, nil, nil, "Parcela del robot"
			end
			-- En su misma parcela se va andando: el viaje contestaba «Ya estás en …» y no movía a nadie (josemi, punto 20).
			if not model then -- aún no ha cargado
				local sitio = rincon(aqui :: number)
				local texto = if conHuellas(root, sitio) then "Sigue las huellas" else "Está picando en tu parcela"
				return key .. "r", "¡Mira a tu robot!", texto, nil, marca(sitio), "Tu robot"
			end
			local fase = model:GetAttribute("Venta")
			local carga, cabe = tonumber(model:GetAttribute("Carga")) or 0, tonumber(model:GetAttribute("Capacidad")) or 0
			local text = if fase == "va" or fase == "carga" then "¡Va a vender lo que ha picado!"
				elseif fase == "entrega" then "¡Está vendiendo!"
				elseif conHuellas(root, at :: Vector3) then "Sigue las huellas"
				else "Pica, carga y vende él solo"
			return key .. "r", "¡Mira a tu robot!", text, if cabe > 0 then math.clamp(carga / cabe, 0, 1) else nil, model, "Tu robot",
				if cabe > 0 then string.format("%d / %d", carga, cabe) else nil
		end
		return nil
	end
	-- Un capítulo de la guía, si hay uno en marcha: meta, lo que falta y la acción.
	if GuideController.capitulo then
		local ok, k, h, t, p, w, pl, c, accion, icono = pcall(GuideController.capitulo)
		if ok and k then
			if w == "Robot" then -- el primer ayudante: la misma regla que en la guía básica
				local k2, h2, t2, p2, w2, pl2, c2 = primerRobot(k)
				if k2 then
					return k2, h2, t2, p2, w2, pl2, c2, if pl2 == "Vender" and not w2 then "Sell" elseif pl2 == "Tienda de robots" then "Miners" elseif pl2 == "Parcela del robot" then (if enParcela() then "Minas" else "Mine") else nil
				end
				w = nil
			elseif w == "Vender" or (w == "Roca" and full) then
				local head, text, where = selling(if w == "Roca" then "Mochila llena" else nil)
				return k .. "v", head, text, p, where, "Vender", c, if where then nil else "Sell"
			end
			return k, h, t, p, if w == "Roca" then rockTarget() else w, pl, c, accion, icono
		end
	end
	if info.status == "new" then
		return "hablar", "Habla con la Jefa Bujía", "Está en el campamento: te dará tu primera misión", nil, bujia(), "Jefa Bujía"
	elseif info.status == "ready" then
		return "cobrar" .. info.step, "Habla con la Jefa Bujía", "¡Encargo cumplido! Te espera tu premio", 1, bujia(), "Jefa Bujía"
	end
	-- Modo parcelas: Bujía se queda desde que se ahorra para el primer robot hasta su primera venta.
	if Parcelas.ON and info.status == "active" and info.step > LAST_STEP and GuideController.guiando and GuideController.guiando() then
		local k, h, t, p, w, pl, c = primerRobot("paso" .. info.step)
		if k then
			return k, h, t, p, w, pl, c
		end
	end
	-- Paso extra de la guía de Bujía (BujiaGuia.objetivo): «¡Prueba tu taladro!» y «¡Más sitio!». Devuelve el
	-- destino como clave de tienda («Drills») o «Roca» = la roca más a mano. Si falla, la tarjeta sigue igual.
	if GuideController.extra and not full and info.status == "active" then
		local ok, k, h, t, p, w, pl = pcall(GuideController.extra, info, state, how)
		if ok and k then
			return k, h, t, p, if w == "Roca" then rockTarget() elseif type(w) == "string" then nearest(shops(w)) or nearest(shops("Drills")) else w, pl
		end
	end
	if info.status ~= "active" or info.step > LAST_STEP then
		-- Encargo que ha elegido el jugador (EncargosController). Devuelve lo mismo que `extra`.
		if GuideController.encargo then
			local ok, k, h, t, p, w, pl, c = pcall(GuideController.encargo, state, how)
			if ok and k then
				return k, h, t, p, if w == "Roca" then rockTarget() else w, pl, c
			end
		end
		if Tutorial.meta(state, Formulas.SHINY_MULTIPLIER) and HudLayout.metaFits then
			return nil -- la meta del HUD ya lo dice (vender, comprar o cuánto falta): una sola
		end
		if full then
			local head, text, where = selling("Mochila llena")
			return "llena", head, text, nil, where, "Vender"
		end
		-- Acabada la guía, el mismo bucle siempre a la vista: vender, mejorar, ir a picar.
		if state.nextDrillPrice and state.coins >= state.nextDrillPrice then
			return "mejora", "¡Taladro nuevo!", Controls.texto("¡Ya te llega! [[TOCA]] TALADROS"), 1, nearest(shops("Drills")), "Taller"
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local here = root and Mapas.at(root.Position)
		if here and here.id == "hub" then
			return "viaja", "¡A picar!", Controls.texto(if Parcelas.ON then "[[TOCA]] PARCELAS o sigue el camino" else "[[TOCA]] MINAS o elige una entrada"), nil, nil, "Viaje"
		end
		return nil
	end
	local progress = info.goal and info.goal > 0 and math.clamp((info.progress or 0) / info.goal, 0, 1) or nil
	local key = "paso" .. info.step
	-- Una sola orden, corta y con verbo; el detalle dice cómo con el control real.
	if info.step == 1 then
		local goal = info.goal or 5
		local done = info.progress or 0
		local count = string.format("%d / %d", done, goal)
		if full then
			local head, text, where = selling()
			return key .. "v", head, text, progress, where, "Vender", count
		end
		return key, if done == 0 then "¡Pica aquí!" else string.format("¡Sigue picando! %d/%d", done, goal), how.pick, progress, rockTarget(), "Rocas", count
	elseif info.step == 2 then
		if state.backpackCount == 0 then
			return key .. "p", "¡Pica aquí!", how.pick, progress, rockTarget(), "Rocas"
		end
		local head, text, where = selling()
		return key, head, text, progress, where, "Vender"
	elseif info.step == 3 then
		if type(state.nextDrillPrice) == "number" then
			local k, h, t, p, w, pl, c = saving(key, state.nextDrillPrice)
			if k then
				return k, h, t, p, w, pl, c
			end
		end
		if full then -- ya le llega, pero primero se vende: lo mismo que dicen Bujía y el aviso de la mochila
			local head, text, where = selling("Mochila llena")
			return key .. "v", head, text, 1, where, "Vender"
		end
		return key, "¡Mejora tu taladro!", how.shop, 1, nearest(shops("Drills")), "Taller"
	elseif info.step == 4 then
		if Parcelas.ON then
			return primerRobot(key) -- el paso 4 es hacerse el primer robot (Config/Quests)
		end
		if full then
			local head, text, where = selling()
			return key .. "v", head, text, progress, where, "Vender"
		end
		return key, "¡Abre el Bosque de Setas!", "Pica y cumple los 3 encargos", progress, nearest(rocks(true)), "Rocas"
	elseif info.step == 5 then
		return key, string.format("Ten 3 robots (%d/3)", info.progress or 0), "Cómpralos en la tienda de Robots", progress, nearest(shops("Miners")), "Tienda de robots"
	end
	return nil
end

-- Sin paso de la guía: la tarjeta resume el encargo más útil (cobrar, en curso o nuevo). Sin ruta.
-- Devuelve título, línea, progreso y cerca = true si es la primera puerta: esa se dice entera, no en pequeño.
local SUMMARY_ORDER = { ready = 1, active = 2, new = 3 }
local function summary()
	if not quest or not quest.npcs then
		return nil
	end
	-- En la plaza, sin dinero para el taladro siguiente, lo útil es volver a picar.
	local plan = state and Tutorial.meta(state, Formulas.SHINY_MULTIPLIER)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local here = root and Mapas.at(root.Position)
	if plan and plan.que == "picar" and here and here.id == "hub" then
		return "¡A picar!", Controls.texto(if Parcelas.ON then "[[TOCA]] PARCELAS o sigue el camino" else "[[TOCA]] MINAS"), nil
	end
	local best, bestNpc
	for _, npc in Quests.NPCS do
		local info = quest.npcs[npc.id]
		local far = type(npc.place) == "number" and quest.zones and npc.place > quest.zones
		if info and SUMMARY_ORDER[info.status] and not (far and info.status == "new") then
			if not best or SUMMARY_ORDER[info.status] < SUMMARY_ORDER[best.status] then
				best, bestNpc = info, npc
			end
		end
	end
	if not best then
		return "Misiones", "Mira tus encargos", nil, nil
	end
	local who = bestNpc.name or bestNpc.id
	local step = best.total and string.format("%d/%d · %s", best.step, best.total, who) or who
	-- Abrir parcelas: la que toca ahora y lo que falta, aunque el encargo hable de otra más adelante.
	local order = bestNpc.chain and best.step and bestNpc.chain[best.step]
	if Parcelas.ON and state and best.status == "active" and order and order.kind == "zone" then
		local regiones = ReplicatedStorage.Shared.Config:FindFirstChild("Regiones")
		local nextPlot = Tutorial.parcela(state, Fields, Drills, Formulas.SHINY_MULTIPLIER, regiones and require(regiones))
		if nextPlot then
			local frase = if HudLayout.compact() then nextPlot.corto else nextPlot.texto
			return "Abre " .. nextPlot.nombre, Controls.texto(frase), nextPlot.con, nextPlot.zona == 2
		end
	end
	if best.status == "ready" then
		return "Cobra a " .. who, step, 1
	elseif best.status == "new" then
		return "Habla con " .. who, "¡Tiene algo para ti!", nil
	end
	local goal = best.goal or 0
	return best.text or who, step, goal > 0 and math.clamp((best.progress or 0) / goal, 0, 1) or nil
end

------------------------------------------------------------------ PANTALLA
local function build()
	gui = Ui.make("ScreenGui", player:WaitForChild("PlayerGui"), {
		Name = "Guia", ResetOnSpawn = false, Enabled = false, DisplayOrder = 3,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, -- zona segura explícita (muesca y botones de Roblox)
	})
	-- Tarjeta del objetivo, arriba a la derecha (HudLayout). Tocarla abre Misiones; el botón
	-- de la ruta enciende o apaga la flecha y el rastro sin abrir nada.
	card = Ui.make("TextButton", HudLayout.rightColumn(), {
		Name = "Objetivo", Text = "", AutoButtonColor = false, LayoutOrder = 1, Size = UDim2.fromOffset(300, 0),
		AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = RGB(255,255,255), BorderSizePixel = 0, Visible = false, Selectable = true,
	})
	Ui.make("UICorner", card, { CornerRadius = UDim.new(0, 19) })
	Ui.make("UIGradient",card,{Color=ColorSequence.new(RGB(39,70,126),RGB(13,25,57)),Rotation=90})
	Ui.make("UIStroke", card, { Name = "Borde", Thickness = 2.8, Color = GLOW, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local shape=Filigrana.panel(card,0,.353)
 local contents=Ui.make("Frame",card,{Name="ObjetivoInterior",Size=UDim2.fromScale(1,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,ZIndex=2})
 Ui.make("UIPadding", contents, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) })
	Ui.make("UIListLayout", contents, { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
	local pressScale = Ui.make("UIScale", card)
	card.MouseButton1Down:Connect(function()
		pressScale.Scale = 0.96
	end)
	card.MouseButton1Up:Connect(function()
		pressScale.Scale = 1
	end)
	card.MouseLeave:Connect(function()
		pressScale.Scale = 1
	end)
	meta = Ui.text(contents, {
		Name = "Paso", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 16), TextScaled = false, TextSize = 14, Font = Enum.Font.FredokaOne,
		TextColor3 = SOFT, TextStrokeTransparency = 1, Text = "",
	})
	-- Fila del título: un dibujo con el verbo (hablar, picar, vender, comprar, zona...) y el texto.
	-- Un niño que aún no lee sabe qué hacer por el dibujo (encargo de Josemi, 19-12).
	local titleRow = Ui.make("Frame", contents, {
		Name = "FilaTitulo", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1,
	})
	local verbIcon = nil
	title = Ui.text(titleRow, {
		Name = "Titulo", Size = UDim2.new(1, -36, 0, 0), Position = UDim2.fromOffset(36, 2), AutomaticSize = Enum.AutomaticSize.Y, TextScaled = false,
		TextSize = 20, TextWrapped = true, TextColor3 = GLOW, TextStrokeTransparency = 0.6, Text = "",
	})
	Ui.make("UITextSizeConstraint", title, { MaxTextSize = 20 })
	-- Primera palabra del título (sin «¡») -> dibujo de Shared.Icons.
	local VERB_ICONS = {
		habla = "talk", cobra = "talk", pica = "drill", sigue = "drill", rompe = "drill", vende = "sell",
		compra = "shop", abre = "mine", ve = "map", mochila = "bag", consigue = "ore", gana = "coins",
		mejora = "up", prueba = "drill", elige = "robot", ["sígueme"] = "arrow", ["más"] = "bag", a = "drill",
		toca = "tap", misiones = "tap", encargo = "star", mira = "robot", pon = "robot",
	}
	local shownVerb = nil
	local propio = nil -- dibujo que pide el capítulo en marcha: manda sobre el de la primera palabra
	-- Dibujo y texto con el mismo centro, tenga el título una línea o dos (el dibujo quedaba más bajo).
	local function alignTitle()
		local high = math.max(title.TextBounds.Y, title.TextSize)
		local row = math.max(high, if verbIcon then 30 else 0)
		titleRow.Size = UDim2.new(1, 0, 0, row)
		-- Sin dibujo, el texto usa todo el ancho.
		title.Position = UDim2.fromOffset(if verbIcon then 36 else 0, math.floor((row - high) / 2))
		title.Size = if verbIcon then UDim2.new(1, -36, 0, 0) else UDim2.fromScale(1, 0)
		if verbIcon then
			verbIcon.Position = UDim2.fromOffset(0, math.floor(row / 2))
		end
	end
	local function updateVerb()
		local word = string.lower(string.match(title.Text, "^[¡%s]*([%a\128-\255]+)") or "")
		local name = propio or if word == "compra" and string.find(title.Text, "robot", 1, true) then "robot" else VERB_ICONS[word]
		if name == shownVerb then
			return
		end
		shownVerb = name
		if verbIcon then
			verbIcon:Destroy()
			verbIcon = nil
		end
		if name then
			verbIcon = Ui.icon(titleRow, name, { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0, 0.5) })
		end
		alignTitle()
	end
	ponDibujo = function(name)
		if name ~= propio then
			propio = name
			updateVerb()
		end
	end
	title:GetPropertyChangedSignal("Text"):Connect(updateVerb)
	title:GetPropertyChangedSignal("TextBounds"):Connect(function()
		alignTitle()
	end)
	detail = Ui.text(contents, {
		Name = "Detalle", LayoutOrder = 3, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, TextScaled = false,
		TextSize = 15, TextWrapped = true, TextStrokeTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Text = "",
	})
	local bottom = Ui.make("Frame", contents, { Name = "Abajo", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1 })
	bar = Ui.make("Frame", bottom, {
		Name = "Barra", Size = UDim2.new(1, -112, 0, BAR_H), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = COLORS.ink, BorderSizePixel = 0,
	})
	Ui.make("UICorner", bar, { CornerRadius = UDim.new(1, 0) })
	fill = Ui.make("Frame", bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GLOW, BorderSizePixel = 0 })
	Ui.make("UICorner", fill, { CornerRadius = UDim.new(1, 0) })
	Ui.make("UIGradient",fill,{Color=ColorSequence.new(RGB(255,255,255),RGB(175,213,233)),Rotation=90})
	Ui.make("UIStroke",bar,{Color=RGB(79,142,201),Thickness=1.5})
	-- La cantidad, dentro de la barra: se lee aunque la frase no quepa (móvil de pie).
	barText = Ui.text(bar, {
		Name = "Cifra", Size = UDim2.fromScale(1, 1), Text = "", TextScaled = false, TextSize = 13, Font = Enum.Font.FredokaOne, ZIndex = 3,
		TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.25,
		TextStrokeColor3 = COLORS.ink,
	})
	routeButton = Ui.make("TextButton", bottom, {
		Name = "Ruta", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(104, 30),
		BackgroundColor3 = NAV, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.FredokaOne, TextSize = 16,
		TextColor3 = Color3.new(1, 1, 1), Text = "Ocultar ruta",
	})
	Ui.make("UIStroke", routeButton, { Thickness = 2, Color = RGB(118,224,255), ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	Ui.candy(routeButton, 15)
 local routeSkin=Filigrana.boton(bottom,"azul",0,.321)
 if routeSkin then
  routeSkin.AnchorPoint=routeButton.AnchorPoint routeSkin.Position=routeButton.Position routeSkin.Size=routeButton.Size
  routeButton.BackgroundTransparency=1
  routeButton:FindFirstChildOfClass("UIStroke").Transparency=1
  routeButton.TextSize=14
  routeSkin.Visible=routeButton.Visible
  routeButton:GetPropertyChangedSignal("Size"):Connect(function() routeSkin.Size=routeButton.Size end)
  routeButton:GetPropertyChangedSignal("Visible"):Connect(function() routeSkin.Visible=routeButton.Visible end)
 end
	routeButton.Activated:Connect(function()
		if shortcut then require(script.Parent.HudController).goFromGuide(shortcut) return end
		routeOn = not routeOn
		SoundController.play("click")
		routeButton.Text = routeOn and "Ocultar ruta" or "Ver ruta"
		routeButton.BackgroundColor3 = routeOn and NAV or OK
		if not routeOn then
			hideTrailSoon()
		end
	end)
	card.Activated:Connect(function()
		if apretada and shortcut then require(script.Parent.HudController).goFromGuide(shortcut) return end
		SoundController.play("click")
		player:SetAttribute("AbrirMisiones", (player:GetAttribute("AbrirMisiones") or 0) + 1)
	end)
	local function compact()
		-- Móvil: tarjeta más estrecha y sin la línea de detalle (verbo y objetivo bastan). Con el
		-- dedo, la fila de abajo y el botón de la ruta miden 44 px para tocarlos sin fallar.
		local small = HudLayout.compact()
		local touch = HudLayout.profile().touch
		-- Móvil en vertical (la columna baja bajo la banda): tarjeta fina, solo dibujo del verbo,
		-- título y barra. Medido en Play (374x666): entera ocupaba del 22 al 40 % de alto y tapaba
		-- la roca marcada que deja la primera cámara (39 %). Fina acaba hacia el 31 %.
		local slim = HudLayout.stacked or HudLayout.profile().height<310
		card.Size = UDim2.fromOffset(HudLayout.cardWidth(), 0)
		detail.Visible = not small and not HudLayout.folded and not player:GetAttribute("GuiaNino")
		meta.Visible = lineaVisible()
		-- Al taladrar en compacto la tarjeta se queda en título y barra (centro despejado): sin el
		-- botón de la ruta, la fila baja a 14 px y la barra ocupa todo el ancho.
		routeHidden = (small and HudLayout.folded) or slim
		bottom.Size = UDim2.new(1, 0, 0, if routeHidden then BAR_H elseif touch then 44 else 30)
		routeButton.Size = UDim2.fromOffset(if touch then 112 else 104, if touch then 44 else 30)
		bar.Size = UDim2.new(1, if routeHidden then 0 elseif touch then -120 else -112, 0, BAR_H)
		if routeHidden then
			routeButton.Visible = false
		end
	end
	HudLayout.Changed:Connect(compact)
	compact()

	-- Baliza de cristal. La altura proyectada tiene un límite si la cámara se acerca.
	arrow = Instance.new("Model")
	arrow.Name = "FlechaGuia"
	local Talla=require(game.ReplicatedStorage.Shared.Talla)
	local function marker(style,w,h,z,y,tint,material)
		return Talla.shape(arrow,"Señal",style,Vector3.new(w,h,z),CFrame.new(0,y,0),tint,material)
	end
	arrow.PrimaryPart=marker("Diamante",1.58,1.84,1.58,0,GLOW,Enum.Material.SmoothPlastic)
	marker("Diamante",.85,1.05,.85,-.54,RGB(255,224,91),Enum.Material.Neon)
	marker("Sello",1.08,1.35,.24,.64,COLORS.ink)
	for _,j in {-1,1} do
		Talla.shape(arrow,"Brújula","Bisel",Vector3.new(.435,.165,.29),CFrame.new(.151*j,.61,0)*CFrame.Angles(0,0,.599*j),RGB(255,242,171),Enum.Material.Neon)
	end
	arrow:ScaleTo(.89)
	label = Instance.new("BillboardGui")
	label.Name = "DistanciaGuia"
	label.AlwaysOnTop = true
	label.Size = UDim2.fromOffset(200, 30) -- con su nombre: «Rocas · 40 m»
	label.StudsOffset = Vector3.new(0, -1.6, 0)
	label.Adornee = arrow.PrimaryPart
	label.Parent = player.PlayerGui -- dentro de un ScreenGui no se ve
	labelText = Ui.text(label, { Size = UDim2.fromScale(1, 1), Text = "", TextXAlignment = Enum.TextXAlignment.Center })

	-- Flecha en el borde de la pantalla cuando el sitio no se ve.
	-- Dibujo «arrow» del pack (apunta a la derecha, como el «➤» de antes): se gira hacia el sitio.
	edgeArrow = Ui.icon(gui, "arrow", { Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
	edgeArrow.Name = "FlechaBorde"

	-- Huellas en el suelo, del jugador al sitio: un pie y otro, cada uno con planta y talón.
	local folder = Instance.new("Folder")
	folder.Name = "RastroGuia"
	folder.Parent = workspace
	local function flat(name, size, parent)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Material, p.Color, p.Transparency = name, size, Enum.Material.Neon, GLOW, 1
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = parent
		return p
	end
	for i = 1, DOTS do
		dots[i] = { flat("Planta", Vector3.new(0.85, 0.12, 1.05), folder), flat("Talon", Vector3.new(0.65, 0.12, 0.5), folder) }
	end

	-- Anillo del suelo alrededor del destino: dice cuál es sin taparlo.
	ringFolder = Instance.new("Folder")
	ringFolder.Name = "AnilloGuia"
	for i = 1, RING_PARTS do
		ringParts[i] = flat("Anillo", Vector3.new(0.4, 0.14, 1.2), ringFolder)
	end

	-- Gesto junto a la roca: una mano que aprieta y mantiene, con el control que se está usando.
	gesture = Instance.new("BillboardGui")
	gesture.Name = "GestoGuia"
	gesture.Size = UDim2.fromOffset(132, 52)
	gesture.AlwaysOnTop = true
	gesture.LightInfluence = 0
	gesture.Enabled = false
	local plate = Ui.make("Frame", gesture, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BASE, BackgroundTransparency = 0.1, BorderSizePixel = 0 })
	Ui.make("UICorner", plate, { CornerRadius = UDim.new(0, 14) })
	Ui.make("UIStroke", plate, { Thickness = 2, Color = GLOW })
	local hand = Ui.icon(plate, "tap", { Name = "Mano", Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 26, 0.5, 0) })
	gestureScale = Ui.make("UIScale", hand)
	gestureText = Ui.text(plate, {
		Size = UDim2.new(1, -56, 1, 0), Position = UDim2.fromOffset(50, 0), TextScaled = false, TextSize = 18, Font = Enum.Font.FredokaOne,
		TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 1, Text = "Mantén",
	})
	gesturePlate=plate
	-- Un botón de pantalla junto a la roca. La proyección queda dentro de la
	-- zona táctil segura y no depende del tamaño de la etiqueta 3D del mineral.
	quick=Ui.make("TextButton",gui,{Name="Picar",Size=UDim2.fromOffset(137,46),AnchorPoint=Vector2.new(.5,1),Text="",Visible=false,AutoButtonColor=false,BackgroundColor3=BASE,BorderSizePixel=0,Selectable=false,ZIndex=9})
	Ui.make("UICorner",quick,{CornerRadius=UDim.new(0,20)})
	Ui.make("UIStroke",quick,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=2.5,Color=RGB(255,209,59)})
	local arrowTip=Ui.make("Frame",quick,{Name="Punta",Position=UDim2.fromScale(.5,.998),AnchorPoint=Vector2.new(.5,.5),BackgroundColor3=RGB(255,209,59),Size=UDim2.fromOffset(14,14),BorderSizePixel=0,Rotation=45,ZIndex=8})
	Ui.make("UICorner",arrowTip,{CornerRadius=UDim.new(0,2)})
	Ui.icon(quick,"drill",{Name="Broca",Size=UDim2.fromOffset(45,45),AnchorPoint=Vector2.new(0,.5),Position=UDim2.new(0,1,.5,-1),ZIndex=11})
	quickText=Ui.text(quick,{Name="Accion",Size=UDim2.new(1,-50,1,-13),Position=UDim2.fromOffset(43,6),TextScaled=true,Text="Picar",TextXAlignment=Enum.TextXAlignment.Center,TextColor3=RGB(250,254,255),ZIndex=11})
	local orla=Filigrana.insignia(quick,"r5",9)
 if orla then
  quick.BackgroundTransparency=1
  quick:FindFirstChildOfClass("UIStroke").Transparency=1
  orla.Position=UDim2.new(0,-9,.5,-3) orla.AnchorPoint=Vector2.new(0,.5)
  orla.Size=UDim2.new(1,18,0,63) orla.SliceScale=.35
   quick.Broca.AnchorPoint=Vector2.new(.5,.5)
   quick.Broca.Position=UDim2.new(0,26,.5,-1) quick.Broca.Size=UDim2.fromOffset(31,31)
  quickText.AnchorPoint=Vector2.new(0,.5)
  -- Entre el ala de la medalla (acaba en 58) y el remate derecho (empieza 15 antes del borde).
   quickText.Position=UDim2.new(0,55,.5,0)
  quickText.Size=UDim2.new(1,-70,0,23)
   Ui.make("UITextSizeConstraint",quickText,{MaxTextSize=19,MinTextSize=11})
  arrowTip.Visible=false
 end
 quick.Activated:Connect(function()
		if quick.Visible and target and target.Parent then
			require(script.Parent.DrillController).picarUna(target)
		end
	end)
	gesture.Parent = player.PlayerGui
end

------------------------------------------------------------------ PRIMEROS MINUTOS
local highlight, bubble, bubbleText
local dimmed = {} -- marcas de misión atenuadas por la guía
local equippedFor = nil -- personaje al que ya se le sacó el taladro

local function buildKid()
	-- Un solo contorno, sobre el destino de verdad (no se ve a través de paredes).
	highlight = Instance.new("Highlight")
	highlight.Name = "DestinoGuia"
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillTransparency = 1 -- solo el borde: la roca se ve entera
	highlight.OutlineTransparency = 0
	highlight.Enabled = false
	highlight.Parent = player.PlayerGui
	-- Bocadillo de Bujía: dice lo mismo que la tarjeta, sobre su cabeza.
	bubble = Instance.new("BillboardGui")
	bubble.Name = "BocadilloBujia"
	bubble.Size = UDim2.fromOffset(170, 42)
	bubble.StudsOffset = Vector3.new(0, 4.8, 0) -- sobre la cabeza y bajo: a 8,5 tapaba la barra de monedas
	bubble.MaxDistance = 90
	-- A la izquierda de Bujía: la flecha de la roca queda a la derecha y el casco no tapa la frase.
	-- Sin AlwaysOnTop: con él, la captura de Studio no lo muestra y no se puede comprobar que se lee.
	bubble.SizeOffset = Vector2.new(0, 0.6)
	bubble.LightInfluence = 0
	bubble.Enabled = false
	bubble.Parent = player.PlayerGui
	local back = Ui.make("Frame", bubble, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 })
	Ui.make("UICorner", back, { CornerRadius = UDim.new(0, 14) })
	Ui.make("UIStroke", back, { Thickness = 3, Color = BASE })
	bubbleText = Ui.text(back, {
		Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), TextScaled = true, Font = Enum.Font.FredokaOne,
		TextColor3 = BASE, TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Center, Text = "",
	})
	Ui.make("UITextSizeConstraint", bubbleText, { MaxTextSize = 30 })
end

-- Marcas «!» y «...» de los personajes: atenuadas mientras la guía lleva al jugador de la mano
-- (un solo indicador activo); vuelven solas al acabar. Quien ya pasó esos pasos no ve nada distinto.
local function dimMarks(on)
	for _, model in CollectionService:GetTagged("QuestNpc") do
		-- El bocadillo sustituye al cartel de Bujía: los dos juntos se pisaban.
		if model:GetAttribute("NpcId") == "Bujia" then
			local tag = model:FindFirstChild("NpcTag", true)
			if tag and tag:IsA("BillboardGui") then
				tag.Enabled = not on
			end
		end
		local mark = model:FindFirstChild("Mark", true)
		if mark and mark:IsA("TextLabel") then
			if on and not dimmed[mark] then
				dimmed[mark] = true
				mark.TextTransparency, mark.TextStrokeTransparency = 0.85, 1
			elseif not on and dimmed[mark] then
				dimmed[mark] = nil
				mark.TextTransparency, mark.TextStrokeTransparency = 0, 0
			end
		end
	end
end

-- Taladro listo: al empezar, si no lleva nada en la mano, se le saca el taladro una vez por vida.
local function readyDrill(character)
	if not character or equippedFor == character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or character:FindFirstChildOfClass("Tool") then
		equippedFor = character
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, tool in backpack and backpack:GetChildren() or {} do
		if tool:IsA("Tool") and tool:GetAttribute("DrillId") then
			humanoid:EquipTool(tool)
			equippedFor = character
			return
		end
	end
end

local lastTalk = nil
local talkedAt = 0
local TALK_SECONDS = 4 -- Bujía dice la orden al cambiar y calla: luego guían el contorno y la flecha
-- Con la intro en pantalla Bujía espera: si no, decía la primera orden sin que nadie la viera.
local function introRunning()
	local module = script.Parent:FindFirstChild("IntroController")
	local ok, Intro = pcall(require, module)
	return ok and type(Intro) == "table" and Intro.isRunning ~= nil and Intro.isRunning()
end
local function kidGuide(active, head, where, place, contorno)
	local npc = active and bujia() or nil
	-- Bocadillo y gesto de Bujía (solo si está cerca: si no, basta la tarjeta).
	if npc and head and not introRunning() then
		-- El bocadillo no repite el conteo (1/5, 2/5…): ya lo llevan la tarjeta y la flecha.
		local say = string.gsub(head, "%s*%d+/%d+$", "")
		bubble.Adornee = npc.PrimaryPart or npc:FindFirstChildWhichIsA("BasePart", true)
		bubbleText.Text = say
		if lastTalk ~= say then
			lastTalk = say
			talkedAt = os.clock()
			local ok, NpcAnimator = pcall(require, script.Parent:FindFirstChild("NpcAnimator"))
			if ok and NpcAnimator and NpcAnimator.talk then
				NpcAnimator.talk("Bujia", 2.5)
			end
		end
		-- Mientras se taladra, el bocadillo calla (la tarjeta ya dice lo mismo).
		local drilling = player:GetAttribute("Taladrando") == true or HudLayout.folded
		-- Mientras habla en su caja de abajo (BujiaGuia), tampoco: una sola Bujía hablando.
		bubble.Enabled = os.clock() - talkedAt < TALK_SECONDS and not drilling and not player:GetAttribute("BujiaHabla")
	else
		bubble.Enabled = false
	end
	-- Contorno sobre el destino real, del color de su símbolo.
	-- El taladro ya dibuja el suyo en la roca elegida al picar y, con mando, antes de pulsar: nunca dos a la vez.
	local value = player:FindFirstChild("RocaElegida")
	local marked = place == "Rocas" and where ~= nil and value ~= nil and value:IsA("ObjectValue") and value.Value == where
		and (Controls.pad() or player:GetAttribute("Taladrando") == true)
	if (active or contorno) and where and not marked and where:IsDescendantOf(workspace) then
		local adornee = where
		if where:IsA("BasePart") and where.Parent and where.Parent:IsA("Model") and where.Parent ~= workspace:FindFirstChild("Map") and where.Parent ~= workspace then
			adornee = where.Parent -- el puesto o el taller entero, no solo el mostrador
		end
		highlight.Adornee = adornee
		local color = if place == "Vender" then SELL_GREEN elseif place == "Taller" then SHOP_ORANGE else GLOW
		highlight.OutlineColor, highlight.FillColor = color, color
		highlight.Enabled = true
	else
		highlight.Enabled = false
	end
	dimMarks(active)
end

-- El HUD ya muestra el importe de la venta y Toasts el nuevo taladro.
-- Bujía celebra el paso en su tarjeta, sin duplicar carteles ni sus sonidos.
local function celebrate(stepBefore)
	if stepBefore ~= "2" and stepBefore ~= "3" then
		SoundController.play("buy", nil, 1.25)
	end
	celebrating += 1
	local token = celebrating
	card.Borde.Color = DONE
	title.TextColor3 = DONE
	title.Text = "¡Encargo completado!"
	if not Ui.reducedMotion() then
		local pop = card:FindFirstChildOfClass("UIScale")
		pop.Scale = 1.06
		TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	task.delay(1.2, function()
		if token == celebrating then -- un cambio más nuevo no se deshace con un aviso viejo
			celebrating = 0
			card.Borde.Color = GLOW
			title.TextColor3 = GLOW
		end
	end)
end

local function hideFeet()
	for _, foot in dots do
		for _, part in foot do
			part.Transparency = 1
		end
	end
end
local function hideTrail()
	arrow.Parent = nil
	label.Enabled = false
	edgeArrow.Visible = false
	goalAt = nil
	siguiendo = nil
	hideFeet()
	ringFolder.Parent = nil
	ringFor = nil
	gesture.Enabled = false
end

-- Adónde hay que ir de verdad: en un mostrador, a su sitio; en lo demás, a la cosa misma.
local function pie(where, box): Vector3
	return if where:IsA("BasePart") and where:GetAttribute("Shop") then GuideController.sitio(where) else box.Position
end

-- Anillo alrededor del destino; en un mostrador, donde hay que ponerse. Las rocas y los puestos no se mueven: se
-- coloca una vez por destino.
local function placeRing(where, box, size)
	if ringFor ~= where then
		ringFor = where
		params.FilterDescendantsInstances = { player.Character, ringFolder, where }
		local radius = math.clamp(math.max(size.X, size.Z) / 2 + 1.4, 2.5, 9)
		if where:IsA("BasePart") and where:GetAttribute("Shop") then
			local at = pie(where, box)
			box, radius = CFrame.new(at.X, box.Position.Y, at.Z), 3
		end
		for i, part in ringParts do
			local turn = CFrame.Angles(0, (i / RING_PARTS) * math.pi * 2, 0)
			local at = box.Position + turn:VectorToWorldSpace(Vector3.new(radius, 0, 0))
			local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -24, 0), params)
			local y = if hit then hit.Position.Y + 0.1 else box.Position.Y - size.Y / 2 + 0.1
			part.Size = Vector3.new(0.4, 0.14, radius * 2 * math.pi / RING_PARTS * 0.62)
			part.CFrame = CFrame.new(at.X, y, at.Z) * turn
		end
	end
	ringFolder.Parent = workspace
end

-- BujiaGuia, si el jugador se atasca: la flecha y el gesto vuelven unos segundos aunque esté cerca.
function GuideController.nudge(seconds)
	insist = os.clock() + (seconds or 8)
end

local function reroute(root, goal)
	if routing or (routeGoal and (routeGoal - goal).Magnitude < 6 and os.clock() - routeAt < REROUTE) then
		return
	end
	routing = true
	local from = root.Position
	task.spawn(function()
		local ok = pcall(function()
			pathfinder:ComputeAsync(from, goal)
		end)
		if ok and pathfinder.Status == Enum.PathStatus.Success then
			local points = {}
			for _, waypoint in pathfinder:GetWaypoints() do
				table.insert(points, waypoint.Position)
			end
			route = points
		else
			route = nil -- sin camino: en línea recta
		end
		routeGoal, routeAt, routing = goal, os.clock(), false
	end)
end

-- Punto y dirección a "along" studs del jugador, siguiendo el camino (o la recta si no hay).
local function along(root, goal, distance)
	local points = { Vector3.new(root.Position.X, 0, root.Position.Z) }
	for i, point in route or {} do
		-- del camino solo lo que queda por delante del jugador
		if i > 1 or (point - root.Position).Magnitude > 3 then
			table.insert(points, Vector3.new(point.X, 0, point.Z))
		end
	end
	if not route then
		table.insert(points, Vector3.new(goal.X, 0, goal.Z))
	end
	if route then -- descarta los puntos que ya quedan atrás
		local best, bestDistance = 2, math.huge
		for i = 2, #points do
			local d = (points[i] - points[1]).Magnitude
			if d < bestDistance then
				best, bestDistance = i, d
			end
		end
		for _ = 2, best - 1 do
			table.remove(points, 2)
		end
	end
	local left = distance
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local span = (b - a).Magnitude
		if span > 0.01 then
			if left <= span then
				return a + (b - a).Unit * left, (b - a).Unit, distance
			end
			left -= span
		end
	end
	return nil
end

local function trail(root, goal)
	reroute(root, goal)
	params.FilterDescendantsInstances = { player.Character, workspace:FindFirstChild("RastroGuia"), arrow, ringFolder }
	local t = os.clock()
	for i, foot in dots do
		local hit, direction
		local at, dir = along(root, goal, 4 + (i - 1) * DOT_GAP)
		if at and (Vector3.new(goal.X, 0, goal.Z) - at).Magnitude > 3 then
			direction = dir
			hit = workspace:Raycast(Vector3.new(at.X, root.Position.Y + 8, at.Z), Vector3.new(0, -30, 0), params)
		end
		-- Una onda que avanza hacia el sitio: se ve hacia dónde ir.
		local glow = 0.15 + 0.6 * (0.5 + 0.5 * math.sin(i * 0.9 - t * 6))
		if hit then
			local side = if i % 2 == 0 then 0.75 else -0.75 -- pie derecho, pie izquierdo
			local at0 = hit.Position + Vector3.new(0, 0.1, 0)
			local step = CFrame.lookAt(at0, at0 + direction) * CFrame.new(side, 0, 0)
			foot[1].CFrame = step * CFrame.new(0, 0, -0.35)
			foot[2].CFrame = step * CFrame.new(0, 0, 0.6)
		end
		foot[1].Transparency = if hit then glow else 1
		foot[2].Transparency = foot[1].Transparency
	end
end

-- Flecha en el borde: apunta hacia el sitio cuando está fuera de la pantalla o detrás.
local function pointEdge(goal)
	local camera = workspace.CurrentCamera
	local view = camera.ViewportSize
	local screen, visible = camera:WorldToViewportPoint(goal)
	if visible and screen.X > 0 and screen.X < view.X and screen.Y > 0 and screen.Y < view.Y then
		edgeArrow.Visible = false
		return
	end
	local local_ = camera.CFrame:PointToObjectSpace(goal)
	local dir = Vector2.new(local_.X, -local_.Y)
	if dir.Magnitude < 0.01 then
		dir = Vector2.new(0, 1)
	end
	dir = dir.Unit
	local center = view / 2
	local margin = 60
	local scale = math.min((center.X - margin) / math.max(math.abs(dir.X), 0.001), (center.Y - margin) / math.max(math.abs(dir.Y), 0.001))
	local at = center + dir * scale
	edgeArrow.Position = UDim2.fromOffset(at.X, at.Y)
	edgeArrow.Rotation = math.deg(math.atan2(dir.Y, dir.X))
	edgeArrow.Visible = true
end

-- ¿Hay alguna ventana grande abierta? (tienda, robots, mochila, misiones…)
-- El campamento y cada zona de la región 1 son mapas aparte (Config/Mapas). Si lo que toca está en
-- otro, la guía señala la puerta de viaje: en el campamento, la entrada de la zona 1; en una zona o en
-- el Bosque Salvaje, la puerta de vuelta (para los taladros, el botón TALADROS, que lleva directo).
-- El destino puede ser nil: lo que está en otro mapa no está cargado.
local SHOPS = { Taller = "[[TOCA]] TALADROS", ["Tienda de robots"] = "¡Ya te llega! [[TOCA]] ROBOTS", ["Jefa Bujía"] = "Vuelve al campamento" }
-- La orden de la tienda, salvo que la frase ya diga el botón y algo más («Va contigo. Pulsa ROBOTS»).
local function tienda(place, text)
	return if place == "Tienda de robots" and text and string.find(text, "ROBOTS", 1, true) then text else Controls.texto(SHOPS[place])
end
local function door(id)
	for _, pad in CollectionService:GetTagged("PuertaViaje") do
		if pad:GetAttribute("Zona") == id and pad:IsDescendantOf(workspace) then
			return pad
		end
	end
	return nil
end
-- Modo parcelas: de la plaza a la parcela 1 se va andando por el camino (el mismo de MapSenderos). La
-- flecha va de tramo en tramo, rodeando el abeto: las rocas de allí aún no están cargadas.
local ROUTE = { Vector3.new(0, 2, 58), Vector3.new(-34, 2, 40), Vector3.new(-34, 2, -18) }
for _, at in Parcelas.CAMINO do
	table.insert(ROUTE, at)
end
table.insert(ROUTE, Vector3.new(-112, 8, -180))
local function routeTo(root: BasePart): BasePart?
	if Zonas.at(root.Position) or root.Position.Z < -420 or root.Position.Y < -10 or root.Position.Y > 60 then
		return nil -- ya está en una parcela (o muy lejos): manda la roca más cercana
	end
	local best, distance = 1, math.huge
	for i, at in ROUTE do
		local d = ((at - root.Position) * Vector3.new(1, 0, 1)).Magnitude
		if d < distance then
			best, distance = i, d
		end
	end
	-- El tramo siguiente al más cercano, si ya lo tiene al lado o ya lo ha pasado.
	local nextOne = ROUTE[best + 1]
	if nextOne and (distance < 16 or ((nextOne - root.Position) * Vector3.new(1, 0, 1)).Magnitude < (nextOne - ROUTE[best]).Magnitude) then
		best += 1
	end
	return marca(ROUTE[best])
end

local function viaMapa(root, head, text, where, place)
	local here = root and Mapas.at(root.Position)
	if Parcelas.ON and root and place == "Rocas" then
		if where and where:GetAttribute("Bienvenida") and (root.Position-where.Position).Magnitude<=30 then
			local how=device()
			local note=if how==DEVICE.Gamepad then "Pulsa "..Controls.label(Enum.KeyCode.ButtonR2).." para picar" elseif how==DEVICE.Touch then "Toca la roca o el botón Picar" else "Haz clic en la roca o en Picar"
			return head,note,where,place
		end
		local step = routeTo(root)
		if step then
			-- Las huellas ya enseñan el camino: si la frase dice cuánto falta, se queda.
			local first = head == "¡Pica aquí!"
			return if first then "¡Sígueme!" else head, if first or not string.find(text or "", "%d") then "Sigue las huellas" else text, step, "Rocas"
		end
	end
	if not here then
		-- Modo parcelas: la zona de farmeo no es un mapa de Config/Mapas. Las tiendas están en el hub,
		-- lejos: mejor el botón que una flecha al otro lado del mundo.
		if Mapas.byId(1) == nil and SHOPS[place] then
			return head, tienda(place, text), nil, place
		end
		return head, text, where, place
	end
	if here.id == "hub" and place == "Rocas" then
		local first = Mapas.byId(1) -- en modo parcelas no hay mapa 1: la puerta lleva a la parcela 1
		return if first then "¡Viaja a " .. first.name .. "!" else "¡A picar!", device().travel, door(1), "Viaje"
	elseif Parcelas.ON and SHOPS[place] and where == nil then
		return head, tienda(place, text), nil, place
	elseif here.id ~= "hub" and SHOPS[place] then
		return head, tienda(place, text), door("hub"), place
	end
	return head, text, where, place
end

local function panelOpen()
	if player:GetAttribute("OpenPanel") or HudLayout.coveredByCombat() then
		return true
	end
	for _, panel in CollectionService:GetTagged("PanelGrande") do
		if panel.Visible and panel:IsDescendantOf(player.PlayerGui) then
			return true
		end
	end
	return false
end

-- ¿Cabe la tarjeta con una fila de abajo de este alto sin llegar al salto ni al joystick (HudLayout.cardRoom)?
local function cabe(fila)
	local alto = 18 + card.ObjetivoInterior.FilaTitulo.Size.Y.Offset + (if meta.Visible then 20 else 0) + 4 + fila
	return alto * HudLayout.scale() <= HudLayout.cardRoom()
end
local LOOP = { llena = true, mejora = true, viaja = true } -- no son pasos: no se celebran
-- Encargos y capítulos de la guía: la orden y su cuenta, sin el paso de Bujía. Cada uno celebra lo suyo.
local function suelto(key)
	return string.match(key, "^encargo") ~= nil or string.match(key, "^cap:") ~= nil
end
local function refresh()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local key, head, text, progress, where, place, count, accion, dibujo = objective()
	ponDibujo(dibujo)
	head, text, where, place = viaMapa(root, head, text, where, place)
	local onRails = character and character:GetAttribute("OnRails")
	gui.Enabled = key ~= nil and root ~= nil and not onRails
	if not key then
		-- Sin paso de la guía: resumen del encargo más útil; tocar abre Misiones.
		cuenta = false
		barText.Text = ""
		meta.LayoutOrder, meta.TextColor3 = 1, SOFT
		hideTrail()
		kidGuide(false)
		if player:GetAttribute("GuiaNino") then
			player:SetAttribute("GuiaNino", nil) -- la guía ya no lleva la tarjeta: lo demás puede salir
		end
		lastKey = nil
		local sumHead, sumText, sumProgress, near = summary()
		card.Visible = sumHead ~= nil and not onRails and state ~= nil and not panelOpen() and not HudLayout.menuOpen()
			and not HudLayout.toastCovers()
		if sumHead then
			-- Con la meta del HUD a la vista, el encargo es una opción: una línea discreta, sin barra.
			-- Solo vuelve a destacar si hay un premio que cobrar, y mientras la primera puerta siga cerrada (josemi, 25-12:
			-- «que no se pierda el objetivo cercano»): la meta del HUD dice el taladro, pero no las capas.
			local brief = not near and state ~= nil and Tutorial.meta(state, Formulas.SHINY_MULTIPLIER) ~= nil and HudLayout.metaFits and sumProgress ~= 1
			if celebrating == 0 then
				title.Text = sumHead
				title.TextSize = if brief or (near and HudLayout.compact()) then 16 else 20
				title.TextColor3 = if brief then SOFT else GLOW
				card.Borde.Color = if brief then COLORS.ink else GLOW
			end
			meta.Text = sumText or ""
			cuenta = near == true
			meta.Visible = if near then lineaVisible() else not brief and not HudLayout.folded and not HudLayout.stacked
			if near and not cabe(0) then
				meta.Visible = false -- sin sitio encima del salto o del joystick: queda el título
			end
			detail.Text = ""
			detail.Visible = false
			bar.Visible = sumProgress ~= nil and not brief
			fill.Size = UDim2.fromScale(sumProgress or 0, 1)
			routeButton.Visible = false
			card.ObjetivoInterior.Abajo.Visible = bar.Visible and cabe(BAR_H)
		end
		return
	end
	card.Visible = root ~= nil and not onRails and not panelOpen() and not HudLayout.menuOpen()
		and not HudLayout.toastCovers() -- en compacto el aviso usa su hueco un momento
	if panelOpen() then
		gui.Enabled = false -- tampoco la flecha del borde
	end
	-- Paso de la misión cumplido (no cuenta pasar de picar a vender dentro del mismo paso).
	local stepNow, stepBefore = key:match("^paso(%d+)"), lastKey and lastKey:match("^paso(%d+)")
	local advanced = if stepNow and stepBefore then stepNow ~= stepBefore else key ~= lastKey
	if lastKey and advanced and not LOOP[key] and not LOOP[lastKey] and not suelto(key) and not suelto(lastKey) then
		celebrate(stepBefore)
	end
	if lastKey and key ~= lastKey then
		hideTrail() -- nada de flechas hacia el destino anterior
	end
	lastKey = key
	if celebrating == 0 then
		title.Text = head
		title.TextSize, title.TextColor3, card.Borde.Color = 20, GLOW, GLOW
	end
	local info = quest and quest.npcs and quest.npcs.Bujia
	local stepText = not suelto(key) and info and info.total and string.format("%d/%d", math.max(info.step or 0, 0), info.total) or nil
	-- Durante la guía, una orden y cómo se hace; nada más que leer.
	local helping = info ~= nil and info.step ~= nil and info.step > KID_STEPS and string.match(key, "^paso%d+[pvctr]$") ~= nil -- el primer robot
	local simple = info ~= nil and info.step ~= nil and (info.step <= KID_STEPS or helping) or suelto(key)
	meta.Text = if simple then text else (stepText and (stepText .. "  ·  ") or "") .. (place or "")
	meta.LayoutOrder = if simple then 3 else 1 -- en la guía, primero la orden y debajo cuánto falta
	meta.TextColor3 = if simple then Color3.new(1, 1, 1) else SOFT
	cuenta = simple and count ~= nil and (suelto(key) or info.step >= 3)
	meta.Visible = lineaVisible()
	detail.Text = text
	detail.Visible = not HudLayout.compact() and not HudLayout.folded and not simple
	bar.Visible = progress ~= nil
	fill.Size = UDim2.fromScale(progress or 0, 1)
	barText.Text = count or ""
	target = where
	siguiendo = if place == "Tu robot" and where then { model = where, alto = 4.5 } else nil
	local bujiaInfo = quest and quest.npcs and quest.npcs.Bujia
	local kid = bujiaInfo ~= nil and bujiaInfo.status == "active" and (bujiaInfo.step <= KID_STEPS or helping) and not onRails and not panelOpen()
	local capitulo = string.match(key, "^cap:") ~= nil and not onRails and not panelOpen()
	kidGuide(kid and not capitulo, head, where, place, capitulo)
	kid = kid and not capitulo
	if (player:GetAttribute("GuiaNino") == true) ~= kid then
		player:SetAttribute("GuiaNino", kid or nil) -- premios compactos mientras guía (QuestController)
	end
	if (kid or capitulo) and place == "Rocas" then
		readyDrill(character)
	end
	-- El acceso usa el viaje normal y deja la confirmación de venta o compra
	-- en el puesto. Solo aparece durante los primeros encargos de Bujía.
	shortcut = nil
	if info and info.status=="active" and simple then
		if place=="Vender" and not where then shortcut="Sell"
		elseif place=="Taller" and where and root and (where.Position-root.Position).Magnitude>20 then shortcut="Drills"
		elseif place=="Tienda de robots" then shortcut="Miners"
		elseif place=="Parcela del robot" then shortcut=if enParcela() then "Minas" else "Mine" end -- dentro de una, el viaje a «la mía» no mueve
	end
	if string.match(key, "^cap:") then shortcut=accion end -- el capítulo trae la suya
	routeButton.Visible = shortcut~=nil or (target~=nil and not routeHidden and not (siguiendo and routeOn))
	routeButton.Text = if shortcut=="Sell" then "Ir a vender" elseif shortcut=="Drills" then "Ir al taller" elseif shortcut=="Miners" then "Ver robots" elseif shortcut=="Mine" then "Ir a verlo"
		elseif shortcut=="Minas" then "Ver parcelas" elseif shortcut=="Mecas" then "Ver mecas"
		elseif routeOn then "Ocultar ruta" else "Ver ruta"
	local bottom=card.ObjetivoInterior.Abajo
	if shortcut then
		bottom.Size=UDim2.new(1,0,0,if HudLayout.profile().touch then 44 else 33)
		bar.Size=UDim2.new(1,if HudLayout.profile().touch then -120 else -112,0,BAR_H)
	else
		-- Sin botón al lado, la barra ocupa toda la tarjeta.
		local touch=HudLayout.profile().touch
		bottom.Size=UDim2.new(1,0,0,if not routeButton.Visible then BAR_H elseif touch then 44 else 30)
		bar.Size=UDim2.new(1,if not routeButton.Visible then 0 elseif touch then -120 else -112,0,BAR_H)
	end
	-- Táctil muy bajo o estrecho: si con el botón llegaría al salto o al joystick, la tarjeta entera hace de botón
	-- (la barra dice qué pasa al tocarla); y si no cabe ni la barra, se queda en la orden.
	apretada = shortcut ~= nil and not cabe(bottom.Size.Y.Offset)
	if apretada then
		routeButton.Visible = false
		local toca = "Toca: " .. string.lower(string.sub(routeButton.Text, 1, 1)) .. string.sub(routeButton.Text, 2)
		barText.Text = if count and utf8.len(count .. toca) <= 28 then count .. "  ·  " .. toca else toca
		bar.Visible = true
		bottom.Size = UDim2.new(1, 0, 0, BAR_H)
		bar.Size = UDim2.new(1, 0, 0, BAR_H)
	end
	bottom.Visible = (bar.Visible or routeButton.Visible) and cabe(bottom.Size.Y.Offset)
	if not root then
		return
	end
	if routeOn and target and target:IsDescendantOf(workspace) then
		local box, size
		if target:IsA("Model") then
			box, size = target:GetBoundingBox()
		else
			box, size = target.CFrame, target.Size
		end
		-- Por encima de la barra de vida de la roca (Height - Size.Y/2 + 1,4), no encima de ella.
		local labelTop = (target:GetAttribute("Height") or 0) - size.Y / 2 + 3
		goalAt = box.Position + Vector3.new(0, math.max(size.Y / 2 + 3, labelTop + 3), 0)
		local distance = (box.Position - root.Position).Magnitude
		if siguiendo then -- el robot anda: la flecha va sobre él fotograma a fotograma, sin anillo; de lejos, también huellas
			if conHuellas(root, box.Position) then
				trail(root, box.Position)
			else
				hideFeet()
			end
			ringFolder.Parent = nil
			gesture.Enabled = false
			arrow.Parent = workspace
			label.Enabled = distance > 20
			labelText.Text = if distance > 20 then "Tu robot · " .. math.floor(distance) .. " m" else ""
			return
		end
		local waypoint = target == routeMark -- tramo del camino: siempre huellas, nunca anillo
		local wasFar = far
		far = waypoint or (place ~= "Vender" and distance > (if target:GetAttribute("Bienvenida") then 21 elseif far then NEAR else FAR))
		local pushing = os.clock() < insist
		local drilling = player:GetAttribute("Taladrando") == true
		-- La flecha, solo si hay que ir (o si se insiste); al llegar desaparece con las huellas.
		arrow.Parent = if (far or pushing) and not drilling then workspace else nil
		label.Enabled = far
		labelText.Text = if far and not waypoint then (if place then place .. " · " else "") .. math.floor(distance) .. " m" else ""
		if far then
			ringFolder.Parent = nil
			gesture.Enabled = false
			trail(root, pie(target, box))
		else
			if wasFar then
				for _, foot in dots do
					foot[1].Transparency, foot[2].Transparency = 1, 1
				end
			end
			if drilling then
				ringFolder.Parent = nil
			else
				placeRing(target, box, size)
			end
			-- La mano: mientras no haya roto ninguna roca, o si se atasca.
			local first = info ~= nil and info.step == 1 and (info.progress or 0) == 0 and state.backpackCount == 0
			gesture.Enabled = kid and place == "Rocas" and not drilling and (first or pushing or (target:GetAttribute("Bienvenida")~=nil and info and info.step==1))
			if gesture.Enabled then
				gesture.Adornee = if target:IsA("Model") then target.PrimaryPart else target
				gesture.StudsOffsetWorldSpace = goalAt - box.Position + Vector3.new(0, 0.5, 0)
				local starter=target:GetAttribute("Bienvenida")~=nil
				gesturePlate.Visible=not starter
				gesture.Active=false
				if starter then
					quickText.Text=if device()==DEVICE.Gamepad then Controls.label(Enum.KeyCode.ButtonR2).."  Picar" else "Picar"
				end
				gestureText.Text = if device() == DEVICE.Gamepad then Controls.label(Enum.KeyCode.ButtonR2) elseif starter then "Picar" else "Mantén"
			end
		end
	else
		hideTrail()
	end
end
hideTrailSoon = function()
	if arrow then
		hideTrail()
	end
end

function GuideController.start()
	build()
	buildKid()
	remotes:WaitForChild("State").OnClientEvent:Connect(function(newState)
		state = newState
		robotPrecio = Tutorial.robotPrecio(newState, robotPrecio) or robotPrecio
	end)
	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(newState)
		quest = newState
	end)
	local function escuchaRobots(child)
		if child.Name == "RobotState" and child:IsA("RemoteEvent") then
			child.OnClientEvent:Connect(function(packet)
				if type(packet) ~= "table" or type(packet.places) ~= "table" then
					return
				end
				robotZona = false
				for _, place in packet.places do
					if (tonumber(place.robots) or 0) > 0 then
						robotZona = place.zone
						break
					end
				end
			end)
		end
	end
	for _, child in remotes:GetChildren() do
		escuchaRobots(child)
	end
	remotes.ChildAdded:Connect(escuchaRobots)
	local elapsed = REFRESH
	RunService.RenderStepped:Connect(function(dt)
		-- La flecha gira y bota cada fotograma; el objetivo se calcula cada REFRESH segundos.
		if goalAt and siguiendo and siguiendo.model.Parent then
			goalAt = siguiendo.model:GetPivot().Position + Vector3.new(0, siguiendo.alto, 0)
		end
		if goalAt then
			local t = os.clock()
			local still=Ui.reducedMotion()
			local camera=workspace.CurrentCamera
			local dist=(camera.CFrame.Position-goalAt).Magnitude
			local scale=math.clamp(dist/23,.27,.93)
			if math.abs(scale-arrow:GetScale())>.05 then arrow:ScaleTo(scale) end
			local bob=if still then 0 else (1-math.cos(t*3))*.221
			local at=goalAt+Vector3.new(0,bob+.66,0)
			local fwd=Vector3.new(camera.CFrame.Position.X,at.Y,camera.CFrame.Position.Z)-at
			if fwd.Magnitude>.01 then arrow:PivotTo(CFrame.lookAt(at,at+fwd)) end
			pointEdge(goalAt)
			if ringFolder.Parent then
				local glow = if still then 0.15 else 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 4))
				for _, part in ringParts do
					part.Transparency = glow
				end
			end
			if gesture.Enabled then -- aprieta, mantiene y suelta
				gestureScale.Scale = if still or t % 1.6 > 1.1 then 1 else 0.78
			end
		end
		local prompt=gesture.Enabled and target and target.Parent and target:GetAttribute("Bienvenida")~=nil and not player:GetAttribute("Taladrando") and not panelOpen() and not HudLayout.menuOpen()
		if prompt then
			local cam=workspace.CurrentCamera
			local pt,seen=cam:WorldToScreenPoint(target.Position+Vector3.new(0,1.39,0))
			local area=gui.AbsoluteSize
			local narrow=area.X<560 or area.Y<300
			local width=if narrow then 126 else (if device()==DEVICE.Gamepad then 164 else 138)
			local height=if HudLayout.profile().touch then 46 elseif narrow then 36 else 44
			local half=width*.5+10
			local x=math.clamp(pt.X,half,math.max(half,area.X-half))
			-- Todo el ribete queda fuera de recursos, tarjeta y botón de salto.
			local minTop=math.ceil(60*HudLayout.scale())+10
			local maxBottom=area.Y-13
			local top=math.clamp(pt.Y-height-16,minTop,math.max(minTop,maxBottom-height))
			local covered=card.Visible and top<card.AbsolutePosition.Y+card.AbsoluteSize.Y+10 and x+half>card.AbsolutePosition.X
			if covered then
				local leftSide=card.AbsolutePosition.X-half-5
				local under=card.AbsolutePosition.Y+card.AbsoluteSize.Y+12
				if leftSide>=half and math.abs(leftSide-pt.X)<width then
					x=leftSide
				elseif under+height<maxBottom then
					top=under
				end
			end
			if area.Y<245 and math.abs(x-area.X/2)<half+32 and top+height>area.Y-70 then
				x=math.max(half,area.X/2-half-34)
			end
			-- Bujía hablando ahí mismo: el botón pasa encima o debajo de su caja, lo que quede más cerca.
			local talk=require(script.Parent.BujiaDialogue).area()
			if talk then
				local origin=gui.AbsolutePosition
				local up=talk.Min.Y-origin.Y-height-12
				local down=talk.Max.Y-origin.Y+14
				if x+half>talk.Min.X-origin.X and x-half<talk.Max.X-origin.X and top>up and top<down then
					local canUp,canDown=up>=minTop,down+height<=maxBottom
					if canUp and (not canDown or top-up<=down-top) then top=up elseif canDown then top=down end
				end
			end
			-- Y nunca encima de la barra de herramientas (de pie es una columna a la izquierda).
			local bar=player.PlayerGui:FindFirstChild("DrillverseHotbar")
			local belt=bar and bar.Enabled and bar:FindFirstChild("Herramientas")
			if belt and belt.Visible then
				local origin=gui.AbsolutePosition
				local left,up=belt.AbsolutePosition.X-origin.X,belt.AbsolutePosition.Y-origin.Y
				local low=up+belt.AbsoluteSize.Y
				if x+half>left and x-half<left+belt.AbsoluteSize.X and top+height>up and top<low then
					if area.Y>area.X then
						if low+8+height<=maxBottom then top=low+8 end
					elseif up-8-height>=minTop then
						top=up-8-height
					end
				end
			end
			quick.Size=UDim2.fromOffset(width,height)
			quick.Position=UDim2.fromOffset(math.round(x),math.round(top+height))
			quick.Visible=seen and cam.CFrame.Position.Y>-70 and top+height<=maxBottom
		else
			quick.Visible=false
		end
		elapsed += dt
		if elapsed >= REFRESH then
			elapsed = 0
			refresh()
		end
	end)
end

return GuideController
