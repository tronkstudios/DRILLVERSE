-- Minas privadas: reparte las parcelas, pone el nombre del dueño y mantiene sus rocas.
-- Las rocas llevan el atributo OwnerId: solo las pican su dueño y sus robots.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)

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
	if not state or not data then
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

function PlotService.assign(player)
	-- Modo parcelas: no hay mina privada (las del valle antiguo siguen en el mapa). Sin esto los
	-- robots se iban a picar allí, lejos del jugador, en vez de a su parcela.
	if owned[player] or require(game:GetService("ReplicatedStorage").Shared.Config.Parcelas).ON then
		return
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
			Models.rewrite(plot.sign, "Mina de " .. player.DisplayName)
			fill(player)
			return
		end
	end
	warn("[PlotService] No quedan minas libres: pon el máximo de jugadores en " .. #MapService.plots)
end

function PlotService.release(player)
	local state = owned[player]
	if state then
		owned[player] = nil
		state.folder:Destroy()
		state.plot.model:SetAttribute("OwnerId", nil)
		Models.rewrite(state.plot.sign, "MINA LIBRE")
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
