-- Comprobaciones del viaducto. No se ejecuta suelto: tests/test_rails.py le pone delante los
-- dobles de Vector3/CFrame y el código de Config/Rails (dos veces: sin subir y con el viaducto).
local ground, rails = loadRails(0), loadRails(nil)
local via = rails.VIADUCT
assert(ground.length == rails.length, "el viaducto no puede cambiar la longitud de la vía")

local function y(r, s) return r.sample(s).Y end

-- 1) Estaciones, túnel y extremos: la vía sigue a ras de suelo.
for _, station in ipairs(rails.stations) do
	for d = -12, 12 do
		local s = math.clamp(station.s + d, 0, rails.length)
		assert(math.abs(y(rails, s) - y(ground, s)) < 0.01, "la estación " .. station.id .. " ya no está a ras de suelo")
	end
end
for s = 0, rails.length do
	local p = rails.sample(s)
	for _, t in rails.TUNNELS do
		if p.Z <= t[1] and p.Z >= t[2] then
			assert(rails.lift(s) == 0, "la vía sube dentro del túnel")
		end
	end
end
assert(rails.lift(0) == 0 and rails.lift(rails.length) == 0, "los topes no están a ras de suelo")

-- 2) Antes de la Plaza no cambia nada.
for s = 0, rails.stations.Plaza.s do
	assert(rails.lift(s) == 0, "el tramo Minas-Plaza ha cambiado")
end

-- 3) Pendiente: la del viaducto sola y la total.
local worstLift, worstTotal = 0, 0
for s = 1, rails.length do
	worstLift = math.max(worstLift, math.abs(rails.lift(s) - rails.lift(s - 1)))
	worstTotal = math.max(worstTotal, math.abs(y(rails, s) - y(rails, s - 1)))
end
assert(worstLift <= 0.30, "rampa del viaducto demasiado empinada: " .. worstLift)
print(string.format("pendiente máxima: rampa %.3f, total %.3f (antes %.3f)", worstLift, worstTotal, (function()
	local w = 0
	for s = 1, ground.length do w = math.max(w, math.abs(y(ground, s) - y(ground, s - 1))) end
	return w
end)()))
assert(worstTotal <= 0.62, "pendiente total demasiado empinada: " .. worstTotal)

-- 4) Cada camino que cruza: o pasa por debajo con altura libre, o cruza en el llano de una estación.
local CLEAR = 8 -- studs libres bajo las vigas (las vigas cuelgan 2,5 bajo el raíl)
for _, z in rails.CROSSINGS do
	local best, at = math.huge, 0
	for s = 0, rails.length do
		local d = math.abs(rails.sample(s).Z - z)
		if d < best then best, at = d, s end
	end
	local lift = rails.lift(at)
	local under = lift - 2.5 >= CLEAR
	print(string.format("camino z=%d: la vía sube %.1f -> %s", z, lift, under and "pasa por debajo" or "paso a nivel en estación"))
	assert(under or lift == 0, "el camino de z=" .. z .. " cae en una rampa: ni pasa por debajo ni cruza a nivel")
end

-- 5) Cuánta vía queda arriba, en rampa y a ras de suelo (desde la Plaza).
local high, ramp, flat = 0, 0, 0
for s = rails.stations.Plaza.s, rails.length do
	local lift = rails.lift(s)
	if lift - 2.5 >= CLEAR then high += 1 elseif lift > 0.3 then ramp += 1 else flat += 1 end
end
print(string.format("desde la Plaza: %d studs con paso libre por debajo, %d en rampa, %d a ras de suelo (estaciones y túnel)", high, ramp, flat))
print("OK")
