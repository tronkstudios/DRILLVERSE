-- Instala en el place abierto en Studio (modo edición) la actualización que viaja en esta carpeta.
-- Uso, en la barra de comandos de Studio, con el modelo dentro de ServerStorage:
--   require(game.ServerStorage.ActualizacionDrillverse.Instalar).instalar()
--   require(game.ServerStorage.ActualizacionDrillverse.Instalar).vias()       -- rehace la vía (viaducto)
--   require(game.ServerStorage.ActualizacionDrillverse.Instalar).deshacer()   -- lo deja como estaba
--
-- Qué hace instalar():
--   1. Por cada script de Codigo/, busca el del place por su ruta (Manifiesto).
--   2. Si el del place NO es el que había cuando se preparó la actualización (alguien lo ha
--      tocado después), NO lo pisa: lo apunta en «saltados». instalar({ forzar = true }) los pisa.
--   3. Guarda una copia del script antiguo en ServerStorage.RespaldoActualizacion y cambia su código.
--   4. Los módulos nuevos se crean; al deshacer se borran.
-- No publica, no toca DataStores ni nada fuera de los scripts de la lista. Todo queda en el
-- historial de Studio (Ctrl+Z) además del respaldo.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local package = script.Parent
local Manifest = require(package.Manifiesto)
local BACKUP = "RespaldoActualizacion"

local Installer = {}

-- Sin retornos de carro ni espacios finales: así da igual cómo guardó el archivo cada herramienta.
local function clean(source: string): string
	return (string.gsub((string.gsub(source, "\r", "")), "%s+$", ""))
end

local function checksum(source: string): (number, number)
	source = clean(source)
	local sum = 0
	for i = 1, #source do
		sum = (sum * 31 + string.byte(source, i)) % 2147483647
	end
	return sum, #source
end

local function resolve(path: string): (Instance?, Instance?, string)
	local names = string.split(path, "/")
	local current: Instance? = game:GetService(names[1])
	local parent: Instance? = nil
	for i = 2, #names do
		parent = current
		current = current and current:FindFirstChild(names[i])
	end
	return current, parent, names[#names]
end

local function setSource(target: Instance, source: string)
	local ok = pcall(function()
		game:GetService("ScriptEditorService"):UpdateSourceAsync(target, function()
			return source
		end)
	end)
	if not ok or (target :: any).Source ~= source then
		(target :: any).Source = source
	end
end

local function editOnly()
	assert(RunService:IsEdit(), "Hazlo con el juego parado (modo edición), no en Play")
end

function Installer.instalar(options)
	editOnly()
	options = options or {}
	local old = ServerStorage:FindFirstChild(BACKUP)
	assert(not old or options.forzar, "Ya hay un respaldo de una instalación anterior (ServerStorage." .. BACKUP .. "). Usa deshacer() o instalar({ forzar = true }).")
	local backup = old or Instance.new("Folder")
	backup.Name = BACKUP
	local recording = ChangeHistoryService:TryBeginRecording("Actualización DRILLVERSE")
	local changed, created, same, skipped = {}, {}, {}, {}
	for _, entry in Manifest.files do
		local carrier = package.Codigo:FindFirstChild(entry.id)
		local source = (carrier :: any).Source
		local target, parent, name = resolve(entry.path)
		if target and target:IsA("LuaSourceContainer") then
			local current = (target :: any).Source
			local sum, size = checksum(current)
			if clean(current) == clean(source) then
				table.insert(same, entry.path)
			elseif entry.base and (sum ~= entry.base[1] or size ~= entry.base[2]) and not options.forzar then
				table.insert(skipped, entry.path)
			elseif not entry.base and not options.forzar then
				table.insert(skipped, entry.path) -- se esperaba que no existiera
			else
				if not backup:FindFirstChild(entry.id) then
					local copy = Instance.new("ModuleScript")
					copy.Name = entry.id
					copy.Source = current
					copy:SetAttribute("Ruta", entry.path)
					copy.Parent = backup
				end
				setSource(target, source)
				table.insert(changed, entry.path)
			end
		elseif parent then
			local module = Instance.new("ModuleScript")
			module.Name = name
			module.Source = source
			module.Parent = parent
			local mark = Instance.new("StringValue")
			mark.Name = entry.id
			mark.Value = entry.path
			mark:SetAttribute("Nuevo", true)
			mark.Parent = backup
			table.insert(created, entry.path)
		else
			table.insert(skipped, entry.path .. " (no existe su carpeta)")
		end
	end
	backup.Parent = ServerStorage
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	print(string.format("[Actualización %s] cambiados %d · nuevos %d · ya estaban %d · saltados %d", Manifest.version, #changed, #created, #same, #skipped))
	for _, path in skipped do
		warn("  SALTADO (cambió en el place después de preparar la actualización): " .. path)
	end
	if #skipped > 0 then
		warn("  Con scripts saltados el juego puede quedar a medias: avisa antes de probar, o usa instalar({ forzar = true }) si esos cambios no importan.")
	end
	return { cambiados = changed, nuevos = created, iguales = same, saltados = skipped }
end

function Installer.deshacer()
	editOnly()
	local backup = ServerStorage:FindFirstChild(BACKUP)
	assert(backup, "No hay respaldo: no se instaló nada desde aquí")
	local recording = ChangeHistoryService:TryBeginRecording("Deshacer actualización DRILLVERSE")
	local count = 0
	for _, item in backup:GetChildren() do
		if item:IsA("ModuleScript") then
			local target = resolve(item:GetAttribute("Ruta"))
			if target then
				setSource(target, item.Source)
				count += 1
			end
		elseif item:IsA("StringValue") and item:GetAttribute("Nuevo") then
			local target = resolve(item.Value)
			if target then
				target:Destroy()
				count += 1
			end
		elseif item.Name == "Vagonetas" then -- la vía antigua
			local map = workspace:FindFirstChild("Map")
			local new = map and map:FindFirstChild("Vagonetas")
			if new then
				new:Destroy()
			end
			item.Parent = map
			workspace:SetAttribute("ViaductoVias", nil)
			count += 1
		end
	end
	backup:Destroy()
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	print(string.format("[Actualización %s] deshecha: %d elementos devueltos a como estaban", Manifest.version, count))
end

-- Rehace la vía de las vagonetas con el viaducto. La antigua se guarda en el respaldo.
function Installer.vias()
	editOnly()
	local backup = ServerStorage:FindFirstChild(BACKUP)
	assert(backup, "Primero instalar()")
	assert(not backup:FindFirstChild("Vagonetas"), "La vía ya se rehízo")
	local services = game:GetService("ServerScriptService"):FindFirstChild("Server")
	local MapRails = require(services.Services.MapRails)
	assert(MapRails.rebuild, "MapRails no es el nuevo: ¿quedó saltado en instalar()?")
	local recording = ChangeHistoryService:TryBeginRecording("Viaducto de las vagonetas")
	local model, old = MapRails.rebuild()
	if old then
		old.Parent = backup
	end
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
	print(string.format("[Actualización %s] vía rehecha: %d piezas (antes %d)", Manifest.version, #model:GetDescendants(), old and #old:GetDescendants() or 0))
end

return Installer
