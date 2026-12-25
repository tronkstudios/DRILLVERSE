-- EL MECA EN 3D DEL HANGAR: lo construye (Shared.Mecha.MecaModelos), lo enseña en el visor de la ventana y reparte sus
-- piezas en tandas para montarlo a la vista. Lo usan la ventana (HangarVentana) y la plataforma (HangarPlataforma).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local TweenService = game:GetService("TweenService")
local MecaModelos = require(Shared.Mecha.MecaModelos)
local Theme = require(script.Parent.Theme)

local Modelo = {}

-- En el hangar el meca no suelta humo, ni suena, ni alumbra: solo se enseña.
local SOBRA = { ParticleEmitter = true, Sound = true, Trail = true, Beam = true, PointLight = true, SpotLight = true, SurfaceLight = true }

function Modelo.construir(id: any, pintura: number?): Model?
	local bien, modelo = pcall(MecaModelos.construir, id, { pintura = pintura })
	if not bien then
		warn("[Hangar] no se ha podido construir el meca " .. tostring(id) .. ": " .. tostring(modelo))
		return nil
	end
	for _, d in modelo:GetDescendants() do
		if SOBRA[d.ClassName] then
			d:Destroy()
		end
	end
	return modelo
end

------------------------------------------------------------------ MONTAJE
-- Reparte las piezas por grupos (MecaModelos.GRUPOS: piernas, cuerpo...) y, dentro de cada uno, de abajo arriba en tres
-- tandas. Las que faltan se ven como un plano azul transparente.
local TANDAS, PLANO = 3, Color3.fromRGB(96, 180, 255)
local ENTRA = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
function Modelo.montaje(modelo: Model): any
	local porGrupo: { [string]: { BasePart } } = {}
	for _, p in modelo:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.95 then
			local grupo = p:GetAttribute("Grupo") or "cuerpo"
			porGrupo[grupo] = porGrupo[grupo] or {}
			table.insert(porGrupo[grupo], p)
		end
	end
	local tandas = {}
	for _, grupo in MecaModelos.GRUPOS do
		local piezas = porGrupo[grupo]
		if piezas then
			table.sort(piezas, function(a, b)
				return a.Position.Y < b.Position.Y
			end)
			local cuantas = math.min(TANDAS, #piezas)
			for i = 1, cuantas do
				local tanda = { grupo = grupo, piezas = {} }
				for n = (i - 1) * #piezas // cuantas + 1, i * #piezas // cuantas do
					local p = piezas[n]
					table.insert(tanda.piezas, { pieza = p, color = p.Color, transparencia = p.Transparency, material = p.Material, tam = p.Size })
					p.Color, p.Transparency, p.Material = PLANO, 0.86, Enum.Material.SmoothPlastic
				end
				table.insert(tandas, tanda)
			end
		end
	end
	local obra = { total = #tandas, puestas = 0 }
	-- parte = 0 a 1. Pone las tandas que toquen y devuelve las nuevas: { grupo, indice, centro }.
	function obra.poner(parte: number, animada: boolean?): { any }
		local nuevas = {}
		local toca = math.clamp(math.floor(parte * #tandas + 0.001), 0, #tandas)
		while obra.puestas < toca do
			obra.puestas += 1
			local tanda = tandas[obra.puestas]
			for _, q in tanda.piezas do
				local p = q.pieza
				p.Color, p.Material, p.Transparency = q.color, q.material, q.transparencia
				if animada and not Theme.reducedMotion() then
					p.Size = q.tam * 1.3
					TweenService:Create(p, ENTRA, { Size = q.tam }):Play()
				else
					p.Size = q.tam
				end
			end
			local ultima = tanda.piezas[#tanda.piezas]
			table.insert(nuevas, { grupo = tanda.grupo, indice = obra.puestas, centro = ultima and ultima.pieza.Position })
		end
		return nuevas
	end
	return obra
end

------------------------------------------------------------------ VISOR
-- Un ViewportFrame con un solo modelo dentro, sobre una peana. La cámara se aleja lo justo para que quepa entero, sea
-- el marco ancho o alto.
local LENTE, PICADO = 32, math.rad(-9)
function Modelo.visor(padre: Instance, props: { [string]: any }): any
	local marco = Instance.new("ViewportFrame")
	marco.Name = "Visor"
	marco.BackgroundTransparency = 1
	marco.BorderSizePixel = 0
	marco.Ambient = Color3.fromRGB(150, 156, 184)
	marco.LightColor = Color3.fromRGB(255, 248, 232)
	marco.LightDirection = Vector3.new(-0.7, -1, 0.9) -- de arriba y de frente: el meca mira a -Z
	for clave, valor in props do
		(marco :: any)[clave] = valor
	end
	local camara = Instance.new("Camera")
	camara.FieldOfView = LENTE
	camara.Parent = marco
	marco.CurrentCamera = camara
	for i, disco in { { 0.5, 11.4, Color3.fromRGB(235, 165, 30) }, { 0.6, 10.8, Color3.fromRGB(30, 48, 88) } } do
		local peana = Instance.new("Part")
		peana.Name = "Peana" .. i
		peana.Shape = Enum.PartType.Cylinder
		peana.Material = Enum.Material.SmoothPlastic
		peana.Anchored = true
		peana.Size = Vector3.new(disco[1], disco[2], disco[2])
		peana.CFrame = CFrame.new(0, -0.32, 0) * CFrame.Angles(0, 0, math.pi / 2)
		peana.Color = disco[3]
		peana.Parent = marco
	end
	marco.Parent = padre

	local visor = { marco = marco, modelo = nil :: Model?, obra = nil :: any }
	local centro, ancho, alto = Vector3.new(0, 5.5, 0), 6, 11
	local clave = nil
	-- Cambia el modelo solo si cambia el meca, su pintura o si está en obra: cobrar monedas no lo rehace.
	function visor.poner(id: any, pintura: number?, enObra: boolean?)
		local nueva = tostring(id) .. ":" .. (pintura or 1) .. (if enObra then ":obra" else "")
		if nueva == clave then
			return
		end
		clave = nueva
		if visor.modelo then
			visor.modelo:Destroy()
		end
		visor.modelo, visor.obra = Modelo.construir(id, pintura), nil
		if not visor.modelo then
			return
		end
		visor.modelo.Parent = marco
		if enObra then
			visor.obra = Modelo.montaje(visor.modelo)
		else
			MecaModelos.postura(visor.modelo, "guardia", 0, true)
		end
		local caja, tam = visor.modelo:GetBoundingBox()
		centro = Vector3.new(0, caja.Position.Y, 0)
		ancho, alto = math.max(math.sqrt(tam.X * tam.X + tam.Z * tam.Z) / 2, 5.7), tam.Y
	end
	function visor.mirar(angulo: number)
		local hueco = marco.AbsoluteSize
		local aspecto = if hueco.Y > 0 then hueco.X / hueco.Y else 1
		local medioV = math.tan(math.rad(LENTE / 2))
		local lejos = math.max(alto / 2 / medioV + ancho * 0.8, ancho / math.sin(math.atan(medioV * aspecto))) * 1.04
		local ojo = centro - (CFrame.Angles(0, math.pi + angulo, 0) * CFrame.Angles(PICADO, 0, 0)).LookVector * lejos
		camara.CFrame = CFrame.lookAt(ojo, centro)
	end
	return visor
end

return Modelo
