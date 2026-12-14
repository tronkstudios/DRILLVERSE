-- Mineros AFK: te siguen como mascotas y, cuando estás en un campo
-- desbloqueado, van solos a las rocas cercanas y las taladran.
-- Lo que rompen se convierte directamente en monedas.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local Miners = require(Shared.Config.Miners)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local GameService = require(script.Parent.GameService)

local SEARCH_RADIUS = 45
local ORES_PER_ROCK = 4 -- media de minerales por roca (3 a 5)
local FIELD_GROUND = 0.6 -- altura del suelo de los campos
local ROOT_HEIGHT = 3 -- altura del HumanoidRootPart sobre el suelo
-- Altura del centro de cada minero sobre el suelo, para que pisen y no floten.
local HEIGHTS = { Minibot = 1.1, Topo = 1.1, Dron = 5, Excavadora = 1, MechaDorado = 2.4 }

local MinerService = {}
local folder
local squads = {} -- [Player] = { { id, model, target, nextHit, offset } }

local function clearSquad(player)
	for _, miner in squads[player] or {} do
		miner.model:Destroy()
	end
	squads[player] = nil
end

local function rebuildSquad(player)
	clearSquad(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local squad = {}
	for _, def in Miners.list do
		for _ = 1, data.miners[def.id] or 0 do
			local model = Models.miner(def.id)
			local index = #squad
			-- Formación detrás del jugador: dos filas de tres.
			local offset = Vector3.new((index % 3 - 1) * 4, HEIGHTS[def.id] - ROOT_HEIGHT, 5 + math.floor(index / 3) * 4)
			model.Parent = folder
			table.insert(squad, { id = def.id, interval = def.interval, model = model, offset = offset, nextHit = 0, phase = math.random() * 6 })
		end
	end
	squads[player] = squad
end

local function findRock(fieldId, near, taken)
	local best, bestDist = nil, SEARCH_RADIUS
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:GetAttribute("FieldId") == fieldId and not taken[rock] then
			local dist = (rock.Position - near).Magnitude
			if dist < bestDist then
				best, bestDist = rock, dist
			end
		end
	end
	return best
end

local function step(dt)
	local now = os.clock()
	for player, squad in squads do
		local data = DataService.get(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not data or not root then
			continue
		end
		local fieldId = MapService.fieldAt(root.Position)
		local canMine = fieldId ~= nil and Formulas.fieldUnlocked(data, fieldId)
		local taken = {}
		for _, miner in squad do
			if miner.target and (not miner.target.Parent or not miner.target:HasTag("Rock")) then
				miner.target = nil
			end
			if canMine and not miner.target then
				miner.target = findRock(fieldId, root.Position, taken)
			end
			if not canMine then
				miner.target = nil
			end

			local goal
			local bob = math.abs(math.sin(now * 4 + miner.phase)) * 0.3
			if miner.target then
				taken[miner.target] = true
				local rockPos = miner.target.Position
				local side = (miner.model:GetPivot().Position - rockPos) * Vector3.new(1, 0, 1)
				side = side.Magnitude > 0.1 and side.Unit or Vector3.new(1, 0, 0)
				local standAt
				if miner.id == "Dron" then -- su broca mira hacia abajo: taladra desde arriba
					standAt = rockPos + side * 0.5 + Vector3.new(0, miner.target.Size.Y / 2 + 1.4 + bob, 0)
				else
					standAt = rockPos + side * (miner.target.Size.X / 2 + 1.8)
					standAt = Vector3.new(standAt.X, FIELD_GROUND + HEIGHTS[miner.id] + bob, standAt.Z)
				end
				goal = CFrame.lookAt(standAt, Vector3.new(rockPos.X, standAt.Y, rockPos.Z))
				-- Golpear cuando ya ha llegado.
				if (miner.model:GetPivot().Position - standAt).Magnitude < 3 and now >= miner.nextHit then
					miner.nextHit = now + miner.interval
					goal *= CFrame.new(0, 0, -0.6) -- pequeño "picotazo"
					local def = GameService.damageRock(miner.target, Formulas.minerPower(data, miner.id))
					if def then
						miner.target = nil
						data.rocksBroken += 1
						GameService.addCoins(player, data, def.value * ORES_PER_ROCK)
						GameService.sync(player)
					end
				end
			else
				local follow = root.CFrame * CFrame.new(miner.offset)
				goal = CFrame.lookAt(follow.Position + Vector3.new(0, bob, 0), follow.Position + root.CFrame.LookVector * 10 + Vector3.new(0, bob, 0))
			end
			local alpha = math.clamp(dt * 8, 0, 1)
			miner.model:PivotTo(miner.model:GetPivot():Lerp(goal, alpha))
		end
	end
end

function MinerService.start()
	folder = Instance.new("Folder")
	folder.Name = "Miners"
	folder.Parent = workspace
	GameService.MinersChanged:Connect(rebuildSquad)
	Players.PlayerRemoving:Connect(clearSquad)
	RunService.Heartbeat:Connect(step)
end

return MinerService
