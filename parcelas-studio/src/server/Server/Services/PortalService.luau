-- Viajes entre el juego principal y el mundo abierto (dos places de la misma experiencia).
-- Mismo DataStore en los dos: antes de viajar se guarda y se marca al jugador para que
-- nadie vuelva a guardar encima; el place de llegada espera a leer ese guardado.
--   PortalService.start()
--   PortalService.addPortal(parte, "world" | "main")   -- la parte lleva el ProximityPrompt
--   PortalService.buildMainGate()                       -- (juego principal) busca la puerta del mapa
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local World = require(Shared.Config.World)

local DataService = require(script.Parent.DataService)

local PortalService = {}
local remotes = {}
local portals = {} -- [parte] = destino
local busy = {}    -- [Player] = true mientras viaja

local DESTINATIONS = {
	world = { name = "Mundo abierto", text = "Enemigos por todas partes, PvP si lo activas, mechas que vuelan y vetas que valen x1,5. Tus monedas y tus robots vienen contigo." },
	main = { name = "Valle de las minas", text = "Vuelves a la plaza con todo lo que has conseguido." },
}

local function notify(player, text)
	local base = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = base and base:FindFirstChild("Notify")
	if remote then
		remote:FireClient(player, text)
	end
end

local function placeIdFor(destination)
	return destination == "world" and World.PLACE_ID or World.MAIN_PLACE_ID
end

local function nearPortal(player, destination)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	for part, dest in portals do
		if dest == destination and part.Parent and (part.Position - root.Position).Magnitude < 40 then
			return true
		end
	end
	return false
end

local function go(player, destination)
	if busy[player] or type(destination) ~= "string" or not DESTINATIONS[destination] then
		return
	end
	if not nearPortal(player, destination) then
		return
	end
	local placeId = placeIdFor(destination)
	if RunService:IsStudio() then
		notify(player, "🚧 En Studio no se puede viajar entre places: prueba en el juego publicado")
		remotes.Result:FireClient(player, false)
		return
	end
	if placeId == 0 or placeId == game.PlaceId then
		notify(player, "🚧 Falta poner el id del place en Config/World.lua")
		remotes.Result:FireClient(player, false)
		return
	end
	busy[player] = true
	remotes.Result:FireClient(player, true, DESTINATIONS[destination].name)
	local saveId = DataService.prepareTeleport(player)
	if not saveId then
		busy[player] = nil
		notify(player, "⚠️ No se pudo guardar: inténtalo otra vez")
		remotes.Result:FireClient(player, false)
		return
	end
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ saveId = saveId, from = game.PlaceId, destination = destination })
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(placeId, { player }, options)
	end)
	if not ok then
		warn("[PortalService] viaje fallido:", err)
		busy[player] = nil
		DataService.cancelTeleport(player)
		notify(player, "⚠️ No se pudo viajar ahora mismo")
		remotes.Result:FireClient(player, false)
	end
end

function PortalService.addPortal(part, destination)
	portals[part] = destination
	local info = DESTINATIONS[destination]
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Viajar"
	prompt.ObjectText = info.name
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 22
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		if not busy[player] then
			remotes.Offer:FireClient(player, destination, info.name, info.text)
		end
	end)
	-- Al cruzar el portal también se ofrece el viaje.
	local last = {}
	part.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player and not busy[player] and (not last[player] or os.clock() - last[player] > 4) then
			last[player] = os.clock()
			remotes.Offer:FireClient(player, destination, info.name, info.text)
		end
	end)
end

-- Juego principal: la puerta "MUNDO ABIERTO" la construye el mapa (WorldGate); aquí se
-- busca su portal y se le pone el viaje.
function PortalService.buildMainGate()
	local map = workspace:FindFirstChild("Map")
	for _, d in map and map:GetDescendants() or {} do
		if d:IsA("BasePart") and d.Name == "WorldPortal" then
			PortalService.addPortal(d, d:GetAttribute("Destination") or "world")
		end
	end
end

function PortalService.start()
	local folder = Instance.new("Folder")
	folder.Name = "PortalRemotes"
	for _, name in { "Offer", "Go", "Result" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	folder.Parent = ReplicatedStorage
	remotes.Go.OnServerEvent:Connect(go)
	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		warn("[PortalService] TeleportInitFailed", player, result, message)
		if busy[player] then
			busy[player] = nil
			DataService.cancelTeleport(player)
			notify(player, "⚠️ El viaje ha fallado. Vuelve a intentarlo")
			remotes.Result:FireClient(player, false)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
	-- El mundo abierto es de combate: con el combate en pausa su puerta espera sin botón.
	if not World.IS_WORLD and require(Shared.Config.Combate).ON then
		PortalService.buildMainGate()
	end
end

return PortalService
