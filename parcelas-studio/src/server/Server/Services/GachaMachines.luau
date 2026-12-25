-- Puestos de la Geoda Mecánica, uno por colección (ver Config/Gacha).
--   GachaMachines.build(padre, cf, capsuleId) -> modelo. cf: en el suelo, mirando a quien llega (-Z).
--     Su huella no pasa de 8,4 por 6,5: en la plaza van en fila, a 9 studs uno de otro.
--   GachaMachines.refresh() -> cuántos ha cambiado. Pone el puesto de ahora en el sitio de cada puesto viejo
--     que siga guardado en el mapa (se sabe por VERSION). Se puede llamar siempre: lo ya cambiado no se toca.
--   GachaMachines.pulso(coleccion, talla, cercaDe) -> lanza el efecto de hallazgo en el puesto de esa colección.
-- La piedra es la misma para cualquier premio (Shared/GeodaModelo): nada de fuera dice lo que lleva dentro.
-- El ProximityPrompt lo escucha GachaController; el clic y el toque sobre la piedra, GeodaPuesto. El letrero
-- lleva el precio de cada uno (lo escribe GeodaPuesto en su pantalla) y el tablero de detrás, los % de partida.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = require(Shared.Models)
local Gacha = require(Shared.Config.Gacha)
local Miners = require(Shared.Config.Miners)
local Geo = require(Shared.GeodaModelo)
local Talla = require(Shared.Talla)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local NAVY, NAVY2, GOLD, INK = RGB(30, 30, 62), RGB(52, 51, 96), RGB(255, 190, 58), RGB(20, 18, 40)
local CREAM = RGB(255, 246, 222)

local GachaMachines = {}
GachaMachines.VERSION = 3 -- súbela al cambiar el dibujo: los puestos guardados en el mapa se rehacen una vez

------------------------------------------------------------------ LETREROS
-- Las letras van en una placa lisa: en una talla, la cara del letrero no cae donde se ve.
local function plate(parent, name, size, cf, color)
	local part = Geo.part(parent, name, size, cf, color, false)
	part.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Letras"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 64
	gui.LightInfluence = 0
	gui.MaxDistance = 140
	gui.Parent = part
	return part, gui
end

local function line(gui, name, text, color, x, y, w, h, align)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position, label.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextXAlignment = align or Enum.TextXAlignment.Center
	label.Parent = gui
	return label
end

-- El nombre corto de la colección: «Geoda · Superficie» -> «SUPERFICIE».
local function short(capsule)
	return string.upper(string.match(capsule.name, "·%s*(.+)$") or capsule.name)
end

local function sign(m, cf, capsule, tone)
	-- Dos mástiles por detrás de la piedra: de frente solo se ve el letrero por encima.
	for _, side in { -1, 1 } do
		Talla.shape(m, "Mastil", "Bisel", V(0.42, 7.3, 0.5), cf * C(side * 1.55, 5.1, 2.62), NAVY2)
		Talla.shape(m, "Remate", "Bisel", V(0.62, 0.34, 0.72), cf * C(side * 1.55, 1.75, 2.62), GOLD)
	end
	local at = cf * C(0, 8.75, 2.3) * A(-0.12, 0, 0)
	Talla.shape(m, "Marco", "Bisel", V(6.6, 2.2, 0.42), at, GOLD)
	Talla.shape(m, "Fondo", "Bisel", V(6.34, 1.94, 0.56), at, NAVY) -- asoma por las dos caras: por detrás también tiene marco
	local _, gui = plate(m, "Sign", V(6.0, 1.7, 0.08), at * C(0, 0, -0.29), NAVY)
	line(gui, "Nombre", short(capsule), CREAM, 0.03, 0.05, 0.94, 0.52)
	local pill = Instance.new("Frame")
	pill.Name = "Pastilla"
	pill.AnchorPoint, pill.Position, pill.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.6), UDim2.fromScale(0.8, 0.34)
	pill.BackgroundColor3, pill.BorderSizePixel = GOLD, 0
	pill.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = pill
	line(pill, "Precio", "Con monedas del juego", INK, 0.05, 0.08, 0.9, 0.84) -- GeodaPuesto pone el de cada jugador
	-- El color de la colección, arriba: se distingue de lejos sin leer.
	for i, spec in { { 0, 0.95, 1.5, 0 }, { -0.62, 0.72, 1.05, 0.32 }, { 0.62, 0.72, 1.05, -0.32 } } do
		Talla.shape(m, "Joya", "Cristal", V(0.62, spec[3], 0.62), at * C(spec[1], 0.95 + spec[3] * 0.3, 0.05) * A(0, 0, spec[4]), tone.cristal:Lerp(tone.cristal2, if i == 1 then 0.7 else 0.35), Enum.Material.Glass)
	end
end

-- Los % de partida, sin suerte ni garantías. Los de cada uno, exactos, salen en la ventana antes de pagar.
local function board(m, cf, capsule, tone)
	local miner = 100 - Gacha.MECA
	local at = cf * C(0, 3.1, 2.96) * A(0, math.pi, 0)
	-- El oro, solo por la cara que se lee: de frente no asoma nada por los lados de la piedra.
	Talla.shape(m, "Marco", "Bisel", V(4.3, 3.5, 0.28), at, NAVY2)
	Geo.part(m, "Filo", V(4.12, 3.3, 0.06), at * C(0, 0, -0.13), GOLD, false)
	local _, gui = plate(m, "Odds", V(4.0, 3.18, 0.08), at * C(0, 0, -0.15), INK)
	line(gui, "Titulo", short(capsule), tone.cristal2, 0.04, 0.02, 0.92, 0.14)
	line(gui, "Mineros", Gacha.percent(miner) .. " robot minero", CREAM, 0.04, 0.165, 0.92, 0.11)
	line(gui, "Mecas", Gacha.percent(Gacha.MECA) .. " meca de combate", GOLD, 0.04, 0.28, 0.92, 0.11)
	for i, key in Gacha.ORDER do
		local rarity = Miners.RARITY[key]
		local y = 0.405 + (i - 1) * 0.082
		line(gui, "Rareza" .. key, rarity.name, rarity.color, 0.08, y, 0.5, 0.076, Enum.TextXAlignment.Left)
		line(gui, "Tanto" .. key, Gacha.percent(Gacha.ODDS[key] * miner / 100), CREAM, 0.56, y, 0.36, 0.076, Enum.TextXAlignment.Right)
	end
	line(gui, "Nota", "Tus números, en la ventana", tone.cristal2, 0.06, 0.91, 0.88, 0.075)
end

------------------------------------------------------------------ EL PUESTO
function GachaMachines.build(parent, cf, capsuleId)
	local capsule = Gacha.CAPSULES[capsuleId]
	local tone = Geo.TONOS[capsuleId] or Geo.TONOS[1]
	local m = Instance.new("Model")
	m.Name = "Gacha_" .. capsuleId
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- llega entero: nadie ve media geoda

	-- El cuerpo conserva el área de interacción y la colisión del puesto. Es lo único que notan los rayos.
	local body = Models.box(m, 4.7, 4, 4.7, cf * C(0, 3, 0), capsule.color, { CanCollide = true, Transparency = 1, CastShadow = false, Name = "Body" })

	local stand = Geo.pedestal(capsuleId)
	stand:PivotTo(cf)
	for _, name in { "Tambor", "AroAlto" } do
		local solid = stand:FindFirstChild(name)
		if solid then
			solid.CanCollide = true -- que no se metan los pies en el pedestal
		end
	end
	stand.Parent = m

	local rock = Geo.geoda(capsuleId)
	Geo.poner(rock, cf * C(0, Geo.ALTO_PEDESTAL + Geo.ASIENTO, 0))
	rock.Parent = m

	sign(m, cf, capsule, tone)
	board(m, cf, capsule, tone)

	-- Cada vez que alguien abre una geoda de esta colección, aquí salta el efecto (Fx, etiqueta FxPunto).
	local spark = Geo.part(m, "Hallazgo", V(1, 1, 1), cf * C(0, 5.4, -0.6), tone.luz, false)
	spark.Transparency, spark.CastShadow = 1, false
	spark:SetAttribute("Fx", "hallazgo")
	spark:SetAttribute("FxPulso", 0)
	spark:SetAttribute("FxTalla", 1)
	CollectionService:AddTag(spark, "FxPunto")

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ver geoda" -- primero se ven el precio y los %; se taladra en la pantalla
	prompt.ObjectText = "Geoda Mecánica"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = body

	m.PrimaryPart = body
	m:SetAttribute("CapsuleId", capsuleId)
	m:SetAttribute("Objeto", true)
	m:SetAttribute("VersionPuesto", GachaMachines.VERSION)
	m:SetAttribute("BrocaTallada", ReplicatedStorage:FindFirstChild("BrocasTalladas") ~= nil)
	CollectionService:AddTag(m, "GachaMachine") -- la busca GachaController
	CollectionService:AddTag(m, "GeodaMecanica") -- la buscan Bujía y GeodaPuesto
	m.Parent = parent
	return m
end

-- La broca helicoidal de dentro (Shared/BrocaHelicoidal, lote de Mecas) se talla en el servidor al arrancar. El
-- puesto no la espera: sale con la de reserva y se cambia una vez, en cuanto la buena está.
local pidiendo = false
local function conBroca()
	local modulo = Shared:FindFirstChild("BrocaHelicoidal")
	if pidiendo or not modulo or ReplicatedStorage:FindFirstChild("BrocasTalladas") then
		return
	end
	pidiendo = true
	task.spawn(function()
		pcall(function()
			require(modulo).publicar() -- si ya la está tallando otro, no repite nada
		end)
		if ReplicatedStorage:WaitForChild("BrocasTalladas", 60) then
			GachaMachines.refresh()
		end
	end)
end

function GachaMachines.refresh(): number
	local changed = 0
	local tallada = ReplicatedStorage:FindFirstChild("BrocasTalladas") ~= nil
	for _, old in CollectionService:GetTagged("GachaMachine") do
		local id = old:GetAttribute("CapsuleId")
		local body = old:FindFirstChild("Body")
		local vieja = old:GetAttribute("VersionPuesto") ~= GachaMachines.VERSION or (tallada and old:GetAttribute("BrocaTallada") ~= true)
		if vieja and Gacha.CAPSULES[id] and body and old:IsDescendantOf(workspace) then
			local parent, cf = old.Parent, body.CFrame * C(0, -3, 0)
			local ok, err = pcall(GachaMachines.build, parent, cf, id) -- si algo falla, la vieja se queda
			if ok then
				old:Destroy()
				changed += 1
			else
				warn("[GachaMachines] no he podido cambiar la máquina", id, err)
			end
		end
	end
	conBroca()
	return changed
end

-- talla: lo grande que es el hallazgo (1 = normal). cercaDe: dónde está quien la abre, si hay más de un puesto.
function GachaMachines.pulso(coleccion: number, talla: number?, cercaDe: Vector3?)
	local best, gap = nil, math.huge
	for _, m in CollectionService:GetTagged("GachaMachine") do
		if m:GetAttribute("CapsuleId") == coleccion and m:IsDescendantOf(workspace) then
			local spark = m:FindFirstChild("Hallazgo")
			local far = if spark and cercaDe then (spark.Position - cercaDe).Magnitude else 0
			if spark and far < gap then
				best, gap = spark, far
			end
		end
	end
	if best then
		best:SetAttribute("FxTalla", talla or 1)
		best:SetAttribute("FxPulso", (best:GetAttribute("FxPulso") or 0) + 1)
	end
end

return GachaMachines
