-- Compras con Robux: Mecha Dorado (producto) y x2 monedas (pase de juego).
-- Pon los IDs en src/shared/Config/Products.lua.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Products = require(Shared.Config.Products)
local Miners = require(Shared.Config.Miners)
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)

local MonetizationService = {}

local productHandlers = {}
productHandlers[Products.DevProducts.MechaDorado] = function(player, data)
	if Formulas.minerCount(data) >= Miners.MAX_SLOTS then
		-- Hueco extra garantizado: si está lleno, se sustituye el minero más débil.
		for _, def in Miners.list do
			if (data.miners[def.id] or 0) > 0 and def.currency == "coins" then
				data.miners[def.id] -= 1
				break
			end
		end
	end
	data.miners.MechaDorado = (data.miners.MechaDorado or 0) + 1
	GameService.notify(player, "👑 ¡Mecha Dorado conseguido!")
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
	local handler = productHandlers[info.ProductId]
	if not handler then
		warn("[Monetization] producto desconocido", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	handler(player, data)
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
