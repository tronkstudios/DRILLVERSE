-- Renacer: la capa corta de prestigio, debajo de La Estirpe (docs/minas-interiores/PROPUESTA.md §3).
-- Decisión de josemi (19-12-2026): primer renacer al terminar 4 plantas, el segundo con 8 y del
-- tercero en adelante con la mina entera (12). «Terminar» una planta = el nivel 1 de sus tres
-- encargos, la misma regla que abre la siguiente (Formulas.missionsDone).
--
-- Lo comparten servidor (RebirthService) y cliente (RenacerController): las fórmulas están solo
-- aquí, así el panel enseña lo mismo que cobra el servidor (nota de la bóveda «Rebirth and Prestige
-- System End to End»). Sin dependencias de Formulas (Formulas lo usa a él).
--
-- data.rebirth = { count, points, perks = { Speed, Power, Backpack, Sell, Lucky }, best, at }
--   count  = renaceres hechos           points = puntos sin gastar
--   best   = planta más honda terminada en una vida anterior («Ya conoces la planta»)
--   at     = os.time() del último renacer (para la analítica y el panel)
local Fields = require(script.Parent.Fields)
local Plantas = require(script.Parent.Plantas)
local CajaFuerte = require(script.Parent.CajaFuerte)

local Rebirth = {}

-- Apagado (josemi, 19-12-2026 23:54): «ahora mismo no le veo una función; más adelante, si se me
-- ocurre una buena, la hacemos». Sin botón RENACER (ready() da false) y el servidor no deja renacer
-- ni gastar puntos. Las partidas guardan data.rebirth tal cual: quien ya hubiera renacido conserva
-- lo ganado (nada de perder progreso). Para volver: true.
Rebirth.ENABLED = false
-- Plantas que pide el renacer 1, 2 y del 3 en adelante: el final de cada región (PLAN §0).
Rebirth.GOALS = Plantas.regionEnds() -- { 4, 8, 12 }
Rebirth.SELL_PER = 0.50 -- +50 % al vender por renacer, sumado (x1,5, x2, x2,5...)
Rebirth.KNOWN_GOAL = 0.5 -- el nivel 1 de los encargos de una planta ya terminada pide la mitad
Rebirth.MAX_COUNT = 1000 -- tope de seguridad, no de diseño

-- Mejoras del Taller del Renacer: 1 punto por nivel. El renacer k da k puntos (1, 2, 3...).
Rebirth.PERKS = {
	{ id = "Speed", name = "Taladro veloz", per = 0.15, max = 10, text = "+15 % golpes por segundo", icon = "speed" },
	{ id = "Power", name = "Brazo fuerte", per = 0.10, max = 10, text = "+10 % de daño por golpe", icon = "power" },
	{ id = "Backpack", name = "Mochila grande", per = 0.25, max = 8, text = "+25 % de sitio en la mochila", icon = "bag" },
	{ id = "Sell", name = "Buen vendedor", per = 0.10, max = 10, text = "+10 % al vender", icon = "coin" },
	{ id = "Lucky", name = "Olfato de la suerte", per = 0.05, max = 5, text = "Bloques de la Suerte un 5 % más a menudo", icon = "luck" },
}
Rebirth.perkById = {}
for i, perk in Rebirth.PERKS do
	perk.order = i
	Rebirth.perkById[perk.id] = perk
end

-- Rellena lo que falte sin tocar lo que haya (partidas viejas o a medias).
function Rebirth.state(data)
	local r = data.rebirth
	if type(r) ~= "table" then
		r = {}
		data.rebirth = r
	end
	for key, value in { count = 0, points = 0, best = 0, at = 0 } do
		if type(r[key]) ~= "number" or r[key] ~= r[key] then
			r[key] = value
		end
	end
	if type(r.perks) ~= "table" then
		r.perks = {}
	end
	for _, perk in Rebirth.PERKS do
		local level = r.perks[perk.id]
		if type(level) ~= "number" or level ~= level or level < 0 then
			r.perks[perk.id] = 0
		end
	end
	return r
end

local function count(data)
	local r = type(data) == "table" and data.rebirth
	return type(r) == "table" and tonumber(r.count) or 0
end

function Rebirth.perkLevel(data, id)
	local r = type(data) == "table" and data.rebirth
	local perks = type(r) == "table" and r.perks
	local level = type(perks) == "table" and tonumber(perks[id]) or 0
	local perk = Rebirth.perkById[id]
	return perk and math.clamp(math.floor(level), 0, perk.max) or 0
end

-- Multiplicadores (1 = nada). Los usa Formulas.
function Rebirth.mult(data, id)
	local perk = Rebirth.perkById[id]
	return 1 + (perk and perk.per * Rebirth.perkLevel(data, id) or 0)
end

-- Lo que paga de más una venta (mochila y Caja Fuerte).
function Rebirth.sellBonus(data)
	return 1 + Rebirth.SELL_PER * count(data) + Rebirth.perkById.Sell.per * Rebirth.perkLevel(data, "Sell")
end

-- Plantas que pide el renacer número n (1 = el primero).
function Rebirth.goal(n)
	return Rebirth.GOALS[math.clamp(n, 1, #Rebirth.GOALS)]
end

-- ¿Ha terminado la planta? (nivel 1 de sus tres encargos, como Formulas.missionsDone)
function Rebirth.floorDone(data, floor)
	local field = Fields[floor]
	local levels = field and type(data.boardLevels) == "table" and data.boardLevels[tostring(floor)]
	if not levels then
		return false
	end
	for i in field.missions do
		if (tonumber(levels[i]) or 0) < 1 then
			return false
		end
	end
	return true
end

-- Planta más honda terminada en esta vida (las plantas se terminan en orden).
function Rebirth.deepest(data)
	local deepest = 0
	for floor = 1, #Fields do
		if not Rebirth.floorDone(data, floor) then
			break
		end
		deepest = floor
	end
	return deepest
end

-- ¿Puede renacer ya? Devuelve sí/no, las plantas que pide y las que lleva terminadas.
function Rebirth.ready(data)
	local goal = Rebirth.goal(count(data) + 1)
	local done = Rebirth.deepest(data)
	return Rebirth.ENABLED and done >= goal and count(data) < Rebirth.MAX_COUNT, goal, done
end

-- Puntos que da el renacer número n.
function Rebirth.pointsFor(n)
	return n
end

-- «Ya conoces la planta»: ¿la terminó en una vida anterior?
function Rebirth.known(data, fieldId)
	local r = type(data) == "table" and data.rebirth
	return type(r) == "table" and (tonumber(r.best) or 0) >= fieldId
end

-- Lo que enseña la pantalla de «ahora / después» antes de confirmar. Lo mismo que hará el servidor.
function Rebirth.preview(data)
	local r = data.rebirth or {}
	local n = count(data) + 1
	local ok, goal, done = Rebirth.ready(data)
	local after = { rebirth = { count = n, perks = r.perks or {} } }
	return {
		ok = ok,
		goal = goal,
		done = done,
		goalName = Plantas.LIST[goal] and Plantas.LIST[goal].name or "",
		regionName = Plantas.REGIONES[Plantas.regionOf(goal)] and Plantas.REGIONES[Plantas.regionOf(goal)].name or "",
		number = n,
		points = Rebirth.pointsFor(n),
		sellNow = Rebirth.sellBonus(data),
		sellAfter = Rebirth.sellBonus(after),
		-- Lo que se pierde (en rojo) y lo que se queda (en verde).
		lose = { "Monedas", "Taladro y sus mejoras", "Plantas abiertas", "Encargos de las plantas", "Lo que lleves en la mochila" },
		keep = { "Robots y tu mina", if CajaFuerte.KEEP_ON_REBIRTH then "Tu Caja Fuerte y lo que guarda" else "Tu Caja Fuerte (vacía)", "Nivel de jugador", "Robodéx, vales y tuercas", "Álbum y tesoros", "Premios del Bloque de la Suerte", "La Estirpe y tus compras" },
	}
end

return Rebirth
