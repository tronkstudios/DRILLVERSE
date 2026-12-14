-- Bucle principal (todo se decide en el servidor; el cliente solo pide):
-- taladrar -> mochila -> vender -> comprar taladros, mejoras y mineros -> renacer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)

local MAX_DRILL_DISTANCE = 20
local HIT_TOLERANCE = 0.8

local GameService = {}
local remotes
local lastHit = {}
local minerChanged = Instance.new("BindableEvent")
GameService.MinersChanged = minerChanged.Event
function GameService.MinersChangedFire(player)
	minerChanged:Fire(player)
end

local function rockDefinition(fieldId, rockId)
	for _, rock in Fields[fieldId].rocks do
		if rock.id == rockId then
			return rock
		end
	end
	return nil
end

local function snapshot(data)
	local nextDrill = Drills[data.drill + 1]
	local upgradeCosts = {}
	for kind in Upgrades do
		upgradeCosts[kind] = Formulas.upgradeCost(data, kind) or false
	end
	local minerInfo = {}
	for _, def in Miners.list do
		minerInfo[def.id] = {
			count = data.miners[def.id] or 0,
			level = data.minerLevels[def.id] or 0,
			power = Formulas.minerPower(data, def.id),
			upgradeCost = Formulas.minerUpgradeCost(data, def.id) or false,
		}
	end
	return {
		coins = data.coins,
		drill = data.drill,
		drillName = Drills[data.drill].name,
		nextDrillName = nextDrill and nextDrill.name or false,
		nextDrillPrice = nextDrill and nextDrill.price or false,
		upgrades = data.upgrades,
		upgradeCosts = upgradeCosts,
		power = Formulas.power(data),
		hitsPerSecond = Formulas.hitsPerSecond(data),
		backpackCount = data.backpackCount,
		backpackCapacity = Formulas.backpackCapacity(data),
		miners = minerInfo,
		minerCount = Formulas.minerCount(data),
		minerSlots = Miners.MAX_SLOTS,
		cores = data.cores,
		coresOnRebirth = Formulas.coresForRebirth(data.runEarned),
		rebirths = data.rebirths,
		multiplier = Formulas.coinMultiplier(data),
		doubleCoins = data.doubleCoins,
	}
end

function GameService.sync(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	remotes.State:FireClient(player, snapshot(data))
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats["💰 Monedas"].Value = data.coins
		stats["🌀 Renacer"].Value = data.rebirths
	end
end

function GameService.notify(player, text)
	remotes.Notify:FireClient(player, text)
end

function GameService.addCoins(player, data, amount)
	amount = math.floor(amount * Formulas.coinMultiplier(data))
	data.coins += amount
	data.runEarned += amount
	data.lifetimeEarned += amount
	return amount
end

-- Daña una roca. Devuelve la definición si se ha roto.
function GameService.damageRock(rock, damage)
	if not rock.Parent or not rock:HasTag("Rock") then
		return nil
	end
	local hp = rock:GetAttribute("HP") - damage
	if hp > 0 then
		rock:SetAttribute("HP", hp)
		MapService.updateRockLabel(rock)
		return nil
	end
	rock:RemoveTag("Rock")
	local def = rockDefinition(rock:GetAttribute("FieldId"), rock:GetAttribute("RockId"))
	remotes.RockBroken:FireAllClients(rock.Position, def.color)
	MapService.respawnLater(rock)
	return def
end

local function giveDrill(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	for _, container in { player:FindFirstChild("Backpack"), player.Character } do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and item:GetAttribute("DrillId") then
					item:Destroy()
				end
			end
		end
	end
	local tool = Models.drillTool(Drills[data.drill])
	tool.Parent = player:WaitForChild("Backpack")
	-- Equiparlo directamente para que se pueda taladrar sin pulsar 1.
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:EquipTool(tool)
	end
end

local function onDrill(player, rock)
	local data = DataService.get(player)
	if not data or typeof(rock) ~= "Instance" or not rock:IsA("BasePart") or not rock:HasTag("Rock") then
		return
	end
	local now = os.clock()
	if lastHit[player] and now - lastHit[player] < (1 / Formulas.hitsPerSecond(data)) * HIT_TOLERANCE then
		return
	end
	lastHit[player] = now

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - rock.Position).Magnitude > MAX_DRILL_DISTANCE + rock.Size.X / 2 then
		return
	end
	local fieldId = rock:GetAttribute("FieldId")
	if not Formulas.fieldUnlocked(data, fieldId) then
		GameService.notify(player, "🔒 Necesitas " .. NumberFormat(Fields[fieldId].requiredPower) .. " de potencia")
		return
	end

	local def = GameService.damageRock(rock, Formulas.power(data))
	if not def then
		return
	end

	-- Roca rota: minerales a la mochila.
	data.rocksBroken += 1
	local capacity = Formulas.backpackCapacity(data)
	local shinies, gained = 0, 0
	for _ = 1, math.random(3, 5) do
		if data.backpackCount >= capacity then
			break
		end
		local entry = data.backpack[def.id] or { normal = 0, shiny = 0, value = def.value }
		data.backpack[def.id] = entry
		if math.random() < Formulas.shinyChance(data) then
			entry.shiny += 1
			shinies += 1
		else
			entry.normal += 1
		end
		data.backpackCount += 1
		gained += 1
	end
	if gained == 0 then
		GameService.notify(player, "🎒 ¡Mochila llena! Vuelve a la plaza a vender")
	elseif shinies > 0 then
		GameService.notify(player, "✨ ¡" .. def.id .. " brillante! (x5 de valor)")
	end
	GameService.sync(player)
end

function GameService.sell(player)
	local data = DataService.get(player)
	if not data or data.backpackCount == 0 then
		return
	end
	local total = 0
	for _, entry in data.backpack do
		total += entry.value * (entry.normal + entry.shiny * Formulas.SHINY_MULTIPLIER)
	end
	total = GameService.addCoins(player, data, total)
	data.backpack = {}
	data.backpackCount = 0
	remotes.Sold:FireClient(player, total)
	GameService.sync(player)
end

local handlers = {}

function handlers.Drill(player, data)
	local nextDrill = Drills[data.drill + 1]
	if not nextDrill then
		return false, "Ya tienes el mejor taladro (¡pronto más!)"
	end
	if data.coins < nextDrill.price then
		return false, "Te faltan monedas"
	end
	data.coins -= nextDrill.price
	data.drill = nextDrill.id
	for kind in data.upgrades do
		data.upgrades[kind] = 0
	end
	giveDrill(player)
	return true, "🛠️ ¡Nuevo taladro: " .. nextDrill.name .. "!"
end

function handlers.Upgrade(player, data, kind)
	if type(kind) ~= "string" or not Upgrades[kind] then
		return false
	end
	local cost = Formulas.upgradeCost(data, kind)
	if not cost then
		return false, "Nivel máximo"
	end
	if data.coins < cost then
		return false, "Te faltan monedas"
	end
	data.coins -= cost
	data.upgrades[kind] += 1
	return true
end

function handlers.BuyMiner(player, data, minerId)
	local def = type(minerId) == "string" and Formulas.minerDef(minerId)
	if not def or def.currency ~= "coins" then
		return false
	end
	if Formulas.minerCount(data) >= Miners.MAX_SLOTS then
		return false, "Tienes todos los huecos de mineros llenos"
	end
	if data.coins < def.price then
		return false, "Te faltan monedas"
	end
	data.coins -= def.price
	data.miners[def.id] = (data.miners[def.id] or 0) + 1
	minerChanged:Fire(player)
	return true, "🤖 ¡" .. def.name .. " contratado!"
end

function handlers.UpgradeMiner(player, data, minerId)
	local def = type(minerId) == "string" and Formulas.minerDef(minerId)
	if not def or (data.miners[def.id] or 0) == 0 then
		return false, "Primero consigue ese minero"
	end
	local cost = Formulas.minerUpgradeCost(data, def.id)
	if not cost then
		return false, "Nivel máximo"
	end
	if data.coins < cost then
		return false, "Te faltan monedas"
	end
	data.coins -= cost
	data.minerLevels[def.id] = (data.minerLevels[def.id] or 0) + 1
	return true, "⬆️ " .. def.name .. " nivel " .. data.minerLevels[def.id]
end

function handlers.Rebirth(player, data)
	local cores = Formulas.coresForRebirth(data.runEarned)
	if cores < 1 then
		return false, "Necesitas ganar " .. NumberFormat(Formulas.REBIRTH_DIVISOR) .. " monedas en esta partida"
	end
	data.cores += cores
	data.rebirths += 1
	data.coins = 0
	data.runEarned = 0
	data.drill = 1
	for kind in data.upgrades do
		data.upgrades[kind] = 0
	end
	data.minerLevels = {}
	data.backpack = {}
	data.backpackCount = 0
	giveDrill(player)
	if player.Character then
		player.Character:PivotTo(MapService.spawnCFrame)
	end
	return true, string.format("🌀 ¡Renacimiento! +%d Núcleos (x%.1f monedas)", cores, Formulas.coinMultiplier(data))
end

function handlers.Sell(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and (root.Position - MapService.shops.Sell.Position).Magnitude < 20 then
		GameService.sell(player)
		return true
	end
	return false, "Ve al puesto de VENDER de la plaza"
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = type(action) == "string" and handlers[action]
	if not data or not handler then
		return false
	end
	local success, message = handler(player, data, arg)
	if message then
		GameService.notify(player, message)
	end
	GameService.sync(player)
	return success
end

local function onPlayerAdded(player)
	local data = DataService.load(player)
	if not data then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "💰 Monedas"
	coins.Parent = stats
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "🌀 Renacer"
	rebirths.Parent = stats
	stats.Parent = player

	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		giveDrill(player)
	end)
	if player.Character then
		giveDrill(player)
	end
	minerChanged:Fire(player)
	GameService.sync(player)
end

function GameService.start()
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in { "Drill", "State", "Notify", "Sold", "RockBroken", "OpenShop" } do
		Instance.new("RemoteEvent", folder).Name = name
	end
	Instance.new("RemoteFunction", folder).Name = "Request"
	folder.Parent = ReplicatedStorage
	remotes = {}
	for _, child in folder:GetChildren() do
		remotes[child.Name] = child
	end
	GameService.remotes = remotes

	remotes.Drill.OnServerEvent:Connect(onDrill)
	remotes.Request.OnServerInvoke = onRequest

	-- Tiendas de la plaza.
	for key, counter in MapService.shops do
		counter:FindFirstChildOfClass("ProximityPrompt").Triggered:Connect(function(player)
			if key == "Sell" then
				GameService.sell(player)
			else
				remotes.OpenShop:FireClient(player, key)
			end
		end)
	end
	MapService.sellPad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player then
			GameService.sell(player)
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
		DataService.release(player)
	end)
end

return GameService
