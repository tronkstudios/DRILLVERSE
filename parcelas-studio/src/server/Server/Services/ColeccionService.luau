-- La colección y la vitrina (reglas y piezas en Config/Coleccion). Aquí se apunta lo que se consigue
-- y se decide qué se puede lucir; el cliente solo lo enseña (ColeccionPanel y VitrinaController).
--   * No da nada que valga monedas ni suerte: por eso no hay nada que cobrar ni que duplicar.
--   * No toca GameService, VeinService ni MissionService: escucha dos funciones suyas que ya se llaman
--     con cada roca (VeinService.discovered) y con lo especial de cada zona (MissionService.progress).
--     Primero va siempre la de verdad; si aquí falla algo, se anota y se sigue picando igual.
-- data.coleccion = { v, muestras = { [pieza] = bits }, retos = { ["zona"] = veces }, luce, variante }
--   luce: nil = nunca ha elegido, "" = la ha guardado. Vender, el relevo y renacer no lo tocan.
-- Atributos del jugador, solo para informar: ColeccionPiezas, VitrinaPieza, VitrinaVariante, VitrinaPeana.
-- Remoto Coleccion. Al cliente: "todo" (foto), "nueva" (pieza, bits, bits nuevos), "reto" (zona, veces),
-- "luce" (pieza, variante). Del cliente: "lista", "lucir" (pieza, variante) y "guardar".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Coleccion = require(Shared.Config.Coleccion)
local Fields = require(Shared.Config.Fields)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)
local VeinService = require(script.Parent.VeinService)

local ColeccionService = {}
local RITMO = { lista = 2, lucir = 0.4, guardar = 0.4 } -- s entre dos peticiones iguales
local remote
local last = {} -- [Player] = { [acción] = hora }

------------------------------------------------------------------ LO GUARDADO
-- Partidas de antes: lo que ya consta en el álbum, en los minerales vistos y en la mochila.
local function nueva(data)
	local muestras = {}
	local function apunta(id, bits)
		local pieza = type(id) == "string" and Coleccion.pieza[id]
		if pieza and pieza.indice then
			muestras[id] = bit32.bor(muestras[id] or 0, bits)
		end
	end
	-- stateOf da por vistos los minerales de las zonas abiertas en partidas anteriores a ese registro.
	for _, lista in { data.album, VeinService.stateOf(data).seen } do
		for id, visto in if type(lista) == "table" then lista else {} do
			if visto then
				apunta(id, 1)
			end
		end
	end
	for key, entry in if type(data.backpack) == "table" then data.backpack else {} do
		if type(entry) == "table" then
			local id = string.match(tostring(key), "^(.-)@") -- "Mineral@valor"
			apunta(id, 1)
			if (tonumber(entry.shiny) or 0) > 0 then
				apunta(id, 4)
			end
		end
	end
	return { v = 1, muestras = muestras, retos = {} }
end

local function estado(data)
	local c = data.coleccion
	if type(c) ~= "table" or not c.v then
		c = nueva(data)
		data.coleccion = c
	end
	if type(c.muestras) ~= "table" then
		c.muestras = {}
	end
	if type(c.retos) ~= "table" then
		c.retos = {}
	end
	return c
end

local function tesoros(data)
	return type(data.luck) == "table" and data.luck.found or nil
end

------------------------------------------------------------------ AVISAR
local function luciendo(data): (string?, string?)
	local c = estado(data)
	if Coleccion.puedeLucir(c, tesoros(data), c.luce, c.variante) then
		return c.luce, c.variante
	end
	return nil, nil
end

local function publica(player, data)
	local piezas = Coleccion.cuenta(estado(data))
	local id, variante = luciendo(data)
	player:SetAttribute("ColeccionPiezas", piezas)
	player:SetAttribute("VitrinaPeana", Coleccion.peana(piezas))
	player:SetAttribute("VitrinaVariante", variante)
	player:SetAttribute("VitrinaPieza", id)
end

local function manda(player, ...)
	if remote then
		remote:FireClient(player, ...)
	end
end

local function tarjeta(player, info)
	local reveal = ReplicatedStorage.Remotes:FindFirstChild("Reveal")
	if reveal then
		reveal:FireClient(player, info)
	end
end

local function foto(player, data)
	local c = estado(data)
	local id, variante = luciendo(data)
	manda(player, "todo", { muestras = c.muestras, retos = c.retos, luce = id or (if c.luce == nil then nil else ""), variante = variante })
end

------------------------------------------------------------------ APUNTAR
local CLASE = { [1] = "normal", [2] = "honda", [4] = "brillante" }

-- Añade variantes de una pieza. Solo hace algo la primera vez de cada una.
local function apunta(player, data, id: string, bits: number)
	local pieza = Coleccion.pieza[id]
	local c = estado(data)
	local antes = Coleccion.bits(c, id)
	local frescas = bit32.band(bits, bit32.bnot(antes))
	if not pieza or frescas == 0 then
		return
	end
	local zona = pieza.zona
	c.muestras[id] = bit32.bor(antes, bits)
	manda(player, "nueva", id, c.muestras[id], frescas)
	publica(player, data)
	if pieza.unica then
		tarjeta(player, { kind = "muestra", rarity = 5, ore = id, color = pieza.unica.color, title = id, text = "Lúcela desde la Mochila, en COLECCIÓN" })
	end
	if Coleccion.cuenta(c, zona) == Coleccion.POR_ZONA then
		tarjeta(player, { kind = "zona", rarity = 5, color = Fields[zona].accent, title = Fields[zona].name, text = "Tienes sus " .. Coleccion.POR_ZONA .. " muestras" })
	end
	for bit, clase in CLASE do
		if bit32.band(frescas, bit) ~= 0 then
			MissionService.event(player, data, "coleccion", { zone = zona, amount = 1, clase = if pieza.unica then "muestra" else clase })
		end
	end
end

-- Veces de lo especial de una zona: al llegar a la meta sale su muestra única.
function ColeccionService.avanza(player, data, zona: number, cantidad: number?)
	local muestra = Coleccion.MUESTRAS[zona]
	local n = tonumber(cantidad) or 1
	if not muestra or not (n > 0) or zona > (data.zones or 1) then
		return
	end
	local c = estado(data)
	local antes = Coleccion.reto(c, zona)
	local ahora = math.min(antes + math.floor(math.min(n, muestra.meta)), muestra.meta)
	if ahora > antes then
		c.retos[tostring(zona)] = ahora
		manda(player, "reto", zona, ahora)
	end
	if ahora >= muestra.meta then
		apunta(player, data, muestra.id, 1)
	end
end

local function descubierto(player, data, rock, def, _, shinies)
	if not Coleccion.pieza[def.id] then
		return
	end
	local bits = 1
	if (rock:GetAttribute("Fila") or 0) >= Coleccion.HONDA then
		bits += 2
	end
	if (tonumber(shinies) or 0) > 0 then
		bits += 4
	end
	apunta(player, data, def.id, bits)
end

local function especial(player, data, zona, kind, _, cantidad)
	if kind == "mechanic" then
		ColeccionService.avanza(player, data, zona, cantidad)
	end
end

-- Detrás de la función de verdad: se devuelve lo suyo y un fallo de aquí nunca la para.
local function escucha(servicio, nombre: string, fn)
	local original = servicio[nombre]
	servicio[nombre] = function(...)
		local vuelta = table.pack(original(...))
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[Coleccion] " .. nombre .. ": " .. tostring(err))
		end
		return table.unpack(vuelta, 1, vuelta.n)
	end
end

------------------------------------------------------------------ CONSULTAS
function ColeccionService.tiene(data, id: string, variante: string?): boolean
	return Coleccion.tiene(estado(data), id, variante)
end

function ColeccionService.piezas(data, zona: number?): (number, number)
	return Coleccion.cuenta(estado(data), zona)
end

------------------------------------------------------------------ PETICIONES
local acciones = {
	lista = foto,
	lucir = function(player, data, id, variante)
		local c = estado(data)
		if Coleccion.puedeLucir(c, tesoros(data), id, variante) then
			c.luce, c.variante = id, variante
			publica(player, data)
		end
		manda(player, "luce", player:GetAttribute("VitrinaPieza"), player:GetAttribute("VitrinaVariante"))
	end,
	guardar = function(player, data)
		local c = estado(data)
		c.luce, c.variante = "", nil
		publica(player, data)
		manda(player, "luce", nil, nil)
	end,
}

local function pedido(player, accion, id, variante)
	local fn = type(accion) == "string" and acciones[accion]
	local data = fn and DataService.get(player)
	if not data then
		return
	end
	local horas = last[player] or {}
	last[player] = horas
	local now = os.clock()
	if now - (horas[accion] or -math.huge) < RITMO[accion] then
		return
	end
	horas[accion] = now
	fn(player, data, id, variante)
end

------------------------------------------------------------------ ARRANQUE
-- La partida puede tardar unos segundos en cargar: se espera a que esté y entonces se enseña.
local function llega(player)
	for _ = 1, 240 do
		local data = DataService.get(player)
		if data then
			publica(player, data)
			foto(player, data)
			return
		end
		task.wait(0.5)
		if not player.Parent then
			return
		end
	end
end

-- Después de GameService.start y VeinService.start (necesita la carpeta Remotes).
function ColeccionService.start()
	remote = Instance.new("RemoteEvent")
	remote.Name = "Coleccion"
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	remote.OnServerEvent:Connect(pedido)
	escucha(VeinService, "discovered", descubierto)
	escucha(MissionService, "progress", especial)
	Players.PlayerAdded:Connect(llega)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(llega, player)
	end
end

return ColeccionService
