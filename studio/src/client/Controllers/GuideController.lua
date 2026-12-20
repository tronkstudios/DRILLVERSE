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
local HudLayout = require(script.Parent.HudLayout)
local Quests = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Quests"))
local Mapas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Mapas"))
local Parcelas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Parcelas"))
local Zonas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Zonas"))
local SoundController = require(script.Parent.SoundController)
local NumberFormat = require(ReplicatedStorage:WaitForChild("Shared").NumberFormat)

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

local GuideController = {}
GuideController.extra = nil -- gancho de BujiaGuia: un paso propio en la tarjeta (ver objective)
local state, quest = nil, nil -- State (monedas, mochila, taladro) y QuestState (misiones)
local gui, card, title, detail, meta, bar, fill, routeButton
local routeHidden = false -- en compacto, al taladrar sin parar (HudLayout.folded)
local routeOn = true -- la ruta (flecha y rastro) se puede quitar sin abrir Misiones
local celebrating = 0 -- turno del «¡Encargo completado!»: cancela restauraciones viejas
local arrow, label, labelText, edgeArrow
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
local function rocks(skipStarter)
	local found = {}
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:IsA("BasePart") and rock:IsDescendantOf(workspace) and not rock:GetAttribute("OwnerId") and not (skipStarter and rock:GetAttribute("Starter")) then
			table.insert(found, rock)
		end
	end
	return found
end

-- Cómo se hace cada cosa con el control que se está usando (se mira en cada refresco, así que
-- cambia solo si el jugador pasa del ratón al mando o al dedo).
local DEVICE = {
	KeyboardAndMouse = { pick = "Mantén el clic sobre la roca", sell = "Acércate y pulsa E", shop = "Acércate y pulsa E", travel = "Acércate y pulsa E" },
	Touch = { pick = "Mantén el dedo sobre la roca", sell = "Toca el botón del puesto", shop = "Toca el botón de la tienda", travel = "Acércate y toca Viajar" },
	Gamepad = { pick = "Mantén RT ante la roca", sell = "Acércate y pulsa X", shop = "Acércate y pulsa X", travel = "Acércate y pulsa X" },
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
		return DEVICE.Gamepad
	end
	return DEVICE.KeyboardAndMouse
end

-- La guía señala la roca más cercana, sin volver siempre a una posición fija.
local function rockTarget()
	return nearest(rocks())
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
	-- Vender ya no se guía con flecha, rastro ni contorno verde hasta el puesto (encargo de
	-- Josemi, 19-12): el botón VENDER del HUD te lleva. Junto a un puesto, la tarjeta dice cómo
	-- vender; lejos, que toques VENDER. Devuelve título y detalle.
	local function selling(head)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local point = nearest(shops("Sell"))
		if root and point and (point.Position - root.Position).Magnitude <= 22 then
			return head or "¡Vende aquí!", how.sell
		end
		-- Dentro de la mina (puestos con Alcance) el botón vende sin llevarte a ningún sitio.
		if root and point and (point.Position - root.Position).Magnitude <= (point:GetAttribute("Alcance") or 0) then
			return head or "¡Toca VENDER!", "Aquí dentro vendes sin moverte"
		end
		return head or "¡Toca VENDER!", "El botón VENDER te lleva al puesto"
	end
	if info.status == "new" then
		return "hablar", "Habla con la Jefa Bujía", "Está en el campamento: te dará tu primera misión", nil, bujia(), "Jefa Bujía"
	elseif info.status == "ready" then
		return "cobrar" .. info.step, "Habla con la Jefa Bujía", "¡Encargo cumplido! Te espera tu premio", 1, bujia(), "Jefa Bujía"
	elseif info.status ~= "active" or info.step > LAST_STEP then
		if full then
			local head, text = selling("Mochila llena")
			return "llena", head, text, nil, nil, "Vender"
		end
		-- Acabada la guía, el mismo bucle siempre a la vista: vender, mejorar, ir a picar.
		if state.nextDrillPrice and state.coins >= state.nextDrillPrice then
			return "mejora", "¡Taladro nuevo!", "Ya te llega. ¡Toca TALADROS!", 1, nearest(shops("Drills")), "Taller"
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local here = root and Mapas.at(root.Position)
		if here and here.id == "hub" then
			return "viaja", "¡A picar!", if Parcelas.ON then "Sigue el camino o toca PARCELAS" else "Elige una entrada o toca MINAS", nil, nil, "Viaje"
		end
		return nil
	end
	local progress = info.goal and info.goal > 0 and math.clamp((info.progress or 0) / info.goal, 0, 1) or nil
	local key = "paso" .. info.step
	-- Paso extra de la guía de Bujía (BujiaGuia.objetivo): «¡Mochila más grande!» tras la primera
	-- venta. Devuelve el destino como clave de tienda («Drills»). Si falla, la tarjeta sigue igual.
	if GuideController.extra and not full then
		local ok, k, h, t, p, w, pl = pcall(GuideController.extra, info, state, how)
		if ok and k then
			return k, h, t, p, if type(w) == "string" then nearest(shops(w)) or nearest(shops("Drills")) else w, pl
		end
	end
	-- Una sola orden, corta y con verbo; el detalle dice cómo con el control real.
	if info.step == 1 then
		if full then
			local head, text = selling()
			return key .. "v", head, text, progress, nil, "Vender"
		end
		local done = info.progress or 0
		return key, if done == 0 then "¡Pica aquí!" else string.format("¡Sigue picando! %d/5", done), how.pick, progress, rockTarget(), "Rocas"
	elseif info.step == 2 then
		if state.backpackCount == 0 then
			return key .. "p", "¡Pica aquí!", how.pick, progress, rockTarget(), "Rocas"
		end
		local head, text = selling()
		return key, head, text, progress, nil, "Vender"
	elseif info.step == 3 then
		local price = state.nextDrillPrice
		local name = state.nextDrillName or "Taladro de mano"
		if price and state.coins < price then
			local toSell = state.backpackCount > 0 and (full or state.backpackCount * 4 >= state.backpackCapacity)
			local where = if toSell then nil else rockTarget()
			local coins = string.format("%s/%s monedas para el %s", NumberFormat(state.coins), NumberFormat(price), name)
			local head = if toSell then (selling()) else "¡Pica más rocas!"
			return key .. (if toSell then "v" else "p"), head, coins, math.clamp(state.coins / price, 0, 1), where, if toSell then "Vender" else "Rocas"
		end
		return key, "¡Compra el taladro!", how.shop, progress, nearest(shops("Drills")), "Taller"
	elseif info.step == 4 then
		if full then
			local head, text = selling()
			return key .. "v", head, text, progress, nil, "Vender"
		end
		if Parcelas.ON then
			-- Modo parcelas: el paso 4 es hacerse el primer robot (Config/Quests). Primero las monedas.
			local price = nil
			for _, miner in state.miners or {} do
				if miner.forSale and type(miner.price) == "number" and (not price or miner.price < price) then
					price = miner.price
				end
			end
			if price and state.coins < price then
				local coins = string.format("%s/%s monedas para tu robot", NumberFormat(state.coins), NumberFormat(price))
				return key .. "p", "¡Pica más rocas!", coins, math.clamp(state.coins / price, 0, 1), rockTarget(), "Rocas"
			end
			return key, "¡Hazte un robot!", "Toca el botón ROBOTS", progress, nearest(shops("Miners")), "Tienda de robots"
		end
		return key, "¡Abre el Bosque de Setas!", "Pica y cumple los 3 encargos", progress, nearest(rocks(true)), "Rocas"
	elseif info.step == 5 then
		return key, string.format("Ten 3 robots (%d/3)", info.progress or 0), "Cómpralos en la tienda de Robots", progress, nearest(shops("Miners")), "Tienda de robots"
	end
	return nil
end

-- Sin paso de la guía: la tarjeta resume el encargo más útil (cobrar, en curso o nuevo). Sin ruta.
local SUMMARY_ORDER = { ready = 1, active = 2, new = 3 }
local function summary()
	if not quest or not quest.npcs then
		return nil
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
		return "Misiones", "Toca para ver tus encargos", nil, nil
	end
	local who = bestNpc.name or bestNpc.id
	local step = best.total and string.format("%d/%d · %s", best.step, best.total, who) or who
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
		AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = BASE, BorderSizePixel = 0, Visible = false, Selectable = true,
	})
	Ui.make("UICorner", card, { CornerRadius = UDim.new(0, 12) })
	Ui.make("UIStroke", card, { Name = "Borde", Thickness = 2, Color = GLOW, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	Ui.make("UIPadding", card, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) })
	Ui.make("UIListLayout", card, { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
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
	meta = Ui.text(card, {
		Name = "Paso", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 16), TextScaled = false, TextSize = 14, Font = Enum.Font.FredokaOne,
		TextColor3 = SOFT, TextStrokeTransparency = 1, Text = "",
	})
	-- Fila del título: un dibujo con el verbo (hablar, picar, vender, comprar, zona...) y el texto.
	-- Un niño que aún no lee sabe qué hacer por el dibujo (encargo de Josemi, 19-12).
	local titleRow = Ui.make("Frame", card, {
		Name = "FilaTitulo", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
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
		compra = "shop", abre = "zone", ve = "zone", mochila = "bag", consigue = "ore", gana = "coins",
		toca = "tap", misiones = "tap", encargo = "star",
	}
	local shownVerb = nil
	local function updateVerb()
		local word = string.lower(string.match(title.Text, "^[¡%s]*([%a\128-\255]+)") or "")
		local name = VERB_ICONS[word]
		if name == shownVerb then
			return
		end
		shownVerb = name
		if verbIcon then
			verbIcon:Destroy()
			verbIcon = nil
		end
		if name then
			verbIcon = Ui.icon(titleRow, name, { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(0, 0) })
		end
		-- Sin dibujo, el texto usa todo el ancho.
		title.Position = if name then UDim2.fromOffset(36, 2) else UDim2.fromOffset(0, 0)
		title.Size = if name then UDim2.new(1, -36, 0, 0) else UDim2.fromScale(1, 0)
	end
	title:GetPropertyChangedSignal("Text"):Connect(updateVerb)
	detail = Ui.text(card, {
		Name = "Detalle", LayoutOrder = 3, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, TextScaled = false,
		TextSize = 15, TextWrapped = true, TextStrokeTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Text = "",
	})
	local bottom = Ui.make("Frame", card, { Name = "Abajo", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1 })
	bar = Ui.make("Frame", bottom, {
		Size = UDim2.new(1, -112, 0, 10), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = COLORS.ink, BorderSizePixel = 0,
	})
	Ui.make("UICorner", bar, { CornerRadius = UDim.new(1, 0) })
	fill = Ui.make("Frame", bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GLOW, BorderSizePixel = 0 })
	Ui.make("UICorner", fill, { CornerRadius = UDim.new(1, 0) })
	routeButton = Ui.make("TextButton", bottom, {
		Name = "Ruta", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(104, 30),
		BackgroundColor3 = NAV, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.FredokaOne, TextSize = 16,
		TextColor3 = Color3.new(1, 1, 1), Text = "Ocultar ruta",
	})
	Ui.make("UIStroke", routeButton, { Thickness = 2, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	Ui.candy(routeButton, 15)
	routeButton.Activated:Connect(function()
		routeOn = not routeOn
		SoundController.play("click")
		routeButton.Text = routeOn and "Ocultar ruta" or "Ver ruta"
		routeButton.BackgroundColor3 = routeOn and NAV or OK
		if not routeOn then
			hideTrailSoon()
		end
	end)
	card.Activated:Connect(function()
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
		local slim = HudLayout.stacked
		card.Size = UDim2.fromOffset(HudLayout.cardWidth(), 0)
		detail.Visible = not small and not HudLayout.folded
		meta.Visible = not HudLayout.folded and not slim
		-- Al taladrar en compacto la tarjeta se queda en título y barra (centro despejado): sin el
		-- botón de la ruta, la fila baja a 14 px y la barra ocupa todo el ancho.
		routeHidden = (small and HudLayout.folded) or slim
		bottom.Size = UDim2.new(1, 0, 0, if routeHidden then 14 elseif touch then 44 else 30)
		routeButton.Size = UDim2.fromOffset(if touch then 112 else 104, if touch then 44 else 30)
		bar.Size = UDim2.new(1, if routeHidden then 0 elseif touch then -120 else -112, 0, 10)
		if routeHidden then
			routeButton.Visible = false
		end
	end
	HudLayout.Changed:Connect(compact)
	compact()

	-- Flecha de bloques que flota, gira y bota encima del sitio, con la distancia debajo.
	arrow = Instance.new("Model")
	arrow.Name = "FlechaGuia"
	local function block(size, y, color)
		local p = Instance.new("Part")
		p.Size, p.Color, p.Material = size, color, Enum.Material.Neon
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.CFrame = CFrame.new(0, y, 0)
		p.Parent = arrow
		local edge = Instance.new("SelectionBox") -- contorno oscuro: se lee sobre cualquier fondo
		edge.Adornee, edge.Color3, edge.LineThickness, edge.SurfaceTransparency = p, COLORS.ink, 0.06, 1
		edge.Parent = p
		return p
	end
	block(Vector3.new(1.3, 2.6, 1.3), 3.3, GLOW) -- vara
	block(Vector3.new(3.6, 0.9, 3.6), 1.6, GLOW) -- punta en escalones, hacia abajo
	block(Vector3.new(2.4, 0.9, 2.4), 0.7, GLOW)
	block(Vector3.new(1.2, 0.8, 1.2), -0.15, RGB(255, 245, 200))
	arrow.PrimaryPart = arrow:GetChildren()[1]
	arrow.WorldPivot = CFrame.new()
	label = Instance.new("BillboardGui")
	label.Name = "DistanciaGuia"
	label.AlwaysOnTop = true
	label.Size = UDim2.fromOffset(110, 30)
	label.StudsOffset = Vector3.new(0, -1.6, 0)
	label.Adornee = arrow.PrimaryPart
	label.Parent = player.PlayerGui -- dentro de un ScreenGui no se ve
	labelText = Ui.text(label, { Size = UDim2.fromScale(1, 1), Text = "", TextXAlignment = Enum.TextXAlignment.Center })

	-- Flecha en el borde de la pantalla cuando el sitio no se ve.
	-- Dibujo «arrow» del pack (apunta a la derecha, como el «➤» de antes): se gira hacia el sitio.
	edgeArrow = Ui.icon(gui, "arrow", { Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
	edgeArrow.Name = "FlechaBorde"

	-- Rastro de flechitas (">") en el suelo, del jugador al sitio.
	local folder = Instance.new("Folder")
	folder.Name = "RastroGuia"
	folder.Parent = workspace
	for i = 1, DOTS do
		local chevron = {}
		for side = -1, 1, 2 do
			local bar = Instance.new("Part")
			bar.Name = "Flechita"
			bar.Size = Vector3.new(0.35, 0.12, 1.3)
			bar.Material = Enum.Material.Neon
			bar.Color = GLOW
			bar.Anchored, bar.CanCollide, bar.CanTouch, bar.CanQuery, bar.CastShadow = true, false, false, false, false
			bar.Transparency = 1
			bar:SetAttribute("Side", side)
			bar.Parent = folder
			table.insert(chevron, bar)
		end
		dots[i] = chevron
	end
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
	highlight.FillTransparency = 0.8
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
local function kidGuide(active, head, where, place)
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
	if active and where and where:IsDescendantOf(workspace) then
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

local function hideTrail()
	arrow.Parent = nil
	label.Enabled = false
	edgeArrow.Visible = false
	goalAt = nil
	for _, chevron in dots do
		for _, bar in chevron do
			bar.Transparency = 1
		end
	end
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
	params.FilterDescendantsInstances = { player.Character, workspace:FindFirstChild("RastroGuia"), arrow }
	local t = os.clock()
	for i, chevron in dots do
		local hit, direction
		local at, dir = along(root, goal, 4 + (i - 1) * DOT_GAP)
		if at and (Vector3.new(goal.X, 0, goal.Z) - at).Magnitude > 3 then
			direction = dir
			hit = workspace:Raycast(Vector3.new(at.X, root.Position.Y + 8, at.Z), Vector3.new(0, -30, 0), params)
		end
		-- Una onda que avanza hacia el sitio: se ve hacia dónde ir.
		local glow = 0.15 + 0.6 * (0.5 + 0.5 * math.sin(i * 0.9 - t * 6))
		for _, bar in chevron do
			if hit then
				local side = bar:GetAttribute("Side")
				local tip = CFrame.lookAt(hit.Position + Vector3.new(0, 0.1, 0), hit.Position + Vector3.new(0, 0.1, 0) + direction)
				bar.CFrame = tip * CFrame.Angles(0, side * math.rad(40), 0) * CFrame.new(0, 0, 0.6)
				bar.Transparency = glow
			else
				bar.Transparency = 1
			end
		end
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
local SHOPS = { Taller = "¡Toca TALADROS!", ["Tienda de robots"] = "¡Toca ROBOTS!", ["Jefa Bujía"] = "Vuelve al campamento" }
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
table.insert(ROUTE, Vector3.new(-112, 8, -350))
local routeMark: BasePart? = nil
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
	(routeMark :: BasePart).Position = ROUTE[best]
	return routeMark
end

local function viaMapa(root, head, text, where, place)
	local here = root and Mapas.at(root.Position)
	if Parcelas.ON and root and place == "Rocas" then
		local step = routeTo(root)
		if step then
			return "¡A tu parcela!", "Sigue la flecha", step, "Rocas"
		end
	end
	if not here then
		-- Modo parcelas: la zona de farmeo no es un mapa de Config/Mapas. Las tiendas están en el hub,
		-- lejos: mejor el botón que una flecha al otro lado del mundo.
		if Mapas.byId(1) == nil and SHOPS[place] then
			return head, SHOPS[place], nil, place
		end
		return head, text, where, place
	end
	if here.id == "hub" and place == "Rocas" then
		local first = Mapas.byId(1) -- en modo parcelas no hay mapa 1: la puerta lleva a la parcela 1
		return if first then "¡Viaja a " .. first.name .. "!" else "¡A picar!", device().travel, door(1), "Viaje"
	elseif Parcelas.ON and SHOPS[place] and where == nil then
		return head, SHOPS[place], nil, place
	elseif here.id ~= "hub" and SHOPS[place] then
		return head, SHOPS[place], door("hub"), place
	end
	return head, text, where, place
end

local function panelOpen()
	if player:GetAttribute("OpenPanel") then
		return true
	end
	for _, panel in CollectionService:GetTagged("PanelGrande") do
		if panel.Visible and panel:IsDescendantOf(player.PlayerGui) then
			return true
		end
	end
	return false
end

local LOOP = { llena = true, mejora = true, viaja = true } -- no son pasos: no se celebran
local function refresh()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local key, head, text, progress, where, place = objective()
	head, text, where, place = viaMapa(root, head, text, where, place)
	local onRails = character and character:GetAttribute("OnRails")
	gui.Enabled = key ~= nil and root ~= nil and not onRails
	if not key then
		-- Sin paso de la guía: resumen del encargo más útil; tocar abre Misiones.
		hideTrail()
		kidGuide(false)
		lastKey = nil
		local sumHead, sumText, sumProgress = summary()
		card.Visible = sumHead ~= nil and not onRails and state ~= nil and not panelOpen() and not HudLayout.menuOpen()
			and not HudLayout.toastCovers()
		if sumHead then
			if celebrating == 0 then
				title.Text = sumHead
			end
			meta.Text = sumText or ""
			detail.Text = ""
			detail.Visible = false
			bar.Visible = sumProgress ~= nil
			fill.Size = UDim2.fromScale(sumProgress or 0, 1)
			routeButton.Visible = false
			card.Abajo.Visible = bar.Visible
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
	if lastKey and advanced and not LOOP[key] and not LOOP[lastKey] then
		celebrate(stepBefore)
	end
	if lastKey and key ~= lastKey then
		hideTrail() -- nada de flechas hacia el destino anterior
	end
	lastKey = key
	if celebrating == 0 then
		title.Text = head
	end
	local info = quest and quest.npcs and quest.npcs.Bujia
	local stepText = info and info.total and string.format("%d/%d", math.max(info.step or 0, 0), info.total) or nil
	meta.Text = if info and info.step and info.step <= 3 then text else (stepText and (stepText .. "  ·  ") or "") .. (place or "")
	detail.Text = text
	detail.Visible = not HudLayout.compact() and not HudLayout.folded and not (info and info.step and info.step <= 3)
	bar.Visible = progress ~= nil
	fill.Size = UDim2.fromScale(progress or 0, 1)
	target = where
	local bujiaInfo = quest and quest.npcs and quest.npcs.Bujia
	local kid = bujiaInfo ~= nil and bujiaInfo.status == "active" and bujiaInfo.step <= KID_STEPS and not onRails and not panelOpen()
	kidGuide(kid, head, where, place)
	if (player:GetAttribute("GuiaNino") == true) ~= kid then
		player:SetAttribute("GuiaNino", kid or nil) -- premios compactos mientras guía (QuestController)
	end
	if kid and place == "Rocas" then
		readyDrill(character)
	end
	routeButton.Visible = target ~= nil and not routeHidden
	card.Abajo.Visible = bar.Visible or routeButton.Visible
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
		arrow.Parent = workspace
		label.Enabled = true
		local distance = (box.Position - root.Position).Magnitude
		labelText.Text = distance > 12 and (math.floor(distance) .. " m") or ""
		trail(root, box.Position)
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
	end)
	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(newState)
		quest = newState
	end)
	local elapsed = REFRESH
	RunService.RenderStepped:Connect(function(dt)
		-- La flecha gira y bota cada fotograma; el objetivo se calcula cada REFRESH segundos.
		if goalAt then
			local t = os.clock()
			arrow:PivotTo(CFrame.new(goalAt + Vector3.new(0, math.abs(math.sin(t * 3)) * 1.6, 0)) * CFrame.Angles(0, t * 1.8, 0))
			pointEdge(goalAt)
		end
		elapsed += dt
		if elapsed >= REFRESH then
			elapsed = 0
			refresh()
		end
	end)
end

return GuideController
