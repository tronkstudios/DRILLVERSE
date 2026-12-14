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

-- look: { name, body, accent, size }  elite: más grande, con cuernos dorados.
function EnemyModels.enemy(look, elite: boolean?)
	local s = look.size * (elite and 1.35 or 1)
	local dark = Color3.fromRGB(35, 35, 45)
	local model = Instance.new("Model")
	model.Name = look.name

	-- El origen (Root) está en el suelo, mirando a -Z.
	local root = P(model, {
		Name = "Root", Size = Vector3.new(s, s * 1.3, s), CFrame = C(0, s * 0.65, 0),
		Transparency = 1, CanCollide = false, CastShadow = false,
	})
	model.PrimaryPart = root
	-- Pivote en el suelo para que PivotTo coloque los pies.
	root.PivotOffset = C(0, -s * 0.65, 0)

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

	local bodyY = s * 0.3 + s * 0.5
	local body = G("Body", { Name = "Body", Size = Vector3.new(s, s, s), CFrame = C(0, bodyY, 0), Color = look.body })
	groups.Body.joint = C(0, s * 0.3, 0) -- se balancea desde la cadera
	-- Placa frontal y bordes.
	G("Body", { Size = Vector3.new(s * 0.86, s * 0.86, 0.2), CFrame = C(0, bodyY, -s / 2 - 0.05), Color = look.body:Lerp(Color3.new(1, 1, 1), 0.25) })
	G("Body", { Size = Vector3.new(s * 1.06, s * 0.14, s * 1.06), CFrame = C(0, bodyY + s / 2, 0), Color = look.accent })
	G("Body", { Size = Vector3.new(s * 1.06, s * 0.14, s * 1.06), CFrame = C(0, bodyY - s / 2, 0), Color = dark })
	-- Ojos enfadados (visor de neón) y cejas inclinadas.
	for _, side in { -1, 1 } do
		G("Body", {
			Name = "Eye",
			Size = Vector3.new(s * 0.26, s * 0.16, 0.2), CFrame = C(side * s * 0.22, bodyY + s * 0.14, -s / 2 - 0.2),
			Color = look.accent, Material = Enum.Material.Neon,
		})
		G("Body", {
			Size = Vector3.new(s * 0.34, s * 0.09, 0.25),
			CFrame = C(side * s * 0.22, bodyY + s * 0.28, -s / 2 - 0.22) * CFrame.Angles(0, 0, RAD(side * 18)),
			Color = dark,
		})
	end
	-- Boca de rejilla con dientes cuadrados.
	G("Body", { Size = Vector3.new(s * 0.6, s * 0.2, 0.2), CFrame = C(0, bodyY - s * 0.2, -s / 2 - 0.2), Color = dark })
	for i = -2, 2 do
		G("Body", {
			Size = Vector3.new(s * 0.08, s * 0.12, 0.22), CFrame = C(i * s * 0.115, bodyY - s * 0.2, -s / 2 - 0.25),
			Color = Color3.fromRGB(245, 245, 235),
		})
	end
	-- Élite: cuernos dorados.
	if elite then
		for _, side in { -1, 1 } do
			G("Body", {
				Size = Vector3.new(s * 0.14, s * 0.4, s * 0.14),
				CFrame = C(side * s * 0.34, bodyY + s * 0.72, 0) * CFrame.Angles(0, 0, RAD(-side * 20)),
				Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material.Neon,
			})
		end
	end

	-- Patas y pies cuadrados (giran desde la cadera).
	for _, side in { -1, 1 } do
		local name = side < 0 and "LegL" or "LegR"
		G(name, { Name = name, Size = Vector3.new(s * 0.26, s * 0.3, s * 0.26), CFrame = C(side * s * 0.26, s * 0.15, 0), Color = dark })
		G(name, { Size = Vector3.new(s * 0.34, s * 0.12, s * 0.46), CFrame = C(side * s * 0.26, s * 0.06, -s * 0.08), Color = look.accent })
		groups[name].joint = C(side * s * 0.26, s * 0.3, 0)
	end

	-- Brazo derecho: puño cuadrado.
	local armY = bodyY - s * 0.05
	G("Fist", { Name = "Fist", Size = Vector3.new(s * 0.22, s * 0.22, s * 0.5), CFrame = C(s * 0.63, armY, -s * 0.1), Color = dark })
	G("Fist", { Size = Vector3.new(s * 0.32, s * 0.32, s * 0.32), CFrame = C(s * 0.63, armY, -s * 0.42), Color = look.accent })
	groups.Fist.joint = C(s * 0.63, armY, s * 0.1)

	-- Brazo izquierdo con el taladro (apunta a -Z). Va a la izquierda para que,
	-- cara a cara, quede enfrente de la mano derecha del jugador.
	local armX = -s * 0.66
	local arm = G("Arm", { Name = "Arm", Size = Vector3.new(s * 0.3, s * 0.3, s * 0.5), CFrame = C(armX, armY, -s * 0.15), Color = dark })
	G("Arm", { Size = Vector3.new(s * 0.42, s * 0.42, s * 0.16), CFrame = C(armX, armY, -s * 0.46), Color = look.accent })
	groups.Arm.joint = C(armX, armY, s * 0.1)

	-- Broca: cono escalonado de bloques (estética cubo), cada tramo girado 45°.
	local bit = Instance.new("Model")
	bit.Name = "Bit"
	bit.Parent = model
	local steps = 5
	local bitLength = s * 0.9
	local z0 = -s * 0.54
	local hub
	local bitParts = {}
	for i = 1, steps do
		local t = (i - 1) / steps
		local width = s * 0.4 * (1 - t * 0.85)
		local piece = P(bit, {
			Name = i == 1 and "Hub" or "Step",
			Size = Vector3.new(width, width, bitLength / steps + 0.05),
			CFrame = C(armX, armY, z0 - bitLength * (t + 0.5 / steps)) * CFrame.Angles(0, 0, RAD(i * 45)),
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
	spin.C0 = arm.CFrame:ToObjectSpace(C(armX, armY, hub.Position.Z))
	spin.C1 = CFrame.Angles(0, 0, -RAD(45))
	spin.Parent = arm

	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.CFrame = root.CFrame:ToObjectSpace(C(armX, armY, z0 - bitLength))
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
