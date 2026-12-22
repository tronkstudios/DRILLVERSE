-- Rendimiento del mundo: sombras de las piezas pequeñas o lejanas y radio de carga.
-- Uso (execute_luau o barra de comandos, SIEMPRE en Edit): cambia MODO.
--   medir    = solo lee
--   aplicar  = guarda copia en ServerStorage y cambia CastShadow y StreamingTargetRadius
--   revertir = devuelve las sombras y el radio de la copia
local MODO = "medir"
local PEQUENA = 5     -- lado mayor, en studs: por debajo, la pieza deja de dar sombra
local RADIO = 640     -- StreamingTargetRadius nuevo (antes 1024)
local COPIA = "Copia_rendimiento_2026_12_17"

assert(not game:GetService("RunService"):IsRunning(), "Solo en modo Edit")
local ServerStorage = game:GetService("ServerStorage")
local map = workspace:FindFirstChild("Map")
assert(map, "No está workspace.Map")

-- Los montes «Sierra» y «Horizonte» están siempre cargados y lejos: su sombra no se ve.
local lejanos = {}
local montanas = map:FindFirstChild("Montanas")
for _, name in { "Sierra", "Horizonte" } do
	local model = montanas and montanas:FindFirstChild(name)
	if model then lejanos[model] = true end
end

-- Las rocas de minar son del hilo de minerales: no se tocan.
local function deRoca(part)
	local item = part
	while item and item ~= map do
		if item:HasTag("Rock") then return true end
		item = item.Parent
	end
	return false
end

local function esLejana(part)
	for model in lejanos do
		if part:IsDescendantOf(model) then return true end
	end
	return false
end

local function clave(part)
	local p, s = part.Position, part.Size
	return string.format("%.1f,%.1f,%.1f,%.1f,%.1f,%.1f", p.X, p.Y, p.Z, s.X, s.Y, s.Z)
end
-- Huella corta (8 cifras hexadecimales) para guardar miles de piezas en poco sitio.
local function huella(text)
	local h = 5381
	for i = 1, #text do h = (h * 33 + string.byte(text, i)) % 4294967296 end
	return string.format("%08x", h)
end

local items = map:GetDescendants()

if MODO == "revertir" then
	local copia = assert(ServerStorage:FindFirstChild(COPIA), "No hay copia")
	local set = {}
	for _, value in copia:GetChildren() do
		for code in string.gmatch(value.Value, "%x%x%x%x%x%x%x%x") do set[code] = true end
	end
	local n = 0
	for i, d in items do
		if d:IsA("BasePart") and not d.CastShadow and set[huella(clave(d))] then
			d.CastShadow = true
			n += 1
		end
		if i % 3000 == 0 then task.wait() end
	end
	workspace.StreamingTargetRadius = copia:GetAttribute("Radio")
	return "sombras devueltas: " .. n .. " · radio " .. workspace.StreamingTargetRadius
end

local total, sombra, cambiar, grandes = 0, 0, {}, {}
local puntos = { Plaza = Vector3.new(0, 6, 62) }
local Fields = require(game.ReplicatedStorage.Shared.Config.Fields)
for id, field in Fields do puntos[string.format("Z%02d", id)] = field.center end
local cerca = {}
for name in puntos do cerca[name] = { [512] = 0, [640] = 0, [768] = 0, [1024] = 0 } end
for i, d in items do
	if d:IsA("BasePart") then
		total += 1
		if d.CastShadow then
			sombra += 1
			local size = d.Size
			local largest = math.max(size.X, size.Y, size.Z)
			if (largest < PEQUENA or esLejana(d)) and not deRoca(d) then
				table.insert(cambiar, d)
			end
		end
		for name, at in puntos do
			local distance = (d.Position - at).Magnitude
			for radius in cerca[name] do
				if distance <= radius then cerca[name][radius] += 1 end
			end
		end
	end
	if i % 3000 == 0 then task.wait() end
end

local out = { string.format("piezas del mapa %d · con sombra %d · a quitar %d · quedan %d", total, sombra, #cambiar, sombra - #cambiar),
	"radio actual " .. workspace.StreamingTargetRadius }
for name, counts in cerca do
	table.insert(out, string.format("%s  512:%d  640:%d  768:%d  1024:%d", name, counts[512], counts[640], counts[768], counts[1024]))
end
table.sort(out)

if MODO == "aplicar" then
	assert(not ServerStorage:FindFirstChild(COPIA), "Ya hay copia: está aplicado")
	local copia = Instance.new("Folder")
	copia.Name = COPIA
	copia:SetAttribute("Radio", workspace.StreamingTargetRadius)
	local codes = {}
	for i, part in cambiar do
		codes[i] = huella(clave(part))
		if i % 3000 == 0 then task.wait() end
	end
	for first = 1, #codes, 20000 do -- 160.000 letras por valor, por debajo del límite
		local value = Instance.new("StringValue")
		value.Name = "Sombras" .. first
		value.Value = table.concat(codes, "", first, math.min(first + 19999, #codes))
		value.Parent = copia
	end
	copia.Parent = ServerStorage
	for i, part in cambiar do
		part.CastShadow = false
		if i % 3000 == 0 then task.wait() end
	end
	workspace.StreamingTargetRadius = RADIO
	table.insert(out, "APLICADO")
end
return table.concat(out, "\n")
