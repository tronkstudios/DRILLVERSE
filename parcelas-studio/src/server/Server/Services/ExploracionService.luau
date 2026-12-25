-- Exploración del mundo: apunta lo que descubre cada jugador, lo paga una sola vez y da la pista siguiente.
-- Qué es cada sitio: Config/Exploracion. Las piezas de los hitos: ExploracionHitos.
--   data.exploracion = { v = 1, vistos = { ["3"] = bits }, deuda = { ["3"] = bits } }
--   (1 mirador, 2 hito, 4 secreto; en deuda, 8 = el extra del bioma completo)
-- Nace con el primer descubrimiento y no se borra con el relevo ni al renacer: cada premio se cobra una vez.
-- En un bioma todavía cerrado se apunta igual y su premio espera en `deuda` hasta que se abre.
-- Sin remotos nuevos: el cliente se entera por los atributos Exploracion, ExploracionTotal, ExploracionZona y EnSitio
-- del jugador.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Exploracion = require(Shared.Config.Exploracion)
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)

local ExploracionService = {}

local CADA, ENTRE = 0.4, 2 -- segundos entre vueltas y entre dos descubrimientos del mismo jugador
local PISTA_TRAS = 0.6 -- la pista llega después de la tarjeta: así espera su turno y no caduca
local SUBE, PIE = 9, 3 -- studs por encima del sitio que aún valen; altura del cuerpo sobre los pies
local BAJA = { mirador = 1.5, hito = 5, secreto = 3 } -- y por debajo: a un mirador hay que subir, no vale saltar
local RAREZA = { mirador = 2, hito = 3, secreto = 4 }
local DIBUJO = { mirador = "map", hito = "star", secreto = "chest" }
local SIN_HUECO = -66 -- sitio del secreto (hacia el fondo de la parcela) si el mapa no trae hueco tras la cascada
-- Y entonces la pista no habla de una cascada que no está (las islas ya tienen la suya).
local PISTA_SIN_HUECO = "Al fondo de la mina, al otro lado del pozo, alguien ha escondido algo"
local ENTERO = 8

local GameService, DataService
local lugar: { [string]: CFrame } = {} -- clave del sitio -> dónde está de verdad (pies, mirando hacia la salida)
local radio: { [string]: number } = {}
local delMapa: { [string]: boolean } = {} -- los que trae el mapa con su pieza
local ultimo: { [Player]: number } = {}

local function aviso()
	local fns = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
			return {
				Disconnect = function()
					local i = table.find(fns, fn)
					if i then
						table.remove(fns, i)
					end
				end,
			}
		end,
		Fire = function(_, ...)
			for _, fn in table.clone(fns) do
				task.spawn(fn, ...) -- en su hilo: si falla quien escucha, el descubrimiento sigue
			end
		end,
	}
end
ExploracionService.Descubierto = aviso() -- (player, bioma, tipo) la primera vez
ExploracionService.Llegada = aviso() -- (player, bioma, tipo) cada vez que alguien entra en un sitio

------------------------------------------------------------------ DATOS
local function leido(t: any, bioma: number, tope: number): number
	local n = type(t) == "table" and t[tostring(bioma)]
	return if type(n) == "number" and n >= 0 and n <= tope then math.floor(n) else 0
end

local function estado(data)
	local s = data.exploracion
	if type(s) ~= "table" then
		s = { v = 1 }
		data.exploracion = s
	end
	if type(s.vistos) ~= "table" then
		s.vistos = {}
	end
	if type(s.deuda) ~= "table" then
		s.deuda = {}
	end
	return s
end

-- Con la partida ya cerrada (se va a otro lugar, o la tiene otro servidor) nada de lo que cambie se guarda, y en pleno
-- viaje manda su cartel: entonces ni se apunta, ni se paga, ni se avisa. Si el viaje falla, sigue donde estaba.
local function abierta(player: Player): boolean
	return player:GetAttribute("Viajando") == nil and DataService.abierta(player)
end

-- El texto de 12 cifras que lee todo el mundo (Exploracion.tiene, .cuenta, .siguiente).
function ExploracionService.texto(data): string
	local vistos = type(data.exploracion) == "table" and data.exploracion.vistos
	local texto = ""
	for bioma = 1, #Fields do
		texto ..= leido(vistos, bioma, 7)
	end
	return texto
end

local function publica(player: Player, data)
	local texto = ExploracionService.texto(data)
	player:SetAttribute("Exploracion", texto)
	player:SetAttribute("ExploracionTotal", Exploracion.cuenta(texto))
end
-- Última zona abierta: la luciérnaga no invita nunca a una cerrada (la instantánea State no se toca).
local function zona(player: Player, data)
	if player:GetAttribute("ExploracionZona") ~= data.zones then
		player:SetAttribute("ExploracionZona", data.zones)
	end
end

function ExploracionService.descubierto(data, clave: string): boolean
	local tipo, bioma = string.match(tostring(clave), "^(%a+)_(%d+)$")
	return tipo ~= nil and Exploracion.tiene(ExploracionService.texto(data), tonumber(bioma) :: number, tipo)
end

-- fn(player, data, clave), una vez por descubrimiento.
function ExploracionService.alDescubrir(fn)
	return ExploracionService.Descubierto:Connect(function(player, bioma, tipo)
		fn(player, DataService.get(player), tipo .. "_" .. bioma)
	end)
end

-- Lo siguiente que le conviene buscar, o nil si ya conoce todo lo que tiene abierto.
function ExploracionService.siguiente(player: Player, aqui: number?)
	local data = DataService.get(player)
	return data and Exploracion.siguiente(ExploracionService.texto(data), function(bioma)
		return Formulas.fieldUnlocked(data, bioma)
	end, aqui)
end

------------------------------------------------------------------ PREMIO
local function premio(bioma: number, bits: number): number
	local veces = if bit32.band(bits, ENTERO) ~= 0 then Exploracion.ENTERO else 0
	for tipo, bit in Exploracion.BIT do
		veces += if bit32.band(bits, bit) ~= 0 then Exploracion.PREMIO[tipo] else 0
	end
	return Fields[bioma].requiredPower * veces
end
ExploracionService.premio = premio

local function cobraDeuda(player: Player, data)
	local s = data.exploracion
	if type(s) ~= "table" or type(s.deuda) ~= "table" or next(s.deuda) == nil then
		return
	end
	for bioma, field in Fields do
		local bits = leido(s.deuda, bioma, 15)
		if bits > 0 and Formulas.fieldUnlocked(data, bioma) then
			s.deuda[tostring(bioma)] = nil -- antes de abonar: si algo fallara, nunca se paga dos veces
			local coins = GameService.addCoins(player, data, premio(bioma, bits))
			GameService.sync(player)
			GameService.notify(player, "¡Zona abierta: " .. field.name .. "! Lo que ya exploraste allí te da " .. NumberFormat(coins) .. " monedas")
		end
	end
end

local function pista(player: Player, bioma: number)
	local data = DataService.get(player)
	if not data or not abierta(player) then
		return
	end
	local texto = ExploracionService.texto(data)
	local n, total = Exploracion.cuenta(texto, bioma), #Exploracion.TIPOS
	local donde = Fields[bioma].name
	local cuenta = if n == total then "¡" .. donde .. " al completo!" else donde .. ": " .. n .. " de " .. total .. "."
	local sigue = ExploracionService.siguiente(player, bioma)
	if sigue then
		local sinHueco = sigue.tipo == "secreto" and sigue.bioma ~= 10 and not delMapa[sigue.clave]
		GameService.notify(player, cuenta .. " Pista: " .. (if sinHueco then PISTA_SIN_HUECO else sigue.pista) .. ".")
	elseif Exploracion.cuenta(texto) == total * #Fields then
		GameService.notify(player, "¡Has descubierto el mundo entero! Los " .. total * #Fields .. " rincones ya son tuyos")
	else
		GameService.notify(player, cuenta .. " Ya conoces todos los rincones abiertos: en la próxima zona te esperan más.")
	end
end

-- Apunta un sitio. Devuelve false si ya lo tenía, no existe o la partida está cerrada: entonces no cambia ni paga nada.
function ExploracionService.descubre(player: Player, bioma: number, tipo: string): boolean
	local data = DataService.get(player)
	local sitio = Exploracion.sitio(bioma, tipo)
	if not data or not sitio or not abierta(player) then
		return false
	end
	local antes = leido(estado(data).vistos, bioma, 7)
	local bit = Exploracion.BIT[tipo]
	if bit32.band(antes, bit) ~= 0 then
		return false
	end
	local s = estado(data)
	local ahora = bit32.bor(antes, bit)
	s.vistos[tostring(bioma)] = ahora
	local bits = if ahora == 7 then bit32.bor(bit, ENTERO) else bit
	local texto
	if Formulas.fieldUnlocked(data, bioma) then
		texto = sitio.frase .. "  +" .. NumberFormat(GameService.addCoins(player, data, premio(bioma, bits))) .. " monedas"
	else
		s.deuda[tostring(bioma)] = bit32.bor(leido(s.deuda, bioma, 15), bits)
		texto = sitio.frase .. ". Las monedas, al abrir esta zona"
	end
	publica(player, data)
	GameService.sync(player)
	local remote = ReplicatedStorage.Remotes:FindFirstChild("Reveal") -- la tarjeta de hallazgos de siempre
	if remote then
		remote:FireClient(player, {
			kind = "explora", rarity = RAREZA[tipo], title = sitio.nombre, text = texto, ore = DIBUJO[tipo],
			color = Fields[bioma].accent, position = lugar[sitio.clave] and lugar[sitio.clave].Position or sitio.pos,
		})
	else
		GameService.notify(player, sitio.nombre .. ": " .. texto)
	end
	ExploracionService.Descubierto:Fire(player, bioma, tipo)
	task.delay(PISTA_TRAS, pista, player, bioma)
	return true
end

------------------------------------------------------------------ DÓNDE ESTÁ CADA SITIO
local function llano(v: Vector3, reserva: Vector3): Vector3
	local plano = Vector3.new(v.X, 0, v.Z)
	return if plano.Magnitude > 0.1 then plano.Unit else reserva
end

-- Manda la pieza del mapa (etiqueta HitoExploracion con Bioma, Tipo y Radio). Sin pieza, el sitio previsto en
-- Config/Exploracion, siempre en un suelo que se pueda pisar. Se publica en ReplicatedStorage.Exploracion para que
-- el cliente lo sepa aunque esa parte del mapa todavía no le haya llegado.
local buscaSuelo: ((Vector3) -> number?)? = nil
function ExploracionService.coloca(suelo: ((Vector3) -> number?)?)
	suelo = suelo or buscaSuelo
	buscaSuelo = suelo
	local piezas = {}
	for _, pieza in CollectionService:GetTagged("HitoExploracion") do
		if pieza:IsA("BasePart") and pieza:IsDescendantOf(workspace) then
			piezas[tostring(pieza:GetAttribute("Tipo")) .. "_" .. tostring(pieza:GetAttribute("Bioma"))] = pieza
		end
	end
	local ficha = ReplicatedStorage:FindFirstChild("Exploracion")
	if not ficha then
		ficha = Instance.new("Configuration")
		ficha.Name = "Exploracion"
	end
	for _, sitio in Exploracion.sitios() do
		local field = Fields[sitio.bioma]
		local salida = Vector3.new(if field.entry == "E" then 1 else -1, 0, 0)
		local pieza = piezas[sitio.clave]
		local pos, mira = sitio.pos, salida
		if pieza then
			pos = pieza.Position - Vector3.new(0, pieza.Size.Y / 2, 0)
			mira = llano(pieza.CFrame.LookVector, salida)
			if sitio.tipo == "mirador" then
				mira = salida -- se mira siempre hacia la avenida
			end
		elseif sitio.tipo == "secreto" then
			pos = field.center + salida * SIN_HUECO
		elseif sitio.tipo == "hito" then
			local viene = sitio.ruta[#sitio.ruta]
			mira = llano(viene - pos, salida) -- de cara a quien llega
		end
		if not pieza and suelo then
			pos = Vector3.new(pos.X, suelo(pos) or pos.Y, pos.Z)
		end
		lugar[sitio.clave] = CFrame.lookAt(pos, pos + mira)
		delMapa[sitio.clave] = pieza ~= nil
		radio[sitio.clave] = pieza and tonumber(pieza:GetAttribute("Radio")) or sitio.radio
		ficha:SetAttribute(sitio.clave, lugar[sitio.clave])
	end
	ficha.Parent = ReplicatedStorage
end
function ExploracionService.lugar(clave: string): CFrame?
	return lugar[clave]
end

-- El sitio en el que está esa posición (la del cuerpo), o nil.
function ExploracionService.en(position: Vector3)
	local mejor, cerca = nil, math.huge
	for _, sitio in Exploracion.sitios() do
		local cf = lugar[sitio.clave]
		if cf then
			local d = position - cf.Position
			local plano, alto = math.sqrt(d.X * d.X + d.Z * d.Z), d.Y - PIE
			if plano <= radio[sitio.clave] and plano < cerca and alto <= SUBE and alto >= -BAJA[sitio.tipo] then
				mejor, cerca = sitio, plano
			end
		end
	end
	return mejor
end

------------------------------------------------------------------ VUELTA
local function revisa(player: Player, now: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	if player:GetAttribute("Exploracion") == nil then
		publica(player, data)
	end
	zona(player, data)
	local sitio = nil
	if abierta(player) then
		cobraDeuda(player, data)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and not character:GetAttribute("OnRails") then
			sitio = ExploracionService.en(root.Position)
		end
	end
	local clave = sitio and sitio.clave
	if player:GetAttribute("EnSitio") ~= clave then
		player:SetAttribute("EnSitio", clave)
		if sitio then
			ExploracionService.Llegada:Fire(player, sitio.bioma, sitio.tipo)
		end
	end
	if sitio and now - (ultimo[player] or -math.huge) >= ENTRE and ExploracionService.descubre(player, sitio.bioma, sitio.tipo) then
		ultimo[player] = now
	end
end

function ExploracionService.start(game_, data_)
	GameService, DataService = game_, data_
	local map = workspace:FindFirstChild("Map")
	local ok, err = pcall(function()
		local Hitos = require(script.Parent.ExploracionHitos)
		if map then
			Hitos.construir(map)
		end
		ExploracionService.coloca(map and function(pos)
			return Hitos.suelo(map, pos)
		end)
	end)
	if not ok then -- sin hitos a la vista se sigue pudiendo descubrir
		warn("[Exploracion] hitos:", err)
		ExploracionService.coloca()
	end
	CollectionService:GetInstanceAddedSignal("HitoExploracion"):Connect(function()
		task.defer(ExploracionService.coloca, nil)
	end)
	Players.PlayerRemoving:Connect(function(player)
		ultimo[player] = nil
	end)
	task.spawn(function()
		while true do
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local fine, why = pcall(revisa, player, now)
				if not fine then
					warn("[Exploracion]", why)
				end
			end
			task.wait(CADA)
		end
	end)
end

return ExploracionService
