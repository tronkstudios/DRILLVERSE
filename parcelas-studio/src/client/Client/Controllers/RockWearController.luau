-- Rocas que se van rompiendo desde arriba (solo visual, en el cliente).
-- Cuando una roca pierde vida, se esconden sus piezas originales y se pone en su sitio el
-- modelo desgastado que calcula Shared/RockWear.lua (hay un modelo distinto para cada forma de
-- roca y cada nivel de desgaste). Al pasar de nivel saltan cascotes y polvo desde el borde roto.
-- La roca del servidor no se toca: sigue ahí (invisible) para los clics y los choques, y cuando
-- la roca se regenera o se rompe del todo se quita el modelo desgastado.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RockWear = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RockWear"))
local Effects = require(script.Parent.Effects)
local RockFeel = require(script.Parent.RockFeel)
local RockWearDespiece = require(script.Parent.RockWearDespiece)
local Looks = require(ReplicatedStorage.Shared.MineralLooks)
local PicarEventos = require(ReplicatedStorage.Shared.PicarEventos)

local MineralHD = require(ReplicatedStorage.Shared.MineralHD)
local Facetario = require(ReplicatedStorage.Shared.Facetario)
local MineralEsculpido = require(ReplicatedStorage.Shared.MineralEsculpido)
local player = Players.LocalPlayer

local RockWearController = {}

local MAX_DISTANCE = 220 -- más lejos no se calcula el desgaste (no se vería)
local JOLT_PUSH = 0.16 -- studs que se desplaza la roca con un golpe
local JOLT_TILT = 0.045 -- rad que se inclina
local JOLT_DECAY = 13 -- cuanto más alto, antes deja de temblar
local JOLT_SPEED = 46 -- rad/s del temblor
local COPY_HOLD = 4 -- s sin golpes antes de devolver su sitio a una roca entera
local JOLT_PARTS = 110 -- con más piezas que estas, la roca no se sacude (móvil)
local FORESEEN = 0.6 -- s que se mantiene una etapa adelantada mientras el servidor no la confirma
local LEFTOVER = 0.3 -- s que espera el modelo de una roca quitada a que llegue el aviso de que se ha roto
-- Cosas que cuelgan de la roca pero no son roca: flecha de racha (se mueve), punto débil (lo
-- cambia de sitio el servidor), capa de hielo, dinamita y agujas de una veta. No se copian ni se cortan.
local NOT_ROCK = { Mark = true, Weak = true, IceShell = true, Dinamita = true, Veta = true }

-- Minerales esculpidos (Shared/MineralEsculpido): dos piezas por roca, así que llegan más lejos que los de antes.
local RADIO = { 55, 95, 135 } -- studs a los que se ven esculpidos, según la calidad del dispositivo (RockFeel.tier)
local ROCAS = { 12, 28, 44 } -- cuántos a la vez
local ANTES = 260 -- studs desde los que se van esculpiendo, para que al llegar ya estén

-- Aviso de que una roca ha bajado de etapa: function(rock, stage, position, info).
RockWearController.onStage = nil :: ((BasePart, number, Vector3, any) -> ())?

type Entry = {
	hd: boolean,
	yaw: number,
	rock: BasePart,
	stage: number,
	model: Model?,
	hidden: { BasePart },
	connections: { RBXScriptConnection },
	base: CFrame,
	parts: number,
	jolt: number, -- fuerza del temblor en curso (0 = quieta)
	joltAge: number,
	joltAxis: Vector3, -- hacia dónde la empuja el golpe
	touched: number,
	told: number, -- última etapa anunciada: cada una se cuenta una vez por roca
	foreseen: number?, -- hasta cuándo vale la etapa que se ha adelantado al servidor
	ready: any, -- modelo de la etapa siguiente, ya hecho: { stage, model, base, light }
	late: boolean?, -- ha cambiado de etapa y su figura todavía se está esculpiendo: se cambia en cuanto esté
	gone: boolean?, -- se acaba de romper: no se le vuelve a poner modelo
}

local entries: { [BasePart]: Entry } = {}
-- Rocas con dibujo propio (el Prisma de la Suerte): { model, topY(), jolt(from, strength), stage() }.
-- Su desgaste lo lleva quien las dibuja; aquí solo se le pregunta.
local custom: { [BasePart]: any } = {}
function RockWearController.setCustom(rock: BasePart, look: any)
	custom[rock] = look
end
local folder: Folder? = nil

local function container(): Folder
	if not folder or not folder.Parent then
		local new = Instance.new("Folder")
		new.Name = "RockWear"
		new.Parent = workspace
		folder = new
	end
	return folder :: Folder
end

-- Copia solo de adorno: conserva forma y color, pero nada que el juego pueda confundir con una roca.
-- Clone() se lleva las etiquetas y los atributos: en el cobre y en los racimos la propia roca es la
-- gema, así que la copia llegaba al mundo con "Rock" y "HP", este mismo módulo la registraba y la
-- volvía a copiar en cadena hasta el límite de Roblox (80 rocas fantasma por cada roca tocada).
local function decorCopy(source: BasePart): BasePart
	local copy = source:Clone()
	copy:ClearAllChildren()
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	for name in copy:GetAttributes() do
		copy:SetAttribute(name, nil)
	end
	copy.Name = "Adorno"
	copy.LocalTransparencyModifier = 0
	return copy
end

local function groundY(rock: BasePart): number
	local spawn = rock:GetAttribute("SpawnPos")
	return if typeof(spawn) == "Vector3" then spawn.Y else rock.Position.Y - rock.Size.Y / 2
end

local function heightOf(rock: BasePart): number
	local known = rock:GetAttribute("Height")
	if typeof(known) == "number" then
		return math.max(known, 1)
	end
	-- Altura real: de la base a la pieza más alta (los minerales sobresalen un poco).
	local ground = groundY(rock)
	local top = rock.Position.Y + rock.Size.Y / 2
	for _, d in rock:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			top = math.max(top, d.Position.Y + d.Size.Y / 2)
		end
	end
	return math.max(top - ground, 1)
end

local function drop(entry: Entry) -- quita el modelo que estaba preparado
	if entry.ready then
		entry.ready.model:Destroy()
		entry.ready = nil
	end
end

local function restore(entry: Entry)
	if entry.model then
		entry.model:Destroy()
		entry.model = nil
	end
	for _, part in entry.hidden do
		if part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
	entry.hidden = {}
end

local function oreLook(rock: BasePart): (Color3, Enum.Material)
	local color = rock:GetAttribute("OreColor")
	local glow = rock:FindFirstChildOfClass("PointLight") ~= nil
	return if typeof(color) == "Color3" then color else rock.Color, if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
end

local function seedOf(rock: BasePart): number
	local p = rock.Position
	return math.floor(math.abs(p.X * 13 + p.Z * 7 + p.Y)) % 1000
end

-- Modelo de cerca de una roca en una etapa, sin ponerlo todavía en el mundo. nil = todavía se está esculpiendo.
local function detailed(entry: Entry, stage: number, ground: number, height: number): (Model?, CFrame, Vector3)
	local rock = entry.rock
	local spawn = rock:GetAttribute("SpawnPos")
	local foot = if typeof(spawn) == "Vector3" then spawn else Vector3.new(rock.Position.X,ground,rock.Position.Z)
	local radius = rock:GetAttribute("Radius")
	local width = if typeof(radius) == "number" then radius*1.86 else math.max(rock.Size.X,rock.Size.Z)*1.21
	local base = CFrame.new(foot) * CFrame.Angles(0,entry.yaw,0)
	local id, layer = rock:GetAttribute("RockId"), rock:GetAttribute("Fila")
	if MineralEsculpido.tiene(id) then
		MineralEsculpido.pedir(id, layer, stage, 3)
		return MineralEsculpido.crear(id, layer, stage, base, MineralEsculpido.lado(width / 1.86), RockFeel.tier() == 3), base, foot
	end
	return MineralHD.crear(id,base,width,height,stage,RockFeel.tier()==1), base, foot
end

-- La roca ha perdido una etapa: saltan trozos y se avisa a quien escuche, una sola vez por etapa.
local function announce(entry: Entry, stage: number, top: Vector3, ground: number, oreColor: Color3)
	if stage <= entry.told then
		return
	end
	entry.told = stage
	local rock = entry.rock
	local info = PicarEventos.fichaFractura(rock, stage, top)
	if not PicarEventos.atendido("efectos", "fractura") then
		Effects.stage(top, rock.Color, oreColor, info.material, stage, ground, info)
	end
	local notify = RockWearController.onStage
	if notify then
		notify(rock, stage, top, info)
	end
	PicarEventos.emitir("fractura", info)
end

-- copy = también con la roca entera: se enseña una copia exacta para poder sacudirla.
local function apply(entry: Entry, stage: number, animate: boolean, copy: boolean?)
	local rock = entry.rock
	local previous = entry.stage
	entry.stage = stage
	if entry.hd and entry.model and entry.model:GetAttribute("Esculpida") then
		local id = rock:GetAttribute("RockId")
		if MineralEsculpido.tiene(id) and not MineralEsculpido.pedir(id, rock:GetAttribute("Fila"), stage, 4) then
			entry.late = true -- se queda la figura que hay; los avisos y los trozos no esperan
			if animate and stage > previous then
				local ground = groundY(rock)
				announce(entry, stage, Vector3.new(rock.Position.X, RockWear.cutY(ground, heightOf(rock), stage), rock.Position.Z), ground, (oreLook(rock)))
			end
			return
		end
	end
	entry.late = nil
	restore(entry)
	if not entry.hd then
		drop(entry)
	end
	if stage <= 0 and not copy then
		return
	end

	-- Piezas de la roca entera (la principal primero).
	local pieces: { RockWear.Piece } = {}
	local sources: { BasePart } = {}
	local gem: BasePart? = nil -- el mineral de esta roca: con su forma asoma por la rotura
	local function take(part: BasePart)
		if part.Transparency >= 1 then
			return
		end
		table.insert(pieces, { cf = part.CFrame, size = part.Size, color = part.Color, material = part.Material, transparency = part.Transparency, source = part, stone = part:GetAttribute("Stone") == true, gem = part:GetAttribute("Gem") == true, crystal = part:GetAttribute("Crystal") == true })
		if not gem and part.Name == "Gema" then
			gem = part
		end
		table.insert(sources, part)
	end
	take(rock)
	local function walk(parent: Instance)
		for _, d in parent:GetChildren() do
			if NOT_ROCK[d.Name] then
				continue
			end
			if d:IsA("BasePart") then
				take(d)
			end
			walk(d)
		end
	end
	walk(rock)
	if #pieces == 0 or sources[1] ~= rock then
		return -- la roca está escondida (regenerándose): nada que mostrar
	end

	local ground, height = groundY(rock), heightOf(rock)
	local oreColor, oreMaterial = oreLook(rock)
	if entry.hd and not rock:GetAttribute("Lucky") and (MineralEsculpido.tiene(rock:GetAttribute("RockId")) or MineralHD.tiene(rock:GetAttribute("RockId"))) then
		local model, base, foot
		local ready = entry.ready
		if ready and ready.stage == stage and ready.light == (RockFeel.tier() == 1) and ready.yaw == entry.yaw then
			model, base, foot = ready.model, ready.base, ready.foot -- estaba hecho: aquí solo se pone
			entry.ready = nil
		else
			model, base, foot = detailed(entry, stage, ground, height)
		end
		drop(entry)
		if model then
			entry.model = model
			entry.base = base
			entry.parts = #model:GetChildren()
			local sculpted = model:GetAttribute("Esculpida") == true
			for _, part in sources do
				if sculpted and part.Name == "Aro" then
					continue -- el aro de rareza del suelo se sigue viendo
				end
				part.LocalTransparencyModifier = 1
				table.insert(entry.hidden,part)
			end
			model.Parent = container()
			if animate and stage > previous then
				announce(entry, stage, Vector3.new(foot.X,RockWear.cutY(ground,height,stage),foot.Z), ground, oreColor)
			end
			return
		end
	end
	local worn = RockWear.slice(pieces, ground, height, stage, oreColor, oreMaterial, seedOf(rock))

	local model = Instance.new("Model")
	model.Name = "Worn"
	for index, piece in worn do
		-- Los minerales conservan su forma tallada; la piedra se rehace en bloques.
		local shape = if piece.kind == "ore" then gem elseif piece.gem then piece.source else nil
		local part: BasePart
		if shape then
			part = decorCopy(shape)
		elseif piece.stone then
			part = Looks.stone(index)
		else
			part = Instance.new("Part");
			(part :: any).TopSurface = Enum.SurfaceType.Smooth;
			(part :: any).BottomSurface = Enum.SurfaceType.Smooth
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = piece.kind == nil and not piece.gem
		if piece.kind == "ore" and shape then
			local full = shape.Size
			part.Size = full * (piece.size.X * 1.7 / math.max(full.X, full.Y, full.Z))
		else
			part.Material = piece.material
			part.Color = piece.color
			part.Transparency = piece.transparency
			part.Size = piece.size
		end
		part.CFrame = piece.cf
		part.Parent = model
	end
	local base = CFrame.new(rock.Position.X, ground, rock.Position.Z)
	model.WorldPivot = base -- se inclina desde el suelo
	model.Parent = container()
	entry.model = model
	entry.base = base
	entry.parts = #worn
	for _, part in sources do
		part.LocalTransparencyModifier = 1
		table.insert(entry.hidden, part)
	end

	if animate and stage > previous then
		-- Se desprende un trozo: fragmentos del material de la roca desde el borde roto.
		announce(entry, stage, Vector3.new(rock.Position.X, RockWear.cutY(ground, height, stage), rock.Position.Z), ground, oreColor)
	end
end

local function refresh(entry: Entry, animate: boolean)
	local rock = entry.rock
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	if typeof(hp) ~= "number" or typeof(maxHp) ~= "number" then
		return
	end
	local stage = RockWear.stageOf(hp, maxHp)
	if entry.foreseen then -- hay una etapa adelantada a la espera del servidor
		if stage < entry.stage and os.clock() < entry.foreseen then
			return -- son los golpes de antes, que van llegando
		end
		animate = animate and stage >= entry.stage -- si no se confirma, la roca vuelve a su sitio sin ruido
		entry.foreseen = nil
	end
	if stage == entry.stage then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if stage > 0 and root and root:IsA("BasePart") and (root.Position - rock.Position).Magnitude > MAX_DISTANCE then
		return
	end
	apply(entry, stage, animate)
end

-- La roca acusa un golpe en el mismo fotograma (PicarEventos lo llama con cada impacto). Los del meca y los
-- robots también la sacuden. Los tuyos, además, bajan de etapa sin esperar al servidor.
local function struck(info: any)
	local rock = info.roca
	local entry = rock and entries[rock]
	if not entry or not rock.Parent then
		return
	end
	if info.fuente ~= "mano" then
		local strength = info.fuerza * (if info.ultimo then 1.5 elseif info.primero then 1.35 else 1)
		RockWearController.jolt(rock, info.posicion + info.normal * 4, RockFeel.profile(info.material).jolt * strength)
	end
	if not info.mio or info.helada or info.ultimo or info.mordisco <= 0 then
		return
	end
	local stage = RockWear.stageOf(info.vida, 1)
	if stage > entry.stage then
		entry.foreseen = os.clock() + FORESEEN
		apply(entry, stage, true)
		task.delay(FORESEEN + 0.05, function()
			if entries[rock] == entry and entry.foreseen and os.clock() >= entry.foreseen then
				refresh(entry, false)
			end
		end)
	end
end

-- Modelos de rocas que acaban de desaparecer. El aviso de rotura llega a la vez, pero no siempre antes: se
-- guardan un momento por si hay que hacerlos saltar en trozos.
local leftovers: { { model: Model, base: CFrame, position: Vector3, at: number } } = {}

local function untrack(rock: Instance)
	local entry = entries[rock :: BasePart]
	if entry then
		entries[rock :: BasePart] = nil
		for _, connection in entry.connections do
			connection:Disconnect()
		end
		if entry.model and entry.hd and entry.touched > 0 then
			table.insert(leftovers, { model = entry.model, base = entry.base, position = entry.rock.Position, at = os.clock() })
			entry.model = nil
		end
		drop(entry)
		restore(entry)
	end
end

-- La roca de ese punto se ha roto: lo que se ve de ella salta en sus propios trozos. Devuelve true si salta.
function RockWearController.romper(position: Vector3, info: any): boolean
	local model, base
	for rock, entry in entries do
		if entry.model and entry.hd and (rock.Position - position).Magnitude < 1 then
			model, base = entry.model, entry.base
			entry.model, entry.gone = nil, true
			break
		end
	end
	for i, left in leftovers do
		if not model and (left.position - position).Magnitude < 1 then
			model, base = left.model, left.base
			table.remove(leftovers, i)
			break
		end
	end
	if not model then
		return false
	end
	if model:GetAttribute("Esculpida") then -- su figura es una sola malla: en su sitio van sus trozos
		local count = RockWearDespiece.cuantos(base, info)
		local pieces = if count > 0 then MineralEsculpido.trozos(model:GetAttribute("Mineral"), base, model:GetAttribute("Lado"), model:GetAttribute("Desgaste"), count) else nil
		model:Destroy()
		if not pieces then
			return false
		end
		pieces.Parent = container()
		model = pieces
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return RockWearDespiece.lanzar(model, base, if info.mio and root and root:IsA("BasePart") then root.Position else nil, info)
end

local function track(rock: Instance)
	if not rock:IsA("BasePart") or rock:GetAttribute("Lucky") or entries[rock] or (folder and rock:IsDescendantOf(folder)) then
		return -- segunda barrera: lo que cuelga de RockWear es adorno, nunca una roca
	end
	local entry: Entry = { hd = false, yaw = 0, rock = rock, stage = 0, model = nil, hidden = {}, connections = {}, base = CFrame.new(), parts = 0, jolt = 0, joltAge = 0, joltAxis = Vector3.xAxis, touched = 0, told = 0, foreseen = nil, ready = nil }
	entries[rock] = entry
	table.insert(entry.connections, rock:GetAttributeChangedSignal("HP"):Connect(function()
		refresh(entry, true)
	end))
	table.insert(entry.connections, rock:GetAttributeChangedSignal("MaxHP"):Connect(function()
		refresh(entry, false)
	end))
	refresh(entry, false)
end

-- Altura hasta la que llega ahora mismo una roca (para apuntar el taladro a lo que queda de ella).
function RockWearController.topY(rock: BasePart): number
	if custom[rock] then
		return custom[rock].topY()
	end
	local entry = entries[rock]
	local ground = groundY(rock)
	local tip = entry and entry.model and entry.model:GetAttribute("Punta")
	if tip then -- la figura que se está viendo, aunque vaya una etapa por detrás de la vida
		return ground + tip
	end
	if not entry or entry.stage <= 0 then
		return ground + heightOf(rock)
	end
	return RockWear.cutY(ground, heightOf(rock), entry.stage)
end

-- Lo que se ve de la roca ahora mismo: su modelo desgastado o, si está entera, la propia roca.
function RockWearController.visual(rock: BasePart): Instance
	if custom[rock] then
		return custom[rock].model
	end
	local entry = entries[rock]
	return if entry and entry.model then entry.model else rock
end

-- Nivel de desgaste actual (0 a 3).
function RockWearController.stage(rock: BasePart): number
	local entry = entries[rock]
	return if entry then entry.stage else 0
end

-- Sacude la roca: se va hacia atrás con el golpe y vuelve temblando. from = quien golpea.
local moving: { [Entry]: boolean } = {}
function RockWearController.jolt(rock: BasePart, from: Vector3, strength: number)
	if custom[rock] then
		custom[rock].jolt(from, strength)
		return
	end
	local entry = entries[rock]
	if not entry or RockFeel.reducedMotion() then
		return
	end
	if not entry.model then
		apply(entry, entry.stage, false, true)
	end
	if not entry.model or entry.parts > (if RockFeel.tier() == 1 then JOLT_PARTS / 2 else JOLT_PARTS) then
		return
	end
	local away = (rock.Position - from) * Vector3.new(1, 0, 1)
	entry.joltAxis = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	entry.jolt, entry.joltAge, entry.touched = strength, 0, os.clock()
	moving[entry] = true
end

-- Deja hecho lo que va a hacer falta en el próximo golpe a esta roca. DrillAnimator lo pide en un fotograma
-- tranquilo: hacerlo en el del impacto era el tirón del primer golpe y el de cada etapa.
-- picando = ya se está picando; si no, solo está marcada.
function RockWearController.preparar(rock: BasePart, picando: boolean)
	local entry = entries[rock]
	if not entry or entry.gone or custom[rock] then
		return
	end
	if not entry.model and entry.stage == 0 then -- la copia que se sacude con los golpes
		apply(entry, 0, false, true)
		moving[entry] = true
	end
	if not entry.hd then
		entry.touched = os.clock() -- mientras esté marcada, la copia se queda
		return
	end
	local id = rock:GetAttribute("RockId")
	if MineralEsculpido.tiene(id) then
		MineralEsculpido.pedirTrozos(id, if picando then 3 else 2)
		if entry.stage < RockWear.STAGES then
			MineralEsculpido.pedir(id, rock:GetAttribute("Fila"), entry.stage + 1, if picando then 3 else 2)
		end
		if entry.model and entry.model:GetAttribute("Esculpida") then
			MineralEsculpido.alista(entry.model)
		end
	end
	if not picando or not entry.model or entry.ready or entry.stage >= RockWear.STAGES then
		return
	end
	local stage = entry.stage + 1
	local model, base, foot = detailed(entry, stage, groundY(rock), heightOf(rock))
	if model then
		if model:GetAttribute("Esculpida") then
			MineralEsculpido.alista(model)
		end
		entry.ready = { stage = stage, model = model, base = base, foot = foot, yaw = entry.yaw, light = RockFeel.tier() == 1 }
	end
end

local function updateJolts(dt: number)
	for i = #leftovers, 1, -1 do
		if os.clock() - leftovers[i].at > LEFTOVER then
			leftovers[i].model:Destroy()
			table.remove(leftovers, i)
		end
	end
	for entry in moving do
		local model = entry.model
		if not model or entries[entry.rock] ~= entry then
			moving[entry] = nil
			continue
		end
		entry.joltAge += dt
		local amount = entry.jolt * math.exp(-entry.joltAge * JOLT_DECAY)
		if amount > 0.02 then
			local wave = amount * math.cos(entry.joltAge * JOLT_SPEED)
			local tilt = CFrame.fromAxisAngle(Vector3.yAxis:Cross(entry.joltAxis), wave * JOLT_TILT)
			model:PivotTo(CFrame.new(entry.joltAxis * wave * JOLT_PUSH) * entry.base * tilt)
		elseif entry.jolt > 0 then
			entry.jolt = 0
			model:PivotTo(entry.base)
		elseif entry.stage > 0 or entry.hd then
			moving[entry] = nil
		elseif os.clock() - entry.touched > COPY_HOLD then
			-- Roca entera que ya nadie golpea: vuelve la original.
			moving[entry] = nil
			restore(entry)
		end
	end
end

-- Se va esculpiendo lo que va a hacer falta, de una en una y solo cuando no queda nada pendiente: los minerales de aquí
-- cerca, luego los de la capa de abajo y luego los desgastes.
local function adelanta(near: { Entry })
	if not MineralEsculpido.libre() then
		return
	end
	for step = 1, 3 do
		for _, entry in near do
			local id, layer = entry.rock:GetAttribute("RockId"), entry.rock:GetAttribute("Fila") or 1
			if step == 1 and not MineralEsculpido.pedir(id, layer, 0, 0) or step == 2 and layer < 6 and not MineralEsculpido.pedir(id, layer + 1, 0, 0) then
				return
			elseif step == 3 then
				for stage = 1, RockWear.STAGES do
					if not MineralEsculpido.pedir(id, layer, stage, 0) then
						return
					end
				end
			end
		end
	end
end

-- Alta resolución alrededor del jugador. La galería de iconos no se replica al servidor.
local elapsed = .32
local function detalleCercano(dt: number)
	elapsed += dt
	if elapsed < .4 then return end
	elapsed = 0
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local camera = workspace.CurrentCamera
	local tier = RockFeel.tier()
	local low = tier == 1
	local list, near = {}, {}
	local overdue = 0
	for rock,entry in entries do
		if not rock.Parent or entry.gone or rock.Transparency >= 1 or rock:GetAttribute("Lucky") or (rock:GetAttribute("HP") or 0) <= 0 then
			continue
		end
		local id = rock:GetAttribute("RockId")
		local d = (root.Position - rock.Position).Magnitude
		if d <= MAX_DISTANCE and overdue < 6 then -- lo que perdió mientras estaba demasiado lejos, unas pocas por vuelta
			local before = entry.stage
			refresh(entry, false)
			overdue += if entry.stage ~= before then 1 else 0
		end
		if MineralEsculpido.tiene(id) then
			if d <= RADIO[tier] then
				table.insert(list,{entry=entry,dist=d-(if entry.hd then 4 else 0),sculpted=true})
			end
			if d <= ANTES then
				table.insert(near, { entry = entry, dist = d })
			end
		elseif d <= (if low then 38 else 70) and MineralHD.tiene(id) then
			table.insert(list,{entry=entry,dist=d-(if entry.hd then 4 else 0)})
		end
	end
	table.sort(list,function(a,b) return a.dist < b.dist end)
	local selected = {}
	local added,prepared,plain = 0,0,0
	for i=1,math.min(#list,ROCAS[tier]) do
		local e = list[i].entry
		local id=e.rock:GetAttribute("RockId")
		if list[i].sculpted then
			selected[e] = true
			local done = MineralEsculpido.pedir(id, e.rock:GetAttribute("Fila"), e.stage, if i <= 6 then 2 else 1)
			if done and added < 6 and (not e.hd or e.late or not e.model or not e.model:GetAttribute("Esculpida")) then
				if not e.hd then -- la cara buena, hacia quien llega
					local pos = if camera then camera.CFrame.Position else root.Position
					e.yaw = math.atan2(pos.X - e.rock.Position.X, pos.Z - e.rock.Position.Z)
				end
				e.hd = true
				apply(e, e.stage, false, true)
				added += 1
			end
			continue
		end
		plain += 1
		if plain > (if low then 7 else 18) then
			continue
		end
		selected[e] = true
		local status=Facetario.estado(id)
		if prepared<2 and status==nil and Facetario.tipo(id) then
			prepared+=1
			task.defer(Facetario.preparar,id)
		end
		local detail=type(status)=="table" and e.model and not e.model:GetAttribute("Tallada")
		if added < 3 and (not e.hd or not e.model or detail) then
			local pos = if camera then camera.CFrame.Position else root.Position
			local eye = pos - e.rock.Position
			e.yaw = math.atan2(eye.X,eye.Z)
			e.hd = true
			apply(e,e.stage,false,true)
			added += 1
		end
	end
	for _,e in entries do
		if e.hd and not selected[e] then
			e.hd = false
			apply(e,e.stage,false)
		end
	end
	table.sort(near, function(a, b) return a.dist < b.dist end)
	for i, item in near do
		near[i] = if i <= 24 then item.entry else nil
	end
	adelanta(near)
	local count = MineralEsculpido.cuentas()
	local info = container()
	info:SetAttribute("Mallas", count.guardadas)
	info:SetAttribute("Triangulos", count.triangulos)
	info:SetAttribute("Esperando", count.esperando)
	info:SetAttribute("Fallos", count.fallos)
	info:SetAttribute("Soltadas", count.soltadas)
end

function RockWearController.start()
	PicarEventos.usar({ golpeada = struck })
	RockWearDespiece.start()
	if not MineralEsculpido.tiene("Piedra") then
		task.defer(Facetario.preparar,"Piedra")
		task.defer(Facetario.preparar,"Arcilla")
	end
	CollectionService:GetInstanceAddedSignal("Rock"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("Rock"):Connect(untrack)
	for _, rock in CollectionService:GetTagged("Rock") do
		track(rock)
	end
	RunService.RenderStepped:Connect(updateJolts)
	RunService.Heartbeat:Connect(detalleCercano)
end

return RockWearController
