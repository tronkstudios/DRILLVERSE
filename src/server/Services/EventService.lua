-- Eventos de servidor y jefes de evento (Config/Events.lua).
-- APAGADOS PARA EL LANZAMIENTO: con Events.ENABLED = false este servicio no hace nada,
-- salvo en Studio si Events.TEST_IN_STUDIO = true.
--
-- Eventos: lluvia de meteoritos, fiebre del oro, hora brillante y chaparrón de tuercas.
-- Jefes: salen en la plaza y se taladran entre todos; el premio va según el daño.
-- El jefe es una pieza con la etiqueta "Rock" y el atributo BossId: el taladro del
-- cliente lo apunta como una roca y GameService le pasa los golpes (GameService.bossHit).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Events = require(Shared.Config.Events)
local Fields = require(Shared.Config.Fields)
local Quests = require(Shared.Config.Quests)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local MissionService = require(script.Parent.MissionService)

local EventService = {}
local GameService
local remotes = {}
local rng = Random.new()
local current = nil -- evento o jefe en marcha
local coinMult = 1
local tuercasEvent = nil

local function enabled()
	return Events.ENABLED or (Events.TEST_IN_STUDIO and RunService:IsStudio())
end

local function testing()
	return not Events.ENABLED and Events.TEST_IN_STUDIO and RunService:IsStudio()
end

local function broadcast(info)
	remotes.EventState:FireAllClients(info)
end

local function notifyAll(text)
	for _, player in Players:GetPlayers() do
		GameService.notify(player, text)
	end
end

local function topPower(data)
	return Fields[math.clamp(data.zones or 1, 1, #Fields)].requiredPower
end

local function groundAt(position)
	local params = RaycastParams.new()
	local ignore = CollectionService:GetTagged("Rock")
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(position + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), params)
	return result and result.Position
end

------------------------------------------------------------------ METEORITOS
local function meteorRocks()
	local found = {}
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:GetAttribute("Meteor") then
			table.insert(found, rock)
		end
	end
	return found
end

local function dropMeteor(field, folder, def, valueMult)
	local center = field.center
	for _ = 1, 25 do
		local offset = Vector3.new(rng:NextNumber(-36, 36), 0, rng:NextNumber(-36, 36))
		local ground = groundAt(center + offset)
		local free = ground ~= nil and math.abs(ground.Y - center.Y) < 25
		if free then
			for _, rock in folder:GetChildren() do
				if rock:IsA("BasePart") and (rock.Position - ground).Magnitude < 12 then
					free = false
					break
				end
			end
		end
		if free then
			local rock, place = MapService.spawnRock(field, ground, folder, {
				def = def, temp = true, scale = 1.2,
				stats = function(d)
					return d.hp, d.value * valueMult
				end,
			})
			rock:SetAttribute("Meteor", true)
			-- Bola de fuego que cae y deja la roca.
			local ball = Instance.new("Part")
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.new(6, 6, 6)
			ball.Material = Enum.Material.Neon
			ball.Color = Color3.fromRGB(255, 120, 40)
			ball.Anchored, ball.CanCollide, ball.CanQuery = true, false, false
			ball.Position = ground + Vector3.new(rng:NextNumber(-60, 60), 160, rng:NextNumber(-60, 60))
			local fire = Instance.new("Fire")
			fire.Size, fire.Heat = 12, 20
			fire.Parent = ball
			ball.Parent = workspace
			local tween = TweenService:Create(ball, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = ground + Vector3.new(0, 2, 0) })
			tween.Completed:Connect(function()
				ball:Destroy()
				place()
				GameService.remotes.RockBroken:FireAllClients(ground + Vector3.new(0, 2, 0), def.color)
			end)
			tween:Play()
			return
		end
	end
end

local starters = {}

function starters.meteors(event)
	for id, model in MapService.fields do
		local field = Fields[id]
		local folder = model:FindFirstChild("Rocks")
		if field and folder then
			local rare = field.rocks[#field.rocks]
			for _, rock in field.rocks do
				if rock.rare then
					rare = rock
				end
			end
			for i = 1, event.perZone do
				task.delay(i * 2 + rng:NextNumber(0, 4), dropMeteor, field, folder, rare, event.valueMult)
			end
		end
	end
	return function()
		for _, rock in meteorRocks() do
			rock:Destroy()
		end
	end
end

function starters.coins(event)
	coinMult = event.mult
	return function()
		coinMult = 1
	end
end

function starters.shiny(event)
	GameService.shinyBoost = event.mult
	return function()
		GameService.shinyBoost = 1
	end
end

function starters.tuercas(event)
	tuercasEvent = event
	return function()
		tuercasEvent = nil
	end
end

local function runEvent(event)
	current = { kind = "event", def = event }
	broadcast({ phase = "warning", name = event.name, text = event.text, color = event.color, at = workspace:GetServerTimeNow() + Events.WARNING })
	notifyAll("¡" .. event.name .. " en " .. Events.WARNING .. " segundos!")
	task.wait(Events.WARNING)
	local stop = starters[event.kind](event)
	broadcast({ phase = "active", name = event.name, text = event.text, color = event.color, at = workspace:GetServerTimeNow() + event.duration })
	notifyAll("¡" .. event.name .. "! " .. event.text)
	task.wait(event.duration)
	stop()
	broadcast({ phase = "none" })
	notifyAll(event.name .. " ha terminado")
	current = nil
end

------------------------------------------------------------------ JEFES
local function buildBoss(def, ground)
	local size = def.size
	local core = Instance.new("Part")
	core.Name = "Boss_" .. def.id
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(size, size, size)
	core.Color = def.body
	core.Material = Enum.Material.SmoothPlastic
	core.Anchored = true
	core.CFrame = CFrame.new(ground + Vector3.new(0, size * 0.9, 0))
	core:SetAttribute("BossId", def.id)
	core:SetAttribute("RockId", def.name)
	core:SetAttribute("SpawnPos", ground)
	core:SetAttribute("Height", size * 2)
	core:SetAttribute("OreColor", def.belly)
	-- Cuerpo: bolas en arco a los lados (hijas de la principal para que el taladro las apunte).
	local parts = {}
	for i = 1, def.segments do
		local t = (i - 1) / math.max(def.segments - 1, 1)
		local side = (t - 0.5) * 2
		local s = size * (0.95 - math.abs(side) * 0.35)
		local seg = Instance.new("Part")
		seg.Name = "Segment"
		seg.Shape = Enum.PartType.Ball
		seg.Size = Vector3.new(s, s, s)
		seg.Color = i % 2 == 0 and def.belly or def.body
		seg.Material = Enum.Material.SmoothPlastic
		seg.Anchored = true
		seg.Position = core.Position + Vector3.new(side * size * 2.2, math.cos(side * math.pi / 2) * size * 1.1 - size * 0.3, 0)
		seg.Parent = core
		table.insert(parts, seg)
	end
	-- Ojos
	for _, x in { -0.25, 0.25 } do
		local eye = Instance.new("Part")
		eye.Name = "Eye"
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.new(size * 0.22, size * 0.22, size * 0.22)
		eye.Color = Color3.new(1, 1, 1)
		eye.Material = Enum.Material.Neon
		eye.Anchored, eye.CanCollide = true, false
		eye.Position = core.Position + Vector3.new(x * size, size * 0.15, size * 0.45)
		eye.Parent = core
	end
	-- Barra de vida grande
	local gui = Instance.new("BillboardGui")
	gui.Name = "BossBar"
	gui.Size = UDim2.fromOffset(320, 52)
	gui.StudsOffset = Vector3.new(0, size * 1.6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 250
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0.5, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 220, 90)
	title.TextStrokeTransparency = 0.2
	title.Text = def.name
	title.Parent = gui
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.new(1, 0, 0.45, 0)
	bar.Position = UDim2.fromScale(0, 0.55)
	bar.BackgroundColor3 = Color3.fromRGB(38, 32, 50)
	bar.BorderSizePixel = 0
	bar.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(225, 65, 70)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.ZIndex = 2
	label.Parent = bar
	gui.Parent = core
	-- Se mueve un poco: cada parte sube y baja a su ritmo.
	for i, seg in parts do
		TweenService:Create(seg, TweenInfo.new(0.9 + (i % 3) * 0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Position = seg.Position + Vector3.new(0, size * 0.25, 0),
		}):Play()
	end
	return core
end

local function updateBar(core)
	local hp, max = core:GetAttribute("HP"), core:GetAttribute("MaxHP")
	local bar = core:FindFirstChild("BossBar")
	if bar and hp and max then
		bar.Bar.Fill.Size = UDim2.fromScale(math.clamp(hp / max, 0, 1), 1)
		bar.Bar.Text.Text = NumberFormat(math.ceil(hp)) .. " / " .. NumberFormat(max)
	end
end

local function rewardBoss(boss)
	local total, players = 0, {}
	for player, damage in boss.damage do
		if player.Parent and (boss.hits[player] or 0) >= Events.BOSS_MIN_HITS then
			total += damage
			table.insert(players, player)
		end
	end
	local best, bestDamage = nil, 0
	for _, player in players do
		if boss.damage[player] > bestDamage then
			best, bestDamage = player, boss.damage[player]
		end
	end
	for _, player in players do
		local data = DataService.get(player)
		if data then
			local share = boss.damage[player] / math.max(total, 1)
			-- Mitad para todos y la otra mitad según el daño (hasta el doble de lo normal).
			local part = 0.5 + 0.5 * math.min(math.max(share * #players, Events.BOSS_MIN_SHARE), 2)
			local reward = {
				coins = boss.def.reward * part,
				tuercas = math.floor(boss.def.tuercas * part),
				crate = player == best and Quests.REGION_CRATE[Fields[math.clamp(data.zones, 1, #Fields)].region] or nil,
			}
			MissionService.giveReward(player, data, reward, topPower(data))
			GameService.sync(player)
			MissionService.sync(player)
			GameService.notify(player, string.format("¡%s derrotado! Hiciste el %d %% del daño", boss.def.name, math.floor(share * 100 + 0.5)))
		end
	end
end

local function runBoss(def)
	local ground = groundAt(Events.BOSS_POSITION) or Events.BOSS_POSITION
	broadcast({ phase = "warning", name = def.name, text = "¡Un jefe aparece en la plaza! Taladradlo entre todos", color = def.belly, at = workspace:GetServerTimeNow() + Events.WARNING })
	notifyAll("¡" .. def.name .. " llega a la plaza en " .. Events.WARNING .. " segundos!")
	task.wait(Events.WARNING)

	local hp = 0
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			hp += Formulas.power(data) * Formulas.hitsPerSecond(data)
		end
	end
	hp = math.max(math.floor(hp * def.hpSeconds), 100)
	local core = buildBoss(def, ground)
	core:SetAttribute("MaxHP", hp)
	core:SetAttribute("HP", hp)
	updateBar(core)
	core.Parent = workspace
	CollectionService:AddTag(core, "Rock")

	local boss = { def = def, core = core, damage = {}, hits = {}, dead = false }
	current = { kind = "boss", def = def, boss = boss }
	broadcast({ phase = "active", name = def.name, text = "¡Taladradlo entre todos en la plaza!", color = def.belly, at = workspace:GetServerTimeNow() + def.timeLimit, boss = true })
	notifyAll("¡" .. def.name .. " está en la plaza!")

	local ends = os.clock() + def.timeLimit
	while not boss.dead and os.clock() < ends do
		task.wait(0.5)
	end
	CollectionService:RemoveTag(core, "Rock")
	if boss.dead then
		GameService.remotes.RockBroken:FireAllClients(core.Position, def.belly)
		rewardBoss(boss)
	else
		notifyAll(def.name .. " se ha escapado bajo tierra...")
		TweenService:Create(core, TweenInfo.new(2), { Position = core.Position - Vector3.new(0, def.size * 3, 0) }):Play()
		task.wait(2)
	end
	core:Destroy()
	broadcast({ phase = "none" })
	current = nil
end

local function onBossHit(player, data, core)
	local boss = current and current.boss
	if not boss or boss.core ~= core or boss.dead then
		return
	end
	local damage = Formulas.power(data)
	boss.damage[player] = (boss.damage[player] or 0) + damage
	boss.hits[player] = (boss.hits[player] or 0) + 1
	local hp = math.max(core:GetAttribute("HP") - damage, 0)
	core:SetAttribute("HP", hp)
	updateBar(core)
	if hp <= 0 then
		boss.dead = true
	end
end

------------------------------------------------------------------ BUCLE
local function onMissionEvent(player, data, kind)
	if kind == "break" and tuercasEvent and rng:NextNumber() < tuercasEvent.chance then
		data.tuercas += tuercasEvent.amount
		GameService.notify(player, "+" .. tuercasEvent.amount .. " tuercas")
	end
end

-- Para probar a mano desde la barra de comandos de Studio:
--   require(game.ServerScriptService.Server.Services.EventService).run("Gusano")
function EventService.run(id)
	if current then
		return false
	end
	for _, def in Events.BOSSES do
		if def.id == id then
			task.spawn(runBoss, def)
			return true
		end
	end
	for _, def in Events.LIST do
		if def.id == id then
			task.spawn(runEvent, def)
			return true
		end
	end
	return false
end

function EventService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local state = Instance.new("RemoteEvent")
	state.Name = "EventState"
	state.Parent = folder
	remotes.EventState = state

	if not enabled() then
		return -- apagados para el lanzamiento
	end
	GameService.bossHit = onBossHit
	table.insert(GameService.coinBoosts, function()
		return coinMult
	end)
	table.insert(MissionService.listeners, onMissionEvent)
	Players.PlayerAdded:Connect(function(player)
		-- Quien entra a mitad de un evento también lo ve.
		if current then
			task.wait(5)
			local def = current.def
			if current.kind == "boss" then
				state:FireClient(player, { phase = "active", name = def.name, text = "¡Taladradlo entre todos en la plaza!", color = def.belly, boss = true })
			else
				state:FireClient(player, { phase = "active", name = def.name, text = def.text, color = def.color })
			end
		end
	end)

	task.spawn(function()
		local count = 0
		local lastEvent
		while true do
			task.wait(testing() and Events.TEST_INTERVAL or Events.INTERVAL)
			local minPlayers = testing() and 1 or Events.MIN_PLAYERS
			if not current and #Players:GetPlayers() >= minPlayers then
				count += 1
				if count % Events.BOSS_EVERY == 0 then
					runBoss(Events.BOSSES[rng:NextInteger(1, #Events.BOSSES)])
				else
					local event
					repeat
						event = Events.LIST[rng:NextInteger(1, #Events.LIST)]
					until event ~= lastEvent or #Events.LIST == 1
					lastEvent = event
					runEvent(event)
				end
			end
		end
	end)
end

return EventService
