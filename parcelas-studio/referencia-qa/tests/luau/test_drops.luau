-- Comprueba Config/Drops con Luau suelto (sin Roblox): luau tests/luau/test_drops.luau
-- Normalización, que solo salen filas de la tabla, exactamente 3 por roca y frecuencias medidas.
local Drops = require("../../studio/src/shared/Config/Drops")

local function near(a, b, tolerance)
	return math.abs(a - b) <= tolerance
end

for _, case in { { 0, false }, { 0.004, false }, { 0.02, false }, { 1, false }, { 0, true }, { 0.03, true } } do
	local odds = Drops.odds(case[1], case[2])
	local sum = 0
	for _, row in odds do
		assert(row.chance > 0, "probabilidad no positiva en " .. row.entry.id)
		assert(not (case[2] and row.entry.zoneOnly), "fila de zona en la mina")
		sum += row.chance
	end
	assert(near(sum, 1, 1e-9), "la tabla no suma 100 %")
end

math.randomseed(20261217)
local N = 2000000
for _, case in { { name = "suerte 0", luck = 0, mine = false }, { name = "suerte máxima de mejoras (+2 puntos)", luck = 0.02, mine = false }, { name = "mina privada", luck = 0, mine = true } } do
	local counts, anyPerRock, ores = {}, {}, 0
	for _ = 1, N do
		local results = Drops.roll(math.random, case.luck, case.mine)
		assert(#results == 3, "una roca no ha dado exactamente 3 recompensas")
		local seen = {}
		for _, entry in results do
			assert(Drops.byId[entry.id] == entry, "recompensa que no está en la tabla")
			counts[entry.id] = (counts[entry.id] or 0) + 1
			seen[entry.id] = true
			if entry.kind == "ore" then
				ores += entry.amount
			end
		end
		for id in seen do
			anyPerRock[id] = (anyPerRock[id] or 0) + 1
		end
	end
	print(string.format("\n%s · %d rocas (%d tiradas)", case.name, N, N * 3))
	for _, row in Drops.odds(case.luck, case.mine) do
		local measured = (counts[row.entry.id] or 0) / (N * 3)
		local perRock = (anyPerRock[row.entry.id] or 0) / N
		assert(near(measured, row.chance, math.max(row.chance * 0.08, 0.0005)), "frecuencia fuera de lo declarado: " .. row.entry.id)
		print(string.format("  %-16s declarado %7.3f %%  medido %7.3f %%  · 1 de cada %.0f rocas", row.entry.name, row.chance * 100, measured * 100, perRock > 0 and 1 / perRock or math.huge))
	end
	print(string.format("  minerales normales por roca: %.3f (esperado %.3f)", ores / N, Drops.expectedOres(case.luck, case.mine)))
	if case.mine then
		assert(not counts.nuts and not counts.ticket, "la mina ha dado tuercas o vales")
	end
end
print("\nOK")
