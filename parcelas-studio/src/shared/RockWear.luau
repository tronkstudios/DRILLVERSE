-- Desgaste de las rocas: cómo queda cada roca según la vida que le falta.
-- La roca se rompe DESDE ARRIBA: a cada nivel de desgaste se corta más abajo, el borde queda
-- en escalones irregulares, salen grietas por los lados, asoma mineral por dentro y caen
-- cascotes al suelo. Como el corte se hace sobre las piezas de cada forma de roca (montículo,
-- pilar, geoda, losa, pila, arco y racimo de cristales), cada tipo tiene su propio modelo en
-- cada nivel: al pilar se le va la punta, al arco se le cae el dintel, la losa pierde capas...
--
-- Este módulo solo hace cuentas (no crea piezas): recibe la lista de bloques de la roca y
-- devuelve la lista de bloques del modelo desgastado. Lo usa RockWearController en el cliente.
local RockWear = {}

-- Vida (de 0 a 1) por debajo de la cual se pasa a cada nivel de desgaste.
RockWear.THRESHOLDS = { 0.75, 0.5, 0.25 }
-- Altura a la que queda cortada la roca en cada nivel (proporción de su altura):
--   1 (75 %) grietas largas, casi sin perder altura; 2 (50 %) se desprende la parte de arriba;
--   3 (25 %) queda el corazón de la roca con el mineral a la vista.
RockWear.CUT = { 0.92, 0.62, 0.36 }
RockWear.STAGES = #RockWear.THRESHOLDS

export type Piece = {
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	kind: string?, -- nil = pieza original, "crack", "ore", "rubble"
	source: BasePart?, -- pieza real de la que sale (para copiar su forma)
	stone: boolean?, -- bloque de piedra con las aristas rotas
	gem: boolean?, -- mineral tallado: se queda entero o se cae, no se parte en cubos
	crystal: boolean?, -- racimos: el mineral es la roca y encoge con el desgaste
}

local BLACK = Color3.new(0, 0, 0)
local JAG = { 0.09, -0.07, 0.03, -0.12 }
local JAG_SCALE = { 0.45, 1, 0.8 } -- el borde roto es más suave en la primera etapa

-- Nivel de desgaste (0 = entera ... 3 = casi rota) según la vida.
function RockWear.stageOf(hp: number, maxHp: number): number
	local ratio = if maxHp > 0 then hp / maxHp else 1
	local stage = 0
	for i, limit in RockWear.THRESHOLDS do
		if ratio <= limit then
			stage = i
		end
	end
	return stage
end

-- Altura (en el mundo) del corte de una roca en un nivel de desgaste.
function RockWear.cutY(groundY: number, height: number, stage: number): number
	if stage <= 0 then
		return groundY + height
	end
	return groundY + height * RockWear.CUT[stage]
end

-- Número "al azar" pero siempre igual para la misma roca, nivel y pieza (entre 0 y 1).
local function noise(seed: number, i: number): number
	return ((seed * 9301 + i * 49297 + 233) % 233280) / 233280
end

-- pieces = bloques de la roca entera. Devuelve los bloques del modelo desgastado y la lista de
-- los que se han caído (para soltar cascotes en su sitio).
function RockWear.slice(pieces: { Piece }, groundY: number, height: number, stage: number, oreColor: Color3, oreMaterial: Enum.Material, seed: number): ({ Piece }, { Piece })
	if stage <= 0 then
		return pieces, {}
	end
	local cut = RockWear.cutY(groundY, height, stage)
	local out: { Piece } = {}
	local fallen: { Piece } = {}
	local columns = 0
	local exposed = false
	local stone = pieces[1].color

	-- El mineral se distingue de la piedra por el color (se parece más al del mineral).
	local function isOre(color: Color3): boolean
		local function far(c: Color3): number
			return math.abs(color.R - c.R) + math.abs(color.G - c.G) + math.abs(color.B - c.B)
		end
		return far(oreColor) < far(stone)
	end

	local function add(cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, transparency: number, kind: string?, stoneBlock: boolean?)
		table.insert(out, { cf = cf, size = size, color = color, material = material, transparency = transparency, kind = kind, stone = stoneBlock })
	end

	-- Grieta en zigzag pegada a una cara lateral de una columna (dos tramos oscuros medio hundidos).
	local function crack(cf: CFrame, size: Vector3, sideX: number, sideZ: number, n: number)
		local dark = stone:Lerp(BLACK, 0.55)
		local len = math.min(size.Y * 0.8, height * (if stage == 1 then 0.6 else 0.2 + 0.05 * stage))
		local thick = math.max(height * 0.028, 0.1)
		if len < thick * 1.5 then
			return
		end
		local slide = (noise(seed, n) - 0.5) * 0.5
		local top = size.Y / 2 - len / 4 - thick / 2 - math.min(size.Y * 0.1, 0.35) -- sin pasar de la arista rota
		if sideX ~= 0 then
			local x = sideX * size.X / 2
			add(cf * CFrame.new(x, top, slide * size.Z), Vector3.new(thick * 0.6, len / 2 + thick, thick), dark, Enum.Material.SmoothPlastic, 0, "crack")
			add(cf * CFrame.new(x, top - len / 2, slide * size.Z + thick * 0.9), Vector3.new(thick * 0.6, len / 2 + thick, thick), dark, Enum.Material.SmoothPlastic, 0, "crack")
		else
			local z = sideZ * size.Z / 2
			add(cf * CFrame.new(slide * size.X, top, z), Vector3.new(thick, len / 2 + thick, thick * 0.6), dark, Enum.Material.SmoothPlastic, 0, "crack")
			add(cf * CFrame.new(slide * size.X + thick * 0.9, top - len / 2, z), Vector3.new(thick, len / 2 + thick, thick * 0.6), dark, Enum.Material.SmoothPlastic, 0, "crack")
		end
	end

	for index, p in pieces do
		local up, right, look = p.cf.UpVector, p.cf.RightVector, p.cf.LookVector
		local halfY = math.abs(up.Y) * p.size.Y / 2 + math.abs(right.Y) * p.size.X / 2 + math.abs(look.Y) * p.size.Z / 2
		local y = p.cf.Position.Y
		local bottom, top = y - halfY, y + halfY
		local upright = up.Y > 0.99
		if p.gem then
			if p.crystal and top > cut and bottom < cut - height * 0.08 then
				local k = (cut - bottom) / (top - bottom)
				local foot = Vector3.new(p.cf.Position.X, bottom, p.cf.Position.Z)
				local copy = table.clone(p)
				copy.size = p.size * k
				copy.cf = p.cf.Rotation + foot + (p.cf.Position - foot) * k
				table.insert(out, copy)
			elseif stage == 1 and not p.crystal and y > cut then
				-- Primera etapa: el mineral grande aguanta arriba; solo baja lo que baja la roca.
				local copy = table.clone(p)
				copy.cf = p.cf - Vector3.new(0, height * (1 - RockWear.CUT[1]), 0)
				table.insert(out, copy)
			elseif top > cut and (y > cut or bottom > cut - height * 0.2) then
				table.insert(fallen, p)
			else
				table.insert(out, p)
			end
		elseif index > 1 and isOre(p.color) and bottom > cut - height * 0.2 then
			-- Trocitos (mineral) pegados al borde roto: se caen con él, así no quedan en el aire.
			table.insert(fallen, p)
		elseif top <= cut + 0.02 then
			table.insert(out, p) -- queda por debajo del corte: intacta
			-- Grietas en las cuatro caras de los bloques grandes: la roca entera se ve a punto de ceder.
			local thin = math.min(p.size.X, p.size.Z)
			if upright and not isOre(p.color) and thin > height * 0.25 or upright and p.size.Y > height * 0.35 and thin > height * 0.1 then
				for side, q in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					if stage > 1 or side % 2 == index % 2 or index == 1 then
						crack(p.cf, p.size, q[1], q[2], index * 5 + side)
					end
				end
			end
		elseif bottom >= cut - 0.02 or not upright then
			if not upright and y < cut then
				table.insert(out, p)
			else
				table.insert(fallen, p)
			end
		else
			-- El corte la atraviesa: se queda la parte de abajo, partida en columnas de distinta
			-- altura para que el borde roto quede irregular.
			local full = p.size.Y
			local keep = cut - bottom
			local wide = math.min(p.size.X, p.size.Z) > height * 0.3
			local quads = if wide then { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } else { { 0, 0 } }
			for k, q in quads do
				columns += 1
				local jag = JAG[(columns + index + stage) % #JAG + 1] * height * (if wide then 1 else 0.6) * JAG_SCALE[stage]
				local h = math.clamp(keep + jag, math.min(full, height * 0.06), full)
				local size = if wide then Vector3.new(p.size.X / 2, h, p.size.Z / 2) else Vector3.new(p.size.X, h, p.size.Z)
				local cf = p.cf * CFrame.new(q[1] * p.size.X / 4, -full / 2 + h / 2, q[2] * p.size.Z / 4)
				local tone = if k % 2 == 0 then p.color:Lerp(BLACK, 0.07) else p.color
				add(cf, size, tone, p.material, p.transparency, nil, p.stone)
				if wide then
					if (k + stage) % 2 == 0 or stage == 1 then
						crack(cf, size, q[1], 0, columns)
					end
					if (k + stage) % 2 == 1 or stage == 1 then
						crack(cf, size, 0, q[2], columns + 7)
					end
					-- Mineral que asoma por la rotura (solo en el bloque principal): un poco en la
					-- segunda etapa y todo el corazón en la última.
					if index == 1 and (stage == 3 or stage == 2 and k % 2 == 1) then
						local s = height * ((if stage == 3 then 0.19 else 0.1) + 0.04 * noise(seed, columns))
						add(cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, noise(seed, k) * 1.5, 0), Vector3.new(s, s, s), oreColor, oreMaterial, 0, "ore")
						exposed = true
					end
				end
			end
		end
	end

	-- Última etapa: si la forma de la roca no ha dejado mineral a la vista, asoma un corazón de mineral.
	if stage == 3 and not exposed then
		local center = Vector3.new(pieces[1].cf.Position.X, cut, pieces[1].cf.Position.Z)
		for i = 1, 4 do
			local s = height * (0.3 - i * 0.035)
			local turn = CFrame.Angles(0, i * 1.7 + noise(seed, i), 0)
			local away = if i == 1 then 0 else height * 0.2
			add(CFrame.new(center) * turn * CFrame.new(away, -s * 0.15, 0), Vector3.new(s, s, s), oreColor, oreMaterial, 0, "ore")
		end
	end

	-- Cascotes en el suelo alrededor de la roca: más cuantos más golpes lleva.
	local first = pieces[1]
	local radius = math.max(first.size.X, first.size.Z) * 0.62
	for i = 1, stage * 2 do
		local angle = (i / (stage * 2) + noise(seed, i + 40) * 0.2) * math.pi * 2
		local s = height * (0.07 + 0.05 * noise(seed, i + 80))
		local at = Vector3.new(first.cf.Position.X + math.cos(angle) * (radius + s), groundY + s / 2, first.cf.Position.Z + math.sin(angle) * (radius + s))
		add(CFrame.new(at) * CFrame.Angles(0, angle, 0), Vector3.new(s, s, s), if i % 3 == 0 then oreColor else stone:Lerp(BLACK, 0.12), if i % 3 == 0 then oreMaterial else Enum.Material.SmoothPlastic, 0, "rubble")
	end
	return out, fallen
end

return RockWear
