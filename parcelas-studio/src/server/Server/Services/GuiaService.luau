-- Guía de Bujía para peques (cliente: BujiaGuia). El servidor solo guarda si el jugador la saltó
-- o la terminó, para no volver a enseñarla. No da premios ni avanza nada: los pasos son la cadena
-- de misiones de Bujía (MissionService), que ya se guarda sola.
--   data.guia = { estado = "nueva" | "saltada" | "hecha" }  (sin el campo: "nueva", o "hecha" si
--   la partida ya va avanzada). Se crea al cargar; las partidas viejas no cambian en nada más.
--   Atributo GuiaBujia en el jugador: el estado, para que el cliente sepa si debe hablar.
--   Remoto ReplicatedStorage.GuiaBujia (RemoteEvent): "saltada", "hecha", "volver" o "visto:<ayuda>".
--   data.guia.vistos = { mochila = true, ... }: ayudas sueltas ya contadas (una vez en la partida).
--   Atributo GuiaVistos: esas claves separadas por comas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuiaService = {}
GuiaService.WAIT = 60 -- segundos que espera a que cargue la partida
GuiaService.GAP = 1 -- segundos entre peticiones de un jugador

GuiaService.VISTOS = { mochila = true, robotCompra = true, robotPon = true, geoda = true, combate = true, luchar = true }
-- Capítulos de la guía (Config/GuiaCapitulos). Son nuevos para todos: tampoco se dan por vistos en partidas avanzadas.
local NUEVOS = { geoda = true, luchar = true }
for _, clave in require(ReplicatedStorage:WaitForChild("Shared").Config.GuiaCapitulos).claves() do
	GuiaService.VISTOS[clave] = true
	NUEVOS[clave] = true
end

local ACTIONS = { saltada = "saltada", hecha = "hecha", volver = "nueva" }
local DataService = nil
local last = {}

-- Estado guardado de una partida. Las que ya pasaron de la segunda zona no la ven.
function GuiaService.estado(data)
	local guia = data.guia
	if type(guia) ~= "table" or (guia.estado ~= "nueva" and guia.estado ~= "saltada" and guia.estado ~= "hecha") then
		local bujia = type(data.quests) == "table" and data.quests.Bujia
		local step = type(bujia) == "table" and bujia.step or 1
		guia = { estado = if (data.zones or 1) >= 2 or step > 4 then "hecha" else "nueva" }
		data.guia = guia
	end
	if type(guia.vistos) ~= "table" then
		guia.vistos = {}
		-- Quien ya jugaba y va avanzado no necesita las ayudas sueltas, salvo las nuevas para todos (la
		-- Geoda, la lección de combate y los capítulos).
		local bujia = type(data.quests) == "table" and data.quests.Bujia
		if (data.zones or 1) >= 3 or (type(bujia) == "table" and (bujia.step or 1) > 4) then
			for key in GuiaService.VISTOS do
				guia.vistos[key] = not NUEVOS[key] or nil
			end
		end
	end
	return guia.estado
end

-- Ayudas ya contadas, para el atributo del jugador.
function GuiaService.vistos(data)
	GuiaService.estado(data)
	local list = {}
	for key in data.guia.vistos do
		if GuiaService.VISTOS[key] then
			table.insert(list, key)
		end
	end
	table.sort(list)
	return table.concat(list, ",")
end

-- Apunta una ayuda como contada. Devuelve true si la clave vale.
function GuiaService.marcar(data, action)
	local key = type(action) == "string" and string.match(action, "^visto:(%a+)$")
	if not key or not GuiaService.VISTOS[key] or type(data) ~= "table" then
		return false
	end
	GuiaService.estado(data)
	data.guia.vistos[key] = true
	return true
end

-- Aplica una petición del cliente. Devuelve el estado nuevo, o nil si no vale.
function GuiaService.apply(data, action)
	local new = type(action) == "string" and ACTIONS[action] or nil
	if not new or type(data) ~= "table" then
		return nil
	end
	GuiaService.estado(data)
	data.guia.estado = new
	return new
end

local function loaded(player)
	for _ = 1, GuiaService.WAIT * 4 do
		if player.Parent ~= Players then
			return
		end
		local data = DataService.get(player)
		if data then
			player:SetAttribute("GuiaVistos", GuiaService.vistos(data))
			player:SetAttribute("GuiaBujia", GuiaService.estado(data))
			return
		end
		task.wait(0.25)
	end
end

function GuiaService.start(dataService)
	DataService = dataService
	local remote = Instance.new("RemoteEvent")
	remote.Name = "GuiaBujia"
	remote.OnServerEvent:Connect(function(player, action)
		local now = os.clock()
		if last[player] and now - last[player] < GuiaService.GAP then
			return
		end
		last[player] = now
		local data = DataService.get(player)
		if GuiaService.marcar(data, action) then
			player:SetAttribute("GuiaVistos", GuiaService.vistos(data))
			return
		end
		local new = GuiaService.apply(data, action)
		if new then
			player:SetAttribute("GuiaBujia", new)
		end
	end)
	remote.Parent = ReplicatedStorage
	Players.PlayerAdded:Connect(function(player)
		task.spawn(loaded, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loaded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return GuiaService
