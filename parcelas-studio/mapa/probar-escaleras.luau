-- PRUEBA DE LAS ESCALERAS (josemi, 25-12: andando de lado por la boca de la escalera se bajaba hasta el fondo con la
-- capa entera). Recorre con el cuerpo de un avatar, de stud en stud, todo lo que se puede pisar desde la orilla: andando,
-- saltando 7,4 studs y moviéndose en el aire. Con la mina abierta hasta la capa N no se puede pisar nada más hondo.
-- En Edit. No deja nada cambiado. CUEVAS y CAPAS dicen qué se mira.
local CUEVAS = nil --[[CUEVAS]]
local CAPAS = nil --[[CAPAS]]
local VUELTA = false --[[VUELTA]] -- true: desde el pozo de la capa N, solo andando, ¿se llega a la orilla?
local ENTERA = false --[[ENTERA]] -- true: la cueva entera (pozo, orilla y rincón de la cascada), no solo la escalera
local U0, U1, V0, V1 = -24, 24, -73, -44
if ENTERA then U0, U1, V0, V1 = -96, 70, -73, 73 elseif VUELTA then U0, U1, V0, V1 = -49, 49, -73, -20 end
local V, C = Vector3.new, CFrame.new
local BOX = V(1.2, 3.2, 1.2) -- más estrecho que cualquier avatar: si esto no pasa, nadie pasa
local LIFTS = { 2.2, 7.4 }
local fresh = game.ReplicatedStorage.Shared.Config.Fields:Clone()
fresh.Parent = game.ReplicatedStorage.Shared.Config
local Fields = require(fresh)
fresh:Destroy()
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local out, malas, clock = {}, 0, os.clock()

local function recorre(cave, id, nivel)
	local field = Fields[id]
	local f, c = if field.entry == "E" then 1 else -1, field.center
	local top, paso = cave:GetAttribute("Suelo1"), cave:GetAttribute("Paso")
	local undo = {}
	local function set(p, collide, query)
		table.insert(undo, { p, p.CanCollide, p.CanQuery })
		p.CanCollide, p.CanQuery = collide, query
	end
	for _, d in cave:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then
			local g = d.Parent
			local hidden = g.Name == "Derrumbe" and g:GetAttribute("Nivel") <= nivel
			local a = d
			while a and a ~= cave do
				if a.Name == "Suelo" and a:IsA("Model") and a.Parent:GetAttribute("Capa") then hidden = a.Parent:GetAttribute("Capa") < nivel end
				a = a.Parent
			end
			if hidden then set(d, false, false) elseif not d.CanQuery then set(d, true, true) end
		end
	end
	local function world(u, y, v) return V(c.X + u * f, y, c.Z + v) end
	local seen, queue, head, states = {}, {}, 1, 0
	local floorY = top - paso * (nivel - 1)
	local lowest, bad = math.huge, nil
	local function push(u, v, y, air, from)
		local key = u * 100000 + v * 1000 + math.floor(y * 2 + 0.5) + (if air then 0.5 else 0)
		if seen[key] then return end
		seen[key] = true
		states += 1
		local s = { u = u, v = v, y = y, air = air, from = from }
		table.insert(queue, s)
		if y - 1.6 < lowest then lowest = y - 1.6 end
		if not bad and y - 1.6 < floorY - 2.6 then bad = s end
	end
	local function fall(u, v, y, from) -- cae desde ahí; en el aire también se mueve
		local hit = workspace:Blockcast(C(world(u, y, v)), BOX, V(0, -100, 0), params)
		local ground = if hit then y - hit.Distance else y - 100
		local at = y - 3
		while at > ground + 1 do push(u, v, at, true, from) at -= 3 end
		if hit then push(u, v, ground, false, from) else push(u, v, ground + 1, true, from) end
	end
	local home = false
	if VUELTA then fall(0, -40, floorY + 4, nil) else fall(20, -60, top + 4, nil) end
	while queue[head] and not bad and states < 600000 do
		local s = queue[head]
		head += 1
		if head % 1500 == 0 then task.wait() end
		if VUELTA and not s.air and s.y - 1.6 > top - 0.6 and s.v < -52 then home = true break end
		for _, lift in if s.air then { 0 } elseif VUELTA then { 2.2 } else LIFTS do
			local y = s.y
			if lift > 0 then
				local roof = workspace:Blockcast(C(world(s.u, y, s.v)), BOX, V(0, lift, 0), params)
				y += if roof then math.max(roof.Distance - 0.05, 0) else lift
			end
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local u, v = s.u + d[1], s.v + d[2]
				if u >= U0 and u <= U1 and v >= V0 and v <= V1 and not workspace:Blockcast(C(world(s.u, y, s.v)), BOX, V(d[1] * f, 0, d[2]), params) then
					fall(u, v, y, s)
				end
			end
		end
	end
	for i = #undo, 1, -1 do local e = undo[i] e[1].CanCollide, e[1].CanQuery = e[2], e[3] end
	local text = string.format("cueva %d, capa %d: %s, %d sitios, lo más hondo %.1f bajo la capa", id, nivel, if bad then "SE BAJA" else "cerrada", states, floorY - lowest)
	if bad then
		malas += 1
		local way, s = {}, bad
		while s and #way < 60 do table.insert(way, 1, string.format("(%d,%d,%.0f)", s.u, s.v, s.y - 1.6 - top)) s = s.from end
		text ..= " por " .. table.concat(way, " ", math.max(#way - 14, 1))
	end
	if VUELTA then
		if not home then malas += 1 end
		text = string.format("cueva %d, capa %d: %s, %d sitios", id, nivel, if home then "se vuelve andando" else "NO SE VUELVE", states)
	end
	table.insert(out, text)
end

for id = 1, 12 do
	local cave = workspace.Map.Cuevas:FindFirstChild("Cueva_" .. id)
	if cave and (not CUEVAS or table.find(CUEVAS, id)) then
		for nivel = if VUELTA then 2 else 1, if VUELTA then 6 else 5 do
			if not CAPAS or table.find(CAPAS, nivel) then recorre(cave, id, nivel) end
		end
	end
end
return string.format("%d malas de %d, %.1f s\n", malas, #out, os.clock() - clock) .. table.concat(out, "\n")
