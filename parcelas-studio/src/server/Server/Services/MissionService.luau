-- Misiones de Drillverse:
--   * Tablones de encargos: los 3 encargos de cada zona se repiten por niveles; cada nivel
--     pide más y paga más (Quests.BOARD). El nivel 1 de los tres abre la zona siguiente.
--   * Personajes (Quests.NPCS): cada uno tiene una cadena de misiones. Se habla con ellos
--     (ProximityPrompt de QuestNpcs) para recibir la misión y para cobrar el premio.
--   * Chispa: misiones sin fin, al azar según tu zona más alta.
--   * Cajas de robot, tuercas, almacén de robots y míticos.
--
-- Avisos que tiene que recibir (los llaman otros servicios):
--   progress(player, data, zona, "break" | "ore" | "mechanic", mineral, cantidad)
--   event(player, data, "shiny" | "sell" | "mine" | "enemies" | "boss", { zone, amount })
--     "boss" (lo llama CombatService al caer un jefe): da vales de geoda, una caja y experiencia.
--   playerLoaded(player, data)  al cargar sus datos (convierte datos viejos y envía el estado)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Miners = require(Shared.Config.Miners)
local Quests = require(Shared.Config.Quests)
local Parcelas = require(Shared.Config.Parcelas)
local Gacha = require(Shared.Config.Gacha)
local Legacy = require(Shared.Config.Legacy)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)
local Compra = require(Shared.Compra)
local hayRegiones, Regiones = pcall(require, Shared.Config:FindFirstChild("Regiones")) -- del integrador: puede no estar

local DataService = require(script.Parent.DataService)
local EncargosService = require(script.Parent.EncargosService)
local Onboarding = require(script.Parent.Onboarding)

local MissionService = {}
local GameService -- se enlaza en start para no requerirse en círculo
local remotes = {}
local rng = Random.new()

local function notify(player, text)
	GameService.notify(player, text)
end

------------------------------------------------------------------ EXPERIENCIA
-- Con un amigo en el servidor se gana un 10 % más (Formulas.FRIEND_XP).
local withFriend = {}

local function refreshFriends()
	local players = game:GetService("Players"):GetPlayers()
	for _, player in players do
		local found = false
		for _, other in players do
			if other ~= player then
				local ok, isFriend = pcall(player.IsFriendsWith, player, other.UserId)
				if ok and isFriend then
					found = true
					break
				end
			end
		end
		withFriend[player] = found or nil
	end
end

function MissionService.hasFriend(player)
	return withFriend[player] == true
end

function MissionService.addXp(player, data, amount)
	if withFriend[player] then
		amount *= 1 + Formulas.FRIEND_XP
	end
	amount *= Legacy.effects(data).xp
	local gained = Formulas.addXp(data, amount)
	if gained > 0 then
		notify(player, string.format("¡Nivel %d! Tu taladro pega un %d %% más", data.level, math.floor((Formulas.levelBonus(data) - 1) * 100 + 0.5)))
		if remotes.LevelUp then
			remotes.LevelUp:FireClient(player, data.level)
		end
	end
	return gained
end

------------------------------------------------------------------ ROBODÉX
-- El premio de cada 10 entradas, si aún no se ha cobrado (data.dexClaimed: cada uno, una sola vez).
local function dexRewards(player, data)
	local milestones = math.floor(Formulas.dexCount(data) / Gacha.DEX_STEP)
	while data.dexClaimed < milestones do
		data.dexClaimed += 1
		local reward = Gacha.dexReward(data.dexClaimed)
		local parts = {}
		if reward.tuercas then
			data.tuercas += reward.tuercas
			table.insert(parts, reward.tuercas .. " tuercas")
		end
		if reward.tickets then
			data.tickets += reward.tickets
			table.insert(parts, reward.tickets .. " vales de geoda")
		end
		if reward.slot then
			data.questSlots += reward.slot
			table.insert(parts, "+1 hueco de robot")
		end
		notify(player, string.format("Robodéx: %d robots. Premio: %s y +1 %% de suerte", data.dexClaimed * Gacha.DEX_STEP, table.concat(parts, ", ")))
	end
end

-- Apunta el robot y da el premio de cada 10 entradas nuevas.
local function addToDex(player, data, robotId)
	if data.dex[robotId] then
		return
	end
	data.dex[robotId] = true
	dexRewards(player, data)
end

-- Apunta los robots que ya tienes y no salían, y da lo pendiente. Comprar con monedas no pasaba por aquí: con 9
-- especies y una compra, la décima aparecía al volver a entrar y sin premio (Codex, 25-12). Lo llama MinerService
-- cada vez que cambian tus robots, y playerLoaded al entrar.
function MissionService.apuntar(player, data)
	for _, list in { data.miners, data.stored } do
		for id, count in list do
			if count > 0 and Miners.byId[id] then
				addToDex(player, data, id)
				Onboarding.log(player, data, "first_robot") -- venga de donde venga; se apunta una sola vez
			end
		end
	end
	dexRewards(player, data)
end

------------------------------------------------------------------ ROBOTS Y CAJAS
-- Da un robot: a la mina si cabe, si no al almacén. quiet = sin avisos (tiradas múltiples).
function MissionService.grantRobot(player, data, robotId, from, quiet)
	local def = Miners.byId[robotId]
	if not def then
		warn("[MissionService] Robot desconocido:", robotId)
		return
	end
	local isNew = not data.dex[robotId]
	addToDex(player, data, robotId)
	if robotId == "Minibot" and from == "quest" then
		Onboarding.log(player, data, "first_robot")
	end
	local where
	if Formulas.minerCount(data) < Formulas.mineSlots(data) then
		data.miners[robotId] = (data.miners[robotId] or 0) + 1
		where = "ya trabaja en tu mina"
	else
		data.stored[robotId] = (data.stored[robotId] or 0) + 1
		where = "está en tu almacén (no caben más en la mina)"
	end
	if not quiet then
		remotes.RobotGot:FireClient(player, robotId, from, where, isNew)
		if not Quests.CRATES[from] then -- el de una caja lo enseña CrateOpening: el aviso destripaba la sorpresa
			notify(player, string.format("¡%s %s! %s", def.name, Miners.RARITY[def.rarity].name:lower(), where))
		end
		GameService.MinersChangedFire(player)
	end
	return where, isNew
end

-- Saca un robot de una caja: primero la rareza y luego uno de esa rareza de las zonas
-- abiertas de la región de la caja. Si no hay ninguno de esa rareza, baja una.
function MissionService.rollCrate(data, crateId)
	local crate = Quests.CRATES[crateId]
	local total = 0
	for _, weight in crate.odds do
		total += weight
	end
	local roll, rarity = rng:NextNumber(0, total), nil
	for _, key in { "C", "PC", "R", "E", "L", "M" } do
		local weight = crate.odds[key]
		if weight then
			roll -= weight
			if roll <= 0 then
				rarity = key
				break
			end
		end
	end
	rarity = rarity or "C"
	local order = { "M", "L", "E", "R", "C" }
	local start = table.find(order, rarity)
	for i = start, #order do
		local pool = {}
		for _, def in Miners.list do
			local region = Fields[def.zone].region
			local inRegion = region == crate.region or (def.rarity == "M")
			if def.rarity == order[i] and def.currency ~= "robux" and def.currency ~= "gacha" and inRegion and def.zone <= data.zones then
				table.insert(pool, def.id)
			end
		end
		if #pool > 0 then
			return pool[rng:NextInteger(1, #pool)]
		end
	end
	return "Minibot"
end

function MissionService.openCrate(player, data, crateId)
	local robotId = MissionService.rollCrate(data, crateId)
	local where, isNew = MissionService.grantRobot(player, data, robotId, crateId)
	remotes.CrateOpened:FireClient(player, crateId, robotId, where, isNew)
end

-- Premio de una misión. power = potencia de la zona del personaje (para las monedas).
-- Devuelve el texto de lo que ha dado; quiet = no avisa (quien llama lo junta en su propio aviso).
local function giveReward(player, data, reward, power, xp, quiet)
	local parts = {}
	if xp then
		MissionService.addXp(player, data, xp)
	end
	if reward.tickets then
		data.tickets += reward.tickets
		table.insert(parts, reward.tickets .. (reward.tickets == 1 and " vale de geoda" or " vales de geoda"))
	end
	if reward.coins then
		local coins = GameService.addCoins(player, data, reward.coins * power)
		table.insert(parts, NumberFormat(coins) .. " monedas")
	end
	if reward.tuercas then
		local era = data.legacy and data.legacy.era or 0 -- los descendientes pagan más
		local tuercas = math.floor(reward.tuercas * Legacy.effects(data).tuercas * (1 + Legacy.QUEST_TUERCAS * era))
		data.tuercas += tuercas
		table.insert(parts, tuercas .. " tuercas")
	end
	if reward.slot then
		data.questSlots += reward.slot
		table.insert(parts, "+" .. reward.slot .. " hueco de robot")
	end
	for _, key in { "robot", "robot2" } do
		if reward[key] then
			MissionService.grantRobot(player, data, reward[key], "quest")
		end
	end
	if reward.crate then
		MissionService.openCrate(player, data, reward.crate)
	end
	local text = table.concat(parts, ", ")
	if #parts > 0 and not quiet then
		notify(player, "Premio: " .. text)
	end
	return text
end

-- Míticos: se dan solos una vez.
local function checkMythics(player, data)
	local rares = 0
	for _, field in Fields do
		if data.album[field.rocks[5].id] then
			rares += 1
		end
	end
	if rares >= #Fields and not data.mythics.Nucleo then
		data.mythics.Nucleo = true
		MissionService.grantRobot(player, data, "Nucleo", "mythic")
	end
	local chains = 0
	for _, npc in Quests.NPCS do
		if npc.chain and type(npc.place) == "number" and (data.quests[npc.id] and data.quests[npc.id].step or 0) > #npc.chain then
			chains += 1
		end
	end
	if (chains >= #Fields or EncargosService.completos(data) >= #Fields) and not data.mythics.Viviente then
		data.mythics.Viviente = true
		MissionService.grantRobot(player, data, "Viviente", "mythic")
	end
end

------------------------------------------------------------------ TEXTO DE UNA MISIÓN
function MissionService.questText(quest, goal)
	goal = goal or quest.goal
	if quest.text:find("%%s") then
		return string.format(quest.text, NumberFormat(goal))
	elseif quest.text:find("%%d") then
		return string.format(quest.text, goal)
	end
	return quest.text
end

-- Progreso de una misión: las "de estado" se miran en los datos; el resto, contador.
local function stateValue(data, kind)
	if kind == "drill" then
		return data.drill
	elseif kind == "zone" then
		return data.zones
	elseif kind == "robots" then
		return Formulas.minerCount(data) + Formulas.storedCount(data)
	elseif kind == "mineLevel" then
		return data.mine.Level + 1
	elseif kind == "album" then
		local n = 0
		for _ in data.album do
			n += 1
		end
		return n
	end
	return nil
end

-- Objetivo de una misión de personaje en la Era del jugador: lo que se cuenta sube con la
-- Era; lo que se mira en los datos (llegar a una zona, tener un taladro) no.
local function goalOf(data, quest)
	local era = data.legacy and data.legacy.era or 0
	if era <= 0 or stateValue(data, quest.kind) then
		return quest.goal
	end
	return Legacy.questGoal(quest.goal, era)
end
MissionService.goalOf = goalOf

local function questProgress(data, quest, counter)
	return math.min(stateValue(data, quest.kind) or counter or 0, goalOf(data, quest))
end

-- ¿Cuenta este aviso para esta misión?
local function matches(quest, kind, info)
	if quest.kind ~= kind then
		return false
	end
	if quest.zone and quest.zone ~= info.zone then
		return false
	end
	if quest.ore and quest.ore ~= info.ore then
		return false
	end
	return true
end

-- Bujía da un premio cada dos zonas (3, 5, 7...), pero se abren de una en una. Se nombra siempre la siguiente
-- cerrada y se cuenta desde el premio anterior: con la 2 cerrada decía «Abre la parcela 3» (Codex, 25-12).
-- Devuelve el texto, las que lleva, las que son y qué falta ahora mismo (Regiones.texto), si se sabe.
local function zoneQuest(data, npc, step, quest)
	local from = 1
	for i = step - 1, 1, -1 do
		if npc.chain[i].kind == "zone" then
			from = npc.chain[i].goal
			break
		end
	end
	local nextId = math.min(data.zones + 1, quest.goal)
	local falta
	if hayRegiones and Regiones.texto and data.zones < quest.goal then
		local ok, text = pcall(Regiones.texto, data, nextId)
		falta = ok and type(text) == "string" and text ~= "" and text or nil
	end
	return Quests.abreZona(nextId), math.clamp(data.zones - from, 0, quest.goal - from), quest.goal - from, falta
end

------------------------------------------------------------------ PERSONAJES
local function npcPower(npc, data)
	local zone = type(npc.place) == "number" and npc.place or math.max(data.zones, 1)
	return Fields[zone].requiredPower
end

-- Estado de la misión actual de un personaje:
--   "new" (aún no has hablado), "active", "ready" (cobrar), "locked" (maestría), "done".
function MissionService.npcStatus(data, npc)
	local entry = data.quests[npc.id]
	if npc.repeatable then
		if data.zones < Quests.CHISPA.unlockZone then
			return "locked"
		end
		local current = data.chispa.kind and data.chispa
		if not current then
			return "new"
		end
		return (current.progress or 0) >= current.goal and "ready" or "active"
	end
	if not entry then
		return "new"
	end
	local quest = npc.chain[entry.step]
	if not quest then
		return "done"
	end
	if quest.mastery and data.zones < Quests.masteryZone(npc) then
		return "locked"
	end
	return questProgress(data, quest, entry.progress) >= goalOf(data, quest) and "ready" or "active"
end

-- Nueva misión de Chispa al azar, con tu zona más alta.
local function newChispa(data)
	local templates = Quests.CHISPA.templates
	local template = templates[rng:NextInteger(1, #templates)]
	local zone = math.max(data.zones - rng:NextInteger(0, 1), 1)
	local field = Fields[zone]
	local scale = 1 + data.zones * 0.08
	local quest = { kind = template.kind, zone = nil, progress = 0 }
	if template.kind == "break" then
		quest.zone, quest.goal = zone, math.floor(template.goal * scale)
		quest.text = string.format(template.text, quest.goal, field.name)
	elseif template.kind == "ore" then
		local rock = field.rocks[rng:NextInteger(1, 4)]
		quest.ore, quest.goal = rock.id, math.floor(template.goal * scale)
		quest.text = string.format(template.text, quest.goal, rock.id)
	elseif template.kind == "sell" then
		quest.goal = math.floor(template.goal * field.requiredPower * scale)
		quest.text = string.format(template.text, NumberFormat(quest.goal))
	else
		quest.goal = math.floor(template.goal * scale)
		quest.text = string.format(template.text, quest.goal)
	end
	local done = data.chispa.done or 0
	quest.done = done
	data.chispa = quest
end

local function chispaReward(data)
	local R = Quests.CHISPA.reward
	local reward = { tuercas = R.tuercas + R.tuercasPerZone * data.zones, coins = R.coins }
	if ((data.chispa.done or 0) + 1) % Quests.CHISPA.crateEvery == 0 then
		reward.crate = Quests.REGION_CRATE[Fields[data.zones].region]
	end
	return reward
end

-- Hablar con un personaje: saludo, cobrar y recibir la siguiente misión.
-- Devuelve lo que enseña el diálogo del cliente.
function MissionService.talk(player, npcId)
	local data = DataService.get(player)
	local npc = Quests.byId[npcId]
	if not data or not npc then
		return
	elseif not DataService.abierta(player) then -- el premio se daría aquí y al llegar no estaría; allí se puede volver a pedir
		GameService.notify(player, GameService.DE_VIAJE)
		return
	end
	local status = MissionService.npcStatus(data, npc)
	local lines = {}
	if npc.repeatable then
		if status == "locked" then
			table.insert(lines, "Vuelve cuando hayas abierto " .. Fields[Quests.CHISPA.unlockZone].name .. ".")
		else
			if status == "ready" then
				giveReward(player, data, chispaReward(data), Fields[data.zones].requiredPower, 40 + 10 * data.zones)
				data.chispa.done = (data.chispa.done or 0) + 1
				data.chispa.kind = nil
				table.insert(lines, "¡Genial! Aquí tienes. ¿Otra?")
			elseif status == "new" then
				table.insert(lines, npc.hello)
			end
			if not data.chispa.kind then
				newChispa(data)
			end
			table.insert(lines, "Misión: " .. data.chispa.text)
		end
	else
		local entry = data.quests[npc.id]
		if status == "new" then
			data.quests[npc.id] = { step = 1, progress = 0 }
			entry = data.quests[npc.id]
			local era = data.legacy and data.legacy.era or 0
			local mentor = data.legacy and data.legacy.lineage[#data.legacy.lineage]
			if era > 0 and mentor then -- en otra Era te recibe un descendiente
				local hello = Legacy.DESCENDANT_HELLO[(#npc.id + era) % #Legacy.DESCENDANT_HELLO + 1]
				table.insert(lines, "Soy " .. Legacy.descendant(npc.name, era) .. ". " .. string.format(hello, mentor.name))
			else
				table.insert(lines, npc.hello)
			end
		elseif status == "ready" then
			local quest = npc.chain[entry.step]
			local zone = type(npc.place) == "number" and npc.place or data.zones
			giveReward(player, data, quest.reward, npcPower(npc, data), 60 + 20 * zone)
			entry.step += 1
			entry.progress = 0
			table.insert(lines, "¡Lo has conseguido! Toma tu premio.")
			checkMythics(player, data)
		end
		status = MissionService.npcStatus(data, npc)
		local quest = npc.chain[entry.step]
		if status == "done" then
			table.insert(lines, "Ya has hecho todo lo que te podía pedir. ¡Gracias!")
		elseif status == "locked" then
			table.insert(lines, "Tengo algo difícil para ti. Vuelve cuando hayas abierto " .. Fields[Quests.masteryZone(npc)].name .. ".")
		else
			table.insert(lines, string.format("Misión %d de %d: %s", entry.step, #npc.chain, MissionService.questText(quest, goalOf(data, quest))))
		end
	end
	MissionService.tryUnlock(player, data)
	GameService.sync(player)
	MissionService.sync(player)
	remotes.QuestDialog:FireClient(player, npc.id, lines)
end

-- Misiones con auto = true: al cumplirse se cobran solas y empieza la siguiente.
-- Se repite si la nueva ya está cumplida (por ejemplo, el taladro comprado antes).
-- El paso avanza antes de dar el premio: no se puede cobrar dos veces.
local advancing = {}
local function autoAdvance(player, data, npc)
	local entry = data.quests[npc.id]
	if not entry or not npc.chain or advancing[player] then
		return false
	end
	advancing[player] = true
	local advanced = false
	local ok, err = pcall(function()
		while true do
			local quest = npc.chain[entry.step]
			if not quest or not quest.auto or MissionService.npcStatus(data, npc) ~= "ready" then
				break
			end
			local goal = goalOf(data, quest)
			entry.step += 1
			entry.progress = 0
			advanced = true
			local zone = type(npc.place) == "number" and npc.place or data.zones
			-- Un solo aviso por encargo: qué era y qué ha dado. El premio va aparte de la venta, que se ve
			-- en la ficha de monedas. La misión siguiente ya la enseña la tarjeta del objetivo.
			local premio = giveReward(player, data, quest.reward, npcPower(npc, data), 60 + 20 * zone, true)
			notify(player, "¡Encargo hecho! " .. MissionService.questText(quest, goal) .. (if premio ~= "" then ". Premio: " .. premio else ""))
		end
	end)
	advancing[player] = nil
	if not ok then
		warn("[MissionService] autoAdvance", npc.id, err)
	end
	if advanced then
		checkMythics(player, data)
		GameService.sync(player)
	end
	return advanced
end

local function autoAdvanceAll(player, data)
	local advanced = false
	for _, npc in Quests.NPCS do
		if npc.chain and autoAdvance(player, data, npc) then
			advanced = true
		end
	end
	return advanced
end

------------------------------------------------------------------ TABLONES
local function advanceBoard(player, data, fieldId, index, amount)
	local key = tostring(fieldId)
	data.missions[key] = data.missions[key] or { 0, 0, 0 }
	data.boardLevels[key] = data.boardLevels[key] or { 0, 0, 0 }
	local progress = data.missions[key][index] + amount
	while true do
		local level = data.boardLevels[key][index] + 1
		local goal = Formulas.boardGoal(fieldId, index, level, data)
		if progress < goal then
			break
		end
		progress -= goal
		data.boardLevels[key][index] = level
		local coins, tuercas = Formulas.boardReward(fieldId, level)
		coins = GameService.addCoins(player, data, coins)
		tuercas = math.floor(tuercas * Legacy.effects(data).tuercas)
		data.tuercas += tuercas
		MissionService.addXp(player, data, 30 + 10 * fieldId)
		notify(player, string.format("¡Meta de la parcela! Premio: %s monedas y %d tuercas", NumberFormat(coins), tuercas))
		if level % Quests.BOARD.CRATE_EVERY == 0 then
			MissionService.openCrate(player, data, Quests.REGION_CRATE[Fields[fieldId].region])
		end
	end
	data.missions[key][index] = progress
end

-- Los especialistas que te acompañan cuentan doble en la mecánica de su zona.
local function specialistBoost(data, fieldId)
	for id, count in data.followers do
		local def = Miners.byId[id]
		if count > 0 and def and def.role == "especialista" and def.zone == fieldId then
			return 2
		end
	end
	return 1
end

------------------------------------------------------------------ AVISOS
local function feed(player, data, kind, info)
	local amount = info.amount or 1
	if MissionService.onFeed then -- lo usa LegacyService (lecciones del mentor)
		MissionService.onFeed(player, data, kind, amount)
	end
	local changed = false
	-- Personajes
	for _, npc in Quests.NPCS do
		local entry = data.quests[npc.id]
		local quest = entry and npc.chain and npc.chain[entry.step]
		if quest and not stateValue(data, quest.kind) and MissionService.npcStatus(data, npc) == "active" and matches(quest, kind, info) then
			local goal = goalOf(data, quest)
			entry.progress = math.min((entry.progress or 0) + amount, goal)
			changed = true
			if entry.progress >= goal and not quest.auto then
				notify(player, Legacy.descendant(npc.name, data.legacy and data.legacy.era or 0) .. ": ¡misión cumplida! Ven a por tu premio")
			end
		end
	end
	-- Chispa
	local chispa = data.chispa
	if chispa.kind and (chispa.progress or 0) < chispa.goal and matches(chispa, kind, info) then
		chispa.progress = math.min(chispa.progress + amount, chispa.goal)
		changed = true
		if chispa.progress >= chispa.goal then
			notify(player, "Chispa: ¡misión cumplida! Ven a por tu premio")
		end
	end
	if autoAdvanceAll(player, data) then
		changed = true
	end
	if EncargosService.avisa(player, data, kind, info) then
		checkMythics(player, data)
		changed = true
	end
	return changed
end

-- kind: "break" (romper rocas), "ore" (conseguir un mineral) o "mechanic".
-- plaza = piedra de bienvenida (StarterQuarry): vale para Bujía y las misiones del día, pero no para las metas
-- de la parcela. Antes se llegaba a la Pradera con 5 de 12 rocas hechas sin haber picado allí ninguna.
-- fila = capa de la mina en la que estaba la roca (Config/Niveles), para los encargos de bajar.
function MissionService.progress(player, data, fieldId, kind, ore, amount, plaza, fila)
	local field = Fields[fieldId]
	if not field or fieldId > data.zones then
		return
	end
	amount = amount or 1
	if kind == "mechanic" then
		amount *= specialistBoost(data, fieldId)
	end
	for i, mission in field.missions do
		if not plaza and mission.kind == kind and (kind ~= "ore" or mission.ore == ore) then
			advanceBoard(player, data, fieldId, i, amount)
		end
	end
	feed(player, data, kind, { zone = if plaza then 0 else fieldId, ore = ore, amount = amount, fila = fila }) -- la plaza no es ninguna zona
	MissionService.tryUnlock(player, data)
	MissionService.sync(player)
end

-- Avisos que no son de los tablones: shiny, sell, mine, enemies.
function MissionService.event(player, data, kind, info)
	info = info or {}
	if kind == "boss" then
		-- Jefe de región derrotado: 2 vales, la caja de su región y experiencia.
		local zone = math.clamp(tonumber(info.zone) or data.zones, 1, #Fields)
		data.tickets += 2
		MissionService.addXp(player, data, 100 + 30 * zone)
		notify(player, "¡Jefe derrotado! +2 vales de geoda")
		MissionService.openCrate(player, data, Quests.REGION_CRATE[Fields[zone].region])
		feed(player, data, kind, info)
		GameService.sync(player)
		MissionService.sync(player)
		return
	end
	if feed(player, data, kind, info) then
		MissionService.sync(player)
	end
end

-- Abre la zona siguiente si ya se cumple todo.
function MissionService.tryUnlock(player, data)
	local nextId = data.zones + 1
	-- Con un taladro mucho mejor se pueden abrir varias parcelas de golpe (modo parcelas: solo potencia).
	while Fields[nextId] and Formulas.fieldUnlocked(data, nextId) do
		data.zones = nextId
		notify(player, "¡Zona abierta: " .. Fields[nextId].name .. "!")
		if MissionService.onZoneOpened then -- lo usa LegacyService (la sombra del mentor)
			MissionService.onZoneOpened(player, data, nextId)
		end
		if nextId == 2 then
			Onboarding.log(player, data, "zone_2")
		end
		MissionService.sync(player)
		nextId = data.zones + 1
	end
	-- Misiones automáticas que se miran en los datos (taladro comprado, zona abierta).
	if autoAdvanceAll(player, data) then
		MissionService.sync(player)
	end
end

------------------------------------------------------------------ ROBOTS: TUERCAS Y ALMACÉN
local actions = {}

-- Tuercas del siguiente nivel, o nil si ya está al máximo (el mismo tope que en la tienda: RobotWork.upgradeCost).
local function tuercasPara(data, id)
	return if (data.minerLevels[id] or 0) >= Miners.MAX_LEVEL then nil else Formulas.minerUpgradeCost(data, id)
end

-- visto = { precio = las tuercas que enseñaba la ficha }: dos toques seguidos pagaban 20 + 60 y subían dos niveles.
-- Si no coincide no se cobra; onRobotRequest manda la ficha con el precio de ahora.
function actions.Upgrade(player, data, id, visto)
	local def = Miners.byId[id]
	if not def or ((data.miners[id] or 0) + (data.stored[id] or 0)) == 0 then
		return false, "Primero consigue ese robot"
	end
	local cost = tuercasPara(data, id)
	if not cost then
		return false, "Nivel máximo"
	end
	local wrong, info = Compra.revisar(visto, cost, data.tuercas)
	if wrong then
		if info.motivo == "monedas" then
			wrong = "Te faltan " .. NumberFormat(info.falta) .. " tuercas"
		end
		return false, wrong, info
	end
	data.tuercas -= cost
	data.minerLevels[id] = (data.minerLevels[id] or 0) + 1
	GameService.MinersChangedFire(player)
	return true, def.name .. " sube a nivel " .. data.minerLevels[id]
end

-- De la mina al almacén.
function actions.Store(player, data, id)
	if (data.miners[id] or 0) == 0 then
		return false
	end
	data.miners[id] -= 1
	data.followers[id] = math.min(data.followers[id] or 0, data.miners[id])
	data.stored[id] = (data.stored[id] or 0) + 1
	GameService.MinersChangedFire(player)
	return true
end

-- Del almacén a la mina.
function actions.Deploy(player, data, id)
	if (data.stored[id] or 0) == 0 then
		return false
	end
	if Formulas.minerCount(data) >= Formulas.mineSlots(data) then
		return false, "No caben más robots: guarda uno o amplía los huecos"
	end
	data.stored[id] -= 1
	data.miners[id] = (data.miners[id] or 0) + 1
	GameService.MinersChangedFire(player)
	return true
end

-- Desguazar un robot del almacén: da tuercas según su rareza.
function actions.Scrap(player, data, id)
	local def = Miners.byId[id]
	if not def or (data.stored[id] or 0) == 0 then
		return false
	end
	data.stored[id] -= 1
	local tuercas = Formulas.minerScrap(id)
	data.tuercas += tuercas
	return true, string.format("%s desguazado: +%d tuercas", def.name, tuercas)
end

local function onRobotRequest(player, action, id, visto)
	local data = DataService.get(player)
	local handler = actions[action]
	if not data or not handler or type(id) ~= "string" then
		return false
	elseif not DataService.abierta(player) then -- ya se ha guardado para irse: decía que sí y al llegar no estaba (josemi, 25-12)
		return false, GameService.DE_VIAJE -- la mochila enseña lo que se le contesta
	end
	local ok, message, info = handler(player, data, id, visto)
	if ok then
		GameService.sync(player)
	end
	if ok or info then
		MissionService.sync(player)
	end
	return ok, message, info
end

------------------------------------------------------------------ ESTADO PARA EL CLIENTE
-- Con las parcelas, los doce personajes de zona no están en el mapa: ni la tarjeta ni la ventana pueden mandar
-- «Habla con Abuelo Azadón». Lo que llevaran hecho sigue guardado, y si vuelven al mapa, vuelven sus misiones.
local enMapa = {}
local function ausente(npc)
	return Parcelas.ON and type(npc.place) == "number" and not enMapa[npc.id]
end

function MissionService.snapshot(data)
	local npcs = {}
	for _, npc in Quests.NPCS do
		if ausente(npc) then
			continue
		end
		local status = MissionService.npcStatus(data, npc)
		local info = { status = status }
		if npc.repeatable then
			if data.chispa.kind then
				info.text, info.progress, info.goal = data.chispa.text, data.chispa.progress or 0, data.chispa.goal
				info.done = data.chispa.done or 0
			end
		else
			local entry = data.quests[npc.id]
			local quest = entry and npc.chain[entry.step]
			info.step, info.total = entry and entry.step or 0, #npc.chain
			if quest then
				info.text = MissionService.questText(quest, goalOf(data, quest))
				info.progress, info.goal = questProgress(data, quest, entry.progress), goalOf(data, quest)
				info.reward = quest.reward
				if quest.kind == "zone" then
					info.text, info.progress, info.goal, info.falta = zoneQuest(data, npc, entry.step, quest)
				end
			end
		end
		npcs[npc.id] = info
	end
	local robots = {}
	for _, def in Formulas.ownedDefs(data) do
		local active, stored = data.miners[def.id] or 0, data.stored[def.id] or 0
		if active + stored > 0 then
			robots[def.id] = {
				active = active, stored = stored, followers = data.followers[def.id] or 0,
				level = data.minerLevels[def.id] or 0,
				power = Formulas.minerPower(data, def.id),
				upgradeCost = tuercasPara(data, def.id) or false,
			}
		end
	end
	return {
		tuercas = data.tuercas,
		tickets = data.tickets,
		level = data.level,
		xp = data.xp,
		xpNeed = Formulas.xpNeed(data.level),
		friendBonus = false,
		dex = data.dex,
		boardLevels = data.boardLevels,
		missions = data.missions,
		zones = data.zones,
		npcs = npcs,
		robots = robots,
		slots = Formulas.mineSlots(data),
		used = Formulas.minerCount(data),
		encargos = EncargosService.snapshot(data),
	}
end

-- Igual que GameService.sync: las peticiones seguidas se juntan en un envío cada SYNC_INTERVAL.
-- Romper una roca avisaba dos veces (encargo de romper y encargo de mineral) y cada aviso
-- montaba y mandaba la foto completa de misiones y robots.
local SYNC_INTERVAL = 0.2
local syncDirty, lastSync = {}, {}

function MissionService.syncNow(player)
	local data = DataService.get(player)
	syncDirty[player] = nil
	if data and remotes.QuestState then
		lastSync[player] = os.clock()
		local snap = MissionService.snapshot(data)
		snap.era = data.legacy and data.legacy.era or 0
		snap.friendBonus = withFriend[player] == true
		remotes.QuestState:FireClient(player, snap)
	end
end

function MissionService.sync(player)
	if os.clock() - (lastSync[player] or 0) >= SYNC_INTERVAL then
		MissionService.syncNow(player)
	else
		syncDirty[player] = true
	end
end

game:GetService("RunService").Heartbeat:Connect(function()
	local now = os.clock()
	for player in syncDirty do
		if not player.Parent then
			syncDirty[player], lastSync[player] = nil, nil
		elseif now - (lastSync[player] or 0) >= SYNC_INTERVAL then
			MissionService.syncNow(player)
		end
	end
end)

------------------------------------------------------------------ DATOS VIEJOS
-- Los encargos que ya tenías hechos cuentan como nivel 1.
function MissionService.migrate(data)
	for key, list in data.missions do
		local fieldId = tonumber(key)
		local field = fieldId and Fields[fieldId]
		if field and not data.boardLevels[key] then
			data.boardLevels[key] = { 0, 0, 0 }
			for i, mission in field.missions do
				if (list[i] or 0) >= mission.goal then
					data.boardLevels[key][i] = 1
					list[i] = 0
				end
			end
		end
	end
	-- Las zonas ya abiertas tienen hecho el nivel 1 aunque no quede apuntado. Con las parcelas no: se abren sin
	-- las metas, así que quien volvía con 11 de 12 se encontraba 11 de 30 y sin su premio (Codex, 25-12).
	for fieldId = 1, if Parcelas.ON then 0 else data.zones - 1 do
		local key = tostring(fieldId)
		data.boardLevels[key] = data.boardLevels[key] or { 0, 0, 0 }
		data.missions[key] = data.missions[key] or { 0, 0, 0 }
		for i = 1, 3 do
			data.boardLevels[key][i] = math.max(data.boardLevels[key][i], 1)
		end
	end
	-- Robodéx de quien ya tenía robots: se apuntan sin dar premios dos veces.
	for _, list in { data.miners, data.stored } do
		for id, count in list do
			if count > 0 and Miners.byId[id] then
				data.dex[id] = true
			end
		end
	end
	data.dexClaimed = math.max(data.dexClaimed, 0)
	-- Los huecos del Robodéx se perdían al dar el relevo de era. Como los de misión se suman a ellos, tener menos de los
	-- cobrados solo puede ser eso: se devuelven.
	data.questSlots = math.max(data.questSlots or 0, Gacha.dexSlots(data))
	-- Robots que ya no existen: se quitan.
	for _, list in { data.miners, data.stored, data.followers } do
		for id in list do
			if not Miners.byId[id] then
				list[id] = nil
			end
		end
	end
end

function MissionService.playerLoaded(player, data)
	-- Cuenta nueva: sin rocas, sin monedas ganadas y sin haber hablado con nadie.
	local isNew = (data.rocksBroken or 0) == 0 and (data.lifetimeEarned or 0) == 0 and next(data.quests) == nil
	MissionService.migrate(data)
	-- La cadena de Bujía empieza sola: así cuentan las primeras rocas sin ir antes a hablar
	-- con ella. A quien ya la tenía empezada no se le toca.
	local guide = Quests.byId[Quests.GUIDE_NPC]
	if guide and not data.quests[guide.id] then
		data.quests[guide.id] = { step = 1, progress = 0 }
	end
	Onboarding.playerLoaded(player, data, isNew)
	MissionService.apuntar(player, data)
	-- Quien tenía cumplida y sin cobrar una misión automática la cobra ahora, una vez.
	autoAdvanceAll(player, data)
	EncargosService.playerLoaded(player, data)
	checkMythics(player, data)
	MissionService.sync(player)
end

------------------------------------------------------------------ ARRANQUE
function MissionService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local Players = game:GetService("Players")
	Players.PlayerAdded:Connect(function()
		task.delay(3, refreshFriends)
	end)
	Players.PlayerRemoving:Connect(function(player)
		withFriend[player] = nil
		syncDirty[player], lastSync[player] = nil, nil
		task.delay(1, refreshFriends)
	end)
	task.delay(3, refreshFriends)
	for _, name in { "QuestState", "QuestDialog", "CrateOpened", "RobotGot", "LevelUp" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local robots = Instance.new("RemoteFunction")
	robots.Name = "Robots"
	robots.OnServerInvoke = onRobotRequest
	robots.Parent = folder
	remotes.Robots = robots
	EncargosService.start(game_, MissionService)
end

-- Para los personajes del mapa (QuestNpcs).
function MissionService.bindNpc(prompt, npcId)
	enMapa[npcId] = true
	prompt.Triggered:Connect(function(player)
		MissionService.talk(player, npcId)
	end)
end

return MissionService
