-- PRUEBA DE LAS PUERTAS. Con la barrera cerrada, el cuerpo de un avatar que viene del camino, andando y saltando 7,4
-- studs, no puede acabar dentro. Con la barrera abierta se entra en línea recta por el centro y por los dos lados del
-- paso, sin saltar. En Edit; no deja nada cambiado.
local CUALES = nil
local V, C = Vector3.new, CFrame.new
local BOX = V(1.2, 3.2, 1.2)
local U0, U1, W = 57, 112, 40
local fresh = game.ReplicatedStorage.Shared.Config.Fields:Clone()
fresh.Parent = game.ReplicatedStorage.Shared.Config
local Fields = require(fresh)
fresh:Destroy()
local out, bad, t0 = {}, 0, os.clock()
-- Lo que choca pero no se ve en las consultas (barreras, límites, topes) también cuenta mientras dura la prueba.
local hidden = {}
for _, d in workspace.Map:GetDescendants() do
	if d:IsA("BasePart") and d.CanCollide and not d.CanQuery then
		d.CanQuery = true
		table.insert(hidden, d)
	end
end
for id = 2, 12 do
	if CUALES and not table.find(CUALES, id) then continue end
	local field = Fields[id]
	local c, f = field.center, if field.entry == "W" then -1 else 1
	local barrier = workspace.Map[field.name]:FindFirstChild("Barrier", true)
	local inside = (barrier.Position.X - c.X) * f - 3.2
	local function world(u, y, v) return V(c.X + u * f, c.Y + y, c.Z + v) end
	local closed, open = RaycastParams.new(), RaycastParams.new()
	closed.RespectCanCollide, open.RespectCanCollide = true, true
	open.FilterDescendantsInstances = { barrier }
	-- Cerrada: todo lo que se puede pisar o cruzar desde el camino.
	local seen, queue, head, way = {}, {}, 1, nil
	local function push(u, v, y, air, from)
		local key = math.floor(u) * 100000 + math.floor(v) * 1000 + math.floor(y * 2 + 0.5) + (if air then 0.5 else 0)
		if seen[key] then return end
		seen[key] = true
		local s = { u = u, v = v, y = y, air = air, from = from }
		table.insert(queue, s)
		if u <= inside and y > -3 and not way then way = s end -- más abajo se cae por fuera del mapa, no se entra
	end
	local function fall(u, v, y, from)
		local hit = workspace:Blockcast(C(world(u, y, v)), BOX, V(0, -60, 0), closed)
		if not hit then return end
		local ground = y - hit.Distance
		local at = y - 3
		while at > ground + 1 do push(u, v, at, true, from) at -= 3 end
		push(u, v, ground, false, from)
	end
	fall(100.37, 0.3, 14, nil) -- fuera de la cuadrícula: un cuerpo que ya toca una pared fina la atraviesa en estas consultas
	while queue[head] and not way and #queue < 400000 do
		local s = queue[head]
		head += 1
		if head % 2000 == 0 then task.wait() end
		for _, lift in if s.air then { 0 } else { 2.2, 7.4 } do
			local y = s.y
			if lift > 0 then
				local roof = workspace:Blockcast(C(world(s.u, y, s.v)), BOX, V(0, lift, 0), closed)
				y += if roof then math.max(roof.Distance - 0.05, 0) else lift
			end
			for _, d in { { -1, 0 }, { 1, 0 }, { 0, 1 }, { 0, -1 } } do
				local u, v = s.u + d[1], s.v + d[2]
				if u >= U0 and u <= U1 and math.abs(v) <= W and not workspace:Blockcast(C(world(s.u, y, s.v)), BOX, V(d[1] * f, 0, d[2]), closed) then
					fall(u, v, y, s)
				end
			end
		end
	end
	local text = id .. ": cerrada " .. (if way then "SE ENTRA" else "no se entra") .. " (" .. #queue .. " sitios)"
	if way then
		bad += 1
		local list, s = {}, way
		while s and #list < 400 do table.insert(list, 1, string.format("(%.0f,%.0f,%.0f)", s.u, s.v, s.y)) s = s.from end
		text ..= " por " .. table.concat(list, " ", math.max(#list - 16, 1))
	end
	-- Abierta: recto por tres líneas, con el cuerpo entero.
	local free = {}
	for _, v in { -8, 0, 8 } do
		local u, y, stop = 96, nil, nil
		local first = workspace:Raycast(world(u, 14, v), V(0, -40, 0), open)
		y = if first then first.Position.Y - c.Y else 0
		while u > 58 do
			local hit = workspace:Blockcast(C(world(u, y + 4.4, v)), V(2, 4, 2), V(-f, 0, 0), open)
			if hit then stop = u .. " (" .. hit.Instance.Parent.Name .. "/" .. hit.Instance.Name .. ")" break end
			u -= 1
			local floor = workspace:Raycast(world(u, y + 4, v), V(0, -30, 0), open)
			if not floor then stop = u break end
			y = floor.Position.Y - c.Y
		end
		table.insert(free, if stop then v .. " SE PARA en " .. stop else v .. " libre")
		if stop then bad += 1 end
	end
	table.insert(out, text .. " | abierta " .. table.concat(free, ", "))
end
for _, d in hidden do d.CanQuery = false end
return string.format("%d malas, %.1f s\n", bad, os.clock() - t0) .. table.concat(out, "\n")
