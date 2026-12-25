-- Bucle principal (todo se decide en el servidor; el cliente solo pide):
-- taladrar -> mochila -> vender -> comprar taladros, robots y mejoras -> abrir otra zona.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)
local Mine = require(Shared.Config.Mine)
local Legacy = require(Shared.Config.Legacy)
local Skins = require(Shared.Config.Skins)
local Drops = require(Shared.Config.Drops)
local Formulas = require(Shared.Formulas)
local RobotWork = require(Shared.RobotWork)
local Compra = require(Shared.Compra)
local Parcelas = require(Shared.Config.Parcelas)
local Regiones = require(Shared.Config.Regiones)
local Models = require(Shared.Models)
local DrillReach = require(Shared.DrillReach)
local Salto = require(Shared.Salto)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local CartService = require(script.Parent.CartService)
local MechanicsService = require(script.Parent.MechanicsService)
local MinaNiveles = require(script.Parent.MinaNiveles)
local MissionService = require(script.Parent.MissionService)
local Onboarding = require(script.Parent.Onboarding)
local PlotService = require(script.Parent.PlotService)
local SellLogic = require(script.Parent.SellLogic)
local VeinService = require(script.Parent.VeinService)
local LuckyService = require(script.Parent.LuckyService)
local VentaRobotsService = require(script.Parent.VentaRobotsService)
local Rebirth = require(Shared.Config.Rebirth)
local LuckyBlock = require(Shared.Config.LuckyBlock)

local IS_STUDIO = game:GetService("RunService"):IsStudio()
local WALK_SPEED = 28 -- el mundo es grande y se recorre a pie
local CHEST_REWARD = 0.15 -- monedas = 15 % del precio del taladro siguiente al de la zona

local GameService = {}
local remotes
local cadence = {} -- [jugador] = hucha de golpes (DrillReach.spend)
local lastRock = {} -- [jugador] = { field, id } de la última roca picada (comparación del taller)
local fullNotice = {} -- último aviso de mochila llena al intentar picar
-- El cliente pregunta como mucho cada 2,5 s con la mochila llena (DrillController); con 2 s aquí
-- cada pregunta recibe su aviso aunque llegue un poco antes por la red (antes se perdía una de cada dos).
local FULL_NOTICE_GAP = 2
-- Vida que se considera cero: el daño puede llevar decimales (multiplicadores, críticos) y una
-- roca con 0,0000001 de vida enseñaba «1» y pedía otro golpe más.
local HP_EPSILON = 1e-3
-- Quien está picando ahora mismo con su taladro. Sus robots también llaman a damageRock con su nombre, pero lo que
-- quitan ellos no cuenta para sus capas (MinaNiveles).
local enPersona
local lastRescue = {}
local SYNC_INTERVAL = 0.2 -- como mucho 5 fotos de estado por segundo y jugador
local syncDirty = {}
-- Solo clientes que confirman que saben reutilizar la tabla de robots.
local robotCache = {}
local readySent = {} -- jugador -> ya pidió el estado completo al terminar de arrancar
local function sameRobots(previous, current)
	if not previous then return false end
	for id, row in current do
		local old = previous[id]
		if not old then return false end
		for field, value in row do
			if old[field] ~= value then return false end
		end
		for field in old do
			if row[field] == nil then return false end
		end
	end
	for id in previous do
		if not current[id] then return false end
	end
	return true
end
local lastSync = {}
local minerChanged = Instance.new("BindableEvent")
GameService.MinersChanged = minerChanged.Event
function GameService.MinersChangedFire(player)
	minerChanged:Fire(player)
end

local dropRng = Random.new()

-- Rareza del mineral dentro de su zona: 1 común ... 5 legendario (su posición en Fields). nil si no es de la
-- zona (perlas y geodas gigantes).
local function rarityOf(fieldId, def)
	for i, other in if Fields[fieldId] then Fields[fieldId].rocks else {} do
		if other.id == def.id then
			return i
		end
	end
	return nil
end

-- Qué roca se ha roto, para el sonido y los efectos del cliente (Shared/PicarEventos).
local function brokenInfo(rock, def, player)
	return {
		mineral = def.id, rareza = rarityOf(rock:GetAttribute("FieldId"), def), nivel = rock:GetAttribute("Fila") or 1,
		de = player and player.UserId, privada = rock:GetAttribute("OwnerId") ~= nil, misteriosa = rock:GetAttribute("Vein") == true,
	}
end

local function snapshot(data, last)
	local nextDrill = Drills[data.drill + 1]
	local upgradeCosts, upgradeCaps = {}, {}
	for kind in Upgrades do
		upgradeCosts[kind] = Formulas.upgradeCost(data, kind) or false
		upgradeCaps[kind] = Formulas.upgradeCap(data, kind)
	end
	local minerInfo = {}
	local defs = table.clone(Miners.list)
	for _, def in Formulas.ownedDefs(data) do
		if def.mutation then -- los mutados no están en la lista
			table.insert(defs, def)
		end
	end
	for _, def in defs do
		minerInfo[def.id] = {
			count = data.miners[def.id] or 0,
			followers = data.followers[def.id] or 0,
			level = data.minerLevels[def.id] or 0,
			power = Formulas.minerPower(data, def.id),
			upgradeCost = Formulas.minerUpgradeCost(data, def.id) or false, -- en tuercas
			price = def.currency == "coins" and Formulas.minerPrice(def, data) or false,
			forSale = Formulas.minerForSale(data, def),
		}
	end
	-- El robot más barato que ya puede comprar, con el mismo precio que cobra la tienda. Va en todos los envíos:
	-- la tabla `miners` se omite cuando no cambia (robotCache) y la guía no puede depender de ella.
	local cheapest, robotPrice
	for _, def in Miners.list do
		if Formulas.minerForSale(data, def) then
			local price = Formulas.minerPrice(def, data)
			if not robotPrice or price < robotPrice then
				cheapest, robotPrice = def, price
			end
		end
	end
	local mineCosts = {}
	for kind in Mine.upgrades do
		mineCosts[kind] = Formulas.mineUpgradeCost(data, kind) or false
	end
	return {
		coins = data.coins,
		drill = data.drill,
		drillName = Drills[data.drill].name,
		nextDrillName = nextDrill and nextDrill.name or false,
		nextDrillPrice = nextDrill and nextDrill.price or false,
		leap = Salto.compare(data, last) or false, -- golpes a una roca real ahora y con el siguiente
		upgrades = data.upgrades,
		upgradeCosts = upgradeCosts,
		power = Formulas.power(data),
		hitsPerSecond = Formulas.hitsPerSecond(data),
		backpackCount = data.backpackCount,
		backpackCapacity = Formulas.backpackCapacity(data),
		backpackNext = upgradeCosts.Backpack and Formulas.backpackCapacity(data, 1) or false, -- lo que cabrá con otra mejora
		backpack = data.backpack, -- contenido, para el menú de la mochila
		miners = minerInfo,
		robotId = cheapest and cheapest.id or false,
		robotName = cheapest and cheapest.name or false,
		robotPrice = robotPrice or false,
		minerCount = Formulas.minerCount(data),
		minerSlots = Formulas.mineSlots(data),
		mine = data.mine,
		mineCosts = mineCosts,
		mineRocks = Formulas.mineRocks(data),
		mineOres = Fields[Formulas.mineTier(data)].name,
		mineRespawn = Formulas.mineRespawn(data),
		escortCount = Formulas.escortCount(data),
		maxEscorts = Formulas.maxEscorts(data),
		zones = data.zones,
		capas = data.capas, -- las que ha picado él en cada mina: qué falta para la siguiente (Config/Regiones)
		missions = data.missions,
		album = data.album,
		multiplier = Formulas.coinMultiplier(data),
		doubleCoins = data.doubleCoins,
		tuercas = data.tuercas,
		level = data.level,
		xp = data.xp,
		xpNeed = Formulas.xpNeed(data.level),
		levelBonus = Formulas.levelBonus(data),
		tickets = data.tickets,
		luck = VeinService.luckOf(data), -- tesoros encontrados y seguro (panel de Tesoros)
		passes = data.passes,
		bought = data.bought,
		skin = data.skin,
		dropLuck = Formulas.dropLuck(data), -- para enseñar las probabilidades reales de las tres tiradas
		upgradeCaps = upgradeCaps,
		-- Renacer, Bloque de la Suerte y entregas de robots (docs/minas-interiores, docs/regiones)
		rebirth = Rebirth.state(data),
		sellBonus = Formulas.sellBonus(data),
		rebirthReady = (Rebirth.ready(data)),
		boosts = data.boosts,
		lucky = LuckyBlock.state(data),
		luckyOneIn = LuckyBlock.oneIn(data.zones, Rebirth.mult(data, "Lucky")),
		cargaRobots = VentaRobotsService.summary(data),
	}
end

-- Envía el estado ahora mismo. Úsalo solo cuando el cliente espera la respuesta (compras).
function GameService.syncNow(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	syncDirty[player] = nil
	lastSync[player] = os.clock()
	local packet = snapshot(data, lastRock[player])
	local cache = robotCache[player]
	if cache then
		local now = os.clock()
		if now < cache.expires and sameRobots(cache.rows, packet.miners) then
			packet.miners = nil
		else
			cache.rows = packet.miners
			cache.expires = now + 5
		end
	end
	remotes.State:FireClient(player, packet)
	player:SetAttribute("MisCapas", math.floor(Regiones.capas(data, data.zones) * 20 + 1e-6) / 20)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Monedas.Value = data.coins
		stats.Potencia.Value = math.floor(Formulas.power(data))
	end
end

-- Pide enviar el estado. Varias peticiones seguidas (una roca rota por el jugador, otra por un
-- robot, una misión que avanza...) se juntan en un solo envío cada SYNC_INTERVAL: antes cada
-- una montaba la foto entera (87 robots con sus fórmulas, mochila, misiones) y el cliente
-- repintaba todos los menús, varias veces por segundo.
function GameService.sync(player)
	if os.clock() - (lastSync[player] or 0) >= SYNC_INTERVAL then
		GameService.syncNow(player)
	else
		syncDirty[player] = true
	end
end

local function flushSync()
	local now = os.clock()
	for player in syncDirty do
		if now - (lastSync[player] or 0) >= SYNC_INTERVAL then
			GameService.syncNow(player)
		end
	end
end

function GameService.notify(player, text)
	remotes.Notify:FireClient(player, text)
end

function GameService.addCoins(player, data, amount)
	amount = math.max(math.floor(amount * Formulas.coinMultiplier(data)), 1)
	-- Calcula ambas sumas antes de escribir. Si falla el historial, la devolución de
	-- la mochila por trySell no debe dejar un abono parcial que se pueda cobrar de nuevo.
	local balance = data.coins + amount
	local lifetime = data.lifetimeEarned + amount
	assert(math.abs(balance) < math.huge and math.abs(lifetime) < math.huge, "Saldo no finito")
	data.coins, data.lifetimeEarned = balance, lifetime
	return amount
end

-- Daña una roca. Si se rompe, devuelve su definición y el valor de cada mineral.
-- player = quien golpea (él o uno de sus robots); lo usan las mecánicas de zona.
function GameService.damageRock(rock, damage, player)
	if not rock.Parent or not rock:HasTag("Rock") then
		return nil
	end
	if rock:GetAttribute("Lucky") then -- Bloque de la Suerte: sin mecánicas, vetas ni parcela
		local hp = (rock:GetAttribute("HP") or 0) - damage
		if hp > HP_EPSILON then
			rock:SetAttribute("HP", hp)
			MapService.updateRockLabel(rock)
			return nil
		end
		rock:SetAttribute("HP", 0) -- así cada cliente sabe que se ha roto y no que se ha quitado
		rock:RemoveTag("Rock")
		return MapService.defOf(rock), 0
	end
	local ice = rock:GetAttribute("Ice") or 0
	if ice > 0 then -- primero hay que romper el hielo
		ice = math.max(ice - damage, 0)
		rock:SetAttribute("Ice", ice)
		if ice == 0 then
			MechanicsService.thawed(player, rock)
		end
		MapService.updateRockLabel(rock)
		return nil
	end
	MechanicsService.damaged(player, rock, damage)
	local vida = rock:GetAttribute("HP")
	local hp = vida - damage
	MinaNiveles.golpe(if enPersona == player then player else nil, rock, if hp > HP_EPSILON then damage else vida)
	if hp > HP_EPSILON then
		rock:SetAttribute("HP", hp)
		MapService.updateRockLabel(rock)
		return nil
	end
	-- La ficha se busca antes de quitar la etiqueta: si algo falla aquí, la roca se puede volver a picar.
	-- Una roca sin ficha se rompe igual, con su color y su valor.
	local def = MapService.defOf(rock)
		or { id = rock:GetAttribute("RockId") or "Piedra", color = rock.Color, value = rock:GetAttribute("Value") or 0 }
	local value = rock:GetAttribute("Value") or def.value
	local info = brokenInfo(rock, def, player) -- antes de que VeinService borre la veta
	rock:RemoveTag("Rock")
	VeinService.rockBroken(player, rock) -- premio sorpresa si era una veta misteriosa
	local ownerId = rock:GetAttribute("OwnerId")
	if ownerId then
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner then
			remotes.RockBroken:FireClient(owner, rock.Position, def.color, info)
		end
		PlotService.rockBroken(rock)
	else
		remotes.RockBroken:FireAllClients(rock.Position, def.color, info)
		MapService.respawnLater(rock)
	end
	return def, value
end

-- Guarda en la mochila lo que suelta una roca que acaba de romper el jugador.
function GameService.collect(player, data, rock, def, value)
	if rock:GetAttribute("Lucky") then
		LuckyService.open(player, data, rock)
		return
	end
	local fieldId = rock:GetAttribute("FieldId")
	data.rocksBroken += 1
	LuckyService.rockBroken(player, data, rock) -- puede salir un Bloque de la Suerte
	Onboarding.log(player, data, "first_rock")
	VeinService.collected(player, data, rock) -- muchas rocas sin veta: esta esconde una
	local multiplier = MechanicsService.broken(player, data, rock, def, value)
	if not multiplier then
		return -- el premio ya se ha dado aparte
	end
	-- El valor cambia según la mina y la mecánica: cada valor se apunta por separado.
	local legacy = Legacy.effects(data)
	if legacy.giants and math.random() < 1 / 25 then -- mutador de Era "Menas gigantes"
		multiplier *= 12
		GameService.notify(player, "¡Mena gigante! Paga x12")
	end
	if legacy.era > 0 and math.random() < Legacy.ECHO_CHANCE then -- solo desde la Era 1
		data.legacy.echoes = (data.legacy.echoes or 0) + 1
		GameService.notify(player, "¡Eco de la Era! Tienes " .. data.legacy.echoes .. ". Úsalos en el altar para mejorar una pieza")
	end
	value = math.floor(value * multiplier * 100) / 100
	local key = def.id .. "@" .. value
	local capacity = Formulas.backpackCapacity(data)
	local inMine = rock:GetAttribute("OwnerId") ~= nil
	local shinies, gained = 0, 0
	-- TRES tiradas independientes por roca (Config/Drops). Cada una da algo y las tres se
	-- enseñan al jugador (remoto "Drops" -> DropsController), quepan o no en la mochila.
	local shown = table.create(Drops.ROLLS)
	local oreBoost = LuckyBlock.boost(data, "ores")
	local rolls = Drops.roll(function()
		return dropRng:NextNumber()
	end, Formulas.dropLuck(data), inMine)
	local reserved = Drops.shinySlots(rolls, capacity - data.backpackCount)
	for i, entry in rolls do
		local amount = entry.amount
		if i == 1 and entry.kind == "ore" then
			amount += legacy.extraOres -- pieza de La Estirpe: minerales de más en la primera tirada
		end
		if entry.kind == "ore" and oreBoost > 1 then -- premio «Lluvia de minerales» (+50 %)
			local extra = amount * (oreBoost - 1)
			amount += math.floor(extra) + (dropRng:NextNumber() < extra % 1 and 1 or 0)
		end
		local result = { id = entry.id, kind = entry.kind, tier = entry.tier, amount = amount, stored = amount }
		if entry.kind == "ore" or entry.kind == "shiny" then
			local room = math.max(capacity - data.backpackCount, 0)
			local stored = math.min(amount, if entry.kind == "shiny" then room else room - reserved)
			if entry.kind == "shiny" then
				reserved -= stored
			end
			result.stored = stored
			if stored > 0 then
				local bag = data.backpack[key] or { normal = 0, shiny = 0, value = value }
				data.backpack[key] = bag
				if entry.kind == "shiny" then
					bag.shiny += stored
					shinies += stored
				else
					bag.normal += stored
				end
				data.backpackCount += stored
				gained += stored
			end
		elseif entry.kind == "tuercas" then
			amount = math.max(math.floor(amount * legacy.tuercas), 1)
			result.amount, result.stored = amount, amount
			data.tuercas += amount
		elseif entry.kind == "ticket" then
			data.tickets += amount
		end
		shown[i] = result
	end
	local albumNew = false
	if gained > 0 and def.rare and not data.album[def.id] then
		data.album[def.id] = true
		albumNew = true
	end
	remotes.Drops:FireClient(player, {
		ore = def.id, color = def.color, value = value, position = rock:GetAttribute("SpawnPos") or rock.Position,
		rarity = rarityOf(fieldId, def) or 1, album = albumNew, full = data.backpackCount >= capacity, results = shown,
		nivel = rock:GetAttribute("Fila") or 1,
	})
	if gained == 0 and data.backpackCount >= capacity then
		GameService.notify(player, "¡Mochila llena! Pulsa VENDER para vaciarla")
	elseif gained > 0 then -- mineral nuevo, raro del álbum o brillante: tarjeta de revelación
		VeinService.discovered(player, data, rock, def, albumNew, shinies)
	end
	if shinies > 0 then
		MissionService.event(player, data, "shiny", { zone = fieldId, amount = shinies })
	end
	if not rock:GetAttribute("OwnerId") then
		local plaza = rock:GetAttribute("Starter") == true -- piedra de bienvenida: no suma en las metas de la parcela
		MissionService.progress(player, data, fieldId, "break", nil, nil, plaza, rock:GetAttribute("Fila"))
		MissionService.progress(player, data, fieldId, "ore", def.id, nil, plaza)
	end
end

local tallando: { [Player]: boolean } = {} -- a quién se le debe el cambio por el taladro con la broca buena
local function giveDrill(player, cambio: boolean?)
	local data = DataService.get(player)
	if not data then
		return
	end
	local enMano = not cambio -- al cambiarlo solo se equipa si lo llevaba en la mano
	for _, container in { player:FindFirstChild("Backpack"), player.Character } do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and item:GetAttribute("DrillId") then
					enMano = enMano or container == player.Character
					item:Destroy()
				end
			end
		end
	end
	local tool = Models.drillTool(Drills[data.drill])
	if Skins.owned(data, data.skin) then
		Models.applySkin(tool, Skins.byId[data.skin])
	end
	tool.Parent = player:WaitForChild("Backpack")
	-- Equiparlo directamente para que se pueda taladrar sin pulsar 1.
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and enMano then
		humanoid:EquipTool(tool)
	end
	-- Con el servidor recién arrancado la broca aún se está tallando (Shared/BrocaHelicoidal) y el taladro sale con la de
	-- reserva. Se da ya, para que nadie se quede con las manos vacías, y se cambia por el bueno en cuanto esté.
	if not tallando[player] and not ReplicatedStorage:FindFirstChild("BrocasTalladas") then
		tallando[player] = true
		task.spawn(function()
			local lista = ReplicatedStorage:WaitForChild("BrocasTalladas", 30)
			tallando[player] = nil
			if lista and player.Parent then
				giveDrill(player, true)
			end
		end)
	end
end

GameService.giveDrill = giveDrill -- MonetizationService: al conseguir o perder un aspecto

-- Quien se cae vuelve al principio de la región en la que estaba.
local function rescue(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(MapService.rescueCFrame(root.Position))
	end
end

-- weakHit = el golpe ha dado en el punto débil (solo cuenta si la roca tiene uno).
-- Solo en Studio: por qué no ha contado un golpe (atributos GolpesOk y Rechazo_<motivo> del jugador).
local function tally(player, reason)
	if IS_STUDIO then
		local name = if reason then "Rechazo_" .. reason else "GolpesOk"
		player:SetAttribute(name, (player:GetAttribute(name) or 0) + 1)
	end
end

local function pica(player, rock, weakHit)
	local data = DataService.get(player)
	if not data then
		return
	end
	if player:GetAttribute("MecaMontado") then -- montado pica el meca (MecaMina), no la herramienta: no se suman
		tally(player, "meca")
		return
	end
	if typeof(rock) ~= "Instance" or not rock:IsA("BasePart") or not rock:HasTag("Rock") then
		tally(player, "agotada")
		return
	end
	local now = os.clock()
	local rhythm = cadence[player]
	if not rhythm then
		rhythm = DrillReach.cadence()
		cadence[player] = rhythm
	end
	if not DrillReach.spend(rhythm, now, Formulas.hitsPerSecond(data)) then
		tally(player, "ritmo")
		return
	end

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not DrillReach.counts(root.Position, rock) then
		tally(player, "lejos")
		return
	end
	local fieldId = rock:GetAttribute("FieldId")
	local ownerId = rock:GetAttribute("OwnerId")
	local lucky = rock:GetAttribute("Lucky") == true
	if ownerId then
		if ownerId ~= player.UserId then
			tally(player, "ajena")
			GameService.notify(player, if lucky then "Este Bloque de la Suerte es de otro jugador" else "Esta mina es de otro jugador")
			return
		end
	elseif not Formulas.fieldUnlocked(data, fieldId) then
		tally(player, "cerrada")
		GameService.notify(player, Parcelas.ON and Regiones.texto(data, fieldId) or "Esta zona está cerrada: mira lo que pide su puerta")
		return
	end
	-- Mochila llena: el taladro no pica (antes rompía la roca y tiraba lo que soltaba). Un aviso
	-- cada FULL_NOTICE_GAP segundos como mucho, aunque se mantenga pulsado.
	if not lucky and not rock:GetAttribute("Megaveta") and data.backpackCount >= Formulas.backpackCapacity(data) then
		tally(player, "llena")
		if now - (fullNotice[player] or -math.huge) >= FULL_NOTICE_GAP then
			fullNotice[player] = now
			GameService.notify(player, "¡Mochila llena! Pulsa VENDER para vaciarla")
		end
		return
	end

	tally(player)
	if not lucky then
		local rockId = rock:GetAttribute("RockId")
		local seen = lastRock[player]
		if not seen or seen.id ~= rockId or seen.field ~= fieldId then
			lastRock[player] = { field = fieldId, id = rockId }
		end
	end
	local power = Formulas.power(data) * MechanicsService.hitMultiplier(player, data, rock, weakHit)
	-- Piezas del taladro reliquia (Config/Legacy): golpe doble, crítico, onda y cadena.
	local legacy = Legacy.effects(data)
	local roll = math.random()
	if roll < legacy.crit then
		power *= 3
	elseif roll < legacy.crit + legacy.double then
		power *= 2
	end
	local position = rock.Position
	local def, value = GameService.damageRock(rock, power, player)
	if def then
		GameService.collect(player, data, rock, def, value)
	end
	local splash, radius = 0, 0
	if legacy.wave > 0 then
		data.legacy.hits += 1
		if data.legacy.hits >= 12 then
			data.legacy.hits = 0
			splash, radius = power * legacy.wave, 16
			remotes.LegacyFx:FireClient(player, "wave", position)
		end
	end
	if def and legacy.chain > 0 and splash == 0 then
		splash, radius = power * legacy.chain, -18 -- negativo = solo la más cercana
	end
	if splash > 0 then
		local nearest, best = nil, math.abs(radius)
		for _, other in CollectionService:GetTagged("Rock") do
			if other ~= rock and other:GetAttribute("FieldId") == fieldId and other:GetAttribute("OwnerId") == ownerId then
				local distance = (other.Position - position).Magnitude
				if radius > 0 and distance <= radius then
					local d2, v2 = GameService.damageRock(other, splash, player)
					if d2 then
						GameService.collect(player, data, other, d2, v2)
						def = def or d2
					end
				elseif radius < 0 and distance < best then
					nearest, best = other, distance
				end
			end
		end
		if nearest then
			remotes.LegacyFx:FireClient(player, "chain", position, nearest.Position)
			local d2, v2 = GameService.damageRock(nearest, splash, player)
			if d2 then
				GameService.collect(player, data, nearest, d2, v2)
			end
		end
	end
	if def then
		GameService.sync(player)
	end
end

-- Lo que pica el jugador, a mano o subido a su meca, cuenta como suyo en la fila de la mina (MinaNiveles).
function GameService.enPersona(player, golpe, ...)
	enPersona = player
	local ok, err = pcall(golpe, ...)
	enPersona = nil
	if not ok then
		error(err, 0)
	end
end

local function onDrill(player, rock, weakHit)
	GameService.enPersona(player, pica, player, rock, weakHit)
end

-- Capas que ha picado él mismo en la mina que toca (Config/Regiones). Al juntar las seis se mira si ya puede pasar.
local function aporta(player, zona, cuanto)
	local data = DataService.get(player)
	if not data or data.zones ~= zona or not Fields[zona + 1] then
		return -- las de antes ya cuentan enteras, y en la última no hay más que abrir
	end
	local antes, ahora = Regiones.sumar(data, zona, cuanto)
	player:SetAttribute("MisCapas", math.floor(ahora * 20 + 1e-6) / 20) -- de 5 en 5 centésimas: no cambia en cada golpe
	if math.floor(ahora) == math.floor(antes) then
		return
	end
	if ahora >= Regiones.CAPAS then
		MissionService.tryUnlock(player, data)
		if data.zones == zona then
			GameService.notify(player, "¡Seis capas! " .. (Regiones.texto(data, zona + 1) or ""))
		end
	end
	GameService.sync(player)
end

-- Venta de la mochila. Tres vías llegan aquí: el ProximityPrompt de cada mostrador, la
-- alfombra SellPad (Touched) y el remoto Request "Sell". Las tres pasan por trySell, que
-- comprueba en el servidor que el personaje está vivo y junto a un puesto: Touched y el
-- prompt los dispara el cliente, así que no bastan solos.
local SELL_MARGIN = 8 -- holgura por el retraso del personaje
local SELL_REACH_MIN = 26 -- el alcance que ya tenía handlers.Sell
local SELL_MIN_INTERVAL = 0.25 -- como mucho 4 intentos de venta por segundo y jugador
local EMPTY_NOTICE_INTERVAL = 2 -- el aviso de mochila vacía, como mucho cada 2 s
local AFTER_SALE_QUIET = 4 -- tras vender, la alfombra no dice «mochila vacía» al seguir pisándola
local SELL_TEXT = {
	empty = "Tu mochila está vacía: ¡pica rocas!",
	far = "Ve a un puesto de VENDER",
	loading = "Tus datos aún se están cargando",
	error = "No se pudo vender; tu mochila sigue intacta",
}
local sellSpots = {} -- [BasePart] = true: mostradores, alfombra y aros donde se vende
local sellState = setmetatable({}, { __mode = "k" }) -- [player] = { last, notice }

local function spotReach(spot)
	local prompt = spot:FindFirstChildOfClass("ProximityPrompt")
	local base = if prompt then prompt.MaxActivationDistance else math.max(spot.Size.X, spot.Size.Y, spot.Size.Z) / 2
	-- Los puestos de dentro de la mina llevan «Alcance»: se vende desde cualquier sitio de la planta.
	return math.max(base + SELL_MARGIN, SELL_REACH_MIN, tonumber(spot:GetAttribute("Alcance")) or 0)
end

local function nearSellSpot(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local p = root.Position
	for spot in sellSpots do
		if not spot.Parent then
			sellSpots[spot] = nil -- puesto borrado del mapa
		else
			local o = spot.Position
			if SellLogic.withinReach(p.X - o.X, p.Y - o.Y, p.Z - o.Z, spotReach(spot)) then
				return true
			end
		end
	end
	return false
end

GameService.nearSellSpot = nearSellSpot

-- Devuelve true y las monedas cobradas, o false y el motivo (clave de SELL_TEXT o "busy").
local function trySell(player)
	local data = DataService.get(player)
	if not data then
		return false, "loading"
	end
	local state = sellState[player]
	if not state then
		state = { last = -math.huge, notice = -math.huge }
		sellState[player] = state
	end
	if (data.backpackCount or 0) <= 0 and next(data.backpack or {}) == nil then
		return false, "empty"
	end
	local now = os.clock()
	if now - state.last < SELL_MIN_INTERVAL then
		return false, "busy"
	end
	if not nearSellSpot(player) then
		return false, "far"
	end
	state.last = now
	-- Copia y vacía primero, paga después: entre take y addCoins no se cede el turno, así que
	-- otra petición que llegue ya encuentra la mochila vacía y no cobra dos veces.
	local sale, reason = SellLogic.take(data, Formulas.SHINY_MULTIPLIER)
	if not sale then
		if reason == "invalid" then
			warn("[Venta] mochila con valor no finito, no se vende:", player.UserId)
			return false, "error"
		end
		return false, reason
	end
	local paid = 0
	if sale.total > 0 then
		local ok, result = pcall(GameService.addCoins, player, data, sale.total * Formulas.sellBonus(data))
		if not ok then
			SellLogic.restore(data, sale) -- el pago falló: la mochila vuelve entera
			warn("[Venta] no se pudo pagar, mochila devuelta:", player.UserId, result)
			return false, "error"
		end
		paid = result
	end
	if sale.bad > 0 then
		warn("[Venta] entradas dañadas de la mochila sin pagar:", player.UserId, sale.bad)
	end
	-- Lo que viene después ya no puede deshacer el cobro ni devolver la mochila.
	if paid > 0 then
		local ok, err = pcall(Onboarding.log, player, data, "first_sale")
		if not ok then
			warn("[Venta] Onboarding:", err)
		end
		ok, err = pcall(MissionService.event, player, data, "sell", { amount = paid })
		if not ok then
			warn("[Venta] misiones:", err)
		end
		remotes.Sold:FireClient(player, paid)
	end
	return true, paid
end

-- Texto para el jugador. El de mochila vacía va limitado para que la alfombra no lo repita.
local function sellNotice(player, reason)
	local text = SELL_TEXT[reason]
	if reason == "empty" then
		local state = sellState[player]
		local now = os.clock()
		if not state or now - state.notice < EMPTY_NOTICE_INTERVAL or now - state.last < AFTER_SALE_QUIET then
			return nil
		end
		state.notice = now
	end
	return text
end

-- Venta desde el mundo (prompt, alfombra o aro). Devuelve true y lo cobrado, o false y el motivo.
function GameService.sell(player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent ~= Players then
		return false, "invalid"
	end
	local ok, result = trySell(player)
	if ok then
		GameService.sync(player)
	else
		-- Lejos desde el mundo solo pasa con retraso o trampas: sin aviso.
		local text = result ~= "far" and sellNotice(player, result)
		if text then
			GameService.notify(player, text)
		end
	end
	return ok, result
end

-- Convierte una pieza en sitio de venta. Con ProximityPrompt vende al pulsarlo; sin él, al
-- pisarla (alfombra, aros). Para puestos nuevos del mapa; llamarla dos veces no duplica nada.
function GameService.bindSellPoint(part)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or sellSpots[part] then
		return false
	end
	sellSpots[part] = true
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(GameService.sell)
	else
		part.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player then
				GameService.sell(player)
			end
		end)
	end
	return true
end

local handlers = {}

-- Taladro y mejoras: un toque, un cobro (josemi, 25-12: con 960 monedas, dos toques en «COMPRAR 60» cobraban 60 y 900).
-- El taller manda lo que enseñaba el botón: drillId y visto = { precio }; en las mejoras, kind y visto = { precio, nivel }.
-- Solo se cobra eso. Si ya está comprado (segundo toque) o falta algo, ni cobra ni riñe: onRequest manda el estado de ahora.
function handlers.Drill(player, data, drillId, visto)
	local nextDrill = Drills[data.drill + 1]
	if not nextDrill then
		return false, "Ya tienes el mejor taladro (¡pronto más!)", { motivo = "cerrado" }
	elseif drillId ~= nextDrill.id or type(visto) ~= "table" then
		return false, nil, { motivo = "repetida" }
	end
	local wrong, info = Compra.revisar(visto, nextDrill.price, data.coins)
	if wrong then
		return false, wrong, info
	end
	data.coins -= nextDrill.price
	data.drill = nextDrill.id
	for kind in data.upgrades do
		if not (Upgrades[kind] and Upgrades[kind].keep) then -- Mochila y Suerte se conservan
			data.upgrades[kind] = 0
		end
	end
	giveDrill(player)
	if nextDrill.id == 2 then
		Onboarding.log(player, data, "first_drill")
	end
	GameService.notify(player, "¡Nuevo taladro: " .. nextDrill.name .. "!")
	MissionService.tryUnlock(player, data)
	return true
end

function handlers.Upgrade(player, data, kind, visto)
	if type(kind) ~= "string" or not Upgrades[kind] then
		return false
	end
	local cost = Formulas.upgradeCost(data, kind)
	if not cost then
		return false, if (data.upgrades[kind] or 0) < Upgrades[kind].maxLevel then "Compra el siguiente taladro para seguir subiéndola" else "Nivel máximo", { motivo = "cerrado" }
	elseif type(visto) ~= "table" or visto.nivel ~= (data.upgrades[kind] or 0) then
		return false, nil, { motivo = "repetida" }
	end
	local wrong, info = Compra.revisar(visto, cost, data.coins)
	if wrong then
		return false, wrong, info
	end
	data.coins -= cost
	data.upgrades[kind] = (data.upgrades[kind] or 0) + 1
	if kind == "Botas" then
		GameService.applyWalkSpeed(player, data)
	end
	MissionService.tryUnlock(player, data)
	return true
end

-- Velocidad al andar del personaje (modo parcelas: base + Botas). Sin modo parcelas, la de siempre.
function GameService.applyWalkSpeed(player, data)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and data then
		humanoid.WalkSpeed = if Parcelas.ON then Formulas.walkSpeed(data) else WALK_SPEED
	end
end

-- visto = { precio = lo que ponía el botón }: abrir una parcela cambia los precios, y con la tienda abierta se
-- anunciaban 44 y se cobraban 180 (josemi, 25-12). Si ya no cuesta eso no se cobra nada: se refresca y se vuelve a pedir.
function handlers.BuyMiner(player, data, minerId, visto)
	if type(minerId) == "table" then -- también vale { id, precio } en un argumento
		minerId, visto = minerId.id, minerId
	end
	local def = type(minerId) == "string" and Formulas.minerDef(minerId)
	if not def or not Formulas.minerForSale(data, def) then
		return false, nil, { motivo = "cerrado" }
	end
	local price = Formulas.minerPrice(def, data)
	-- visto.tengo = cuántos de ese tipo enseñaba la tienda: el reintento de una compra que sí entró no compra otro.
	if type(visto) == "table" and visto.tengo ~= nil and visto.tengo ~= (data.miners[def.id] or 0) + (data.stored[def.id] or 0) then
		require(script.Parent.MinerService).pushState(player, true)
		return false, nil, { motivo = "repetida" }
	end
	local wrong, info = Compra.revisar(visto, price, data.coins)
	if wrong then
		if info.motivo == "precio" then
			require(script.Parent.MinerService).pushState(player, true)
		end
		return false, wrong, info
	end
	-- Con el equipo lleno releva a otro, con su nivel, si así gana más el equipo entero; ese descansa en el almacén. Si no
	-- mejora, solo se vende para la colección (visto.coleccion, que manda la tienda tras avisar) y va él al almacén.
	local rests, shelf = nil, false
	if Formulas.minerCount(data) >= Formulas.mineSlots(data) then
		rests = RobotWork.weakest(data, def.id)
		if not rests then
			shelf = type(visto) == "table" and visto.coleccion == true and (data.miners[def.id] or 0) + (data.stored[def.id] or 0) == 0
			if not shelf then
				return false, "Con ese no ganarías más: haz sitio para otro", { motivo = "lleno" }
			end
		end
	end
	data.coins -= price
	if rests then
		RobotWork.relieve(data, rests, def.id)
	elseif shelf then
		data.stored[def.id] = 1
	else
		data.miners[def.id] = (data.miners[def.id] or 0) + 1
	end
	minerChanged:Fire(player)
	MissionService.tryUnlock(player, data) -- el paso «hazte un robot» de Bujía se cobra al momento
	if rests then
		return true, "¡" .. def.name .. " sale a trabajar! " .. Miners.byId[rests].name .. " descansa"
	end
	return true, if shelf then "¡" .. def.name .. ", a tu colección! Descansa en el almacén" else "¡" .. def.name .. " ya trabaja para ti!"
end

-- Subir de nivel un robot ahora cuesta tuercas: lo hace MissionService (remote "Robots").

-- arg = { id = robot, follow = true|false }: uno más te acompaña o uno vuelve a la mina.
function handlers.SetFollower(player, data, arg)
	local def = type(arg) == "table" and type(arg.id) == "string" and Formulas.minerDef(arg.id)
	if not def then
		return false
	end
	local following = data.followers[def.id] or 0
	if arg.follow == true then
		if following >= (data.miners[def.id] or 0) then
			return false, "No tienes más robots de ese tipo en la mina"
		end
		if Formulas.escortCount(data) >= Formulas.maxEscorts(data) then
			return false, "Ya te acompañan todos los que puedes llevar"
		end
		data.followers[def.id] = following + 1
	else
		if following == 0 then
			return false
		end
		data.followers[def.id] = following - 1
	end
	minerChanged:Fire(player)
	return true
end

-- Pone un aspecto de broca comprado, o lo quita con "".
function handlers.SetSkin(player, data, skinId)
	if type(skinId) ~= "string" or skinId == data.skin or (skinId ~= "" and not Skins.owned(data, skinId)) then
		return false
	end
	data.skin = skinId
	giveDrill(player)
	return true
end

function handlers.UpgradeMine(player, data, kind, visto)
	if type(kind) == "table" then
		kind, visto = kind.id, kind
	end
	if type(kind) ~= "string" or not Mine.upgrades[kind] then
		return false
	end
	local cost = Formulas.mineUpgradeCost(data, kind)
	if not cost then
		return false, "Nivel máximo"
	end
	-- visto = { precio, sitio }: solo se cobra lo que enseñaba el botón. Sin precio no se cobra nada (josemi, 25-12), y un
	-- sitio que no es el siguiente ya lo compró el primer toque.
	if kind == "Slots" and type(visto) == "table" and visto.sitio ~= nil and visto.sitio ~= Formulas.mineSlots(data) + 1 then
		return false, nil, { motivo = "repetida" }
	end
	local wrong, info = Compra.revisar(visto, cost, data.coins)
	if wrong then
		return false, wrong, info
	end
	data.coins -= cost
	data.mine[kind] += 1
	if kind == "Level" then
		PlotService.refresh(player)
		return true, "¡Tu mina sube al nivel " .. data.mine.Level + 1 .. "!"
	elseif kind == "Slots" then
		-- Con robots parados en el almacén, uno ocupa el sitio nuevo él solo: el mismo que anunciaba la tienda.
		local best = RobotWork.suplente(data)
		if best then
			data.stored[best] -= 1
			data.miners[best] = (data.miners[best] or 0) + 1
			minerChanged:Fire(player)
			return true, "¡" .. Formulas.minerDef(best).name .. " sale a trabajar!"
		end
		return true, "¡Ya cabe otro robot!"
	end
	return true
end

-- Vender con el botón (Request "Sell"). onRequest ya avisa y manda el estado.
function handlers.Sell(player)
	local ok, result = trySell(player)
	if ok then
		return true
	end
	return false, sellNotice(player, result)
end

function handlers.LeaveCart(player)
	CartService.leave(player.Character)
	return true
end

local function openChest(player, chest)
	local data = DataService.get(player)
	local field = Fields[chest:GetAttribute("Chest")]
	local key = tostring(field.id)
	if not data or not Formulas.fieldUnlocked(data, field.id) then
		return
	end
	if data.chests[key] then
		GameService.notify(player, "Ya abriste este cofre")
		return
	end
	data.chests[key] = true
	local coins = GameService.addCoins(player, data, math.max(Drills[math.min(field.id + 1, #Drills)].price * CHEST_REWARD, 25))
	GameService.notify(player, "¡Cofre escondido! +" .. NumberFormat(coins) .. " monedas")
	GameService.sync(player)
end

-- visto: el precio que enseñaba el botón (Shared.Compra). Contesta ok, texto, info.
GameService.DE_VIAJE = "Estás de viaje: prueba otra vez al llegar"
local function onRequest(player, action, arg, visto)
	local data = DataService.get(player)
	local handler = type(action) == "string" and handlers[action]
	if not data or not handler then
		return false
	elseif not DataService.abierta(player) then -- ya se ha guardado para irse: lo que cobrara o diera aquí se perdería
		GameService.notify(player, GameService.DE_VIAJE)
		return false, GameService.DE_VIAJE
	end
	local success, message, info = handler(player, data, arg, visto)
	if message then
		GameService.notify(player, message)
	end
	GameService.syncNow(player) -- el cliente espera el resultado de su compra
	MissionService.sync(player) -- robots que te siguen, taladro, nivel de mina...
	return success, message, info
end

local function onPlayerAdded(player)
	local data = DataService.load(player)
	if not data then
		return
	end
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "Monedas"
	coins.Parent = stats
	local power = Instance.new("NumberValue")
	power.Name = "Potencia"
	power.Parent = stats
	stats.Parent = player

	PlotService.assign(player)
	local function onCharacter(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			-- Modo parcelas: más rápido andando, sin carretilla (josemi, 19-12).
			humanoid.WalkSpeed = if Parcelas.ON then Formulas.walkSpeed(DataService.get(player) or { upgrades = {} }) else WALK_SPEED
		end
		if Parcelas.ON and Parcelas.START_IN_FIELD then
			task.spawn(function()
				require(script.Parent.TravelService).startInField(player, character)
			end)
		end
		task.wait(0.2)
		giveDrill(player)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	MissionService.playerLoaded(player, data) -- antes de los robots: convierte datos viejos
	minerChanged:Fire(player)
	MissionService.tryUnlock(player, data)
	GameService.sync(player)
end

function GameService.start()
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in { "Drill", "State", "Notify", "Sold", "RockBroken", "OpenShop", "LegacyFx", "Drops" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	local request = Instance.new("RemoteFunction")
	request.Name = "Request"
	request.Parent = folder
	folder.Parent = ReplicatedStorage
	remotes = {}
	for _, child in folder:GetChildren() do
		remotes[child.Name] = child
	end
	GameService.remotes = remotes
	remotes.State.OnServerEvent:Connect(function(player, mode)
		if mode == "cacheMinersV1" and not robotCache[player] then
			robotCache[player] = { expires = 0 }
		elseif mode == "ready" and not readySent[player] and DataService.get(player) then
			-- (sin datos aún no hace falta: el primer envío llegará con todos escuchando)
			-- El cliente avisa cuando todos sus controladores escuchan. El primer estado llega
			-- antes y solo lo recibe el primero que se conectó (DrillController): sin esto, el HUD
			-- y la guía se quedaban vacíos hasta el primer cambio. Una vez por jugador.
			readySent[player] = true
			-- Fuerza una foto completa sin perder la capacidad que ya anunció el HUD.
			if robotCache[player] then
				robotCache[player].expires = 0
			end
			GameService.syncNow(player)
			MissionService.syncNow(player)
		end
	end)

	game:GetService("RunService").Heartbeat:Connect(flushSync)
	remotes.Drill.OnServerEvent:Connect(onDrill)
	remotes.Request.OnServerInvoke = onRequest

	MissionService.start(GameService)
	MechanicsService.start(GameService)
	LuckyService.start(GameService)
	MinaNiveles.aporta = aporta
	MinaNiveles.mudada = LuckyService.mudado
	VentaRobotsService.start(GameService)

	-- Tiendas de la plaza, puestos de venta de las regiones y cofres.
	-- Todas las tiendas (plaza y campamento del Bosque), no solo la que usan los viajes.
	local counters = MapService.shopCounters
	if not counters or #counters == 0 then
		counters = {}
		for key, part in MapService.shops do
			table.insert(counters, { key = key, part = part })
		end
	end
	for _, shop in counters do
		local key = shop.key
		shop.part:FindFirstChildOfClass("ProximityPrompt").Triggered:Connect(function(player)
			remotes.OpenShop:FireClient(player, key, shop.part:GetAttribute("AbrirEn"))
		end)
	end
	for _, counter in MapService.sellPoints do
		GameService.bindSellPoint(counter)
	end
	for _, chest in MapService.chests do
		chest:FindFirstChildOfClass("ProximityPrompt").Triggered:Connect(function(player)
			openChest(player, chest)
		end)
	end
	for _, pad in MapService.sellPads or { MapService.sellPad } do
		GameService.bindSellPoint(pad)
	end

	-- Taller de cada mina: solo para su dueño. En el modo parcelas abre la ventana ROBOTS por MI MINA.
	for _, plot in MapService.plots do
		plot.prompt.Triggered:Connect(function(player)
			if PlotService.ownerOf(plot.id) == player then
				if Parcelas.ON then
					remotes.OpenShop:FireClient(player, "Miners", "mina")
				else
					remotes.OpenShop:FireClient(player, "Mine")
				end
			else
				GameService.notify(player, "Esta mina no es la tuya")
			end
		end)
	end

	-- Quien cae al mar o a la playa vuelve a tierra.
	for _, part in MapService.water do
		part.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			local now = os.clock()
			if player and (not lastRescue[player] or now - lastRescue[player] > 1.5) then
				lastRescue[player] = now
				rescue(player)
			end
		end)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		cadence[player] = nil
		lastRock[player] = nil
		fullNotice[player] = nil
		lastRescue[player] = nil
		syncDirty[player] = nil
		lastSync[player] = nil
		robotCache[player] = nil
		readySent[player] = nil
		LuckyService.release(player) -- antes de guardar: un bloque sin romper vuelve la próxima vez
		PlotService.release(player)
		DataService.release(player)
	end)
end

return GameService
