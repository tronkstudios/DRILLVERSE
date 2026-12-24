-- Los mapas de la región 1 en marcha (los construye BosqueBuilder en modo edición; Config/Mapas).
--   * Puertas de viaje (etiqueta PuertaViaje, atributo Zona = id del mapa): su aviso «Viajar» lleva a
--     ese mapa con TravelService. Si está cerrado, dice qué falta.
--   * Cada jugador carga solo el relieve de su mapa (modelos con la etiqueta RelieveMapa, que son
--     PersistentPerPlayer): keepLoaded lo cambia al viajar.
--   * Puerta de la parcela antigua de cada zona (etiqueta PasoPradera): lleva a la zona de verdad.
--   * Puerta de la Caja Fuerte del campamento: CajaFuerteService.bindDoor(pieza, 1).
-- El servidor decide todo; el cliente (BosqueController) solo pinta el candado y el cartel de viaje.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Mapas = require(Shared.Config.Mapas)
local Formulas = require(Shared.Formulas)
local Parcelas = require(Shared.Config.Parcelas)

local BosqueService = {}
BosqueService.GAP = 3 -- segundos entre viajes por pisar una puerta

local GameService, DataService, TravelService
local lastTouch: { [Player]: number } = {}
local loaded: { [Player]: any } = {} -- id del mapa que tiene cargado cada jugador

-- Qué le falta para entrar en la zona (texto corto para un niño), o nil si está abierta.
function BosqueService.lockText(data, id: any): string?
	if id == "salvaje" then
		local need = Mapas.SALVAJE.minZone
		return if (data.zones or 1) < need then string.format("Antes abre %s", Fields[need].name) else nil
	end
	local field = Fields[id]
	if not field or Formulas.fieldUnlocked(data, id) then
		return nil
	end
	if (data.zones or 1) < id - 1 then
		return string.format("Antes abre %s", Fields[id - 1].name)
	end
	if Parcelas.ON then -- en modo parcelas solo cuenta la potencia
		return Parcelas.lockText(field.requiredPower)
	end
	local parts = {}
	if Formulas.basePower(data) < field.requiredPower then
		table.insert(parts, string.format("potencia %d", field.requiredPower))
	end
	if not Formulas.missionsDone(data, id - 1) then
		table.insert(parts, string.format("los encargos de %s", Fields[id - 1].name))
	end
	if #parts == 0 then
		return field.name .. " está cerrada"
	end
	return "Te falta: " .. table.concat(parts, " y ")
end

-- Deja cargado para ese jugador el relieve del mapa id y suelta el de los demás. Al viajar se llama
-- dos veces: antes, para añadir el nuevo (keep = true), y al llegar, para soltar el viejo.
function BosqueService.keepLoaded(player: Player, id: any, keep: boolean?)
	if loaded[player] == id then
		return
	end
	for _, model in CollectionService:GetTagged("RelieveMapa") do
		if model:GetAttribute("Mapa") == id then
			model:AddPersistentPlayer(player)
		elseif not keep then
			model:RemovePersistentPlayer(player)
		end
	end
	if not keep then
		loaded[player] = id
	end
end

local function travel(player: Player, id: any)
	local data = DataService.get(player)
	if not data then
		return
	end
	local locked = BosqueService.lockText(data, id)
	if locked then
		GameService.notify(player, locked)
		return
	end
	local ok, text
	if id == "hub" then
		ok, text = TravelService.request(player, "Hub")
	elseif id == "salvaje" then
		ok, text = TravelService.request(player, "Salvaje")
	else
		ok, text = TravelService.request(player, "Mine", id)
	end
	if not ok and text then
		GameService.notify(player, text)
	end
end

function BosqueService.start(gameService, dataService, mapService, travelService, cajaFuerteService)
	GameService, DataService, TravelService = gameService, dataService, travelService
	local bosque = mapService.bosque
	-- Modo parcelas: la Caja Fuerte está en la plaza y se ponen las farolas del camino a las parcelas.
	local plaza = Parcelas.ON and workspace.Map:FindFirstChild("Plaza")
	if plaza then
		for _, d in cajaFuerteService and plaza:GetDescendants() or {} do
			if d:IsA("BasePart") and d:GetAttribute("CajaFuerte") then
				cajaFuerteService.bindDoor(d, d:GetAttribute("CajaFuerte"))
			end
		end
		local okPath, problem = pcall(require(script.Parent.MapSenderos).build) -- farolas y el poste con las flechas
		if not okPath then
			warn("[BosqueService] senderos:", problem)
		end
	end
	if not bosque then
		return false
	end
	for _, pad in CollectionService:GetTagged("PuertaViaje") do
		local prompt = pad:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.Triggered:Connect(function(player)
				travel(player, pad:GetAttribute("Zona"))
			end)
		end
	end
	-- Los pasos de las parcelas antiguas a los mapas de región no valen en modo parcelas: la parcela
	-- es la zona (el horneado de Parcelas los quita; esto es por si queda alguno).
	for _, pad in if Parcelas.ON then {} else CollectionService:GetTagged("PasoPradera") do
		pad.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			local now = os.clock()
			if player and now - (lastTouch[player] or -math.huge) >= BosqueService.GAP then
				lastTouch[player] = now
				travel(player, pad:GetAttribute("Zona"))
			end
		end)
	end
	if cajaFuerteService then
		for _, d in bosque:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("CajaFuerte") then
				cajaFuerteService.bindDoor(d, d:GetAttribute("CajaFuerte"))
			end
		end
	end
	local function join(player)
		BosqueService.keepLoaded(player, "hub")
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastTouch[player], loaded[player] = nil, nil
	end)
	-- Por si cambia de mapa sin viajar (al morir o al rescatarlo se vuelve al campamento).
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local map = root and not player:GetAttribute("Viajando") and Mapas.at(root.Position)
				if map then
					BosqueService.keepLoaded(player, map.id)
				end
			end
		end
	end)
	return true
end

return BosqueService
