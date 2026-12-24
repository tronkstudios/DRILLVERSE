-- Postura de empujar la carretilla: solo cuentas (sin servicios ni estado), para poder probarlas
-- fuera de Studio. Todo va en el espacio de los pies del personaje: el suelo en y = 0, mirando a -Z.
--   * cart: dónde va la carretilla para que la rueda pise el suelo y los mangos queden a la altura
--     de las manos de ESTE avatar (los altos la levantan más, los bajitos menos).
--   * limb: brazo o pierna de dos huesos. La mano llega al mango de verdad, no «cerca».
--   * stride / foot: pasos medidos en studs. El pie apoyado retrocede justo lo que avanza el
--     cuerpo, así que no patina; al correr mucho hay más vuelo entre pasos, no más pasos.
local CartPose = {}

-- Medidas del modelo (CartService.buildCart), desde el suelo entre las varas.
CartPose.GRIP = Vector3.new(1.25, 2, 0.6) -- empuñadura derecha
CartPose.AXLE = Vector3.new(0, 1, -6.8) -- eje de la rueda
CartPose.WHEEL_RADIUS = 1
CartPose.MAX_PITCH = math.rad(32)
CartPose.LIFTED = 2.2 -- altura mínima de los mangos en marcha: las patas no rozan el suelo
CartPose.HIGHEST = 3.7
CartPose.MAX_CADENCE = 4 -- zancadas por segundo (derecha + izquierda)
local WALK_DUTY = 0.55 -- parte de la zancada con el pie en el suelo, andando

local RIGHT, DOWN = Vector3.xAxis, -Vector3.yAxis

-- Altura cómoda de los mangos: con el brazo casi estirado.
function CartPose.handleHeight(shoulderHeight: number, armLength: number): number
	return math.clamp(shoulderHeight - armLength * 0.88, CartPose.LIFTED, CartPose.HIGHEST)
end

-- handle = altura de los mangos; rise = suelo bajo la rueda respecto a los pies; ahead = dónde
-- quedan los mangos en Z. Devuelve el origen de la carretilla (el suelo entre las varas).
function CartPose.cart(handle: number, rise: number, ahead: number): CFrame
	local grip, axle = CartPose.GRIP, CartPose.AXLE
	local reach, over = grip.Z - axle.Z, grip.Y - axle.Y
	local ratio = math.clamp((handle - rise - CartPose.WHEEL_RADIUS) / math.sqrt(reach * reach + over * over), -1, 1)
	local pitch = math.clamp(math.acos(ratio) - math.atan2(reach, over), -CartPose.MAX_PITCH, CartPose.MAX_PITCH)
	local c, s = math.cos(pitch), math.sin(pitch)
	return CFrame.new(0, handle - (grip.Y * c - grip.Z * s), ahead - (grip.Y * s + grip.Z * c)) * CFrame.Angles(pitch, 0, 0)
end

-- Ejes de un hueso: Y a lo largo, X la bisagra.
local function basis(along: Vector3, hinge: Vector3): CFrame
	local y = along.Unit
	local x = hinge - y * hinge:Dot(y)
	x = if x.Magnitude > 1e-3 then x.Unit else y:Cross(Vector3.zAxis).Unit
	return CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
end

-- Dobla un miembro de dos huesos hasta target.
--   base   = articulación de arriba (hombro o cadera), ya colocada
--   bones  = { c1 = , mid0 = , mid1 = , tip = }: C1 de arriba, C0 y C1 del codo/rodilla y punta
--   pole   = hacia dónde sale el codo o la rodilla; bend = 1 codo, -1 rodilla
-- Devuelve las dos Transform, el CFrame del segundo hueso y dónde ha quedado la punta.
function CartPose.limb(base: CFrame, bones, target: Vector3, pole: Vector3, bend: number)
	local upper, lower = bones.mid0.Position - bones.c1.Position, bones.tip - bones.mid1.Position
	local a, b = upper.Magnitude, lower.Magnitude
	local line = target - base.Position
	local along = if line.Magnitude > 1e-3 then line.Unit else DOWN
	local far = math.clamp(line.Magnitude, math.abs(a - b) + 0.02, a + b - 0.002)
	local side = pole - along * pole:Dot(along)
	side = if side.Magnitude > 1e-3 then side.Unit else along:Cross(RIGHT).Unit
	local cosine = math.clamp((a * a + far * far - b * b) / (2 * a * far), -1, 1)
	local joint = base.Position + along * (a * cosine) + side * (a * math.sqrt(1 - cosine * cosine))
	local hinge = side:Cross(along) * bend

	local upperTurn = basis(joint - base.Position, hinge) * basis(upper, RIGHT):Inverse()
	local first = base.Rotation:Inverse() * upperTurn * bones.c1.Rotation
	local middle = base * first * bones.c1:Inverse() * bones.mid0
	local lowerTurn = basis(base.Position + along * far - joint, hinge) * basis(lower, RIGHT):Inverse()
	local second = middle.Rotation:Inverse() * lowerTurn * bones.mid1.Rotation
	local last = middle * second * bones.mid1:Inverse()
	return first, second, last, last * bones.tip
end

-- Brazo de una pieza (R6): apunta al mango.
function CartPose.aim(base: CFrame, c1: CFrame, tip: Vector3, target: Vector3): CFrame
	local turn = basis(target - base.Position, RIGHT) * basis(tip - c1.Position, RIGHT):Inverse()
	return base.Rotation:Inverse() * turn * c1.Rotation
end

-- Zancada a esa velocidad: largo en studs, parte con el pie apoyado y cuánto se adelanta el pie.
function CartPose.stride(speed: number, legLength: number, hipHeight: number): (number, number, number)
	local flat = math.sqrt(math.max((legLength * 0.985) ^ 2 - hipHeight * hipHeight, 0))
	local front = math.min(flat, legLength * 0.55) * math.clamp(speed / 14, 0.35, 1)
	local length = math.max(2 * front / WALK_DUTY, speed / CartPose.MAX_CADENCE)
	return length, 2 * front / length, front
end

-- Un pie en el punto phase (0 a 1) de la zancada: Z respecto a la cadera (delante es negativo),
-- cuánto se levanta (0 a 1) y cuánto cuelga la punta (radianes).
function CartPose.foot(phase: number, duty: number, front: number): (number, number, number)
	if phase < duty then
		return -front + 2 * front * phase / duty, 0, 0
	end
	local t = (phase - duty) / (1 - duty)
	local smooth = t * t * (3 - 2 * t)
	return front - 2 * front * smooth, math.sin(math.pi * t), -0.6 * math.sin(math.pi * math.min(t * 1.6, 1))
end

return CartPose
