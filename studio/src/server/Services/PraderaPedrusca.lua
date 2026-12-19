-- Peñascos de adorno de la Pradera Pedrusca (región 1, BosqueBuilder): cubos grises con musgo, de
-- todos los tamaños y sin barra de vida, para no confundirlos con las rocas que se pican.
-- (Hasta el 19-12 este módulo decoraba la parcela cuadrada antigua; la Pradera es ahora el prado.)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Props = require(script.Parent.MapProps)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID, SOFT = { CanCollide = true }, { CastShadow = false }

local Pradera = {}

local STONE = { RGB(146, 148, 150), RGB(130, 133, 138), RGB(160, 160, 158), RGB(138, 136, 130) }
local MOSS = { RGB(112, 148, 78), RGB(126, 162, 86) }

-- Peñasco de columnas de cubos: alto en el centro, roto por los bordes, con hierba arriba.
-- r = radio, h = altura, unit = lado de la columna. Devuelve las piezas que usa.
local function crag(parent, at, rng, r, h, unit)
	local m = Props.group(parent, "Penasco")
	local turn = C(at) * A(0, math.rad(rng:NextInteger(0, 5) * 15), 0)
	local stone = STONE[rng:NextInteger(1, #STONE)]
	local n = math.ceil(r / unit)
	local leanX, leanZ = rng:NextNumber(-0.25, 0.25), rng:NextNumber(-0.25, 0.25) -- la cima no va centrada
	for i = -n, n do
		for j = -n, n do
			local x, z = i * unit, j * unit
			local d = math.sqrt((x / r - leanX) ^ 2 + (z / r - leanZ) ^ 2)
			local edge = math.sqrt(x * x + z * z) / r
			if edge <= 1 + rng:NextNumber(-0.12, 0.08) then
				local tall = h * math.clamp(1.08 - d * d * 0.85, 0.12, 1) * rng:NextNumber(0.78, 1.1)
				tall = math.max(0.8, math.round(tall / 0.8) * 0.8)
				local color = if (i + j) % 3 == 0 then dark(stone, 0.08) elseif (i * 2 + j) % 5 == 0 then light(stone, 0.08) else stone
				box(m, unit + 0.06, tall + 1, unit + 0.06, turn * C(x, tall / 2 - 0.5, z), color, SOLID)
				if tall > h * 0.45 and rng:NextNumber() < 0.6 then
					box(m, unit + 0.3, 0.45, unit + 0.3, turn * C(x, tall + 0.2, z), MOSS[rng:NextInteger(1, 2)], SOFT)
				elseif rng:NextNumber() < 0.5 then -- canto suelto encima: rompe la cara lisa
					box(m, unit * 0.55, 0.5, unit * 0.5, turn * C(x + unit * 0.12, tall + 0.2, z - unit * 0.1), light(color, 0.12), SOFT)
				end
			end
		end
	end
	for _ = 1, math.ceil(r * 0.9) do -- piedrecitas al pie
		local a, s = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0.6, 1.5)
		local far = r * rng:NextNumber(1.05, 1.3)
		box(m, s, s * 0.7, s * 0.85, C(at + V(math.cos(a) * far, s * 0.25, math.sin(a) * far)) * A(0, a, 0), light(stone, rng:NextNumber(0, 0.12)), SOFT)
	end
	return m
end

Pradera.crag = crag

return Pradera
