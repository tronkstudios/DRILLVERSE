-- Qué se señala con el ratón o con el dedo (solo cliente). Una sola regla: manda lo primero que se ve bajo el
-- cursor.
--   · Es una roca: se pica esa, y ninguna otra.
--   · Es un robot, una geoda, un puesto, un personaje o una ventana: la pulsación es suya y no se pica nada.
--   · Es el suelo, una pared o el aire: tampoco. Un fallo de puntería nunca elige otra roca por su cuenta.
-- El mando no señala: pica la roca que ya lleva el contorno (DrillController).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controls = require(script.Parent.Controles)
local RockWearController = require(script.Parent.RockWearController)
local MineralEsculpido = require(ReplicatedStorage:WaitForChild("Shared").MineralEsculpido)

local player = Players.LocalPlayer

local DrillPuntero = {}

local FAR = 250 -- studs que llega el rayo
local NEAR_ROCKS = 60 -- studs del personaje: a una roca más lejana no se va solo
local THROUGH = 14 -- cosas invisibles o de adorno que se atraviesan como mucho
local FINGER, FINGER_MAX = 20, 1.2 -- px y studs de margen alrededor de la roca al tocar: el dedo tapa lo que toca
local TAPER = 0.45 -- arriba, una roca es así de más estrecha que abajo
local GAPS = { 10, 22 } -- px a cada lado en los que se busca la figura desde uno de sus huecos
local WEAK_DEPTH = 0.6 -- studs que puede quedar hundido el punto débil en la figura
local STAND = 7 -- studs hasta el botón «E» que se ve: lo que hay a esa distancia es su puesto
local PANEL_WIDTH, PANEL_HEIGHT = 90, 30 -- px: un cartel más pequeño no tapa el mundo

local prompts: { [ProximityPrompt]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- los que se ven ahora

local function rockOf(part: Instance): BasePart?
	local node: Instance? = part
	while node and node ~= workspace do
		if node:HasTag("Rock") then
			return node :: BasePart
		end
		node = node.Parent
	end
	return nil
end

-- La figura esculpida (Shared/MineralEsculpido) que se está viendo en el sitio de una roca, o nil.
local function figureOf(rock: BasePart): Model?
	local look = RockWearController.visual(rock)
	return if look ~= rock and look:GetAttribute("Esculpida") then look :: Model else nil
end

-- El lote de robots decide cuándo un toque es de un robot (y cuándo se cruza sin más mientras se pica).
local function robotModule(): any
	return script.Parent:FindFirstChild("RobotToque")
end

-- Lo que no tapa: los demás jugadores y, si ya ha contestado RobotToque, los robots.
local function passing(part: Instance): Instance?
	local miners = workspace:FindFirstChild("Miners")
	local node: Instance? = part
	while node and node ~= workspace do
		if (miners and node.Parent == miners and robotModule()) or (node:IsA("Model") and Players:GetPlayerFromCharacter(node)) then
			return node
		end
		node = node.Parent
	end
	return nil
end

-- Lo que se toca por sí mismo: una geoda, un robot, un personaje, algo con ClickDetector o un puesto con su botón a
-- la vista. De una pieza invisible solo cuenta la geoda, que se toca por su pieza Body.
local function ownerOf(part: BasePart, at: Vector3): Instance?
	local miners = workspace:FindFirstChild("Miners")
	local seen = part.Transparency < 0.9
	local node: Instance? = part
	while node and node ~= workspace do
		if node:HasTag("GachaMachine") or (seen and (node:FindFirstChildOfClass("ClickDetector")
			or node:FindFirstChildOfClass("Humanoid") or (miners and node.Parent == miners))) then
			return node
		end
		node = node.Parent
	end
	for prompt in if seen then prompts else {} do
		local base = prompt.Parent
		if prompt.Enabled and base and base:IsA("BasePart") and (base.Position - at).Magnitude <= STAND + base.Size.Magnitude / 2 then
			return base
		end
	end
	return nil
end

-- Lo que lleva puesto encima una roca con figura (punto débil, hielo, dinamita, agujas de una veta), si el rayo le da.
local function wornBy(ray: any, rock: BasePart): RaycastResult?
	local list = {}
	for _, part in rock:GetChildren() do
		if part.Name == "Veta" or part:IsA("BasePart") and part.LocalTransparencyModifier < 1 then
			table.insert(list, part)
		end
	end
	if #list == 0 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	return workspace:Raycast(ray.Origin, ray.Direction * FAR, params)
end

-- Lo primero que se ve bajo el rayo: pieza, punto y distancia. Lo invisible, el adorno que no choca (hierba, hojas,
-- agua, luces) y lo que ya se ha roto de una roca no tapan. keep = la roca que se estaba picando: esa cuenta entera,
-- para que al bajar no se escape de debajo del cursor. De una roca con figura esculpida aquí solo cuenta lo que lleva
-- puesto encima: sus piezas del servidor no se ven, y la figura la mira carved().
local function look(ray: any, keep: BasePart?): (BasePart?, Vector3, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	if player.Character then
		table.insert(skip, player.Character)
	end
	local worn: BasePart?, wornAt, wornDepth = nil, Vector3.zero, FAR
	for _ = 1, THROUGH do
		params.FilterDescendantsInstances = skip
		local result = workspace:Raycast(ray.Origin, ray.Direction * FAR, params)
		if not result then
			break
		end
		local hit = result.Instance :: BasePart
		local rock = rockOf(hit)
		if rock and rock ~= keep and figureOf(rock) then
			local on = wornBy(ray, rock)
			local far = if on then (on.Position - ray.Origin).Magnitude else FAR
			if on and far < wornDepth then
				worn, wornAt, wornDepth = on.Instance :: BasePart, on.Position, far
			end
			table.insert(skip, rock) -- con todo lo que cuelga de ella
			continue
		end
		local other = if rock then nil else passing(hit)
		local shown
		if rock then
			shown = rock == keep or result.Position.Y <= RockWearController.topY(rock) + 0.3
		else
			shown = not other and ((hit.CanCollide and hit.Transparency < 0.9) or ownerOf(hit, result.Position) ~= nil)
		end
		if shown then
			local depth = (result.Position - ray.Origin).Magnitude
			if depth < wornDepth then
				return hit, result.Position, depth
			end
			break
		end
		table.insert(skip, other or hit)
	end
	return worn, wornAt, wornDepth
end

------------------------------------------------------------------ FIGURAS ESCULPIDAS
-- De cerca, lo que se ve de una roca es su figura, en la etapa que ya esté esculpida. Manda su contorno de verdad, no las
-- piezas del servidor ni un cilindro alrededor.
type Figure = { rock: BasePart, model: Model, enter: number }

-- Las figuras a las que el rayo les pasa por la caja, con `margin` px (y FINGER_MAX studs como mucho) de margen.
local function figures(ray: any, perPixel: number, margin: number): { Figure }
	local list = {}
	for _, rock in CollectionService:GetTagged("Rock") do
		local model = if rock:IsA("BasePart") then figureOf(rock) else nil
		if model then
			local pad = math.min(margin * perPixel * (rock.Position - ray.Origin).Magnitude, FINGER_MAX)
			local enter = MineralEsculpido.cruza(model, ray.Origin, ray.Direction, pad)
			if enter then
				table.insert(list, { rock = rock, model = model, enter = enter })
			end
		end
	end
	return list
end

-- La primera de esas figuras que toca el rayo antes de `limit` y a qué distancia.
local function carved(ray: any, list: { Figure }, limit: number): (BasePart?, number)
	local best, bestAt = nil, limit
	for _, figure in list do
		local at = if figure.enter < bestAt + FINGER_MAX then MineralEsculpido.rayo(figure.model, ray.Origin, ray.Direction) else nil
		if at and at < bestAt then
			best, bestAt = figure.rock, at
		end
	end
	return best, bestAt
end

-- El hueco entre dos puntas de una figura también es ella: se la encuentra a los dos lados, o por arriba y por abajo.
local function gapOf(x: number, y: number, list: { Figure }, limit: number): BasePart?
	local camera = workspace.CurrentCamera
	for _, figure in list do
		local function side(dx: number, dy: number): boolean
			for _, px in GAPS do
				local ray = camera:ScreenPointToRay(x + dx * px, y + dy * px)
				if MineralEsculpido.rayo(figure.model, ray.Origin, ray.Direction) then
					return true
				end
			end
			return false
		end
		if figure.enter < limit and (side(-1, 0) and side(1, 0) or side(0, -1) and side(0, 1)) then
			return figure.rock
		end
	end
	return nil
end

-- Dedo: la figura que se vea más cerca de lo que tapa la yema, primero a medio margen y luego a margen entero.
-- Devuelve también lo lejos que está (0 a 1 del margen).
local function besideFinger(x: number, y: number, list: { Figure }, perPixel: number, keep: BasePart?): (BasePart?, Vector3, number)
	local camera = workspace.CurrentCamera
	for _, part in if #list > 0 then { 0.5, 1 } else {} do
		local best, bestAt, point = nil, math.huge, Vector3.zero
		for k = 0, 7 do
			local ray = camera:ScreenPointToRay(x + math.cos(k * math.pi / 4) * FINGER * part, y + math.sin(k * math.pi / 4) * FINGER * part)
			local rock, at = carved(ray, list, bestAt)
			if rock and FINGER * part * perPixel * at <= FINGER_MAX then
				local _, _, depth = look(ray, keep)
				if at < depth then
					best, bestAt, point = rock, at, ray.Origin + ray.Direction * at
				end
			end
		end
		if best then
			return best, point, part
		end
	end
	return nil, Vector3.zero, 1
end

------------------------------------------------------------------ LAS DEMÁS ROCAS
-- ¿Pasa el rayo por el hueco que ocupa la roca (su radio y su altura de ahora, más estrecha por arriba)? Devuelve a
-- qué distancia entra, el punto más cercano a su eje y lo descentrado que va (0 = por el medio, 1 = por el borde).
local function throughRock(ray: any, rock: BasePart, pad: number): (number?, Vector3, number)
	local spawn, radius = rock:GetAttribute("SpawnPos"), rock:GetAttribute("Radius")
	local low = if typeof(spawn) == "Vector3" then spawn.Y else rock.Position.Y - rock.Size.Y / 2
	local high = RockWearController.topY(rock)
	local wide = if type(radius) == "number" then radius else math.max(rock.Size.X, rock.Size.Z) / 2
	local d = ray.Direction
	local ox, oz = ray.Origin.X - rock.Position.X, ray.Origin.Z - rock.Position.Z
	local a = d.X * d.X + d.Z * d.Z
	local enter, leave, middle = 0, FAR, 0
	if a > 1e-6 then
		local reach = wide + pad
		local b = ox * d.X + oz * d.Z
		local inside = b * b - a * (ox * ox + oz * oz - reach * reach)
		if inside < 0 then
			return nil, Vector3.zero, 1
		end
		local half = math.sqrt(inside) / a
		middle = -b / a
		enter, leave = math.max(middle - half, 0), middle + half
	end
	if math.abs(d.Y) > 1e-6 then
		local one, two = (low - pad - ray.Origin.Y) / d.Y, (high + pad - ray.Origin.Y) / d.Y
		enter, leave = math.max(enter, math.min(one, two)), math.min(leave, math.max(one, two))
	elseif ray.Origin.Y < low - pad or ray.Origin.Y > high + pad then
		return nil, Vector3.zero, 1
	end
	if enter > leave then
		return nil, Vector3.zero, 1
	end
	local at = ray.Origin + d * math.clamp(middle, enter, leave)
	local tall = math.clamp((at.Y - low) / math.max(high - low, 0.1), 0, 1)
	local off = Vector3.new(at.X - rock.Position.X, 0, at.Z - rock.Position.Z).Magnitude / (wide * (1 - TAPER * tall) + pad)
	if off > 1 then
		return nil, Vector3.zero, 1
	end
	return enter, at, off
end

-- La roca que hay en ese punto de la pantalla (px de InputObject.Position), si se ha dado en su punto débil y dónde.
function DrillPuntero.roca(x: number, y: number, finger: boolean, keep: BasePart?): (BasePart?, boolean, Vector3?)
	local camera = workspace.CurrentCamera
	-- input.Position no cuenta la barra superior de Roblox: hay que usar ScreenPointToRay.
	local ray = camera:ScreenPointToRay(x, y)
	local perPixel = 2 * math.tan(math.rad(camera.FieldOfView) / 2) / math.max(camera.ViewportSize.Y, 1)
	local hit, at, depth = look(ray, keep)
	local rock = hit and rockOf(hit)
	local list = figures(ray, perPixel, if finger then FINGER else 0)
	local front, frontAt = carved(ray, list, depth)
	if front then
		local weak = rock == front and (hit :: BasePart).Name == "Weak" and depth - frontAt < WEAK_DEPTH
		return front, weak, ray.Origin + ray.Direction * frontAt
	end
	if rock then
		return rock, (hit :: BasePart).Name == "Weak", at -- "Weak" = gema brillante de la Cueva de Cristal
	elseif hit and ownerOf(hit, at) then
		return nil, false, nil
	end
	local gap = gapOf(x, y, list, depth)
	if gap then
		return gap, false, ray.Origin + ray.Direction * (gap.Position - ray.Origin):Dot(ray.Direction)
	end
	local best: BasePart?, bestAt: Vector3?, bestOff = nil, nil, math.huge
	if finger then
		local beside, point, off = besideFinger(x, y, list, perPixel, keep)
		if beside then
			best, bestAt, bestOff = beside, point, off
		end
	end
	-- Sin figura, el mineral sobresale de la pieza que choca: también vale su hueco, si no lo tapa nada.
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for _, other in CollectionService:GetTagged("Rock") do
		if other:IsA("BasePart") and other:IsDescendantOf(workspace) and not figureOf(other) and (not root or (other.Position - (root :: BasePart).Position).Magnitude <= NEAR_ROCKS) then
			local pad = if finger then math.min(FINGER * perPixel * (other.Position - ray.Origin).Magnitude, FINGER_MAX) else 0
			local enter, point, off = throughRock(ray, other, pad)
			if enter and enter < depth and off < bestOff then
				best, bestAt, bestOff = other, point, off
			end
		end
	end
	return best, false, bestAt
end

-- Un panel opaco que no recoge el clic (los que sí lo recogen ni llegan aquí: `processed`).
local function overPanel(x: number, y: number): boolean
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local view = workspace.CurrentCamera.ViewportSize
	for _, object in if gui then gui:GetGuiObjectsAtPosition(x, y) else {} do
		local size = object.AbsoluteSize
		if object:IsA("Frame") and object.BackgroundTransparency < 0.5 and size.X >= PANEL_WIDTH and size.Y >= PANEL_HEIGHT
			and not (size.X > view.X * 0.9 and size.Y > view.Y * 0.8) then
			-- Ni las marcas que flotan en el mundo (BillboardGui) ni las etiquetas de lo recogido son una ventana.
			local layer = object:FindFirstAncestorWhichIsA("LayerCollector")
			if layer and layer:IsA("ScreenGui") and layer.Name ~= "DrillverseRecompensas" and Controls.visible(object) then
				return true
			end
		end
	end
	return false
end

-- ¿Es de otra cosa esta pulsación de ratón o dedo? Entonces no gira la broca ni se pica nada.
function DrillPuntero.ajeno(input: InputObject): boolean
	local x, y = input.Position.X, input.Position.Y
	if overPanel(x, y) then
		return true
	end
	local robots = robotModule()
	if robots and require(robots).bajo(input.Position) then
		return true
	end
	local ray = workspace.CurrentCamera:ScreenPointToRay(x, y)
	local hit, at, depth = look(ray)
	return hit ~= nil and not rockOf(hit) and ownerOf(hit, at) ~= nil and carved(ray, figures(ray, 0, 0), depth) == nil
end

function DrillPuntero.start()
	ProximityPromptService.PromptShown:Connect(function(prompt)
		prompts[prompt] = true
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		prompts[prompt] = nil
	end)
end

return DrillPuntero
