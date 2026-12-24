-- Renacer (fórmulas en Config/Rebirth). El servidor comprueba, reinicia y guarda; el cliente
-- (RenacerController) solo enseña la pantalla de «ahora / después» y pide.
--   * Renacer: al terminar cada región (plantas 4, 8 y 12; Config/Rebirth.GOALS). Reinicia monedas, taladro
--     y sus mejoras, plantas abiertas, encargos y mochila. Conserva la Caja Fuerte (PLAN §9; se
--     puede cambiar en Config/CajaFuerte.KEEP_ON_REBIRTH), robots, mina, nivel, Robodéx, vales, tuercas, álbum, tesoros, premios del Bloque de la Suerte, la Estirpe,
--     pases y compras. Da +50 % al vender, puntos del Taller y «Ya conoces la planta».
--   * Mejorar: gasta 1 punto en una mejora del Taller del Renacer.
-- La comprobación y el reinicio van seguidos, sin ceder el turno, y se guarda en el acto
-- (nota de la bóveda «Rebirth and Prestige System End to End»).
-- Remotos: Remotes.Renacer (RemoteFunction: "Info", "Renacer", "Mejorar") y Remotes.Renacido
-- (RemoteEvent a todos: quién ha renacido, para el efecto).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rebirth = require(Shared.Config.Rebirth)
local CajaFuerte = require(Shared.Config.CajaFuerte)

local DataService = require(script.Parent.DataService)

local RebirthService = {}
local GameService, MissionService, PlotService, MapService
local announce
local busy = setmetatable({}, { __mode = "k" })

-- Deja la partida lista para la vida siguiente. Función sin Roblox: se prueba sola.
function RebirthService.reset(data)
	local r = Rebirth.state(data)
	local n = r.count + 1
	r.best = math.max(r.best, Rebirth.deepest(data))
	r.count = n
	r.points += Rebirth.pointsFor(n)
	r.at = os.time()
	data.coins = 0
	data.runEarned = 0
	data.drill = 1
	data.upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0, Botas = 0 }
	data.backpack = {}
	data.backpackCount = 0
	data.zones = 1
	data.missions = {}
	data.boardLevels = {}
	-- La misión sin fin de Chispa apunta a una zona: se empieza otra, sin perder las hechas.
	data.chispa = { done = type(data.chispa) == "table" and tonumber(data.chispa.done) or 0 }
	if not CajaFuerte.KEEP_ON_REBIRTH then
		local v = CajaFuerte.state(data)
		v.ores, v.count = {}, 0
	end
	return n
end

function RebirthService.info(data)
	local r = Rebirth.state(data)
	local info = Rebirth.preview(data)
	info.count, info.pointsLeft, info.best = r.count, r.points, r.best
	info.perks = {}
	for _, perk in Rebirth.PERKS do
		info.perks[perk.id] = Rebirth.perkLevel(data, perk.id)
	end
	return info
end

local function moveHome(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local home = MapService and MapService.spawnCFrame
	if root and home then
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(home)
	end
end

local actions = {}

function actions.Info(player, data)
	return true, RebirthService.info(data)
end

function actions.Renacer(player, data)
	if busy[player] then
		return false, "Espera un momento"
	end
	local ok, goal, done = Rebirth.ready(data)
	if not ok then
		return false, string.format("Termina %d plantas para renacer (llevas %d)", goal, done)
	end
	if player:GetAttribute("CombatDisabled") or player:GetAttribute("EnCombate") then
		return false, "Termina el combate antes de renacer"
	end
	-- Desde aquí hasta el guardado no se cede el turno: no hay forma de renacer dos veces.
	local n = RebirthService.reset(data)
	busy[player] = true
	if GameService.giveDrill then
		GameService.giveDrill(player)
	end
	if PlotService and PlotService.refresh then
		PlotService.refresh(player) -- los robots pican ya los minerales de la planta 1
	end
	if GameService.MinersChangedFire then
		GameService.MinersChangedFire(player)
	end
	moveHome(player)
	if announce then
		announce:FireAllClients(player, n)
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			GameService.notify(other, string.format("¡%s ha renacido! (Renacido x%d)", player.DisplayName, n))
		end
	end
	pcall(function()
		game:GetService("AnalyticsService"):LogCustomEvent(player, "renacer", n)
	end)
	task.spawn(function()
		DataService.save(player)
		busy[player] = nil
	end)
	return true, RebirthService.info(data), string.format("¡Has renacido! Ahora vendes x%s", tostring(Rebirth.sellBonus(data)))
end

function actions.Mejorar(player, data, id)
	local perk = type(id) == "string" and Rebirth.perkById[id]
	if not perk then
		return false
	end
	local r = Rebirth.state(data)
	local level = Rebirth.perkLevel(data, id)
	if level >= perk.max then
		return false, "Esa mejora ya está al máximo"
	end
	if r.points < 1 then
		return false, "Te faltan puntos de renacer"
	end
	r.points -= 1
	r.perks[id] = level + 1
	return true, RebirthService.info(data), perk.name .. " nivel " .. (level + 1)
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = type(action) == "string" and actions[action]
	if not data or not handler then
		return false
	end
	if not Rebirth.ENABLED and action ~= "Info" then
		return false -- renacer apagado (Config/Rebirth.ENABLED): sin avisos, no hay botón que lo pida
	end
	local ok, success, info, message = pcall(handler, player, data, arg)
	if not ok then
		warn("[RebirthService]", success)
		return false
	end
	if type(info) == "string" then -- (false, texto)
		message, info = info, nil
	end
	if message then
		GameService.notify(player, message)
	end
	if action ~= "Info" then
		GameService.syncNow(player)
		if MissionService and MissionService.sync then
			MissionService.sync(player)
		end
	end
	return success, info
end
RebirthService.request = onRequest

function RebirthService.start(gameService, missionService, plotService, mapService)
	GameService, MissionService, PlotService, MapService = gameService, missionService, plotService, mapService
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Renacer"
	remote.OnServerInvoke = onRequest
	remote.Parent = folder
	announce = Instance.new("RemoteEvent")
	announce.Name = "Renacido"
	announce.Parent = folder
end

return RebirthService
