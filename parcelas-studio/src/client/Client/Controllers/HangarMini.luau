-- RETRATO PLANO DE UN MECA para la tira del catálogo: unas pocas piezas de interfaz con sus colores, sin 3D (en la
-- tira hay ocho a la vez y en la ventana solo puede haber un modelo vivo). Bloqueado, se ve como una silueta oscura.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local MecaModelos = require(Shared.Mecha.MecaModelos)
local Estado = require(script.Parent.HangarEstado)

local ORO, OSCURO, SILUETA, SILUETA_CLARA = Color3.fromRGB(255, 190, 60), Color3.fromRGB(34, 38, 56), Color3.fromRGB(54, 70, 104), Color3.fromRGB(66, 86, 124)

-- Pieza: centro x, centro y, ancho, alto (de 0 a 1), giro, color y redondeo.
local CUERPO = {
	{ 0.37, 0.8, 0.13, 0.24, 0, "accent", 0.2 }, { 0.63, 0.8, 0.13, 0.24, 0, "accent", 0.2 }, -- piernas
	{ 0.35, 0.945, 0.2, 0.09, 0, "main", 0.3 }, { 0.65, 0.945, 0.2, 0.09, 0, "main", 0.3 }, -- pies
	{ 0.5, 0.67, 0.22, 0.1, 0, "oscuro", 0.2 }, -- cintura
	{ 0.17, 0.57, 0.12, 0.24, 4, "accent", 0.3 }, { 0.83, 0.52, 0.12, 0.16, -4, "accent", 0.3 }, -- brazos
	{ 0.5, 0.47, 0.42, 0.33, 0, "main", 0.18 }, -- pecho, que es la cara
	{ 0.42, 0.44, 0.13, 0.07, 14, "glow", 0.3 }, { 0.58, 0.44, 0.13, 0.07, -14, "glow", 0.3 }, -- ojos
	{ 0.5, 0.565, 0.24, 0.055, 0, "oro", 0.4 }, -- boca
	{ 0.2, 0.37, 0.24, 0.18, -12, "main", 0.3 }, { 0.8, 0.37, 0.24, 0.18, 12, "main", 0.3 }, -- hombros
	{ 0.2, 0.445, 0.22, 0.035, -12, "oro", 0.5 }, { 0.8, 0.445, 0.22, 0.035, 12, "oro", 0.5 },
	{ 0.5, 0.25, 0.18, 0.13, 0, "accent", 0.3 }, -- casco
}
local MANO = { { 0.17, 0.71, 0.14, 0.09, 0, "oscuro", 0.3 } }
local BROCA = { { 0.83, 0.635, 0.19, 0.075, 0, "oro", 0.3 }, { 0.83, 0.71, 0.14, 0.07, 0, "oro", 0.3 }, { 0.83, 0.78, 0.09, 0.065, 0, "oro", 0.3 }, { 0.83, 0.84, 0.045, 0.06, 0, "oro", 0.4 } }
local CRESTAS = {
	antena = { { 0.55, 0.12, 0.035, 0.16, 12, "oro", 0.5 } },
	ceja = { { 0.5, 0.2, 0.28, 0.045, 0, "oro", 0.5 } },
	cuernos = { { 0.38, 0.13, 0.05, 0.2, -34, "oro", 0.5 }, { 0.62, 0.13, 0.05, 0.2, 34, "oro", 0.5 } },
	corona = { { 0.42, 0.15, 0.045, 0.11, -14, "oro", 0.4 }, { 0.5, 0.12, 0.045, 0.14, 0, "oro", 0.4 }, { 0.58, 0.15, 0.045, 0.11, 14, "oro", 0.4 } },
	aleta = { { 0.5, 0.12, 0.07, 0.18, 0, "main", 0.4 } },
	estrella = { { 0.5, 0.15, 0.12, 0.12, 45, "oro", 0.2 } },
	taladro = { { 0.5, 0.17, 0.13, 0.05, 0, "oro", 0.3 }, { 0.5, 0.12, 0.09, 0.05, 0, "oro", 0.3 }, { 0.5, 0.07, 0.045, 0.05, 0, "oro", 0.4 } },
}
local ESPALDAS = { -- lo que asoma por detrás: va lo primero
	alas = { { 0.13, 0.3, 0.09, 0.42, -38, "main", 0.4 }, { 0.87, 0.3, 0.09, 0.42, 38, "main", 0.4 } },
	estela = { { 0.12, 0.26, 0.07, 0.34, -30, "accent", 0.5 }, { 0.88, 0.26, 0.07, 0.34, 30, "accent", 0.5 } },
	depositos = { { 0.34, 0.25, 0.1, 0.16, 0, "accent", 0.4 }, { 0.66, 0.25, 0.1, 0.16, 0, "accent", 0.4 } },
}

local Mini = {}

local function pieza(padre: Instance, q, espejo: boolean?)
	local f = Instance.new("Frame")
	f.Name = "Pieza"
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(if espejo then 1 - q[1] else q[1], q[2])
	f.Size = UDim2.fromScale(q[3], q[4])
	f.Rotation = q[5]
	local curva = Instance.new("UICorner")
	curva.CornerRadius = UDim.new(q[7], 0)
	curva.Parent = f
	f.Parent = padre
	return { marco = f, tinte = q[6] }
end

-- Devuelve { marco, poner(id, pintura, apagado) }. El marco es cuadrado: lo coloca quien lo usa.
function Mini.nuevo(padre: Instance): any
	local marco = Instance.new("Frame")
	marco.Name = "Retrato"
	marco.BackgroundTransparency = 1
	marco.AnchorPoint = Vector2.new(0.5, 0)
	marco.Parent = padre
	local mini, hecho, piezas = { marco = marco }, nil, {}
	function mini.poner(id: any, pintura: number?, apagado: boolean?)
		local def = Estado.def(id)
		local d = MecaModelos.DISENOS[if type(id) == "string" then def.base or 1 else id]
		if hecho ~= id then
			hecho, piezas = id, {}
			marco:ClearAllChildren()
			local lista: { any } = { ESPALDAS[d.espalda] or {}, CUERPO, CRESTAS[if type(id) == "string" then "estrella" else d.cresta] or {}, BROCA, if d.dos then {} else MANO }
			if d.espalda == "aro" then
				local aro = pieza(marco, { 0.5, 0.34, 0.66, 0.66, 0, "nada", 0.5 })
				aro.marco.BackgroundTransparency = 1
				local borde = Instance.new("UIStroke")
				borde.Thickness = 2
				borde.Parent = aro.marco
				table.insert(piezas, { marco = aro.marco, borde = borde, tinte = "glow" })
			end
			for _, grupo in lista do
				for _, q in grupo do
					table.insert(piezas, pieza(marco, q))
				end
			end
			if d.dos then
				for _, q in BROCA do
					table.insert(piezas, pieza(marco, q, true))
				end
			end
		end
		local main, accent, glow = Estado.colores(id, pintura)
		local tintes = { main = main, accent = accent, glow = glow, oro = d.oro or ORO, oscuro = OSCURO }
		for _, p in piezas do
			local color = if not apagado then tintes[p.tinte] elseif p.tinte == "glow" or p.tinte == "oro" then SILUETA_CLARA else SILUETA
			if p.borde then
				p.borde.Color = color
			else
				p.marco.BackgroundColor3 = color
			end
		end
	end
	return mini
end

return Mini
