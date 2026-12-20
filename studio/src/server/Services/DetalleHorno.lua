-- DetalleHorno: pone en el mapa ya guardado las piezas con más detalle del 20-12 (encargo de Josemi:
-- «más definición, como el taladro»). Se corre en Studio, en modo edición y sobre una copia aislada:
--   print(table.concat(require(game.ServerScriptService.Server.Services.DetalleHorno).run(), "\n"))
-- Se puede repetir: lo que ya está cambiado se reconoce y no se duplica.
--
-- Qué hace:
--   1. Rocas: rehace cada roca guardada (etiqueta "Rock") con el Models.rock de ahora si su
--      aspecto es otro (DetalleHorno.ROCKS). Conserva sitio, mineral, vida, valor y etiquetas.
--   2. Puertas de Playa de Coral y Cantera Vieja: quita el marco viejo (ZoneGates, cartel plano) y
--      pone la puerta nueva (MapGates.coral / .quarry, cartel colgante con marco). Baja la barrera y su
--      placa a la altura de las puertas de MapGates.
--   3. Cantera Vieja: cambia la caseta de obra, el graderío y los bloques cortados por los nuevos
--      (MapThemes.caseta, .graderio y .sillares), en el mismo sitio.
--   4. Puestos de VENDER de las parcelas (PuestoMina): cada uno, por el nuevo, en el mismo sitio.
--      Los de las minas del Bosque y del Valle no se tocan.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local MapGates = require(script.Parent.MapGates)
local MapThemes = require(script.Parent.MapThemes)
local MineStalls = require(script.Parent.MineStalls)

local C, A, V = CFrame.new, CFrame.Angles, Vector3.new

local DetalleHorno = {}
-- Aspecto de las rocas guardadas. «montones» (20-12, trozos sueltos sin piedra) duró un día: costaba
-- apuntar entre los trozos y josemi prefirió las de antes. Cambia el texto si cambia Models.rock.
DetalleHorno.ROCKS = "piedra"
DetalleHorno.HALF = 70 -- media anchura de una parcela (MapBuilder.HALF)
DetalleHorno.OLD_OPENING = 16.6 -- altura del hueco de las puertas de ZoneGates
DetalleHorno.GATES = { coral = true, quarry = true } -- temas que ya tienen puerta en MapGates

-- Sistema local de la parcela: +X mira a la puerta (como MapBuilder).
local function frame(field)
	local f = if field.entry == "E" then 1 else -1
	return function(x, y, z)
		return field.center + V(x * f, y, z)
	end, f
end

-- Parcelas cuadradas del mapa: [id] = modelo.
local function parcels(map: Instance): { [number]: Model }
	local found = {}
	for _, child in map:GetChildren() do
		local id = child:IsA("Model") and child:GetAttribute("FieldId")
		if type(id) == "number" and Fields[id] then
			found[id] = child
		end
	end
	return found
end

local function near(a: Vector3, b: Vector3, d: number): boolean
	return (a - b).Magnitude < d
end

local function sameSize(part: BasePart, size: Vector3): boolean
	return (part.Size - size).Magnitude < 0.05
end

------------------------------------------------------------------ 1. ROCAS
local VISUAL = { BasePart = true, ParticleEmitter = true, PointLight = true, Attachment = true, Beam = true }
local KEEP_OUT = { OreColor = true, Height = true, Radius = true }

local function isVisual(item: Instance): boolean
	for class in VISUAL do
		if item:IsA(class) then
			return true
		end
	end
	return item:IsA("Model") -- Veta y similares: se visten otra vez al arrancar
end

local function defOf(rock: BasePart)
	local field = Fields[rock:GetAttribute("FieldId")]
	local id = rock:GetAttribute("RockId")
	if not field then
		return nil
	end
	for _, def in field.rocks do
		if def.id == id then
			return def, field
		end
	end
	return nil
end

function DetalleHorno.rocks(root: Instance, report: { string })
	local done, skipped = 0, 0
	local list = {}
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:IsA("BasePart") and rock:IsDescendantOf(root) then
			table.insert(list, rock)
		end
	end
	for _, old in list do
		local def, field = defOf(old)
		local spawn = old:GetAttribute("SpawnPos")
		if not def or typeof(spawn) ~= "Vector3" then
			skipped += 1
			continue
		end
		if old:GetAttribute("Monton") == DetalleHorno.ROCKS then -- ya es de este aspecto
			continue
		end
		local new = Models.rock(def, field.id, spawn)
		-- Mismo tamaño que tenía (las minas usan rocas más grandes): se ajusta por la altura.
		local was, now = old:GetAttribute("Height"), new:GetAttribute("Height")
		if typeof(was) == "number" and typeof(now) == "number" and now > 0 and math.abs(was / now - 1) > 0.3 then
			new:Destroy()
			new = Models.rock(def, field.id, spawn, math.clamp(was / now, 0.5, 3))
		end
		for name, value in old:GetAttributes() do
			if not KEEP_OUT[name] then
				new:SetAttribute(name, value)
			end
		end
		new:SetAttribute("Monton", DetalleHorno.ROCKS)
		for _, child in old:GetChildren() do
			if not isVisual(child) then
				child.Parent = new -- barra de vida, cartel, avisos...
			end
		end
		local health = new:FindFirstChild("Health")
		if health and health:IsA("BillboardGui") then -- encima del montón nuevo (como MapService.healthBar)
			health.StudsOffset = V(0, new:GetAttribute("Height") - new.Size.Y / 2 + 1.4, 0)
		end
		for _, tag in CollectionService:GetTags(old) do
			CollectionService:AddTag(new, tag)
		end
		new.Parent = old.Parent
		old:Destroy()
		done += 1
	end
	table.insert(report, string.format("Rocas: %d rehechas, %d sin mineral conocido (no tocadas)", done, skipped))
end

------------------------------------------------------------------ 2. PUERTAS
function DetalleHorno.gates(model: Model, field: any, report: { string })
	if not DetalleHorno.GATES[field.theme] then
		return
	end
	local P = frame(field)
	local gate = CFrame.lookAt(P(DetalleHorno.HALF - 2, 0, 0), P(DetalleHorno.HALF + 10, 0, 0))
	local barriers = {}
	for _, barrier in CollectionService:GetTagged("FieldBarrier") do
		if barrier:IsA("BasePart") and barrier:IsDescendantOf(model) and barrier:GetAttribute("FieldId") == field.id then
			table.insert(barriers, barrier)
		end
	end
	-- La puerta va donde está la barrera guardada (en Playa de Coral se movió a mano 3 studs).
	if barriers[1] then
		gate = barriers[1].CFrame * C(0, -(barriers[1].Size.Y + 0.2) / 2, 0)
	end
	if model:FindFirstChild("Puerta") then
		table.insert(report, field.name .. ": la puerta ya era la nueva")
		return
	end
	local removed = 0
	for _, marco in model:GetChildren() do
		local sign = marco:IsA("Model") and marco.Name == "Marco" and marco:FindFirstChild("ZoneSign", true)
		if sign and near(V(sign.Position.X, gate.Position.Y, sign.Position.Z), gate.Position, 4) then
			marco:Destroy()
			removed += 1
		end
	end
	MapGates.build(field.theme, model, gate, field.name)
	-- La barrera y su placa, a la altura del hueco nuevo.
	local high = MapGates.BARRIER
	local drop = DetalleHorno.OLD_OPENING - high
	for _, barrier in barriers do
		if barrier.Size.Y > high then
			barrier.Size = V(barrier.Size.X, high - 0.2, barrier.Size.Z)
			barrier.CFrame = gate * C(0, high / 2, 0)
			local plaque = barrier:FindFirstChild("PlacaRequisito")
			if plaque then
				plaque:PivotTo(plaque:GetPivot() - V(0, drop, 0))
			end
		end
	end
	table.insert(report, string.format("%s: puerta nueva (%d marco viejo quitado)", field.name, removed))
end

------------------------------------------------------------------ 3. CANTERA VIEJA
-- Piezas viejas por tamaño y color (MapThemes.quarry de antes), cerca de su sitio.
local HUT = { V(16, 9, 10), V(17.4, 1.4, 11.4), V(4, 6.4, 0.8), V(5, 3, 0.8) }
local function stepSize(i)
	return V(24 - i * 5, 4, 24 - i * 5)
end
local BLOCK, BLOCK_TOP = V(5, 4, 5), V(3.6, 3, 3.6)

function DetalleHorno.quarry(model: Model, field: any, report: { string })
	if field.theme ~= "quarry" then
		return
	end
	if model:FindFirstChild("CanteraDetalle") then
		table.insert(report, field.name .. ": la caseta y el graderío ya eran los nuevos")
		return
	end
	local P, f = frame(field)
	local hutAt, stepsAt = P(50, 0, -56), P(-54, 0, 54)
	local blocks, gone = {}, 0
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part.Parent ~= model then
			continue
		end
		local remove = false
		for _, size in HUT do
			if sameSize(part, size) and near(part.Position * V(1, 0, 1), hutAt * V(1, 0, 1), 12) then
				remove = true
			end
		end
		for i = 0, 3 do
			if sameSize(part, stepSize(i)) and near(part.Position * V(1, 0, 1), stepsAt * V(1, 0, 1), 10) then
				remove = true
			end
		end
		if sameSize(part, BLOCK) then
			table.insert(blocks, part.Position - V(0, 2, 0))
			remove = true
		elseif sameSize(part, BLOCK_TOP) then
			remove = true
		end
		if remove then
			part:Destroy()
			gone += 1
		end
	end
	local holder = Instance.new("Model")
	holder.Name = "CanteraDetalle"
	MapThemes.caseta(holder, CFrame.lookAt(hutAt, P(50, 0, 0)))
	MapThemes.graderio(holder, C(stepsAt) * A(0, math.rad(if f > 0 then 0 else 90), 0))
	for i, at in blocks do
		MapThemes.sillares(holder, at, i)
	end
	holder.Parent = model
	table.insert(report, string.format("%s: %d piezas viejas fuera; caseta, graderío y %d montones de sillares nuevos", field.name, gone, #blocks))
end

------------------------------------------------------------------ 4. PUESTOS DE VENDER
-- Solo los de las parcelas (hijos directos de cada parcela); los de las minas del Bosque no se tocan.
function DetalleHorno.stalls(models: { [number]: Model }, report: { string })
	local list = {}
	for _, model in models do
		for _, item in model:GetChildren() do
			if item:IsA("Model") and item.Name == MineStalls.NAME and not item:GetAttribute("Detalle") then
				table.insert(list, item)
			end
		end
	end
	local done = 0
	for _, old in list do
		local counter = old:FindFirstChild("Counter")
		if counter and counter:IsA("BasePart") then
			local cf = counter.CFrame * C(0, -1.5, 1) -- el mostrador viejo iba a (0, 1.5, -1) del suelo
			local parent = old.Parent
			old:Destroy()
			local new = MineStalls.stall(parent, cf)
			new:SetAttribute("Detalle", true)
			done += 1
		end
	end
	table.insert(report, string.format("Puestos de VENDER: %d cambiados por el nuevo", done))
end

------------------------------------------------------------------ TODO
function DetalleHorno.run(options: any?): { string }
	options = options or {}
	assert(not RunService:IsRunning(), "DetalleHorno se corre en modo edición, no en Play")
	local map = Workspace:FindFirstChild("Map")
	assert(map, "No hay Workspace.Map")
	local report = {}
	local models = parcels(map)
	for id, model in models do
		local field = Fields[id]
		if options.gates ~= false then
			DetalleHorno.gates(model, field, report)
		end
		if options.quarry ~= false then
			DetalleHorno.quarry(model, field, report)
		end
	end
	if options.stalls ~= false then
		DetalleHorno.stalls(models, report)
	end
	if options.rocks ~= false then
		DetalleHorno.rocks(Workspace, report)
	end
	return report
end

return DetalleHorno
