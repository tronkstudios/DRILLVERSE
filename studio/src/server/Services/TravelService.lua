-- Viajes rápidos del HUD (encargo de Josemi, 19-12-2026): TALADROS, VENDER y MINAS llevan al
-- jugador al sitio de verdad y allí usa el mostrador como siempre, en vez de comprar o vender
-- desde un menú en cualquier parte.
--   * TALADROS: delante de la tienda de taladros de la plaza. Si ya está al lado, la abre.
--   * VENDER: delante del puesto de la zona donde está; en el campamento, Don Bellota; si no, el más
--     cercano que tenga abierto. Dentro de la mina vende sin moverse (puestos con Alcance). También vacía. Si ya está al lado, vende ahí
--     mismo con la venta de siempre (GameService.sell, una sola vez: sin doble cobro). La guía ya
--     no pinta flecha, rastro ni contorno verde hasta el puesto: basta con tocar VENDER.
--   * MINAS: a la zona elegida (la última en la que estuvo, por defecto), junto a su entrada. Las cuatro
--     primeras y el Bosque Salvaje son mapas aparte (Config/Mapas): se llega a su pieza «Llegada».
--   * Hub y Salvaje: las puertas de viaje (BosqueService).
--   * CAJA (kind "Caja"): delante de la puerta más cercana de tu Caja Fuerte; si ya estás al lado, se abre.
-- El servidor decide todo: jugador vivo y a pie, destino que existe y que ya tiene abierto,
-- y un viaje cada COOLDOWN segundos. No toca la economía ni el tutorial: sus pasos dependen de
-- lo que el jugador hace (romper, vender, comprar), no de dónde está.
-- Remoto: Remotes.Viajar (RemoteFunction) -> (ok, texto?).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local Mapas = require(Shared.Config.Mapas)
local Parcelas = require(Shared.Config.Parcelas)

local TravelService = {}

TravelService.COOLDOWN = 2.5 -- segundos entre viajes de un mismo jugador
TravelService.NEAR = 22 -- a menos de esto del mostrador no hace falta viajar
TravelService.STAND = 6 -- studs delante del borde del mostrador donde aparece el jugador
TravelService.COVER = 0.35 -- segundos para que el cartel tape la pantalla antes de cambiar de mapa
TravelService.HALF = 70 -- media anchura de una zona (MapBuilder.HALF)
TravelService.KINDS = { Drills = true, Sell = true, Mine = true, Caja = true, Hub = true, Salvaje = true }

-- Bandas de las tres regiones a lo largo del mapa (las mismas que MapService.rescueCFrame).
local REGION_Z = { -720, -1500 }

------------------------------------------------------------------ REGLAS (sin Roblox: se prueban)
function TravelService.regionOf(position: Vector3): number
	if position.Z > REGION_Z[1] then
		return 1
	elseif position.Z > REGION_Z[2] then
		return 2
	end
	return 3
end

local function firstFieldOf(region: number): number?
	for _, field in Fields do
		if field.region == region then
			return field.id
		end
	end
	return nil
end

-- ¿Puede ir a esta zona? La misma regla que las puertas (Formulas.fieldUnlocked).
function TravelService.zoneAllowed(data, fieldId: any): boolean
	if type(fieldId) ~= "number" or fieldId ~= math.floor(fieldId) or not Fields[fieldId] then
		return false
	end
	return Formulas.fieldUnlocked(data, fieldId)
end

-- ¿Puede ir a este sitio del mapa? Dentro de una zona, si la tiene abierta; fuera (plaza,
-- avenida), si tiene abierta la primera zona de esa región.
function TravelService.placeAllowed(data, position: Vector3, fieldAt: (Vector3) -> number?): boolean
	local field = fieldAt(position)
	if field then
		return TravelService.zoneAllowed(data, field)
	end
	local first = firstFieldOf(TravelService.regionOf(position))
	return first ~= nil and (first == 1 or TravelService.zoneAllowed(data, first))
end

-- Puesto de VENDER al que ir: uno de la zona donde está. Si no hay, el vendedor de su región
-- (sellers[región], como Don Bellota en el campamento, región 1). Y si tampoco, el más cercano permitido.
function TravelService.pickSell(data, from: Vector3, points: { BasePart }, fieldAt: (Vector3) -> number?, sellers: { [number]: BasePart }?): BasePart?
	local here = fieldAt(from)
	local best, bestDistance, bestHere = nil, math.huge, false
	for _, point in points do
		if point.Parent and TravelService.placeAllowed(data, point.Position, fieldAt) then
			local sameZone = here ~= nil and fieldAt(point.Position) == here
			local distance = (point.Position - from).Magnitude
			if (sameZone and not bestHere) or (sameZone == bestHere and distance < bestDistance) then
				best, bestDistance, bestHere = point, distance, sameZone
			end
		end
	end
	local seller = sellers and sellers[TravelService.regionOf(from)]
	if seller and seller.Parent and not bestHere then
		return seller
	end
	return best
end

-- Sitio para quedarse delante de un mostrador: a STAND studs de su borde, primero por delante
-- (LookVector) y si no cabe por los otros lados. isFree(pos) y groundAt(pos) los pone el
-- servidor con consultas al mundo; un atributo «Llegada» (Vector3) en el mostrador manda.
function TravelService.standNear(part: BasePart, isFree: (Vector3) -> boolean, groundAt: (Vector3) -> number?): CFrame?
	local center = part.Position
	local override = part:GetAttribute("Llegada")
	if typeof(override) == "Vector3" then
		return CFrame.lookAt(override, Vector3.new(center.X, override.Y, center.Z))
	end
	local cf = part.CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
	-- El lado bueno es el de delante (LookVector): así están hechos todos los puestos y tiendas
	-- del mapa (Models.stand, Props.house/sellStand, MineStalls). Detrás, solo si nada más cabe.
	local sides = {
		{ look, part.Size.Z / 2 }, { right, part.Size.X / 2 }, { -right, part.Size.X / 2 }, { -look, part.Size.Z / 2 },
	}
	for _, side in sides do
		local direction = side[1]
		if direction.Magnitude > 0.01 then
			direction = direction.Unit
			local spot = center + direction * (side[2] + TravelService.STAND)
			local ground = groundAt(spot)
			if ground then
				local at = Vector3.new(spot.X, ground + 3, spot.Z)
				if isFree(at) then
					return CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z))
				end
			end
		end
	end
	return nil
end

-- Llegada a una zona: dentro, junto a su entrada, mirando al centro. Si ese sitio está ocupado
-- (rocas, decorado) se acerca al centro poco a poco.
function TravelService.zoneArrival(field, isFree: (Vector3) -> boolean, groundAt: (Vector3) -> number?): CFrame?
	local side = if field.entry == "W" then -1 else 1
	for step = 0, 6 do
		local spot = field.center + Vector3.new(side * (TravelService.HALF - 14 - step * 8), 0, 0)
		local ground = groundAt(spot)
		if ground then
			local at = Vector3.new(spot.X, ground + 3, spot.Z)
			if isFree(at) then
				return CFrame.lookAt(at, Vector3.new(field.center.X, at.Y, field.center.Z))
			end
		end
	end
	return nil
end

------------------------------------------------------------------ SERVIDOR
local GameService, DataService, MapService
local lastTrip: { [Player]: number } = {}
local moving: { [Player]: boolean } = {}

local function queryParams(character: Model?)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if character then { character } else {}
	params.RespectCanCollide = true
	return params
end

local function makeTests(character: Model?)
	local overlap = queryParams(character)
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = if character then { character } else {}
	ray.RespectCanCollide = true
	local function isFree(at: Vector3): boolean
		-- Hueco del cuerpo: 3 x 5 x 3 studs centrado en la cadera.
		return #workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, 0.5, 0)), Vector3.new(3, 5, 3), overlap) == 0
	end
	local function groundAt(spot: Vector3): number?
		local hit = workspace:Raycast(spot + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), ray)
		return hit and hit.Position.Y or nil
	end
	return isFree, groundAt
end

-- Jugador vivo y a pie (ni vagoneta, ni mecha, ni sentado). Devuelve la raíz o nil y el motivo.
local function canTravel(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil, nil
	end
	if humanoid.SeatPart or root.Anchored or character:GetAttribute("OnRails") or character:GetAttribute("Riding") then
		return nil, "Baja antes de lo que estés montando"
	end
	return root, nil
end

-- Durante el viaje el jugador lleva el atributo Viajando (nombre del sitio): el cliente pinta el cartel.
local function arrive(player: Player, root: BasePart, goal: CFrame)
	local map = Mapas.at(goal.Position)
	local changes = map and Mapas.at(root.Position) ~= map
	local BosqueService = changes and require(script.Parent.BosqueService)
	if changes then
		player:SetAttribute("Viajando", map.name)
		pcall(BosqueService.keepLoaded, player, map.id, true)
		if TravelService.COVER > 0 then
			task.wait(TravelService.COVER)
		end
	end
	pcall(player.RequestStreamAroundAsync, player, goal.Position, 5)
	if root.Parent then
		root.AssemblyLinearVelocity = Vector3.zero
		root.Parent:PivotTo(goal)
	end
	if changes then
		pcall(BosqueService.keepLoaded, player, map.id)
		player:SetAttribute("Viajando", nil)
	end
end

-- Sitio de llegada a un mapa, con un pequeño desvío para que dos amigos no caigan uno dentro del otro.
local function mapArrival(id: any): CFrame?
	if id == "hub" then
		return MapService.spawnCFrame
	end
	local part = MapService.arrivals and MapService.arrivals[id]
	return part and part.CFrame * CFrame.new(math.random(-3, 3), 0, math.random(-3, 3))
end

-- La petición del cliente. Devuelve ok y, si hace falta, un texto corto para el aviso.
function TravelService.request(player: Player, kind: any, zone: any): (boolean, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or type(kind) ~= "string" or not TravelService.KINDS[kind] then
		return false, nil
	end
	local data = DataService.get(player)
	if not data then
		return false, nil
	end
	local root, why = canTravel(player)
	if not root then
		return false, why
	end
	local now = os.clock()
	if moving[player] or now - (lastTrip[player] or -math.huge) < TravelService.COOLDOWN then
		return false, "Espera un momento"
	end
	local isFree, groundAt = makeTests(player.Character)
	local goal: CFrame? = nil

	if kind == "Drills" then
		local counter = MapService.shops.Drills
		if not counter then
			return false, nil
		end
		if (root.Position - counter.Position).Magnitude <= TravelService.NEAR then
			-- Ya está al lado: se abre la tienda como al pulsar su mostrador.
			ReplicatedStorage.Remotes.OpenShop:FireClient(player, "Drills")
			return true, nil
		end
		goal = TravelService.standNear(counter, isFree, groundAt)
	elseif kind == "Sell" then
		local point = TravelService.pickSell(data, root.Position, MapService.sellPoints, MapService.fieldAt, MapService.sellers)
		local empty = (data.backpackCount or 0) <= 0 and next(data.backpack or {}) == nil
		if not empty then
			-- Al lado de un puesto: vende ahí mismo (misma venta y mismos avisos de siempre).
			local _, result = GameService.sell(player)
			if result ~= "far" then
				return true, nil
			end
		elseif point and (root.Position - point.Position).Magnitude <= math.max(TravelService.NEAR, tonumber(point:GetAttribute("Alcance")) or 0) then
			GameService.sell(player) -- ya está en el puesto: el aviso de siempre, «mochila vacía»
			return true, nil
		end
		-- Lejos, con mineral o sin él (decisión de Josemi, 19-12): el botón siempre lleva al puesto,
		-- para que un niño llegue aunque aún no tenga qué vender.
		if not point then
			return false, "No hay ningún puesto de VENDER abierto cerca"
		end
		goal = TravelService.standNear(point, isFree, groundAt)
	elseif kind == "Caja" then
		-- CAJA: a tu Caja Fuerte (CajaFuerteService). Si ya estás al lado, se abre.
		local CajaFuerteService = require(script.Parent.CajaFuerteService)
		local part = CajaFuerteService.accessPart(player)
		if not part then
			return false, "Aún no tienes Caja Fuerte"
		end
		if CajaFuerteService.atDoor(player) then
			CajaFuerteService.open(player)
			return true, nil
		end
		goal = TravelService.standNear(part, isFree, groundAt)
	elseif kind == "Hub" then
		goal = mapArrival("hub")
	elseif kind == "Salvaje" then
		if (data.zones or 1) < Mapas.SALVAJE.minZone then
			return false, "Ese sitio aún está cerrado"
		end
		goal = mapArrival("salvaje")
	else
		local target = if zone ~= nil then zone else player:GetAttribute("UltimaMina") or 1
		if not TravelService.zoneAllowed(data, target) then
			return false, if Parcelas.ON and Fields[target] then Parcelas.lockText(Fields[target].requiredPower) else "Esa mina aún está cerrada"
		end
		local own = MapService.arrivals and MapService.arrivals[target] -- tiene mapa propio
		local map = own and Mapas.at(root.Position)
		if if own then map and map.id == target else MapService.fieldAt(root.Position) == target then
			return true, "Ya estás en " .. Fields[target].name
		end
		if own then
			goal = mapArrival(target)
		else
			goal = TravelService.zoneArrival(Fields[target], isFree, groundAt)
		end
	end
	if not goal then
		return false, "No se puede ir ahora"
	end
	moving[player] = true
	lastTrip[player] = now
	arrive(player, root, goal)
	moving[player] = nil
	return true, nil
end

-- Modo parcelas: entrar o reaparecer directamente en tu parcela (la última en la que estuviste o la
-- mejor que tengas abierta), no en el hub. Quieto hasta que su móvil haya cargado el suelo.
function TravelService.startInField(player: Player, character: Model)
	local from = os.clock()
	local data = DataService and DataService.get(player)
	while not data and os.clock() - from < 20 do
		task.wait(0.1)
		data = DataService and DataService.get(player)
	end
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not data or not root or not character.Parent then
		return
	end
	local zone = player:GetAttribute("UltimaMina") or math.clamp(data.zones or 1, 1, #Fields)
	if not TravelService.zoneAllowed(data, zone) then
		zone = 1
	end
	local goal = TravelService.zoneArrival(Fields[zone], makeTests(character))
	if not goal then
		return -- sin sitio libre: se queda en el hub, como siempre
	end
	root.Anchored = true
	character:PivotTo(goal)
	pcall(player.RequestStreamAroundAsync, player, goal.Position, 5)
	if root.Parent then
		root.Anchored = false
	end
end

function TravelService.start(gameService, dataService, mapService)
	GameService, DataService, MapService = gameService, dataService, mapService
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Viajar"
	remote.OnServerInvoke = TravelService.request
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	Players.PlayerRemoving:Connect(function(player)
		lastTrip[player], moving[player] = nil, nil
	end)
	-- Última mina en la que estuvo cada jugador (atributo UltimaMina): MINAS la elige sola.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local field = root and MapService.fieldAt(root.Position)
				if field and player:GetAttribute("UltimaMina") ~= field then
					player:SetAttribute("UltimaMina", field)
				end
			end
		end
	end)
end

return TravelService
