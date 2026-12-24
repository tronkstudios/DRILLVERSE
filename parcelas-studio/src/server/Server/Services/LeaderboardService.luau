-- Tablones de la plaza: los 10 mejores en monedas ganadas, rocas rotas y enemigos
-- derrotados, de todos los servidores (OrderedDataStore). Sin guardado (en Studio),
-- muestran a los jugadores del servidor.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)

local REFRESH_SECONDS = 60
local ROWS = 10
local BOARDS = {
	Coins = { store = "TopMonedas_v1", value = function(data) return data.lifetimeEarned end },
	Rocks = { store = "TopRocas_v1", value = function(data) return data.rocksBroken end },
	Enemies = { store = "TopEnemigos_v1", value = function(data) return data.enemiesBeaten end },
}

local LeaderboardService = {}
local names = {} -- [userId] = nombre

local function nameOf(userId)
	if not names[userId] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		names[userId] = ok and name or "Jugador"
	end
	return names[userId]
end

local function show(face, entries)
	for i = 1, ROWS do
		local entry = entries[i]
		face.List["R" .. i].Text = entry and string.format("%d.  %s   %s", i, entry.name, NumberFormat(entry.value)) or i .. ".  ---"
	end
end

local function localEntries(board)
	local entries = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			table.insert(entries, { name = player.Name, value = board.value(data) })
		end
	end
	table.sort(entries, function(a, b)
		return a.value > b.value
	end)
	return entries
end

local function globalEntries(board)
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			board.ordered:SetAsync(tostring(player.UserId), math.floor(math.min(board.value(data), 2 ^ 53)))
		end
	end
	local entries = {}
	for _, item in board.ordered:GetSortedAsync(false, ROWS):GetCurrentPage() do
		table.insert(entries, { name = nameOf(tonumber(item.key)), value = item.value })
	end
	return entries
end

function LeaderboardService.start()
	for key, board in BOARDS do
		board.ordered = nil
		if not (game:GetService("RunService"):IsStudio() and game.PlaceId == 0) then
			local ok, ordered = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, board.store)
			board.ordered = ok and ordered or nil
		end
		local face = MapService.boards[key]
		if face then
			task.spawn(function()
				while true do
					task.wait(4)
					local success, entries = false, nil
					if board.ordered then
						success, entries = pcall(globalEntries, board)
					end
					show(face, success and entries or localEntries(board))
					task.wait(REFRESH_SECONDS)
				end
			end)
		end
	end
end

return LeaderboardService
