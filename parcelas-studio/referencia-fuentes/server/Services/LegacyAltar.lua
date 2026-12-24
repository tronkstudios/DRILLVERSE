-- Altar de la Estirpe: donde se da el relevo del taladro (ver Config/Legacy y LegacyService).
--   LegacyAltar.build(padre, cf) -> modelo. cf: en el suelo, mirando a quien llega (-Z).
--     Ocupa 14 x 12,4 x 9. Va en la plaza, con sitio libre delante.
-- A la izquierda hay una peana vacía ("MentorSpot"): cada jugador ve ahí, solo en su
-- pantalla, la estatua de su último antepasado (la pone el cliente, LegacyController).
-- El ProximityPrompt lo escucha el cliente, que abre la pantalla del relevo.
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Tidy = require(Shared.Tidy)

local box, dark = Models.box, Models.dark
local C, RGB = CFrame.new, Color3.fromRGB
local STONE, STONE2, MOSS = RGB(128, 126, 138), RGB(98, 96, 110), RGB(96, 150, 84)
local INK, GOLD, STEEL, FIRE = RGB(30, 24, 40), RGB(255, 200, 50), RGB(170, 176, 188), RGB(255, 150, 40)
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local METAL = { Material = Enum.Material.Metal }
local SOLID = { CanCollide = true }

local LegacyAltar = {}

function LegacyAltar.build(parent, cf)
	local m = Instance.new("Model")
	m.Name = "AltarEstirpe"

	-- Escalinata de tres peldaños
	box(m, 14, 0.5, 9, cf * C(0, 0.25, 0), STONE2, SOLID)
	box(m, 12.4, 0.5, 7.6, cf * C(0, 0.75, 0.3), STONE, SOLID)
	local top = box(m, 10.8, 0.5, 6.2, cf * C(0, 1.25, 0.6), STONE2, { CanCollide = true, Name = "Top" })
	for _, x in { -6.6, 6.6 } do -- musgo en las esquinas
		box(m, 0.8, 0.3, 1.4, cf * C(x, 0.65, -3.4), MOSS)
		box(m, 1.2, 0.3, 0.7, cf * C(x * 0.92, 0.65, 4.0), MOSS)
	end

	-- Yunque central con el taladro reliquia clavado
	box(m, 3.4, 0.6, 2.6, cf * C(0, 1.8, 0.6), INK, SOLID)
	box(m, 2.2, 1.0, 1.8, cf * C(0, 2.6, 0.6), dark(STEEL, 0.4), { CanCollide = true, Material = Enum.Material.Metal })
	local anvil = box(m, 4.0, 0.7, 2.4, cf * C(0, 3.45, 0.6), STEEL, { CanCollide = true, Material = Enum.Material.Metal, Name = "Anvil" })
	box(m, 1.2, 0.5, 1.6, cf * C(-2.6, 3.45, 0.6), STEEL, METAL) -- cuerno del yunque
	box(m, 0.6, 0.3, 1.0, cf * C(-3.5, 3.45, 0.6), STEEL, METAL)
	-- Taladro de pie, punta hacia abajo: punta escalonada, cuerpo, motor y mango
	box(m, 0.5, 0.5, 0.5, cf * C(0.4, 4.05, 0.6), GOLD, METAL)
	box(m, 0.9, 0.5, 0.9, cf * C(0.4, 4.55, 0.6), STEEL, METAL)
	box(m, 1.3, 0.5, 1.3, cf * C(0.4, 5.05, 0.6), GOLD, METAL)
	box(m, 1.7, 0.5, 1.7, cf * C(0.4, 5.55, 0.6), STEEL, METAL)
	box(m, 2.0, 1.6, 2.0, cf * C(0.4, 6.6, 0.6), RGB(214, 70, 60))
	box(m, 2.2, 0.3, 2.2, cf * C(0.4, 6.0, 0.6), INK)
	box(m, 2.2, 0.3, 2.2, cf * C(0.4, 7.2, 0.6), INK)
	box(m, 0.6, 0.6, 0.3, cf * C(0.4, 6.6, -0.5), RGB(120, 230, 255), NEON) -- luz del motor
	box(m, 1.4, 0.8, 1.4, cf * C(0.4, 7.8, 0.6), dark(STEEL, 0.3), METAL)
	box(m, 0.5, 1.0, 0.5, cf * C(0.4, 8.7, 0.6), INK)
	box(m, 2.6, 0.5, 0.6, cf * C(0.4, 9.45, 0.6), INK) -- mango en T
	box(m, 0.5, 0.6, 0.7, cf * C(-0.75, 9.45, 0.6), GOLD)
	box(m, 0.5, 0.6, 0.7, cf * C(1.55, 9.45, 0.6), GOLD)

	-- Arco de piedra detrás, con el rótulo
	for _, x in { -4.6, 4.6 } do
		box(m, 1.4, 0.6, 1.4, cf * C(x, 1.8, 2.9), STONE, SOLID)
		box(m, 1.0, 7.8, 1.0, cf * C(x, 6.0, 2.9), STONE2, SOLID)
		box(m, 1.4, 0.5, 1.4, cf * C(x, 10.15, 2.9), STONE)
		box(m, 0.3, 1.6, 0.3, cf * C(x, 4.0, 2.25), MOSS) -- enredadera
		box(m, 0.3, 1.0, 0.3, cf * C(x + 0.3, 5.3, 2.25), MOSS)
	end
	local sign = box(m, 10.6, 1.6, 1.0, cf * C(0, 11.2, 2.9), INK, { Name = "Sign" })
	box(m, 11.0, 0.4, 1.4, cf * C(0, 12.2, 2.9), GOLD, METAL)
	Models.writeOn(sign, "LA ESTIRPE", GOLD)

	-- Braseros a los lados
	for _, x in { -3.6, 3.6 } do
		box(m, 0.6, 1.6, 0.6, cf * C(x, 2.3, -1.6), INK, SOLID)
		box(m, 1.3, 0.4, 1.3, cf * C(x, 3.3, -1.6), dark(STEEL, 0.4), METAL)
		local flame = box(m, 0.8, 0.7, 0.8, cf * C(x, 3.85, -1.6), FIRE, NEON)
		box(m, 0.4, 0.5, 0.4, cf * C(x, 4.45, -1.6), RGB(255, 220, 110), NEON)
		local glow = Instance.new("PointLight")
		glow.Color = FIRE
		glow.Range = 14
		glow.Brightness = 1.2
		glow.Parent = flame
	end

	-- Peana del mentor (la estatua la pone cada cliente)
	local spot = box(m, 2.6, 0.5, 2.6, cf * C(-3.6, 1.75, 1.2), STONE, { CanCollide = true, Name = "MentorSpot" })
	box(m, 2.0, 0.5, 0.2, cf * C(-3.6, 1.75, -0.2), GOLD, { Material = Enum.Material.Metal, Name = "MentorPlate" })

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Dar el relevo"
	prompt.ObjectText = "Altar de la Estirpe"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = anvil

	Tidy.fix(m)
	m.PrimaryPart = top
	m:SetAttribute("MentorCF", spot.CFrame * C(0, 0.25, 0)) -- pies de la estatua
	m:SetAttribute("Objeto", true)
	CollectionService:AddTag(m, "LegacyAltar")
	m.Parent = parent
	return m
end

return LegacyAltar
