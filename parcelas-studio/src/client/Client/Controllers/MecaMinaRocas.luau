-- ROCAS PARA EL MECA DE MINA: qué roca se señala, cuál queda delante y en qué punto la toca la broca.
-- La lista de rocas se guarda con las señales de su etiqueta: no se rehace en cada fotograma.
--
-- Con ratón y dedo manda DrillPuntero, la misma regla que a pie: lo primero que se ve bajo el cursor, y si es un
-- robot, un puesto, el suelo o el aire no se pica nada. El mando y el botón de la pantalla no señalan: pican la de
-- delante, la que lleva el contorno. Los límites son los del servidor (MecaMina.alcanza) sin su holgura, para no
-- pedir golpes que se van a rechazar.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalogo = require(Shared.Mecha.MecaCatalogo)
local DrillReach = require(Shared.DrillReach)
local DrillPuntero = require(script.Parent.DrillPuntero)
local RockWearController = require(script.Parent.RockWearController)

local player = Players.LocalPlayer
local PLANO = Vector3.new(1, 0, 1)

local Rocas = {}
Rocas.ABAJO = -7.5 -- studs respecto a los pies: la capa de abajo de la mina no se pica desde la orilla
Rocas.ARRIBA = 12 -- más el radio de la roca
Rocas.VENTAJA = 1.5 -- studs de ventaja de la que ya se pica: entre dos iguales no se salta de una a otra

export type Blanco = { roca: BasePart, debil: boolean, punto: Vector3 }

------------------------------------------------------------------ la lista, con las señales de la etiqueta
local lista: { BasePart }, sitio: { [Instance]: number } = {}, {}
local puesta = false

local function pon(x: Instance)
	if x:IsA("BasePart") and not sitio[x] then
		table.insert(lista, x)
		sitio[x] = #lista
	end
end
local function quita(x: Instance)
	local i = sitio[x]
	if i then
		local ultimo = lista[#lista]
		lista[i], sitio[ultimo] = ultimo, i
		lista[#lista], sitio[x] = nil, nil
	end
end

function Rocas.start()
	if puesta then
		return
	end
	puesta = true
	CollectionService:GetInstanceAddedSignal("Rock"):Connect(pon)
	CollectionService:GetInstanceRemovedSignal("Rock"):Connect(quita)
	for _, x in CollectionService:GetTagged("Rock") do
		pon(x)
	end
end

------------------------------------------------------------------ qué vale
-- ¿Sigue ahí y se puede picar desde esta altura? pies = altura Y de los pies del meca.
function Rocas.vale(roca: BasePart?, pies: number): boolean
	if not roca or not roca:IsDescendantOf(workspace) or not roca:HasTag("Rock") then
		return false
	end
	local alto = roca.Position.Y - pies
	return alto >= Rocas.ABAJO and alto <= Rocas.ARRIBA + DrillReach.radiusOf(roca)
end

-- De otro jugador (su mina o su Prisma de la Suerte): el servidor no deja picarla.
function Rocas.ajena(roca: BasePart): boolean
	local de = roca:GetAttribute("OwnerId")
	return de ~= nil and de ~= player.UserId
end
-- ¿Mete algo en la mochila? El Prisma de la Suerte y la Megaveta se pican también con ella llena.
function Rocas.carga(roca: BasePart): boolean
	return roca:GetAttribute("Lucky") ~= true and roca:GetAttribute("Megaveta") ~= true
end

-- Studs en llano desde el piloto hasta la cara de la roca.
function Rocas.hueco(roca: BasePart, desde: Vector3): number
	return ((roca.Position - desde) * PLANO).Magnitude - DrillReach.radiusOf(roca)
end

local function esRoca(pieza: Instance): boolean
	local x: Instance? = pieza
	while x and x ~= workspace do
		if x:HasTag("Rock") then
			return true
		end
		x = x.Parent
	end
	return false
end

-- ¿Se ve la roca desde el piloto? Tapan las paredes y el suelo; no tapan otras rocas, personajes, robots ni mecas.
function Rocas.despejada(desde: Vector3, roca: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	for _, hasta in { roca.Position, roca.Position + Vector3.new(0, roca.Size.Y * 0.4, 0) } do
		local fuera: { Instance } = CollectionService:GetTagged("Mecha")
		if player.Character then
			table.insert(fuera, player.Character)
		end
		for _ = 1, 6 do
			params.FilterDescendantsInstances = fuera
			local toca = workspace:Raycast(desde, hasta - desde, params)
			if not toca or toca.Instance == roca or toca.Instance:IsDescendantOf(roca) then
				return true
			end
			local estorbo: Instance? = if esRoca(toca.Instance) then toca.Instance else nil
			if not estorbo then
				local persona = toca.Instance:FindFirstAncestorOfClass("Model")
				estorbo = if persona and persona:FindFirstChildOfClass("Humanoid") then persona else nil
			end
			if not estorbo then
				break -- pared o suelo
			end
			table.insert(fuera, estorbo)
		end
	end
	return false
end

------------------------------------------------------------------ puntería
-- Con ratón o dedo: x, y = InputObject.Position. seguir = la roca que ya se picaba.
function Rocas.apuntada(x: number, y: number, dedo: boolean, seguir: BasePart?): Blanco?
	local roca, debil, punto = DrillPuntero.roca(x, y, dedo, seguir)
	return if roca and punto then { roca = roca, debil = debil, punto = punto } else nil
end

-- La roca que queda delante, sin apuntar: la más cercana y más de frente, contando desde su cara. Las de otro jugador no
-- cuentan. Con la mochila llena van antes las que no meten nada en ella.
function Rocas.delante(desde: Vector3, mira: Vector3, pies: number, seguir: BasePart?, llena: boolean?): Blanco?
	Rocas.start()
	local frente = mira * PLANO
	if frente.Magnitude < 0.05 then
		return nil
	end
	frente = frente.Unit
	local buenas = {}
	for _, roca in lista do
		local alto = roca.Position.Y - pies
		if alto >= Rocas.ABAJO and alto <= Rocas.ARRIBA + 8 and not Rocas.ajena(roca) then
			local plano = (roca.Position - desde) * PLANO
			local lejos = plano.Magnitude
			local cara = lejos - DrillReach.radiusOf(roca)
			if cara <= Catalogo.ALCANCE then
				local alinea = if lejos > 0.1 then plano.Unit:Dot(frente) else 1
				if alinea > 0.5 or roca == seguir and alinea > 0.2 then
					local nota = math.max(cara, 0) + (1 - alinea) * 8 - (if roca == seguir then Rocas.VENTAJA else 0) + (if llena and Rocas.carga(roca) then 100 else 0)
					table.insert(buenas, { roca = roca, nota = nota })
				end
			end
		end
	end
	table.sort(buenas, function(a, b)
		return a.nota < b.nota
	end)
	for i = 1, math.min(#buenas, 4) do
		local roca = buenas[i].roca
		if Rocas.vale(roca, pies) and Rocas.despejada(desde, roca) then
			return { roca = roca, debil = false, punto = Vector3.new(roca.Position.X, pies + 4.2, roca.Position.Z) }
		end
	end
	return nil
end

------------------------------------------------------------------ contacto
local piezas = setmetatable({}, { __mode = "k" }) -- [roca] = sus piezas (no cambian)
local unaRoca = RaycastParams.new()
unaRoca.FilterType = Enum.RaycastFilterType.Include

-- Punto de la cara de la roca que mira al codo, a la altura pedida (sin pasarse de lo que queda de ella: se va
-- rompiendo desde arriba). Devuelve el punto y la normal, de la roca hacia ti.
function Rocas.contacto(roca: BasePart, codo: Vector3, altura: number): (Vector3, Vector3)
	local suyas = piezas[roca]
	if not suyas then
		suyas = DrillReach.parts(roca)
		piezas[roca] = suyas
	end
	local suelo = roca.Position.Y - roca.Size.Y / 2
	local y = math.max(math.min(altura, RockWearController.topY(roca) - 0.4), suelo + 0.5)
	local centro = Vector3.new(roca.Position.X, y, roca.Position.Z)
	local punto = DrillReach.surfacePoint(suyas, codo, y) or centro
	if ((punto - codo) * PLANO).Magnitude < 1.5 then
		punto = centro -- con el codo metido en la roca no hay cara: se pica hacia dentro
	end
	local normal = (codo - punto) * PLANO
	normal = if normal.Magnitude > 0.05 then normal.Unit else Vector3.new(0, 0, 1)
	-- La cara que se ve de verdad (las rocas no son cajas): un rayo del codo a la roca.
	unaRoca.FilterDescendantsInstances = { roca }
	local hacia = centro:Lerp(punto, 0.7) - codo
	if hacia.Magnitude > 0.1 then
		local toca = workspace:Raycast(codo, hacia.Unit * (hacia.Magnitude + 6), unaRoca)
		if toca then
			punto = toca.Position
			if toca.Normal:Dot(codo - punto) > 0 then
				normal = toca.Normal
			end
		end
	end
	return punto, normal
end

-- Rocas vecinas a las que también llega el golpe, de la más cercana a la más lejana (las mismas que elige el servidor:
-- las que tapa una pared, desde el piloto o desde la roca, no cuentan). desde = dónde está el piloto.
function Rocas.vecinas(roca: BasePart, cuantas: number, desde: Vector3): { BasePart }
	local cerca = {}
	for _, otra in if cuantas > 0 then lista else {} do
		if otra ~= roca and otra:GetAttribute("FieldId") == roca:GetAttribute("FieldId") and otra:GetAttribute("OwnerId") == roca:GetAttribute("OwnerId")
			and otra:GetAttribute("Lucky") ~= true and math.abs(otra.Position.Y - roca.Position.Y) < 6 then
			local lejos = (otra.Position - roca.Position).Magnitude
			if lejos <= Catalogo.RADIO_VECINAS then
				table.insert(cerca, { roca = otra, lejos = lejos })
			end
		end
	end
	table.sort(cerca, function(a, b)
		return a.lejos < b.lejos
	end)
	local salen = {}
	for _, c in cerca do
		if #salen >= cuantas then
			break
		end
		if Rocas.despejada(desde, c.roca) and Rocas.despejada(roca.Position, c.roca) then
			table.insert(salen, c.roca)
		end
	end
	return salen
end

return Rocas
