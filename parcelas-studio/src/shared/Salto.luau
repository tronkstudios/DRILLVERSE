-- Salto al siguiente taladro: cuántos golpes y segundos cuesta una roca real con el taladro que
-- llevas y con el siguiente recién comprado. Usa las mismas fórmulas que pican la roca
-- (Formulas.power y Formulas.hitsPerSecond), así que lo que enseña el taller es lo que pasa fuera.
-- No cambia precios, daño ni premios.
local Shared = script.Parent
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Upgrades = require(Shared.Config.Upgrades)
local Formulas = require(Shared.Formulas)

local Salto = {}

local HP_EPSILON = 1e-3 -- la misma vida que el servidor da por cero (GameService)
local MIN_NOW = 8 -- con menos golpes hoy, la diferencia no se nota: se busca otra roca más dura
local MIN_NEXT = 2 -- si el nuevo la rompe de un golpe, tampoco se compara bien
-- Orden dentro de una zona: el épico sale a menudo y tiene bastante vida; después el legendario.
local ORDER = { 4, 5, 3 }

function Salto.hits(hp: number, power: number): number
	if power <= 0 then
		return math.huge
	end
	return math.max(1, math.ceil((hp - HP_EPSILON) / power))
end

-- Los datos tal y como quedan justo después de comprar el taladro siguiente (handlers.Drill).
function Salto.after(data)
	if not Drills[data.drill + 1] then
		return nil
	end
	local copy = table.clone(data)
	copy.drill = data.drill + 1
	copy.upgrades = table.clone(data.upgrades)
	for kind in copy.upgrades do
		if not (Upgrades[kind] and Upgrades[kind].keep) then
			copy.upgrades[kind] = 0
		end
	end
	return copy
end

-- last = { field, id } de la última roca que has picado, o nil.
-- Devuelve { rock, field, hp, now, next, nowTime, nextTime } o nil si ya no hay taladro siguiente.
function Salto.compare(data, last)
	local after = Salto.after(data)
	if not after then
		return nil
	end
	local power, power2 = Formulas.power(data), Formulas.power(after)
	local speed, speed2 = Formulas.hitsPerSecond(data), Formulas.hitsPerSecond(after)
	local best
	-- true = esta roca enseña bien la diferencia
	local function try(field, rock)
		local now, new = Salto.hits(rock.hp, power), Salto.hits(rock.hp, power2)
		local row = {
			rock = rock.id, field = field.id, hp = rock.hp,
			now = now, next = new, nowTime = now / speed, nextTime = new / speed2,
		}
		if not best or now > best.now then
			best = row -- por si ninguna cumple: la más dura de las vistas
		end
		if now >= MIN_NOW and new >= MIN_NEXT and new < now then
			best = row
			return true
		end
		return false
	end

	local top = 1
	for id in Fields do
		if id > top and Formulas.fieldUnlocked(data, id) then
			top = id
		end
	end
	if last and Fields[last.field] then
		for _, rock in Fields[last.field].rocks do
			if rock.id == last.id and try(Fields[last.field], rock) then
				return best
			end
		end
	end
	for id = top, #Fields do
		for _, index in ORDER do
			if try(Fields[id], Fields[id].rocks[index]) then
				return best
			end
		end
	end
	return best
end

return Salto
