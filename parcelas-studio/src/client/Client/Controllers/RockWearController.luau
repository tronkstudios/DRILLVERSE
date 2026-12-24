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
local Looks = require(ReplicatedStorage.Shared.MineralLooks)

local MineralHD = require(ReplicatedStorage.Shared.MineralHD)
local Facetario = require(ReplicatedStorage.Shared.Facetario)
local player = Players.LocalPlayer

local RockWearController = {}

local MAX_DISTANCE = 220 -- más lejos no se calcula el desgaste (no se vería)
local JOLT_PUSH = 0.16 -- studs que se desplaza la roca con un golpe
local JOLT_TILT = 0.045 -- rad que se inclina
local JOLT_DECAY = 13 -- cuanto más alto, antes deja de temblar
local JOLT_SPEED = 46 -- rad/s del temblor
local COPY_HOLD = 4 -- s sin golpes antes de devolver su sitio a una roca entera
local JOLT_PARTS = 110 -- con más piezas que estas, la roca no se sacude (móvil)
-- Cosas que cuelgan de la roca pero no son roca: flecha de racha (se mueve), punto débil (lo
-- cambia de sitio el servidor) y capa de hielo. No se copian ni se cortan.
local NOT_ROCK = { Mark = true, Weak = true, IceShell = true }

-- Aviso de que una roca ha bajado de etapa: function(rock, stage, position).
RockWearController.onStage = nil :: ((BasePart, number, Vector3) -> ())?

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

-- copy = también con la roca entera: se enseña una copia exacta para poder sacudirla.
local function apply(entry: Entry, stage: number, animate: boolean, copy: boolean?)
	local rock = entry.rock
	local previous = entry.stage
	entry.stage = stage
	restore(entry)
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
	if entry.hd and not rock:GetAttribute("Lucky") and MineralHD.tiene(rock:GetAttribute("RockId")) then
		local spawn = rock:GetAttribute("SpawnPos")
		local foot = if typeof(spawn) == "Vector3" then spawn else Vector3.new(rock.Position.X,ground,rock.Position.Z)
		local radius = rock:GetAttribute("Radius")
		local width = if typeof(radius) == "number" then radius*1.86 else math.max(rock.Size.X,rock.Size.Z)*1.21
		local base = CFrame.new(foot) * CFrame.Angles(0,entry.yaw,0)
		local model = MineralHD.crear(rock:GetAttribute("RockId"),base,width,height,stage,RockFeel.tier()==1)
		if model then
			entry.model = model
			entry.base = base
			entry.parts = #model:GetChildren()
			for _, part in sources do
				part.LocalTransparencyModifier = 1
				table.insert(entry.hidden,part)
			end
			model.Parent = container()
			if animate and stage > previous then
				local top = Vector3.new(foot.X,RockWear.cutY(ground,height,stage),foot.Z)
				Effects.stage(top,rock.Color,oreColor,RockFeel.materialOf(rock),stage,ground)
				local notify = RockWearController.onStage
				if notify then notify(rock,stage,top) end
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
		local top = Vector3.new(rock.Position.X, RockWear.cutY(ground, height, stage), rock.Position.Z)
		Effects.stage(top, rock.Color, oreColor, RockFeel.materialOf(rock), stage, ground)
		local notify = RockWearController.onStage
		if notify then
			notify(rock, stage, top)
		end
	end
end

local function refresh(entry: Entry, animate: boolean)
	local rock = entry.rock
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	if typeof(hp) ~= "number" or typeof(maxHp) ~= "number" then
		return
	end
	local stage = RockWear.stageOf(hp, maxHp)
	if stage == entry.stage then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if stage > 0 and root and root:IsA("BasePart") and (root.Position - rock.Position).Magnitude > MAX_DISTANCE then
		return
	end
	apply(entry, stage, animate)
end

local function untrack(rock: Instance)
	local entry = entries[rock :: BasePart]
	if entry then
		entries[rock :: BasePart] = nil
		for _, connection in entry.connections do
			connection:Disconnect()
		end
		restore(entry)
	end
end

local function track(rock: Instance)
	if not rock:IsA("BasePart") or rock:GetAttribute("Lucky") or entries[rock] or (folder and rock:IsDescendantOf(folder)) then
		return -- segunda barrera: lo que cuelga de RockWear es adorno, nunca una roca
	end
	local entry: Entry = { hd = false, yaw = 0, rock = rock, stage = 0, model = nil, hidden = {}, connections = {}, base = CFrame.new(), parts = 0, jolt = 0, joltAge = 0, joltAxis = Vector3.xAxis, touched = 0 }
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

local function updateJolts(dt: number)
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
	local low = RockFeel.tier() == 1
	local list = {}
	for rock,entry in entries do
		if rock.Parent and rock.Transparency < 1 and not rock:GetAttribute("Lucky") and MineralHD.tiene(rock:GetAttribute("RockId")) then
			local delta = root.Position - rock.Position
			local d = delta.Magnitude
			if d <= (if low then 38 else 70) and (rock:GetAttribute("HP") or 0) > 0 then
				table.insert(list,{entry=entry,dist=d-(if entry.hd then 4 else 0)})
			end
		end
	end
	table.sort(list,function(a,b) return a.dist < b.dist end)
	local selected = {}
	local added,prepared = 0,0
	for i=1,math.min(#list,if low then 7 else 18) do
		local e = list[i].entry
		selected[e] = true
		local id=e.rock:GetAttribute("RockId")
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
end

function RockWearController.start()
	task.defer(Facetario.preparar,"Piedra")
	task.defer(Facetario.preparar,"Arcilla")
	CollectionService:GetInstanceAddedSignal("Rock"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("Rock"):Connect(untrack)
	for _, rock in CollectionService:GetTagged("Rock") do
		track(rock)
	end
	RunService.RenderStepped:Connect(updateJolts)
	RunService.Heartbeat:Connect(detalleCercano)
end

return RockWearController
