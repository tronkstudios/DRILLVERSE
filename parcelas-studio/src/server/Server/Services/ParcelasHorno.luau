-- ParcelasHorno: deja el mapa guardado listo para el modo parcelas (Config/Parcelas.ON = true).
-- Se corre UNA vez en Studio, en modo edición y sobre una copia aislada del place:
--   print(table.concat(require(game.ServerScriptService.Server.Services.ParcelasHorno).run(), "\n"))
-- Se puede repetir sin miedo: lo que ya está hecho no se rehace (atributo Parcelas del Map).
--
-- Qué hace (todo con piezas que ya había en el mapa; no se dibuja nada nuevo salvo el texto):
--   1. Recupera las parcelas 1 a 4, que el Bosque había «jubilado» (BosqueBuilder.retireOldField):
--      les vuelve a poner FieldId, quita el portal al Bosque con su cartel y les planta rocas nuevas.
--   2. En las 12 parcelas: fuera los NPC de encargos y la carretilla; el tablón de ENCARGOS pasa a
--      decir qué piedras hay en esa parcela; la placa de la puerta dice solo la potencia que hace falta.
--   3. Dos puestos de VENDER en cada parcela (MineStalls), si no los tenía.
--   4. Las máquinas de cápsulas (gachapón) en el campamento, al pie del gran abeto.
-- No toca los mapas de región del Bosque (Mapa1..4): con el modo parcelas nadie viaja allí, y así
-- se puede volver atrás (Parcelas.ON = false) sin hornear otra vez.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Parcelas = require(Shared.Config.Parcelas)
local Gacha = require(Shared.Config.Gacha)
local Regiones = require(Shared.Config.Regiones)
local Models = require(Shared.Models)

local C, V, RGB = CFrame.new, Vector3.new, Color3.fromRGB

local ParcelasHorno = {}
ParcelasHorno.VERSION = 1
ParcelasHorno.HALF = 70 -- media anchura de una parcela (MapBuilder.HALF)
ParcelasHorno.ROCKS = 20 -- rocas por parcela recuperada, como MapBuilder.placeRocks
ParcelasHorno.ROCK_GAP = 15 -- distancia mínima entre rocas
ParcelasHorno.REACH = 48 -- hasta dónde se reparten las rocas desde el centro
-- Franja del fondo donde se ponen los robots (MinerService.zoneSpot): sin rocas.
ParcelasHorno.ROBOTS_X = -38 -- x local (hacia la puerta es +x) a partir de la cual empiezan los robots
ParcelasHorno.ROBOTS_Z = 28
ParcelasHorno.TITULO = "AQUÍ PICAS"
ParcelasHorno.PIE = "¡Véndelo en el puesto verde!"

-- Sistema local de la parcela: +X mira a la puerta.
local function frame(field)
	local f = if field.entry == "E" then 1 else -1
	return function(x, y, z)
		return field.center + V(x * f, y, z)
	end, f
end

-- Piezas del portal al Bosque tal como las pone BosqueBuilder.retireOldField (Models.portal y el
-- cartel «sign» de encima): { posición respecto al suelo del portal, tamaño }. Se quitan solo las
-- que coinciden en sitio y tamaño: el portal está en el hueco de la puerta, junto a la barrera.
local function portalPieces(pad: BasePart): { { any } }
	local w, h = pad.Size.X, pad.Size.Y
	local list = {
		{ V(0, h / 2, 0), pad.Size },
		{ V(0, h + 1, 0), V(w + 6, 2, 3) },
		{ V(0, 0.2, 0), V(w + 5, 0.6, 5) },
		{ V(0, 14.6, -0.8), V(20, 3, 0.6) }, -- cartel
		{ V(0, 14.6, -0.55), V(20.6, 3.6, 0.4) }, -- su trasera
	}
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			table.insert(list, { V(s * (w / 2 + 1), h / 3 * (i + 0.5), 0), V(2, h / 3, 2.4) })
		end
	end
	return list
end

local function removePortal(model: Instance, pad: BasePart): number
	local base = pad.CFrame * C(0, -pad.Size.Y / 2, 0)
	local pieces = portalPieces(pad)
	local removed = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Parent then
			local p = base:PointToObjectSpace(d.Position)
			for _, piece in pieces do
				if (p - piece[1]).Magnitude < 0.1 and (d.Size - piece[2]).Magnitude < 0.1 then
					d:Destroy()
					removed += 1
					break
				end
			end
		end
	end
	return removed
end

-- ¿Hay algo (que se vea) encima de spot, a menos de margin studs? Tiene en cuenta el giro de la pieza.
local function blocked(folder: Instance, spot: Vector3, margin: number, skip: (BasePart) -> boolean): boolean
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and not skip(d) and d.Position.Y + d.Size.Y / 2 > spot.Y + 0.6 then
			local p = d.CFrame:PointToObjectSpace(spot)
			-- La distancia de verdad cuenta también: en una pieza tumbada, sus ejes X y Z no son el suelo.
			local near = (V(d.Position.X, 0, d.Position.Z) - V(spot.X, 0, spot.Z)).Magnitude < d.Size.Magnitude / 2 + margin * 1.5
			if near and math.abs(p.X) < d.Size.X / 2 + margin and math.abs(p.Z) < d.Size.Z / 2 + margin and d.Position.Y - d.Size.Y / 2 < spot.Y + 10 then
				return true
			end
		end
	end
	return false
end

local function nearestField(at: Vector3): number
	local best, distance = 1, math.huge
	for id, field in Fields do
		local d = (field.center - at).Magnitude
		if d < distance then
			best, distance = id, d
		end
	end
	return best
end

-- Parcelas del mapa (las cuadradas; no las del Bosque): [id] = modelo, recuperando las jubiladas.
local function parcels(map: Instance, report: { string }): { [number]: Model }
	local found = {}
	for _, child in map:GetChildren() do
		if child:IsA("Model") then
			local id = child:GetAttribute("FieldId")
			if not id and child:GetAttribute("Retirada") then
				for _, d in child:GetDescendants() do
					if d:IsA("BasePart") and CollectionService:HasTag(d, "PasoPradera") then
						-- Los mapas horneados antes del 19-12 por la tarde no llevan «Zona» en el portal: vale
						-- la parcela cuyo centro queda más cerca.
						id = d:GetAttribute("Zona") or nearestField(d.Position)
					end
				end
			end
			if type(id) == "number" and Fields[id] then
				found[id] = child
			end
		end
	end
	for id, model in found do
		if model:GetAttribute("Retirada") then
			local pads = {}
			for _, pad in model:GetDescendants() do
				if pad:IsA("BasePart") and CollectionService:HasTag(pad, "PasoPradera") then
					table.insert(pads, pad)
				end
			end
			for _, pad in pads do
				local n = removePortal(model, pad)
				table.insert(report, string.format("%s: fuera el paso al Bosque (%d piezas)", Fields[id].name, n))
			end
			model:SetAttribute("Retirada", nil)
			model:SetAttribute("FieldId", id)
		end
	end
	return found
end

-- ¿Se puede poner una roca aquí? Suelo casi llano y nada encima (decorado, puestos u otras rocas).
local function rockSpot(model: Instance, at: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	local function ground(x, z)
		local hit = Workspace:Raycast(V(x, at.Y + 30, z), V(0, -60, 0), params)
		return hit and hit.Position.Y
	end
	local y = ground(at.X, at.Z)
	if not y then
		return nil
	end
	for _, o in { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do
		local y2 = ground(at.X + o[1], at.Z + o[2])
		if not y2 or math.abs(y2 - y) > 1.5 then
			return nil
		end
	end
	local spot = V(at.X, y, at.Z)
	if blocked(model, spot, 4, function(d)
		return d.Name == "Tile"
	end) then
		return nil
	end
	return spot
end

-- Rocas nuevas en una parcela que no tiene (las jubiladas). Como MapBuilder.placeRocks, pero
-- dejando libre el paso de la puerta y la franja del fondo de los robots.
local function plantRocks(model: Instance, field, mapService, rng: Random): number
	local rocks = model:FindFirstChild("Rocks")
	if rocks and #rocks:GetChildren() > 0 then
		return 0
	end
	if not rocks then
		rocks = Instance.new("Folder")
		rocks.Name = "Rocks"
		rocks.Parent = model
	end
	local P = frame(field)
	local spots = {}
	local reach = ParcelasHorno.REACH
	for _ = 1, ParcelasHorno.ROCKS do
		for _ = 1, 200 do
			local x, z = rng:NextInteger(-reach, reach), rng:NextInteger(-reach, reach)
			local free = (math.abs(z) > 9 or x < 20) -- paso libre desde la puerta
				and not (x < ParcelasHorno.ROBOTS_X and math.abs(z) < ParcelasHorno.ROBOTS_Z) -- robots
			local at = free and P(x, 0, z)
			for _, other in spots do
				free = free and (V(other.X, 0, other.Z) - V(at.X, 0, at.Z)).Magnitude >= ParcelasHorno.ROCK_GAP
			end
			local spot = free and rockSpot(model, at)
			if spot then
				table.insert(spots, spot)
				local _, place = mapService.spawnRock(field, spot, rocks)
				place()
				break
			end
		end
	end
	return #spots
end

-- Montoncitos de mineral que pican los robots, uno delante de cada sitio de la primera fila
-- (Parcelas.robotSpots). Son adorno: no se pican ni estorban al andar.
local function robotPiles(model: Instance, field): number
	local old = model:FindFirstChild("MontonRobots")
	if old then
		old:Destroy()
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local function height(x, z)
		local hit = Workspace:Raycast(V(x, field.center.Y + 40, z), V(0, -120, 0), params)
		return hit and hit.Position.Y
	end
	local pile = Instance.new("Model")
	pile.Name = "MontonRobots"
	local back = if field.entry == "W" then 1 else -1
	local made = 0
	for i, at in Parcelas.robotSpots(field, height) do
		local x = at.X + back * 4
		local y = height(x, at.Z)
		if math.abs(at.X - field.center.X) < 50 then
			break -- solo la primera fila
		elseif not y or math.abs(y - at.Y) > 1.2 then
			continue
		end
		for n, b in { { 0, 0.9, 0, 1.8, 1 }, { 0.5, 0.6, 1.5, 1.2, 2 }, { -0.4, 0.5, -1.4, 1, 3 }, { 0.3, 2.1, 0.2, 0.9, 2 } } do
			Models.box(pile, b[4], b[4], b[4], C(x + b[1] * back, y + b[2], at.Z + b[3]) * CFrame.Angles(0, math.rad(i * 37 + n * 25), 0), field.rocks[b[5]].color, { CastShadow = false })
		end
		made += 1
	end
	pile.Parent = model
	return made
end

-- El tablón de ENCARGOS ahora dice qué piedras salen en la parcela.
local function rewriteBoard(model: Instance, field): boolean
	local done = false
	for _, d in model:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == "ENCARGOS" then
			d.Text = ParcelasHorno.TITULO
		elseif d:IsA("BasePart") and (d.Name == "Board" or d:GetAttribute("Missions")) then
			d:SetAttribute("Missions", nil)
			CollectionService:RemoveTag(d, "MissionBoard")
			local old = d:FindFirstChild("List")
			if old then
				old:Destroy()
			end
			local gui = Instance.new("SurfaceGui")
			gui.Name = "List"
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.LightInfluence = 0
			local rows = {}
			for _, rock in field.rocks do
				table.insert(rows, { rock.id, rock.color })
			end
			table.insert(rows, { ParcelasHorno.PIE, RGB(120, 230, 140) })
			for i, row in rows do
				local l = Instance.new("TextLabel")
				l.Name = "R" .. i
				l.BackgroundTransparency = 1
				l.Size = UDim2.new(1, -40, 1 / #rows, -8)
				l.Position = UDim2.new(0, 20, (i - 1) / #rows, 6)
				l.Font = Enum.Font.FredokaOne
				l.TextScaled = true
				l.TextXAlignment = if i == #rows then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
				l.Text = if i == #rows then row[1] else "• " .. row[1]
				-- El carbón es casi negro: en la pizarra oscura se pinta claro para que se lea.
				local h, s, v = row[2]:ToHSV()
				l.TextColor3 = Color3.fromHSV(h, math.min(s, 0.7), math.max(v, 0.85))
				l.TextStrokeTransparency = 0.4
				l.Parent = gui
			end
			gui.Parent = d
			done = true
		end
	end
	return done
end

-- Fuera de la parcela lo que ya no pinta: el NPC de encargos (y su misión) y la carretilla.
local function tidy(model: Instance): number
	local removed = 0
	for _, d in model:GetDescendants() do
		if d.Parent and d:IsA("Model") and (string.sub(d.Name, 1, 4) == "Npc_" or d.Name == "Aparcamiento") then
			d:Destroy()
			removed += 1
		end
	end
	return removed
end

-- La placa colgada en la puerta: solo la potencia.
local function rewriteGate(model: Instance, field): boolean
	local done = false
	for _, d in model:GetDescendants() do
		if d:IsA("Model") and d.Name == "PlacaRequisito" then
			local sign = d:FindFirstChild("Sign")
			if sign then
				Models.rewrite(sign, Regiones.cartel(field.id))
				done = true
			end
		end
	end
	return done
end

local function hasStalls(model: Instance, name: string): boolean
	for _, d in model:GetDescendants() do
		if d:IsA("Model") and d.Name == name then
			return true
		end
	end
	return false
end

-- Máquinas de cápsulas en el campamento: fila de 3 al pie del gran abeto, de cara a la aparición (es
-- lo primero que se ve al llegar). Detrás del abeto, entre los robots y la Caja Fuerte, no cabían y
-- no se veían. Los dos faroles del abeto se abren un poco para que no tapen las pantallas.
local function gacha(map: Instance, report: { string })
	local bosque = map:FindFirstChild("Bosque")
	local camp = map:FindFirstChild("Plaza") or bosque and bosque:FindFirstChild("Campamento")
	if not camp then
		table.insert(report, "AVISO: no hay Map.Bosque.Campamento; el gachapón no se ha puesto")
		return
	end
	local GachaMachines = require(script.Parent.GachaMachines)
	if camp:FindFirstChild("Gacha_1") then
		-- Solo se migran las máquinas de la versión anterior que tienen cuerpo.
		for _, capsule in Gacha.CAPSULES do
			local old=camp:FindFirstChild("Gacha_" .. capsule.id)
			if old and old:FindFirstChild("Body") and not old:HasTag("GeodaMecanica") then
				GachaMachines.refresh()
				break
			end
		end
		return
	end
	local Bosque = require(script.Parent.BosqueBuilder)
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local function ground(x, z, y)
		local hit = Workspace:Raycast(V(x, y + 40, z), V(0, -80, 0), params)
		return hit and hit.Position.Y
	end
	local function free(at: Vector3): boolean
		return not blocked(camp, at, 4.5, function()
			return false
		end)
	end
	for _, lamp in camp:GetChildren() do
		if lamp:IsA("Model") and lamp.Name == "Farola" then
			local box = lamp:GetBoundingBox().Position - Bosque.plaza(0, 0)
			if math.abs(box.Z - 42) < 3 and math.abs(box.X) < 14 then
				lamp:PivotTo(lamp:GetPivot() + V(math.sign(box.X) * 5, 0, 0))
			end
		end
	end
	for _, z in { 36, 34, 38 } do
		local spots = {}
		for i = 1, #Gacha.CAPSULES do
			local at = Bosque.plaza((i - 2) * 9, z)
			local y = ground(at.X, at.Z, at.Y)
			if not y or math.abs(y - at.Y) > 3 or not free(V(at.X, y, at.Z)) then
				spots = nil
				break
			end
			spots[i] = V(at.X, y, at.Z)
		end
		if spots then
			local look = Bosque.SPAWN
			for i, at in spots do
				-- El frente de la máquina es -Z: mira hacia la aparición.
				GachaMachines.build(camp, CFrame.lookAt(at, V(at.X, at.Y, look.Z)), i)
			end
			table.insert(report, string.format("gachapón: %d máquinas en el campamento (fila z=%d)", #spots, z))
			return
		end
	end
	table.insert(report, "AVISO: no he encontrado hueco para el gachapón en el campamento; ponlo a mano")
end

-- La plaza (josemi, 20-12): se empieza y se mejora en la plaza de siempre, la que está pegada a las
-- parcelas, no en un campamento aparte. Trae las tiendas, la Caja Fuerte, el gachapón, a Bujía y la
-- aparición del campamento a su sitio de la plaza antigua (BosqueBuilder.plaza: mismas coordenadas),
-- quita las entradas a otros mapas y la puerta al mundo abierto, y pone caminos y el letrero PARCELAS.
-- Los mapas de región del Bosque se borran de esta copia (nadie viaja allí); el mundo PvE se queda, con
-- su puerta en la plaza.
local PATH, PATH2 = RGB(176, 140, 98), RGB(164, 128, 88)
local function path(parent: Instance, points: { Vector3 }, layer: number)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local n = math.max(1, math.round((b - a).Magnitude / 4))
		local step = (b - a).Magnitude / n
		for k = 1, n do
			local at = a:Lerp(b, (k - 0.5) / n)
			local y = 0.1 + layer * 0.03 + i * 0.01 -- cada tramo un pelo más alto: sin caras que parpadeen
			Models.box(parent, 7, 0.2, step + 0.02, CFrame.lookAt(V(at.X, 2 + y, at.Z), V(b.X, 2 + y, b.Z)), if k % 2 == 0 then PATH else PATH2, { CanCollide = false, CastShadow = false })
		end
	end
end

local function plaza(map: Instance, report: { string })
	local bosque = map:FindFirstChild("Bosque")
	local camp = bosque and bosque:FindFirstChild("Campamento")
	if map:FindFirstChild("Plaza") or not camp then
		return
	end
	local origin = bosque:GetAttribute("Origin") or V(2000, 4, -100)
	local delta = V(0, 2, 14) - origin -- el centro del campamento era origin + (0, 0, -14)
	local gone = 0
	for _, child in camp:GetChildren() do
		if child.Name == "Entrada" then
			child:Destroy()
			gone += 1
		end
	end
	for _, d in camp:GetDescendants() do
		for name, value in d:GetAttributes() do -- sitios guardados (Pivot de las hojas...)
			if typeof(value) == "Vector3" and value.X > 1000 then
				d:SetAttribute(name, value + delta)
			elseif typeof(value) == "CFrame" and value.X > 1000 then
				d:SetAttribute(name, value + delta)
			end
		end
	end
	for _, child in camp:GetChildren() do
		if child:IsA("PVInstance") then
			local move = delta
			local z = (if child:IsA("Model") then child:GetBoundingBox().Position else child.Position).Z + delta.Z
			if z > 98 then
				move += V(0, 0, -34) -- Bujía, Chispa y la aparición: más cerca, que aquí la plaza es más corta
			end
			child:PivotTo(child:GetPivot() + move)
			local root = child:GetAttribute("Root") -- sitio del personaje (NpcAnimator), ya con delta
			if typeof(root) == "CFrame" then
				child:SetAttribute("Root", root + move - delta)
			end
		end
	end
	camp.Name = "Plaza"
	camp.Parent = map
	-- Del Bosque solo se queda el mundo PvE (Bosque Salvaje), con su puerta de vuelta a la plaza.
	for _, child in bosque:GetChildren() do
		if child.Name ~= "MapaSalvaje" then
			child:Destroy()
		end
	end
	for _, d in bosque:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Parent and d.Parent:GetAttribute("Zona") == "hub" then
			d.ObjectText = "La plaza"
		end
	end
	local spawn = camp:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		spawn.CFrame = CFrame.lookAt(spawn.Position, V(0, spawn.Position.Y, 0))
		spawn:SetAttribute("Mira", V(0, 2, 0)) -- FirstView: la primera cámara mira al gran abeto
	end
	local gate = map:FindFirstChild("PuertaMundoAbierto")
	if gate then
		gate:Destroy()
	end
	-- Fuera las plantas y adornos del suelo que queden dentro de las tiendas, del abeto o del camino.
	local surface = map:FindFirstChild("Superficie")
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { surface and surface:FindFirstChild("Vegetacion"), surface and surface:FindFirstChild("Detalles") }
	local cleared = 0
	local function clear(cf: CFrame, size: Vector3)
		for _, part in Workspace:GetPartBoundsInBox(cf, size, params) do
			local top: Instance = part
			while top.Parent and top.Parent.Name ~= "Vegetacion" and top.Parent.Name ~= "Detalles" do
				top = top.Parent
			end
			if top.Parent then
				top:Destroy()
				cleared += 1
			end
		end
	end
	for _, child in camp:GetChildren() do
		if child:IsA("Model") and child.Name ~= "RobleAbuelo" then
			local cf, size = child:GetBoundingBox()
			clear(cf, size + V(2, 0, 2))
		end
	end
	-- La puerta del mundo PvE, al este de la aparición.
	if bosque:FindFirstChild("MapaSalvaje") then
		local doors = Instance.new("Model")
		doors.Name = "PuertaPvE"
		doors.Parent = camp
		require(script.Parent.BosqueBuilder).travelDoor(doors, V(54, 2, 66), V(20, 2, 49), "salvaje", "BOSQUE SALVAJE", RGB(84, 130, 66))
		local cf, size = doors:GetBoundingBox()
		clear(cf, size + V(4, 0, 4))
	end
	clear(C(0, 20, 0), V(46, 36, 46)) -- el gran abeto de Navidad
	clear(C(0, 8, 20), V(84, 11, 140)) -- el centro, despejado
	-- Caminos: de la aparición, rodeando el abeto por los dos lados, a las tiendas y a las parcelas.
	local paths = Instance.new("Model")
	paths.Name = "Caminos"
	local function P(x, z)
		return V(x, 2, z)
	end
	path(paths, { P(0, 80), P(0, 56) }, 0)
	path(paths, { P(0, 56), P(-34, 42), P(-34, -20), P(4, -50) }, 1)
	path(paths, { P(0, 56), P(34, 42), P(34, -20), P(4, -50) }, 5)
	path(paths, { P(4, -50), P(4, -98) }, 9)
	path(paths, { P(-34, 22), P(-52, 22) }, 10)
	path(paths, { P(34, 27), P(56, 27) }, 10)
	path(paths, { P(20, 49), P(47, 62) }, 12)
	paths.Parent = camp
	-- Letrero grande a la salida norte: por aquí se va a las parcelas.
	local arch = Instance.new("Model")
	arch.Name = "LetreroParcelas"
	local wood, solid = RGB(110, 78, 50), { CanCollide = true }
	for _, s in { -1, 1 } do
		Models.box(arch, 2.4, 15, 2.4, C(4 + s * 14, 9.5, -84), wood, solid)
		Models.box(arch, 3.4, 1.4, 3.4, C(4 + s * 14, 2.7, -84), RGB(150, 146, 140), solid)
	end
	Models.box(arch, 32, 1.2, 2.8, C(4, 17.4, -84), RGB(92, 62, 40), solid)
	local sign = Models.box(arch, 24, 5.4, 1, C(4, 13.8, -84), RGB(84, 150, 70), { Name = "Letrero" })
	Models.writeOn(sign, "PARCELAS")
	arch.Parent = camp
	-- Valla al sur: el valle de las minas privadas no se usa en este modo.
	local MapProps = require(script.Parent.MapProps)
	MapProps.fence(camp, V(-16, 2, 99), V(16, 2, 99), false)
	table.insert(report, string.format("plaza: campamento traído a la plaza, %d entradas a otros mapas fuera, %d plantas apartadas", gone, cleared))
end

-- Camino de tierra de la plaza a la parcela 1 (Parcelas.CAMINO), sobre el relieve: losas de medio ancho
-- a la altura del suelo de cada lado, solo donde no hay ya camino ni vías, y sin árboles encima.
local function trail(map: Instance, report: { string })
	local surface = map:FindFirstChild("Superficie")
	local home = map:FindFirstChild("Plaza")
	if not surface or not home or home:FindFirstChild("CaminoParcelas") then
		return
	end
	local plants = OverlapParams.new()
	plants.FilterType = Enum.RaycastFilterType.Include
	plants.FilterDescendantsInstances = { surface:FindFirstChild("Vegetacion"), surface:FindFirstChild("Detalles") }
	local ground = { map:FindFirstChild("Vagonetas") }
	for _, child in surface:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(ground, child)
		end
	end
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Include
	rays.FilterDescendantsInstances = ground
	local model = Instance.new("Model")
	model.Name = "CaminoParcelas"
	local points, tiles, gone = Parcelas.CAMINO, 0, 0
	for i = 1, #points - 1 do
		local a, b = points[i] * V(1, 0, 1), points[i + 1] * V(1, 0, 1)
		local n = math.max(1, math.round((b - a).Magnitude / 3.5))
		local step = (b - a).Magnitude / n
		for k = 1, n do
			local at = CFrame.lookAt(a:Lerp(b, (k - 0.5) / n), b)
			for _, part in Workspace:GetPartBoundsInBox(at + V(0, 10, 0), V(9, 16, step + 2), plants) do
				local top: Instance = part
				while top.Parent and top.Parent.Name ~= "Vegetacion" and top.Parent.Name ~= "Detalles" do
					top = top.Parent
				end
				if top.Parent then
					top:Destroy()
					gone += 1
				end
			end
			for _, side in { -1, 1 } do
				local spot = (at * C(side * 1.75, 0, 0)).Position
				local hit = Workspace:Raycast(spot + V(0, 24, 0), V(0, -40, 0), rays)
				local tone = hit and hit.Instance:IsDescendantOf(surface) and hit.Instance.Color
				if hit and tone and tone.R < tone.G * 1.12 then -- aún es hierba
					local y = hit.Position.Y + 0.08 + (i % 2) * 0.02
					Models.box(model, 3.5, 0.2, step + 0.02, CFrame.new(0, y - 0.04, 0) * (at - at.Position) + spot, if k % 2 == 0 then PATH else PATH2, { CanCollide = false, CastShadow = false })
					tiles += 1
				end
			end
		end
	end
	model.Parent = home
	table.insert(report, string.format("camino a las parcelas: %d losas, %d plantas apartadas", tiles, gone))
end

-- Losas blancas del horizonte (Montanas.Horizonte) que quedaban debajo de la isla y asomaban en medio
-- de la plaza, tapando la tienda de taladros. Fuera las que pisan la isla o el valle del sur.
local LAND = { { x = 272, z0 = -720, z1 = 140 }, { x = 186, z0 = 140, z1 = 570 } }
local function horizon(map: Instance, report: { string })
	local far = map:FindFirstChild("Montanas")
	far = far and far:FindFirstChild("Horizonte")
	local gone = 0
	for _, part in if far then far:GetDescendants() else {} do
		if part:IsA("BasePart") then
			local at, half = part.Position, part.Size / 2
			for _, r in LAND do
				if math.abs(at.X) < r.x + half.X and at.Z + half.Z > r.z0 and at.Z - half.Z < r.z1 then
					part:Destroy()
					gone += 1
					break
				end
			end
		end
	end
	if gone > 0 then
		table.insert(report, string.format("horizonte: %d losas fuera de debajo de la isla", gone))
	end
end

function ParcelasHorno.run(options: { mapService: any?, stalls: any?, plaza: boolean? }?): { string }
	options = options or {}
	local report = {}
	local map = Workspace:FindFirstChild("Map")
	if not map then
		return { "No hay Workspace.Map: nada que hacer" }
	end
	if not Parcelas.ON then
		return { "Parcelas.ON está apagado: no se toca el mapa" }
	end
	local mapService = options.mapService or require(script.Parent.MapService)
	local stalls = options.stalls or require(script.Parent.MineStalls)
	local rng = Random.new(1987)
	local models = parcels(map, report)
	for id, field in Fields do
		local model = models[id]
		if not model then
			table.insert(report, string.format("AVISO: falta la parcela %d (%s)", id, field.name))
			continue
		end
		local rocks = plantRocks(model, field, mapService, rng)
		local gone = tidy(model)
		local board = rewriteBoard(model, field)
		local gate = rewriteGate(model, field)
		local puestos = 0
		if not hasStalls(model, stalls.NAME) then
			puestos = stalls.buildField(model, field)
		end
		local piles = robotPiles(model, field)
		table.insert(report, string.format("%d %s: %d montones de robots, %d rocas nuevas, %d quitados, tablón %s, placa %s, %d puestos nuevos",
			id, field.name, piles, rocks, gone, if board then "sí" else "no", if gate or id == 1 then "sí" else "no", puestos))
	end
	if options.plaza ~= false then -- las pruebas sin mapa de verdad se la saltan
		plaza(map, report)
		trail(map, report)
		horizon(map, report)
	end
	gacha(map, report)
	map:SetAttribute("Parcelas", ParcelasHorno.VERSION)
	return report
end

return ParcelasHorno
