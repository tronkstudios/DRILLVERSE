-- Compras con Robux. El catálogo y los IDs están en Shared/Config/Products.
--   * Productos repetibles: ProcessReceipt. Una compra solo se confirma a Roblox cuando el
--     premio y su recibo están GUARDADOS juntos. Si el guardado falla se responde
--     NotProcessedYet y, al reintentar, el recibo ya apuntado evita entregarlo dos veces.
--   * Pases: la propiedad la dice Roblox y se vuelve a mirar en cada sesión y cada minuto, así
--     que una prueba gratuita o un reembolso no dejan el beneficio puesto para siempre.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Products = require(Shared.Config.Products)
local Skins = require(Shared.Config.Skins)

local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)
local MissionService = require(script.Parent.MissionService)

local DATA_WAIT = 60 -- segundos que espera un recibo a que cargue la partida
local RECHECK_SECONDS = 60

local MonetizationService = {}

------------------------------------------------------------------ PRODUCTOS
-- Cada función entrega el producto. NO puede negarse: el jugador ya ha pagado y Roblox no
-- devuelve los Robux. Los topes (Products.CATALOG.max) se miran antes de ofrecer la compra.
local deliver = {}

function deliver.MechaDorado(player, data)
	data.mine.ExtraSlots += 1 -- el Robot Dorado siempre trae su propio hueco
	data.miners.MechaDorado = (data.miners.MechaDorado or 0) + 1
	GameService.notify(player, "¡Robot Dorado conseguido!")
end

function deliver.MineSlot(player, data)
	data.mine.ExtraSlots += 1
	GameService.notify(player, "¡Un hueco más para tus robots!")
end

-- Espera a que cargue la partida: Roblox puede mandar recibos pendientes nada más entrar.
local function waitForData(player)
	local deadline = os.clock() + DATA_WAIT
	while player.Parent and os.clock() < deadline do
		local data = DataService.get(player)
		if data then
			return data
		end
		task.wait(0.25)
	end
	return DataService.get(player)
end

local function productName(productId)
	if productId ~= 0 then
		for name, id in Products.DevProducts do
			if id == productId then
				return name
			end
		end
	end
	return nil
end

function MonetizationService.processReceipt(info)
	local decision = Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local data = player and waitForData(player)
	if not data then
		return decision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	if not data.receipts[purchaseId] then
		local name = productName(info.ProductId)
		if not name or not deliver[name] then
			warn("[Monetization] producto desconocido", info.ProductId)
			return decision.NotProcessedYet
		end
		-- Recibo y premio se apuntan seguidos, sin esperas en medio: o están los dos o ninguno.
		data.receipts[purchaseId] = true
		data.bought[name] = (data.bought[name] or 0) + 1
		local ok, err = pcall(deliver[name], player, data)
		if not ok then
			warn("[Monetization] error al entregar", name, err)
		end
		GameService.MinersChangedFire(player)
		GameService.sync(player)
	end
	if DataService.save(player) or DataService.isTestSession(player) then
		return decision.PurchaseGranted
	end
	return decision.NotProcessedYet -- el recibo sigue apuntado: al reintentar solo se guarda
end

------------------------------------------------------------------ PASES
-- owned = { [pase] = true | false | nil (no se ha podido saber: se deja como estaba) }.
-- Devuelve si ha cambiado algo.
function MonetizationService.applyPasses(player, data, owned)
	local changed = false
	for name in data.passes do -- pases retirados del catálogo
		if Products.GamePasses[name] == nil then
			data.passes[name] = nil
			changed = true
		end
	end
	for name in Products.GamePasses do
		local has = owned[name]
		if has ~= nil and (data.passes[name] == true) ~= has then
			data.passes[name] = has or nil
			changed = true
			local skin = Skins.byPass[name]
			if has and skin then
				data.skin = skin.id -- se estrena al momento
			end
		end
	end
	data.doubleCoins = data.passes.DoubleCoins == true
	if data.skin ~= "" and not Skins.owned(data, data.skin) then
		data.skin = ""
		changed = true
	end
	return changed
end

-- El robot del pack es para siempre, así que exige compra de verdad (no prueba gratuita) y se
-- da una sola vez por partida.
function MonetizationService.grantStarter(player, data, bought)
	if not bought or data.starterBought then
		return false
	end
	data.starterBought = true
	MissionService.grantRobot(player, data, Products.STARTER.robot, "robux")
	return true
end

local function ownsPass(player, passId)
	if passId == 0 then
		return false
	end
	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
	if ok then
		return owns == true
	end
	return nil
end

local function checkPasses(player)
	local owned = {}
	for name, passId in Products.GamePasses do
		owned[name] = ownsPass(player, passId)
	end
	local data = DataService.get(player)
	if not data then
		return
	end
	local changed = MonetizationService.applyPasses(player, data, owned)
	if data.passes.Starter and not data.starterBought then
		local ok, ownership = pcall(function()
			return MarketplaceService:GetPassOwnershipAsync(player, Products.GamePasses.Starter)
		end)
		if DataService.get(player) == data and MonetizationService.grantStarter(player, data, ok and ownership.Owned == true) then
			changed = true
			task.spawn(DataService.save, player)
		end
	end
	if changed then
		GameService.giveDrill(player)
		GameService.MinersChangedFire(player)
		GameService.sync(player)
		MissionService.sync(player)
	end
end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = MonetizationService.processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		-- Roblox puede tardar unos segundos en dar el pase por comprado.
		for _, delay in { 0, 2, 5, 10 } do
			task.wait(delay)
			if not player.Parent then
				return
			end
			checkPasses(player)
			if ownsPass(player, passId) then
				return
			end
		end
	end)
	local function onPlayer(player)
		if waitForData(player) then
			checkPasses(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do -- los que entraron antes de arrancar
		task.spawn(onPlayer, player)
	end
	task.spawn(function()
		while true do
			task.wait(RECHECK_SECONDS)
			for _, player in Players:GetPlayers() do
				task.spawn(checkPasses, player)
			end
		end
	end)
end

return MonetizationService
