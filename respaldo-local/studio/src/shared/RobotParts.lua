-- Piezas con las que se construyen los robots (RobotKinds, RobotExtras y RobotModels).
-- Todo son bloques rectos. Se dibuja en el espacio del robot: centro en el origen, mirando a -Z.
local Models = require(script.Parent.Models)

local C, A, RAD, RGB = CFrame.new, CFrame.Angles, math.rad, Color3.fromRGB
local MATERIAL = {
	N = { Material = Enum.Material.Neon, CastShadow = false },
	G = { Material = Enum.Material.Glass, Transparency = 0.35, CastShadow = false },
	M = { Material = Enum.Material.Metal },
}

local Parts = { MATERIAL = MATERIAL, dark = Models.dark, light = Models.light }
Parts.SCREEN, Parts.RUBBER, Parts.IRON = RGB(16, 24, 38), RGB(38, 42, 54), RGB(92, 102, 124)
Parts.STEEL, Parts.WHITE, Parts.GOLD = RGB(206, 214, 230), RGB(250, 250, 255), RGB(255, 198, 50)
Parts.ORANGE, Parts.CYAN, Parts.CARBON = RGB(255, 138, 31), RGB(52, 217, 255), RGB(23, 35, 51)

local model -- robot que se está construyendo
local origin = Vector3.zero -- los adornos se dibujan respecto a este punto
local serial = 0 -- cada pieza crece unas centésimas distintas: así no hay caras coincidentes que parpadeen

function Parts.begin(m)
	model, origin, serial = m, Vector3.zero, 0
end

-- Bloque: tamaño, centro, color, material ("N" neón, "G" cristal, "M" metal) y giro en grados.
local function B(sx, sy, sz, x, y, z, color, mat, rx, ry, rz, name)
	local cf = C(origin) * C(x, y, z)
	if rx or ry or rz then
		cf *= A(RAD(rx or 0), RAD(ry or 0), RAD(rz or 0))
	end
	serial += 1
	local grow = serial % 7 * 0.008
	local part = Models.box(model, sx + grow, sy + grow, sz + grow, cf, color, mat and MATERIAL[mat])
	if sx * sy * sz < 0.2 then
		part.CastShadow = false -- los detalles no merecen sombra en el móvil
	end
	if name then
		part.Name = name
	end
	return part
end
Parts.B = B

-- Bloque con las esquinas escalonadas: se lee redondeado sin salirse del estilo.
function Parts.R(sx, sy, sz, x, y, z, color, mat)
	local e = math.min(sx, sy, sz) * 0.2
	B(sx, sy - e, sz - e * 0.6, x, y, z, color, mat)
	B(sx - e, sy, sz - e * 1.4, x, y, z, color, mat)
	B(sx - e * 1.6, sy - e * 1.8, sz, x, y, z, color, mat)
end

-- Articulación: lo que construya fn se mueve con ella.
function Parts.J(name, x, y, z, fn)
	return Models.group(model, name, C(origin) * C(x, y, z), fn)
end

-- Cambia el punto de referencia mientras corre fn.
function Parts.at(x, y, z, fn)
	local previous = origin
	origin = Vector3.new(x, y, z)
	fn()
	origin = previous
end

-- Pieza suelta respecto a un CFrame (herramientas).
function Parts.piece(cf, sx, sy, sz, color, mat)
	local part = Models.box(model, sx, sy, sz, cf, color, mat and MATERIAL[mat])
	part.CastShadow = false
	return part
end

function Parts.bit(cf, length, width, color, tip, mat)
	Models.bit(model, C(origin) * cf, length, width, color, tip, mat and MATERIAL[mat])
end

function Parts.emitter(parent, name, props)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.LightInfluence = 0
	for k, v in props do
		e[k] = v
	end
	e.Parent = parent
	return e
end

function Parts.glow(parent, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
	l.Parent = parent
end

return Parts
