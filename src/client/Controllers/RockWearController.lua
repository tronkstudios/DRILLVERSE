-- Rocas que se van rompiendo desde arriba (solo visual, en el cliente).
-- Cuando una roca pierde vida, se esconden sus piezas originales y se pone en su sitio el
-- modelo desgastado que calcula Shared/RockWear.lua (hay un modelo distinto para cada forma de
-- roca y cada nivel de desgaste). Al pasar de nivel saltan cascotes y polvo desde el borde roto.
-- La roca del servidor no se toca: sigue ahí (invisible) para los clics y los choques, y cuando
-- la roca se regenera o se rompe del todo se quita el modelo desgastado.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RockWear = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RockWear"))
local Effects = require(script.Parent.Effects)

local player = Players.LocalPlayer

local RockWearController = {}

local MAX_DISTANCE = 220 -- más lejos no se calcula el desgaste (no se vería)

type Entry = {
	rock: BasePart,
	stage: number,
	model: Model?,
	hidden: { BasePart },
	connections: { RBXScriptConnection },
}

local entries: { [BasePart]: Entry } = {}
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

local function groundY(rock: BasePart): number
	local spawn = rock:GetAttribute("SpawnPos")
	return if typeof(spawn) == "Vector3" then spawn.Y else rock.Position.Y - rock.Size.Y / 2
end

local function heightOf(rock: BasePart): number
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

local function apply(entry: Entry, stage: number, animate: boolean)
	local rock = entry.rock
	local previous = entry.stage
	entry.stage = stage
	restore(entry)
	if stage <= 0 then
		return
	end

	-- Piezas de la roca entera (la principal primero).
	local pieces: { RockWear.Piece } = {}
	local sources: { BasePart } = {}
	local function take(part: BasePart)
		if part.Transparency >= 1 then
			return
		end
		table.insert(pieces, { cf = part.CFrame, size = part.Size, color = part.Color, material = part.Material, transparency = part.Transparency })
		table.insert(sources, part)
	end
	take(rock)
	for _, d in rock:GetDescendants() do
		if d:IsA("BasePart") then
			take(d)
		end
	end
	if #pieces == 0 or sources[1] ~= rock then
		return -- la roca está escondida (regenerándose): nada que mostrar
	end

	local ground, height = groundY(rock), heightOf(rock)
	local oreColor, oreMaterial = oreLook(rock)
	local worn, fallen = RockWear.slice(pieces, ground, height, stage, oreColor, oreMaterial, seedOf(rock))

	local model = Instance.new("Model")
	model.Name = "Worn"
	for _, piece in worn do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = piece.kind == nil
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Material = piece.material
		part.Color = piece.color
		part.Transparency = piece.transparency
		part.Size = piece.size
		part.CFrame = piece.cf
		part.Parent = model
	end
	model.Parent = container()
	entry.model = model
	for _, part in sources do
		part.LocalTransparencyModifier = 1
		table.insert(entry.hidden, part)
	end

	if animate and stage > previous then
		-- Cascotes que saltan desde lo que se acaba de romper.
		local stone = rock.Color
		local cut = RockWear.cutY(ground, height, stage)
		local shown = 0
		for _, piece in fallen do
			if shown >= 4 then
				break
			end
			if piece.cf.Position.Y < RockWear.cutY(ground, height, previous) + height * 0.2 then
				shown += 1
				Effects.chips(piece.cf.Position, piece.color, 3, 16 + stage * 3, piece.material == Enum.Material.Neon, true)
			end
		end
		Effects.chips(Vector3.new(rock.Position.X, cut, rock.Position.Z), stone, 5 + stage * 2, 18, false, true)
		Effects.chips(Vector3.new(rock.Position.X, cut, rock.Position.Z), oreColor, 3, 20, oreMaterial == Enum.Material.Neon, true)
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
	if not rock:IsA("BasePart") or entries[rock] or rock:GetAttribute("BossId") then
		return -- los jefes de evento no se desmoronan como las rocas
	end
	local entry: Entry = { rock = rock, stage = 0, model = nil, hidden = {}, connections = {} }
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
	local entry = entries[rock]
	local ground = groundY(rock)
	if not entry or entry.stage <= 0 then
		return ground + heightOf(rock)
	end
	return RockWear.cutY(ground, heightOf(rock), entry.stage)
end

-- Lo que se ve de la roca ahora mismo: su modelo desgastado o, si está entera, la propia roca.
function RockWearController.visual(rock: BasePart): Instance
	local entry = entries[rock]
	return if entry and entry.model then entry.model else rock
end

-- Nivel de desgaste actual (0 a 3).
function RockWearController.stage(rock: BasePart): number
	local entry = entries[rock]
	return if entry then entry.stage else 0
end

function RockWearController.start()
	CollectionService:GetInstanceAddedSignal("Rock"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("Rock"):Connect(untrack)
	for _, rock in CollectionService:GetTagged("Rock") do
		track(rock)
	end
end

return RockWearController
