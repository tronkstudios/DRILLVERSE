-- Balance del PvE en modo parcelas (20-12-2026), con los números REALES de Config/Pve, PveFormulas,
-- Brainbots, Fields y RobotWork. Imprime las tablas del informe (docs/pve-parcelas/INFORME.md) y
-- falla si el PvE o los jefes rompen la economía de parcelas.
--   py tests/luau/qa_correr.py pve_balance
-- Supuestos (los mismos que el hilo del PvE del 19-12): 6 bajas por minuto cazando, 6 % de élites
-- (x3 monedas) y la mezcla de especies de los 4 campamentos (la primera del roster pesa 3).
-- Monedas de picar por minuto: Pve.MINING_COINS_PER_MIN (jugador medio del hilo de balance).
-- Robots: el techo de RobotWork (TECHO x potencia de tu parcela). «Cuadrilla normal» = 63 % del
-- techo (bruto = techo, 1 - e^-1); «cuadrilla llena» = el techo entero (lo máximo que existe).
local W = H.server({})
local Pve = W.require("shared/Config/Pve")
local PF = W.require("shared/PveFormulas")
local Brainbots = W.require("shared/Config/Brainbots")
local Fields = W.require("shared/Config/Fields")
local RobotWork = W.require("shared/RobotWork")
local Parcelas = W.require("shared/Config/Parcelas")

local KILLS_PER_MIN = 6
local ELITE = Pve.ELITE_CHANCE

local function fmt(n: number): string
	if n >= 1e6 then
		return string.format("%.1f M", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.0f mil", n / 1e3)
	end
	return string.format("%.0f", n)
end

-- Monedas medias de una baja en la parcela z (todos los campamentos por igual).
local function perKill(z: number): number
	local total, weight = 0, 0
	for _, camp in Pve.Camps do
		for index, id in camp.roster do
			local w = index == 1 and 3 or 1
			local base = PF.coinReward(z, Pve.Species[id].reward, false)
			local elite = PF.coinReward(z, Pve.Species[id].reward, true)
			total += ((1 - ELITE) * base + ELITE * elite) * w
			weight += w
		end
	end
	return total / weight
end

-- Una hora de juego: h minutos cazando (bosses jefes cobrados) y el resto picando. Robots siempre.
local function hour(z: number, h: number, bosses: number, crew: number)
	local mine = PF.miningPerMin(z)
	local robots = RobotWork.TECHO * Fields[z].requiredPower * 3600 * crew -- monedas en la hora
	local kills = math.min(h * KILLS_PER_MIN * perKill(z), PF.capTotal({ zones = z }))
	local boss = math.min(bosses, Pve.BOSS_REWARD.paidPerHour) * mine * Pve.BOSS_REWARD.minutes
	local mined = mine * (60 - h)
	local total = mined + robots + kills + boss
	return { total = total, robots = robots / total, pve = (kills + boss) / total, mined = mined }
end

H.case("tabla 1: lo que paga cazar en cada parcela y cuándo se llega al techo", function()
	print("\n| Parcela | Picar (monedas/min) | Una baja | Cazar sin parar (monedas/min) | Frente a picar | Techo por hora | Techo a los | Jefe (1.ª vez) | Jefe (después) |")
	print("|---|---|---|---|---|---|---|---|---|")
	for z = 2, #Fields do
		local mine = PF.miningPerMin(z)
		local kill = perKill(z)
		local rate = kill * KILLS_PER_MIN
		local cap = PF.capTotal({ zones = z })
		print(string.format("| %d | %s | %s | %s | %d %% | %s | %.0f min | %s | %s |", z, fmt(mine), fmt(kill), fmt(rate),
			math.floor(rate / mine * 100 + 0.5), fmt(cap), cap / rate, fmt(mine * Pve.BOSS_REWARD.firstMinutes), fmt(mine * Pve.BOSS_REWARD.minutes)))
		H.truthy(rate / mine > 0.2 and rate / mine < 0.6, z .. ": cazar paga entre el 20 y el 60 % de picar")
		H.truthy(cap / rate >= 20, z .. ": el techo no llega antes de 20 min cazando")
	end
end)

H.case("tabla 2: de dónde salen las monedas en una hora (robots entre 12 y 25 %, PvE acotado)", function()
	local profiles = {
		{ name = "Solo pica", h = 0, bosses = 0 },
		{ name = "Medio (15 min de caza, 1 jefe)", h = 15, bosses = 1 },
		{ name = "Cazador (40 min de caza, 3 jefes)", h = 40, bosses = 3 },
		{ name = "Solo caza (60 min, 4 jefes)", h = 60, bosses = 4 },
	}
	print("\n| Perfil | Parcela | Robots (cuadrilla normal) | Robots (llena) | PvE | Monedas/hora frente a solo picar |")
	print("|---|---|---|---|---|---|")
	for _, p in profiles do
		for _, z in { 2, 4, 7, 10, 12 } do
			local normal = hour(z, p.h, p.bosses, 0.63)
			local full = hour(z, p.h, p.bosses, 1)
			local base = hour(z, 0, 0, 0.63)
			print(string.format("| %s | %d | %d %% | %d %% | %d %% | %d %% |", p.name, z, math.floor(normal.robots * 100 + 0.5),
				math.floor(full.robots * 100 + 0.5), math.floor(normal.pve * 100 + 0.5), math.floor(normal.total / base.total * 100 + 0.5)))
			-- Cazar baja lo que pica y por eso sube la parte de los robots (no cobran más). Con la
			-- cuadrilla normal nunca pasan del 25 %; con la llena, solo quien caza 40 min o más.
			-- («Solo caza» es el extremo: sin picar nada, cualquier ingreso fijo pesa mucho. Se enseña, no se exige.)
			H.truthy(p.h == 60 or normal.robots <= 0.25, string.format("%s, parcela %d: robots %.0f %% <= 25 %%", p.name, z, normal.robots * 100))
			if p.h <= 15 then
				H.truthy(full.robots <= 0.25, string.format("%s, parcela %d: robots llenos %.0f %% <= 25 %%", p.name, z, full.robots * 100))
			end
			if p.h <= 15 then
				H.truthy(normal.pve <= 0.16, string.format("%s, parcela %d: PvE %.0f %% <= 16 %%", p.name, z, normal.pve * 100))
			end
			-- Cazar nunca paga más que picar: así picar sigue siendo lo principal.
			H.truthy(normal.total <= base.total * 1.001 or p.h == 0, string.format("%s, parcela %d: cazar no gana a picar", p.name, z))
		end
	end
	-- El que solo pica, con la cuadrilla llena, queda entre el 12 y el 25 % en las parcelas del principio y medio.
	for z = 2, 8 do
		local full = hour(z, 0, 0, 1)
		H.truthy(full.robots >= 0.12 and full.robots <= 0.25, string.format("parcela %d: robots llenos %.0f %%", z, full.robots * 100))
	end
end)

H.case("tabla 3: Brainbots (precio y mejoras en minutos de picar en su parcela)", function()
	H.truthy(Parcelas.ON, "modo parcelas")
	local scrapPerMin = 0
	do
		local n = Pve.Loot.normal.scrap
		local e = Pve.Loot.elite.scrap
		scrapPerMin = KILLS_PER_MIN * ((1 - ELITE) * (n[1] + n[2]) / 2 + ELITE * (e[1] + e[2]) / 2)
	end
	print("\n| Brainbot | Rareza | Parcela | Precio | Minutos de picar | Mejoras 1-5 (monedas) | Minutos | Chatarra 1-5 | Min de caza |")
	print("|---|---|---|---|---|---|---|---|---|")
	local last = 0
	for _, def in Brainbots.List do
		local mine = PF.miningPerMin(def.zone)
		local coins, scrap = 0, 0
		for n = 1, Brainbots.MAX_LEVEL do
			local c = PF.upgradeCost(def, n)
			coins += c.coins
			scrap += c.scrap
		end
		local minutes = def.price / mine
		print(string.format("| %s | %s | %d | %s | %.1f | %s | %.1f | %d | %.0f |", def.name, Brainbots.RARITY[def.rarity].name, def.zone,
			fmt(def.price), minutes, fmt(coins), coins / mine, scrap, scrap / scrapPerMin))
		H.truthy(minutes >= 2.5 and minutes <= 12, def.id .. ": de 2,5 a 12 min de picar")
		H.truthy(def.price > last, def.id .. ": la escalera sube")
		last = def.price
	end
end)

H.case("tabla 4: jefes (recompensas con techo)", function()
	print("\n| Jefe | Campamento | Vida (golpes) | Monedas 1.ª vez | Monedas después | Por hora | Chatarra | Núcleo |")
	print("|---|---|---|---|---|---|---|---|")
	for _, row in PF.bossTable() do
		print(string.format("| %s | %s | %d | %s min de picar | %s min | %d jefes | %d-%d | %d |", row.name, row.camp, row.hits,
			tostring(row.firstMinutes), tostring(row.minutes), Pve.BOSS_REWARD.paidPerHour, row.scrap[1], row.scrap[2], row.cores))
		H.truthy(row.minutes <= 4 and row.firstMinutes <= 10, row.name .. ": premio acotado")
	end
	-- Lo máximo que da el PvE en una hora (sin primeras veces), en minutos de picar.
	local most = Pve.CAP.minutes + Pve.BOSS_REWARD.paidPerHour * 3.5
	print(string.format("\nComo mucho, una hora de PvE paga %.1f min de picar (%.0f %% de una hora picando).", most, most / 60 * 100))
	H.truthy(most / 60 <= 0.4, "una hora cazando paga menos del 40 % de una hora picando")
end)

H.finish("Balance del PvE en parcelas")
