-- Muñecos de bloques de La Estirpe: el héroe y el heredero de la escena del relevo, y las
-- estatuas de los mentores. Todas las piezas se tocan y el muñeco apoya los pies en cf.
--   Figures.build(padre, cf, { traje, casco, piel }, material?, gafas?) -> modelo (mira a -Z)
--   Figures.statue(padre, cf, nombre, linea2) -> peana de piedra + muñeco de piedra + rótulo
--   Figures.HAND: la mano en alto, relativa a cf.
local Models = require(script.Parent.Models)

local RGB, C = Color3.fromRGB, CFrame.new
local GOLD, STONE = RGB(255, 214, 90), RGB(150, 148, 160)

local Figures = {}
Figures.HAND = C(1.05, 4.7, 0)
Figures.STONE = STONE

function Figures.build(parent, cf, palette, material, goggles)
	local m = Instance.new("Model")
	m.Name = "Figura"
	local extra = { Material = material or Enum.Material.SmoothPlastic }
	local box = Models.box
	local suit, helmet, skin = palette[1], palette[2], palette[3]
	local dark = Models.dark(suit, 0.3)
	for _, x in { -0.45, 0.45 } do
		box(m, 0.7, 0.4, 0.9, cf * C(x, 0.2, -0.05), dark, extra)
		box(m, 0.6, 1.2, 0.6, cf * C(x, 1.0, 0), suit, extra)
	end
	box(m, 1.5, 0.4, 0.8, cf * C(0, 1.8, 0), dark, extra)
	local torso = box(m, 1.6, 1.5, 0.9, cf * C(0, 2.75, 0), suit, extra)
	box(m, 0.5, 1.5, 0.5, cf * C(-1.05, 2.75, 0), suit, extra)
	box(m, 0.5, 1.5, 0.5, cf * C(1.05, 3.75, 0), suit, extra) -- brazo en alto
	box(m, 1.1, 1.0, 1.0, cf * C(0, 4.0, 0), skin, extra)
	box(m, 0.2, 0.25, 0.1, cf * C(-0.25, 4.1, -0.55), RGB(40, 36, 50), extra)
	box(m, 0.2, 0.25, 0.1, cf * C(0.25, 4.1, -0.55), RGB(40, 36, 50), extra)
	box(m, 1.3, 0.4, 1.2, cf * C(0, 4.7, 0), helmet, extra)
	box(m, 0.3, 0.25, 0.2, cf * C(0, 4.7, -0.7), GOLD, { Material = Enum.Material.Neon })
	if goggles then -- gafas de minero sobre los ojos; la escena las sube al casco
		local frame = box(m, 1.2, 0.45, 0.2, cf * C(0, 4.1, -0.65), RGB(60, 50, 40), { Name = "Gafas" })
		local lens = box(m, 0.9, 0.25, 0.1, cf * C(0, 4.1, -0.8), RGB(120, 220, 255), { Name = "Cristal", Material = Enum.Material.Glass })
		lens:SetAttribute("Gafas", true)
		frame:SetAttribute("Gafas", true)
	end
	m.PrimaryPart = torso
	m.Parent = parent
	return m
end

function Figures.statue(parent, cf, name, line2)
	local m = Instance.new("Model")
	m.Name = "Mentor"
	Models.box(m, 2.6, 0.5, 2.6, cf * C(0, 0.25, 0), Models.dark(STONE, 0.2), { Material = Enum.Material.Slate, CanCollide = true })
	Models.box(m, 2.0, 0.4, 0.2, cf * C(0, 0.25, -1.4), GOLD, { Material = Enum.Material.Metal })
	local figure = Figures.build(m, cf * C(0, 0.5, 0), { STONE, Models.dark(STONE, 0.25), STONE }, Enum.Material.Slate)
	Models.box(figure, 0.7, 0.7, 0.7, cf * C(0, 0.5, 0) * Figures.HAND * C(0, 0.15, 0), Models.dark(STONE, 0.25), { Material = Enum.Material.Slate })
	Models.box(figure, 0.4, 0.5, 0.4, cf * C(0, 0.5, 0) * Figures.HAND * C(0, 0.75, 0), GOLD, { Material = Enum.Material.Metal })
	local gui = Instance.new("BillboardGui")
	gui.Name = "Rotulo"
	gui.Size = UDim2.fromOffset(240, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
	gui.MaxDistance = 70
	for i, text in { name, line2 } do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, i == 1 and 0.56 or 0.44)
		label.Position = UDim2.fromScale(0, i == 1 and 0 or 0.56)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = i == 1 and GOLD or RGB(200, 195, 220)
		label.TextStrokeTransparency = 0.3
		label.Parent = gui
	end
	gui.Parent = figure.PrimaryPart
	m.PrimaryPart = figure.PrimaryPart
	m.Parent = parent
	return m
end

return Figures
