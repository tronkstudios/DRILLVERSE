-- Las capas de cada mina (Config/Niveles). MapService avisa cuando se rompe una roca (broken) y este módulo
-- decide: si queda fila, nada; si era la última, el suelo cruje, se rompe de verdad y quien esté encima cae sin daño
-- a la capa siguiente, donde sale otra fila entera (josemi, 25-12: «al agotar TODOS los nodos de la capa se quiebra
-- físicamente el suelo y desciendes seguro a otra con materiales mejores»).
-- La cueva la hace mapa/4-cuevas.luau: Map.Cuevas.Cueva_<id>.Capa_<n>.Suelo es lo que se apaga aquí. Sin cueva (las
-- Islas Flotantes) la fila siguiente sale en el mismo suelo, como antes.
-- Los clientes lo leen en los atributos del modelo de la parcela:
--   Nivel (1..Niveles.MAX), Quedan y Total (rocas de la fila), Fase («pica», «cruje» o «cae»), Destino (capa a la que
--   se va), Baja (contador: cambia en cada fila agotada), SueloY (altura del suelo de la capa actual) y Cueva (studs
--   que baja el suelo en cada capa; nil en las minas sin cueva).
-- Las rocas sueltas de las mecánicas de zona (Temp: perlas, mini rocas, meteoritos, Prismas) no cuentan para la fila:
-- si el suelo se rompe, bajan con él. Las cuatro de la orilla (Orilla) vuelven solas y son siempre las de la capa 1.
--
-- LO QUE APORTA CADA UNO. La mina es de todos, pero las capas para abrir la zona siguiente las cuenta cada jugador
-- (Regiones): suma la parte de la vida de la fila que quita con su taladro, no el último golpe. Al cerrarse la fila,
-- con ayuda de verdad se multiplica por la raíz de los que han ayudado (2 como mucho: medido por Codex, 25-12), sin
-- pasar de una capa por fila. Lo que quitan los robots no es de nadie: sale de la cuenta, hasta media fila.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Niveles = require(Shared.Config.Niveles)

local MinaNiveles = {}
MinaNiveles.aporta = nil -- (player, id, capas) -> (): lo enlaza GameService para apuntarlas en la partida
MinaNiveles.mudada = nil -- (vieja, nueva) -> (): una roca suelta ha bajado con el suelo y ahora es otra pieza

local MapService
local minas = {} -- [id] = la mina (ver start)

local CLEAR = 5.5 -- no sale una roca a menos de estos studs de alguien
local JUNTAS = 5 -- ni a menos de estos de otra
local WATCH = 2 -- s entre revisiones: mina vacía y filas que se hayan quedado sin rocas por otra vía
local CAIDA = 0.6 -- s para caer y ponerse de pie antes de que salga la fila
local LUCES = 3 -- capas con la luz encendida contando la actual: desde el fondo no se ven las de más arriba
local AYUDA = 0.1 - 1e-6 -- parte de la fila desde la que alguien cuenta como ayudante: una de cada diez
local POZO = 50 -- media anchura del hueco: lo de fuera es orilla y no baja
local HONDO = 7 -- a estos studs por debajo del suelo de la capa ya no se está en ella: se ha colado
local ORILLA = Vector3.new(62, 3, 0) -- dónde se deja a quien se ha colado si el mapa no trae sitios de llegada: en el camino de la entrada (X, hacia la puerta)
local NICHO = 94 -- hasta dónde llega el rincón de detrás de la cascada, que se sale del cuadrado de la zona

local function roots(): { BasePart }
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(list, root)
		end
	end
	return list
end

-- El rincón de detrás de la cascada: al fondo, en el lado contrario a la puerta, y de 20 de ancho. Con el mismo margen por
-- los dos lados, quien esperaba fuera de la puerta sujetaba la mina (josemi, punto 18).
local function enNicho(mina, d: Vector3): boolean
	local fondo = if mina.field.entry == "W" then d.X else -d.X
	return mina.cave ~= nil and fondo > 0 and fondo < 90 and math.abs(d.Z) < 10 and math.abs(d.Y) < 16
end

-- Cuánta gente hay en la mina, contando a quien está mirando detrás de la cascada: si no, estando solo, la mina se
-- cerraría a sus espaldas.
local function inside(id: number): number
	local n, mina = 0, minas[id]
	for _, root in roots() do
		local d = root.Position - Fields[id].center
		if MapService.fieldAt(root.Position) == id or mina and enNicho(mina, d) then
			n += 1
		end
	end
	return n
end

local function someoneAt(position: Vector3): boolean
	for _, root in roots() do
		local d = root.Position - position
		if math.abs(d.Y) < 9 and d.X * d.X + d.Z * d.Z < CLEAR * CLEAR then
			return true
		end
	end
	return false
end

-- Rocas de la fila que siguen en pie. Se cuentan en el mapa: así da igual quién las quite.
local function row(mina): { Instance }
	local list = {}
	for _, rock in mina.folder:GetChildren() do
		if rock:GetAttribute("Fila") and rock:HasTag("Rock") then
			table.insert(list, rock)
		end
	end
	return list
end

local function count(mina)
	mina.model:SetAttribute("Quedan", #row(mina) + mina.pending)
end

-- Todas las rocas de esa parcela en el mundo, también los Prismas (que viven en su propia carpeta).
local function rocksIn(id: number): { Instance }
	local list = {}
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:GetAttribute("FieldId") == id and (rock:GetAttribute("OwnerId") == nil or rock:GetAttribute("Lucky")) then
			table.insert(list, rock)
		end
	end
	return list
end

local function rockAt(rocks: { Instance }, spot: Vector3): boolean
	for _, rock in rocks do
		local at = rock.Parent and rock:GetAttribute("SpawnPos")
		if at and math.abs(at.Y - spot.Y) < 6 and (at.X - spot.X) ^ 2 + (at.Z - spot.Z) ^ 2 < JUNTAS * JUNTAS then
			return true
		end
	end
	return false
end

------------------------------------------------------------------ SUELOS
local function floorY(mina, nivel: number): number
	return if mina.cave then mina.suelo1 - mina.paso * (nivel - 1) else mina.field.center.Y
end

local function show(part: BasePart, on: boolean)
	if on then
		if part:GetAttribute("T0") ~= nil then
			part.Transparency, part.CanCollide, part.CanQuery = part:GetAttribute("T0"), part:GetAttribute("C0"), part:GetAttribute("Q0")
		end
	else
		if part:GetAttribute("T0") == nil then
			part:SetAttribute("T0", part.Transparency)
			part:SetAttribute("C0", part.CanCollide)
			part:SetAttribute("Q0", part.CanQuery)
		end
		part.Transparency, part.CanCollide, part.CanQuery = 1, false, false
	end
end

-- Deja la mina abierta hasta esa capa: por encima no hay suelo, y la escalera llega hasta ella.
local function open(mina, nivel: number)
	mina.abierta = nivel
	if mina.cave then
		for n, floor in mina.floors do
			for _, part in floor:GetDescendants() do
				if part:IsA("BasePart") then
					show(part, n >= nivel)
				end
			end
		end
		for _, rubble in mina.rubble do
			for _, part in rubble:GetChildren() do
				show(part, rubble:GetAttribute("Nivel") > nivel)
			end
		end
		for _, lamp in mina.lamps do
			local n = lamp.part:GetAttribute("Capa")
			lamp.light.Enabled = if lamp.part:GetAttribute("Propia") then n == nivel else n <= nivel and n > nivel - LUCES
		end
		for _, fall in mina.falls do -- la espuma de la caída va con el suelo
			fall:SetAttribute("Suelo", floorY(mina, nivel))
		end
	end
	mina.model:SetAttribute("SueloY", floorY(mina, nivel))
end

-- Lleva las rocas sueltas del pozo (perlas, Prismas...) al suelo de esa capa. Se cambian por una igual más abajo: así
-- cada cliente vuelve a poner su dibujo donde toca, con la vida que le quedaba.
local function carry(mina, nivel: number)
	if not mina.cave then
		return
	end
	local y, c = floorY(mina, nivel), mina.field.center
	for _, rock in rocksIn(mina.field.id) do
		local at = rock:GetAttribute("SpawnPos")
		if not at or not rock:GetAttribute("Temp") or math.abs(at.Y - y) < 1 or math.abs(at.X - c.X) > POZO or math.abs(at.Z - c.Z) > POZO then
			continue
		end
		local by = Vector3.yAxis * (y - at.Y)
		local copy = rock:Clone()
		for _, part in copy:GetDescendants() do
			if part:IsA("BasePart") then
				part.CFrame += by
			end
		end
		copy.CFrame += by
		copy:SetAttribute("SpawnPos", at + by)
		copy.Parent = rock.Parent
		if MinaNiveles.mudada then
			MinaNiveles.mudada(rock, copy)
		end
		rock:Destroy()
		local hasta = copy:GetAttribute("Hasta") -- las que duran un rato, lo que les quede
		if hasta then
			Debris:AddItem(copy, math.max(hasta - os.clock(), 1))
		end
	end
end

------------------------------------------------------------------ LO QUE APORTA CADA UNO
-- Vida de la fila que cuenta para repartir: sin lo que han quitado los robots, hasta la mitad.
local function salud(mina): number
	local total = if mina.puestas > 0 then mina.salud * mina.total / mina.puestas else 0 -- con rocas aún por salir
	return math.max(total - mina.robots, total / 2)
end

local function acredita(mina, player: Player, a, hasta: number)
	hasta = math.min(hasta, 1)
	local cuanto = hasta - a.dado
	if cuanto > 1e-6 then
		a.dado = hasta
		if MinaNiveles.aporta and player.Parent then
			MinaNiveles.aporta(player, mina.field.id, cuanto)
		end
	end
end

-- Alguien (o un robot: player = nil) ha quitado esa vida a una roca de la fila. Lo llama GameService.damageRock.
function MinaNiveles.golpe(player: Player?, rock: Instance, vida: number)
	local mina = minas[rock:GetAttribute("FieldId")]
	if not mina or rock:GetAttribute("Fila") ~= mina.nivel or vida <= 0 or vida ~= vida then
		return
	elseif not player then
		mina.robots += vida
		return
	end
	local a = mina.aporte[player]
	if not a then
		a = { vida = 0, dado = 0 }
		mina.aporte[player] = a
	end
	a.vida += vida
	local todo = salud(mina)
	if todo > 0 then
		acredita(mina, player, a, a.vida / todo) -- se apunta golpe a golpe: quien se va a vender no pierde nada
	end
end

-- La fila se ha acabado: ahora se sabe quién ha ayudado de verdad.
local function reparte(mina)
	local todo = salud(mina)
	if todo > 0 then
		local ayudan = 0
		for _, a in mina.aporte do
			if a.vida / todo >= AYUDA then
				ayudan += 1
			end
		end
		for player, a in mina.aporte do
			local parte = a.vida / todo
			local n = if parte >= AYUDA then ayudan else ayudan + 1
			parte *= math.min(math.sqrt(n), 2)
			acredita(mina, player, a, if parte > 0.999 then 1 else parte)
		end
	end
	mina.aporte = {}
end

-- La partida empieza de nuevo (La Estirpe) o se va: lo que llevaba en la fila no pasa a la siguiente vida.
function MinaNiveles.olvida(player: Player)
	for _, mina in minas do
		mina.aporte[player] = nil
	end
end

------------------------------------------------------------------ FILAS
local function put(mina, spot: Vector3, rim: boolean?)
	local field = mina.field
	local capa = Niveles.de(if rim then 1 else mina.nivel)
	local rock, place = MapService.spawnRock(field, spot, mina.folder, { pesos = capa.pesos, minerales = capa.minerales })
	if rim then
		rock:SetAttribute("Orilla", true)
	else
		rock:SetAttribute("Fila", mina.nivel)
		mina.salud += rock:GetAttribute("MaxHP") or 0
		mina.puestas += 1
	end
	place()
	if MapService.onRespawn then -- las mecánicas de zona visten las rocas nuevas
		MapService.onRespawn(field, rock)
	end
end

-- Los sitios de una capa, a la altura de su suelo. La primera fila sale junto a la puerta; las demás, cada una
-- en una parte distinta del pozo.
local function spotsFor(mina, nivel: number): { Vector3 }
	local y, c = floorY(mina, nivel), mina.field.center
	local side = if mina.field.entry == "W" then -1 else 1
	local a = (nivel - 1) * math.rad(80)
	local anchor = Vector3.new(c.X + side * math.cos(a) * 45, y, c.Z + math.sin(a) * 45)
	local list = {}
	for i, spot in mina.spots do
		list[i] = Vector3.new(spot.X, if mina.cave then y else spot.Y, spot.Z)
	end
	table.sort(list, function(p, q)
		local dp, dq = (p - anchor).Magnitude, (q - anchor).Magnitude
		return if dp == dq then p.Z < q.Z else dp < dq
	end)
	return list
end

-- Primer sitio de la capa sin nadie encima y sin otra roca, o nil.
local function freeSpot(mina, nivel: number): Vector3?
	local rocks = rocksIn(mina.field.id)
	for _, spot in spotsFor(mina, nivel) do
		if not someoneAt(spot) and not rockAt(rocks, spot) then
			return spot
		end
	end
	return nil
end

-- Saca la fila de la capa entera. Si alguien pisa el sitio se busca otro; si no queda ninguno, la roca espera (y
-- mientras, cuenta como que queda) y sale en el primero que se libre, aunque no sea el suyo.
local function fill(mina, nivel: number)
	mina.nivel = nivel
	mina.turn += 1
	local turn, people = mina.turn, inside(mina.field.id)
	mina.aporte, mina.robots, mina.salud, mina.puestas = {}, 0, 0, 0
	local want = math.min(Niveles.rocas(nivel, people), #mina.spots)
	if mina.cave then -- que sobren sitios: así nadie, por ponerse encima del último, deja la fila a medias
		want = math.min(want, math.max(#mina.spots - 2 * math.max(people, 1), Niveles.de(1).rocas))
	end
	mina.total = want
	local rocks, placed = rocksIn(mina.field.id), 0
	for _, spot in spotsFor(mina, nivel) do
		if placed >= want then
			break
		elseif not someoneAt(spot) and not rockAt(rocks, spot) then
			put(mina, spot)
			placed += 1
		end
	end
	mina.pending = want - placed
	for _ = 1, mina.pending do
		task.spawn(function()
			while mina.turn == turn do
				task.wait(0.4)
				local spot = mina.turn == turn and freeSpot(mina, nivel)
				if spot then
					mina.pending -= 1
					put(mina, spot)
					count(mina)
					return
				end
			end
		end)
	end
	mina.model:SetAttribute("Nivel", nivel)
	mina.model:SetAttribute("Total", want)
	count(mina)
	mina.model:SetAttribute("Fase", "pica")
	mina.ocupada = false
end

local function clear(mina)
	for _, rock in mina.folder:GetChildren() do
		if rock:GetAttribute("Fila") or not rock:GetAttribute("Temp") and not rock:GetAttribute("Orilla") then
			rock:Destroy()
		end
	end
end

local function bajar(mina)
	if mina.ocupada then
		return
	end
	mina.ocupada = true
	reparte(mina)
	local from = mina.nivel
	local nivel = math.min(from + 1, Niveles.MAX)
	mina.model:SetAttribute("Destino", nivel)
	mina.model:SetAttribute("Fase", "cruje")
	mina.model:SetAttribute("Baja", (mina.model:GetAttribute("Baja") or 0) + 1)
	task.delay(Niveles.PAUSA, function()
		if not mina.folder.Parent then
			return
		end
		if nivel > from and mina.cave then
			open(mina, nivel)
			carry(mina, nivel)
			mina.model:SetAttribute("Fase", "cae")
			task.wait(CAIDA)
			if not mina.folder.Parent then
				return
			end
		end
		fill(mina, nivel)
	end)
end

-- ¿Esta roca es de la fila de una mina? (no lo son las sueltas, las de la orilla ni las de una mina privada)
function MinaNiveles.has(rock: Instance): boolean
	local mina = minas[rock:GetAttribute("FieldId")]
	return mina ~= nil and rock.Parent == mina.folder and rock:GetAttribute("Fila") ~= nil
end

-- Una roca de la fila se ha roto (ya sin etiqueta Rock). La quita y, si era la última, el suelo se rompe.
function MinaNiveles.broken(rock: Instance)
	local mina = minas[rock:GetAttribute("FieldId")]
	rock:Destroy()
	count(mina)
	if mina.model:GetAttribute("Quedan") == 0 then
		bajar(mina)
	end
end

------------------------------------------------------------------ PARA LOS DEMÁS SERVICIOS
function MinaNiveles.nivel(id: number): number
	return if minas[id] then minas[id].nivel else 1
end

-- Altura del suelo que se pisa ahora mismo en el pozo de una mina (para las mecánicas de zona).
function MinaNiveles.suelo(id: number): number
	local mina = minas[id]
	return if mina then floorY(mina, mina.abierta) else Fields[id].center.Y
end

-- ¿Tiene cueva? Devuelve la media anchura del pozo, o nil si la parcela es de las de siempre.
function MinaNiveles.pozo(id: number): number?
	return if minas[id] and minas[id].cave then POZO else nil
end

-- Un sitio al azar de la capa actual sin otra roca ni nadie encima, o nil. Para lo que sueltan las mecánicas de zona
-- (perlas, rayos): así no cae en una pared ni en la esquina que no se rompe.
function MinaNiveles.sitio(id: number): Vector3?
	local mina = minas[id]
	if not mina or not mina.cave or mina.ocupada then
		return nil
	end
	local spots, rocks = spotsFor(mina, mina.abierta), rocksIn(id)
	for i = #spots, 2, -1 do
		local j = math.random(i)
		spots[i], spots[j] = spots[j], spots[i]
	end
	for _, spot in spots do
		if not someoneAt(spot) and not rockAt(rocks, spot) then
			return spot
		end
	end
	return nil
end

------------------------------------------------------------------ VIGILANCIA Y ARRANQUE
-- Red de seguridad (josemi, 25-12: por un hueco de la escalera se bajaba hasta el fondo con la capa entera). Quien esté
-- por debajo del suelo que toca vuelve a la orilla. También sube a quien se haya quedado en la escalera al cerrarse la mina.
local function rescata(mina)
	local c, low = mina.field.center, floorY(mina, mina.abierta) - HONDO
	for _, root in roots() do
		local d = root.Position - c
		if root.Position.Y < low and root.Position.Y > low - mina.paso * Niveles.MAX and math.abs(d.X) < NICHO and math.abs(d.Z) < 75 and not root.Anchored then
			local side = if mina.field.entry == "W" then -1 else 1
			local spot = MapService.arrivalSpots(mina.field.id)[1]
			local at = Vector3.new(c.X + side * ORILLA.X, mina.suelo1 + ORILLA.Y, c.Z)
			root.AssemblyLinearVelocity = Vector3.zero
			root.Parent:PivotTo(spot or CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z))) -- con el giro medido para la cámara
		end
	end
end

local function watch()
	for id, mina in minas do
		if mina.cave and not mina.ocupada then
			rescata(mina)
		end
		if inside(id) > 0 then
			mina.vacia = nil
		elseif mina.nivel > 1 and not mina.ocupada then
			mina.vacia = mina.vacia or os.clock()
			if os.clock() - mina.vacia >= Niveles.VACIA then
				mina.vacia = nil
				clear(mina)
				for _, rock in mina.folder:GetChildren() do
					if rock:GetAttribute("Temp") then
						rock:Destroy()
					end
				end
				mina.model:SetAttribute("Destino", 1)
				open(mina, 1)
				carry(mina, 1) -- los Prismas sin romper suben con el suelo
				fill(mina, 1)
			end
		end
		if not mina.ocupada then
			count(mina)
			if mina.model:GetAttribute("Quedan") == 0 then
				bajar(mina)
			end
		end
	end
end

-- "x,z;x,z;..." -> { Vector3 } a esa altura.
local function parse(text: any, y: number): { Vector3 }
	local list = {}
	for x, z in string.gmatch(if type(text) == "string" then text else "", "(-?[%d%.]+),(-?[%d%.]+)") do
		table.insert(list, Vector3.new(tonumber(x) :: number, y, tonumber(z) :: number))
	end
	return list
end

-- mapService ya enlazado (MapService.start). Los sitios vienen apuntados en la carpeta Rocks (mapa/4-cuevas.luau);
-- si no, cada mina los aprende de las rocas que trae el mapa.
function MinaNiveles.start(mapService)
	MapService = mapService
	local map = workspace:FindFirstChild("Map")
	local caves = map and map:FindFirstChild("Cuevas")
	for id, model in mapService.fields do
		local folder = model:FindFirstChild("Rocks")
		local field = Fields[id]
		if not folder or not field then
			continue
		end
		local cave = caves and caves:FindFirstChild("Cueva_" .. id)
		if cave and not cave:GetAttribute("Suelo1") then
			cave = nil
		end
		local ground = if cave then cave:GetAttribute("Suelo1") else field.center.Y
		local spots = if cave then parse(folder:GetAttribute("Sitios"), ground) else {}
		if #spots == 0 then
			for _, rock in folder:GetChildren() do
				local at = rock:GetAttribute("SpawnPos")
				if at and not rock:GetAttribute("Temp") then
					table.insert(spots, at)
				end
			end
		end
		if #spots < Niveles.de(1).rocas then
			continue -- sin sitios para una fila: esta zona sigue como siempre
		end
		local mina = {
			field = field, model = model, folder = folder, cave = cave, spots = spots, nivel = 1, abierta = 1, ocupada = false, turn = 0,
			pending = 0, total = 0, puestas = 0, salud = 0, robots = 0, aporte = {}, -- aporte[player] = { vida, dado }
			suelo1 = ground, paso = if cave then cave:GetAttribute("Paso") else 0,
			floors = {}, rubble = {}, lamps = {}, falls = {},
		}
		if cave then
			for _, d in cave:GetDescendants() do
				if d.Name == "Suelo" and d:IsA("Model") and d.Parent and d.Parent:GetAttribute("Capa") then
					mina.floors[d.Parent:GetAttribute("Capa")] = d
				elseif d.Name == "Derrumbe" and d:GetAttribute("Nivel") then
					table.insert(mina.rubble, d)
				elseif d.Name == "LuzCapa" and d:GetAttribute("Capa") and d:FindFirstChildOfClass("PointLight") then
					table.insert(mina.lamps, { part = d, light = d:FindFirstChildOfClass("PointLight") })
				elseif d:GetAttribute("Pozo") and d:HasTag("Cascada") then
					table.insert(mina.falls, d)
				end
			end
		end
		minas[id] = mina
		clear(mina)
		model:SetAttribute("Cueva", if cave then mina.paso else nil)
		model:SetAttribute("Destino", 1)
		model:SetAttribute("Baja", 0)
		open(mina, 1)
		fill(mina, 1)
		for _, spot in if cave then parse(folder:GetAttribute("Orilla"), ground) else {} do
			put(mina, spot, true)
		end
	end
	Players.PlayerRemoving:Connect(MinaNiveles.olvida)
	task.spawn(function()
		while true do
			task.wait(WATCH)
			watch()
		end
	end)
end

return MinaNiveles
