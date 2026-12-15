-- Enemigos originales estilo cubo: el cuerpo entero es una cara cuadrada con
-- visor, patas cortas y un brazo-taladro. Todo hecho con piezas, sin assets.
--
-- Estructura del modelo (la usan CombatService y los controladores):
--   Model (tag "DrillEnemy")
--     Root        Part invisible, anclada; el servidor mueve el modelo con PivotTo.
--     Body        el cubo. Arm = brazo del taladro. Fist = brazo del puño.
--     LegL, LegR  patas.
--     Bit         Model con las piezas de la broca.
--     Tip         Attachment en Root en la punta de la broca (punto de choque).
--   Articulaciones (Motor6D dentro de Root, salvo Spin que está en Arm). El
--   cliente las anima con Motor6D.Transform, que no se replica ni choca con
--   el movimiento del servidor:
--     BodyJoint, LegLJoint, LegRJoint, ArmJoint (taladro), FistJoint, Spin (broca)
local Shared = script.Parent
local Models = require(Shared.Models)

local P = Models.P
local C = CFrame.new
local RAD = math.rad

local EnemyModels = {}

-- look: { name, body, accent, size, kind }  elite: más grande, con cuernos dorados.
-- kind (tipo de enemigo) añade piezas para reconocerlo de un vistazo.
--
-- Regla de construcción: ninguna pieza se mete dentro de otra ni queda en el
-- aire. Todas apoyan cara contra cara (a ras) y sobresalen; por eso no hay
-- piezas giradas salvo los tramos de la broca, que giran sobre su propio eje.
function EnemyModels.enemy(look, elite: boolean?)
	local s = look.size * (elite and 1.35 or 1)
	local dark = Color3.fromRGB(35, 35, 45)
	local gold = Color3.fromRGB(255, 205, 60)
	local T = 0.2 -- grosor de las placas de la cara
	local model = Instance.new("Model")
	model.Name = look.name

	-- El origen (Root) está en el suelo, mirando a -Z.
	local root = P(model, {
		Name = "Root", Size = Vector3.new(s, s * 1.6, s), CFrame = C(0, s * 0.8, 0),
		Transparency = 1, CanCollide = false, CastShadow = false,
	})
	model.PrimaryPart = root
	-- Pivote en el suelo para que PivotTo coloque los pies.
	root.PivotOffset = C(0, -s * 0.8, 0)

	-- Cada pieza pertenece a un grupo; cada grupo se mueve como un bloque.
	local groups = {} -- [nombre] = { main = Part, parts = { Part }, joint = CFrame }
	local function G(groupName: string, props)
		local part = P(model, props)
		local group = groups[groupName]
		if not group then
			group = { main = part, parts = {} }
			groups[groupName] = group
		end
		table.insert(group.parts, part)
		return part
	end
	local function V(x: number, y: number, z: number): Vector3
		return Vector3.new(x, y, z)
	end

	-- Alturas (de abajo arriba): pies 0-0,12 · patas 0,12-0,30 · cinturón
	-- 0,30-0,44 · cuerpo 0,44-1,44 · tapa 1,44-1,58 (todo en veces s).
	local bodyY = s * 0.94
	local top = bodyY + s * 0.64   -- cara de arriba de la tapa
	local front = -s / 2           -- cara delantera del cuerpo
	local plate = front - T        -- cara delantera de la placa
	local body = G("Body", { Name = "Body", Size = V(s, s, s), CFrame = C(0, bodyY, 0), Color = look.body })
	groups.Body.joint = C(0, s * 0.44, 0) -- se balancea desde la cadera
	-- Placa frontal, tapa y cinturón.
	G("Body", { Size = V(s * 0.86, s * 0.86, T), CFrame = C(0, bodyY, front - T / 2), Color = look.body:Lerp(Color3.new(1, 1, 1), 0.25) })
	G("Body", { Size = V(s * 1.06, s * 0.14, s * 1.06), CFrame = C(0, bodyY + s * 0.57, 0), Color = look.accent })
	G("Body", { Size = V(s * 1.06, s * 0.14, s * 1.06), CFrame = C(0, bodyY - s * 0.57, 0), Color = dark })
	-- Ojos enfadados (visor de neón) con cejas en escalón, sobre la placa.
	for _, side in { -1, 1 } do
		G("Body", {
			Name = "Eye",
			Size = V(s * 0.26, s * 0.16, T), CFrame = C(side * s * 0.22, bodyY + s * 0.14, plate - T / 2),
			Color = look.accent, Material = Enum.Material.Neon,
		})
		G("Body", { Size = V(s * 0.34, s * 0.08, T * 1.5), CFrame = C(side * s * 0.22, bodyY + s * 0.26, plate - T * 0.75), Color = dark })
		G("Body", { Size = V(s * 0.09, s * 0.06, T * 1.5), CFrame = C(side * s * 0.045, bodyY + s * 0.19, plate - T * 0.75), Color = dark })
	end
	-- Boca de rejilla con dientes cuadrados.
	G("Body", { Size = V(s * 0.6, s * 0.2, T), CFrame = C(0, bodyY - s * 0.2, plate - T / 2), Color = dark })
	for i = -2, 2 do
		G("Body", {
			Size = V(s * 0.08, s * 0.12, T / 2), CFrame = C(i * s * 0.115, bodyY - s * 0.2, plate - T * 1.25),
			Color = Color3.fromRGB(245, 245, 235),
		})
	end
	-- Élite: cuernos dorados sobre la tapa.
	if elite then
		for _, side in { -1, 1 } do
			G("Body", { Size = V(s * 0.14, s * 0.4, s * 0.14), CFrame = C(side * s * 0.34, top + s * 0.2, 0), Color = gold, Material = Enum.Material.Neon })
		end
	end

	local armY = bodyY - s * 0.05
	local armX = -s * 0.65 -- el brazo va pegado al costado del cuerpo
	local bitX = -s * 0.71 -- la muñeca y la broca, un poco más afuera para no rozar la cara
	local kind = look.kind
	if kind == "Charger" then
		-- Embestidor: dos cuernos hacia delante, apoyados en la tapa.
		for _, side in { -1, 1 } do
			G("Body", { Size = V(s * 0.16, s * 0.16, s * 0.6), CFrame = C(side * s * 0.3, top + s * 0.08, -s * 0.4), Color = Color3.fromRGB(245, 245, 235) })
		end
	elseif kind == "Shooter" then
		-- Lanzabrocas: antena con mira.
		G("Body", { Size = V(s * 0.08, s * 0.5, s * 0.08), CFrame = C(s * 0.3, top + s * 0.25, s * 0.2), Color = dark })
		G("Body", { Size = V(s * 0.2, s * 0.2, s * 0.2), CFrame = C(s * 0.3, top + s * 0.6, s * 0.2), Color = Color3.fromRGB(255, 70, 70), Material = Enum.Material.Neon })
	elseif kind == "Burrower" then
		-- Topo: casco con lámpara.
		G("Body", { Size = V(s * 0.5, s * 0.22, s * 0.8), CFrame = C(0, top + s * 0.11, 0), Color = Color3.fromRGB(240, 190, 50) })
		G("Body", { Size = V(s * 0.24, s * 0.2, s * 0.14), CFrame = C(0, top + s * 0.1, -s * 0.47), Color = Color3.fromRGB(255, 250, 200), Material = Enum.Material.Neon })
	elseif kind == "Boss" then
		-- Jefe: corona.
		G("Body", { Size = V(s * 0.9, s * 0.12, s * 0.9), CFrame = C(0, top + s * 0.06, 0), Color = gold })
		for i = -1, 1 do
			local height = s * (i == 0 and 0.5 or 0.34)
			G("Body", { Size = V(s * 0.16, height, s * 0.16), CFrame = C(i * s * 0.3, top + s * 0.12 + height / 2, 0), Color = gold, Material = Enum.Material.Neon })
		end
	end
	if kind == "Brute" or kind == "Boss" then
		-- Hombreras enormes: pegadas al costado, justo encima de los brazos.
		for _, side in { -1, 1 } do
			G("Body", { Size = V(s * 0.4, s * 0.4, s * 0.7), CFrame = C(side * s * 0.7, bodyY + s * 0.3, 0), Color = dark })
			G("Body", { Size = V(s * 0.2, s * 0.2, s * 0.2), CFrame = C(side * s * 0.75, bodyY + s * 0.6, 0), Color = look.accent, Material = Enum.Material.Neon })
		end
	end

	-- Patas y pies cuadrados (giran desde la cadera).
	for _, side in { -1, 1 } do
		local name = side < 0 and "LegL" or "LegR"
		G(name, { Name = name, Size = V(s * 0.26, s * 0.18, s * 0.26), CFrame = C(side * s * 0.26, s * 0.21, 0), Color = dark })
		G(name, { Size = V(s * 0.34, s * 0.12, s * 0.46), CFrame = C(side * s * 0.26, s * 0.06, -s * 0.08), Color = look.accent })
		groups[name].joint = C(side * s * 0.26, s * 0.3, 0)
	end

	-- Brazo derecho: puño cuadrado.
	G("Fist", { Name = "Fist", Size = V(s * 0.22, s * 0.22, s * 0.5), CFrame = C(s * 0.61, armY, -s * 0.1), Color = dark })
	G("Fist", { Size = V(s * 0.32, s * 0.32, s * 0.32), CFrame = C(s * 0.66, armY, -s * 0.51), Color = look.accent })
	groups.Fist.joint = C(s * 0.61, armY, s * 0.1)
	if kind == "Shield" then
		-- Blindado: escudo delante, sujeto con el puño.
		G("Fist", { Name = "Shield", Size = V(s * 0.95, s * 1.1, s * 0.12), CFrame = C(s * 0.3, armY, -s * 0.73), Color = Color3.fromRGB(150, 155, 170), Material = Enum.Material.Metal })
		G("Fist", { Size = V(s * 0.3, s * 0.3, s * 0.1), CFrame = C(s * 0.3, armY, -s * 0.84), Color = look.accent, Material = Enum.Material.Neon })
	end

	-- Brazo izquierdo con el taladro (apunta a -Z). Va a la izquierda para que,
	-- cara a cara, quede enfrente de la mano derecha del jugador.
	local arm = G("Arm", { Name = "Arm", Size = V(s * 0.3, s * 0.3, s * 0.5), CFrame = C(armX, armY, -s * 0.15), Color = dark })
	G("Arm", { Size = V(s * 0.42, s * 0.42, s * 0.16), CFrame = C(bitX, armY, -s * 0.48), Color = look.accent })
	groups.Arm.joint = C(armX, armY, s * 0.1)

	-- Broca: cono escalonado de bloques (estética cubo), cada tramo girado 45°
	-- sobre su eje y apoyado en el anterior.
	local bit = Instance.new("Model")
	bit.Name = "Bit"
	bit.Parent = model
	local steps = 5
	local bitLength = s * 0.88
	local z0 = -s * 0.56
	local hub
	local bitParts = {}
	for i = 1, steps do
		local t = (i - 1) / steps
		local width = s * 0.4 * (1 - t * 0.85)
		local piece = P(bit, {
			Name = i == 1 and "Hub" or "Step",
			Size = V(width, width, bitLength / steps),
			CFrame = C(bitX, armY, z0 - bitLength * (t + 0.5 / steps)) * CFrame.Angles(0, 0, RAD(i * 45)),
			Color = i % 2 == 0 and look.accent or Color3.fromRGB(200, 200, 215),
			Material = i == steps and Enum.Material.Neon or Enum.Material.Metal,
		})
		table.insert(bitParts, piece)
		if i == 1 then
			hub = piece
		end
	end
	bit.PrimaryPart = hub

	local function loosen(part: BasePart)
		part.Anchored = false
		part.Massless = true
		part.CanCollide = false
	end
	local function weld(part0: BasePart, part1: BasePart)
		local constraint = Instance.new("WeldConstraint")
		constraint.Part0 = part0
		constraint.Part1 = part1
		constraint.Parent = part1
	end

	-- Cada grupo: piezas soldadas a su pieza principal, y esta a Root con un Motor6D.
	for name, group in groups do
		for _, part in group.parts do
			loosen(part)
			if part ~= group.main then
				weld(group.main, part)
			end
		end
		local joint = Instance.new("Motor6D")
		joint.Name = name .. "Joint"
		joint.Part0 = root
		joint.Part1 = group.main
		joint.C0 = root.CFrame:ToObjectSpace(group.joint)
		joint.C1 = group.main.CFrame:ToObjectSpace(group.joint)
		joint.Parent = root
	end
	-- La broca: tramos soldados al Hub y el Hub al brazo con el Motor6D "Spin".
	for _, part in bitParts do
		loosen(part)
		if part ~= hub then
			weld(hub, part)
		end
	end
	local spin = Instance.new("Motor6D")
	spin.Name = "Spin"
	spin.Part0 = arm
	spin.Part1 = hub
	spin.C0 = arm.CFrame:ToObjectSpace(C(bitX, armY, hub.Position.Z))
	spin.C1 = CFrame.Angles(0, 0, -RAD(45))
	spin.Parent = arm

	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.CFrame = root.CFrame:ToObjectSpace(C(bitX, armY, z0 - bitLength))
	tip.Parent = root

	local light = Instance.new("PointLight")
	light.Color = look.accent
	light.Range = s * 2
	light.Brightness = 0.6
	light.Parent = body

	model:SetAttribute("Size", s)
	return model
end

return EnemyModels
