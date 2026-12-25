-- Ventas automáticas. La mochila sigue en la partida hasta cobrar en el mostrador.
-- Reentrar antes de la entrega reinicia el trayecto. Después, solo queda el saldo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Packs = require(Shared.Config.MochilasRobots)
local LuckyBlock = require(Shared.Config.LuckyBlock)
local Quests = require(Shared.Config.Quests)
local Formulas = require(Shared.Formulas)
local RobotWork = require(Shared.RobotWork)
local DataService = require(script.Parent.DataService)
local Service = {}
local GameService, saleRemote
local sessions = setmetatable({}, { __mode = "k" })

local function session(data, v)
	local s = sessions[data]
	if not s or s.bags ~= v.bags then
		s = { bags = v.bags, runs = {}, due = {}, failures = {}, coins = 0, trips = 0, left = {} }
		for key in v.bags do s.left[key] = true end -- lo que traía de otro día: se vende lo primero
		sessions[data] = s
	end
	return s
end

function Service.summary(data)
	local v = Packs.state(data)
	local s = session(data, v)
	local _, units = Packs.total(data)
	local delivering = 0
	for _, t in s.runs do if not t.finished then delivering += 1 end end
	return { units = units, capacity = Packs.CAPACITY, sold = s.coins, trips = s.trips, delivering = delivering }
end

function Service.deposit(player, data, def, value, count, key)
	if type(count) ~= "number" or count <= 0 or count >= math.huge then return 0 end
	local v = Packs.state(data)
	key = key or Packs.RECOVER
	local s = session(data, v)
	if s.runs[key] then return 0 end
	return Packs.deposit(v, key, def and def.id or "Mineral", value, count * LuckyBlock.boost(data, "robots"))
end

-- Entre salida y vuelta, el trabajador no puede picar una segunda vez.
function Service.trip(data, now, key)
	local s = sessions[data]
	local t = s and s.bags == data.silo.bags and s.runs[key]
	if not t then return nil end
	local time = math.max(now - t.t0, 0)
	if time < Packs.PICK then return "carga", time / Packs.PICK, t end
	time -= Packs.PICK
	if time < t.walk then return "va", time / t.walk, t end
	time -= t.walk
	if time < Packs.DROP then return "entrega", time / Packs.DROP, t end
	return "vuelve", math.min((time - Packs.DROP) / t.walk, 1), t
end

local function teaching(data): boolean
	for _, npc in Quests.NPCS do
		if npc.id == Quests.GUIDE_NPC then
			local entry = type(data.quests) == "table" and data.quests[npc.id]
			local quest = type(entry) == "table" and npc.chain and npc.chain[entry.step]
			return quest ~= nil and quest ~= false and quest.kind == "sell"
		end
	end
	return false
end


-- La cuenta de una venta: lo que se abona (en la moneda de GameService.addCoins, que redondea hacia abajo y da una
-- como mínimo), las monedas que entran y la fracción que queda para la siguiente. La usan el cobro y lo que se anuncia
-- (worth): con un resto de 0,8 y una mochila de 5,4 se decía 5 y se pagaban 6 (josemi, 25-12).
local function bill(data, bag, rest: number): (number, number, number)
	local mult = Formulas.coinMultiplier(data)
	assert(mult > 0 and mult < math.huge, "Multiplicador no válido")
	local exact = (Packs.sum(bag)) * Formulas.sellBonus(data) + rest / mult
	local gross = exact * mult
	assert(gross >= 0 and gross < math.huge, "Valor de mochila no válido")
	local paid = if gross >= 1 then math.floor(gross) else 0
	return exact, paid, math.clamp(gross - paid, 0, 1)
end

-- Acumular fracciones antes de cobrar evita crear monedas con ventas diminutas.
-- quiet = no avisa de esta venta por separado (RECOGER junta las de todos en un solo aviso). Contesta lo cobrado.
local function settle(player, data, s, v, key, t, quiet)
	if t.finished then return 0 end
	local bag = v.bags[key]
	if bag ~= t.bag then t.finished = true return 0 end
	local units = select(2, Packs.sum(bag))
	local exact, paid, rest = bill(data, bag, v.rest)
	if paid > 0 then
		local ok, result = pcall(GameService.addCoins, player, data, exact)
		if not ok then
			t.finished = true
			s.failures[key] = (s.failures[key] or 0) + 1
			warn("[Robots] cobro aplazado, mochila conservada", result)
			return 0
		end
		rest = math.clamp(paid + rest - result, 0, 1)
		paid = result
	end
	-- Saldo y retirada del lote se hacen sin ceder el turno. Avisos y animación
	-- son posteriores, por lo que un error en la interfaz no repite el pago.
	local first = v.sold == 0 and v.autoSold == 0 and paid > 0 -- la primera venta de su vida: la guía la celebra
	v.bags[key] = nil
	t.paid, t.finished = true, true
	s.failures[key] = nil
	v.rest = rest
	v.sold += paid
	v.autoSold += paid
	s.coins += paid
	s.trips += 1
	local id, n = string.match(key, "^(.*):(%d+)$")
	local private = id ~= nil and RobotWork.siteOf(data, id, tonumber(n) :: number) == RobotWork.PRIVATE
	if private then
		RobotWork.mina(data).ganado += paid
	end
	if paid > 0 then
		if not teaching(data) then
			pcall(function() require(script.Parent.MissionService).event(player, data, "sell", { amount = paid }) end)
		end
		if saleRemote and not quiet then
			saleRemote:FireClient(player, { paid = paid, units = units, at = t.at, key = key, session = s.coins, primera = if first then true else nil, privada = if private then true else nil })
		end
	end
	GameService.sync(player)
	return paid
end

-- Las monedas que cobraría el jugador si recogiera ahora esas mochilas: la misma cuenta que collect, una tras otra.
function Service.worth(data, keys: { string }): number
	local v, coins = Packs.state(data), 0
	local s, rest = session(data, v), v.rest
	for _, key in keys do
		local t = s.runs[key]
		if v.bags[key] and not (t and t.finished) then
			local _, paid, left = bill(data, v.bags[key], rest)
			coins += paid
			rest = left
		end
	end
	return coins
end

-- RECOGER: cobra ya esas mochilas, sin paseo. Si alguna iba de camino al puesto se cobra por ese mismo viaje, que
-- queda cerrado: ninguna se paga dos veces. Contesta el total cobrado.
function Service.collect(player, data, keys: { string }): number
	local v = Packs.state(data)
	local s = session(data, v)
	local paid, units = 0, 0
	local first = v.sold == 0 and v.autoSold == 0
	for _, key in keys do
		local bag, t = v.bags[key], s.runs[key]
		if bag and not (t and t.finished) then
			units += select(2, Packs.sum(bag))
			paid += settle(player, data, s, v, key, t or { bag = bag }, true)
		end
		s.runs[key], s.due[key], s.left[key] = nil, nil, nil
	end
	if paid > 0 and saleRemote then
		saleRemote:FireClient(player, { paid = paid, units = units, key = keys[1], session = s.coins, primera = if first then true else nil, privada = true, recogida = true })
	end
	return paid
end

local function depart(player, data, s, v, key, now)
	local walk, at
	if Service.route then
		local ok, seconds, spot = pcall(Service.route, player, data, key)
		if ok and type(seconds) == "number" and seconds == seconds then
			walk, at = seconds, spot
		elseif not ok then
			warn("[Robots] sin ruta visible", seconds)
		end
	end
	v.trips += 1
	s.runs[key] = {
		id = v.trips, t0 = now, at = at, bag = v.bags[key],
		walk = math.clamp(walk or Packs.MIN_WALK, Packs.MIN_WALK, Packs.MAX_WALK),
	}
	s.due[key], s.left[key] = nil, nil
end

local function advance(player, data, now)
	local v = Packs.state(data)
	local s = session(data, v)
	for key, t in s.runs do
		local elapsed = now - t.t0
		if not t.finished and elapsed >= Packs.PICK + t.walk + Packs.DROP * .35 then
			settle(player, data, s, v, key, t)
		end
		if elapsed >= Packs.PICK + 2 * t.walk + Packs.DROP then
			s.runs[key] = nil
			local tries = s.failures[key]
			if tries then s.due[key] = now + math.min(2 ^ tries, Packs.RETRY_MAX) end
		end
	end
	for key, bag in v.bags do
		if s.runs[key] then continue end
		local coins, units = Packs.sum(bag)
		if units <= 0 and coins <= 0 then v.bags[key] = nil continue end
		if not s.due[key] then
			local first = v.trips == 0 or key == Packs.RECOVER or s.left[key]
			s.due[key] = now + (if first then Packs.FIRST else Packs.EVERY)
		end
		if now >= s.due[key] or (units >= Packs.CAPACITY and not s.failures[key]) then
			depart(player, data, s, v, key, now)
		end
	end
	-- Lo que han cobrado sus robots desde siempre: la guía sabe así si ya ha visto vender al primero.
	if player:GetAttribute("RobotVendido") ~= v.autoSold then
		player:SetAttribute("RobotVendido", v.autoSold)
	end
end

function Service.start(gameService)
	GameService = gameService
	saleRemote = Instance.new("RemoteEvent")
	saleRemote.Name = "RobotVenta"
	saleRemote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	local tick = 0
	RunService.Heartbeat:Connect(function(dt)
		tick += dt
		if tick < .15 then return end
		tick = 0
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local data = DataService.get(player)
			if data and DataService.abierta(player) then -- ni mientras se guarda para irse: aquí se diría y allí no estaría
				local ok, err = pcall(advance, player, data, now)
				if not ok then warn("[Robots] reparto aplazado", err) end
			end
		end
	end)
end
return Service
