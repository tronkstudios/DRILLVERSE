-- Alcance del taladro: cuentas puras (no crea nada ni mira la pantalla). Lo usa DrillController.
--
-- Arreglo del 19-12 (rocas y perlas «a 2 de vida» que ya no se dejaban picar). Cuando una roca
-- llega a su último desgaste (25 % de vida o menos, RockWear), el cliente apunta muy abajo, a lo
-- que queda de ella. Si el rayo que busca la cara de la roca no la encontraba a esa altura, el
-- punto de golpe se quedaba en el centro de la roca: siempre «demasiado lejos» para el brazo. El
-- personaje intentaba acercarse, chocaba con la roca y no mandaba ni un golpe al servidor, así que
-- la vida se quedaba congelada (2 de 8, por ejemplo). Ahora:
--   1. Si el punto del rayo queda lejos, se usa la cara de la roca más cercana al personaje.
--   2. Si el personaje lleva un rato sin poder acercarse más y está pegado a la roca, golpea igual.
-- El servidor sigue decidiendo: comprueba la distancia por su cuenta (GameService.onDrill).
local DrillReach = {}

DrillReach.STALL_TIME = 0.6 -- s sin acercarse antes de golpear desde donde está
DrillReach.STALL_PROGRESS = 0.25 -- studs que tiene que ganar para contar como «se acerca»
DrillReach.CONTACT_SLACK = 0.35 -- margen para golpear la cara más cercana
DrillReach.STALL_SLACK = 2.5 -- pegado a la roca sin poder acercarse más: golpea igual

DrillReach.LEVEL_DOWN = 5 -- studs bajo el centro del personaje (2 bajo sus pies): más abajo es otra planta
DrillReach.LEVEL_UP = 5

-- ¿Está la roca a la altura del personaje? 0 = sí, -1 = queda debajo, 1 = queda encima. y = centro del personaje
-- cuando pisa el suelo; bottom y top = lo que ocupa la roca ahora mismo.
function DrillReach.level(y: number, bottom: number, top: number): number
	return if top < y - DrillReach.LEVEL_DOWN then -1 elseif bottom > y + DrillReach.LEVEL_UP then 1 else 0
end

-- Cosas que cuelgan de la roca y no son roca (la flecha de la racha flota por encima).
local SKIP = { Mark = true }

-- Piezas de la roca que se pueden tocar: la principal y lo que lleve dentro.
function DrillReach.parts(rock: Instance): { BasePart }
	local list = {}
	local function walk(parent: Instance)
		for _, child in parent:GetChildren() do
			if SKIP[child.Name] then
				continue
			end
			if child:IsA("BasePart") and (child.CanCollide or child.CanQuery) then
				table.insert(list, child)
			end
			walk(child)
		end
	end
	if rock:IsA("BasePart") then
		table.insert(list, rock :: BasePart)
	end
	walk(rock)
	return list
end

-- Punto de una pieza más cercano a otro punto (con la pieza girada o no).
local function closestOn(part: BasePart, point: Vector3): Vector3
	local cf, size = part.CFrame, part.Size
	local p = cf:PointToObjectSpace(point)
	local local_ = Vector3.new(
		math.clamp(p.X, -size.X / 2, size.X / 2),
		math.clamp(p.Y, -size.Y / 2, size.Y / 2),
		math.clamp(p.Z, -size.Z / 2, size.Z / 2)
	)
	return cf:PointToWorldSpace(local_)
end

local function flatGap(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Cara de la roca más cercana al personaje (en horizontal), buscada a la altura y.
-- Devuelve el punto y la distancia en horizontal; nil y math.huge si no hay piezas.
function DrillReach.surfacePoint(parts: { BasePart }, from: Vector3, y: number): (Vector3?, number)
	local best, bestGap = nil, math.huge
	local probe = Vector3.new(from.X, y, from.Z)
	for _, part in parts do
		if part.Parent then
			local point = closestOn(part, probe)
			local gap = flatGap(point, from)
			if gap < bestGap then
				best, bestGap = point, gap
			end
		end
	end
	return best, bestGap
end

-- Vigila si el personaje que va hacia una roca se sigue acercando.
export type Tracker = { rock: Instance?, best: number, since: number }

function DrillReach.tracker(): Tracker
	return { rock = nil, best = math.huge, since = 0 }
end

function DrillReach.reset(t: Tracker)
	t.rock = nil
end

-- true = lleva STALL_TIME sin ganar STALL_PROGRESS studs hacia esa roca.
function DrillReach.stalled(t: Tracker, rock: Instance, gap: number, now: number): boolean
	if t.rock ~= rock then
		t.rock, t.best, t.since = rock, gap, now
		return false
	end
	if gap < t.best - DrillReach.STALL_PROGRESS then
		t.best, t.since = gap, now
		return false
	end
	return now - t.since >= DrillReach.STALL_TIME
end

-- touchGap = distancia horizontal al punto que dio el rayo; surfaceGap = a la cara más cercana.
-- Devuelve "hit" o "approach", y si hay que golpear en la cara más cercana en vez de en el rayo.
function DrillReach.decide(touchGap: number, surfaceGap: number, reach: number, stalled: boolean): (string, boolean)
	if touchGap <= reach then
		return "hit", false
	end
	if surfaceGap <= reach + DrillReach.CONTACT_SLACK then
		return "hit", true
	end
	if stalled and surfaceGap <= reach + DrillReach.STALL_SLACK then
		return "hit", true
	end
	return "approach", false
end

------------------------------------------------------------------ REGLAS DEL SERVIDOR
-- Las usa GameService.onDrill, y DrillController para no mandar golpes que no van a contar. Los dos miden la misma
-- roca: el radio que se ve (atributo Radius), no el ancho de la pieza principal, que en el cobre es una losa de 4,5
-- studs dentro de un racimo de 8.
-- En altura se mide desde el pie de la roca, y el radio no cuenta: antes una roca grande alargaba el brazo hasta otra
-- capa (Codex, 25-12: desde la orilla del Desierto se picaba la fila de abajo). El centro del personaje está a 3 studs
-- del suelo y, en lo alto de un salto, a 10,2; con las capas a 12 studs, desde la de arriba queda a 15 o más.
DrillReach.SERVER_REACH = 14 -- brazo y taladro (unos 6) + STALL_SLACK + lo que se anda en 0,2 s de retraso
DrillReach.SERVER_ABOVE = 12.5 -- studs del centro del personaje sobre el pie de la roca
DrillReach.SERVER_BELOW = 6 -- y por debajo: la roca en un escalón. Desde la capa de abajo son 9
DrillReach.SERVER_TOP = 3.7 -- subido a ella, sobre su punta: las gigantes pasan de los 9 studs
DrillReach.CADENCE_MARGIN = 0.9 -- a la larga, como mucho un 11 % más rápido que el taladro
DrillReach.CADENCE_BURST = 2 -- golpes que pueden llegar juntos tras un tirón de la red

function DrillReach.radiusOf(rock: BasePart): number
	local radius = tonumber(rock:GetAttribute("Radius")) or 0
	return math.max(radius, rock.Size.X / 2, rock.Size.Z / 2)
end

-- Altura del suelo en el que se apoya la roca.
function DrillReach.footOf(rock: BasePart): number
	local spawn = rock:GetAttribute("SpawnPos")
	return if typeof(spawn) == "Vector3" then spawn.Y else rock.Position.Y - rock.Size.Y / 2
end

-- ¿Cuenta un golpe a esa roca dado desde `from` (centro del personaje)? slack = studs de más o de menos en todo.
function DrillReach.counts(from: Vector3, rock: BasePart, slack: number?): boolean
	local margin = slack or 0
	local radius = DrillReach.radiusOf(rock) + margin
	local gap, up = flatGap(from, rock.Position), from.Y - DrillReach.footOf(rock)
	if gap > DrillReach.SERVER_REACH + radius or up < -DrillReach.SERVER_BELOW - margin then
		return false
	end
	local height = tonumber(rock:GetAttribute("Height")) or rock.Size.Y
	return up <= DrillReach.SERVER_ABOVE + margin or gap <= radius and up <= height + DrillReach.SERVER_TOP + margin
end

-- Ritmo de golpes con hucha: cada golpe cuesta 1 y la hucha se llena al ritmo del taladro. Dos
-- golpes que la red junta entran los dos (antes el segundo se perdía), y nadie pica más deprisa.
export type Cadence = { saved: number, at: number }

function DrillReach.cadence(): Cadence
	return { saved = DrillReach.CADENCE_BURST, at = -math.huge }
end

function DrillReach.spend(c: Cadence, now: number, hitsPerSecond: number): boolean
	local gained = (now - c.at) * hitsPerSecond / DrillReach.CADENCE_MARGIN
	c.saved = math.min(c.saved + gained, DrillReach.CADENCE_BURST)
	c.at = now
	if c.saved < 1 then
		return false
	end
	c.saved -= 1
	return true
end

return DrillReach
