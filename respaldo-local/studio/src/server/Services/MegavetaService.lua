-- Megaveta: roca gigante en la plaza que rompe todo el servidor a la vez. Números en Config/Enganche.
--   * Sale a horas fijas del reloj (cada EVERY segundos) con aviso: la cuenta atrás es real.
--   * Cada golpe vale 1, lleves el taladro que lleves; el aguante sube con cada participante.
--   * Cobra quien participa de verdad, según sus golpes. El último golpe no da nada especial.
--   * Estado público en los atributos de ReplicatedStorage.Megaveta (Estado, Proxima, Fin, HP, MaxHP).
-- La roca pasa por GameService.damageRock como las demás: aquí se envuelve esa función para que
-- sus golpes no usen la potencia ni caigan en la mochila.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enganche = require(Shared.Config.Enganche)
local Fields = require(Shared.Config.Fields)
local Legacy = require(Shared.Config.Legacy)
local World = require(Shared.Config.World)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local MissionService = require(script.Parent.MissionService)
local PremiosService = require(script.Parent.PremiosService)

local M = Enganche.MEGAVETA
local HIT_GAP = 0.12 -- s entre golpes que cuentan: las ondas y cadenas no suman de más
local RETURN_SECONDS = 90 -- lo que dura el botón de volver tras acabar

local MegavetaService = {}
local GameService, remotes
local public -- carpeta con el estado
local rock, hits, finished = nil, {}, nil
local joined = 0 -- participantes de verdad
local origins = {} -- [player] = CFrame desde donde vino

------------------------------------------------------------------ GOLPES
local function sync()
	public:SetAttribute("HP", rock and rock:GetAttribute("HP") or 0)
	public:SetAttribute("MaxHP", rock and rock:GetAttribute("MaxHP") or 0)
end

local function onHit(player)
	if not player then
		return
	end
	local now = os.clock()
	local entry = hits[player]
	if not entry then
		entry = { count = 0, last = 0 }
		hits[player] = entry
	end
	if now - entry.last < HIT_GAP then
		return
	end
	entry.last = now
	entry.count += 1
	if entry.count == M.MIN_HITS then -- ya participa de verdad: con uno más, la roca aguanta más
		joined += 1
		if joined > 1 then
			rock:SetAttribute("MaxHP", rock:GetAttribute("MaxHP") + M.HITS)
			rock:SetAttribute("HP", rock:GetAttribute("HP") + M.HITS)
		end
	end
	rock:SetAttribute("HP", math.max(rock:GetAttribute("HP") - 1, 0))
	MapService.updateRockLabel(rock)
	sync()
	if rock:GetAttribute("HP") <= 0 then
		finished(true)
	end
end

------------------------------------------------------------------ PREMIO
local function pay(player, count, completed)
	local data = DataService.get(player)
	if not data or not player.Parent then
		return
	end
	local share = Enganche.megaShare(count, completed)
	if share <= 0 then
		GameService.notify(player, "Pica un poco más la próxima Megaveta para llevarte premio")
		return
	end
	local zone = math.clamp(data.zones, 1, #Fields)
	local coins = GameService.addCoins(player, data, Fields[zone].requiredPower * M.COINS * share)
	local tuercas = math.max(math.floor((M.TUERCAS + M.TUERCAS_ZONE * zone) * share * Legacy.effects(data).tuercas), 1)
	data.tuercas += tuercas
	local text = "+" .. NumberFormat(coins) .. " monedas  +" .. tuercas .. " tuercas"
	if PremiosService.firstMega(data) then
		data.tickets += 1
		text ..= "  +1 vale"
	end
	PremiosService.reveal(player, completed and 4 or 2, completed and "¡Megaveta rota!" or "La Megaveta se ha ido", text)
	if completed then
		PremiosService.feed(player, data, "megaveta", 1)
	end
	GameService.sync(player)
	MissionService.sync(player)
	PremiosService.push(player)
end

finished = function(completed)
	local old, list = rock, hits
	rock, hits = nil, {}
	if not old then
		return
	end
	old:RemoveTag("Rock")
	if completed then
		remotes.RockBroken:FireAllClients(old.Position, M.ROCK.color)
	end
	old:Destroy()
	sync()
	public:SetAttribute("Estado", "espera")
	for player, entry in list do
		local ok, err = pcall(pay, player, entry.count, completed)
		if not ok then
			warn("[Megaveta] premio", err)
		end
	end
	task.delay(RETURN_SECONDS, function()
		if not rock then
			for player in origins do
				player:SetAttribute("MegavetaVolver", nil)
			end
			table.clear(origins)
		end
	end)
end

------------------------------------------------------------------ CICLO
function MegavetaService.spawn()
	if rock then
		return
	end
	hits, joined = {}, 0
	local new, place = MapService.spawnRock(Fields[1], M.POSITION, Workspace, {
		def = M.ROCK, scale = M.SCALE, temp = true,
		stats = function()
			return M.HITS, 0
		end,
	})
	new:SetAttribute("Megaveta", true)
	local label = new:FindFirstChild("Health")
	if label then
		label.MaxDistance = 120
		label.Size = UDim2.fromOffset(220, 34)
	end
	rock = new
	place()
	public:SetAttribute("Fin", os.time() + M.LIMIT)
	public:SetAttribute("Estado", "activa")
	sync()
	task.delay(M.LIMIT, function()
		if rock == new then
			finished(false)
		end
	end)
end

local function cycle()
	while true do
		local start = (os.time() // M.EVERY + 1) * M.EVERY
		public:SetAttribute("Proxima", start)
		task.wait(math.max(start - M.WARN - os.time(), 0))
		if not rock then
			public:SetAttribute("Estado", "aviso")
		end
		task.wait(math.max(start - os.time(), 0))
		local ok, err = pcall(MegavetaService.spawn)
		if not ok then
			warn("[Megaveta] no ha salido:", err)
			public:SetAttribute("Estado", "espera")
		end
		task.wait(1)
	end
end

------------------------------------------------------------------ IR Y VOLVER
local function canTravel(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	if humanoid.SeatPart or root.Anchored or character:GetAttribute("OnRails") or character:GetAttribute("Riding") or player:GetAttribute("CombatDisabled") then
		return nil, "Baja antes de lo que estés montando"
	end
	if player:GetAttribute("PvP") then
		return nil, "Quita el PvP para ir a la Megaveta"
	end
	return root
end

local function travel(player, root, goal)
	pcall(player.RequestStreamAroundAsync, player, goal.Position, 5)
	if root.Parent then
		root.AssemblyLinearVelocity = Vector3.zero
		root.Parent:PivotTo(goal)
	end
end

local moving = {}
local function onTravel(player, action)
	if moving[player] or (action ~= "Ir" and action ~= "Volver") then
		return false
	end
	local root, why = canTravel(player)
	if not root then
		if why then
			GameService.notify(player, why)
		end
		return false
	end
	local goal
	if action == "Ir" then
		if public:GetAttribute("Estado") == "espera" then
			return false
		end
		-- Alrededor de la roca, mirando hacia ella.
		local angle = math.random() * math.pi * 2
		local at = M.POSITION + Vector3.new(math.cos(angle) * 20, 4, math.sin(angle) * 20)
		goal = CFrame.lookAt(at, Vector3.new(M.POSITION.X, at.Y, M.POSITION.Z))
		if (root.Position - M.POSITION).Magnitude > 60 then
			origins[player] = root.Parent:GetPivot()
		end
	else
		goal = origins[player]
		origins[player] = nil
		if not goal then
			return false
		end
	end
	moving[player] = true
	travel(player, root, goal)
	moving[player] = nil
	player:SetAttribute("MegavetaVolver", origins[player] ~= nil or nil)
	return true
end
MegavetaService.travel = onTravel

------------------------------------------------------------------ ARRANQUE
function MegavetaService.start(game_)
	if not M.ENABLED or (World.PLACE_ID ~= 0 and game.PlaceId == World.PLACE_ID) then
		return -- en el mundo abierto no hay plaza
	end
	GameService = game_
	remotes = GameService.remotes
	public = Instance.new("Folder")
	public.Name = "Megaveta"
	public:SetAttribute("Estado", "espera")
	public.Parent = ReplicatedStorage
	local remote = Instance.new("RemoteFunction")
	remote.Name = "MegavetaIr"
	remote.OnServerInvoke = onTravel
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")

	local damageRock = GameService.damageRock
	GameService.damageRock = function(target, damage, player)
		if target:GetAttribute("Megaveta") then
			if target == rock then
				onHit(player)
			end
			return nil
		end
		return damageRock(target, damage, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		hits[player], origins[player], moving[player] = nil, nil, nil
	end)
	task.spawn(cycle)
end

return MegavetaService
