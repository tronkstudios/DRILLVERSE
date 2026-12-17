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
		level = 1, xp = 0, gacha = { sinceE = 0, sinceL = 0, rolls = 0 }, tickets = 0, dex = {}, dexClaimed = 0,
		luckUntil = 0, daily = 0, playSeconds = 0, passes = {}, starterBought = false,
		legacy = { gen = 1, era = 0, name = "", trait = "", pieces = {}, mutators = {}, relic = "", lineage = {}, rainUntil = 0, started = 0, hits = 0 },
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
check(math.abs(Formulas.minerPower(data, "Minibot") - 50 * 0.04) < 1e-6, "Minibot en zona 5 = 2")
data.minerLevels.Minibot = 2
check(math.abs(Formulas.minerPower(data, "Minibot") - 50 * 0.04 * 1.2) < 1e-6, "Minibot nivel 2 = x1,2")
check(math.abs(Formulas.minerPower(data, "Minibot+A") - 50 * 0.04 * 5) < 1e-6, "Minibot arcoíris pega x5")
check(Miners.byId["Minibot+G"].name == "Minibot Dorado" and Miners.byId["Nada+G"] == nil, "las mutaciones salen del robot normal")
data.miners.Micelia = 1
data.followers.Micelia = 1
check(math.abs(Formulas.power(data) / Formulas.basePower(data) / Formulas.levelBonus(data) - 1.08) < 1e-6, "Micelia acompañando: +8 % de potencia")
check(data.level > 1, "las misiones dan experiencia: nivel " .. data.level)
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
check(#Miners.list == 87, "87 robots")

------------------------------------------------------------------ GACHA
local Gacha = mod("Shared/Config/Gacha")
local GachaService = mod("Services/GachaService")
for _, luck in { 1, 1.5, 2, 3.3, 8, 50 } do
	local total = 0
	for _, p in Gacha.odds(luck) do
		total += p
	end
	check(math.abs(total - 100) < 1e-6, "los % suman 100 con suerte x" .. luck)
end
check(math.abs(Gacha.odds(2).M - 0.2) < 1e-9 and math.abs(Gacha.odds(2).L - 2) < 1e-9, "suerte x2 dobla mítico y legendario")
for c = 1, 3 do
	local n = 0
	for _, pool in Miners.capsulePool[c] do
		n += #pool
	end
	check(n == 15, "la cápsula " .. c .. " tiene 15 robotillos")
end
do
	local d = newData()
	local counts, muts, N = {}, { G = 0, A = 0 }, 200000
	local worstE, worstL = 0, 0
	for _ = 1, N do
		local id, rarity = GachaService.roll(d, 1, 1)
		counts[rarity] = (counts[rarity] or 0) + 1
		local _, m = Miners.split(id)
		if m then
			muts[m] += 1
		end
		worstE = math.max(worstE, d.gacha.sinceE)
		worstL = math.max(worstL, d.gacha.sinceL)
	end
	print(string.format("      %d tiradas: C %.2f%%  PC %.2f%%  R %.2f%%  E %.2f%%  L %.2f%%  M %.3f%% | dorado 1/%.0f  arcoíris 1/%.0f",
		N, counts.C / N * 100, counts.PC / N * 100, counts.R / N * 100, counts.E / N * 100, counts.L / N * 100, (counts.M or 0) / N * 100, N / muts.G, N / math.max(muts.A, 1)))
	check(worstE < Gacha.PITY.E and worstL < Gacha.PITY.L, "las garantías se cumplen: nunca " .. Gacha.PITY.E .. " sin épico ni " .. Gacha.PITY.L .. " sin legendario")
	check(math.abs(counts.L / N * 100 - 1) < 0.4 and (counts.M or 0) > 0, "legendario cerca del 1 % (algo más por la garantía)")
end
do
	local d = newData()
	d.zones = 6
	check(Formulas.capsuleUnlocked(d, 2) and not Formulas.capsuleUnlocked(d, 3), "cápsulas por región")
	d.dex = {}
	for i = 1, 20 do
		d.dex["x" .. i] = true
	end
	d.passes.Luck = true
	local luck = Formulas.gachaLuck(d, 0)
	check(math.abs(luck - 1.5 * 1.02) < 1e-9, "suerte = pase x1,5 y Robodéx +2 %")
	check(Formulas.minerUpgradeCost(d, "Minibot") == 20, "nivel 1 de robot: 20 tuercas")
	d.minerLevels.Minibot = 49
	check(Formulas.minerUpgradeCost(d, "Minibot") > 10000, "nivel 50 de robot: más de 10.000 tuercas, sin tope")
	local e = newData()
	check(Formulas.addXp(e, 100 + 200 + 50) == 2 and e.level == 3 and e.xp == 50, "experiencia: 100 x nivel")
end

------------------------------------------------------------------ LA ESTIRPE
local Legacy = mod("Shared/Config/Legacy")
local LegacyService = mod("Services/LegacyService")
do
	local d = newData()
	check(not Legacy.canPass(d), "sin el último taladro no hay relevo")
	local base = Legacy.effects(d)
	check(base.power == 1 and base.hardness == 1 and base.value == 1 and base.crit == 0, "primera partida: la Estirpe no cambia nada")
	local o1, o2 = Legacy.offer(1234, 1), Legacy.offer(1234, 1)
	check(#o1.heirs == 3 and #o1.pieces == 3 and #o1.mutators == 2, "se ofrecen 3 herederos, 3 piezas y 2 mutadores")
	check(o1.heirs[1].name == o2.heirs[1].name and o1.pieces[2] == o2.pieces[2], "la oferta no cambia al reabrir el menú")
	check(o1.heirs[1].trait ~= o1.heirs[2].trait and o1.pieces[1] ~= o1.pieces[2], "herederos y piezas distintos entre sí")
	-- Partida avanzada
	d.drill, d.coins, d.zones, d.level, d.xp, d.tickets, d.tuercas = 14, 5e9, 12, 40, 7, 9, 321
	d.upgrades.Power = 30
	d.miners = { Minibot = 2, Tractoron = 1, MechaDorado = 1, Champibot = 3 }
	d.starterBought = true
	d.minerLevels = { Minibot = 7, Tractoron = 2 }
	d.stored = { Minibot = 1 }
	d.dex = { Minibot = true }
	d.mine.ExtraSlots = 2
	d.mine.Slots = 5
	d.questSlots = 4
	d.passes.Vip = true
	check(Legacy.canPass(d), "con el taladro 14 se puede dar el relevo")
	local powerBefore = Formulas.power(d)
	LegacyService.reset(d, "Minibot")
	check(d.drill == 1 and d.coins == 0 and d.zones == 1 and d.upgrades.Power == 0, "el relevo reinicia taladro, monedas, zonas y mejoras")
	check(d.level == 40 and d.tickets == 9 and d.tuercas == 321 and d.dex.Minibot, "conserva nivel, vales, tuercas y Robodéx")
	check((d.miners.Minibot or 0) + (d.stored.Minibot or 0) == 1 and d.minerLevels.Minibot == 7, "te llevas un robot reliquia con su nivel")
	check((d.miners.MechaDorado or 0) + (d.stored.MechaDorado or 0) == 1, "los robots de Robux no se pierden")
	check((d.miners.Tractoron or 0) + (d.stored.Tractoron or 0) == 1, "el robot del lote de bienvenida tampoco")
	check(d.miners.Champibot == nil and d.stored.Champibot == nil, "el resto de robots se quedan con el mentor")
	check(d.mine.ExtraSlots == 2 and d.mine.Slots == 0 and d.questSlots == 2, "conserva los huecos comprados y los del VIP")
	d.legacy.era, d.legacy.gen, d.legacy.trait = 1, 2, "Fuerte"
	d.legacy.pieces = { Critico = 2, Iman = 1 }
	d.legacy.mutators = { "Dura", "Cosecha" }
	local e = Legacy.effects(d)
	check(math.abs(e.hardness - 1.2 * 1.25) < 1e-9 and math.abs(e.value - 1.15 * 1.5) < 1e-9, "Era 1 con Roca vieja: rocas x1,5 y menas x1,725")
	check(math.abs(e.crit - 0.10) < 1e-9 and e.extraOres == 2 and math.abs(e.power - 1.15) < 1e-9, "piezas y rasgo se suman")
	check(Formulas.power(d) < powerBefore, "el heredero empieza más flojo que el héroe que se retira")
	-- Mil Eras seguidas: nada se rompe y cada Era da 2 mutadores
	local okAll = true
	for era = 1, 1000 do
		local m = Legacy.eraMutators(99, era)
		local o = Legacy.offer(99, era)
		if #m ~= 2 or m[1] == m[2] or #o.heirs ~= 3 then
			okAll = false
		end
	end
	check(okAll, "1.000 Eras seguidas con oferta válida")
	d.legacy.era = 1000
	local far = Legacy.effects(d)
	check(far.hardness > 200 and far.value > 150 and far.value == far.value, "la Era 1.000 sigue dando números válidos")
end

do -- La sombra del mentor y los ecos de la Era
	local d = newData()
	d.legacy.gen, d.legacy.era, d.legacy.name = 2, 1, "Cuarzo"
	d.legacy.lineage = { { name = "Brasa", trait = "", piece = "Onda", gen = 1, rocks = 10, minutes = 300, marks = { ["2"] = 600, ["3"] = 1800 } } }
	d.legacy.seconds = 240
	local before = d.tuercas
	check(LegacyService.zoneOpened({}, d, 2) == true and d.tuercas == before + 50 and d.legacy.echoes == 1 and d.legacy.wins == 1, "abrir la zona 2 antes que el mentor da 50 tuercas y 1 eco")
	check(LegacyService.zoneOpened({}, d, 2) == nil and d.tuercas == before + 50, "la misma zona no premia dos veces")
	d.legacy.seconds = 2400
	check(LegacyService.zoneOpened({}, d, 3) == false and d.legacy.wins == 1, "llegar después que el mentor no da premio")
	check(LegacyService.zoneOpened({}, d, 4) == nil and d.legacy.marks["4"] == 2400, "zona que el mentor no abrió: solo se apunta tu marca")
	check(Legacy.echoCost(1) == 5 and Legacy.echoCost(4) == 20, "forjar con ecos cuesta 5 x nivel")
	local first = newData()
	check(LegacyService.zoneOpened({}, first, 2) == nil and first.legacy.marks["2"] == 0, "el primer héroe no corre contra nadie, pero deja sus marcas")
end

do -- Lecciones del mentor
	local first = newData()
	check(LegacyService.lessonInfo(first) == nil and LegacyService.lessonFeed({}, first, "break", 500) == false, "el primer héroe no tiene mentor ni lecciones")
	local d = newData()
	d.legacy.gen, d.legacy.era, d.legacy.name = 2, 1, "Cuarzo"
	d.legacy.lineage = { { name = "Brasa", trait = "", piece = "Onda", gen = 1, rocks = 10, minutes = 300, marks = {} } }
	local i = LegacyService.lessonInfo(d)
	check(i.step == 1 and i.goal == 200 and i.mentor == "Brasa", "lección 1 en la Era 1: romper 200 rocas")
	LegacyService.lessonFeed({}, d, "enemies", 50)
	check(d.legacy.lesson.step == 1 and d.legacy.lesson.progress == 0, "lo que no toca no cuenta")
	LegacyService.lessonFeed({}, d, "break", 199)
	check(d.legacy.lesson.step == 1, "199 de 200: aún no")
	d.zones = 3
	LegacyService.lessonFeed({}, d, "break", 1)
	check(d.legacy.lesson.step == 3 and d.legacy.echoes == 3 and d.tuercas == 80 + 160, "al cumplir la 1 con la zona 3 ya abierta, pasa también la 2")
	LegacyService.lessonFeed({}, d, "roll", 12)
	LegacyService.lessonFeed({}, d, "enemies", 20)
	d.zones = 12
	LegacyService.lessonFeed({}, d, "zone")
	check(d.legacy.lesson.step == 6, "llegar a la zona 8 pasa la lección 5 y espera al jefe")
	local tickets = d.tickets
	LegacyService.lessonFeed({}, d, "boss", 1)
	check(d.legacy.lesson.step == 8 and d.tickets == tickets + 3 and LegacyService.lessonInfo(d).done, "con el jefe y la cumbre acaban las 7 lecciones y dan 3 vales")
	check(d.legacy.echoes == 1 + 2 + 3 + 4 + 5 + 6 + 7, "las 7 lecciones dan 28 ecos")
end

do -- Descendientes y gravedad baja
	check(Legacy.descendant("Bujía", 0) == "Bujía" and Legacy.descendant("Bujía", 2) == "Bujía III", "en la Era 2 te atiende Bujía III")
	local d = newData()
	d.legacy.era = 2
	check(MissionService.goalOf(d, { kind = "break", goal = 100 }) == 150, "en la Era 2 las misiones que se cuentan piden un 50 % más")
	check(MissionService.goalOf(d, { kind = "zone", goal = 5 }) == 5, "llegar a una zona no cambia con la Era")
	check(MissionService.goalOf(newData(), { kind = "break", goal = 100 }) == 100, "en la primera partida no cambia nada")
	d.legacy.mutators = { "Ingravidez" }
	check(Legacy.effects(d).lowGravity == true and not Legacy.effects(newData()).lowGravity, "mutador de gravedad baja")
	check(#Legacy.MUTATORS == 8, "8 mutadores de Era")
end

print(fails == 0 and "\nTODO BIEN" or ("\nFALLOS: " .. fails))
