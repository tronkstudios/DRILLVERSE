-- Premios sorpresa y momentos de revelación (tabla en Config/Veins). Todo se decide aquí; el
-- cliente solo enseña lo que ya se ha dado (remoto "Reveal" -> RevealController).
--   * Vetas misteriosas: rocas con cristales cian. Las rompas tú o tu robot, el premio es tuyo.
--   * Veta escondida: si llevas muchas rocas sin ninguna, la siguiente la trae.
--   * Descubrimientos: la primera vez que consigues cada mineral, los raros del álbum y los brillantes.
-- data.veins = { opened, sinceR, sinceL, dry, seen = { [mineral] = true } } (se crea al usarlo).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Veins = require(Shared.Config.Veins)
local Legacy = require(Shared.Config.Legacy)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)

local VeinService = {}
local GameService -- se enlaza en start para no requerirse en círculo
local remote
local rng = Random.new()

local function stateOf(data)
	local state = data.veins
	if type(state) ~= "table" then
		state = { opened = 0, sinceR = 0, sinceL = 0, dry = 0, seen = {} }
		data.veins = state
		-- Partidas con camino hecho: lo que ya han picado no sale como descubrimiento.
		if data.zones > 1 or (data.rocksBroken or 0) > 60 then
			for id = 1, math.min(data.zones, #Fields) do
				for _, rock in Fields[id].rocks do
					state.seen[rock.id] = true
				end
			end
		end
	end
	return state
end
VeinService.stateOf = stateOf

local function reveal(player, info)
	if remote then
		remote:FireClient(player, info)
	end
end

------------------------------------------------------------------ VETAS
-- Cristales cian pegados a la roca y un "?" encima. Nada flota por encima de ella: el desgaste
-- (RockWear) corta las piezas por altura.
function VeinService.dress(rock)
	rock:SetAttribute("Vein", true)
	local radius, height = rock:GetAttribute("Radius"), rock:GetAttribute("Height")
	local base = CFrame.new(rock:GetAttribute("SpawnPos"))
	local model = Instance.new("Model")
	model.Name = "Veta"
	for i = 0, 5 do
		local size = i % 2 == 0 and 1.3 or 0.9
		local turn = CFrame.Angles(0, math.rad(i * 60 + 15), 0)
		local at = base * turn * CFrame.new(0, height * (0.2 + (i % 3) * 0.2), radius * 0.85) * CFrame.Angles(math.rad(35), 0, math.rad(45))
		Models.box(model, size, size, size, at, Veins.COLOR, { Material = Enum.Material.Neon, CastShadow = false })
	end
	model.Parent = rock
	local shine = Instance.new("ParticleEmitter")
	shine.Color = ColorSequence.new(Veins.COLOR, Color3.new(1, 1, 1))
	shine.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 0) })
	shine.Lifetime = NumberRange.new(0.8, 1.4)
	shine.Rate = 8
	shine.Speed = NumberRange.new(2, 5)
	shine.SpreadAngle = Vector2.new(70, 70)
	shine.LightEmission = 0.8
	shine.Parent = rock
	local sign = Instance.new("BillboardGui")
	sign.Name = "VetaSigno"
	sign.Size = UDim2.fromScale(3.4, 3.4)
	sign.StudsOffset = Vector3.new(0, height - rock.Size.Y / 2 + 4.4, 0)
	sign.MaxDistance = 150
	local mark = Instance.new("TextLabel")
	mark.Size = UDim2.fromScale(1, 1)
	mark.BackgroundTransparency = 1
	mark.Font = Enum.Font.FredokaOne
	mark.TextScaled = true
	mark.Text = "?"
	mark.TextColor3 = Veins.COLOR
	mark.TextStrokeColor3 = Color3.fromRGB(10, 16, 26)
	mark.TextStrokeTransparency = 0
	mark.Parent = sign
	sign.Parent = rock
end

local function maybeDress(rock)
	if Veins.ENABLED and not rock:GetAttribute("Vein") and not rock:GetAttribute("OwnerId") and not rock:GetAttribute("Temp") and rng:NextNumber() < Veins.CHANCE then
		VeinService.dress(rock)
	end
end

-- Tira y da el premio. hidden = la veta no se veía (por eso se avisa de otra forma).
function VeinService.open(player, data, fieldId, hidden)
	local state = stateOf(data)
	local prize = Veins.roll(rng, state)
	state.opened += 1
	state.dry = 0
	local lines = {}
	local coins = GameService.addCoins(player, data, Fields[fieldId].requiredPower * prize.coins)
	table.insert(lines, "+" .. NumberFormat(coins) .. " monedas")
	if prize.tuercas then
		local tuercas = math.floor(prize.tuercas * Legacy.effects(data).tuercas)
		data.tuercas += tuercas
		table.insert(lines, "+" .. tuercas .. " tuercas")
	end
	if prize.tickets then
		data.tickets += prize.tickets
		table.insert(lines, "+" .. prize.tickets .. " vale de cápsula")
	end
	reveal(player, { kind = "vein", rarity = prize.rarity, title = hidden and "¡Veta escondida!" or "¡Veta misteriosa!", text = table.concat(lines, "   ") })
	return prize
end

-- Lo llama GameService.damageRock al romperse una roca, la rompa el jugador o su robot.
function VeinService.rockBroken(player, rock)
	if not player or not rock:GetAttribute("Vein") then
		return
	end
	local data = DataService.get(player)
	if data then
		rock:SetAttribute("Vein", nil) -- una veta, un premio
		VeinService.open(player, data, rock:GetAttribute("FieldId"))
	end
end

-- Lo llama GameService.collect: rocas que rompe el propio jugador (no las de su mina).
-- wasVein = esa roca ya ha dado su premio.
function VeinService.collected(player, data, rock, wasVein)
	if not Veins.ENABLED or rock:GetAttribute("OwnerId") or wasVein then
		return
	end
	local state = stateOf(data)
	state.dry += 1
	local limit = state.opened == 0 and Veins.FIRST_AT or Veins.DRY_LIMIT
	if state.dry >= limit then
		VeinService.open(player, data, rock:GetAttribute("FieldId"), true)
	end
end

------------------------------------------------------------------ DESCUBRIMIENTOS
-- Minerales que acaban de entrar en la mochila. album = es un raro nuevo del álbum.
function VeinService.discovered(player, data, rock, def, album, shinies)
	local state = stateOf(data)
	local rarity = 1
	for i, other in Fields[rock:GetAttribute("FieldId")].rocks do
		if other.id == def.id then
			rarity = i
		end
	end
	local new = not state.seen[def.id]
	state.seen[def.id] = true
	if album then
		reveal(player, { kind = "ore", rarity = 5, ore = def.id, color = def.color, title = "¡" .. def.id .. " al álbum!", text = "+5 % de monedas para siempre" })
	elseif new then
		reveal(player, { kind = "ore", rarity = rarity, ore = def.id, color = def.color, title = "¡Nuevo: " .. def.id .. "!", text = "Mineral descubierto" })
	end
	if shinies > 0 then
		reveal(player, { kind = "shiny", rarity = math.max(rarity, 3), ore = def.id, color = def.color, title = "¡" .. def.id .. " brillante!", text = "Vale x5 al venderlo" })
	end
end

------------------------------------------------------------------ ARRANQUE
function VeinService.start(game_)
	GameService = game_
	remote = Instance.new("RemoteEvent")
	remote.Name = "Reveal"
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	-- Después de que la mecánica de la zona vista la roca nueva.
	local dressZone = MapService.onRespawn
	MapService.onRespawn = function(field, rock)
		if dressZone then
			dressZone(field, rock)
		end
		maybeDress(rock)
	end
	for _, model in MapService.fields do
		local rocks = model:FindFirstChild("Rocks")
		for _, rock in rocks and rocks:GetChildren() or {} do
			if rock:HasTag("Rock") then
				maybeDress(rock)
			end
		end
	end
end

return VeinService
