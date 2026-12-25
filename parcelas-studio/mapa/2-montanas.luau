-- 2. LAS MINAS, DENTRO DE MONTAÑAS (josemi, 25-12). Un anillo de roca tallada rodea cada parcela por fuera de su
-- valla, con la puerta de siempre como boca. El cielo queda abierto: así la cámara trabaja igual que antes.
-- Se puede repetir: borra y rehace solo su grupo (workspace.Map.MontanasMinas).
local V, C = Vector3.new, CFrame.new
local map = workspace.Map
-- Una copia recién leída: `require` recuerda la ficha de antes de mover las parcelas.
local fresh = game.ReplicatedStorage.Shared.Config.Fields:Clone()
fresh.Parent = game.ReplicatedStorage.Shared.Config
local Fields = require(fresh)
fresh:Destroy()
local ROCA = game.ReplicatedStorage.TallasDrillverse.Roca
local old = map:FindFirstChild("MontanasMinas")
if old then old:Destroy() end
local root = Instance.new("Model")
root.Name = "MontanasMinas"
local EDGE = 73 -- por fuera de la valla
local SNOW = Color3.fromRGB(226, 234, 244)
-- Cuánto sitio hay por cada lado (studs): S = hacia la plaza (+Z), N = -Z, B = fondo.
local ROOM = { [1] = { S = 24, N = 38, B = 36 }, [2] = { S = 26, N = 38, B = 36 }, [3] = { S = 22, N = 34, B = 34 } }
local function dark(c: Color3, k: number) return c:Lerp(Color3.new(0.06, 0.05, 0.1), k) end
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
local keep = { map:FindFirstChild("Vagonetas"), map:FindFirstChild("Plaza"), map:FindFirstChild("MapaOpus"), map:FindFirstChild("NavidadOpus") }
for _, d in map:GetDescendants() do
	if d:IsA("Model") and (d.Name == "Puerta" or d.Name == "Marco" or d.Name == "PuestoMina" or d.Name == "Puesto" or d.Name == "Poste" or d.Name == "Puente") then table.insert(keep, d) end
end
overlap.FilterDescendantsInstances = keep
overlap.MaxParts = 1
local total, skipped = 0, 0
local lines = {}
for id, field in Fields do
	local model = Instance.new("Model")
	model.Name = "Montana_" .. id
	local rng = Random.new(id * 131 + 7)
	local f = if field.entry == "E" then 1 else -1
	local room = ROOM[id] or { S = 32, N = 32, B = 36 }
	local stone, deep = dark(field.stone, 0.18), dark(field.stone:Lerp(field.soil, 0.35), 0.34)
	-- Roca en local: x hacia la puerta, z como en el mundo, base hundida bajo el suelo de la parcela.
	local function rock(x: number, z: number, w: number, h: number, d: number, color: Color3, turn: number, snow: boolean?)
		local size = V(w, h + 12, d)
		local at = C(field.center + V(x * f, (h + 12) / 2 - 12, z)) * CFrame.Angles(0, math.rad(turn), 0)
		if #workspace:GetPartBoundsInBox(at, size * 0.86, overlap) > 0 then skipped += 1 return end
		local p = ROCA:Clone()
		p.Name, p.Anchored, p.CanTouch, p.CastShadow = "Roca", true, false, false -- sin sombra: la mina se queda clara y el móvil lo agradece
		p.CanCollide = true
		p.UsePartColor, p.Color, p.Material = true, color, Enum.Material.SmoothPlastic
		p.Size, p.CFrame = size, at
		p.Parent = model
		total += 1
		if snow then
			local s = ROCA:Clone()
			s.Name, s.Anchored, s.CanTouch, s.CanCollide, s.CanQuery, s.CastShadow = "Nieve", true, false, false, false, false
			s.UsePartColor, s.Color, s.Material = true, SNOW, Enum.Material.SmoothPlastic
			s.Size, s.CFrame = V(w * 0.62, h * 0.3, d * 0.62), at * C(0, (h + 12) / 2 - h * 0.13, 0)
			s.Parent = model
			total += 1
		end
	end
	local function jitter(a) return rng:NextNumber(-a, a) end
	-- Pared de dentro: seguida, sin huecos, más alta hacia el fondo.
	for i = 0, 5 do
		local x = -66 + i * 25
		for _, side in { "S", "N" } do
			local s, deepness = if side == "S" then 1 else -1, math.min(room[side], 26)
			local h = 40 - i * 3.4 + jitter(4)
			rock(x + jitter(3), s * (EDGE + deepness / 2 + 1), 36, h, deepness, if i % 2 == 0 then stone else dark(stone, 0.08), jitter(5))
		end
	end
	for i = -2, 2 do
		-- La del centro, más atrás: delante queda el rincón de detrás de la cascada (mapa/4-cuevas.luau).
		rock(-(EDGE + (if i == 0 then 32 else 14)), i * (if math.abs(i) == 1 then 34 else 31) + jitter(3), 27, 50 + jitter(6) - math.abs(i) * 2, 42, if i % 2 == 0 then stone else dark(stone, 0.08), jitter(5))
	end
	-- Cimas detrás: pocas y altas, con la punta nevada.
	rock(-(EDGE + 40), jitter(6), 40, 92 + jitter(8), 62, deep, 12 + jitter(8), true)
	rock(-(EDGE + 18), -58 + jitter(5), 40, 74 + jitter(6), 52, deep, -16 + jitter(8), true)
	rock(-(EDGE + 18), 58 + jitter(5), 40, 70 + jitter(6), 52, deep, 20 + jitter(8), true)
	if room.N >= 30 then rock(-20 + jitter(8), -(EDGE + room.N - 14), 56, 62 + jitter(6), 30, deep, jitter(6), true) end
	if room.S >= 30 then rock(-20 + jitter(8), EDGE + room.S - 14, 56, 58 + jitter(6), 30, deep, jitter(6), true) end
	-- Boca: a cada lado de la puerta, y un dintel de roca por encima.
	for _, s in { -1, 1 } do
		rock(EDGE + 6, s * 35, 17, 36 + jitter(3), 28, stone, jitter(4))
		rock(EDGE + 7, s * 59, 19, 30 + jitter(3), 32, dark(stone, 0.08), jitter(5))
	end
	do
		local size = V(17, 15, 56)
		local p = ROCA:Clone()
		p.CastShadow, p.CanCollide = false, true
		p.Name, p.Anchored, p.CanTouch, p.UsePartColor, p.Color, p.Material = "Dintel", true, false, true, dark(stone, 0.05), Enum.Material.SmoothPlastic
		p.Size, p.CFrame = size, C(field.center + V((EDGE + 5) * f, 35, 0))
		p.Parent = model
		local s = ROCA:Clone()
		s.Name, s.Anchored, s.CanTouch, s.CanCollide, s.CanQuery, s.CastShadow = "Nieve", true, false, false, false, false
		s.UsePartColor, s.Color, s.Material = true, SNOW, Enum.Material.SmoothPlastic
		s.Size, s.CFrame = V(13, 5, 44), p.CFrame * C(0, 6.6, 0)
		s.Parent = model
		total += 2
	end
	model.Parent = root
end
root.Parent = map
return string.format("montañas: %d piezas en 12 minas; %d sitios saltados por haber algo", total, skipped)
