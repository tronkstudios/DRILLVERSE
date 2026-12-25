-- Bloque de la Suerte (en pantalla, Prisma de la Suerte): un bloque de gema con un «?» en relieve en cada lado, ocho
-- cantoneras con estrella que se van cayendo, un nido roto de piedra y oro y tres destellos que lo rodean. Es solo el
-- dibujo: la roca que se pica (vida, dueño, premio) sigue siendo la pieza "BloqueSuerte" del servidor.
-- Nada lleva etiquetas ni responde al ratón o a los choques. Los movimientos, en PrismaVisual.
--
-- Las formas están en Shared/FormasSuerte y las pasa a mallas Shared/MineralEsculpido, como a los minerales. Se piden
-- antes de que haga falta (PrismaModel.prepara). Si el dispositivo no puede hacer mallas, el bloque sale con los moldes
-- que ya trae el lugar (Shared/Talla): menos fino, pero con la misma silueta y el mismo «?».
local Talla = require(script.Parent.Talla)

local PrismaModel = {}

local RGB = Color3.fromRGB
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local pi = math.pi
local WHITE = Color3.new(1, 1, 1)
PrismaModel.HEIGHT = 6.4 -- lo que levanta; la roca que se pica mide lo mismo (LuckyService)
PrismaModel.WIDTH = 4.6
local LADO = 3.8 -- lado del bloque, en studs: con cantoneras y «?» llega casi a la cara de la roca del servidor
local NIDO = 3.4
local CENTRO = V(0, 4.2, 0) -- flota sobre el nido
local TROZOS = 7 -- del nido

-- Cantoneras: giro = en qué esquina (0 = delante a la derecha del «?», y de ahí hacia atrás); keep = etapa de desgaste
-- hasta la que aguanta. Caen dos, tres y tres, repartidas para que siempre se vea caer alguna.
PrismaModel.CANTONERAS = {
	{ giro = 0, arriba = true, keep = 0 },
	{ giro = 3, arriba = true, keep = 2 },
	{ giro = 1, arriba = true, keep = 1 },
	{ giro = 2, arriba = true, keep = 1 },
	{ giro = 3, arriba = false, keep = 1 },
	{ giro = 0, arriba = false, keep = 2 },
	{ giro = 1, arriba = false, keep = 2 },
	{ giro = 2, arriba = false, keep = 0 },
}

------------------------------------------------------------------ COLOR
-- { de un tono, a otro, cuántas veces por vuelta }. TINTE es para lo esculpido, que ya trae su color.
local TINTE = { RGB(222, 216, 208), WHITE, 5 }
local LUZ = { RGB(255, 200, 74), RGB(255, 243, 190), 7 }
local CHISPA = { RGB(140, 255, 190), RGB(255, 224, 110), 4 }

-- Color de una pieza: un reflejo que va y viene. tono = por dónde empieza; que = una paleta de las de arriba, o un
-- número para la luz de alrededor (0.2, los destellos); turn = vueltas que lleva.
function PrismaModel.color(tono: number, que: any, turn: number): Color3
	local p = if type(que) == "table" then que elseif que == 0.2 then CHISPA else LUZ
	return p[1]:Lerp(p[2], 0.5 + 0.5 * math.sin((tono + turn * p[3]) * 2 * pi))
end

------------------------------------------------------------------ PIEZAS
type Pieza = { part: BasePart, offset: CFrame, paleta: any }

local FIGURAS: { [string]: { any } } = {
	bloque = { "Suerte bloque", 1 }, arriba = { "Suerte cantonera", 1 }, abajo = { "Suerte cantonera", 2 },
	grietas1 = { "Suerte grietas", 1 }, grietas2 = { "Suerte grietas", 2 }, grietas3 = { "Suerte grietas", 3 },
	nido1 = { "Suerte nido", 1 }, nido2 = { "Suerte nido", 2 }, nido3 = { "Suerte nido", 3 }, chispa = { "Suerte chispa", 1 },
}
local moldes: { [string]: { Pieza } } = {}
local function escala(nombre: string): number
	return if string.sub(nombre, 1, 4) == "nido" then NIDO else LADO
end

-- Pide las figuras que falten (prisa: ver MineralEsculpido.pedir) y se queda con las que ya estén, para siempre.
-- Devuelve true si están todas. Solo en el cliente.
function PrismaModel.prepara(prisa: number?): boolean
	local Esculpido = require(script.Parent.MineralEsculpido)
	local todas = true
	for nombre, f in FIGURAS do
		if moldes[nombre] then
			continue
		end
		local model = if Esculpido.pedir(f[1], f[2], 0, prisa) then Esculpido.crear(f[1], f[2], 0, C(), escala(nombre)) else nil
		if not model then
			todas = false
			continue
		end
		local lista = {}
		for _, part in model:GetChildren() do
			table.insert(lista, { part = part, offset = (part :: BasePart).CFrame, paleta = if part.Name == "Brillo" then LUZ else TINTE })
		end
		for _, pieza in lista do
			pieza.part.Parent = nil
		end
		moldes[nombre] = lista
	end
	return todas
end

-- ¿Puede este dispositivo hacer las mallas?
function PrismaModel.puede(): boolean
	return require(script.Parent.MineralEsculpido).tiene("Suerte bloque")
end

-- El «?» a trazos rectos, para cuando no hay mallas: { x, y, ancho, alto }.
local TRAZOS = { { -0.135, 0.19, 0.13, 0.13 }, { 0, 0.255, 0.4, 0.13 }, { 0.135, 0.13, 0.13, 0.22 }, { 0.035, 0.03, 0.2, 0.12 }, { 0, -0.045, 0.13, 0.12 }, { 0, -0.235, 0.145, 0.145 } }
local function reserva(nombre: string): { Pieza }
	local lista, k = {}, escala(nombre)
	local function pon(molde: string, size: Vector3, cf: CFrame, color: Color3, neon: boolean?)
		local part = Talla.make(molde)
		Talla.fit(part, size * k, cf.Rotation + cf.Position * k)
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		table.insert(lista, { part = part, offset = part.CFrame, paleta = { color, color:Lerp(WHITE, 0.3), 5 } })
	end
	if nombre == "bloque" then
		pon("Bisel", V(1, 1, 1), C(), RGB(244, 156, 24))
		for cara = 0, 3 do
			for _, t in TRAZOS do
				pon("Bloque", V(t[3], t[4], 0.12), A(0, cara * pi / 2, 0) * C(t[1], t[2], 0.51), RGB(238, 234, 250))
			end
		end
	elseif nombre == "arriba" or nombre == "abajo" then
		local y = if nombre == "arriba" then 0.39 else -0.39
		pon("Bisel", V(0.36, 0.36, 0.36), C(0.39, y, 0.39), RGB(176, 112, 34))
		pon("Diamante", V(0.17, 0.17, 0.05), C(0.4, y, 0.575), RGB(255, 226, 128), true)
		pon("Diamante", V(0.05, 0.17, 0.17), C(0.575, y, 0.4), RGB(255, 226, 128), true)
	elseif nombre == "chispa" then
		pon("Diamante", V(0.12, 0.3, 0.12), C(), WHITE, true)
	elseif string.sub(nombre, 1, 4) == "nido" then
		local claro = nombre == "nido2"
		pon("Roca", V(0.5, if claro then 0.36 else 0.46, 0.34), C(0, 0.17, 0.56), if claro then RGB(214, 150, 40) else RGB(66, 62, 88))
	end
	return lista
end

-- Copias de una figura en `base` (respecto al pie), listas para PrismaVisual: { part, base, fraction = su paleta }.
local function saca(parent: Instance, nombre: string, base: CFrame, sombra: boolean?)
	local out = {}
	for i, pieza in moldes[nombre] or reserva(nombre) do
		local part = if moldes[nombre] then pieza.part:Clone() else pieza.part
		part.Name = nombre .. i
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = sombra == true and i == 1
		part.Color = PrismaModel.color(0, pieza.paleta, 0)
		part.Parent = parent
		out[i] = { part = part, base = base * pieza.offset, fraction = pieza.paleta }
	end
	return out
end

local function grupo(parent: Instance, nombre: string): Model
	local model = Instance.new("Model")
	model.Name = nombre
	model.Parent = parent
	return model
end

------------------------------------------------------------------ MONTAJE
-- El bloque y sus cantoneras: tips[1] y los siguientes, como los mueve PrismaVisual. spec = { at, height, toward, hue,
-- keep }; foot = por dónde sube al nacer y se hunde al caer. De cada cantonera, las franjas 2, 4 y 6 dan el color de las
-- esquirlas que suelta: su estrella.
local function bloque(model: Model)
	local tips = {}
	local centro = C(CENTRO)
	local folder = grupo(model, "Bloque")
	local cuerpo = saca(folder, "bloque", centro, true)
	local bands = { cuerpo[2], cuerpo[1] } -- la luz va en la segunda: el cuerpo
	table.move(cuerpo, 3, #cuerpo, 3, bands)
	for etapa = 1, 3 do
		for _, grieta in saca(folder, "grietas" .. etapa, centro) do
			grieta.part:SetAttribute("Etapa", etapa)
			grieta.part.Transparency = 1
			table.insert(bands, grieta)
		end
	end
	tips[1] = { spec = { at = Vector3.zero, height = 6.3, toward = 0, hue = 0, keep = 3 }, foot = C(), bands = bands, model = folder }
	for i, c in PrismaModel.CANTONERAS do
		local giro = A(0, c.giro * pi / 2, 0)
		local at = CENTRO + giro * V(0.39, if c.arriba then 0.39 else -0.39, 0.39) * LADO
		local eje = at - V(0, 1.6, 0) -- gira por debajo de ella: así se vuelca hacia fuera del nido
		local dentro = grupo(model, "Cantonera" .. i)
		local piezas = saca(dentro, if c.arriba then "arriba" else "abajo", centro * giro)
		local estrella = piezas[2]
		tips[i + 1] = {
			spec = { at = eje, height = at.Y - 1.1, toward = math.atan2(at.Z, at.X), hue = c.giro / 4 + (if c.arriba then 0 else 0.12), keep = c.keep },
			foot = C(eje), bands = { [1] = piezas[1], [2] = estrella, [3] = piezas[3], [4] = estrella, [6] = estrella }, model = dentro,
		}
	end
	return tips
end

-- Hace el modelo completo en `origin` (el suelo, en el centro; el «?» de delante mira a +Z).
-- Devuelve model y las piezas que PrismaVisual mueve: tips[i] = { spec, foot, bands, model },
-- rocks[i] = { part, base, out }, cracks[i] y shards[i] = { part, ... }.
function PrismaModel.build(origin: CFrame)
	local model = Instance.new("Model")
	model.Name = "PrismaDeLaSuerte"
	local tips, rocks, cracks, shards = bloque(model), {}, {}, {}
	for i = 1, TROZOS do
		local a = pi * 2 * i / TROZOS
		local out = V(math.sin(a), 0, math.cos(a))
		for _, trozo in saca(model, "nido" .. (i * 2) % 3 + 1, A(0, a, 0), true) do
			table.insert(rocks, { part = trozo.part, out = out, base = trozo.base })
		end
		-- Grieta con luz en el suelo, entre este trozo y el siguiente: por aquí corre la onda de cada golpe.
		local b = a + pi / TROZOS
		local crack = Instance.new("Part")
		crack.Name = "Grieta" .. i
		crack.Anchored = true
		crack.CanCollide, crack.CanQuery, crack.CanTouch, crack.CastShadow = false, false, false, false
		crack.Size = V(1.5, 0.16, 0.16)
		crack.Material = Enum.Material.Neon
		crack.Color = PrismaModel.color(i / TROZOS, 0, 0)
		crack.Parent = model
		cracks[i] = { part = crack, hue = i / TROZOS, base = C(math.sin(b) * 2.1, 0.1, math.cos(b) * 2.1) * A(0, b - pi / 2, 0) }
	end
	for i = 1, 3 do
		local part = saca(model, "chispa", C())[1].part
		part.Color = PrismaModel.color(i / 3, 0.2, 0)
		shards[i] = { part = part, angle = pi * 2 * i / 3, height = 5.9 + i * 0.35 } -- por encima del bloque: no lo cruzan
	end
	for _, list in tips do
		for _, band in list.bands do
			band.part.CFrame = origin * band.base
		end
	end
	for _, list in { rocks, cracks } do
		for _, item in list do
			item.part.CFrame = origin * item.base
		end
	end
	for _, item in shards do
		item.part.CFrame = origin * A(0, item.angle, 0) * C(2.6, item.height, 0)
	end
	return { model = model, origin = origin, tips = tips, rocks = rocks, cracks = cracks, shards = shards }
end

-- Lo que se le nota al bloque en cada etapa además de las cantoneras: se rajan sus caras y su luz llega menos lejos.
-- golpe = el instante de un golpe: asoman ya las grietas de la etapa que viene.
function PrismaModel.gasta(model: Model, etapa: number, golpe: boolean?)
	local folder = model:FindFirstChild("Bloque")
	local grietas = if golpe then math.min(etapa + 1, 3) else etapa
	for _, d in if folder then folder:GetDescendants() else {} do
		if d:IsA("PointLight") then
			d.Range = 13 - 2 * etapa
		elseif d:GetAttribute("Etapa") then
			(d :: BasePart).Transparency = if d:GetAttribute("Etapa") == grietas then 0 else 1
		end
	end
end

-- Solo el bloque con sus cantoneras y un «?» casi de frente: para verlo pequeño (la cabecera de su ventana).
function PrismaModel.miniatura(): Model
	local model = Instance.new("Model")
	model.Name = "MiniaturaSuerte"
	local origin = A(0, 0.32, 0)
	local puestas = {}
	for i, tip in bloque(model) do
		for _, band in tip.bands do
			if not puestas[band] then -- a media escala: el marco de la ventana deja aire alrededor
				puestas[band] = true
				band.part.Size *= 0.5
				band.part.CFrame = origin * (band.base.Rotation + band.base.Position * 0.5)
			end
		end
		if i == 1 then
			model.PrimaryPart = tip.bands[2].part -- el encuadre se mide con su giro
		end
	end
	return model
end

return PrismaModel
