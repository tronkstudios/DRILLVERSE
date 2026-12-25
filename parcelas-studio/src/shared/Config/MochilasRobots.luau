-- Una mochila por ayudante. La clave persiste aunque se reconstruyan sus piezas.
-- Solo se guardan las menas y su valor. El recorrido visual vive en el servidor.
local Packs = {}
Packs.CAPACITY = 12
-- Un mineral cada ORE segundos: la mochila se llena en 48 s y el viaje completa el minuto. Así cada venta trae
-- lo que la ventana dice que gana ese robot por minuto (antes, un goteo de +5, +7 y +7; josemi, 25-12).
Packs.ORE = 4
Packs.ORE_FIRST = .7 -- la primera carga de la partida, seguida: se ve el ciclo entero en 15 segundos
Packs.GIFT = 40 -- y trae ya lo de 40 segundos (una sola vez): que la primera venta se note
Packs.FIRST = 4 -- segundos desde el primer mineral hasta salir: la primera vez, y con lo que quedó de otro día
Packs.EVERY = 80 -- con la mochila sin llenar, como mucho esto
Packs.PICK = .85
Packs.DROP = 1.05
Packs.SPEED = 17
Packs.MIN_WALK = 1.35
Packs.MAX_WALK = 9
Packs.RETRY_MAX = 60
Packs.RECOVER = "_pendiente"

function Packs.key(id, ordinal)
	return tostring(id) .. ":" .. tostring(ordinal)
end

local function valid(n)
	return type(n) == "number" and n == n and n >= 0 and n < math.huge
end

function Packs.sum(ores)
	local coins, units = 0, 0
	if type(ores) == "table" then
		for _, row in ores do
			if type(row) == "table" and valid(row.coins) and valid(row.n) then
				coins += row.coins
				units += row.n
			end
		end
	end
	return coins, units
end

local function add(ores, id, n, coins)
	if type(id) ~= "string" or not valid(n) or not valid(coins) then return false end
	local old = ores[id]
	local c, u = 0, 0
	if type(old) == "table" and valid(old.n) and valid(old.coins) then
		c, u = old.coins, old.n
	end
	if not valid(c + coins) or not valid(u + n) then return false end
	ores[id] = { n = u + n, coins = c + coins }
	return true
end

local function recover(v, prev)
	if type(prev) ~= "table" or next(prev) == nil then return end
	local ore = v.bags[Packs.RECOVER] or {}
	for id, entry in prev do
		if type(entry) == "table" then add(ore, id, entry.n, entry.coins) end
	end
	if next(ore) then v.bags[Packs.RECOVER] = ore end
end

-- Las partidas antiguas pueden tener material almacenado, esperando o a mitad
-- de viaje. El viaje ya cobrado no tenía lote. Al migrar se consumen los tres
-- campos de origen en el mismo paso, sin una escritura adicional ni esperas.
function Packs.state(data)
	local v = data.silo
	if type(v) ~= "table" then v = {} data.silo = v end
	local gen = type(data.legacy) == "table" and tonumber(data.legacy.gen) or 1
	local reset = v.gen ~= nil and v.gen ~= gen
	if reset or type(v.bags) ~= "table" then v.bags = {} end
	if not reset then
		recover(v, v.ores)
		recover(v, v.auto)
		if type(v.trip) == "table" and not v.trip.paid then recover(v, v.trip.ores) end
	else
		v.rest = 0
	end
	v.gen = gen
	v.mode, v.ores, v.count, v.auto, v.trip, v.tuto, v.told = nil, nil, nil, nil, nil, nil, nil
	for _, key in { "trips", "autoSold", "sold", "rest" } do
		if not valid(v[key]) then v[key] = 0 end
	end
	return v
end

function Packs.load(v, key)
	local _, units = Packs.sum(v.bags[key])
	return units
end

function Packs.deposit(v, key, ore, value, count)
	if type(key) ~= "string" or not valid(value) or not valid(count) or count <= 0 then return 0 end
	local bag = v.bags[key]
	if type(bag) ~= "table" then bag = {} end
	-- Un golpe completo entra siempre. El bonus x2 puede llenar el último hueco de sobra.
	local ok = add(bag, ore, count, value * count)
	if not ok then return 0 end
	v.bags[key] = bag
	return count
end

function Packs.total(data)
	local coins, units = 0, 0
	for _, bag in Packs.state(data).bags do
		local c, n = Packs.sum(bag)
		coins += c
		units += n
	end
	return coins, units
end
return Packs
