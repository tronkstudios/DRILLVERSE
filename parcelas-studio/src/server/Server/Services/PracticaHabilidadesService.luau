-- Habilidades de la sala de práctica (lote 12): comprarlas con monedas del juego y equiparlas. Con Config/Combate.PRACTICA
-- en false no arranca nada. Ni Robux ni ventana de compra de Roblox, y CombatService no se entera.
--   Servicio.start(GameService, DataService)
--   Servicio.equipada(player) -> id        Servicio.tiene(player, id) -> bool
-- Remotes.PracticaHabilidades (RemoteFunction). Contesta ok, texto, info, como todas las compras (Shared/Compra):
--   "Comprar", id, { precio = el que enseñaba el botón }   cobra, queda guardada y la deja puesta
--   "Equipar", id
-- Sin precio a la vista, o si ya es suya, no se cobra nada ni sale aviso. Con la compra a medio guardar tampoco se cobra otra
-- vez: contesta que se está guardando.
-- Lo que tiene cada uno viaja en dos atributos del jugador: HabilidadesMias = "Quake,Charge" y HabilidadPuesta = "Charge".
-- En la partida, data.habilidades = { propias = { [id] = true }, puesta = id }. Las partidas de antes no traen ese campo:
-- tienen la gratis, y no se les escribe nada hasta la primera compra o el primer cambio.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combate = require(Shared.Config.Combate)
local Compra = require(Shared.Compra)
local Habilidades = require(Shared.Config.PracticaHabilidades)
local Practica = require(Shared.Config.Practica)

local Servicio = {}
local GameService, DataService
local comprando = setmetatable({}, { __mode = "k" }) -- [jugador] = { id, duda }: su compra a medio guardar

local TEXTOS = {
	incierto = "Tu compra se está guardando. No la pagues otra vez: aparecerá aquí",
	cerrado = "Ahora no se puede: espera a llegar",
	otra = "Espera: se está guardando otra compra",
	ocupado = "Se está guardando tu partida. No has pagado nada: prueba otra vez",
	otro = "No se ha podido guardar. No has pagado nada: prueba otra vez",
}

------------------------------------------------------------------ LA PARTIDA
-- Lo que trae, sin tocarla. Un nombre que esta versión no conozca se queda donde está.
local function propias(data): { [string]: any }
	local h = data.habilidades
	return if type(h) == "table" and type(h.propias) == "table" then h.propias else {}
end
local function tiene(data, id: any): boolean
	local def = Habilidades.porId[id]
	return def ~= nil and (def.precio == 0 or propias(data)[id] == true)
end
local function puesta(data): string
	local h = data.habilidades
	local id = if type(h) == "table" then h.puesta else nil
	return if id ~= nil and tiene(data, id) then id else Habilidades.GRATIS
end
-- Para escribir en ella: si es de antes de las habilidades, se le crea su sitio.
local function abre(data)
	if type(data.habilidades) ~= "table" then
		data.habilidades = {}
	end
	if type(data.habilidades.propias) ~= "table" then
		data.habilidades.propias = {}
	end
	return data.habilidades
end

local function cuenta(player: Player)
	local data = DataService.get(player)
	if not data or not player.Parent then
		return
	end
	local mias = {}
	for _, def in Habilidades.LISTA do
		if tiene(data, def.id) then
			table.insert(mias, def.id)
		end
	end
	player:SetAttribute("HabilidadesMias", table.concat(mias, ","))
	player:SetAttribute("HabilidadPuesta", puesta(data))
end

------------------------------------------------------------------ ACCIONES
local acciones = {}

function acciones.Comprar(player, data, id, visto)
	if type(visto) ~= "table" or tiene(data, id) then
		return false, nil, { motivo = "repetida" }
	end
	local otra = comprando[player]
	if otra then
		return false, if otra.duda or otra.id == id then TEXTOS.incierto else TEXTOS.otra, { motivo = "ocupado" }
	end
	local precio = Habilidades.porId[id].precio
	local texto, info = Compra.revisar(visto, precio, data.coins)
	if texto then
		return false, texto, info
	end
	local mia = { id = id, duda = false }
	comprando[player] = mia
	local bien, ok, motivo = pcall(DataService.confirmar, player, function(copia)
		if tiene(copia, id) then
			return false, "repetida"
		elseif copia.coins < precio then
			return false, "monedas"
		end
		copia.coins -= precio
		local h = abre(copia)
		h.propias[id], h.puesta = true, id
		return true
	end, function() -- estaba en duda y ya consta: entra ahora, sin cobrar otra vez
		comprando[player] = nil
		cuenta(player)
		GameService.sync(player)
	end)
	if bien and motivo == "incierto" and not tiene(data, id) then
		mia.duda = true
	else
		comprando[player] = nil
	end
	if not bien then
		warn("[PracticaHabilidades] compra:", ok)
	elseif ok then
		cuenta(player)
	end
	GameService.sync(player)
	if bien and ok then
		return true, nil, { id = id }
	elseif bien and motivo == "repetida" then
		return false, nil, { motivo = motivo }
	elseif bien and motivo == "monedas" then
		texto, info = Compra.revisar(visto, precio, data.coins)
		return false, texto or TEXTOS.otro, info or { motivo = "error" }
	end
	return false, bien and TEXTOS[motivo] or TEXTOS.otro, { motivo = if bien and TEXTOS[motivo] then motivo else "error" }
end

-- Cambiar no cuesta nada. Se guarda con la partida, como los demás ajustes.
function acciones.Equipar(player, data, id)
	if not tiene(data, id) then
		return false, nil, { motivo = "no" }
	elseif not DataService.abierta(player) then
		return false, TEXTOS.cerrado, { motivo = "cerrado" }
	end
	if puesta(data) ~= id then
		abre(data).puesta = id
	end
	cuenta(player)
	return true
end

local function pide(player, accion, id, visto)
	local data = DataService.get(player)
	local hace = if type(accion) == "string" then acciones[accion] else nil
	if not data or not hace or type(id) ~= "string" or not Habilidades.porId[id] or not Practica.esProbador(player) then
		return false
	end
	local bien, ok, texto, info = pcall(hace, player, data, id, visto)
	if not bien then
		warn("[PracticaHabilidades]", accion, ok)
		return false, TEXTOS.otro, { motivo = "error" }
	end
	return ok, texto, info
end

------------------------------------------------------------------ PARA QUIEN LO NECESITE
function Servicio.tiene(player, id): boolean
	local data = DataService and DataService.get(player)
	return data ~= nil and tiene(data, id)
end
function Servicio.equipada(player): string
	local data = DataService and DataService.get(player)
	return if data then puesta(data) else Habilidades.GRATIS
end

function Servicio.start(game_, data_)
	if not Combate.PRACTICA or GameService then
		return
	end
	GameService, DataService = game_, data_
	local remoto = Instance.new("RemoteFunction")
	remoto.Name = "PracticaHabilidades"
	remoto.OnServerInvoke = pide
	remoto.Parent = ReplicatedStorage:WaitForChild("Remotes")
	local function llega(player)
		while Practica.esProbador(player) and player.Parent do
			if DataService.get(player) then
				cuenta(player)
				return
			end
			task.wait(0.5) -- su partida aún se está cargando
		end
	end
	Players.PlayerAdded:Connect(llega)
	for _, player in Players:GetPlayers() do
		task.spawn(llega, player)
	end
end

return Servicio
