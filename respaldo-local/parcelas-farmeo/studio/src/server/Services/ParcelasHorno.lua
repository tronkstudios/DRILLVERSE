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
--   4. Las máquinas de cápsulas (gachapón) en el campamento, entre la tienda de robots y la Caja Fuerte.
-- No toca los mapas de región del Bosque (Mapa1..4): con el modo parcelas nadie viaja allí, y así
-- se puede volver atrás (Parcelas.ON = false) sin hornear otra vez.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Parcelas = require(Shared.Config.Parcelas)
local Gacha = require(Shared.Config.Gacha)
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
			if math.abs(p.X) < d.Size.X / 2 + margin and math.abs(p.Z) < d.Size.Z / 2 + margin and d.Position.Y - d.Size.Y / 2 < spot.Y + 10 then
				return true
			end
		end
	end
	return false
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
						id = d:GetAttribute("Zona")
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
				Models.rewrite(sign, Parcelas.lockText(field.requiredPower))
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

-- Máquinas de cápsulas en el campamento: fila de 3 entre la tienda de robots y la Caja Fuerte,
-- de cara a la aparición. Si ese hueco está ocupado, se prueba un poco más atrás o más adelante.
local function gacha(map: Instance, report: { string })
	local bosque = map:FindFirstChild("Bosque")
	local camp = bosque and bosque:FindFirstChild("Campamento")
	if not camp then
		table.insert(report, "AVISO: no hay Map.Bosque.Campamento; el gachapón no se ha puesto")
		return
	end
	if camp:FindFirstChild("Gacha_1") then
		return
	end
	local Bosque = require(script.Parent.BosqueBuilder)
	local GachaMachines = require(script.Parent.GachaMachines)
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
	for _, z in { -66, -72, -60, -78 } do
		local spots = {}
		for i = 1, #Gacha.CAPSULES do
			local at = Bosque.plaza((i - 2) * 11, z)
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

function ParcelasHorno.run(options: { mapService: any?, stalls: any? }?): { string }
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
		table.insert(report, string.format("%d %s: %d rocas nuevas, %d quitados, tablón %s, placa %s, %d puestos nuevos",
			id, field.name, rocks, gone, if board then "sí" else "no", if gate or id == 1 then "sí" else "no", puestos))
	end
	gacha(map, report)
	map:SetAttribute("Parcelas", ParcelasHorno.VERSION)
	return report
end

return ParcelasHorno
