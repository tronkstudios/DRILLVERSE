-- La Estirpe: dar el relevo del taladro al heredero (reglas en Config/Legacy).
--   RemoteFunction "Legacy": Info -> lo que se ofrece y tu linaje; Pass { heir, piece, relic };
--     Forge(pieza) -> gasta ecos de la Era en subir una pieza.
--   LegacyService.zoneOpened: la sombra del mentor (premio por abrir una zona antes que tu antepasado).
--   RemoteEvent "LegacyPassed" -> el cliente pone la escena del relevo (LegacyScene).
--   RemoteEvent "LegacyReady" <- el cliente avisa cuando la pantalla está en negro: toca reaparecer.
--   LegacyService.mentor(parent, cf, player) coloca la estatua del último antepasado
--   (la llama quien construya la plaza o la parcela; opcional).
-- También lleva la "lluvia de meteoritos" (mutador de Era): 30 s de monedas x2 cada 4 min.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Legacy = require(Shared.Config.Legacy)
local Miners = require(Shared.Config.Miners)
local Products = require(Shared.Config.Products)
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)

local LegacyService = {}
local GameService
local remotes = {}

local pending = {} -- jugadores cuya escena del relevo está en marcha

local function respawn(player)
	if pending[player] then
		pending[player] = nil
		if player.Parent then
			player:LoadCharacter()
		end
	end
end

local function heroName(player, data)
	return data.legacy.name ~= "" and data.legacy.name or player.DisplayName
end

local function info(player, data)
	local legacy = data.legacy
	local offer = Legacy.offer(player.UserId, legacy.gen)
	local relics = {}
	for _, def in Formulas.ownedDefs(data) do
		if def.currency ~= "robux" then
			table.insert(relics, { id = def.id, level = data.minerLevels[def.id] or 0 })
		end
	end
	return {
		can = Legacy.canPass(data),
		requiredDrill = Legacy.REQUIRED_DRILL,
		drill = data.drill,
		gen = legacy.gen,
		era = legacy.era,
		name = heroName(player, data),
		trait = legacy.trait,
		pieces = legacy.pieces,
		mutators = legacy.mutators,
		lineage = legacy.lineage,
		echoes = legacy.echoes or 0,
		marks = legacy.marks or {},
		seconds = legacy.seconds or 0,
		wins = legacy.wins or 0,
		offer = offer,
		relics = relics,
	}
end

-- Deja la partida como nueva, conservando lo que la Estirpe no toca.
-- relic = id del robot que se lleva el heredero (o nil).
function LegacyService.reset(data, relic)
	local relicLevel = relic and data.minerLevels[relic] or 0
	local kept, keptLevels = {}, {}
	for id, count in data.miners do -- los robots de Robux no se pierden nunca
		local def = Miners.byId[id]
		if def and def.currency == "robux" then
			kept[id] = count
			keptLevels[id] = data.minerLevels[id]
		end
	end
	for id, count in data.stored do
		local def = Miners.byId[id]
		if def and def.currency == "robux" then
			kept[id] = (kept[id] or 0) + count
			keptLevels[id] = data.minerLevels[id]
		end
	end
	-- El robot del lote de bienvenida (comprado con Robux) también se queda.
	local starter = Products.GACHA and Products.GACHA.Starter and Products.GACHA.Starter.robot
	if data.starterBought and starter and (data.miners[starter] or 0) + (data.stored[starter] or 0) > 0 then
		kept[starter] = 1
		keptLevels[starter] = data.minerLevels[starter]
	end
	if relic and Miners.byId[relic] and not kept[relic] then
		kept[relic] = 1
		keptLevels[relic] = relicLevel
	end
	data.coins = 0
	data.runEarned = 0
	data.drill = 1
	data.upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 }
	data.backpack = {}
	data.backpackCount = 0
	data.miners = kept
	data.minerLevels = keptLevels
	data.followers = {}
	data.stored = {}
	data.mine = { Level = 0, Slots = 0, Respawn = 0, ExtraSlots = data.mine.ExtraSlots, Escort = 0 }
	data.zones = 1
	-- Los huecos de misiones se vuelven a ganar; los del pase VIP se quedan.
	data.questSlots = data.passes.Vip and Products.VIP_SLOTS or 0
	data.missions = {}
	data.boardLevels = {}
	data.quests = {}
	data.chispa = { done = 0 }
	data.mythics = {}
	data.album = {}
	data.chests = {}
	-- Si lo guardado no cabe en la mina nueva, el resto va al almacén.
	local room = Formulas.mineSlots(data)
	for id, count in kept do
		local fits = math.max(0, math.min(count, room))
		room -= fits
		data.miners[id] = fits > 0 and fits or nil
		if count - fits > 0 then
			data.stored[id] = count - fits
		end
	end
end

local actions = {}

function actions.Info(player, data)
	return true, info(player, data)
end

-- arg = { heir = 1..3, piece = 1..3, relic = id de robot o nil }
function actions.Pass(player, data, arg)
	if type(arg) ~= "table" then
		return false, "Relevo no válido"
	end
	if not Legacy.canPass(data) then
		return false, "Necesitas el último taladro para dar el relevo"
	end
	local legacy = data.legacy
	local offer = Legacy.offer(player.UserId, legacy.gen)
	local heir, pieceId = offer.heirs[arg.heir], offer.pieces[arg.piece]
	if not heir or not pieceId then
		return false, "Elige heredero y pieza"
	end
	local relic = nil
	if type(arg.relic) == "string" then
		local def = Miners.byId[arg.relic]
		local owned = (data.miners[arg.relic] or 0) + (data.stored[arg.relic] or 0)
		if not def or owned <= 0 or def.currency == "robux" then
			return false, "Ese robot no puede ser tu reliquia"
		end
		relic = arg.relic
	end
	-- El héroe que se retira entra en el linaje.
	local now = os.time()
	table.insert(legacy.lineage, {
		name = heroName(player, data), trait = legacy.trait, piece = pieceId, gen = legacy.gen,
		rocks = data.rocksBroken, minutes = math.floor((legacy.seconds or 0) / 60),
		marks = legacy.marks or {}, -- en qué segundo abrió cada zona: la sombra contra la que corre el heredero
	})
	if #legacy.lineage > 60 then -- el árbol guarda las últimas 60 generaciones
		table.remove(legacy.lineage, 1)
	end
	local oldName = heroName(player, data)
	-- Lo que la escena enseña que se queda atrás (hay que apuntarlo antes de reiniciar).
	local robots = 0
	for _, count in data.miners do
		robots += count
	end
	for _, count in data.stored do
		robots += count
	end
	local lost = { coins = data.coins, drill = data.drill, zones = data.zones, robots = robots }
	local relicLevel = relic and data.minerLevels[relic] or 0
	LegacyService.reset(data, relic)
	legacy.gen += 1
	legacy.era += 1
	legacy.name = heir.name
	legacy.trait = heir.trait
	legacy.pieces[pieceId] = (legacy.pieces[pieceId] or 0) + 1
	legacy.mutators = Legacy.eraMutators(player.UserId, legacy.era)
	legacy.relic = relic or ""
	legacy.started = now
	legacy.hits = 0
	legacy.rainUntil = 0
	legacy.seconds = 0
	legacy.marks = {}
	legacy.wins = 0
	data.tickets += 3 -- regalo de despedida del mentor
	MissionService.addXp(player, data, 500 * legacy.era)
	remotes.LegacyPassed:FireClient(player, {
		from = oldName, to = heir.name, trait = heir.trait, piece = pieceId, pieceLevel = legacy.pieces[pieceId],
		gen = legacy.gen, era = legacy.era, mutators = legacy.mutators, relic = relic, relicLevel = relicLevel,
		lost = lost,
		kept = { level = data.level, tickets = data.tickets, tuercas = data.tuercas, dex = Formulas.dexCount(data) },
	})
	remotes.LegacyAnnounce:FireAllClients(player.DisplayName, legacy.gen, legacy.era)
	-- El heredero aparece en la plaza cuando el cliente avisa de que la escena está en negro
	-- (LegacyReady), o a los 30 s si no avisa.
	pending[player] = true
	task.delay(30, function()
		respawn(player)
	end)
	if LegacyService.onPassed then
		LegacyService.onPassed(player, data) -- p. ej. PlotService.refresh y recolocar al jugador
	end
	DataService.save(player)
	return true, info(player, data)
end

-- Gasta ecos de la Era en subir de nivel una pieza que ya tienes. arg = id de la pieza.
function actions.Forge(player, data, arg)
	local legacy = data.legacy
	local level = type(arg) == "string" and legacy.pieces[arg] or 0
	if not Legacy.pieceById[arg] or level <= 0 then
		return false, "Aún no tienes esa pieza"
	end
	local cost = Legacy.echoCost(level)
	if (legacy.echoes or 0) < cost then
		return false, "Te faltan ecos"
	end
	legacy.echoes -= cost
	legacy.pieces[arg] = level + 1
	return true, info(player, data)
end

-- La sombra del mentor: al abrir una zona se compara tu tiempo jugado con el de tu antepasado.
function LegacyService.zoneOpened(player, data, zone)
	local legacy = data.legacy
	legacy.marks = legacy.marks or {}
	local key = tostring(zone)
	if legacy.marks[key] then
		return nil
	end
	local mine = legacy.seconds or 0
	legacy.marks[key] = mine
	local mentor = legacy.lineage[#legacy.lineage]
	local theirs = mentor and mentor.marks and mentor.marks[key]
	if not theirs then
		return nil
	end
	local minutes = math.max(1, math.floor(math.abs(theirs - mine) / 60 + 0.5))
	if mine < theirs then
		local reward = Legacy.raceReward(zone)
		data.tuercas += reward.tuercas
		legacy.echoes = (legacy.echoes or 0) + reward.echoes
		legacy.wins = (legacy.wins or 0) + 1
		if GameService then
			GameService.notify(player, string.format("¡Le sacas %d min a %s! +%d tuercas y %d eco", minutes, mentor.name, reward.tuercas, reward.echoes))
		end
		return true
	end
	if GameService then
		GameService.notify(player, string.format("%s llegó aquí %d min antes que tú. ¡A por la siguiente zona!", mentor.name, minutes))
	end
	return false
end

-- Rótulo sobre la cabeza para que los demás vean tu linaje (desde la generación 2).
local function nameplate(player, character)
	local data = DataService.get(player)
	local head = character:FindFirstChild("Head")
	if not data or not head or data.legacy.gen <= 1 then
		return
	end
	local old = head:FindFirstChild("Linaje")
	if old then
		old:Destroy()
	end
	local mentor = data.legacy.lineage[#data.legacy.lineage]
	local gui = Instance.new("BillboardGui")
	gui.Name = "Linaje"
	gui.Size = UDim2.fromOffset(220, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	gui.MaxDistance = 60
	local function line(text, y, height, color)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, height)
		label.Position = UDim2.fromScale(0, y)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.3
		label.Parent = gui
	end
	line(string.format("%s · Generación %d", data.legacy.name, data.legacy.gen), 0, 0.58, Color3.fromRGB(255, 214, 90))
	if mentor then
		line("Heredero de " .. mentor.name, 0.58, 0.42, Color3.fromRGB(200, 195, 220))
	end
	gui.Parent = head
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = actions[action]
	if not data or not handler then
		return false
	end
	local ok, success, result = pcall(handler, player, data, arg)
	if not ok then
		warn("[LegacyService]", success)
		return false
	end
	if success and action ~= "Info" then
		GameService.MinersChangedFire(player)
		GameService.sync(player)
		MissionService.sync(player)
	end
	return success, result
end

function LegacyService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in { "LegacyPassed", "LegacyAnnounce" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local ready = Instance.new("RemoteEvent")
	ready.Name = "LegacyReady"
	ready.OnServerEvent:Connect(respawn)
	ready.Parent = folder
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
	end)
	MissionService.onZoneOpened = LegacyService.zoneOpened
	local function watch(player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			for _ = 1, 20 do -- los datos pueden tardar un momento en cargar
				if DataService.get(player) then
					break
				end
				task.wait(0.5)
			end
			if character.Parent then
				nameplate(player, character)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	-- Tiempo jugado de cada generación (no cuenta el tiempo desconectado).
	task.spawn(function()
		while true do
			task.wait(10)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					data.legacy.seconds = (data.legacy.seconds or 0) + 10
				end
			end
		end
	end)
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Legacy"
	fn.OnServerInvoke = onRequest
	fn.Parent = folder

	-- Lluvia de meteoritos: 30 s de monedas x2 cada 4 minutos para quien tenga ese mutador.
	task.spawn(function()
		while true do
			task.wait(240)
			local now = os.time()
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data and Legacy.effects(data).rain then
					data.legacy.rainUntil = now + 30
					GameService.notify(player, "¡Lluvia de meteoritos! Monedas x2 durante 30 segundos")
					GameService.sync(player)
					task.delay(31, function()
						if player.Parent then
							GameService.sync(player)
						end
					end)
				end
			end
		end
	end)
end

return LegacyService
