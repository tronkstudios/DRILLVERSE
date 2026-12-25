-- Megaveta: el suceso de minería compartida. Una roca gigante en la plaza que se rompe entre todos.
--   * Sale a horas fijas del reloj (cada EVERY segundos) con aviso: la cuenta atrás es real.
--   * Cuenta el tiempo que picas, no la fuerza: las cuentas y el libro de cada partida, en EventoCoop.
--   * Mientras dura, las raíces (EventoRaices) dejan ayudar desde la mina de cada uno.
--   * Cobra quien participa, según lo aportado. El último golpe no da nada especial.
--   * Quien se va antes cobra al volver, y cada suceso se cobra una vez aunque se cambie de servidor.
-- Estado público en los atributos de ReplicatedStorage.Megaveta: Estado, Proxima, Fin, HP y MaxHP (de 100
-- a 0), Suceso, Gente, Raices y Rotas. En el jugador: MegavetaParte, MegavetaYa, MegavetaRaices y MegavetaVolver.
-- La roca pasa por GameService.damageRock como las demás: aquí se envuelve esa función para que
-- sus golpes no usen la potencia ni caigan en la mochila. Números en Config/Enganche.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enganche = require(Shared.Config.Enganche)
local Fields = require(Shared.Config.Fields)
local Legacy = require(Shared.Config.Legacy)
local World = require(Shared.Config.World)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local EventoCoop = require(script.Parent.EventoCoop)
local EventoRaices = require(script.Parent.EventoRaices)
local MapService = require(script.Parent.MapService)
local MissionService = require(script.Parent.MissionService)
local PremiosService = require(script.Parent.PremiosService)
local TravelService = require(script.Parent.TravelService)

local M = Enganche.MEGAVETA
local RETURN_SECONDS = 90 -- lo que dura el botón de volver tras acabar
local TRAVEL_GAP = 1.5 -- s entre dos viajes de la misma persona
local LANDING = 5.5 -- studs entre la roca y donde deja el botón IR
local LATE = M.MIN_SEGUNDOS + 4 -- s que deben quedar al pulsar IR: lo que tarda en cargar y ganarse algo

local MegavetaService = {}
local GameService, remotes
local public -- carpeta con el estado
local suceso, rock = nil, nil -- el de ahora (EventoCoop.nuevo, con fin y blandas) y su roca
local resultados = {} -- [id] = true si aquí se rompió, false si se fue
local vetas = setmetatable({}, { __mode = "k" }) -- vetas misteriosas rotas: se apuntan al recogerlas
local ganchos = {}
local origins = {} -- [player] = { cf, nivel }: desde dónde vino y en qué capa estaba su mina

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function put(target, name, value) -- solo escribe lo que cambia: cada atributo viaja a todos
	if target:GetAttribute(name) ~= value then
		target:SetAttribute(name, value)
	end
end

------------------------------------------------------------------ PREMIO
-- Da a una partida lo que le toca del suceso que lleva apuntado. EventoCoop.cobrar lo apunta ANTES de dar
-- nada y aquí no se espera en ningún punto: ni un fallo a medias ni otro servidor lo cobran dos veces.
-- gente = nil: cobra al volver algo que dejó a medias.
local function give(player, data, rota, gente)
	local tarde = gente == nil
	local parte, curso = EventoCoop.cobrar(data, rota)
	player:SetAttribute("MegavetaParte", nil)
	if not parte then
		return
	elseif parte <= 0 then
		if not tarde then
			GameService.notify(player, "Pica un poco más la próxima Megaveta para llevarte premio")
		end
		return
	end
	local zone = math.clamp(data.zones, 1, #Fields) -- la más alta que tiene abierta, nunca una cerrada
	local coins = GameService.addCoins(player, data, Fields[zone].requiredPower * M.COINS * parte)
	local tuercas = math.max(math.floor((M.TUERCAS + M.TUERCAS_ZONE * zone) * parte * Legacy.effects(data).tuercas), 1)
	data.tuercas += tuercas
	local text = "+" .. NumberFormat(coins) .. " monedas  +" .. tuercas .. " tuercas"
	if PremiosService.firstMega(data) then
		data.tickets += 1
		text ..= "  +1 vale"
	end
	if parte < 1 then
		text = math.floor(parte * 100 + 0.5) .. " % · " .. text
	end
	local title = "La Megaveta se ha ido"
	if tarde then
		title = "Te guardamos tu parte de la Megaveta"
	elseif rota then
		title = if gente > 1 then "¡Megaveta rota entre " .. gente .. "!" else "¡Megaveta rota!"
	end
	PremiosService.reveal(player, rota and 4 or 2, title, text)
	if rota then -- por el camino común: de ahí llega a las misiones del día y a los demás
		MissionService.event(player, data, "megaveta", { amount = 1 })
	end
	for _, fn in ganchos do
		local ok, err = pcall(fn, player, data, { id = curso.id, parte = parte, rota = rota, gente = gente or 0, raices = curso.raices, tarde = tarde })
		if not ok then
			warn("[Megaveta] alCobrar", err)
		end
	end
	GameService.sync(player)
	MissionService.sync(player)
	PremiosService.push(player)
end

-- Un fallo al dar un premio no puede parar a los demás ni dejar la roca sin salir. Quien se está yendo a otro
-- servidor no cobra aquí: su partida ya se ha guardado y lo cobra al llegar.
local function pay(player, data, rota, gente)
	if DataService.isTeleporting(player) then
		return
	end
	local ok, err = pcall(give, player, data, rota, gente)
	if not ok then
		warn("[Megaveta] premio", err)
	end
end

-- fn(player, data, info) cada vez que alguien cobra, con el premio ya apuntado y dado.
-- info = { id, parte (0 a 1), rota, gente, raices, tarde (cobra al volver) }
function MegavetaService.alCobrar(fn)
	table.insert(ganchos, fn)
end

-- Cobra lo que quedara a medias de otra Megaveta (se fue antes, o el servidor se cerró). Si este servidor no
-- sabe cómo acabó aquella, lo garantizado. Lo de la que está en marcha no se toca: se sigue sumando.
local function settle(player, data)
	local curso = EventoCoop.libro(data).curso
	if curso and not (suceso and suceso.id == curso.id) then
		pay(player, data, resultados[curso.id] == true, nil)
	end
end

------------------------------------------------------------------ AYUDAR
local function showShare(player, data)
	local libro = EventoCoop.libro(data)
	local curso = suceso and libro.curso
	put(player, "MegavetaParte", if curso then math.floor(EventoCoop.parte(curso.aporte, true) * 20) * 5 else nil)
	put(player, "MegavetaYa", if suceso and suceso.id <= libro.ultimo then true else nil)
	put(player, "MegavetaRaices", if curso then curso.raices else nil) -- las que has roto: el cliente lo celebra
end

-- how = EventoCoop.golpe o EventoCoop.raiz
local function help(player, how)
	local data = player and DataService.get(player)
	if not suceso or not data or DataService.isTeleporting(player) then
		return
	end
	settle(player, data)
	how(suceso, player.UserId, data, os.clock()) -- por su número: quien se cae y vuelve sigue siendo uno
	showShare(player, data)
	put(public, "Gente", suceso.gente)
end

------------------------------------------------------------------ LA ROCA
local function showLife(life)
	put(public, "HP", life)
	if rock then
		put(rock, "HP", life)
	end
end

local function someoneInside()
	local reach = rock:GetAttribute("Radius") + 2
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local d = root and root.Position - M.POSITION
		if d and d.X * d.X + d.Z * d.Z < reach * reach and math.abs(d.Y) < rock:GetAttribute("Height") then
			return true
		end
	end
	return false
end

-- Si pilla a alguien en el sitio, sale blanda para que se aparte andando, y se endurece al quedar libre.
local function soften()
	local parts = {}
	if someoneInside() then
		local all = rock:GetDescendants()
		table.insert(all, rock)
		for _, part in all do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
				table.insert(parts, part)
			end
		end
	end
	return parts
end

local function harden(s)
	if #s.blandas > 0 and not someoneInside() then
		for _, part in s.blandas do
			part.CanCollide = true
		end
		s.blandas = {}
	end
end

local function finished(rota)
	local s, old = suceso, rock
	suceso, rock = nil, nil
	if not s then
		return
	end
	resultados[s.id] = rota
	EventoRaices.acaba()
	old:RemoveTag("Rock")
	if rota then
		old:SetAttribute("HP", 0) -- así cada cliente sabe que se ha roto y no que se ha quitado
		remotes.RockBroken:FireAllClients(old.Position, M.ROCK.color, { mineral = M.ROCK.id, rareza = 5, nivel = 1, privada = false })
		public:SetAttribute("Rotas", (public:GetAttribute("Rotas") or 0) + 1)
	end
	old:Destroy()
	showLife(0)
	public:SetAttribute("Estado", "espera")
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			local curso = EventoCoop.libro(data).curso
			if curso and curso.id == s.id then
				pay(player, data, rota, s.gente)
			else
				settle(player, data)
			end
			showShare(player, data)
		end
	end
	task.delay(RETURN_SECONDS, function()
		if not suceso then
			for player in origins do
				player:SetAttribute("MegavetaVolver", nil)
			end
			table.clear(origins)
		end
	end)
end

local function run(s)
	local before, roots = os.clock(), 0
	while suceso == s do
		local now = os.clock()
		local broken = EventoCoop.paso(s, math.max(now - before, 1e-3))
		before = now
		if broken or os.time() >= s.fin then
			finished(broken)
			return
		end
		showLife(EventoCoop.vida(s))
		if now >= roots then
			roots = now + 1
			local ok, err = pcall(function()
				harden(s)
				EventoRaices.revisa()
			end)
			if not ok then
				warn("[Megaveta] raíces", err)
			end
		end
		task.wait(EventoCoop.PASO)
	end
end

------------------------------------------------------------------ CICLO
-- id = número de suceso (el mismo en todos los servidores); fin = os.time() en que se va.
function MegavetaService.spawn(id, fin)
	if suceso then
		return
	end
	local new, place = MapService.spawnRock(Fields[1], M.POSITION, Workspace, {
		def = M.ROCK, scale = M.SCALE, temp = true,
		stats = function()
			return 100, 0
		end,
	})
	new:SetAttribute("Megaveta", true)
	local label = new:FindFirstChild("Health")
	if label then
		label.MaxDistance = 120
		label.Size = UDim2.fromOffset(220, 34)
	end
	rock = new
	local s = EventoCoop.nuevo(id)
	s.fin, s.blandas = fin, soften()
	suceso = s
	place()
	public:SetAttribute("Suceso", id)
	public:SetAttribute("Gente", 0)
	public:SetAttribute("MaxHP", 100)
	showLife(100)
	public:SetAttribute("Fin", fin)
	public:SetAttribute("Estado", "activa")
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			settle(player, data)
			showShare(player, data)
		end
	end
	task.spawn(run, s)
end

local function announce(start, id)
	task.wait(math.max(start - M.WARN - os.time(), 0))
	if not suceso then
		public:SetAttribute("Estado", "aviso")
	end
	task.wait(math.max(start - os.time(), 0))
	local ok, err = pcall(MegavetaService.spawn, id, start + M.LIMIT)
	if not ok then
		warn("[Megaveta] no ha salido:", err)
		if rock then
			rock:Destroy()
		end
		suceso, rock = nil, nil
		public:SetAttribute("Estado", "espera")
	end
end

local function cycle()
	while true do
		local id = os.time() // M.EVERY + 1
		public:SetAttribute("Proxima", id * M.EVERY)
		announce(id * M.EVERY, id)
		task.wait(1)
	end
end

-- Solo en Studio: poner Workspace.ProbarMegaveta = true la trae en 5 s, sin esperar a su hora.
local function onTest()
	if Workspace:GetAttribute("ProbarMegaveta") ~= true then
		return
	end
	Workspace:SetAttribute("ProbarMegaveta", nil)
	if public:GetAttribute("Estado") == "espera" then
		local start = os.time() + 5
		public:SetAttribute("Proxima", start)
		announce(start, start / M.EVERY)
		public:SetAttribute("Proxima", (os.time() // M.EVERY + 1) * M.EVERY)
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
	if humanoid.SeatPart or root.Anchored or character:GetAttribute("OnRails") or character:GetAttribute("Riding") or player:GetAttribute("CombatDisabled") or player:GetAttribute("MecaMontado") then
		return nil, "Baja antes de lo que estés montando"
	end
	if player:GetAttribute("PvP") then
		return nil, "Quita el PvP para ir a la Megaveta"
	end
	return root
end

-- ¿Cabe ahí? Con suelo debajo y nada sólido en medio, tampoco otra persona.
local function fits(player, cf)
	local ray, box = RaycastParams.new(), OverlapParams.new()
	for _, params in { ray, box } do
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character }
		params.RespectCanCollide = true
	end
	return Workspace:Raycast(cf.Position + Vector3.new(0, 1, 0), Vector3.new(0, -13, 0), ray) ~= nil
		and #Workspace:GetPartBoundsInBox(CFrame.new(cf.Position + Vector3.new(0, 0.5, 0)), Vector3.new(3, 4, 3), box) == 0
end

-- fieldAt mira la altura y la capa más honda ronda su límite: ahí decide parcelAt, que solo mira el cuadrado.
local function mineAt(position)
	return MapService.fieldAt(position) or MapService.parcelAt(position)
end

local function levelAt(position)
	local zone = mineAt(position)
	local model = zone and MapService.fields[zone]
	return model and model:GetAttribute("Nivel")
end

-- Dónde dejar a quien vuelve. Su sitio exacto solo vale si la mina sigue en la misma capa y ahí se cabe: una
-- mina que se queda vacía vuelve a la primera, y su suelo queda por encima de donde estaba. Si no, a su puerta
-- o a los lados, por la orilla que no se rompe. nil si no cabe en ninguno.
local function wayBack(player, origin)
	local at = origin.cf.Position
	if levelAt(at) == origin.nivel and fits(player, origin.cf) then
		return origin.cf
	end
	local door = MapService.rescueCFrame(at)
	for _, side in { 0, -4, 4, -8, 8, -12, 12 } do
		local cf = door + Vector3.new(0, 0, side)
		if fits(player, cf) then
			return cf
		end
	end
	return nil
end

-- Alrededor de la roca, mirando hacia ella y en el hueco más libre; si el primer corro está lleno, en el de
-- detrás. Al sur está el árbol: ahí no se cae. nil si no cabe en ninguno.
local function landing(player)
	for _, away in { LANDING, LANDING + 5 } do
		local reach = (rock and rock:GetAttribute("Radius") or 11.5) + away
		local best, bestRoom = nil, -1
		for step = 0, 8 do
			local angle = math.rad(180 + step * 22.5)
			local at = M.POSITION + Vector3.new(math.cos(angle) * reach, 4, math.sin(angle) * reach)
			local room = 40
			for _, other in Players:GetPlayers() do
				local root = other ~= player and rootOf(other)
				if root then
					room = math.min(room, (root.Position - at).Magnitude)
				end
			end
			if room > bestRoom and fits(player, CFrame.new(at)) then
				best, bestRoom = at, room
			end
		end
		if best then
			return CFrame.lookAt(best, Vector3.new(M.POSITION.X, best.Y, M.POSITION.Z))
		end
	end
	return nil
end

-- Adónde va, o nil y el motivo. Se pregunta al pulsar y otra vez cuando el sitio ha cargado: en esos segundos la
-- Megaveta se ha podido acabar, la mina cambiar de capa o el hueco llenarse. seconds = los que deben quedar.
local function destination(player, action, seconds)
	if action == "Ir" then
		local left = if suceso then math.min(suceso.fin - os.time(), EventoCoop.quedan(suceso)) else math.huge
		if left < seconds or public:GetAttribute("Estado") == "espera" then
			local minutes = math.max(math.ceil((public:GetAttribute("Proxima") - os.time()) / 60), 1)
			return nil, "Esta Megaveta ya se acaba. La próxima sale en " .. minutes .. " min"
		end
		return landing(player), "No cabe nadie más junto a la Megaveta. Prueba otra vez"
	end
	local origin, data = origins[player], DataService.get(player)
	if not origin or not data then
		return nil
	elseif not TravelService.placeAllowed(data, origin.cf.Position, mineAt) then
		origins[player] = nil -- La Estirpe cierra las minas: esa vuelta ya no vale
		return nil, "Esa mina ya no la tienes abierta"
	end
	return wayBack(player, origin), "No hay sitio libre para volver. Prueba otra vez"
end

-- Devuelve si ha llegado y, si no, el motivo.
local function travel(player, action)
	local root, why = canTravel(player)
	if not root then
		return false, why
	end
	local goal, reason = destination(player, action, LATE)
	if not goal then
		return false, reason
	end
	local from = { cf = root.Parent:GetPivot(), nivel = levelAt(root.Position) }
	pcall(player.RequestStreamAroundAsync, player, goal.Position, 5)
	if canTravel(player) ~= root then
		return false
	end
	goal, reason = destination(player, action, M.MIN_SEGUNDOS + 1)
	if not goal then
		return false, reason
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.Parent:PivotTo(goal)
	if action == "Volver" then
		origins[player] = nil
	elseif (from.cf.Position - M.POSITION).Magnitude > 60 then
		origins[player] = from
	end
	return true, action == "Ir" and player:GetAttribute("MegavetaYa") and "Esta Megaveta ya la cobraste: puedes ayudar, pero no da otro premio" or nil
end

local moving, rested = {}, {}
local function onTravel(player, action)
	if moving[player] or os.clock() < (rested[player] or 0) or (action ~= "Ir" and (action ~= "Volver" or not origins[player])) then
		return false
	end
	moving[player] = true
	rested[player] = os.clock() + TRAVEL_GAP
	local ok, arrived, text = pcall(travel, player, action)
	moving[player] = nil
	if not ok then
		warn("[Megaveta] viaje", arrived)
	elseif text then
		GameService.notify(player, text)
	end
	player:SetAttribute("MegavetaVolver", origins[player] ~= nil or nil)
	return ok and arrived
end
MegavetaService.travel = onTravel

------------------------------------------------------------------ ARRANQUE
-- Al entrar: cobra lo que quedó a medias y, si hay una en marcha, sigue por donde iba.
local function onPlayer(player)
	local data
	repeat
		task.wait(0.5)
		data = DataService.get(player)
	until data or not player.Parent
	task.wait(1) -- MissionService convierte los datos viejos al cargar
	if data and player.Parent and DataService.get(player) == data then
		settle(player, data)
		showShare(player, data)
	end
end

-- Pieza invisible a ras de suelo donde conviene ponerse. La usan la guía y el mapa del tutorial.
local function guidePoint()
	local part = Instance.new("Part")
	part.Name = "PuntoMegaveta"
	part.Size = Vector3.new(4, 1, 4)
	part.Position = M.POSITION + Vector3.new(0, 0, -17)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part:SetAttribute("Punto", "megaveta")
	part:AddTag("PuntoGuia")
	part.Parent = Workspace
end

function MegavetaService.start(game_)
	if not M.ENABLED or (World.PLACE_ID ~= 0 and game.PlaceId == World.PLACE_ID) then
		return -- en el mundo abierto no hay plaza
	end
	GameService = game_
	remotes = GameService.remotes
	public = Instance.new("Folder")
	public.Name = "Megaveta"
	public:SetAttribute("Estado", "espera")
	public:SetAttribute("Gente", 0)
	public:SetAttribute("Raices", 0)
	public:SetAttribute("Rotas", 0)
	public.Parent = ReplicatedStorage
	local remote = Instance.new("RemoteFunction")
	remote.Name = "MegavetaIr"
	remote.OnServerInvoke = onTravel
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	guidePoint()

	local damageRock, collect = GameService.damageRock, GameService.collect
	GameService.damageRock = function(target, damage, player)
		if target:GetAttribute("Megaveta") then
			if target == rock then
				help(player, EventoCoop.golpe)
			end
			return nil
		end
		local vein = suceso ~= nil and target:GetAttribute("Vein") -- al romperse pierde la marca
		local def, value = damageRock(target, damage, player)
		if def and vein then
			vetas[target] = true
		end
		return def, value
	end
	-- Solo pasa por aquí lo que rompe el propio jugador, a mano o en meca. Sus robots, no.
	GameService.collect = function(player, data, target, def, value)
		collect(player, data, target, def, value)
		if suceso and (vetas[target] or EventoRaices.rota(target, player)) then
			vetas[target] = nil
			help(player, EventoCoop.raiz)
			public:SetAttribute("Raices", public:GetAttribute("Raices") + 1)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		origins[player], moving[player], rested[player] = nil, nil, nil
	end)
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("ProbarMegaveta"):Connect(onTest)
	end
	task.spawn(cycle)
end

return MegavetaService
