-- Economía del PvE y los Brainbots con el código real (PveFormulas, Config/Pve, Config/Brainbots,
-- Config/Drills). Lo monta tools/economia/sim_pve.py igual que qa_correr: SOURCES + doble de Roblox.
-- Supuestos (cámbialos en SIM_CFG desde el .py): bajas por minuto cazando, minutos de caza por hora.
local W = H.server({})
local Pve = W.require("shared/Config/Pve")
local Brainbots = W.require("shared/Config/Brainbots")
local Drills = W.require("shared/Config/Drills")
local PF = W.require("shared/PveFormulas")
local cfg = SIM_CFG or {}
local KILLS = cfg.kills or 6          -- bajas por minuto cazando
local HUNT_MIN = cfg.huntMinutes or 15 -- minutos de caza por hora de juego
local RUNS = cfg.runs or 400
local rng = Random.new(cfg.seed or 7)

-- Media de "reward" de las especies que salen en el Bosque (pesos por coste, como buyWave).
local function speciesMix()
	local sum, weight = 0, 0
	for name, sp in Pve.Species do
		local w = 1 / (sp.cost or 1)
		sum += (sp.reward or 1) * w
		weight += w
		local _ = name
	end
	return sum / weight
end
local mix = speciesMix()

-- 1) Lo que da cazar frente a picar, por zona.
print("ZONAS")
for z = 2, #Pve.MINING_COINS_PER_MIN do
	local normal = PF.coinReward(z, mix, false)
	local elite = PF.coinReward(z, mix, true)
	local perKill = normal * (1 - Pve.ELITE_CHANCE) + elite * Pve.ELITE_CHANCE
	local perMin = perKill * KILLS
	print(string.format("SIM kind=zona zona=%d minar=%d cazar=%d share=%.3f", z, Pve.MINING_COINS_PER_MIN[z], math.floor(perMin), perMin / Pve.MINING_COINS_PER_MIN[z]))
end

-- 2) Botín real con rollLoot (seguro incluido): chatarra y núcleos por hora de caza.
local function huntHour()
	local data = {}
	PF.ensure(data)
	local scrap, cores = 0, 0
	local kills = KILLS * 60
	for _ = 1, kills do
		local elite = rng:NextNumber() < Pve.ELITE_CHANCE
		local loot = PF.rollLoot(data, elite and "elite" or "normal", "Cangrejito", false, rng)
		scrap += loot.scrap
		cores += loot.cores
	end
	return scrap, cores
end
local scraps, coreList = {}, {}
for _ = 1, RUNS do
	local s, c = huntHour()
	table.insert(scraps, s)
	table.insert(coreList, c)
end
table.sort(scraps)
table.sort(coreList)
local function q(list, p)
	return list[math.max(1, math.floor(#list * p + 0.5))]
end
print(string.format("SIM kind=botin chatarra_p10=%d chatarra_p50=%d chatarra_p90=%d nucleos_p10=%d nucleos_p50=%d nucleos_p90=%d",
	q(scraps, 0.1), q(scraps, 0.5), q(scraps, 0.9), q(coreList, 0.1), q(coreList, 0.5), q(coreList, 0.9)))

-- 3) Cada Brainbot: minutos de picar para comprarlo y para subirlo a nivel máximo, y horas de
-- caza (HUNT_MIN por hora) para juntar la chatarra y el núcleo. El jefe da 1 núcleo seguro.
local scrapPerHuntMin = q(scraps, 0.5) / 60
local corePerHuntMin = q(coreList, 0.5) / 60
for _, def in Brainbots.List do
	local mining = Pve.MINING_COINS_PER_MIN[def.zone]
	local coins, scrap, minerals, cores = 0, 0, 0, 0
	for n = 1, Brainbots.MAX_LEVEL do
		local cost = PF.upgradeCost(def, n)
		coins += cost.coins
		scrap += cost.scrap
		minerals += cost.minerals
		cores += cost.cores
	end
	local drill = Drills[def.zone + 1]
	local huntForScrap = scrap / scrapPerHuntMin
	local huntForCores = corePerHuntMin > 0 and cores / corePerHuntMin or math.huge
	print(string.format(
		"SIM kind=bot id=%s zona=%d precio=%d min_comprar=%.1f taladro=%d precio_vs_taladro=%.2f mejoras=%d min_mejoras=%.1f chatarra=%d min_caza_chatarra=%.0f nucleos=%d min_caza_nucleo=%.0f minerales=%d potencia_max=%.2f",
		def.id, def.zone, def.price, def.price / mining, drill and drill.price or 0, drill and def.price / drill.price or 0,
		coins, coins / mining, scrap, huntForScrap, cores, huntForCores, minerals, PF.botPower(def, Brainbots.MAX_LEVEL)))
end
print(string.format("SIM kind=supuestos bajas_min=%d caza_min_hora=%d especie_media=%.2f", KILLS, HUNT_MIN, mix))
