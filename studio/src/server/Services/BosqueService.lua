-- Bosque Pedrusco en marcha (región 1; lo construye BosqueBuilder en modo edición).
--   * Las minas 1 y 2 son cuevas de la región: se entra andando, sin viaje. La 2 tiene barrera y un
--     aviso que dice qué falta hasta que la abres.
--   * Boca de las minas 3 y 4 (etiqueta BocaMina, atributo Mina = n): su aviso «Entrar», o pisar el
--     túnel, lleva dentro de la mina n, que hoy es la zona n de siempre (TravelService, con las
--     mismas reglas: abierta, a pie y un viaje cada pocos segundos). Si está cerrada, el aviso
--     dice qué falta.
--   * Salida de cada mina (pieza «Salida», atributo Mina = n): vuelve a la boca de esa mina.
--   * Puerta de la Caja Fuerte del campamento: CajaFuerteService.bindDoor(pieza, 1).
-- El servidor decide todo; el cliente (BosqueController) solo pinta el candado.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)

local BosqueService = {}
BosqueService.GAP = 3 -- segundos entre avisos o viajes por pisar el túnel

local GameService, DataService, MapService, TravelService
local lastTouch: { [Player]: number } = {}
local lastExit: { [Player]: number } = {}

-- Qué le falta para abrir la mina n (texto corto para un niño).
function BosqueService.lockText(data, id: number): string?
	local field = Fields[id]
	if not field or Formulas.fieldUnlocked(data, id) then
		return nil
	end
	local parts = {}
	if (data.zones or 1) < id - 1 then
		return string.format("Mina %d cerrada: antes abre la mina %d", id, id - 1)
	end
	if Formulas.basePower(data) < field.requiredPower then
		table.insert(parts, string.format("potencia %d", field.requiredPower))
	end
	if not Formulas.missionsDone(data, id - 1) then
		table.insert(parts, string.format("los encargos de la mina %d", id - 1))
	end
	if #parts == 0 then
		return string.format("Mina %d cerrada", id)
	end
	return string.format("Mina %d cerrada: te falta %s", id, table.concat(parts, " y "))
end

local function enter(player: Player, id: number, quiet: boolean?)
	local data = DataService.get(player)
	if not data or not Fields[id] then
		return
	end
	local locked = BosqueService.lockText(data, id)
	if locked then
		GameService.notify(player, locked)
		return
	end
	local mouth = MapService.mouths[id]
	if mouth and mouth:GetAttribute("Cueva") then
		return -- abierta y con cueva: se entra andando
	end
	local ok, text = TravelService.request(player, "Mine", id)
	if text and not (quiet and not ok) then
		GameService.notify(player, text)
	end
end

local function leave(player: Player, mouth: BasePart)
	local now = os.clock()
	if now - (lastExit[player] or -math.huge) < 1.5 then
		return
	end
	lastExit[player] = now
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or root.Anchored then
		return
	end
	local goal = mouth:GetAttribute("Salida")
	if typeof(goal) ~= "CFrame" then
		return
	end
	pcall(player.RequestStreamAroundAsync, player, goal.Position, 5)
	if root.Parent then
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(goal)
	end
end

function BosqueService.start(gameService, dataService, mapService, travelService, cajaFuerteService)
	GameService, DataService, MapService, TravelService = gameService, dataService, mapService, travelService
	local bosque = MapService.bosque
	if not bosque then
		return false
	end
	-- La parcela antigua de la zona 1 está cerrada: su puerta trae a la Pradera de verdad.
	for _, pad in CollectionService:GetTagged("PasoPradera") do
		pad.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				leave(player, pad)
			end
		end)
	end
	local mouths = {}
	for _, d in bosque:GetDescendants() do
		if d:IsA("BasePart") then
			local id = d:GetAttribute("Mina")
			if d.Name == "Boca" and id then
				mouths[id] = d
				local prompt = d:FindFirstChildOfClass("ProximityPrompt")
				if prompt then
					prompt.Triggered:Connect(function(player)
						enter(player, id)
					end)
				end
			elseif d.Name == "Entrada" and id then
				d.Touched:Connect(function(hit)
					local player = Players:GetPlayerFromCharacter(hit.Parent)
					local now = os.clock()
					if player and now - (lastTouch[player] or -math.huge) >= BosqueService.GAP then
						lastTouch[player] = now
						enter(player, id, true)
					end
				end)
			elseif d:GetAttribute("CajaFuerte") and cajaFuerteService then
				cajaFuerteService.bindDoor(d, d:GetAttribute("CajaFuerte"))
			end
		end
	end
	for _, d in bosque:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Salida" then
			local mouth = mouths[d:GetAttribute("Mina")]
			local prompt = d:FindFirstChildOfClass("ProximityPrompt")
			if mouth and prompt then
				prompt.Triggered:Connect(function(player)
					leave(player, mouth)
				end)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastTouch[player], lastExit[player] = nil, nil
	end)
	return true
end

return BosqueService
