-- 9. DÓNDE SE LLEGA A CADA ZONA (josemi, puntos 10 y 13: al viajar a Setas el letrero de la puerta quedaba entre la cámara
-- y el jugador y tapaba media pantalla). Se llegaba en el eje de la puerta, con la cámara fuera de la cueva. Aquí se elige
-- para cada zona hasta ocho sitios de la orilla, cerca de su puerta, con la vista limpia y lejos de las rocas que salen en
-- la orilla (en Edit no están: se cuentan como cajas de 9 x 7 x 9). El mejor queda en el atributo «Llegada» (CFrame) del
-- modelo de la zona y todos, del mejor al peor, en «Llegadas» («x,y,z,giro;...», giro = grados desde el centro de la mina): los usan TravelService.zoneArrival y
-- MapService.parcelArrival. Se puede repetir.
local V = Vector3.new
local fresh = game.ReplicatedStorage.Shared.Config.Fields:Clone()
fresh.Parent = game.ReplicatedStorage.Shared.Config
local Fields = require(fresh)
fresh:Destroy()
local hidden = {}
for _, d in workspace.Map:GetDescendants() do
	if d:IsA("BasePart") and not d.CanQuery then d.CanQuery = true table.insert(hidden, d) end
end
local any, solid, body = RaycastParams.new(), RaycastParams.new(), OverlapParams.new()
solid.RespectCanCollide, body.RespectCanCollide, body.MaxParts = true, true, 1
local feet = -math.huge -- el suelo que se pisa no tapa
local own: Instance? = nil -- el puesto al que se va: verlo de cerca no es una pared
local function opaque(from: Vector3, dir: Vector3): boolean -- lo primero que se ve de verdad en esa línea
	for _ = 1, 5 do
		local hit = workspace:Raycast(from, dir, any)
		if not hit or hit.Normal.Y > 0.7 and hit.Position.Y < feet then return false end
		if hit.Instance.Transparency < 0.6 then return not (own and hit.Instance:IsDescendantOf(own)) end
		local left = dir.Magnitude - hit.Distance - 0.05
		if left <= 0 then return false end
		from, dir = hit.Position + dir.Unit * 0.05, dir.Unit * left
	end
	return false
end
-- ¿Tiene la cámara su distancia? Studs que puede alejarse por detrás, hasta 20, sin que nada la acerque al jugador
-- (josemi, punto 18: el letrero de la zona la dejaba a 3). El zoom normal es 12,5. Con un cuerpo de 1 stud, no una línea.
local function behind(at: Vector3, look: Vector3): number
	local least = 20
	for _, height in { 1.5, 2.6 } do
		local focus = at + V(0, height, 0)
		local dir = -(look.Unit * math.cos(math.rad(19)) - V(0, math.sin(math.rad(19)), 0))
		for _, side in { 0, -1.2, 1.2 } do
			local from = focus + V(-look.Unit.Z, 0, look.Unit.X) * side
			local hit = workspace:Raycast(from, dir * 20, solid)
			if hit and hit.Instance.Transparency < 0.25 then least = math.min(least, hit.Distance) end
		end
	end
	return least
end
-- Parte de la pantalla tapada por algo que está entre la cámara y el jugador, y parte ocupada por paredes a menos de 12
-- studs de él (una fachada en un lado; josemi, punto 16). Tras un viaje la cámara queda entre 10 y 12,5 (FirstView).
local function cover(at: Vector3, look: Vector3): (number, number)
	local worst, wall = 0, 0
	feet = at.Y - 2
	for _, height in { 1.5, 2.6 } do -- avatar bajo y alto
		local focus = at + V(0, height, 0)
		for _, zoom in { 10, 12.5 } do
			local cf = CFrame.lookAt(focus, focus + look.Unit * math.cos(math.rad(19)) - V(0, math.sin(math.rad(19)), 0))
			local back = workspace:Raycast(focus, -cf.LookVector * zoom, solid)
			local reach = if back and back.Instance.Transparency < 0.25 then math.max(back.Distance - 0.2, 0.5) else zoom
			local eye, n, w = focus - cf.LookVector * reach, 0, 0
			for i = -6, 6 do
				for j = -4, 4 do
					local dir = (cf * CFrame.new(math.tan(math.rad(57)) * i / 6, math.tan(math.rad(35)) * j / 4, -1)).Position - focus
					if opaque(eye, dir.Unit * math.max(reach - 2, 3)) then n += 1 end
					if opaque(eye, dir.Unit * (reach + 12)) then w += 1 end
				end
			end
			worst, wall = math.max(worst, n / 117), math.max(wall, w / 117)
		end
	end
	return worst, wall
end
local out = {}
-- Los mostradores a los que se viaja (atributo Shop = Sell o Drills): el sitio de delante con la vista más limpia y la
-- cámara a su distancia, en el atributo «Llegada» (CFrame) del mostrador. Si el de siempre (6 studs por delante, de
-- frente) ya se ve bien, no se toca. floorY = suelo del puesto; bad = sitios que no valen (el pozo).
local function stand(stall: BasePart, floorY: number, bad: ((Vector3) -> boolean)?): string
	stall:SetAttribute("Llegada", nil)
	own = stall:FindFirstAncestorOfClass("Model")
	local p, front, pick, usual = stall.Position, V(stall.CFrame.LookVector.X, 0, stall.CFrame.LookVector.Z).Unit, nil, nil
	for turn = -90, 90, 15 do
		for _, far in { 5, 6, 7.5 } do
			local dir = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(front)
			local spot = p + dir * (far + stall.Size.X / 2 * math.abs(math.sin(math.rad(turn))) + stall.Size.Z / 2 * math.abs(math.cos(math.rad(turn))))
			local ground = workspace:Raycast(V(spot.X, floorY + 8, spot.Z), V(0, -20, 0), solid)
			if not ground or math.abs(ground.Position.Y - floorY) > 1.5 or bad and bad(spot) then continue end
			local at = V(spot.X, ground.Position.Y + 3, spot.Z)
			if #workspace:GetPartBoundsInBox(CFrame.new(at + V(0, 0.5, 0)), V(3.4, 5, 3.4), body) > 0 then continue end
			for _, g in { 0, 20, -20, 40, -40, 60, -60, 80, -80 } do
				local look = CFrame.Angles(0, math.rad(g), 0):VectorToWorldSpace(V(p.X, at.Y, p.Z) - at)
				local room = behind(at, look)
				local plain = turn == 0 and far == 6 and g == 0
				if room < 12.5 and not plain then continue end
				local share, wall = cover(at, look)
				local one = { score = share * 2 + wall * 0.8 + (20 - room) * 0.01 + math.abs(turn) * 0.001 + math.abs(g) * 0.002 + math.abs(far - 6) * 0.01, share = share, wall = wall, room = room, at = at, look = look, turn = turn, g = g }
				if plain then usual = one end
				if room >= 12.5 and (not pick or one.score < pick.score) then pick = one end
			end
		end
	end
	own = nil
	local fine = usual and usual.share <= 0.05 and usual.wall <= 0.2 and usual.room >= 12.5
	if pick and not fine then stall:SetAttribute("Llegada", CFrame.lookAt(pick.at, pick.at + pick.look)) end
	local function say(k) return string.format("tapa %d%% pared %d%% cámara a %.1f", k.share * 100, k.wall * 100, k.room) end
	return string.format("%s de %s (%d,%d), antes %s; %s", stall:GetAttribute("Shop"), stall.Parent.Name, p.X, p.Z, if usual then say(usual) else "sin sitio delante",
		if fine then "igual" elseif pick then string.format("ahora a %d grados, giro %d: ", pick.turn, pick.g) .. say(pick) else "SIN SITIO")
end
local stalls, done = {}, {}
for _, d in workspace.Map:GetDescendants() do
	if d:IsA("BasePart") and (d:GetAttribute("Shop") == "Sell" or d:GetAttribute("Shop") == "Drills") then table.insert(stalls, d) end
end
for id = 1, 12 do
	local field = Fields[id]
	local c, f = field.center, if field.entry == "W" then -1 else 1
	local parcel = workspace.Map[field.name]
	local rocks = parcel:FindFirstChild("Rocks")
	local fake = {}
	for x, z in string.gmatch(rocks and rocks:GetAttribute("Orilla") or "", "(-?[%d%.]+),(-?[%d%.]+)") do
		local p = Instance.new("Part")
		p.Anchored, p.Size, p.Position, p.Parent = true, V(9, 7, 9), V(tonumber(x) :: number, c.Y + 3.5, tonumber(z) :: number), rocks
		table.insert(fake, p)
	end
	local list = {}
	for u = 42, 65 do
		for v = -64, 64, 2 do
			if #fake > 0 and u < 54 and math.abs(v) < 56 then continue end -- con cueva, a 4 studs del borde del pozo (50) por lo menos
			local ground = workspace:Raycast(V(c.X + u * f, c.Y + 12, c.Z + v), V(0, -40, 0), solid)
			if not ground or math.abs(ground.Position.Y - c.Y) > 3 or (rocks and ground.Instance:IsDescendantOf(rocks)) then continue end
			local at = V(c.X + u * f, ground.Position.Y + 3, c.Z + v)
			local look = V(c.X, at.Y, c.Z) - at
			if #workspace:GetPartBoundsInBox(CFrame.new(at + V(0, 0.5, 0)), V(4, 5, 4), body) > 0 then continue end
			local best
			for _, g in { 0, 15, -15, 30, -30, 45, -45, 60, -60 } do -- de frente al centro si se puede; si no, girado
				local dir = CFrame.Angles(0, math.rad(g), 0):VectorToWorldSpace(look)
				local far = behind(at, dir)
				if far < 12.5 then continue end
				local share, wall = cover(at, dir)
				local score = share * 2 + wall * 0.8 + (20 - far) * 0.01 + math.abs(g) * 0.003 + math.abs(v) * 0.003 + math.abs(u - 55) * 0.004
				if share <= (if #fake == 0 then 0.12 else 0.08) and (not best or score < best.score) then
					best = { yaw = g, score = score, share = share, wall = wall, far = far, at = at, look = dir, u = u, v = v }
				end
			end
			if best then table.insert(list, best) end
		end
	end
	for _, stall in stalls do
		if math.abs(stall.Position.X - c.X) < 73 and math.abs(stall.Position.Z - c.Z) < 73 and math.abs(stall.Position.Y - c.Y) < 12 then
			done[stall] = true
			table.insert(out, id .. ": " .. stand(stall, c.Y, function(spot) return #fake > 0 and math.abs((spot.X - c.X) * f) < 54 and math.abs(spot.Z - c.Z) < 54 end))
			if id == 10 and (stall.Position - V(172, stall.Position.Y, -1640)).Magnitude < 3 then -- en Islas salen rocas ahí: medido por josemi en Play, 0 cruces de 72 (en el elegido, 21)
				stall:SetAttribute("Llegada", (stall:GetAttribute("Llegada") :: CFrame).Rotation + V(177.74, 45, -1646.89))
			end
		end
	end
	for _, p in fake do p:Destroy() end
	table.sort(list, function(a, b) return a.score < b.score end)
	local keep, text, say = {}, {}, {}
	for _, s in list do
		local far = #keep < 8
		for _, k in keep do
			if (k.at - s.at).Magnitude < 5 then far = false break end
		end
		if far then
			table.insert(keep, s)
			table.insert(text, string.format("%.1f,%.1f,%.1f,%d", s.at.X, s.at.Y, s.at.Z, s.yaw))
			table.insert(say, string.format("(%d,%d) giro %d: %d%% pared %d%% cam %.1f", s.u, s.v, s.yaw, math.floor(s.share * 100 + 0.5), math.floor(s.wall * 100 + 0.5), s.far))
		end
	end
	parcel:SetAttribute("Llegada", if keep[1] then CFrame.lookAt(keep[1].at, keep[1].at + keep[1].look) else nil)
	parcel:SetAttribute("Llegadas", if keep[1] then table.concat(text, ";") else nil)
	table.insert(out, string.format("%d: %d sitios: %s", id, #keep, table.concat(say, " ")))
end
for _, stall in stalls do -- los de fuera de las zonas: la plaza, el valle de las minas y los caminos
	if done[stall] then continue end
	local p, look = stall.Position, stall.CFrame.LookVector
	local ground = workspace:Raycast(p + V(look.X, 0, look.Z).Unit * 6 + V(0, 4, 0), V(0, -20, 0), solid)
	table.insert(out, "fuera: " .. (if ground then stand(stall, ground.Position.Y) else stall.Parent.Name .. " SIN SUELO"))
end
for _, d in hidden do d.CanQuery = false end
return table.concat(out, "\n")
