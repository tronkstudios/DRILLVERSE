-- MECA DE MINA, en el servidor: subirse, guardarlo y picar con él las rocas de siempre. Aquí se decide todo; el
-- cliente solo pide («Call» y «Picar»). Comprar, montar en el hangar y equipar está en MechaService.
--
-- El personaje sigue siendo el del jugador: va sentado en la cabina y es quien anda (Humanoid con HipHeight alto);
-- el meca es una carcasa sin peso soldada a su raíz. No abre parcelas (eso lo hace el taladro), no gasta nada y no
-- guarda nada en cada golpe.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalogo = require(Shared.Mecha.MecaCatalogo)
local DrillReach = require(Shared.DrillReach)
local Formulas = require(Shared.Formulas)
local Legacy = require(Shared.Config.Legacy)
local MecaModelos = require(Shared.Mecha.MecaModelos)

local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)
local MechanicsService = require(script.Parent.MechanicsService)

local C = CFrame.new
local V = Vector3.new

local MecaMina = {}

local SALTO = 7 -- studs: para subir un escalón, no para salirse de la mina
local HUECO = 12.5 -- alto libre que hace falta para subirse
local BAJO = -7.5 -- hasta dónde baja el brazo desde los pies: la capa de abajo (a 12 studs) queda fuera
local SUBE = 12 -- y hasta dónde sube
local HOLGURA = 2 -- studs que el jugador ha podido andar mientras llegaba su golpe
local AVISO_LLENA = 4 -- segundos entre dos avisos de mochila llena
local SALTO_LEJOS, SALTO_PASO = 40, 120 -- studs y studs por segundo: más que eso no es andar, es que lo han llevado a otro sitio

type Jinete = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	modelo: Model,
	id: any,
	alto: number,
	ritmo: any,
	golpes: number,
	paso: number, -- la velocidad que le puso su meca
	donde: Vector3, -- dónde estaba en el último repaso, y cuándo
	cuando: number,
	conexiones: { RBXScriptConnection },
	antes: { [string]: any },
	broca: Tool?,
}

local jinetes: { [Player]: Jinete } = {}
local ctx: any -- lo que presta MechaService: { datos, combate, avisar, estado, carpeta, soldar }
local avisada: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

------------------------------------------------------------------ QUÉ MECA LLEVA
-- Los mecas que salen de las geodas se guardan en data.geodas.mecas = { [id] = true } (lote 13).
local function deGeodas(data: any): { [string]: any }
	local suyos = type(data.geodas) == "table" and data.geodas.mecas
	return type(suyos) == "table" and suyos or {}
end

function MecaMina.tieneGeoda(data: any, id: any): boolean
	return type(id) == "string" and deGeodas(data)[id] == true and Catalogo.geoda(id) ~= nil
end

-- El que lleva puesto: un número (catálogo) o un texto (geoda). nil si todavía no tiene ninguno.
function MecaMina.puesto(data: any, m: any): any
	if MecaMina.tieneGeoda(data, m.puesto) then
		return m.puesto
	end
	if m.equipped > 0 then
		return m.equipped
	end
	-- Sin ninguno comprado pero con uno de geoda: ese.
	local primero: string? = nil
	for id in deGeodas(data) do
		if MecaMina.tieneGeoda(data, id) and (not primero or id < primero) then
			primero = id
		end
	end
	return primero
end

-- Pintura de un meca suyo: los del hangar comparten una y cada uno de geoda lleva la propia (1 = de fábrica).
function MecaMina.pintura(m: any, id: any): number
	if type(id) == "string" then
		return if type(m.pinturas) == "table" and type(m.pinturas[id]) == "number" then m.pinturas[id] else 1
	end
	return m.paint or 1
end

-- Lo que pica ahora mismo. No se guarda al subir: el de geoda sube con tu mejor meca, también si la obra acaba montado.
local function fichaDe(j: Jinete, data: any): (number, any)
	local nivel = Catalogo.fuerza(j.id, ctx.datos(data).tier)
	return nivel, Catalogo.LISTA[nivel]
end

------------------------------------------------------------------ SUBIRSE
local function cuerpo(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and humanoid and root and root:IsA("BasePart") and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil, nil, nil
end

local function rayo(desde: Vector3, hacia: Vector3, fuera: { Instance }): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = fuera
	params.RespectCanCollide = true
	return workspace:Raycast(desde, hacia, params)
end

-- Una caja «CuevaZona» con SinMeca = true: ahí dentro no cabe, así que se guarda solo.
local function prohibido(punto: Vector3): boolean
	for _, zona in CollectionService:GetTagged("CuevaZona") do
		if zona:IsA("BasePart") and zona:GetAttribute("SinMeca") == true then
			local p, s = zona.CFrame:PointToObjectSpace(punto), zona.Size / 2
			if math.abs(p.X) <= s.X and math.abs(p.Y) <= s.Y and math.abs(p.Z) <= s.Z then
				return true
			end
		end
	end
	return false
end

local function deViaje(player: Player, character: Model): boolean
	return character:GetAttribute("Riding") == true or character:GetAttribute("OnRails") == true or player:GetAttribute("Viajando") ~= nil
end

local function carga(j: Jinete, data: any)
	local parte = math.clamp(data.backpackCount / math.max(Formulas.backpackCapacity(data), 1), 0, 1)
	parte = if parte >= 1 then 1 else math.floor(parte * 20) / 20 -- de 5 en 5 %: no hace falta mandar más
	if j.modelo:GetAttribute("Carga") ~= parte then
		j.modelo:SetAttribute("Carga", parte)
	end
end

-- Para que el cuerpo del meca no atraviese las rocas ni las paredes: un marco hueco a media altura. Es hueco porque
-- el Humanoid busca el suelo con rayos por debajo de la raíz; así nunca encuentra una pieza suya.
local function parachoques(modelo: Model, base: BasePart)
	local lado, alto, centro = 2.8, 3.2, 4.6
	for _, s in { { 0, -lado, 2 * lado, 0.4 }, { 0, lado, 2 * lado, 0.4 }, { -lado, 0, 0.4, 2 * lado }, { lado, 0, 0.4, 2 * lado } } do
		local p = Instance.new("Part")
		p.Name = "Parachoques"
		p.Size = V(s[3], alto, s[4])
		p.CFrame = base.CFrame * C(s[1], centro - 0.2, s[2])
		p.Transparency = 1
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false
		p.Massless = true
		p.CustomPhysicalProperties = PhysicalProperties.new(0.01, 0, 0, 100, 1) -- resbala: no se engancha en las esquinas
		p.Anchored = true
		ctx.soldar(base, p)
		p.Parent = modelo
	end
end

-- Por qué no puede subirse ahora mismo (o nil si puede).
local function impedimento(player: Player, character: Model, humanoid: Humanoid, root: BasePart): string?
	if deViaje(player, character) or humanoid.SeatPart or root.Anchored then
		return "Termina el viaje antes de subir a tu meca"
	end
	if prohibido(root.Position) then
		return "Aquí dentro no cabe tu meca"
	end
	return nil
end

function MecaMina.jinete(player: Player): Jinete?
	return jinetes[player]
end

-- Baja al jugador y quita el meca. No rompe ni pierde nada.
function MecaMina.guardar(player: Player, aviso: string?): boolean
	local j = jinetes[player]
	if not j then
		return false
	end
	jinetes[player] = nil
	for _, c in j.conexiones do
		c:Disconnect()
	end
	j.modelo:Destroy()
	local humanoid = j.humanoid
	if humanoid.Parent then
		local data = DataService.get(player)
		humanoid.HipHeight = j.antes.HipHeight
		humanoid.UseJumpPower = j.antes.UseJumpPower
		humanoid.JumpPower = j.antes.JumpPower
		humanoid.JumpHeight = j.antes.JumpHeight
		humanoid.WalkSpeed = if data then Formulas.walkSpeed(data) else j.antes.WalkSpeed
		if j.broca and j.broca:IsDescendantOf(player) and humanoid.Health > 0 then
			humanoid:EquipTool(j.broca) -- vuelve a tener en la mano lo que llevaba
		end
	end
	player:SetAttribute("MecaMontado", nil)
	player:SetAttribute("MecaModo", nil)
	ctx.combate(player, true)
	if player.Parent then
		if aviso then
			ctx.avisar(player, aviso)
		end
		ctx.estado(player)
	end
	return true
end

-- Sube al jugador al meca que lleva puesto, donde esté. Devuelve true, o false y el motivo.
function MecaMina.montar(player: Player): (boolean, string?)
	local data = DataService.get(player)
	local character, humanoid, root = cuerpo(player)
	if not data or not character or not humanoid or not root or jinetes[player] then
		return false, nil
	end
	local m = ctx.datos(data)
	local id = MecaMina.puesto(data, m)
	if not id then
		return false, "Aún no tienes ningún meca: míralos en el hangar"
	end
	local motivo = impedimento(player, character, humanoid, root)
	if motivo then
		return false, motivo
	end
	local fuera = { character, ctx.carpeta() }
	local suelo = rayo(root.Position, V(0, -14, 0), fuera)
	if not suelo then
		return false, "Pisa el suelo para subir a tu meca"
	end
	if rayo(suelo.Position + V(0, 1, 0), V(0, HUECO, 0), fuera) then
		return false, "Aquí el techo es bajo: sal a un sitio más alto"
	end

	local modelo = MecaModelos.construir(id, { pintura = MecaMina.pintura(m, id), casco = false })
	modelo.Name = "Meca de " .. player.Name
	modelo.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- o se ve entero o no se ve: nunca a trozos
	modelo:SetAttribute("OwnerUserId", player.UserId)
	modelo:SetAttribute("PicaN", 0)
	local base = modelo.PrimaryPart :: BasePart
	-- De la suela del meca al centro de la raíz del personaje. Con cuerpo R6 va de pie en la cabina.
	local r6 = humanoid.RigType == Enum.HumanoidRigType.R6
	local alto: number = if r6 then modelo:GetAttribute("CockpitFloor") + 3 else modelo:GetAttribute("PilotoY")
	local ficha = Catalogo.LISTA[Catalogo.fuerza(id, m.tier)]
	local j: Jinete = {
		player = player, character = character, humanoid = humanoid, root = root, modelo = modelo,
		id = id, alto = alto, ritmo = DrillReach.cadence(), golpes = 0, conexiones = {},
		paso = Formulas.walkSpeed(data) * ficha.paso,
		donde = suelo.Position, cuando = os.clock(),
		antes = {
			HipHeight = humanoid.HipHeight, WalkSpeed = humanoid.WalkSpeed, UseJumpPower = humanoid.UseJumpPower,
			JumpPower = humanoid.JumpPower, JumpHeight = humanoid.JumpHeight,
		},
		broca = character:FindFirstChildOfClass("Tool"),
	}
	humanoid:UnequipTools()
	humanoid.Sit = false
	humanoid.HipHeight = alto - root.Size.Y / 2 - (if r6 then 2 else 0)
	humanoid.WalkSpeed = j.paso
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = SALTO

	local mira = root.CFrame.LookVector * V(1, 0, 1)
	mira = if mira.Magnitude > 0.1 then mira.Unit else V(0, 0, -1)
	local pies = CFrame.lookAt(suelo.Position, suelo.Position + mira)
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(pies * C(0, alto, 0))
	modelo:PivotTo(pies * C(0, base.Size.Y / 2, 0))
	parachoques(modelo, base)
	carga(j, data)
	ctx.soldar(root, base)
	modelo.Parent = ctx.carpeta()
	MecaModelos.soltar(modelo)
	CollectionService:AddTag(modelo, "Mecha")
	jinetes[player] = j
	-- Montado no se lleva nada en la mano: pica el meca.
	table.insert(j.conexiones, character.ChildAdded:Connect(function(cosa)
		if cosa:IsA("Tool") then
			task.defer(function()
				if jinetes[player] == j and cosa.Parent == character then
					humanoid:UnequipTools()
				end
			end)
		end
	end))
	table.insert(j.conexiones, character:GetAttributeChangedSignal("Riding"):Connect(function()
		if character:GetAttribute("Riding") then
			MecaMina.guardar(player)
		end
	end))
	table.insert(j.conexiones, player:GetAttributeChangedSignal("Viajando"):Connect(function()
		if player:GetAttribute("Viajando") then
			MecaMina.guardar(player)
		end
	end))
	ctx.combate(player, false)
	player:SetAttribute("MecaModo", "mina")
	player:SetAttribute("MecaMontado", id)
	ctx.estado(player)
	return true, nil
end

-- Cambia de meca o de pintura sin bajarse.
function MecaMina.refrescar(player: Player)
	if jinetes[player] then
		MecaMina.guardar(player)
		local bien, motivo = MecaMina.montar(player)
		if not bien and motivo then
			ctx.avisar(player, motivo)
		end
	end
end

------------------------------------------------------------------ PICAR
local function esRoca(pieza: Instance?): Instance?
	local nodo = pieza
	while nodo and nodo ~= workspace do
		if nodo:HasTag("Rock") then
			return nodo
		end
		nodo = nodo.Parent
	end
	return nil
end

-- ¿Se ve la roca sin una pared en medio, desde el piloto o desde otro punto? Otras rocas y los jugadores no tapan.
local function seVe(j: Jinete, rock: BasePart, otro: Vector3?): boolean
	local desde = otro or j.root.Position
	for _, hasta in { rock.Position, rock.Position + V(0, rock.Size.Y * 0.4, 0) } do
		local fuera: { Instance } = { j.character, ctx.carpeta() }
		for _ = 1, 6 do
			local toca = rayo(desde, hasta - desde, fuera)
			if not toca or toca.Instance == rock or toca.Instance:IsDescendantOf(rock) then
				return true
			end
			local estorbo: Instance? = esRoca(toca.Instance)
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

-- Lo mismo que puede señalar el cliente: a su altura, a su alcance y a la vista. La capa de abajo no se pica desde la orilla.
function MecaMina.alcanza(j: Jinete, rock: BasePart): boolean
	local radio = DrillReach.radiusOf(rock)
	local d = rock.Position - j.root.Position
	local alto = d.Y + j.alto -- sobre los pies del meca
	if alto < BAJO or alto > SUBE + radio then
		return false
	end
	if math.sqrt(d.X * d.X + d.Z * d.Z) > Catalogo.ALCANCE + radio + HOLGURA then
		return false
	end
	return seVe(j, rock)
end

local function remotoLegado(...)
	local remotos = ReplicatedStorage:FindFirstChild("Remotes")
	local r = remotos and remotos:FindFirstChild("LegacyFx")
	if r and r:IsA("RemoteEvent") then
		r:FireClient(...)
	end
end

-- Un golpe del meca. pedido = { roca = BasePart, debil = ¿ha dado en el punto débil? }. Mismas reglas que el
-- taladro de mano (GameService.onDrill): ritmo, distancia, parcela abierta, mina de su dueño y mochila.
function MecaMina.picar(player: Player, pedido: any)
	local j = jinetes[player]
	local data = DataService.get(player)
	if not j or not data or type(pedido) ~= "table" or not j.root.Parent or j.humanoid.Health <= 0 then
		return
	end
	local rock = pedido.roca
	if typeof(rock) ~= "Instance" or not rock:IsA("BasePart") or not rock:HasTag("Rock") or not rock:IsDescendantOf(workspace) then
		return
	end
	local now = os.clock()
	if not DrillReach.spend(j.ritmo, now, Catalogo.RITMO) or not MecaMina.alcanza(j, rock) then
		return
	end
	local fieldId, ownerId = rock:GetAttribute("FieldId"), rock:GetAttribute("OwnerId")
	local lucky = rock:GetAttribute("Lucky") == true
	local sinMochila = lucky or rock:GetAttribute("Megaveta") == true -- no meten nada en ella: se pican también llena
	if ownerId then
		if ownerId ~= player.UserId then
			ctx.avisar(player, if lucky then "Este Bloque de la Suerte es de otro jugador" else "Esta mina es de otro jugador")
			return
		end
	elseif not Formulas.fieldUnlocked(data, fieldId) then
		ctx.avisar(player, "Esta zona está cerrada: mira lo que pide su puerta")
		return
	end
	local capacidad = Formulas.backpackCapacity(data)
	if not sinMochila and data.backpackCount >= capacidad then
		if now - (avisada[player] or -math.huge) >= AVISO_LLENA then
			avisada[player] = now
			ctx.avisar(player, "¡Mochila llena! Pulsa VENDER para vaciarla")
		end
		carga(j, data)
		return
	end

	local nivel, ficha = fichaDe(j, data)
	local golpe = Catalogo.golpe(nivel, Formulas.power(data), Formulas.hitsPerSecond(data))
		* MechanicsService.hitMultiplier(player, data, rock, pedido.debil == true)
	local legacy = Legacy.effects(data) -- piezas de La Estirpe, como a pie
	local azar = math.random()
	if azar < legacy.crit then
		golpe *= 3
	elseif azar < legacy.crit + legacy.double then
		golpe *= 2
	end

	-- Lo ven todos: el punto de contacto y el contador de golpes van en el modelo del meca.
	local centro = rock.Position
	local punto = DrillReach.surfacePoint(DrillReach.parts(rock), j.root.Position, math.max(centro.Y, j.root.Position.Y - j.alto + 1.5))
	j.golpes += 1
	j.modelo:SetAttribute("Pica", punto or centro)
	j.modelo:SetAttribute("PicaN", j.golpes)

	local rota = false
	local function pega(r: BasePart, fuerza: number): boolean
		local def, valor
		GameService.enPersona(player, function()
			def, valor = GameService.damageRock(r, fuerza, player)
		end)
		if def then
			GameService.collect(player, data, r, def, (valor or 0) * ficha.mineral)
			rota = true
			return true
		end
		return false
	end
	local partida = pega(rock, golpe)

	-- Rocas de alrededor, de la más cercana a la más lejana: la misma mina y la misma capa.
	local onda, radio, cadena = 0, 0, false
	if legacy.wave > 0 then
		data.legacy.hits += 1
		if data.legacy.hits >= 12 then
			data.legacy.hits = 0
			onda, radio = golpe * legacy.wave, 16
			remotoLegado(player, "wave", centro)
		end
	end
	if partida and legacy.chain > 0 and onda == 0 then
		onda, radio, cadena = golpe * legacy.chain, 18, true
	end
	if not lucky and (ficha.rocas > 1 or onda > 0) then
		local cerca = {}
		local lejos = math.max(Catalogo.RADIO_VECINAS, radio)
		for _, otra in CollectionService:GetTagged("Rock") do
			if otra ~= rock and otra:IsA("BasePart") and otra:GetAttribute("FieldId") == fieldId and otra:GetAttribute("OwnerId") == ownerId
				and otra:GetAttribute("Lucky") ~= true and math.abs(otra.Position.Y - centro.Y) < 6 then
				local d = (otra.Position - centro).Magnitude
				if d <= lejos then
					table.insert(cerca, { roca = otra, d = d })
				end
			end
		end
		table.sort(cerca, function(a, b)
			return a.d < b.d
		end)
		-- Las que tapa una pared no cuentan ni gastan sitio: ni desde el piloto ni desde la roca golpeada.
		local i = 0
		for _, c in cerca do
			if data.backpackCount >= capacidad or (i >= ficha.rocas - 1 and (onda == 0 or cadena and i >= 1)) then
				break
			end
			if not seVe(j, c.roca, nil) or not seVe(j, c.roca, centro) then
				continue
			end
			i += 1
			local fuerza = if i < ficha.rocas and c.d <= Catalogo.RADIO_VECINAS then golpe * Catalogo.VECINAS else 0
			if onda > 0 and c.d <= radio and (not cadena or i == 1) then
				fuerza += onda
				if cadena then
					remotoLegado(player, "chain", centro, c.roca.Position)
				end
			end
			if fuerza > 0 then
				pega(c.roca, fuerza)
			end
		end
	end
	if rota then
		GameService.sync(player)
	end
	carga(j, data)
end

------------------------------------------------------------------ CADA POCO
-- Repaso de los que van montados: se guarda solo donde no cabe o en un viaje, sigue el paso de tus Botas y enseña
-- cuánto llevas en la mochila.
local function trasladado(j: Jinete): boolean
	local ahora, aqui = os.clock(), j.root.Position
	local lejos, rato = (aqui - j.donde).Magnitude, math.max(ahora - j.cuando, 0.05)
	j.donde, j.cuando = aqui, ahora
	return lejos > SALTO_LEJOS and lejos / rato > SALTO_PASO
end

function MecaMina.repaso()
	for player, j in jinetes do
		local data = DataService.get(player)
		if not player.Parent or player.Character ~= j.character or not j.root.Parent or not j.modelo.Parent or j.humanoid.Health <= 0 or not data then
			MecaMina.guardar(player)
		elseif deViaje(player, j.character) or player:GetAttribute("OpenWorld") == true or j.humanoid.SeatPart or trasladado(j) then
			MecaMina.guardar(player)
		elseif prohibido(j.root.Position) then
			MecaMina.guardar(player, "Aquí dentro no cabe tu meca: te espera fuera")
		else
			local mio = Formulas.walkSpeed(data)
			local _, ficha = fichaDe(j, data)
			local paso, va = mio * ficha.paso, j.humanoid.WalkSpeed
			-- Al comprar Botas se vuelve a poner el paso de a pie. Lo que frene o empuje otro (un golpe, un viento) no se toca.
			if math.abs(va - paso) > 0.01 and (math.abs(va - mio) < 0.01 or math.abs(va - j.paso) < 0.01) then
				j.humanoid.WalkSpeed, j.paso = paso, paso
			end
			carga(j, data)
		end
	end
end

function MecaMina.iniciar(prestado: any)
	ctx = prestado
	task.spawn(function()
		while true do
			task.wait(0.4)
			local bien, err = pcall(MecaMina.repaso)
			if not bien then
				warn("[MecaMina] repaso:", err)
			end
		end
	end)
end

return MecaMina
