-- Compras con Robux. Pon los IDs en src/shared/Config/Products.lua.
--   * Productos: Robot Dorado, nivel de mina, hueco extra, vales de cápsula, pociones
--     de suerte y pack de inicio.
--   * Pases: x2 monedas, suerte, abrir x3, auto-abrir y VIP.
--   * Suscripción: Club del Taladro.
-- Los vales y las pociones son "objetos aleatorios de pago": a los jugadores con
-- restricción (GachaService.isRestricted) no se les entregan y Roblox les devuelve los Robux.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Products = require(Shared.Config.Products)
local Mine = require(Shared.Config.Mine)
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local GameService = require(script.Parent.GameService)
local GachaService = require(script.Parent.GachaService)
local MissionService = require(script.Parent.MissionService)

local MonetizationService = {}

-- Cada función entrega el producto y devuelve true; si no puede, devuelve false y
-- Roblox devuelve el dinero al jugador pasado un tiempo.
local deliver = {}

function deliver.MechaDorado(player, data)
	if Formulas.minerCount(data) >= Formulas.mineSlots(data) then
		data.mine.ExtraSlots += 1 -- el Robot Dorado siempre trae su propio hueco
	end
	data.miners.MechaDorado = (data.miners.MechaDorado or 0) + 1
	GameService.notify(player, "¡Robot Dorado conseguido!")
	return true
end

function deliver.MineLevel(player, data)
	if data.mine.Level >= Mine.upgrades.Level.maxLevel then
		return false
	end
	data.mine.Level += 1
	PlotService.refresh(player)
	GameService.notify(player, "¡Tu mina sube al nivel " .. data.mine.Level + 1 .. "!")
	return true
end

function deliver.MineSlot(player, data)
	if data.mine.ExtraSlots >= Mine.MAX_EXTRA_SLOTS then
		return false
	end
	data.mine.ExtraSlots += 1
	GameService.notify(player, "¡Un hueco más para tus robots!")
	return true
end

-- Vales, pociones y pack de inicio (Products.GACHA).
for name, pack in Products.GACHA do
	deliver[name] = function(player, data)
		if pack.random and GachaService.isRestricted(player) then
			return false
		end
		if pack.once and data.starterBought then
			return false
		end
		if pack.tickets then
			GachaService.addTickets(player, data, pack.tickets)
		end
		if pack.luckMinutes then
			GachaService.addLuck(player, data, pack.luckMinutes)
		end
		if pack.robot then
			MissionService.grantRobot(player, data, pack.robot, "robux")
		end
		if pack.once then
			data.starterBought = true
		end
		MissionService.sync(player)
		return true
	end
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local data = player and DataService.get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if data.receipts[info.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local handler
	for name, id in Products.DevProducts do
		if id ~= 0 and id == info.ProductId then
			handler = deliver[name]
		end
	end
	if not handler then
		warn("[Monetization] producto desconocido", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not handler(player, data) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.receipts[info.PurchaseId] = true
	DataService.save(player)
	GameService.MinersChangedFire(player)
	GameService.sync(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function checkPasses(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local changed = false
	for name, passId in Products.GamePasses do
		if passId ~= 0 then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
			if ok and owns then
				if name == "DoubleCoins" then
					changed = changed or not data.doubleCoins
					data.doubleCoins = true
				elseif not data.passes[name] then
					data.passes[name] = true
					changed = true
					if name == "Vip" then
						data.questSlots += Products.VIP_SLOTS
					end
				end
			end
		end
	end
	-- Suscripción: se comprueba cada vez, porque puede caducar.
	local clubId = Products.Subscriptions.Club
	if clubId ~= "" then
		local ok, status = pcall(MarketplaceService.GetUserSubscriptionStatusAsync, MarketplaceService, player, clubId)
		local active = ok and status.IsSubscribed == true
		if (data.passes.Club == true) ~= active then
			data.passes.Club = active or nil
			changed = true
		end
	end
	if changed then
		GameService.sync(player)
		MissionService.sync(player)
	end
end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased then
			checkPasses(player)
		end
	end)
	local function onPlayer(player)
		task.wait(2)
		checkPasses(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do -- los que entraron antes de arrancar
		task.spawn(onPlayer, player)
	end
end

return MonetizationService
