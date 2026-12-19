-- Bloque de la Suerte (números y premios en Config/LuckyBlock). Todo se decide aquí; el cliente
-- (SuerteController) solo pinta el arcoíris, la flecha y el panel de probabilidades.
--   * Cada roca que rompes tú en una planta suma 1 a data.lucky.since y tira la probabilidad de la
--     planta. Con PITY rocas seguidas sin bloque, la siguiente lo trae.
--   * El bloque sale donde estaba la roca, es solo tuyo (OwnerId) y lo rompes tú: los robots no lo
--     ven (no está en la carpeta de rocas de la zona ni de la mina). Aguanta como un épico.
--   * Al romperlo se tira la tabla de LuckyBlock.odds(data) y se da el premio en el mismo paso, sin
--     ceder el turno: no hay forma de cobrarlo dos veces (damageRock le quita la etiqueta antes).
--   * Si te vas con un bloque sin romper, se apunta en data.lucky.waiting y vuelve a salir en tu
--     siguiente roca. Los premios de tiempo (data.boosts) solo corren mientras juegas.
-- No depende del mapa: usa la posición de la roca rota y su FieldId (planta n = zona n).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local LuckyBlock = require(Shared.Config.LuckyBlock)
local Rebirth = require(Shared.Config.Rebirth)
local Legacy = require(Shared.Config.Legacy)
local Plantas = require(Shared.Config.Plantas)
local NumberFormat = require(Shared.NumberFormat)
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)

local LuckyService = {}
LuckyService.rng = Random.new() -- las pruebas lo cambian para fijar las tiradas
local GameService -- se enlaza en start (GameService requiere este módulo)
local folder
local blocks = {} -- [player] = bloque vivo (uno como mucho por jugador)
local SIZE = 4.6

local function reveal(player, info)
	local remote = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Reveal")
	if remote then
		remote:FireClient(player, info)
	else
		GameService.notify(player, info.title .. "  " .. (info.text or ""))
	end
end

-- Probabilidad por roca en esta planta para esta partida.
function LuckyService.chance(data, floor)
	return 1 / LuckyBlock.oneIn(floor, Rebirth.mult(data, "Lucky"))
end

function LuckyService.blockOf(player)
	local block = blocks[player]
	if block and not block.Parent then
		blocks[player] = nil
		return nil
	end
	return block
end

------------------------------------------------------------------ APARECER
local function dress(block)
	-- Un «?» en cada lado. El arcoíris y las chispas los pone el cliente (SuerteController).
	local sign = Instance.new("BillboardGui")
	sign.Name = "SuerteSigno"
	sign.Size = UDim2.fromScale(4, 4)
	sign.StudsOffset = Vector3.new(0, SIZE * 0.9, 0)
	sign.MaxDistance = 180
	local mark = Instance.new("TextLabel")
	mark.Size = UDim2.fromScale(1, 1)
	mark.BackgroundTransparency = 1
	mark.Font = Enum.Font.FredokaOne
	mark.TextScaled = true
	mark.Text = "?"
	mark.TextColor3 = LuckyBlock.COLOR
	mark.TextStrokeColor3 = Color3.fromRGB(10, 16, 26)
	mark.TextStrokeTransparency = 0
	mark.Parent = sign
	sign.Parent = block
	local light = Instance.new("PointLight")
	light.Range = 10
	light.Brightness = 1.5
	light.Color = LuckyBlock.COLOR
	light.Shadows = false
	light.Parent = block
end

function LuckyService.spawn(player, data, floor, position)
	floor = math.clamp(tonumber(floor) or 1, 1, #Fields)
	local def = Fields[floor].rocks[LuckyBlock.HP_RARITY]
	local hp = LuckyBlock.hp(floor)
	local block = Instance.new("Part")
	block.Name = "BloqueSuerte"
	block.Size = Vector3.new(SIZE, SIZE, SIZE)
	block.Anchored = true
	block.CanCollide = true
	block.Material = Enum.Material.SmoothPlastic
	block.Color = LuckyBlock.COLOR
	block.Position = position + Vector3.new(0, SIZE / 2, 0)
	block:SetAttribute("Lucky", true)
	block:SetAttribute("OwnerId", player.UserId)
	block:SetAttribute("FieldId", floor)
	block:SetAttribute("RockId", def.id)
	block:SetAttribute("MaxHP", hp)
	block:SetAttribute("HP", hp)
	block:SetAttribute("Value", 0)
	block:SetAttribute("SpawnPos", position)
	block:SetAttribute("Radius", SIZE / 2)
	block:SetAttribute("Height", SIZE)
	block:SetAttribute("Temp", true)
	dress(block)
	block.Parent = folder
	block:AddTag("Rock")
	blocks[player] = block
	GameService.notify(player, "¡Ha salido un Bloque de la Suerte! Rómpelo")
	return block
end

-- Lo llama GameService.collect con cada roca que rompe el propio jugador.
function LuckyService.rockBroken(player, data, rock)
	if not LuckyBlock.ENABLED or rock:GetAttribute("OwnerId") or rock:GetAttribute("Starter") or rock:GetAttribute("Lucky") then
		return nil
	end
	local s = LuckyBlock.state(data)
	s.since += 1
	if LuckyService.blockOf(player) then
		return nil -- uno cada vez: el contador sigue
	end
	local floor = rock:GetAttribute("FieldId") or 1
	local position = rock:GetAttribute("SpawnPos") or rock.Position
	if s.waiting > 0 then
		s.waiting -= 1
		return LuckyService.spawn(player, data, floor, position)
	end
	if s.since >= LuckyBlock.PITY or LuckyService.rng:NextNumber() < LuckyService.chance(data, floor) then
		s.since = 0
		return LuckyService.spawn(player, data, floor, position)
	end
	return nil
end

------------------------------------------------------------------ PREMIOS
local function equip(player, data, skinId)
	data.skin = skinId
	if GameService.giveDrill then
		GameService.giveDrill(player)
	end
end

-- Da el premio. Devuelve el texto de la tarjeta.
local function give(player, data, prize, floor)
	local s = LuckyBlock.state(data)
	if prize.kind == "coins" then
		local coins = GameService.addCoins(player, data, LuckyBlock.coins(prize, floor))
		return "+" .. NumberFormat(coins) .. " monedas"
	elseif prize.kind == "boost" then
		if type(data.boosts) ~= "table" then
			data.boosts = {}
		end
		-- Se rellena hasta MAX_BOOST. Lo que ya quedaba (partidas con más tiempo guardado) nunca baja.
		local left = tonumber(data.boosts[prize.boost]) or 0
		data.boosts[prize.boost] = math.max(left, math.min(left + prize.seconds, LuckyBlock.MAX_BOOST))
		return prize.text
	elseif prize.kind == "nuts" then
		local tuercas = math.max(math.floor(prize.tuercas * Legacy.effects(data).tuercas), 1)
		data.tuercas += tuercas
		data.tickets += prize.tickets
		return string.format("+%d tuercas y +%d vale de cápsula", tuercas, prize.tickets)
	elseif prize.kind == "prism" then
		-- A la mochila sin ocupar sitio, como los tesoros: un premio nunca se pierde por ir llena.
		local value = LuckyBlock.prismValue(floor)
		local key = "Prisma de " .. Fields[floor].rocks[5].id .. "@" .. value
		local entry = data.backpack[key] or { normal = 0, shiny = 0, value = value }
		entry.normal += 1
		data.backpack[key] = entry
		return "Vale " .. NumberFormat(math.floor(value * Formulas.coinMultiplier(data) * Formulas.sellBonus(data))) .. " monedas al venderlo"
	elseif prize.kind == "skin" then
		local id = LuckyBlock.SKIN_OF_REGION[LuckyBlock.regionOf(floor)]
		s.owned[id] = true
		equip(player, data, id)
		return "¡Ya la llevas puesta! " .. prize.text
	elseif prize.kind == "drill" then
		s.owned.TaladroPrisma = true
		equip(player, data, "TaladroPrisma")
		return prize.text
	end
	return ""
end

-- Lo llama GameService.collect al romperse el bloque. Devuelve el premio.
function LuckyService.open(player, data, rock)
	if blocks[player] == rock then
		blocks[player] = nil
	end
	local floor = math.clamp(rock:GetAttribute("FieldId") or 1, 1, #Fields)
	local s = LuckyBlock.state(data)
	s.opened += 1
	local prize = LuckyBlock.pick(LuckyBlock.odds(data, floor), LuckyService.rng:NextNumber())
	s.found[prize.id] = (s.found[prize.id] or 0) + 1
	local text = give(player, data, prize, floor)
	reveal(player, {
		kind = "lucky", rarity = prize.rarity, title = "¡" .. prize.name .. "!", text = text,
		position = rock:GetAttribute("SpawnPos") or rock.Position, prize = prize.id,
	})
	if prize.rarity >= 5 then
		for _, other in Players:GetPlayers() do
			if other ~= player then
				GameService.notify(other, string.format("¡%s ha sacado %s en un Bloque de la Suerte! (%s)", player.DisplayName, prize.name, Plantas.name(floor)))
			end
		end
	end
	pcall(function()
		game:GetService("AnalyticsService"):LogCustomEvent(player, "bloque_suerte_" .. prize.id, 1)
	end)
	rock:Destroy()
	GameService.sync(player)
	return prize
end

------------------------------------------------------------------ TIEMPO DE LOS PREMIOS
-- Resta el tiempo jugado. Devuelve true si algún premio se ha acabado.
function LuckyService.tick(player, data, dt)
	local boosts = data.boosts
	if type(boosts) ~= "table" then
		return false
	end
	local ended = false
	for kind, left in boosts do
		if type(left) ~= "number" or left ~= left then
			boosts[kind] = nil
		elseif left > 0 then
			left -= dt
			if left <= 0 then
				boosts[kind] = nil
				ended = true
				local info = LuckyBlock.BOOSTS[kind]
				if info then
					GameService.notify(player, "Se acabó: " .. info.name)
				end
			else
				boosts[kind] = left
			end
		end
	end
	return ended
end

-- Al salir: un bloque sin romper se guarda para la próxima vez. Lo llama GameService antes de guardar.
function LuckyService.release(player)
	local block = blocks[player]
	blocks[player] = nil
	if block and block.Parent then
		local data = DataService.get(player)
		if data then
			local s = LuckyBlock.state(data)
			s.waiting = math.min(s.waiting + 1, 3)
		end
		block:Destroy()
	end
end

local elapsed = 0
local function step(dt)
	elapsed += dt
	if elapsed < 1 then
		return
	end
	local delta = elapsed
	elapsed = 0
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data and LuckyService.tick(player, data, delta) then
			GameService.sync(player)
		end
	end
end

function LuckyService.start(gameService)
	GameService = gameService
	folder = Instance.new("Folder")
	folder.Name = "BloquesSuerte"
	folder.Parent = workspace
	RunService.Heartbeat:Connect(step)
end

return LuckyService
