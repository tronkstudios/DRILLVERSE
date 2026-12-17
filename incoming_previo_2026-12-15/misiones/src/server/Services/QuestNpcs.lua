-- Personajes que dan misiones (ver Config/Quests).
--   QuestNpcs.build(padre, cf, npcId) -> modelo. cf: pies en el suelo, mirando a quien llega.
--     Lo llama MapBuilder al construir el mapa (plaza y una por zona, junto al tablón).
--   QuestNpcs.start() conecta los ProximityPrompt de todos los personajes del mapa
--     (etiqueta "QuestNpc", atributo NpcId). Llamar después de MapService.start y
--     de GameService.start.
-- Encima de cada uno hay un cartel con su nombre y una marca que pinta el cliente
-- según tu misión: "!" nueva, "?" lista para cobrar, "..." en curso.
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Quests = require(Shared.Config.Quests)
local MissionService = require(script.Parent.MissionService)

local box, dark, light = Models.box, Models.dark, Models.light
local C, RGB = CFrame.new, Color3.fromRGB
local SKIN = { RGB(255, 214, 170), RGB(226, 170, 120), RGB(160, 110, 74), RGB(255, 226, 196) }
local NEON = { Material = Enum.Material.Neon, CastShadow = false }

-- Sombreros y cosas de cada uno: hat(m, cf de la cabeza, color).
local HATS = {}
function HATS.helmet(m, head, color)
	box(m, 2.6, 0.5, 2.6, head * C(0, 1.1, 0), color)
	box(m, 2, 0.8, 2, head * C(0, 1.6, 0), color)
	box(m, 0.6, 0.5, 0.3, head * C(0, 1.4, -1.05), RGB(255, 250, 200), NEON)
end
function HATS.straw(m, head, color)
	box(m, 3.4, 0.3, 3.4, head * C(0, 1.1, 0), RGB(236, 204, 120))
	box(m, 2, 0.9, 2, head * C(0, 1.6, 0), RGB(226, 192, 106))
	box(m, 2.1, 0.3, 2.1, head * C(0, 1.3, 0), color)
end
function HATS.mushroom(m, head, color)
	box(m, 3.6, 1, 3.6, head * C(0, 1.4, 0), color)
	box(m, 2.4, 0.7, 2.4, head * C(0, 2.1, 0), color)
	for _, p in { { -1, -1.81 }, { 0.8, -1.81 } } do
		box(m, 0.6, 0.5, 0.1, head * C(p[1], 1.4, p[2]), RGB(255, 255, 255))
	end
end
function HATS.captain(m, head, color)
	box(m, 2.6, 0.4, 2.6, head * C(0, 1.1, 0), RGB(30, 40, 70))
	box(m, 2.2, 0.8, 2.2, head * C(0, 1.6, 0), RGB(250, 250, 255))
	box(m, 1.6, 0.3, 0.6, head * C(0, 1.2, -1.4), RGB(30, 40, 70))
	box(m, 0.5, 0.5, 0.1, head * C(0, 1.6, -1.12), RGB(255, 200, 40))
end
function HATS.goggles(m, head, color)
	box(m, 2.3, 0.4, 2.3, head * C(0, 0.5, 0), dark(color, 0.3))
	for _, s in { -1, 1 } do
		box(m, 0.7, 0.6, 0.2, head * C(s * 0.5, 0.5, -1.2), color, NEON)
	end
	box(m, 2.1, 0.6, 2.1, head * C(0, 1.3, 0), RGB(90, 60, 40))
end
function HATS.beanie(m, head, color)
	box(m, 2.3, 1, 2.3, head * C(0, 1.3, 0), color)
	box(m, 2.4, 0.4, 2.4, head * C(0, 0.9, 0), RGB(250, 250, 255))
	box(m, 0.7, 0.7, 0.7, head * C(0, 2.1, 0), RGB(250, 250, 255))
end
function HATS.explorer(m, head, color)
	box(m, 3.2, 0.3, 3.2, head * C(0, 1.1, 0), RGB(214, 186, 130))
	box(m, 2.2, 1, 2.2, head * C(0, 1.7, 0), RGB(226, 200, 146))
	box(m, 2.3, 0.3, 2.3, head * C(0, 1.4, 0), color)
end
function HATS.pilot(m, head, color)
	box(m, 2.3, 0.9, 2.3, head * C(0, 1.1, 0.1), RGB(130, 80, 50))
	for _, s in { -1, 1 } do
		box(m, 0.6, 0.5, 0.2, head * C(s * 0.5, 1.2, -1.15), RGB(140, 220, 255), NEON)
		box(m, 0.4, 1.2, 1, head * C(s * 1.2, 0.3, 0.2), RGB(130, 80, 50))
	end
end
function HATS.antenna(m, head, color)
	box(m, 0.3, 1.4, 0.3, head * C(0, 1.6, 0), RGB(80, 80, 96))
	box(m, 0.7, 0.7, 0.7, head * C(0, 2.5, 0), color, NEON)
end
function HATS.spark(m, head, color)
	for i = 0, 2 do
		box(m, 0.6, 1.2, 0.6, head * C(-0.7 + i * 0.7, 1.4 + (i % 2) * 0.4, 0), color, NEON)
	end
end
function HATS.crown(m, head, color)
	box(m, 2.4, 0.5, 2.4, head * C(0, 1.05, 0), RGB(255, 200, 40))
	for _, x in { -0.9, 0, 0.9 } do
		box(m, 0.5, 0.6, 0.5, head * C(x, 1.55, -0.95), RGB(255, 200, 40))
	end
end

local LOOK = {
	Bujia = { hat = "helmet", skin = 1, shirt = RGB(255, 140, 40), pants = RGB(60, 70, 110) },
	Azadon = { hat = "straw", skin = 4, shirt = RGB(120, 170, 70), pants = RGB(110, 80, 50), beard = true },
	Trufa = { hat = "mushroom", skin = 2, shirt = RGB(230, 80, 100), pants = RGB(110, 70, 60) },
	Percebe = { hat = "captain", skin = 1, shirt = RGB(250, 250, 255), pants = RGB(30, 40, 70), beard = true },
	Barreno = { hat = "helmet", skin = 3, shirt = RGB(240, 120, 40), pants = RGB(80, 80, 90) },
	Lumi = { hat = "goggles", skin = 4, shirt = RGB(190, 110, 255), pants = RGB(70, 50, 110) },
	Candil = { hat = "helmet", skin = 2, shirt = RGB(150, 110, 70), pants = RGB(70, 60, 50), beard = true },
	Nilo = { hat = "beanie", skin = 4, shirt = RGB(80, 170, 250), pants = RGB(240, 245, 255) },
	Fragua = { hat = "goggles", skin = 3, shirt = RGB(120, 60, 40), pants = RGB(50, 40, 40) },
	Duna = { hat = "explorer", skin = 2, shirt = RGB(226, 190, 120), pants = RGB(150, 110, 70) },
	Brisa = { hat = "pilot", skin = 1, shirt = RGB(255, 130, 200), pants = RGB(120, 90, 60) },
	Chatarron = { hat = "antenna", robot = true, shirt = RGB(90, 220, 110), pants = RGB(110, 116, 130) },
	Voltio = { hat = "spark", skin = 4, shirt = RGB(80, 84, 130), pants = RGB(50, 52, 80) },
	Chispa = { hat = "antenna", robot = true, shirt = RGB(90, 230, 255), pants = RGB(70, 76, 110) },
}

local QuestNpcs = {}

function QuestNpcs.build(parent, cf, npcId)
	local npc = Quests.byId[npcId]
	local look = LOOK[npcId] or { hat = "helmet", skin = 1, shirt = npc.color, pants = RGB(60, 60, 80) }
	local m = Instance.new("Model")
	m.Name = "Npc_" .. npcId
	local skin = look.robot and RGB(176, 184, 200) or SKIN[look.skin or 1]
	-- Personaje de bloques: 2 piernas, cuerpo, brazos y cabeza grande.
	for _, s in { -1, 1 } do
		box(m, 1, 2.2, 1.1, cf * C(s * 0.6, 1.1, 0), look.pants, { CanCollide = true })
		box(m, 1.1, 0.5, 1.4, cf * C(s * 0.6, 0.25, -0.1), dark(look.pants, 0.4))
		box(m, 0.9, 2.2, 1, cf * C(s * 1.65, 3.3, 0), look.shirt)
		box(m, 0.9, 0.7, 1, cf * C(s * 1.65, 1.95, 0), skin)
	end
	local body = box(m, 2.4, 2.4, 1.4, cf * C(0, 3.4, 0), look.shirt, { CanCollide = true, Name = "Body" })
	box(m, 2.5, 0.4, 1.5, cf * C(0, 2.4, 0), dark(look.pants, 0.3)) -- cinturón
	box(m, 0.5, 0.4, 0.1, cf * C(0, 2.4, -0.76), RGB(255, 210, 60))
	local head = cf * C(0, 5.6, 0)
	box(m, 2.2, 2, 2.2, head, skin, { Name = "Head" })
	if look.robot then
		box(m, 1.8, 0.8, 0.1, head * C(0, 0.1, -1.12), RGB(25, 25, 35))
		for _, s in { -1, 1 } do
			box(m, 0.4, 0.4, 0.1, head * C(s * 0.45, 0.1, -1.17), npc.color, NEON)
		end
	else
		for _, s in { -1, 1 } do
			box(m, 0.35, 0.45, 0.1, head * C(s * 0.5, 0.2, -1.12), RGB(30, 30, 40))
		end
		box(m, 0.8, 0.2, 0.1, head * C(0, -0.45, -1.12), RGB(150, 70, 60))
		if look.beard then
			box(m, 2.2, 0.8, 0.3, head * C(0, -0.7, -1.05), RGB(240, 240, 240))
		end
	end
	HATS[look.hat](m, head, npc.color)

	-- Cartel con el nombre y la marca de misión (la pinta el cliente).
	local tag = Instance.new("BillboardGui")
	tag.Name = "NpcTag"
	tag.Size = UDim2.fromOffset(220, 90)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0)
	tag.MaxDistance = 120
	tag.AlwaysOnTop = false
	tag.Parent = body
	local mark = Instance.new("TextLabel")
	mark.Name = "Mark"
	mark.Size = UDim2.new(1, 0, 0, 52)
	mark.BackgroundTransparency = 1
	mark.Font = Enum.Font.FredokaOne
	mark.TextScaled = true
	mark.Text = "!"
	mark.TextColor3 = RGB(255, 220, 40)
	mark.TextStrokeTransparency = 0
	mark.Parent = tag
	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.Size = UDim2.new(1, 0, 0, 30)
	name.Position = UDim2.fromOffset(0, 54)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.Text = npc.name
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.2
	name.Parent = tag

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Hablar"
	prompt.ObjectText = npc.name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

	m.PrimaryPart = body
	m:SetAttribute("NpcId", npcId)
	CollectionService:AddTag(m, "QuestNpc")
	m.Parent = parent
	return m
end

local bound = setmetatable({}, { __mode = "k" })
local function bind(model)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	local npcId = model:GetAttribute("NpcId")
	if prompt and npcId and not bound[prompt] then
		bound[prompt] = true
		MissionService.bindNpc(prompt, npcId)
	end
end

function QuestNpcs.start()
	for _, model in CollectionService:GetTagged("QuestNpc") do
		bind(model)
	end
	CollectionService:GetInstanceAddedSignal("QuestNpc"):Connect(bind)
end

return QuestNpcs
