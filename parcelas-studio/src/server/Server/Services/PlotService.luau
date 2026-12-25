-- Minas privadas: reparte las ocho minas del valle, pone el nombre del dueño y mantiene sus rocas.
-- Las rocas llevan el atributo OwnerId: solo las pican su dueño y sus robots.
-- Modo parcelas: sin rocas. La mina se da al abrir la segunda parcela y ahí pican los robots que manda su dueño
-- (MinerService). Si las ocho están ocupadas, se da la primera que quede libre.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local RobotWork = require(Shared.RobotWork)
local PARCELAS = require(Shared.Config.Parcelas).ON

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)

-- Sitios de las rocas dentro de la parcela, en el orden en que se van llenando.
local SPOTS = {
	{ 0, 1 }, { -9, -7.5 }, { 9, -7.5 }, { -9, 9.5 }, { 9, 9.5 }, { -18, 1 }, { 18, 1 },
	{ -9, 1 }, { 9, 1 }, { 0, -7.5 }, { -18, 9.5 }, { 18, 9.5 }, { 0, 9.5 }, { -18, -7.5 },
}

local PlotService = {}
local owned = {} -- [Player] = { plot, folder, rocks = { [sitio] = roca } }

local function fill(player)
	local state, data = owned[player], DataService.get(player)
	if not state or not data or PARCELAS then
		return
	end
	local field = Fields[Formulas.mineTier(data)]
	for i = 1, math.min(Formulas.mineRocks(data), #SPOTS) do
		if not state.rocks[i] and not state.waiting[i] then
			local spot = state.plot.cf * CFrame.new(SPOTS[i][1], MapService.PLOT_FLOOR, SPOTS[i][2])
			local rock, place = MapService.spawnRock(field, spot.Position, state.folder, { stats = function(def)
				return Formulas.mineRock(data, def)
			end })
			rock:SetAttribute("OwnerId", player.UserId)
			rock:SetAttribute("Spot", i)
			state.rocks[i] = rock
			place()
		end
	end
end

-- Para las guías: una pieza invisible en la entrada, con el dueño apuntado.
local function guide(player, plot)
	local point = Instance.new("Part")
	point.Name = "PuntoGuia"
	point.Size = Vector3.new(1, 1, 1)
	point.Transparency = 1
	point.Anchored, point.CanCollide, point.CanQuery, point.CanTouch = true, false, false, false
	point.CFrame = plot.cf * CFrame.new(0, MapService.PLOT_FLOOR + 3, -20)
	point:SetAttribute("Punto", "minaPrivada")
	point:SetAttribute("Dueno", player.UserId)
	return point
end

-- Da una mina al jugador si le toca y queda alguna. Contesta true si se la acaba de dar.
function PlotService.assign(player): boolean
	if owned[player] then
		return false
	end
	if PARCELAS then
		local data = DataService.get(player)
		if not data or RobotWork.seats(data) == 0 then
			return false
		end
	end
	local taken = {}
	for _, state in owned do
		taken[state.plot.id] = true
	end
	for _, plot in MapService.plots do
		if not taken[plot.id] then
			local folder = Instance.new("Folder")
			folder.Name = "MineRocks"
			folder.Parent = plot.model
			owned[player] = { plot = plot, folder = folder, rocks = {}, waiting = {} }
			plot.model:SetAttribute("OwnerId", player.UserId)
			if plot.sign then
				Models.rewrite(plot.sign, "Mina de " .. player.DisplayName)
			end
			if PARCELAS then
				guide(player, plot).Parent = folder
			end
			fill(player)
			return true
		end
	end
	if not PARCELAS then
		warn("[PlotService] No quedan minas libres: pon el máximo de jugadores en " .. #MapService.plots)
	end
	return false
end

-- Dónde aparecer al viajar a tu mina: dentro de la entrada, mirando a tus robots. nil si no tienes.
function PlotService.arrival(player): CFrame?
	local state = owned[player]
	return state and state.plot.cf * CFrame.new(0, MapService.PLOT_FLOOR + 3, -17) * CFrame.Angles(0, math.pi, 0) or nil
end

function PlotService.release(player)
	local state = owned[player]
	if state then
		owned[player] = nil
		state.folder:Destroy()
		state.plot.model:SetAttribute("OwnerId", nil)
		if state.plot.sign then
			Models.rewrite(state.plot.sign, "MINA LIBRE")
		end
	end
end

-- Al subir de nivel cambian los minerales: se ponen rocas nuevas.
function PlotService.refresh(player)
	local state = owned[player]
	if state then
		for _, rock in state.rocks do
			rock:Destroy()
		end
		state.rocks = {}
		fill(player)
	end
end

-- Llamado por GameService al romperse una roca privada.
function PlotService.rockBroken(rock)
	for player, state in owned do
		local spot = rock:GetAttribute("Spot")
		if state.rocks[spot] == rock then
			state.rocks[spot] = nil
			state.waiting[spot] = true
			task.delay(Formulas.mineRespawn(DataService.get(player)), function()
				state.waiting[spot] = nil
				if owned[player] == state then
					fill(player)
				end
			end)
			break
		end
	end
	rock:Destroy()
end

function PlotService.get(player)
	return owned[player]
end

function PlotService.ownerOf(plotId)
	for player, state in owned do
		if state.plot.id == plotId then
			return player
		end
	end
	return nil
end

return PlotService
