-- Cuentas del PvE y de los Brainbots, sin estado y sin Roblox: las usan el servidor
-- (BrainbotService, PveService), la tienda del cliente (para pintar) y las pruebas y la
-- simulación (tests/luau/qa_brainbots.luau, qa_pve.luau, tools/economia/sim_pve.py).
local Config = script.Parent.Config
local Brainbots = require(Config.Brainbots)
local Pve = require(Config.Pve)

local PveFormulas = {}

------------------------------------------------------------------ PARTIDA GUARDADA
-- Campos nuevos con valor por defecto: una partida vieja (o de otro hilo) los gana al
-- entrar sin perder nada. No borra ni cambia lo que ya haya.
local function defaults()
	return {
		brainbots = {
			owned = {},      -- [id] = { level = 0..MAX_LEVEL }
			active = "",     -- Ayudante que trabaja en la mina ("" = ninguno)
			mode = "",       -- modo puesto ("" = el modo estrella del robot)
			paints = {},     -- [pintura] = true (pinturas de jefe)
		},
		pve = {
			scrap = 0,       -- chatarra salvaje (mejoras de Brainbot)
			cores = 0,       -- núcleos de criatura (nivel 5)
			sinceCore = 0,   -- bajas de élite sin núcleo (seguro)
			kills = {},      -- [especie] = bajas
			trophies = {},   -- [especie] = true (álbum)
			shiny = {},      -- [especie] = true (trofeo brillante)
			bosses = 0,      -- jefes derrotados
			tutorial = false, -- ya vio el aviso de «sin perder nada al caer»
			-- Techo de monedas (Pve.CAP y Pve.BOSS_REWARD). Tiempos en os.time() (valen entre servidores).
			capStart = 0,    -- cuándo empezó la ventana de las bajas
			capCoins = 0,    -- monedas de bajas cobradas en esa ventana
			capWarned = false, -- ya se avisó de que se llegó al techo en esta ventana
			bossStart = 0,   -- cuándo empezó la ventana de los jefes
			bossPaid = 0,    -- jefes que han pagado monedas en esa ventana
			bossFirst = {},  -- [jefe] = true: ya cobró su primera vez
		},
	}
end

local function fill(target, template)
	for key, value in template do
		if type(target[key]) ~= type(value) then
			-- Falta o es de otro tipo (partida rota): se pone el valor por defecto.
			target[key] = type(value) == "table" and {} or value
			if type(value) == "table" then
				fill(target[key], value)
			end
		elseif type(value) == "table" and next(value) ~= nil then
			fill(target[key], value)
		end
	end
	return target
end

function PveFormulas.ensure(data)
	if type(data) ~= "table" then
		return data
	end
	fill(data, defaults())
	-- Números sanos: nada negativo ni infinito.
	local pve = data.pve
	for _, key in { "scrap", "cores", "sinceCore", "bosses", "capStart", "capCoins", "bossStart", "bossPaid" } do
		local n = tonumber(pve[key]) or 0
		if n ~= n or n < 0 or n == math.huge then
			n = 0
		end
		pve[key] = math.floor(n)
	end
	for id, row in data.brainbots.owned do
		if type(row) ~= "table" or not Brainbots.byId[id] then
			data.brainbots.owned[id] = nil
		else
			row.level = math.clamp(math.floor(tonumber(row.level) or 0), 0, Brainbots.MAX_LEVEL)
		end
	end
	if data.brainbots.active ~= "" and not data.brainbots.owned[data.brainbots.active] then
		data.brainbots.active = ""
	end
	if data.brainbots.mode ~= "" and not Brainbots.MODES[data.brainbots.mode] then
		data.brainbots.mode = ""
	end
	return data
end

------------------------------------------------------------------ PRECIOS
-- Redondea a 2 cifras significativas, como los precios del juego (950, 3.900, 17.000...).
function PveFormulas.round2(n: number): number
	if n < 100 then
		return math.max(math.floor(n + 0.5), 1)
	end
	local p = 10 ^ (math.floor(math.log10(n)) - 1)
	return math.floor(n / p + 0.5) * p
end

-- Coste de subir el Brainbot `def` al nivel n (1..MAX_LEVEL). nil si n no es válido.
function PveFormulas.upgradeCost(def, n: number)
	if not def or n < 1 or n > Brainbots.MAX_LEVEL or n % 1 ~= 0 then
		return nil
	end
	local U = Brainbots.UPGRADE
	return {
		coins = PveFormulas.round2(def.price * U.COIN_FRACTION * U.COIN_GROWTH ^ (n - 1)),
		scrap = U.SCRAP_PER_LEVEL * n,
		minerals = U.MINERALS_PER_LEVEL * n,
		mineralZone = def.zone,
		cores = n == Brainbots.MAX_LEVEL and U.CORES_AT_MAX or 0,
	}
end

------------------------------------------------------------------ PODER
function PveFormulas.modeOf(data, def)
	local wanted = data and data.brainbots and data.brainbots.mode
	if wanted and Brainbots.MODES[wanted] then
		return wanted
	end
	return def and def.mode or "Choque"
end

-- Multiplicador de potencia de un Brainbot (sin modo): rareza x (1 + bonus x nivel).
function PveFormulas.botPower(def, level: number): number
	local rarity = Brainbots.RARITY[def.rarity] or Brainbots.RARITY.C
	return rarity.mult * (1 + Brainbots.LEVEL_BONUS * math.clamp(level or 0, 0, Brainbots.MAX_LEVEL))
end

-- Lo que CombatService aplica a un jugador: { dealt, taken, reach, speed }.
-- species = especie del bicho golpeado (para el bonus del trofeo) o nil.
-- withBot = false: no cuenta el Brainbot (el trabajo de mina no altera al jugador).
function PveFormulas.combatModifiers(data, species: string?, withBot: boolean?)
	local dealt, taken, reach, speed = 1, 1, 0, 1
	local bb = data and data.brainbots
	local def = withBot ~= false and bb and bb.active ~= "" and Brainbots.byId[bb.active]
	local row = def and bb.owned[def.id]
	if def and row then
		local mode = Brainbots.MODES[PveFormulas.modeOf(data, def)]
		dealt = PveFormulas.botPower(def, row.level) * mode.dealt
		taken = mode.taken
		reach = mode.reach
		speed = mode.speed
	end
	local pve = data and data.pve
	if species and pve and pve.trophies and pve.trophies[species] then
		dealt *= 1 + Brainbots.TROPHY_BONUS * (pve.shiny[species] and 2 or 1)
	end
	return { dealt = dealt, taken = taken, reach = reach, speed = speed }
end

------------------------------------------------------------------ BICHOS
-- Nivel de un bicho nuevo: el del jugador más alto del campamento, con un poco de variación.
function PveFormulas.pickLevel(playerLevel: number, elite: boolean, rng): number
	local spread = rng:NextInteger(Pve.LEVEL_SPREAD[1], Pve.LEVEL_SPREAD[2])
	return math.max(1, math.floor(playerLevel + spread + (elite and 3 or 0)))
end

-- Monedas por minuto de picar y vender del jugador medio en su zona (parcela) más alta.
function PveFormulas.miningPerMin(zone: number?): number
	local z = math.clamp(math.floor(tonumber(zone) or 1), 1, #Pve.MINING_COINS_PER_MIN)
	return Pve.MINING_COINS_PER_MIN[z]
end

-- Monedas de una baja. zone = zona abierta más alta del jugador.
function PveFormulas.coinReward(zone: number, speciesReward: number, elite: boolean?): number
	local perSecond = PveFormulas.miningPerMin(zone) / 60
	local coins = perSecond * Pve.SECONDS_OF_MINING * (speciesReward or 1) * (elite and Pve.ELITE_COINS or 1)
	return math.max(math.floor(coins + 0.5), 1)
end

-- Créditos de una oleada según los jugadores que hay en el campamento.
function PveFormulas.waveBudget(players: number): number
	return Pve.HUNT.budget + Pve.HUNT.budgetPerPlayer * math.max(math.floor(players) - 1, 0)
end

-- Compra una oleada con `budget` créditos del roster de un campamento. El primero del
-- roster pesa 3 y el resto 1. Devuelve la lista de especies (nunca vacía si budget >= 1).
function PveFormulas.buyWave(budget: number, roster: { string }, rng): { string }
	local list = {}
	local left = budget
	local guard = 0
	while left >= 1 and guard < 64 do
		guard += 1
		local total, options = 0, {}
		for index, id in roster do
			local species = Pve.Species[id]
			if species and species.cost <= left then
				local weight = index == 1 and 3 or 1
				total += weight
				table.insert(options, { id = id, weight = weight })
			end
		end
		if total == 0 then
			break
		end
		local roll = rng:NextNumber() * total
		for _, option in options do
			roll -= option.weight
			if roll <= 0 then
				table.insert(list, option.id)
				left -= Pve.Species[option.id].cost
				break
			end
		end
	end
	return list
end

------------------------------------------------------------------ TECHO DE MONEDAS
local function zoneOf(data): number
	return math.clamp(math.floor(tonumber(data and data.zones) or 1), 1, #Pve.MINING_COINS_PER_MIN)
end

-- Monedas que vale el techo de una ventana para este jugador (según su parcela más alta).
function PveFormulas.capTotal(data): number
	return math.floor(PveFormulas.miningPerMin(zoneOf(data)) * Pve.CAP.minutes + 0.5)
end

-- Abre una ventana nueva si la anterior ya pasó (o si el reloj guardado es absurdo).
local function freshWindow(pve, startKey: string, now: number, reset: () -> ())
	local start = pve[startKey]
	if start <= 0 or now - start >= Pve.CAP.window or start > now + 60 then
		pve[startKey] = now
		reset()
	end
end

-- Cobra `amount` monedas de una baja respetando el techo. Devuelve:
--   paid     monedas que sí se pagan (0..amount)
--   reached  true si con esta baja se acaba de llegar al techo (para avisar UNA vez)
--   wait     s que faltan para que la ventana se renueve
-- now = os.time() (se pasa para poder probarlo).
function PveFormulas.capCoins(data, amount: number, now: number)
	PveFormulas.ensure(data)
	local pve = data.pve
	amount = math.max(math.floor(tonumber(amount) or 0), 0)
	freshWindow(pve, "capStart", now, function()
		pve.capCoins = 0
		pve.capWarned = false
	end)
	local left = math.max(PveFormulas.capTotal(data) - pve.capCoins, 0)
	local paid = math.min(amount, left)
	pve.capCoins += paid
	local reached = false
	if paid < amount and not pve.capWarned then
		pve.capWarned = true
		reached = true
	end
	return paid, reached, math.max(pve.capStart + Pve.CAP.window - now, 0)
end

-- Recompensa de un jefe para un participante. Apunta la primera vez y cuenta la ventana.
-- Devuelve { coins, first (primera vez), capped (esta hora ya no paga monedas) }.
function PveFormulas.bossCoins(data, bossId: string, now: number)
	PveFormulas.ensure(data)
	local pve = data.pve
	local boss = Pve.Bosses[bossId] or {}
	local R = Pve.BOSS_REWARD
	freshWindow(pve, "bossStart", now, function()
		pve.bossPaid = 0
	end)
	local first = not pve.bossFirst[bossId]
	local out = { coins = 0, first = first, capped = false }
	if first then
		pve.bossFirst[bossId] = true
		out.coins = math.floor(PveFormulas.miningPerMin(zoneOf(data)) * (boss.firstMinutes or R.firstMinutes) + 0.5)
	elseif pve.bossPaid < R.paidPerHour then
		pve.bossPaid += 1
		out.coins = math.floor(PveFormulas.miningPerMin(zoneOf(data)) * (boss.minutes or R.minutes) + 0.5)
	else
		out.capped = true
	end
	return out
end

-- Tabla de recompensas de los jefes para la tienda del taller y el informe: una fila por jefe con
-- lo que paga en minutos de picar en tu parcela.
function PveFormulas.bossTable()
	local rows = {}
	local R = Pve.BOSS_REWARD
	for id, boss in Pve.Bosses do
		local camp = ""
		for _, def in Pve.Camps do
			if def.boss == id then
				camp = def.name
			end
		end
		table.insert(rows, {
			id = id, name = boss.name, camp = camp,
			minutes = boss.minutes or R.minutes, firstMinutes = boss.firstMinutes or R.firstMinutes,
			scrap = Pve.Loot.boss.scrap, cores = Pve.Loot.boss.cores.always, hits = boss.hits,
		})
	end
	table.sort(rows, function(a, b)
		return a.name < b.name
	end)
	return rows
end

------------------------------------------------------------------ BOTÍN
-- Tira el botín de una baja y lo apunta en data.pve. tier = "normal", "elite" o "boss".
-- Devuelve { scrap, cores, trophy (primera de la especie), shiny }.
function PveFormulas.rollLoot(data, tier: string, species: string?, shiny: boolean?, rng)
	PveFormulas.ensure(data)
	local pve = data.pve
	local loot = Pve.Loot[tier] or Pve.Loot.normal
	local out = { scrap = 0, cores = 0, trophy = false, shiny = false }
	out.scrap = rng:NextInteger(loot.scrap[1], loot.scrap[2])
	local cores = loot.cores
	if cores then
		if cores.always then
			out.cores = cores.always
		else
			pve.sinceCore += 1
			if pve.sinceCore >= cores.pity or rng:NextNumber() < cores.chance then
				out.cores = 1
			end
		end
		if out.cores > 0 then
			pve.sinceCore = 0
		end
	end
	pve.scrap += out.scrap
	pve.cores += out.cores
	if species then
		pve.kills[species] = (tonumber(pve.kills[species]) or 0) + 1
		if not pve.trophies[species] then
			pve.trophies[species] = true
			out.trophy = true
		end
		if shiny and not pve.shiny[species] then
			pve.shiny[species] = true
			out.shiny = true
		end
	end
	if tier == "boss" then
		pve.bosses += 1
	end
	return out
end

-- Probabilidades que se enseñan en el taller (aunque sean gratis): por qué tipo de bicho y
-- qué sale. Lista de { label, text }.
function PveFormulas.odds()
	local L = Pve.Loot
	local core = L.elite.cores
	return {
		{ label = "Bicho", text = string.format("%d-%d chatarra", L.normal.scrap[1], L.normal.scrap[2]) },
		{ label = "Élite ★", text = string.format("%d-%d chatarra · núcleo %d %% (seguro: como mucho %d élites)",
			L.elite.scrap[1], L.elite.scrap[2], math.floor(core.chance * 100 + 0.5), core.pity) },
		{ label = "Jefe", text = string.format("%d-%d chatarra · %d núcleo seguro", L.boss.scrap[1], L.boss.scrap[2], L.boss.cores.always) },
		{ label = "Brillante", text = string.format("%d %% de los bichos (trofeo dorado)", math.floor(Pve.SHINY_CHANCE * 100 + 0.5)) },
		{ label = "Monedas", text = string.format("hasta %d min de picar por hora; jefe %d min (1.ª vez %d), %d por hora",
			Pve.CAP.minutes, Pve.BOSS_REWARD.minutes, Pve.BOSS_REWARD.firstMinutes, Pve.BOSS_REWARD.paidPerHour) },
	}
end

PveFormulas.defaults = defaults
return PveFormulas
