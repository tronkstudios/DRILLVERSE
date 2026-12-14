-- Compras con Robux: Robot Dorado, nivel de mina y hueco extra (productos) y
-- x2 monedas (pase de juego). Pon los IDs en src/shared/Config/Products.lua.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Products = require(Shared.Config.Products)
local Mine = require(Shared.Config.Mine)
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local GameService = require(script.Parent.GameService)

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
	local passId = Products.GamePasses.DoubleCoins
	if not data or passId == 0 then
		return
	end
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
	if ok and owns then
		data.doubleCoins = true
		GameService.sync(player)
	end
end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == Products.GamePasses.DoubleCoins then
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
