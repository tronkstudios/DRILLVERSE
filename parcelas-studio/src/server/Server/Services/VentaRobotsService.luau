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
local DataService = require(script.Parent.DataService)
local Service = {}
local GameService, saleRemote
local sessions = setmetatable({}, { __mode = "k" })

local function session(data, v)
	local s = sessions[data]
	if not s or s.bags ~= v.bags then
		s = { bags = v.bags, runs = {}, due = {}, failures = {}, coins = 0, trips = 0 }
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


-- GameService.addCoins redondea hacia abajo y da una moneda como mínimo.
-- Acumular fracciones antes de llamar evita crear monedas con ventas diminutas.
local function settle(player, data, s, v, key, t)
	if t.finished then return end
	local bag = v.bags[key]
	if bag ~= t.bag then t.finished = true return end
	local coins, units = Packs.sum(bag)
	local mult = Formulas.coinMultiplier(data)
	assert(mult > 0 and mult < math.huge, "Multiplicador no válido")
	local exact = coins * Formulas.sellBonus(data) + v.rest / mult
	local gross = exact * mult
	assert(gross >= 0 and gross < math.huge, "Valor de mochila no válido")
	local paid = 0
	if gross >= 1 then
		local ok, result = pcall(GameService.addCoins, player, data, exact)
		if not ok then
			t.finished = true
			s.failures[key] = (s.failures[key] or 0) + 1
			warn("[Robots] cobro aplazado, mochila conservada", result)
			return
		end
		paid = result
	end
	-- Saldo y retirada del lote se hacen sin ceder el turno. Avisos y animación
	-- son posteriores, por lo que un error en la interfaz no repite el pago.
	v.bags[key] = nil
	t.paid, t.finished = true, true
	s.failures[key] = nil
	v.rest = math.clamp(gross - paid, 0, 1)
	v.sold += paid
	v.autoSold += paid
	s.coins += paid
	s.trips += 1
	if paid > 0 then
		if not teaching(data) then
			pcall(function() require(script.Parent.MissionService).event(player, data, "sell", { amount = paid }) end)
		end
		if saleRemote then
			saleRemote:FireClient(player, { paid = paid, units = units, at = t.at, key = key, session = s.coins })
		end
	end
	GameService.sync(player)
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
	s.due[key] = nil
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
			local first = v.trips == 0 or key == Packs.RECOVER
			s.due[key] = now + (if first then Packs.FIRST else Packs.EVERY)
		end
		if now >= s.due[key] or (units >= Packs.CAPACITY and not s.failures[key]) then
			depart(player, data, s, v, key, now)
		end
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
			if data and not (DataService.isTeleporting and DataService.isTeleporting(player)) then
				local ok, err = pcall(advance, player, data, now)
				if not ok then warn("[Robots] reparto aplazado", err) end
			end
		end
	end)
end
return Service
