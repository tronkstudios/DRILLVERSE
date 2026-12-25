-- El mapa en marcha: lo reutiliza (o lo rehace si cambia la versión), localiza las
-- piezas que usa el juego y pone y repone las rocas. La construcción está en MapBuilder.
-- El mapa se guarda en Workspace.Map para verlo sin dar a Play. Para rehacerlo a mano:
--   require(game.ServerScriptService.Server.Services.MapService).build()
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Zonas = require(Shared.Zonas)
local Mapas = require(Shared.Config.Mapas)
local Parcelas = require(Shared.Config.Parcelas)
local MapBuilder = require(script.Parent.MapBuilder)
local MinaNiveles = require(script.Parent.MinaNiveles)

local V, RGB = Vector3.new, Color3.fromRGB

local MapService = {}
MapService.VERSION = 19 -- súbela al cambiar el mapa para que se reconstruya solo
MapService.PLOT_SIZE = 48
MapService.PLOT_FLOOR = 0.6
MapService.spawnCFrame = CFrame.new(0, 6, 62) -- en la plaza, mirando al norte
-- Borde de entrada de la parcela de mechas, a la altura del suelo y mirando hacia dentro.
MapService.MOUNTAIN_ORIGIN = CFrame.new(MapBuilder.LAND.edge)
MapService.shops = {}      -- [nombre] = Part del mostrador (Drills, Miners); el del Bosque si lo hay
MapService.shopCounters = {} -- todos los mostradores de tienda: { key, part } (plaza y Bosque)
MapService.sellPads = {}   -- básculas de suelo donde se vende al pisar
MapService.bosque = nil    -- Workspace.Map.Bosque (región 1, BosqueBuilder), si está horneado
MapService.arrivals = {}   -- [id de Config/Mapas] = pieza «Llegada» de ese mapa (región 1)
MapService.sellers = {}    -- [región] = mostrador de su vendedor (región 1: Don Bellota)
MapService.sellPoints = {} -- mostradores donde se vende
MapService.sellPad = nil
MapService.water = {}      -- mar y playa: devuelven al jugador a tierra
MapService.plots = {}      -- [n] = { id, cf, model, sign, prompt }
MapService.boards = {}     -- [nombre] = tablón de clasificación
MapService.fields = {}     -- [id] = modelo de la zona (con su carpeta Rocks)
MapService.chests = {}     -- cofres escondidos (atributo Chest = zona)

local defs = setmetatable({}, { __mode = "k" }) -- [roca] = definición de su mineral
-- Minerales que no están en Config/Fields (la perla de la marea, la geoda gigante), por su nombre.
-- `defs` es débil y el recolector puede soltar una entrada aunque la roca siga en el mapa: sin esta
-- lista, el último golpe a una perla fallaba y la piedra se quedaba a medias, sin dejarse picar.
local special = {}

local FIELD_RESPAWN = 4

-- Dónde vuelve quien se cae: la llegada de su mapa o el principio de su región.
local RESCUE = {
	{ z = -720, cf = MapService.spawnCFrame },
	{ z = -1500, cf = CFrame.new(0, -35, -895) },
	{ z = -math.huge, cf = CFrame.new(0, 45, -1615) },
}

-- Parcela cuyo cuadrado (en planta, sin mirar la altura) contiene la posición, o nil.
function MapService.parcelAt(position)
	for id, field in Fields do
		local d = position - field.center
		if math.abs(d.X) <= Zonas.HALF and math.abs(d.Z) <= Zonas.HALF then
			return id
		end
	end
	return nil
end

-- Los sitios con la vista limpia de esa zona, del mejor al peor y siempre lejos de las rocas de la orilla (atributo
-- «Llegadas», de mapa/9-llegadas.luau). Vacía si el mapa no los trae.
function MapService.arrivalSpots(id): { CFrame }
	local map = workspace:FindFirstChild("Map")
	local model = map and Fields[id] and map:FindFirstChild(Fields[id].name)
	local text, list = model and model:GetAttribute("Llegadas"), {}
	for x, y, z, turn in string.gmatch(if type(text) == "string" then text else "", "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+),(-?%d+)") do
		local at, c = V(tonumber(x), tonumber(y), tonumber(z)), Fields[id].center
		table.insert(list, CFrame.lookAt(at, V(c.X, at.Y, c.Z)) * CFrame.Angles(0, math.rad(tonumber(turn) :: number), 0))
	end
	return list
end

-- Sitio de llegada dentro de una parcela: junto a su puerta, mirando al centro (sin consultar el mundo).
function MapService.parcelArrival(id)
	local field = Fields[id]
	local best = MapService.arrivalSpots(id)[1]
	if best then
		return best + V(0, 1, 0)
	end
	local side = if field.entry == "W" then -1 else 1
	local at = field.center + V(side * (Zonas.HALF - 14), 4, 0)
	return CFrame.lookAt(at, V(field.center.X, at.Y, field.center.Z))
end

function MapService.rescueCFrame(position)
	-- Modo parcelas: quien se cae de una parcela vuelve a su puerta, no al hub.
	local parcel = Parcelas.ON and MapService.parcelAt(position)
	if parcel then
		return MapService.parcelArrival(parcel)
	end
	local map = Mapas.at(position)
	if map then
		local part = MapService.arrivals[map.id]
		return if part then part.CFrame else MapService.spawnCFrame
	end
	for _, point in RESCUE do
		if position.Z > point.z then
			return point.cf
		end
	end
	return MapService.spawnCFrame
end

------------------------------------------------------------------ ROCAS
-- planta = planta de la mina grande (Zonas.PLANTAS): abajo salen más los valiosos. nil = al aire libre.
-- pesos = los del nivel de la mina (Config/Niveles), si los hay.
function MapService.pickRock(field, planta, pesos)
	local weights = pesos or planta and Zonas.PLANTAS[planta]
	local total = 0
	for i, rock in field.rocks do
		total += if weights then weights[i] else rock.weight
	end
	local roll = math.random() * total
	for i, rock in field.rocks do
		roll -= if weights then weights[i] else rock.weight
		if roll <= 0 then
			return rock
		end
	end
	return field.rocks[1]
end

-- La barra de vida de cada roca la pinta el cliente (Controllers/RockLabels) a partir de los
-- atributos HP, MaxHP e Ice, que ya se replican. Antes el servidor cambiaba tamaño, color y texto
-- en cada golpe (de jugadores y de robots): tres cambios replicados a todos por golpe y un
-- texto que cada cliente volvía a ajustar aunque la roca estuviera lejos.
-- Aquí solo se deja el estado inicial, para rocas nuevas y por si el cliente aún no ha cargado.
function MapService.updateRockLabel(rock, initial)
	if not initial then
		return
	end
	local gui = rock:FindFirstChild("Health")
	if not gui then
		return
	end
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	local ice = rock:GetAttribute("Ice") or 0
	gui.Bar.Fill.Size = UDim2.fromScale(math.clamp(ice > 0 and 1 or hp / maxHp, 0, 1), 1)
	gui.Bar.Fill.BackgroundColor3 = ice > 0 and RGB(120, 210, 255) or RGB(84, 214, 104)
	gui.Bar.Text.Text = ice > 0 and "Hielo  " .. NumberFormat(math.ceil(ice)) or string.format("%s  %s", rock:GetAttribute("RockId"), NumberFormat(math.ceil(hp)))
end

local function healthBar(rock)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Health"
	gui.Size = UDim2.fromOffset(130, 24)
	gui.StudsOffset = V(0, rock:GetAttribute("Height") - rock.Size.Y / 2 + 1.4, 0)
	gui.MaxDistance = 34
	gui.Parent = rock
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = RGB(38, 32, 50)
	bar.BorderSizePixel = 0
	bar.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = bar
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = RGB(84, 214, 104)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.2
	text.ZIndex = 2
	text.Parent = bar
end

-- Prepara una roca y devuelve la función que la pone en el mundo. opts (todo opcional):
--   def = mineral fijo, stats(def) -> vida, valor (minas privadas), scale = tamaño,
--   temp = true: no vuelve a salir al romperse, planta = planta de la mina (decide qué minerales salen).
function MapService.spawnRock(field, position, folder, opts)
	opts = opts or {}
	local def = opts.def or MapService.pickRock(field, opts.planta, opts.pesos)
	local hp, value = def.hp, def.value
	if opts.stats then
		hp, value = opts.stats(def)
	end
	local rock = Models.rock(def, field.id, position, opts.scale)
	defs[rock] = def
	if opts.def then
		special[def.id] = def
	end
	rock:SetAttribute("FieldId", field.id)
	rock:SetAttribute("RockId", def.id)
	rock:SetAttribute("MaxHP", hp)
	rock:SetAttribute("HP", hp)
	rock:SetAttribute("Value", value)
	rock:SetAttribute("SpawnPos", position)
	rock:SetAttribute("Temp", opts.temp)
	rock:SetAttribute("Planta", opts.planta)
	healthBar(rock)
	MapService.updateRockLabel(rock, true)
	return rock, function()
		rock.Parent = folder
		CollectionService:AddTag(rock, "Rock")
	end
end

-- Definición del mineral de una roca, también de las rocas que ya venían en el mapa.
function MapService.defOf(rock)
	local def = defs[rock]
	if def then
		return def
	end
	local id, field = rock:GetAttribute("RockId"), Fields[rock:GetAttribute("FieldId")]
	for _, other in if field then field.rocks else {} do
		if other.id == id then
			def = other
		end
	end
	def = def or special[id]
	defs[rock] = def
	return def
end

local RESPAWN_CLEAR = 5.5 -- studs
local function someoneAt(position)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local d = root and root.Position - position
		if d and math.abs(d.Y) < 12 and d.X * d.X + d.Z * d.Z < RESPAWN_CLEAR * RESPAWN_CLEAR then
			return true
		end
	end
	return false
end

function MapService.respawnLater(rock)
	if MinaNiveles.has(rock) then -- las minas van por filas: al picar la última, bajan de nivel
		MinaNiveles.broken(rock)
		return
	end
	local field = Fields[rock:GetAttribute("FieldId")]
	local position = rock:GetAttribute("SpawnPos")
	local folder, temp, planta = rock.Parent, rock:GetAttribute("Temp"), rock:GetAttribute("Planta")
	local rim = rock:GetAttribute("Orilla") -- las de la orilla de la cueva (MinaNiveles) lo siguen siendo
	rock:Destroy()
	if temp then
		return
	end
	task.delay(FIELD_RESPAWN, function()
		-- No sale encima de nadie: se quedaba atrapado dentro. Espera a que se aparte.
		while folder and folder.Parent and someoneAt(position) do
			task.wait(0.5)
		end
		if folder and folder.Parent then
			local new, place = MapService.spawnRock(field, position, folder, { planta = planta })
			new:SetAttribute("Orilla", rim)
			place()
			if MapService.onRespawn then -- las mecánicas de zona visten las rocas nuevas
				MapService.onRespawn(field, new)
			end
		end
	end)
end

-- Devuelve el id de la zona en la que está una posición (o nil).
function MapService.fieldAt(position)
	return Zonas.at(position)
end

------------------------------------------------------------------ MONTAJE
function MapService.build()
	return MapBuilder.build(MapService)
end

-- Localiza en el mapa guardado las piezas que usa el juego.
local function link(map)
	for _, list in { MapService.arrivals, MapService.sellers, MapService.shops, MapService.shopCounters, MapService.sellPads, MapService.sellPoints, MapService.water, MapService.plots, MapService.boards, MapService.fields, MapService.chests } do
		table.clear(list)
	end
	local bosque = map:FindFirstChild("Bosque")
	MapService.bosque = bosque
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			local shop = d:GetAttribute("Shop")
			if shop == "Sell" then
				table.insert(MapService.sellPoints, d)
				-- En modo parcelas VENDER no manda al hub: se vende en el puesto de cada parcela.
				if d:GetAttribute("Bellota") and not Parcelas.ON then
					MapService.sellers[1] = d
				end
			elseif shop then
				table.insert(MapService.shopCounters, { key = shop, part = d })
				-- Los viajes y la guía van a la tienda del campamento del Bosque, si existe.
				-- El puesto de la Mochila (AbrirEn) no cuenta: el botón TALADROS va al taller.
				local current = MapService.shops[shop]
				if not d:GetAttribute("AbrirEn") and (not current or not (bosque and current:IsDescendantOf(bosque))) then
					MapService.shops[shop] = d
				end
			elseif d:GetAttribute("Chest") then
				table.insert(MapService.chests, d)
			elseif d:GetAttribute("Leaderboard") then
				MapService.boards[d:GetAttribute("Leaderboard")] = d
			elseif d.Name == "Llegada" and d:GetAttribute("Mapa") then
				-- En modo parcelas las zonas numeradas no tienen mapa propio: se llega a su parcela.
				if not (Parcelas.ON and type(d:GetAttribute("Mapa")) == "number") then
					MapService.arrivals[d:GetAttribute("Mapa")] = d
				end
			elseif d:GetAttribute("Missions") then
				-- El texto provisional del tablón se pintaba encima de las tarjetas del cliente.
				local list = d:FindFirstChild("List")
				if list then
					list:Destroy()
				end
			elseif d.Name == "SellPad" then
				table.insert(MapService.sellPads, d)
				if not MapService.sellPad or (bosque and d:IsDescendantOf(bosque)) then
					MapService.sellPad = d
				end
			elseif d.Name == "Water" or d.Name == "Beach" then
				table.insert(MapService.water, d)
			end
		elseif d:IsA("Model") and d:GetAttribute("Plot") then
			MapService.plots[d:GetAttribute("Plot")] = {
				id = d:GetAttribute("Plot"),
				cf = d:GetAttribute("Center"),
				model = d,
				sign = d:FindFirstChild("NameSign"),
				prompt = d:FindFirstChild("UpgradeCounter", true):FindFirstChildOfClass("ProximityPrompt"),
			}
		elseif d:IsA("Model") and d:GetAttribute("FieldId") then
			-- La Pradera abierta de la región 1 gana a la parcela antigua de la zona 1; en modo
			-- parcelas, al revés: gana la parcela.
			local id = d:GetAttribute("FieldId")
			local inBosque = bosque ~= nil and d:IsDescendantOf(bosque)
			if not MapService.fields[id] or (if Parcelas.ON then not inBosque else inBosque) then
				MapService.fields[id] = d
			end
		end
	end
end

-- El mapa se hornea en modo edición (MapService.build desde la barra de comandos) y se guarda en el place.
-- En el arranque del juego se reutiliza tal cual aunque su versión sea otra: construirlo entero
-- tarda minutos. Solo se construye aquí si no hay ningún mapa guardado.
function MapService.start()
	local map = workspace:FindFirstChild("Map")
	if not map then
		warn("[MapService] no hay mapa guardado en el place: se construye ahora (tarda varios minutos)")
		map = MapService.build()
	elseif map:GetAttribute("Version") ~= MapService.VERSION then
		warn(string.format("[MapService] el mapa guardado es la versión %s y el código la %d: hay que hornearlo de nuevo en modo edición", tostring(map:GetAttribute("Version")), MapService.VERSION))
	end
	link(map)
	-- Con el Bosque horneado se aparece (y se vuelve al caer o renacer) en su campamento.
	-- En modo parcelas, en la plaza pegada a ellas (ParcelasHorno.plaza).
	local home = map:FindFirstChild("Plaza") or MapService.bosque
	local spawn = home and home:FindFirstChild("AparicionBosque", true)
	if spawn then
		MapService.spawnCFrame = CFrame.new(spawn.Position + V(0, 4, 0)) * spawn.CFrame.Rotation
		RESCUE[1].cf = MapService.spawnCFrame
	end
	if Parcelas.ON then
		MinaNiveles.start(MapService)
	end
end

return MapService
