-- Simulador de ritmo de los primeros minutos (guía, sección 4). Solo lee las tablas reales.
-- Uso: ejecutar en la barra de comandos / execute_luau en modo Edit. Devuelve un texto.
-- Modelo: 20 rocas por zona, reaparición 4 s, 3 golpes/s, 28 studs/s, 3-5 minerales por roca,
-- mochila 25, encargos de nivel n con su premio, misiones 1-3 de Bujía, robots en la mina no contados.
local OPT = _G.SIM_OPT or {}
local Shared = game.ReplicatedStorage.Shared:Clone() -- copia: así se leen las tablas actuales, no las cacheadas
local Fields = require(Shared.Config.Fields)
local Drills = require(Shared.Config.Drills)
local Formulas = require(Shared.Formulas)
local Veins = Shared.Config:FindFirstChild("Veins") and not OPT.noVeins and require(Shared.Config.Veins) or nil

local function newData()
	return {
		coins = 0, drill = 1, level = 1, xp = 0, zones = 1, tuercas = 0, album = {}, miners = {}, followers = {}, stored = {}, minerLevels = {},
		upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 }, backpackCount = 0, bag = 0, missions = {}, boardLevels = {}, dex = {},
		mine = { Level = 0, Slots = 0, Respawn = 0, ExtraSlots = 0, Escort = 0 }, questSlots = 0, passes = {},
		legacy = { gen = 1, era = 0, name = "", trait = "", pieces = {}, mutators = {}, relic = "", lineage = {}, rainUntil = 0, started = 0, hits = 0, seconds = 0, marks = {}, echoes = 0, wins = 0, lesson = { step = 1, progress = 0 } },
	}
end

-- think = s perdidos por roca; focus = prob. de ir a por lo que pide el encargo; sellWalk = s de ida y vuelta al puesto
local PROFILES = {
	principiante = { think = 1.6, focus = 0.35, sell = 16, upgrade = 0.3 },
	experimentado = { think = 0.6, focus = 0.85, sell = 10, upgrade = 0.9 },
}

local function run(profile, seed, limit)
	local rng = Random.new(seed)
	local d, t = newData(), 0
	local log = {} -- { t, qué }
	local times = {}
	local function mark(key) if not times[key] then times[key] = t end table.insert(log, t) end
	local function pick(field)
		local total = 0 for _, r in field.rocks do total += r.weight end
		local roll = rng:NextNumber(0, total)
		for _, r in field.rocks do roll -= r.weight if roll <= 0 then return r end end
		return field.rocks[1]
	end
	local slots = {}
	local function enter(zone) slots = {} for i = 1, 20 do slots[i] = { def = pick(Fields[zone]), at = 0, vein = rng:NextNumber() < (Veins and Veins.CHANCE or 0) } end end
	local zone = 1
	enter(1)
	t = 10
	local bujia, sold, broken = 1, 0, 0
	local pity = { sinceR = 0, sinceL = 0 }
	local travelled = false
	local function progress(z, i, n)
		local key = tostring(z)
		d.missions[key] = d.missions[key] or { 0, 0, 0 }
		d.boardLevels[key] = d.boardLevels[key] or { 0, 0, 0 }
		local p = d.missions[key][i] + n
		while p >= Formulas.boardGoal(z, i, d.boardLevels[key][i] + 1) do
			local level = d.boardLevels[key][i] + 1
			p -= Formulas.boardGoal(z, i, level)
			d.boardLevels[key][i] = level
			local c, tu = Formulas.boardReward(z, level)
			d.coins += math.floor(c * Formulas.coinMultiplier(d)) d.tuercas += tu
			Formulas.addXp(d, 30 + 10 * z)
			mark("encargo z" .. z .. "." .. i .. " n" .. level)
		end
		d.missions[key][i] = p
	end
	local function shop()
		while true do
			local nextDrill = Drills[d.drill + 1]
			if d.coins >= nextDrill.price then
				d.coins -= nextDrill.price d.drill += 1
				d.upgrades.Power, d.upgrades.Speed = 0, 0
				if not OPT.keep then d.upgrades.Backpack, d.upgrades.Luck = 0, 0 end
				mark("taladro " .. d.drill)
				if d.drill == 2 then bujia = 4 end
			else
				-- mejoras baratas: la mejor compra si cuesta menos del 12 % de lo que falta
				local best, cost
				for _, kind in { "Power", "Backpack", "Speed" } do
					local c = Formulas.upgradeCost(d, kind)
					if c and c <= d.coins and c <= nextDrill.price * 0.12 and (not cost or c < cost) then best, cost = kind, c end
				end
				if best and d.drill >= 2 and rng:NextNumber() < profile.upgrade then
					d.coins -= cost d.upgrades[best] += 1 mark("mejora")
				else break end
			end
		end
	end
	local function sell()
		local total = math.max(math.floor(d.bag * Formulas.coinMultiplier(d)), 1)
		d.coins += total sold += total d.bag, d.backpackCount = 0, 0
		t += profile.sell
		if bujia == 2 and sold >= 40 then d.coins += 60 bujia = 3 mark("bujia venta") end
		shop()
	end
	while t < limit do
		if Fields[zone + 1] and Formulas.fieldUnlocked(d, zone + 1) then
			d.zones = zone + 1 zone += 1 enter(zone) t += 12 mark("zona " .. zone)
		end
		if zone == 1 and bujia >= 4 and not travelled then travelled = true t += 16 end -- plaza -> Pradera
		local field, key = Fields[zone], tostring(zone)
		local levels = d.boardLevels[key] or { 0, 0, 0 }
		local want, markSlot = nil, nil
		local options, soon = {}, math.huge
		for _, s in slots do if s.at <= t then table.insert(options, s) else soon = math.min(soon, s.at) end end
		if #options == 0 then t = soon continue end
		local chosen, walk = options[rng:NextInteger(1, #options)], 0.5
		local marked = false
		if rng:NextNumber() < profile.focus then
			if levels[2] < 1 then for _, s in options do if s.def.id == field.missions[2].ore then want = s end end end
			if want then chosen, walk = want, 1.6
			elseif levels[3] < 1 and travelled then marked, walk = true, 1.6 end
		end
		if Veins and chosen.vein then walk = 1.2 end
		local mini = marked and zone == 2
		local hp = mini and math.max(chosen.def.hp * 0.2, 1) or chosen.def.hp
		local value = mini and chosen.def.value * 0.4 or chosen.def.value
		if marked and zone == 1 then value *= 1.5 end
		t += walk + profile.think + math.ceil(hp / Formulas.power(d)) / Formulas.hitsPerSecond(d)
		broken += 1
		local cap = Formulas.backpackCapacity(d)
		for _ = 1, rng:NextInteger(3, 5) do
			if d.backpackCount < cap then d.backpackCount += 1 d.bag += value * (rng:NextNumber() < Formulas.shinyChance(d) and 5 or 1) end
		end
		if chosen.def.rare and not d.album[chosen.def.id] then d.album[chosen.def.id] = true mark("album " .. zone) end
		progress(zone, 1, 1)
		if chosen.def.id == field.missions[2].ore then progress(zone, 2, 1) end
		if marked then progress(zone, 3, 1) end
		if Veins and chosen.vein then
			local prize = Veins.roll(rng, pity)
			if prize.coins then d.coins += math.floor(prize.coins * field.requiredPower * Formulas.coinMultiplier(d)) end
			if prize.tuercas then d.tuercas += prize.tuercas end
			mark("veta") times["veta r" .. prize.rarity] = times["veta r" .. prize.rarity] or t
			shop()
		end
		chosen.at, chosen.def = t + 4, pick(field)
		chosen.vein = rng:NextNumber() < (Veins and Veins.CHANCE or 0)
		if bujia == 1 and broken >= 5 then bujia = 2 mark("minibot") end
		if d.backpackCount >= cap or (bujia <= 3 and d.backpackCount >= 20) then sell() end
	end
	-- mayor hueco sin nada nuevo en los primeros 20 min
	local gap, last = 0, 0
	for _, at in log do if at <= 1200 then gap = math.max(gap, at - last) last = at end end
	times["hueco max 0-20min"] = gap
	return times
end

local out = {}
local N, LIMIT = OPT.n or 1000, 3000
for name, profile in PROFILES do
	local all = {}
	for seed = 1, N do
		for k, v in run(profile, seed, LIMIT) do all[k] = all[k] or {} table.insert(all[k], v) end
		if seed % 25 == 0 then task.wait() end
	end
	table.insert(out, "== " .. name .. " (n=" .. N .. ")  mediana / p90 en min, % que llega en 50 min")
	local keys = {}
	for k, list in all do table.sort(list) table.insert(keys, k) end
	table.sort(keys, function(a, b) return (all[a][math.ceil(#all[a] / 2)]) < (all[b][math.ceil(#all[b] / 2)]) end)
	for _, k in keys do
		if not k:find("encargo") or k:find("n1") then
			local l = all[k]
			table.insert(out, string.format("%-20s %5.1f / %5.1f  %3d%%", k, l[math.ceil(#l / 2)] / 60, l[math.ceil(#l * 0.9)] / 60, #l / N * 100))
		end
	end
end
return table.concat(out, "\n")
