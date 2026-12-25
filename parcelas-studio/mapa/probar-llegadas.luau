-- PRUEBA DE LAS LLEGADAS: ¿qué parte de la pantalla tapa algo que está entre la cámara y el jugador? Usa el TravelService
-- de verdad con el mapa de verdad: aparición (z 84 a 88), las 12 zonas, la mina privada y los mostradores. Dos zooms y
-- dos alturas de avatar. Buena = menos del 12 %, en el suelo de la orilla y sin pisar rocas. En cada zona se ponen las
-- rocas de la orilla (cajas de 9 x 7 x 9, como las grandes) y se repite con gente en el primer sitio, en los dos
-- primeros... hasta ocuparlos todos. En Edit; no deja nada cambiado.
local V = Vector3.new
local SS = game:GetService("ServerScriptService")
local function fresh(m: Instance) local k = m:Clone() k.Parent = m.Parent local r = require(k) k:Destroy() return r end
local Fields = fresh(game.ReplicatedStorage.Shared.Config.Fields)
local Travel = fresh(SS.Server.Services.TravelService)
local MapService = fresh(SS.Server.Services.MapService)
local hidden = {}
for _, d in workspace.Map:GetDescendants() do
	if d:IsA("BasePart") and not d.CanQuery then d.CanQuery = true table.insert(hidden, d) end
end
local any, solid, body = RaycastParams.new(), RaycastParams.new(), OverlapParams.new()
solid.RespectCanCollide, body.RespectCanCollide = true, true
local feet = 0 -- el suelo que se pisa no tapa: es lo que hay que ver
local function opaque(from: Vector3, dir: Vector3): Instance?
	for _ = 1, 5 do
		local hit = workspace:Raycast(from, dir, any)
		if not hit then return nil end
		if hit.Normal.Y > 0.7 and hit.Position.Y < feet then return nil end
		if hit.Instance.Transparency < 0.6 and hit.Instance.Name ~= "Torso" then return hit.Instance end -- la gente no cuenta
		local left = dir.Magnitude - hit.Distance - 0.05
		if left <= 0 then return nil end
		from, dir = hit.Position + dir.Unit * 0.05, dir.Unit * left
	end
	return nil
end
local out, bad = {}, 0
local own: Instance? = nil -- el puesto al que se va: verlo de cerca no es una pared
local function check(name: string, cf: CFrame?)
	if not cf then table.insert(out, name .. ": SIN SITIO") bad += 1 return end
	local worst, what, near, side = 0, "nada", 20, 0
	feet = cf.Position.Y - 2
	for _, height in { 1.5, 2.6 } do
		local focus = cf.Position + V(0, height, 0)
		for _, zoom in if string.find(name, "aparición") then { 12.5, 20 } else { 10, 12.5 } do -- al aparecer, 20; tras un viaje, 12,5 como mucho (FirstView)
			local look = V(cf.LookVector.X, 0, cf.LookVector.Z).Unit
			local eyeCf = CFrame.lookAt(focus, focus + look * math.cos(math.rad(19)) - V(0, math.sin(math.rad(19)), 0))
			local back = workspace:Raycast(focus, -eyeCf.LookVector * zoom, solid)
			local reach = if back and back.Instance.Transparency < 0.25 then math.max(back.Distance - 0.2, 0.5) else zoom
			if zoom == 12.5 then near = math.min(near, reach) end -- la cámara, a su distancia normal
			local eye, n, w, count = focus - eyeCf.LookVector * reach, 0, 0, {}
			for i = -6, 6 do
				for j = -4, 4 do
					local dir = (eyeCf * CFrame.new(math.tan(math.rad(57)) * i / 6, math.tan(math.rad(35)) * j / 4, -1)).Position - focus
					local hit = opaque(eye, dir.Unit * math.max(reach - 2, 3))
					if hit then n += 1 count[hit] = (count[hit] or 0) + 1 end
					local wall = opaque(eye, dir.Unit * (reach + 12))
					if wall and not (own and wall:IsDescendantOf(own)) then w += 1 end
				end
			end
			side = math.max(side, w / 117)
			if n / 117 > worst then
				worst = n / 117
				local top = 0
				for p, k in count do if k > top then top, what = k, p.Parent.Name .. "/" .. p.Name end end
			end
		end
	end
	local fault = if near < 12.3 then string.format("CÁMARA A %.1f", near) elseif worst > 0.12 then "TAPA" elseif side > 0.35 then "PARED" else nil
	if fault then bad += 1 end
	table.insert(out, string.format("%s: %s %d %% pared %d %% cámara %.1f %s", name, fault or "bien", math.floor(worst * 100 + 0.5), math.floor(side * 100 + 0.5), near, if worst > 0.02 then "(" .. what .. ")" else ""))
end
local models = {}
for id = 1, 12 do models[id] = workspace.Map[Fields[id].name] end
local isFree, groundAt = Travel.makeTests(nil, models)
for z = 84, 88, 2 do check("aparición z" .. z, CFrame.lookAt(V(-0.44, 5.9, z), V(-0.44, 5.9, 0))) end
for id = 1, 12 do
	local field, rocks, extra = Fields[id], models[id].Rocks, {}
	for x, z in string.gmatch(rocks:GetAttribute("Orilla") or "", "(-?[%d%.]+),(-?[%d%.]+)") do
		local p = Instance.new("Part")
		p.Anchored, p.Size, p.Position, p.Parent = true, V(9, 7, 9), V(tonumber(x) :: number, field.center.Y + 3.5, tonumber(z) :: number), rocks
		table.insert(extra, p)
	end
	local spots = MapService.arrivalSpots(id)
	check(id .. " rescate", MapService.parcelArrival(id))
	for people = 0, #spots do
		if people > 0 then
			local who = Instance.new("Model")
			Instance.new("Humanoid", who)
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.Size, p.Position, p.Parent = "Torso", true, V(2, 5, 1), spots[people].Position, who
			who.Parent = workspace
			table.insert(extra, who)
		end
		local goal = Travel.zoneArrival(field, isFree, groundAt, spots)
		local name = string.format("%d %s, %d delante", id, field.name, people)
		if goal and math.abs(goal.Position.Y - field.center.Y - 3) > 1.2 then
			bad += 1
			table.insert(out, name .. ": TAPA, a otra altura " .. tostring(goal.Position))
		end
		if people == 0 or people == #spots then check(name, goal) end -- los que están delante también tapan: son personas
	end
	for _, p in extra do p:Destroy() end
end
for _, stall in workspace.Map:GetDescendants() do -- los mostradores de verdad a los que lleva VENDER o TALADROS (atributo Shop)
	if stall:IsA("BasePart") and (stall:GetAttribute("Shop") == "Sell" or stall:GetAttribute("Shop") == "Drills") then
		own = stall:FindFirstAncestorOfClass("Model")
		check(string.format("%s de %s (%d,%d)", stall:GetAttribute("Shop"), stall.Parent.Name, stall.Position.X, stall.Position.Z), Travel.standNear(stall, isFree, groundAt))
		own = nil
	end
end
for _, name in { "Vender", "TiendaTaladros", "Drills" } do
	for _, d in workspace.Map.Plaza:GetDescendants() do if d.Name == name and d:IsA("BasePart") then check("plaza " .. name, Travel.standNear(d, isFree, groundAt)) break end end
end
for _, d in hidden do d.CanQuery = false end
return bad .. " malas de " .. #out .. "\n" .. table.concat(out, "\n")
