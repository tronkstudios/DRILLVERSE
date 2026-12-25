-- Plantas que se mecen con el viento, solo en tu pantalla y solo las que tienes cerca.
-- Las piezas llevan la etiqueta "Sway" (la pone MapProps o MapWild al construir el mapa) y
-- dos atributos: Pivot, el pie de la planta, y Sway, cuántos grados se inclina como mucho.
-- Todas las hojas de una planta giran juntas alrededor de su pie: la copa no se despega.
-- Con menos calidad se mueven menos plantas y menos veces; con «reducir movimiento», ninguna.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local RockFeel = require(script.Parent.RockFeel)

local CELL = 64       -- rejilla para buscar rápido las plantas cercanas
-- Por calidad: más lejos no se mueve nada, y cada cuánto se recalcula.
local RANGE = { 60, 90, 120 }
local RATE = { 1 / 15, 1 / 24, 1 / 30 }
local WIND = Vector3.new(1, 0, 0.45).Unit:Cross(Vector3.yAxis) -- eje del vaivén

local PlantSway = {}
local cells = {}      -- ["x,z"] = { entrada, ... }
local active = {}     -- [entrada] = true mientras está cerca
local known = setmetatable({}, { __mode = "k" })

local function cellOf(x, z)
	return math.floor(x / CELL), math.floor(z / CELL)
end

local function add(part)
	if known[part] or not part:IsA("BasePart") then
		return
	end
	local pivot, degrees = part:GetAttribute("Pivot"), part:GetAttribute("Sway")
	if typeof(pivot) ~= "Vector3" or type(degrees) ~= "number" then
		return
	end
	local entry = {
		part = part,
		base = part.CFrame,
		pivot = pivot,
		amp = math.rad(degrees),
		phase = pivot.X * 0.045 + pivot.Z * 0.061, -- cada planta a su ritmo, las vecinas parecido
	}
	known[part] = entry
	local cx, cz = cellOf(pivot.X, pivot.Z)
	local key = cx .. "," .. cz
	cells[key] = cells[key] or {}
	table.insert(cells[key], entry)
end

local function swayed(entry, t)
	local a = entry.amp * (math.sin(t * 1.3 + entry.phase) * 0.75 + math.sin(t * 2.9 + entry.phase * 1.7) * 0.25)
	local p = entry.pivot
	return CFrame.new(p) * CFrame.fromAxisAngle(WIND, a) * CFrame.new(-p) * entry.base
end

local elapsed = 0
local parts, frames = {}, {}
local function update(dt)
	elapsed += dt
	local tier = RockFeel.tier()
	if elapsed < RATE[tier] then
		return
	end
	elapsed = 0
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local at = camera.CFrame.Position
	local t = os.clock()
	local seen = {}
	table.clear(parts)
	table.clear(frames)
	local cx, cz = cellOf(at.X, at.Z)
	local range = RANGE[tier]
	local reach = if RockFeel.reducedMotion() then -1 else math.ceil(range / CELL) -- -1: ninguna, y las que se movían vuelven
	for i = cx - reach, cx + reach do
		for j = cz - reach, cz + reach do
			for _, entry in cells[i .. "," .. j] or {} do
				local d = entry.pivot - at
				if d.X * d.X + d.Z * d.Z < range * range and entry.part.Parent then
					seen[entry] = true
					table.insert(parts, entry.part)
					table.insert(frames, swayed(entry, t))
				end
			end
		end
	end
	for entry in active do -- las que se han quedado lejos vuelven a su sitio
		if not seen[entry] and entry.part.Parent then
			table.insert(parts, entry.part)
			table.insert(frames, entry.base)
		end
	end
	active = seen
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function PlantSway.start()
	for _, part in CollectionService:GetTagged("Sway") do
		add(part)
	end
	CollectionService:GetInstanceAddedSignal("Sway"):Connect(add)
	RunService.RenderStepped:Connect(update)
end

return PlantSway
