-- Guía de los primeros minutos: un objetivo claro arriba de la pantalla, una flecha sobre el
-- sitio al que hay que ir y un rastro de luces en el suelo hasta allí. Sigue la cadena de la
-- Jefa Bujía (MissionService: misiones de "Bujia") sin cambiarla:
--   hablar con ella → romper 5 rocas → cobrar (primer robot) → vender → comprar el Taladro de
--   mano → abrir el Bosque de Setas → tener 3 robots. Después se esconde.
-- Al cumplir cada paso: tarjeta en verde, sonido y aviso corto.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)
local SoundController = require(script.Parent.SoundController)
local NumberFormat = require(ReplicatedStorage:WaitForChild("Shared").NumberFormat)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local COLORS = Ui.COLORS
local RGB = Color3.fromRGB
local GLOW = RGB(255, 214, 90)
local DONE = RGB(120, 255, 140)

local LAST_STEP = 5 -- después de "Ten 3 robots" ya se juega solo
local DOTS = 14 -- luces del rastro
local DOT_GAP = 5 -- studs entre luces
local REFRESH = 0.25 -- s entre cálculos del objetivo

local GuideController = {}
local state, quest = nil, nil -- State (monedas, mochila, taladro) y QuestState (misiones)
local gui, card, title, detail, bar, fill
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
		local distance = (at - root.Position).Magnitude
		if distance < bestDistance then
			best, bestDistance = item, distance
		end
	end
	return best
end

local function shops(key)
	local found = {}
	local map = workspace:FindFirstChild("Map")
	for _, item in map and map:GetDescendants() or {} do
		if item:IsA("BasePart") and item:GetAttribute("Shop") == key then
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

------------------------------------------------------------------ OBJETIVO ACTUAL
-- Devuelve clave (cambia al cumplir el paso), título, detalle, progreso 0-1 o nil y a dónde ir.
local function objective()
	local info = quest and quest.npcs and quest.npcs.Bujia
	if not info or not state then
		return nil
	end
	local full = state.backpackCount >= state.backpackCapacity
	local sell = function()
		return nearest(shops("Sell"))
	end
	if info.status == "new" then
		return "hablar", "Habla con la Jefa Bujía", "Está en la plaza: te dará tu primera misión", nil, bujia()
	elseif info.status == "ready" then
		return "cobrar" .. info.step, "¡Misión cumplida!", "Vuelve con la Jefa Bujía a por tu premio", 1, bujia()
	elseif info.status ~= "active" or info.step > LAST_STEP then
		return nil
	end
	local progress = info.goal and info.goal > 0 and math.clamp((info.progress or 0) / info.goal, 0, 1) or nil
	local key = "paso" .. info.step
	if info.step == 1 then
		if full then
			return key, "Mochila llena", "Vende en un puesto de VENDER y sigue rompiendo", progress, sell()
		end
		return key, string.format("Rompe 5 rocas (%d/5)", info.progress or 0), "Mantén pulsado junto a una roca para taladrar", progress, nearest(rocks())
	elseif info.step == 2 then
		if state.backpackCount == 0 then
			return key, "Llena la mochila", "Rompe rocas y luego véndelas en el puesto", progress, nearest(rocks())
		end
		return key, "Vende tus minerales", "Ve al puesto de VENDER (" .. NumberFormat(info.progress or 0) .. "/" .. NumberFormat(info.goal or 0) .. " monedas)", progress, sell()
	elseif info.step == 3 then
		local price = state.nextDrillPrice
		local name = state.nextDrillName or "Taladro de mano"
		if price and state.coins < price then
			local where = if state.backpackCount > 0 and (full or state.backpackCount * 4 >= state.backpackCapacity) then sell() else nearest(rocks())
			return key, "Junta " .. NumberFormat(price) .. " monedas", string.format("Para el %s: rompe rocas y vende (%s/%s)", name, NumberFormat(state.coins), NumberFormat(price)), math.clamp(state.coins / price, 0, 1), where
		end
		return key, "Compra el " .. name, "En la tienda de Taladros de la plaza", progress, nearest(shops("Drills"))
	elseif info.step == 4 then
		return key, "Abre el Bosque de Setas", "Cumple los 3 encargos de la Pradera (panel de la derecha)", progress, if full then sell() else nearest(rocks(true))
	elseif info.step == 5 then
		return key, string.format("Ten 3 robots (%d/3)", info.progress or 0), "Cómpralos en la tienda de Robots de la plaza", progress, nearest(shops("Miners"))
	end
	return nil
end

------------------------------------------------------------------ PANTALLA
local function build()
	gui = Ui.make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "Guia", ResetOnSpawn = false, Enabled = false, DisplayOrder = 3 })
	card = Ui.frame(gui, {
		Size = UDim2.fromOffset(380, 70), Position = UDim2.new(0.5, 0, 0, 112), AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = COLORS.panel,
	})
	local stroke = card:FindFirstChildOfClass("UIStroke") -- el borde que pone Ui.frame, en dorado
	stroke.Name = "Borde"
	stroke.Color = GLOW
	title = Ui.text(card, { Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 4), TextColor3 = GLOW, Text = "" })
	detail = Ui.text(card, { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 31), Text = "" })
	bar = Ui.frame(card, { Size = UDim2.new(1, -20, 0, 8), Position = UDim2.new(0, 10, 1, -14), BackgroundColor3 = COLORS.ink })
	fill = Ui.frame(bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GLOW })
	Ui.scaled(card)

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
	edgeArrow = Ui.text(gui, {
		Name = "FlechaBorde", Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false,
		Text = "➤", TextColor3 = GLOW, TextXAlignment = Enum.TextXAlignment.Center,
	})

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

local function celebrate()
	SoundController.play("buy", nil, 1.25)
	card.Borde.Color = DONE
	title.TextColor3 = DONE
	local grow = TweenService:Create(card, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, true), { Size = UDim2.fromOffset(410, 76) })
	grow:Play()
	task.delay(1.2, function()
		card.Borde.Color = GLOW
		title.TextColor3 = GLOW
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

local function refresh()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local key, head, text, progress, where = objective()
	if not key or not root or (character and character:GetAttribute("OnRails")) then
		gui.Enabled = false
		hideTrail()
		lastKey = key or lastKey
		return
	end
	if lastKey and key ~= lastKey then
		celebrate()
	end
	lastKey = key
	gui.Enabled = true
	title.Text = head
	detail.Text = text
	bar.Visible = progress ~= nil
	fill.Size = UDim2.fromScale(progress or 0, 1)
	target = where
	if target and target:IsDescendantOf(workspace) then
		local box, size
		if target:IsA("Model") then
			box, size = target:GetBoundingBox()
		else
			box, size = target.CFrame, target.Size
		end
		goalAt = box.Position + Vector3.new(0, size.Y / 2 + 3, 0)
		arrow.Parent = workspace
		label.Enabled = true
		local distance = (box.Position - root.Position).Magnitude
		labelText.Text = distance > 12 and (math.floor(distance) .. " m") or ""
		trail(root, box.Position)
	else
		hideTrail()
	end
end

-- ¿Hay alguna ventana grande abierta? (tienda, robots, mochila, misiones…)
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

function GuideController.start()
	build()
	remotes:WaitForChild("State").OnClientEvent:Connect(function(newState)
		state = newState
	end)
	remotes:WaitForChild("QuestState").OnClientEvent:Connect(function(newState)
		quest = newState
	end)
	local elapsed = REFRESH
	RunService.RenderStepped:Connect(function(dt)
		card.Visible = not panelOpen()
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
