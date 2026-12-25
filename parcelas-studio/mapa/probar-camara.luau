-- ¿Tapa la pared la cámara? ¿Se quema la luz? (josemi, punto 10: capa 4 de Pradera). No cambia nada: se puede repetir.
-- Cámara: el jugador en cada punto pisable de cada capa, mirando a ocho lados, con la cámara de Roblox por detrás
-- (12,5 studs, 19 grados, se acerca si hay algo sólido en medio). Mala = una pared a menos de 4 studs tapa el 45 % o más.
-- Luz: suma de las luces encendidas de la cueva sobre el suelo de cada capa, con la regla de MinaNiveles.
local CUEVAS, PASO_REJILLA, LUCES = nil, 6, 3
local V = Vector3.new
local Fields = require(game.ReplicatedStorage.Shared.Config.Fields)
local out, total, bad, worst = {}, 0, 0, {}
local t0 = os.clock()
for _, cave in workspace.Map.Cuevas:GetChildren() do
	local id = tonumber(cave.Name:match("%d+")) :: number
	if CUEVAS and not table.find(CUEVAS, id) then continue end
	local field = Fields[id]
	local c, f = field.center, if field.entry == "W" then -1 else 1
	local y1, step = cave:GetAttribute("Suelo1") or c.Y, cave:GetAttribute("Paso") or 12
	local line = {}
	for n = 1, 6 do
		local skip = {}
		local rocks = workspace.Map:FindFirstChild(field.name)
		if rocks and rocks:FindFirstChild("Rocks") then table.insert(skip, rocks.Rocks) end
		for k = 1, n - 1 do table.insert(skip, cave["Capa_" .. k].Suelo) end
		if n > 1 then for _, p in rocks and rocks:GetChildren() or {} do if p.Name == "Tile" then table.insert(skip, p) end end end
		local solid = RaycastParams.new()
		solid.FilterDescendantsInstances, solid.RespectCanCollide = skip, true
		local body = OverlapParams.new()
		body.FilterDescendantsInstances, body.RespectCanCollide, body.MaxParts = skip, true, 1
		local floor = y1 - step * (n - 1)
		local lamps, light, points = {}, 0, 0
		for _, d in cave:GetDescendants() do
			if d:IsA("PointLight") then
				local capa = d.Parent:GetAttribute("Capa")
				local own = d.Parent:GetAttribute("Propia")
				if not capa or (if own then capa == n else capa <= n and capa > n - LUCES) then table.insert(lamps, { p = d.Parent.Position, r = d.Range, b = d.Brightness }) end
			end
		end
		local layerBad, layerAll = 0, 0
		for u = -48, 48, PASO_REJILLA do
			for v = -48, 48, PASO_REJILLA do
				local at = V(c.X + u * f, floor, c.Z + v)
				local down = workspace:Raycast(at + V(0, 6, 0), V(0, -7, 0), solid)
				if not down or math.abs(down.Position.Y - floor) > 0.6 then continue end
				if #workspace:GetPartBoundsInBox(CFrame.new(at + V(0, 3.2, 0)), V(2, 4.6, 1.4), body) > 0 then continue end -- ahí no cabe el cuerpo
				local sum = 0
				for _, l in lamps do
					local d = (l.p - at).Magnitude
					if d < l.r then sum += l.b * (1 - (d / l.r) ^ 2) ^ 2 end
				end
				light, points = math.max(light, sum), points + 1
				local focus = at + V(0, 4.5, 0)
				for k = 0, 7 do
					local look = CFrame.lookAt(focus, focus + V(math.cos(k * math.pi / 4), -math.tan(math.rad(19)), math.sin(k * math.pi / 4)))
					local back = workspace:Raycast(focus, -look.LookVector * 12.5, solid)
					local eye = focus - look.LookVector * (if back then math.max(back.Distance - 0.1, 0.5) else 12.5)
					local covered = 0
					for i = -4, 4 do
						for j = -2, 2 do
							local dir = (look * CFrame.new(math.tan(math.rad(51)) * i / 4, math.tan(math.rad(35)) * j / 2, -1)).Position - focus
							local hit = workspace:Raycast(eye, dir.Unit * 4, solid)
							if hit and math.abs(hit.Normal.Y) < 0.7 then covered += 1 end
						end
					end
					layerAll += 1
					if covered / 45 >= 0.45 then
						layerBad += 1
						table.insert(worst, { id = id, n = n, u = u, v = v, k = k, c = covered / 45 })
					end
				end
			end
		end
		total += layerAll
		bad += layerBad
		table.insert(line, string.format("c%d %d/%d luz %.1f", n, layerBad, layerAll, light))
	end
	table.insert(out, id .. ": " .. table.concat(line, " | "))
end
local seen, list = {}, {}
for _, w in worst do
	local key = w.u .. "," .. w.v
	seen[key] = (seen[key] or 0) + 1
end
for key, n in seen do table.insert(list, { key, n }) end
table.sort(list, function(a, b) return a[2] > b[2] end)
local top = {}
for i = 1, math.min(14, #list) do table.insert(top, list[i][1] .. "×" .. list[i][2]) end
return string.format("vistas malas %d de %d (%.2f %%), %.1f s\n%s\nsitios que más se repiten (u,v): %s", bad, total, bad / math.max(total, 1) * 100, os.clock() - t0, table.concat(out, "\n"), table.concat(top, "  "))
