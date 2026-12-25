-- Piezas con las que se construyen los robots (RobotKinds, RobotExtras y RobotModels).
-- Las coordenadas se dibujan mirando a -Z.
-- Las chapas en ángulo son las de los mecas (MecaForja) y la broca, el mismo cono en espiral (BrocaHelicoidal).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Models = require(script.Parent.Models)
local function modulo(carpeta: Instance?, nombre: string): any
	local nodo = carpeta and carpeta:FindFirstChild(nombre)
	return nodo and require(nodo)
end
local Broca = modulo(script.Parent, "BrocaHelicoidal")
local Forja = modulo(script.Parent:FindFirstChild("Mecha"), "MecaForja")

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

-- Servidor, una vez al arrancar: talla las chapas y las brocas (unas décimas de segundo). Los clientes las copian.
function Parts.publicar()
	if Forja then
		Forja.publicar()
	end
	if Broca then
		Broca.publicar()
	end
end
-- ¿Ya están? Si pasa medio minuto y no llegan, se da por buena la reserva (bloques y discos).
local since: number? = nil
function Parts.listo(): boolean
	if (not Forja or ReplicatedStorage:FindFirstChild("PiezasMeca") ~= nil) and (not Broca or ReplicatedStorage:FindFirstChild("BrocasTalladas") ~= nil) then
		return true
	end
	since = since or os.clock()
	return os.clock() - (since :: number) > 30
end

-- Bloque: tamaño, centro, color, material ("N" neón, "G" cristal, "M" metal) y giro en grados.
local function B(sx, sy, sz, x, y, z, color, mat, rx, ry, rz, name)
	local cf = C(origin) * C(x, y, z)
	if rx or ry or rz then
		cf *= A(RAD(rx or 0), RAD(ry or 0), RAD(rz or 0))
	end
	serial += 1
	local grow = serial % 7 * 0.008
	local opt=table.clone(mat and MATERIAL[mat] or {})
	if name~="HatMount" and math.min(sx,sy,sz)>.055 then
		opt.Talla=if name=="Eye" or name=="EyeHappy" then "Suave" elseif mat=="G" then "Cristal" else "Bisel"
	end
	local part = Models.box(model, sx + grow, sy + grow, sz + grow, cf, color, opt)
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
	local options=table.clone(mat and MATERIAL[mat] or {})
	options.Talla="Suave"
	options.Reflectance=.05 -- esmalte
	return Models.box(model,sx,sy,sz,C(origin)*C(x,y,z),color,options)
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
function Parts.piece(cf, sx, sy, sz, color, mat, style)
	local opt=table.clone(mat and MATERIAL[mat] or {})
	opt.Talla=style
	local part = Models.box(model, sx, sy, sz, cf, color, opt)
	part.CastShadow = false
	return part
end

-- Chapa de superrobot (formas de MecaForja: bloque, placa, hombrera, pecho, bota, pie, rodillera, ojo, punta, hoja…).
-- left = la del lado izquierdo, en las que no son iguales por los dos lados.
function Parts.chapa(form: string, cf, sx: number, sy: number, sz: number, color, mat: string?, left: boolean?, name: string?)
	local where = C(origin) * cf
	if not Forja then
		local part = Parts.piece(where, sx, sy, sz, color, mat, if form == "ojo" then "Visor" elseif form == "punta" or form == "hoja" then "Ala" else "Bisel")
		part.Name = name or part.Name
		return part
	end
	local part = Forja.pieza(form, Vector3.new(sx, sy, sz), where, left)
	part.Material, part.Color, part.Reflectance = Enum.Material.SmoothPlastic, color, 0.06
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	for key, value in mat and MATERIAL[mat] or {} do
		(part :: any)[key] = value
	end
	part.CastShadow = mat ~= "N" and mat ~= "G" and sx * sy * sz > 0.25
	part.Name = name or "Part"
	part.Parent = model
	return Models.adopta(part)
end

-- Broca cónica en espiral, de una pieza, desde cf hacia delante. left = rosca al revés (gira al revés).
function Parts.bit(cf, length, width, color, tip, mat, left: boolean?, groove)
	local where = C(origin) * cf
	if not Broca then
		return Models.bit(model, where, length / (1 + 0.65 / 7), width, color, tip, mat and MATERIAL[mat])
	end
	local joint = Models.group(model, "Bit", where, function()
		local colors = { cuerpo = color, helice = groove or Parts.dark(color, 0.62), punta = tip, aro = Parts.GOLD }
		for _, part in Broca.poner(model, where, length, width, colors, { zurda = left, neon = mat == "N", aro = false }) do
			Models.adopta(part)
		end
	end)
	joint:SetAttribute("Giro", if left then -1 else 1)
	return joint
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
