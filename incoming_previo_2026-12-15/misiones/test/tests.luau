local function mod(path)
	return require(setmetatable({ path = path }, NODE_MT))
end
local Fields = mod("Shared/Config/Fields")
local Miners = mod("Shared/Config/Miners")
local Quests = mod("Shared/Config/Quests")
local Formulas = mod("Shared/Formulas")
local MissionService = mod("Services/MissionService")

local fails = 0
local function check(cond, msg)
	if cond then
		print("OK    " .. msg)
	else
		fails += 1
		print("FALLO " .. msg)
	end
end

local notes = {}
local GS = {
	notify = function(_, text) table.insert(notes, text) end,
	addCoins = function(_, data, amount)
		amount = math.max(math.floor(amount * Formulas.coinMultiplier(data)), 1)
		data.coins += amount
		return amount
	end,
	sync = function() end,
	MinersChangedFire = function() end,
}
MissionService.start(GS)
local robotsRemote
for _, o in INSTANCES do
	if o.Name == "Robots" then
		robotsRemote = o
	end
end

local function newData()
	return {
		coins = 0, runEarned = 0, lifetimeEarned = 0, drill = 1,
		upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 },
		backpack = {}, backpackCount = 0, miners = {}, minerLevels = {}, followers = {},
		mine = { Level = 0, Slots = 0, Respawn = 0, ExtraSlots = 0, Escort = 0 },
		zones = 1, missions = {}, boardLevels = {}, tuercas = 0, stored = {}, questSlots = 0,
		quests = {}, chispa = { done = 0 }, mythics = {}, album = {}, chests = {},
		rocksBroken = 0, enemiesBeaten = 0, doubleCoins = false, receipts = {},
	}
end

local P = {}
local data = newData()
SET_DATA(P, data)
MissionService.playerLoaded(P, data)

-- Jefa Bujía
MissionService.talk(P, "Bujia")
check(data.quests.Bujia and data.quests.Bujia.step == 1, "hablar con Bujía empieza la misión 1")
for _ = 1, 5 do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
check(MissionService.npcStatus(data, Quests.byId.Bujia) == "ready", "5 rocas: misión lista para cobrar")
MissionService.talk(P, "Bujia")
check((data.miners.Minibot or 0) == 1, "cobrar da un Minibot")
check(data.quests.Bujia.step == 2, "pasa a la misión 2")
MissionService.event(P, data, "sell", { amount = 50 })
check(MissionService.npcStatus(data, Quests.byId.Bujia) == "ready", "vender 50 cumple la misión 2")
MissionService.talk(P, "Bujia")
check(MissionService.npcStatus(data, Quests.byId.Bujia) == "active", "misión 3 (taladro 2) en curso")

-- Tablón
for _ = 1, 7 do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
for _ = 1, 4 do
	MissionService.progress(P, data, 1, "ore", "Cobre", 1)
end
MissionService.progress(P, data, 1, "mechanic", nil, 4)
check(Formulas.boardLevel(data, 1, 1) == 1, "tablón: rompe 12 -> nivel 1")
check(Formulas.boardLevel(data, 1, 2) == 1 and Formulas.boardLevel(data, 1, 3) == 1, "tablón: Cobre y mecánica, nivel 1")
check(data.zones == 1, "sin taladro 2 no se abre la zona 2")
data.drill = 2
MissionService.tryUnlock(P, data)
check(data.zones == 2, "con taladro 2 se abre la zona 2")
check(MissionService.npcStatus(data, Quests.byId.Bujia) == "ready", "misión de estado (taladro 2) lista sola")
check(Formulas.boardGoal(1, 1, 2) == 18 and Formulas.boardGoal(1, 1, 3) == 27, "metas 12 -> 18 -> 27")
local c1, t1 = Formulas.boardReward(1, 1)
local c2, t2 = Formulas.boardReward(1, 2)
check(c1 == 120 and c2 == 156 and t1 == 5 and t2 == 10, "premios 120+5 -> 156+10")
local before = Formulas.minerCount(data) + Formulas.storedCount(data)
for _ = 1, 18 + 27 do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
check(Formulas.boardLevel(data, 1, 1) == 3, "tablón llega a nivel 3")
check(Formulas.minerCount(data) + Formulas.storedCount(data) == before + 1, "el nivel 3 da una caja (un robot más)")

-- Abuelo Azadón
local az = Quests.byId.Azadon
MissionService.talk(P, "Azadon")
check(data.quests.Azadon.step == 1, "Azadón 1: " .. MissionService.questText(az.chain[1]))
for _ = 1, az.chain[1].goal do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
MissionService.talk(P, "Azadon")
check(data.quests.Azadon.step == 2, "Azadón 2: " .. MissionService.questText(az.chain[2]))
for _ = 1, az.chain[2].goal do
	MissionService.progress(P, data, 1, "ore", "Cobre", 1)
end
MissionService.talk(P, "Azadon")
for _ = 1, az.chain[3].goal do
	MissionService.progress(P, data, 1, "mechanic", nil, 1)
end
MissionService.talk(P, "Azadon")
check((data.miners.Topo or 0) + (data.stored.Topo or 0) == 1, "la misión 3 da el Topo Mecánico")
check(MissionService.npcStatus(data, az) == "locked", "la 4 (maestría) cerrada con zona 2")
data.zones = 3
check(MissionService.npcStatus(data, az) == "active", "con zona 3 se abre la maestría")
local p0 = data.quests.Azadon.progress
MissionService.progress(P, data, 2, "break", nil, 5)
check(data.quests.Azadon.progress == p0, "romper en otra zona no cuenta para Azadón")
for _ = 1, az.chain[4].goal do
	MissionService.progress(P, data, 1, "break", nil, 1)
end
MissionService.talk(P, "Azadon")
for _ = 1, az.chain[5].goal do
	MissionService.progress(P, data, 1, "ore", "Oro", 1)
end
MissionService.talk(P, "Azadon")
check((data.miners.Espantabot or 0) + (data.stored.Espantabot or 0) == 1, "la 5 da el Espantabot épico")
check(MissionService.npcStatus(data, az) == "done", "cadena de Azadón terminada")

-- Legendario al acabar la cadena de Barreno (zona 4)
check(Quests.byId.Barreno.chain[5].reward.robot2 == "Golem", "Barreno remata con el Gólem")

-- Chispa
check(MissionService.npcStatus(data, Quests.byId.Chispa) == "new", "Chispa disponible en zona 3")
MissionService.talk(P, "Chispa")
check(data.chispa.kind ~= nil, "Chispa da misión: " .. tostring(data.chispa.text))
data.chispa.progress = data.chispa.goal
local tBefore = data.tuercas
MissionService.talk(P, "Chispa")
check(data.tuercas > tBefore and data.chispa.done == 1 and data.chispa.kind ~= nil, "cobrar Chispa da tuercas y otra misión")

-- Potencia relativa
data.zones = 5
check(math.abs(Formulas.minerPower(data, "Minibot") - 50 * 0.15) < 1e-6, "Minibot en zona 5 = 7,5")
data.minerLevels.Minibot = 2
check(math.abs(Formulas.minerPower(data, "Minibot") - 50 * 0.15 * 1.4) < 1e-6, "Minibot nivel 2 = x1,4")
data.miners.Micelia = 1
data.followers.Micelia = 1
check(math.abs(Formulas.power(data) / Formulas.basePower(data) - 1.08) < 1e-6, "Micelia acompañando: +8 % de potencia")
check(Formulas.fieldUnlocked(data, 1), "las puertas miran la potencia base")
data.followers.Micelia = 0
local hp, value = Formulas.mineRock(data, Fields[1].rocks[1])
check(hp == math.ceil(Fields[1].rocks[1].hp * 0.25), "roca de mina: 1/4 de vida")

-- Almacén y tuercas
data.tuercas = 100
data.stored.Champibot = 1
local used = Formulas.minerCount(data)
local okUp = robotsRemote.OnServerInvoke(P, "Upgrade", "Champibot")
check(okUp and data.minerLevels.Champibot == 1 and data.tuercas == 80, "subir Champibot cuesta 20 tuercas")
local okScrap = robotsRemote.OnServerInvoke(P, "Scrap", "Champibot")
check(okScrap and (data.stored.Champibot or 0) == 0 and data.tuercas == 90, "desguazar común da 10 tuercas")
robotsRemote.OnServerInvoke(P, "Store", "Minibot")
check(Formulas.minerCount(data) == used - 1 and data.stored.Minibot == 1, "guardar en el almacén")
data.questSlots += 5
robotsRemote.OnServerInvoke(P, "Deploy", "Minibot")
check(Formulas.minerCount(data) == used and (data.stored.Minibot or 0) == 0, "sacar del almacén")

-- Cajas: reparto
local counts = {}
local d2 = newData()
d2.zones = 12
for _ = 1, 4000 do
	local id = MissionService.rollCrate(d2, "Estelar")
	local r = Miners.byId[id].rarity
	counts[r] = (counts[r] or 0) + 1
	assert(Fields[Miners.byId[id].zone].region == 3 or r == "M", "caja estelar con robot de otra región: " .. id)
end
print(string.format("      Caja Estelar x4000: R %d, E %d, L %d, M %d", counts.R or 0, counts.E or 0, counts.L or 0, counts.M or 0))
check((counts.C or 0) == 0 and (counts.L or 0) > 300, "la Caja Estelar no da comunes y da legendarios")
local d3 = newData()
d3.zones = 5
for _ = 1, 500 do
	local id = MissionService.rollCrate(d3, "Engranajes")
	assert(Miners.byId[id].zone <= 5, "caja con robot de zona cerrada: " .. id)
end
check(true, "Caja de Engranajes con zona 5: solo robots de zonas abiertas")

-- Datos viejos
local old = newData()
old.zones = 4
old.missions = { ["1"] = { 12, 4, 4 }, ["4"] = { 10, 2, 0 } }
old.miners = { Minibot = 2, Dron = 1 }
MissionService.migrate(old)
check(Formulas.boardLevel(old, 1, 1) == 1 and Formulas.boardLevel(old, 3, 2) == 1, "datos viejos: encargos hechos = nivel 1")
check(Formulas.boardLevel(old, 4, 1) == 0 and Formulas.missionProgress(old, 4, 1) == 10, "zona actual conserva su progreso")

-- Todos los robots de premios existen
for _, npc in Quests.NPCS do
	for _, q in npc.chain or {} do
		for _, key in { "robot", "robot2" } do
			if q.reward[key] then
				assert(Miners.byId[q.reward[key]], "robot que no existe: " .. q.reward[key])
			end
		end
		if q.reward.crate then
			assert(Quests.CRATES[q.reward.crate], "caja que no existe")
		end
	end
end
check(true, "todos los premios apuntan a robots y cajas que existen")
check(#Miners.list == 42, "42 robots")

print(fails == 0 and "\nTODO BIEN" or ("\nFALLOS: " .. fails))
