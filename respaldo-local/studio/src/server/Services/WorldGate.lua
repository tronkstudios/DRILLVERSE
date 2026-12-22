-- Puerta "MUNDO ABIERTO" del juego principal, al principio del valle de las minas.
-- Mismo estilo que las puertas de zona (ZoneGates): marco temático con cartel a 25 de
-- altura y hueco de 22 x 16,6. Las columnas llevan franjas con los colores de los
-- nueve biomas, encima flota una isla con su arbolito y dentro gira el portal.
--   WorldGate.build(padre) -> modelo   (lo llama MapBuilder antes de plantar)
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local World = require(Shared.Config.World)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, RGB = CFrame.new, CFrame.Angles, Color3.fromRGB
local SOLID = { CanCollide = true }
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local WHITE = RGB(250, 250, 255)

local WorldGate = {}

function WorldGate.build(parent)
	local m = Instance.new("Model")
	m.Name = "PuertaMundoAbierto"
	m:SetAttribute("Objeto", true)
	local cf = World.GATE.cf
	local function b(x, y, z, sx, sy, sz, color, extra)
		return box(m, sx, sy, sz, cf * C(x, y, z), color, extra)
	end
	local stone, stone2 = RGB(150, 146, 140), RGB(128, 124, 120)

	-- Columnas de sillares con una franja por bioma.
	for _, s in { -1, 1 } do
		b(s * 13.5, 1, 0, 6.4, 2, 6.4, dark(stone, 0.1), SOLID)
		for i, region in World.Regions do
			local y = 2 + (i - 1) * 1.8
			b(s * 13.5, y + 0.9, 0, 4.4, 1.8, 4.4, i % 2 == 0 and stone or stone2, SOLID)
			b(s * 13.5, y + 0.9, -2.25, 3.6, 0.7, 0.2, region.accent, NEON)
		end
		-- Remate apoyado en la última franja y bajo el dintel (antes quedaba 0,6 en el aire).
		b(s * 13.5, 2 + #World.Regions * 1.8 + 0.6, 0, 5.4, 1.2, 5.4, light(stone, 0.1), SOLID)
		-- Farolillo azul en cada columna, mirando a quien llega.
		b(s * 13.5, 6, -3, 1.2, 1.6, 1.2, RGB(150, 220, 255), NEON)
	end
	-- Dintel con remaches y cartel.
	b(0, 20.6, 0, 33, 2.4, 4, stone2, SOLID)
	for x = -14, 14, 4 do
		b(x, 20.6, -2.1, 0.8, 0.8, 0.4, RGB(70, 70, 80))
	end
	b(0, 25, 0, 37.2, 8.2, 1.4, WHITE)
	local sign = b(0, 25, 0, 36, 7, 2, RGB(60, 70, 110), { Name = "ZoneSign" })
	Models.writeOn(sign, "MUNDO ABIERTO")
	-- Isla flotante encima, con su arbolito y una nube.
	local grass, rockColor = RGB(120, 190, 110), RGB(170, 150, 190)
	b(0, 31.4, 1, 10, 1.4, 7, grass)
	b(0, 30, 1, 8, 1.6, 5.4, RGB(150, 116, 86))
	b(0, 28.6, 1, 5, 1.6, 3.4, rockColor)
	b(0, 27.4, 1, 2.4, 1.2, 1.8, dark(rockColor, 0.1))
	b(2.4, 33, 1.4, 0.8, 2.2, 0.8, RGB(140, 100, 70))
	b(2.4, 35, 1.4, 3.4, 2, 3.4, RGB(236, 176, 196))
	for _, n in { { -11, 31, 6, 2.4, 4 }, { -13, 31.8, 4, 2.4, 3 }, { 12, 33, 5, 2, 3.4 } } do
		local cloud = b(n[1], n[2], 2, n[3], n[4], n[5], WHITE, { Transparency = 0.1 })
		cloud:SetAttribute("AllowFloating", true) -- las nubes flotan a propósito
	end

	-- Portal: superficie que brilla en el hueco y un aro de bloques que gira.
	local core = b(0, 8.4, 0.6, 21, 16.4, 0.6, RGB(110, 200, 255), {
		Name = "WorldPortal", Material = Enum.Material.Neon, Transparency = 0.35, CastShadow = false,
	})
	core:SetAttribute("Destination", "world")
	local ring = Instance.new("Model")
	ring.Name = "Aro"
	local center = cf * C(0, 8.4, -0.4) * A(math.rad(90), 0, 0) -- su Y local mira hacia fuera
	for i = 0, 11 do
		local a = i * math.pi / 6
		box(ring, 1.4, 1.4, 1.4, center * C(math.cos(a) * 7.4, 0, math.sin(a) * 7.4), i % 2 == 0 and RGB(200, 240, 255) or RGB(255, 220, 120), NEON)
	end
	local pivot = box(ring, 0.2, 0.2, 0.2, center, WHITE, { Transparency = 1 })
	ring.PrimaryPart = pivot
	ring:SetAttribute("Speed", 1.2)
	ring.Parent = m
	CollectionService:AddTag(ring, "Spin")

	-- Mojones con flecha a los lados del camino.
	for _, s in { -1, 1 } do
		b(s * 19, 1.2, -6, 2.4, 2.4, 2.4, stone, SOLID)
		b(s * 19, 2.6, -6, 1.2, 0.6, 1.2, RGB(150, 220, 255), NEON)
	end
	m.Parent = parent
	return m
end

return WorldGate
