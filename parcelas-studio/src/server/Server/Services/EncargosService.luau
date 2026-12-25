-- Encargos de exploración (Config/Encargos), en el servidor: elegir uno, contar lo que se hace, cobrar una vez y dar
-- la pista. Lo arranca MissionService, que también le pasa los avisos («break», «ore», «mechanic») y lleva su estado
-- al cliente dentro de QuestState. No escucha a nadie más ni toca otros datos que los suyos.
-- data.encargos = { v = 1, hechos = { [id] = true }, curso = { [id] = { paso, cuenta } }, activo = id, biomas = { ["3"] = true } }
-- No se borra con el relevo ni al renacer: son sitios y cosas que ya se han descubierto.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Encargos = require(Shared.Config.Encargos)
local Fields = require(Shared.Config.Fields)
local Legacy = require(Shared.Config.Legacy)
local Parcelas = require(Shared.Config.Parcelas)
local Quests = require(Shared.Config.Quests)
local NumberFormat = require(Shared.NumberFormat)
local DataService = require(script.Parent.DataService)

local EncargosService = {}
local GameService, MissionService -- llegan en start: MissionService nos requiere a nosotros
EncargosService.GUIA = 4 -- pasos de Bujía que son la guía: hasta acabarlos solo manda ella
EncargosService.PISTA = 3.5 -- s entre el aviso del premio y la pista

local function tabla(value)
	return if type(value) == "table" then value else {}
end

-- La parte de los datos que es nuestra, completa y sin restos (partidas antiguas o encargos que ya no existen).
function EncargosService.estado(data)
	local e = tabla(data.encargos)
	data.encargos = e
	e.v = 1
	e.hechos, e.curso, e.biomas = tabla(e.hechos), tabla(e.curso), tabla(e.biomas)
	if e.activo and (not Encargos.byId[e.activo] or e.hechos[e.activo]) then
		e.activo = nil
	end
	return e
end

-- Se ofrecen al acabar la guía de Bujía (o con un taladro que ya la deja atrás): una sola orden a la vez.
function EncargosService.abierto(data): boolean
	if not Parcelas.ON then
		return false
	end
	local bujia = type(data.quests) == "table" and data.quests.Bujia
	return (bujia and (tonumber(bujia.step) or 1) > EncargosService.GUIA) or data.drill >= 3
end

-- El elegido y su paso, o nil si no hay o su zona está cerrada (tras un relevo): entonces espera, no se pierde.
local function actual(data)
	local e = EncargosService.estado(data)
	local def = e.activo and Encargos.byId[e.activo]
	if not def or def.bioma > data.zones then
		return nil
	end
	local curso = tabla(e.curso[def.id])
	curso[1] = math.clamp(math.floor(tonumber(curso[1]) or 1), 1, #def.pasos)
	curso[2] = math.max(math.floor(tonumber(curso[2]) or 0), 0)
	e.curso[def.id] = curso
	return def, curso, def.pasos[curso[1]]
end

local function atributos(player, data)
	local e = EncargosService.estado(data)
	local n = 0
	for _ in e.hechos do
		n += 1
	end
	player:SetAttribute("EncargoId", e.activo)
	player:SetAttribute("EncargosHechos", n)
end

-- Biomas con todos sus encargos hechos. Los 12 dan el robot mítico de los personajes (MissionService.checkMythics).
function EncargosService.completos(data): number
	local n = 0
	for _ in EncargosService.estado(data).biomas do
		n += 1
	end
	return n
end

local function termina(player, data, def)
	local e = EncargosService.estado(data)
	-- Primero se apunta y después se paga: un aviso que llegue en medio no lo cobra otra vez.
	e.hechos[def.id], e.curso[def.id], e.activo = true, nil, nil
	local coins, tuercas = Encargos.premio(def)
	coins = GameService.addCoins(player, data, coins)
	tuercas = math.floor(tuercas * Legacy.effects(data).tuercas)
	data.tuercas += tuercas
	MissionService.addXp(player, data, 20 + 5 * def.bioma)
	GameService.notify(player, string.format("¡Encargo hecho! Premio: %s monedas y %d tuercas", NumberFormat(coins), tuercas))
	local quien = Quests.byId[Encargos.QUIEN[def.bioma]]
	e.pista = def.id
	task.delay(EncargosService.PISTA, function()
		if player.Parent then
			GameService.notify(player, (quien and quien.name or "Pista") .. ": " .. def.pista)
		end
	end)
	local key = tostring(def.bioma)
	if not e.biomas[key] and Encargos.completo(def.bioma, e.hechos) then
		e.biomas[key] = true
		data.tickets += Encargos.VALES
		GameService.notify(player, "¡" .. Fields[def.bioma].name .. ", completa! Premio: 1 vale de geoda")
	end
	atributos(player, data)
	GameService.sync(player)
end

-- Suma al paso actual y, si se cumple, pasa al siguiente o paga. Devuelve si ha cambiado algo.
local function suma(player, data, amount)
	local def, curso, paso = actual(data)
	if not def or amount <= 0 then
		return false
	end
	curso[2] += amount
	if curso[2] >= (paso.n or 1) then
		if curso[1] >= #def.pasos then
			termina(player, data, def)
		else
			curso[1], curso[2] = curso[1] + 1, 0
			EncargosService.vigila(player, data)
		end
	end
	return true
end

-- Lo llama MissionService con cada aviso de picar. info = { zone, ore, amount, fila }.
function EncargosService.avisa(player, data, kind, info)
	local def, _, paso = actual(data)
	return def ~= nil and suma(player, data, Encargos.suma(def, paso, kind, info))
end

------------------------------------------------------------------ PASOS DE IR A UN SITIO
-- Solo se mira a quien tiene uno, dos veces por segundo; sin nadie, no hay bucle. Vale igual si ya
-- estaba en el sitio al elegirlo. Se mide aquí, con el personaje del servidor, salvo que Exploración ya lo diga.
local caminantes, andando = {}, false

local function haLlegado(player, sitio)
	-- Si está Exploración, vale su palabra: así «Sube al mirador» se cumple arriba, a la vez que se descubre.
	if sitio.clave and ReplicatedStorage:FindFirstChild("Exploracion") then
		return player:GetAttribute("EnSitio") == sitio.clave
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or player:GetAttribute("Viajando") then
		return false
	end
	local away = root.Position - sitio.pos
	return math.sqrt(away.X ^ 2 + away.Z ^ 2) <= (sitio.radio or 10) + 2 and math.abs(away.Y) <= 16
end

local function vuelta()
	for player in caminantes do
		local data = player.Parent and DataService.get(player)
		local def, _, paso
		if data then
			def, _, paso = actual(data)
		end
		if not def or paso.que ~= "ir" then
			caminantes[player] = nil
		else
			local sitio = Encargos.destino(def.bioma, paso.a)
			if sitio and haLlegado(player, sitio) and suma(player, data, 1) then
				MissionService.sync(player)
			end
		end
	end
end
EncargosService.vuelta = vuelta

function EncargosService.vigila(player, data)
	local def, _, paso = actual(data)
	caminantes[player] = if def and paso.que == "ir" then true else nil
	if andando or next(caminantes) == nil then
		return
	end
	andando = true
	task.spawn(function()
		while next(caminantes) ~= nil do
			task.wait(0.5)
			local ok, err = pcall(vuelta)
			if not ok then
				warn("[EncargosService]", err)
			end
		end
		andando = false
	end)
end

------------------------------------------------------------------ ELEGIR Y DEJAR
-- Cambiar es gratis y lo hecho en cada uno se guarda.
function EncargosService.elige(player, data, id): (boolean, string?)
	local e = EncargosService.estado(data)
	local def = type(id) == "string" and Encargos.byId[id]
	if not def or not EncargosService.abierto(data) or e.hechos[id] then
		return false
	elseif def.bioma > data.zones then
		return false, "Primero abre " .. Fields[def.bioma].name
	elseif not Encargos.posible(def) then
		return false, "Ese encargo no se puede hacer ahora"
	end
	e.activo = id
	actual(data)
	atributos(player, data)
	EncargosService.vigila(player, data)
	MissionService.sync(player)
	return true
end

function EncargosService.deja(player, data): boolean
	EncargosService.estado(data).activo = nil
	caminantes[player] = nil
	atributos(player, data)
	MissionService.sync(player)
	return true
end

-- Lo que ve el cliente (QuestState.encargos). nil = todavía no se ofrecen.
function EncargosService.snapshot(data)
	if not EncargosService.abierto(data) then
		return nil
	end
	local e = EncargosService.estado(data)
	local def, curso = actual(data)
	local hangar = Encargos.destino(1, "hangar")
	return {
		hangar = hangar and hangar.pos, -- el cliente puede no tener cargada esa parte del mapa
		activo = def and def.id, paso = curso and curso[1], cuenta = curso and curso[2],
		hechos = e.hechos, curso = e.curso, pista = e.pista,
	}
end

function EncargosService.playerLoaded(player, data)
	atributos(player, data)
	EncargosService.vigila(player, data)
end

-- El tablón de cada parcela abre sus encargos. Se busca por nombre: si el mapa lo mueve, sigue valiendo.
local function tablones()
	local map = workspace:FindFirstChild("Map")
	for bioma, field in Fields do
		local model = map and map:FindFirstChild(field.name)
		local board = model and model:FindFirstChild("Board", true)
		if board and board:IsA("BasePart") and not board:FindFirstChild("VerEncargos") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "VerEncargos"
			prompt.ActionText, prompt.ObjectText = "Ver encargos", "Tablón"
			prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0, 14, false
			prompt:SetAttribute("Bioma", bioma)
			prompt:AddTag("TablonEncargos") -- la ventana la abre el cliente (EncargosController)
			prompt.Parent = board
		end
	end
end

local ultima = {} -- última petición de cada jugador
function EncargosService.start(game_, missions)
	GameService, MissionService = game_, missions
	if not Parcelas.ON then
		return
	end
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Encargos"
	remote.OnServerInvoke = function(player, action, id)
		local data = DataService.get(player)
		if not data or os.clock() - (ultima[player] or -1) < 0.2 then
			return false
		end
		ultima[player] = os.clock()
		if action == "elige" then
			local ok, why = EncargosService.elige(player, data, id)
			if why then
				GameService.notify(player, why)
			end
			return ok
		elseif action == "deja" then
			return EncargosService.deja(player, data)
		end
		return false
	end
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		ultima[player], caminantes[player] = nil, nil
	end)
	tablones()
end

return EncargosService
