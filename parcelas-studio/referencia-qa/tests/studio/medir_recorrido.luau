--!nonstrict
-- Mide el primer recorrido en una copia local en Play (servidor), sin tocar nada:
-- distancia caminable (PathfindingService), giros, visibilidad desde la cámara de aparición,
-- tamaño en pantalla y tiempo andando. Se pega en execute_luau (Server) o en la barra de
-- comandos con la partida en marcha. Cambia LAYOUTS para comparar distribuciones.
-- Uso: devuelve un texto con una fila por tramo y un resumen por distribución.
local PathfindingService = game:GetService("PathfindingService")

local WALK = 28 -- studs/s (WalkSpeed medido en la copia)
local KID_WALK = 16 -- un niño que se para y duda: velocidad media efectiva supuesta
local VIEW_HALF = 43 -- grados a cada lado que ve una tableta 4:3 con FOV 70 (el caso más estrecho)
local SPAWN = Vector3.new(0, 5.5, 62)
local CAMERA = Vector3.new(0, 10.5, 73.6) -- cámara por defecto al aparecer (medida en Play)
local FORWARD = Vector3.new(0, 0, -1) -- la aparición mira al norte

local function path(from, to)
	local p = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 3 })
	local ok = pcall(function()
		p:ComputeAsync(from, to)
	end)
	if not ok or p.Status ~= Enum.PathStatus.Success then
		return nil
	end
	local pts = {}
	for _, w in p:GetWaypoints() do
		table.insert(pts, w.Position)
	end
	return pts
end

local function measure(pts)
	local length, turns, last = 0, 0, nil
	for i = 2, #pts do
		local seg = (pts[i] - pts[i - 1]) * Vector3.new(1, 0, 1)
		length += seg.Magnitude
		if seg.Magnitude > 0.5 then
			local dir = seg.Unit
			if last and math.deg(math.acos(math.clamp(last:Dot(dir), -1, 1))) > 30 then
				turns += 1
			end
			last = dir
		end
	end
	return length, turns
end

local function visible(target, size)
	local flat = (target - CAMERA) * Vector3.new(1, 0, 1)
	local angle = math.deg(math.acos(math.clamp(flat.Unit:Dot(FORWARD), -1, 1)))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in game:GetService("Players"):GetPlayers() do
		table.insert(ignore, p.Character)
	end
	params.FilterDescendantsInstances = ignore
	-- Tres rayos (base, centro, arriba): se ve si llega alguno.
	local clear = 0
	for _, h in { 0.25, 0.5, 0.9 } do
		local aim = target + Vector3.new(0, size * h, 0)
		local hit = workspace:Raycast(CAMERA, (aim - CAMERA) * 0.97, params)
		if not hit then
			clear += 1
		end
	end
	local distance = (target - CAMERA).Magnitude
	local degrees = math.deg(2 * math.atan(size / (2 * distance)))
	return angle, clear, degrees
end

local function run(layout)
	local rows = { "== " .. layout.name }
	local total, totalTurns = 0, 0
	local at = SPAWN
	for _, leg in layout.legs do
		local pts = path(at, leg.to)
		local length, turns
		if pts then
			length, turns = measure(pts)
		else
			length, turns = ((leg.to - at) * Vector3.new(1, 0, 1)).Magnitude, -1
		end
		local angle, clear, degrees = visible(leg.to, leg.size or 8)
		total += length
		totalTurns += math.max(turns, 0)
		table.insert(rows, string.format(
			"%-12s %5.0f studs  %4.1f s (niño %4.1f s)  giros %s  | desde aparición: %3.0f° del frente %s, %d/3 rayos libres, %4.1f° de alto",
			leg.name, length, length / WALK, length / KID_WALK, turns >= 0 and tostring(turns) or "sin camino",
			angle, angle <= VIEW_HALF and "(en vista)" or "(FUERA)", clear, degrees
		))
		at = leg.to
	end
	table.insert(rows, string.format("TOTAL %5.0f studs, %4.1f s andando (niño %4.1f s), %d giros", total, total / WALK, total / KID_WALK, totalTurns))
	return table.concat(rows, "\n")
end

local V = Vector3.new
local LAYOUTS = {
	{
		name = "ACTUAL (cantera de bienvenida + plaza)",
		legs = {
			{ name = "cantera", to = V(-24, 3, 37), size = 6 },
			{ name = "VENDER", to = V(79, 5, 8), size = 24 },
			{ name = "taller", to = V(-54, 5, -61), size = 25 },
		},
	},
	{
		name = "A · circuito corto (anillo alrededor de la aparición)",
		legs = {
			{ name = "cantera", to = V(-30, 3, 48), size = 6 },
			{ name = "VENDER", to = V(0, 3, 26), size = 12 },
			{ name = "taller", to = V(30, 3, 48), size = 14 },
			{ name = "vuelta", to = V(0, 3, 56), size = 2 },
		},
	},
	{
		name = "B · plaza compacta con ramales",
		legs = {
			{ name = "cantera", to = V(-10, 3, 40), size = 6 },
			{ name = "VENDER", to = V(20, 3, 36), size = 12 },
			{ name = "taller", to = V(-2, 3, 20), size = 14 },
			{ name = "a la cantera", to = V(-10, 3, 40), size = 6 },
		},
	},
}

local out = {}
for _, layout in LAYOUTS do
	table.insert(out, run(layout))
end
return table.concat(out, "\n\n")
