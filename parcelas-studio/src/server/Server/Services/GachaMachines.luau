-- Máquinas de cápsulas del mapa, una por región (ver Config/Gacha).
--   GachaMachines.build(padre, cf, capsuleId) -> modelo. cf: en el suelo, mirando a quien llega (-Z).
--     Ocupa 7 x 10,5 x 7. Ponla en la plaza (cápsula 1) y a la entrada de las zonas 5 y 9
--     (cápsulas 2 y 3), o las tres juntas en la plaza: las que no has abierto salen cerradas.
-- El ProximityPrompt lo escucha el cliente (GachaController), que abre su pantalla.
-- La máquina lleva escritos los % base de cada rareza; la pantalla enseña los tuyos en vivo.
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Gacha = require(Shared.Config.Gacha)
local Miners = require(Shared.Config.Miners)
local Tidy = require(Shared.Tidy)

local box, dark, light = Models.box, Models.dark, Models.light
local C, RGB = CFrame.new, Color3.fromRGB
local INK, GOLD, STEEL = RGB(30, 24, 40), RGB(255, 200, 50), RGB(170, 176, 188)
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local METAL = { Material = Enum.Material.Metal }

local function screen(part, face, lines, sizes)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 2)
	layout.Parent = gui
	for i, line in lines do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -8, 0, sizes[i] or 20)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = line[1]
		label.TextColor3 = line[2]
		label.TextStrokeTransparency = 0.3
		label.LayoutOrder = i
		label.Parent = gui
	end
	return gui
end

local function percent(value)
	local text = string.format("%.1f", value):gsub("%.0$", ""):gsub("%.", ",")
	return text .. " %"
end

local GachaMachines = {}

function GachaMachines.build(parent, cf, capsuleId)
	local capsule = Gacha.CAPSULES[capsuleId]
	local color = capsule.color
	local m = Instance.new("Model")
	m.Name = "Gacha_" .. capsuleId

	-- Peana y cuerpo
	box(m, 7, 0.6, 7, cf * C(0, 0.3, 0), INK, { CanCollide = true })
	box(m, 6.4, 0.4, 6.4, cf * C(0, 0.8, 0), dark(color, 0.45), { CanCollide = true })
	local body = box(m, 6, 4, 6, cf * C(0, 3, 0), color, { CanCollide = true, Name = "Body" })
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box(m, 0.5, 4, 0.5, cf * C(x * 3.05, 3, z * 3.05), dark(color, 0.3)) -- esquinas
			box(m, 0.5, 3.6, 0.5, cf * C(x * 2.9, 7.2, z * 2.9), STEEL, METAL) -- pilares de la cúpula
		end
	end
	-- Pantalla con los % base
	local panel = box(m, 4.6, 2.6, 0.3, cf * C(-0.5, 3.5, -3.15), INK, { Name = "Odds" })
	local lines, sizes = { { capsule.name, color } }, { 22 }
	for _, key in Gacha.ORDER do
		local rarity = Miners.RARITY[key]
		table.insert(lines, { rarity.name .. "  " .. percent(Gacha.ODDS[key]), rarity.color })
		table.insert(sizes, 13)
	end
	screen(panel, Enum.NormalId.Front, lines, sizes)
	-- Ranura, manivela y boca de salida
	box(m, 0.9, 1.2, 0.3, cf * C(2.35, 4, -3.15), STEEL, METAL)
	box(m, 0.2, 0.7, 0.12, cf * C(2.35, 4.1, -3.36), INK)
	box(m, 0.9, 0.9, 0.5, cf * C(2.35, 2.6, -3.25), GOLD, METAL)
	box(m, 0.3, 0.3, 0.6, cf * C(2.35, 2.6, -3.8), STEEL, METAL)
	box(m, 0.3, 1.1, 0.3, cf * C(2.35, 2.6, -4.25), GOLD, METAL)
	box(m, 2.6, 1.2, 0.8, cf * C(-0.5, 1.6, -3.4), dark(color, 0.5))
	box(m, 2, 0.7, 0.2, cf * C(-0.5, 1.6, -3.9), INK)
	box(m, 0.8, 0.8, 0.8, cf * C(-0.5, 1.6, -4.4), light(color, 0.3)) -- una cápsula recién salida
	box(m, 0.84, 0.2, 0.84, cf * C(-0.5, 1.6, -4.4), GOLD)
	box(m, 1.6, 0.2, 1.8, cf * C(-0.5, 1.1, -4.3), dark(color, 0.5)) -- bandeja

	-- Cúpula de cristal con el montón de cápsulas
	box(m, 6.2, 0.4, 6.2, cf * C(0, 5.2, 0), STEEL, METAL)
	box(m, 5.5, 3.6, 5.5, cf * C(0, 7.2, 0), RGB(200, 235, 255), { Transparency = 0.7, Material = Enum.Material.Glass, CastShadow = false, Name = "Glass" })
	local rarityColors = {}
	for _, key in Gacha.ORDER do
		table.insert(rarityColors, Miners.RARITY[key].color)
	end
	local rng = Random.new(capsuleId * 77)
	for layer = 0, 2 do
		local n = 4 - layer
		for ix = 1, n do
			for iz = 1, n do
				local x = (ix - (n + 1) / 2) * 1.15
				local z = (iz - (n + 1) / 2) * 1.15
				local y = 5.9 + layer * 1.0
				local c = rarityColors[layer == 2 and rng:NextInteger(4, 6) or rng:NextInteger(1, 4)]
				box(m, 1, 0.5, 1, cf * C(x, y - 0.25, z), c)
				box(m, 1, 0.5, 1, cf * C(x, y + 0.25, z), RGB(245, 245, 250))
			end
		end
	end
	-- Tapa y rótulo
	box(m, 6.2, 0.5, 6.2, cf * C(0, 9.25, 0), dark(color, 0.3), METAL)
	box(m, 3, 0.4, 3, cf * C(0, 9.7, 0), dark(color, 0.45), METAL)
	local sign = box(m, 5.6, 1.4, 0.5, cf * C(0, 10.6, 0), INK, { Name = "Sign" })
	box(m, 0.4, 0.4, 0.4, cf * C(-2.2, 10.0, 0), STEEL, METAL)
	box(m, 0.4, 0.4, 0.4, cf * C(2.2, 10.0, 0), STEEL, METAL)
	screen(sign, Enum.NormalId.Front, { { "CÁPSULAS", GOLD } }, { 50 })
	for i = -2, 2 do
		box(m, 0.4, 0.3, 0.4, cf * C(i * 1.2, 11.45, 0), i % 2 == 0 and GOLD or color, NEON) -- bombillas
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Abrir cápsulas"
	prompt.ObjectText = capsule.name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

	Tidy.fix(m)
	m.PrimaryPart = body
	m:SetAttribute("CapsuleId", capsuleId)
	m:SetAttribute("Objeto", true)
	CollectionService:AddTag(m, "GachaMachine")
	m.Parent = parent
	return m
end

return GachaMachines
