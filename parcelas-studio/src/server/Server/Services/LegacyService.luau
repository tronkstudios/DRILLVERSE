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
local Gacha = require(Shared.Config.Gacha)
local Legacy = require(Shared.Config.Legacy)
local Miners = require(Shared.Config.Miners)
local Products = require(Shared.Config.Products)
local Figures = require(Shared.Figures)
local CollectionService = game:GetService("CollectionService")
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)
local MinaNiveles = require(script.Parent.MinaNiveles)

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
		lesson = LegacyService.lessonInfo(data),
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
	-- El robot del pack de inicio (comprado con Robux) también se queda.
	local starter = Products.STARTER.robot
	if data.starterBought and (data.miners[starter] or 0) + (data.stored[starter] or 0) > 0 then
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
	data.upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0, Botas = 0 }
	data.backpack = {}
	data.backpackCount = 0
	data.miners = kept
	data.minerLevels = keptLevels
	data.followers = {}
	data.stored = {}
	data.mine = { Level = 0, Slots = 0, Respawn = 0, ExtraSlots = data.mine.ExtraSlots, Escort = 0 }
	data.zones = 1
	data.capas = {} -- otra vida: las capas se vuelven a picar (Config/Regiones)
	-- Los huecos de misiones se vuelven a ganar (los del pase VIP los suma Formulas.mineSlots). Los del Robodéx no: sus
	-- premios se cobran una vez en la vida, así que se quedan.
	data.questSlots = Gacha.dexSlots(data)
	-- A dónde estaba enviado cada tipo de robot, tampoco pasa: el Minibot que llegaba después amanecía en la mina
	-- privada sin que nadie lo enviara.
	if type(data.minasPrivadas) == "table" then
		data.minasPrivadas.robots = {}
	end
	data.robotMine = nil
	data.missions = {}
	data.boardLevels = {}
	data.quests = {}
	data.chispa = { done = 0 }
	data.mythics = {}
	data.album = {}
	data.chests = {}
	-- La Estirpe reinicia también los lotes pendientes de la generación anterior.
	if type(data.silo) == "table" then
		local v = data.silo
		v.bags, v.rest = {}, 0
		v.auto, v.ores, v.trip, v.count = nil, nil, nil, nil
	end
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
	MinaNiveles.olvida(player) -- ni lo que llevaba de la fila a medias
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
	legacy.lesson = { step = 1, progress = 0 }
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

-- Lecciones del mentor. Devuelve la lección en curso para la pantalla, o nil si no hay.
function LegacyService.lessonInfo(data)
	local legacy = data.legacy
	local mentor = legacy.lineage[#legacy.lineage]
	local state = legacy.lesson or { step = 1, progress = 0 }
	local lesson = Legacy.LESSONS[state.step]
	if not mentor then
		return nil
	end
	if not lesson then
		return { done = true, mentor = mentor.name, total = #Legacy.LESSONS }
	end
	local goal = lesson.goal(legacy.era)
	return {
		step = state.step, total = #Legacy.LESSONS, mentor = mentor.name, say = lesson.say,
		text = string.format(lesson.text, goal), goal = lesson.kind == "zone" and 1 or goal,
		progress = lesson.kind == "zone" and (data.zones >= goal and 1 or 0) or math.min(state.progress, goal),
		reward = Legacy.lessonReward(state.step, legacy.era),
	}
end

-- Avanza la lección en curso. kind = aviso de MissionService o "zone" (se mira data.zones).
function LegacyService.lessonFeed(player, data, kind, amount)
	local legacy = data.legacy
	local mentor = legacy.lineage[#legacy.lineage]
	if not mentor then
		return false
	end
	legacy.lesson = legacy.lesson or { step = 1, progress = 0 }
	local changed = false
	while true do -- puede cumplir varias seguidas (p. ej. dos de "llegar a zona")
		local state = legacy.lesson
		local lesson = Legacy.LESSONS[state.step]
		if not lesson then
			break
		end
		local goal = lesson.goal(legacy.era)
		local done
		if lesson.kind == "zone" then
			done = data.zones >= goal
		else
			if lesson.kind == kind then
				state.progress += amount or 1
				kind = nil -- lo que sobra no pasa a la lección siguiente
				changed = true
			end
			done = state.progress >= goal
		end
		if not done then
			break
		end
		local reward = Legacy.lessonReward(state.step, legacy.era)
		legacy.echoes = (legacy.echoes or 0) + reward.echoes
		data.tuercas += reward.tuercas
		data.tickets += reward.tickets
		legacy.lesson = { step = state.step + 1, progress = 0 }
		changed = true
		local nextLesson = Legacy.LESSONS[state.step + 1]
		if GameService then
			GameService.notify(player, string.format("%s: «Bien hecho.» Lección %d de %d superada: +%d ecos y +%d tuercas%s",
				mentor.name, state.step, #Legacy.LESSONS, reward.echoes, reward.tuercas, reward.tickets > 0 and (" y +" .. reward.tickets .. " vales") or ""))
			if nextLesson then
				GameService.notify(player, string.format("%s: «%s»", mentor.name, nextLesson.say))
			else
				GameService.notify(player, string.format("%s: «Ya no tengo nada que enseñarte. Ahora te toca a ti dejar marca.»", mentor.name))
			end
		end
	end
	return changed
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
	LegacyService.lessonFeed(player, data, "zone")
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

-- Paseo de los mentores: junto al altar, una estatua por cada jugador conectado que ya ha
-- dado algún relevo, con el nombre de su último antepasado. La ven todos.
function LegacyService.refreshMentors()
	local folder = workspace:FindFirstChild("Mentores")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Mentores"
		folder.Parent = workspace
	end
	folder:ClearAllChildren()
	local altar = CollectionService:GetTagged("LegacyAltar")[1]
	local top = altar and altar.PrimaryPart
	if not top then
		return
	end
	local ground = top.CFrame * CFrame.new(0, -1.5, 0)
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	local slot = 0
	for _, player in list do
		local data = DataService.get(player)
		local mentor = data and data.legacy.lineage[#data.legacy.lineage]
		if mentor and slot < 16 then
			slot += 1
			local side = slot % 2 == 1 and -1 or 1
			local x = side * (9.5 + 3.4 * ((slot - 1) // 2)) -- alternan a izquierda y derecha del altar
			local statue = Figures.statue(folder, ground * CFrame.new(x, 0, -1), mentor.name,
				string.format("Mentor de %s · Gen. %d", player.DisplayName, mentor.gen))
			statue.Name = tostring(player.UserId)
		end
	end
end

-- Mutador "Gravedad baja": el personaje salta más y cae despacio.
local function applyGravity(player, character)
	local data = DataService.get(player)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not data or not root or not humanoid or not Legacy.effects(data).lowGravity then
		return
	end
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 7.2 * 1.5
	local attachment = Instance.new("Attachment")
	attachment.Name = "Ingravidez"
	attachment.Parent = root
	local force = Instance.new("VectorForce")
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity * 0.5, 0)
	force.Parent = attachment
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = actions[action]
	if not data or not handler then
		return false
	end
	if action ~= "Info" and not DataService.abierta(player) then -- ya se ha guardado para irse: aquí se diría que sí y allí no estaría
		return false, "Estás de viaje. Prueba otra vez al llegar"
	end
	-- El relevo no se cruza con una compra a medio guardar: si fallaba, sus monedas volvían a la era nueva, y si tardaba,
	-- su robot entraba en ella. Y mientras el relevo se guarda no empieza ninguna (josemi, 25-12).
	local aparte = action == "Pass"
	if aparte and not DataService.apartar(player) then
		return false, "Guardando tu partida. Prueba otra vez en unos segundos"
	end
	local ok, success, result = pcall(handler, player, data, arg)
	if aparte then -- también si ha fallado: si no, no podría volver a comprar
		DataService.soltar(player)
	end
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
		task.defer(LegacyService.refreshMentors)
	end)
	CollectionService:GetInstanceAddedSignal("LegacyAltar"):Connect(function()
		task.defer(LegacyService.refreshMentors)
	end)
	MissionService.onZoneOpened = LegacyService.zoneOpened
	MissionService.onFeed = LegacyService.lessonFeed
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
				character:WaitForChild("HumanoidRootPart", 5)
				task.wait(0.5) -- que el personaje esté montado para medir su masa
				applyGravity(player, character)
				LegacyService.refreshMentors()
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
