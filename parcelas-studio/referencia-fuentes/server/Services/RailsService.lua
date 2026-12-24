-- Viajes en vagoneta. El servidor decide si puedes ir, cuándo sales y cuándo llegas; la
-- posición sale de Config/Rails según el tiempo, igual en el servidor y en los clientes.
-- Durante el viaje el personaje va anclado con el atributo "OnRails": ni pica ni le atacan.
-- RailsController pinta la vagoneta con los atributos de cada carpeta de workspace.Viajes:
--   Rider (UserId), From, To, Start (workspace:GetServerTimeNow()).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Rails = require(ReplicatedStorage:WaitForChild("Shared").Config.Rails)
local CartService = require(script.Parent.CartService)
local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)
local MapRails = require(script.Parent.MapRails)

local BOARD_DISTANCE = 26 -- hay que estar en la estación para salir
local DELAY = 0.6         -- pausa antes de arrancar
local SEAT = CFrame.new(0, 4.7, 1.3) -- del raíl a la cadera del pasajero
local STEP = 0.1

local RailsService = {}
local rides = {} -- [Player] = { folder, ride, start, root, humanoid }
local open       -- remoto: abre el panel de destinos
local trips      -- carpeta de viajes en marcha

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and humanoid and humanoid.Health > 0 then
		return root, humanoid, character
	end
	return nil
end

local function finish(player, arrived)
	local trip = rides[player]
	if not trip then
		return
	end
	rides[player] = nil
	trip.folder:Destroy()
	if trip.shield then
		trip.shield:Destroy()
	end
	if trip.noTools then
		trip.noTools:Disconnect()
	end
	if trip.root.Parent then
		if arrived then -- al andén, mirando a la marquesina
			local at = Rails.at(Rails.stations[trip.to].s) * CFrame.new(Rails.SIDING + 5, 4.4, 4)
			trip.root.CFrame = at * CFrame.Angles(0, math.rad(-90), 0)
		end
		trip.root.Anchored = false
		trip.humanoid.Sit = false
		trip.character:SetAttribute("OnRails", nil)
		-- Como en la carretilla: al bajar, el taladro vuelve a la mano (si no, el jugador nuevo pica
		-- sin herramienta y no pasa nada).
		if arrived and trip.humanoid.Health > 0 and not trip.character:FindFirstChildOfClass("Tool") then
			local tool = player.Backpack:FindFirstChildOfClass("Tool")
			if tool then
				trip.humanoid:EquipTool(tool)
			end
		end
	end
end

-- Sale de la estación más cercana hacia la pedida. Devuelve false y el motivo si no puede.
local function depart(player, to)
	local data, root, humanoid, character = DataService.get(player), rootOf(player)
	local target = type(to) == "string" and Rails.stations[to]
	if not data or not root or not target or rides[player] or root.Anchored then
		return false
	end
	local from
	for _, station in ipairs(Rails.stations) do
		if (Rails.at(station.s).Position - root.Position).Magnitude < BOARD_DISTANCE then
			from = station
		end
	end
	if not from or from == target then
		return false
	end
	if (data.zones or 1) < target.zone then
		return false, "Esa estación se abre con la zona " .. target.zone
	end
	CartService.leave(character)
	humanoid:UnequipTools()
	local folder = Instance.new("Configuration")
	folder.Name = player.Name
	folder:SetAttribute("Rider", player.UserId)
	folder:SetAttribute("From", from.id)
	folder:SetAttribute("To", target.id)
	local start = workspace:GetServerTimeNow() + DELAY
	folder:SetAttribute("Start", start)
	local shield = Instance.new("ForceField") -- nadie le hace daño mientras viaja
	shield.Visible = false
	shield.Parent = character
	character:SetAttribute("OnRails", true)
	-- En la vagoneta no se pica: si saca el taladro, se le guarda.
	local noTools = character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			task.defer(function()
				humanoid:UnequipTools()
			end)
		end
	end)
	root.Anchored = true
	humanoid.Sit = true
	rides[player] = { folder = folder, ride = Rails.ride(from.id, target.id), start = start, root = root, humanoid = humanoid, character = character, shield = shield, noTools = noTools, to = target.id }
	folder.Parent = trips
	return true
end

local elapsed = 0
local function step(dt)
	elapsed += dt
	if elapsed < STEP then
		return
	end
	elapsed = 0
	local now = workspace:GetServerTimeNow()
	for player, trip in rides do
		if not trip.root.Parent or trip.humanoid.Health <= 0 then
			finish(player, false)
		elseif now > trip.start + trip.ride.time + 0.4 then
			finish(player, true)
		else
			-- Con pocos avisos basta: cada cliente lo mueve en su pantalla en cada fotograma.
			trip.root.CFrame = Rails.pose(trip.ride, now - trip.start) * SEAT
		end
	end
end

function RailsService.start()
	trips = Instance.new("Folder")
	trips.Name = "Viajes"
	trips.Parent = workspace
	local template = MapRails.cart(nil, CFrame.new())
	template.Name = "VagonetaDeViaje"
	template.Parent = ReplicatedStorage
	open = Instance.new("RemoteEvent")
	open.Name = "OpenRails"
	open.Parent = ReplicatedStorage:WaitForChild("Remotes") -- la carpeta la crea GameService.start
	local go = Instance.new("RemoteFunction")
	go.Name = "RideRails"
	go.Parent = open.Parent
	go.OnServerInvoke = function(player, to)
		local ok, message = depart(player, to)
		if message then
			GameService.notify(player, message)
		end
		return ok
	end
	for _, part in workspace.Map:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("Station") then
			part:FindFirstChildOfClass("ProximityPrompt").Triggered:Connect(function(player)
				local data = DataService.get(player)
				if data and not rides[player] then
					open:FireClient(player, part:GetAttribute("Station"), data.zones or 1)
				end
			end)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		finish(player, false)
	end)
	RunService.Heartbeat:Connect(step)
end

return RailsService
