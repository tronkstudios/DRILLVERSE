-- PlotService del mundo abierto: aquí no hay minas privadas. Cada jugador tiene una
-- "mina" vacía muy por debajo del mapa para que MinerService funcione igual: los robots
-- que no te acompañan se quedan ahí (no se ven) y los que te acompañan van contigo.
local PlotService = {}
local owned = {} -- [Player] = { plot, folder, rocks, waiting }

local folder = Instance.new("Folder")
folder.Name = "MinasOcultas"

function PlotService.assign(player)
	if owned[player] then
		return
	end
	if not folder.Parent then
		folder.Parent = workspace
	end
	local mine = Instance.new("Folder")
	mine.Name = tostring(player.UserId)
	mine.Parent = folder
	owned[player] = {
		plot = { id = 0, cf = CFrame.new(0, -400, 0), model = mine },
		folder = mine,
		rocks = {},
		waiting = {},
	}
end

function PlotService.release(player)
	local state = owned[player]
	if state then
		state.folder:Destroy()
		owned[player] = nil
	end
end

function PlotService.refresh(_player) end

function PlotService.rockBroken(_rock) end

function PlotService.get(player)
	return owned[player]
end

function PlotService.ownerOf(_plotId)
	return nil
end

return PlotService
