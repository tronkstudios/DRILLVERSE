-- CUERPO DEL MECA DE MINA AL PICAR: la cintura, el hombro, el antebrazo, el pistón y la broca de cada meca, y el
-- mineral de su mochila. MechaController.stepRigs ya anima el andar y la respiración de todos los mecas; esto se
-- pone encima al final de cada uno, solo en los de mina, y solo mientras pican (con un peso de 0 a 1, sin saltos).
--
-- El tuyo sabe dónde pica porque se lo dice MecaMinaController. El de los demás lo lee de su modelo: el servidor
-- pone Pica (el punto) y PicaN (un contador) en cada golpe bueno. Así todos ven la broca tocar la misma roca.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalogo = require(Shared.Mecha.MecaCatalogo)
local Contacto = require(script.Parent.MecaMinaContacto)

local Cuerpo = {}

local PICAR, SUELTO = 34, 2.5 -- radianes por segundo de la broca: picando y en reposo
local ENTRA, SALE = 0.1, 0.24 -- segundos que tarda el brazo en ponerse a picar y en volver
local ESPERA = 0.6 -- segundos sin golpes para dar por acabado el picado de otro jugador
local PERIODO = 1 / Catalogo.RITMO

local cuerpos = setmetatable({}, { __mode = "k" }) -- [Model] = lo que hace falta para moverlo

local function brazo(rig, lado: string, giro: string, z: number)
	local hombro, codo = rig["Shoulder" .. lado], rig["Elbow" .. lado]
	if not hombro or not codo then
		return nil
	end
	for _, spin in rig.spins do
		if spin.motor.Name == giro then
			return { hombro = hombro, codo = codo, spin = spin, sentido = z, medidas = nil, h = 0 }
		end
	end
	return nil
end

-- Medidas del brazo sacadas de los motores en reposo y de los atributos del modelo.
local function medir(model: Model, rig, b): Contacto.Medidas
	local w, h, c = rig.waist, b.hombro, b.codo
	return {
		cintura = rig.w0,
		torso = w.C1:Inverse() * h.c0,
		brazo = h.motor.C1:Inverse() * c.c0,
		base = model:GetAttribute("BrocaBase") or 3.1,
		largo = model:GetAttribute("Broca") or 4.4,
		piston = model:GetAttribute("Piston") or 2.8,
	}
end

local function preparar(model: Model, rig)
	local m = cuerpos[model]
	if m and m.rig == rig then
		return m
	end
	if not rig.waist or not rig.w0 then
		return nil
	end
	local brazos = {}
	for _, dato in { { "R", "DrillSpin", 1 }, { "L", "DrillSpin2", -1 } } do
		local b = brazo(rig, dato[1], dato[2], dato[3])
		if b then
			b.medidas = medir(model, rig, b)
			table.insert(brazos, b)
		end
	end
	if #brazos == 0 then
		return nil
	end
	local menas = {}
	local tolva = model:FindFirstChild("Tolva")
	for _, p in tolva and tolva:GetChildren() or {} do
		if p:IsA("BasePart") and p.Name == "Mena" then
			table.insert(menas, { pieza = p, desde = p:GetAttribute("Desde") or 0, talla = p.Size, en = -10, puesta = false })
		end
	end
	m = {
		rig = rig, brazos = brazos, menas = menas, peso = 0, giro = 0, inclina = 0, vuelta = 0, rapidez = SUELTO,
		punto = nil, meta = nil, golpe = -10, activo = false, mio = false,
		cuenta = model:GetAttribute("PicaN"), falta = math.huge, fuera = 0, carga = nil,
	}
	cuerpos[model] = m
	return m
end

local function acerca(actual: number, meta: number, dt: number, k: number): number
	return actual + (meta - actual) * (1 - math.exp(-dt * k))
end

------------------------------------------------------------------ lo que pide el controlador para tu meca
-- punto = dónde pica (nil = suelta). El meca lleva el brazo hasta ahí solo.
function Cuerpo.apuntar(model: Model, punto: Vector3?)
	local m = cuerpos[model]
	if m then
		m.mio = true
		m.meta = punto or m.meta
		m.activo = punto ~= nil
	end
end

function Cuerpo.golpe(model: Model, ahora: number)
	local m = cuerpos[model]
	if m then
		m.golpe = ahora
	end
end

-- ¿Está la punta en la roca? (medido con la postura de verdad del último fotograma)
function Cuerpo.toca(model: Model): boolean
	local m = cuerpos[model]
	return m ~= nil and m.activo and m.peso >= 1 and m.falta < 0.35 and m.fuera < 0.12
end

function Cuerpo.medidas(model: Model): Contacto.Medidas?
	local m = cuerpos[model]
	return m and m.brazos[1].medidas or nil
end

-- Marco del codo derecho ahora mismo (en reposo de brazo): desde aquí se mira la roca.
function Cuerpo.codo(model: Model): Vector3?
	local m = cuerpos[model]
	local base = model.PrimaryPart
	return m and base and Contacto.marcoCodo(base.CFrame * m.brazos[1].medidas.cintura, m.brazos[1].medidas, 0).Position or nil
end

-- Mochila llena por fuera: parte de 0 a 1. En el tuyo la pone el controlador; en los demás, el atributo Carga.
function Cuerpo.carga(model: Model, parte: number)
	local m = cuerpos[model]
	if m then
		m.carga = parte
	end
end

------------------------------------------------------------------ cada fotograma
local function mochila(m, parte: number, ahora: number)
	for _, x in m.menas do
		local puesta = parte > 0 and parte >= x.desde
		if puesta ~= x.puesta then
			x.puesta = puesta
			x.en = if puesta and m.vista then ahora else -10
			x.pieza.Transparency = if puesta then 0 else 1
			x.pieza.Size = x.talla
		end
		-- Botecito al caer: sale pequeña, se pasa un poco y se queda en su tamaño.
		local t = (ahora - x.en) / 0.28
		if t >= 0 and t < 1 then
			x.pieza.Size = x.talla * (0.35 + 0.65 * t + 0.35 * math.sin(math.pi * t))
		elseif x.en > 0 then
			x.en = -10
			x.pieza.Size = x.talla
		end
	end
	m.vista = true
end

local function mover(model: Model, m, dt: number, ahora: number)
	local rig = m.rig
	local base = (model.PrimaryPart :: BasePart).CFrame
	local w = m.peso * m.peso * (3 - 2 * m.peso)
	local punto = m.punto
	local fase = (ahora - m.golpe) / PERIODO
	local golpeo = math.max(0, 1 - math.abs(ahora - m.golpe) / 0.12) -- tirón corto del cuerpo en cada golpe

	-- La cintura adelanta el hombro. Con dos brocas, a medias entre las dos.
	local giro, inclina = 0, 0
	local hombros = {}
	for i, b in m.brazos do
		local g, l, h = Contacto.ayuda(base, b.medidas, punto)
		giro += g / #m.brazos
		inclina += l / #m.brazos
		hombros[i] = h
	end
	m.giro = acerca(m.giro, giro, dt, 14)
	m.inclina = acerca(m.inclina, inclina, dt, 14)
	local cuerpoGiro = (m.giro + (if #m.brazos == 1 then 0.05 * golpeo else 0)) * w
	rig.waist.C0 = rig.waist.C0 * CFrame.Angles((m.inclina - 0.035 * golpeo) * w, cuerpoGiro, 0)

	local torso = base * rig.waist.C0
	m.falta, m.fuera = 0, 0
	for i, b in m.brazos do
		local k = b.medidas
		b.h = acerca(b.h, hombros[i], dt, 16)
		-- Con dos brocas, cuando una golpea la otra está atrás.
		local suya = if i == 1 then fase else (fase + 0.5) % 1
		local hunde = Contacto.vaiven(if fase > 1.4 then 1 else suya)
		local codo = Contacto.marcoCodo(torso, k, b.h)
		local a = Contacto.resolver(codo, k.base, k.largo, k.piston, punto, hunde)
		b.hombro.motor.C0 = b.hombro.motor.C0:Lerp(b.hombro.c0 * CFrame.Angles(b.h, 0, 0), w)
		b.codo.motor.C0 = b.codo.motor.C0:Lerp(b.codo.c0 * Contacto.giroCodo(b.h, a.yaw, a.pitch), w)
		b.salida = a.salida * w
		if i == 1 then
			local lleno = Contacto.resolver(codo, k.base, k.largo, k.piston, punto, 0)
			m.falta, m.fuera = lleno.falta, lleno.fuera
		end
	end
end

-- Lo llama MechaController.stepRigs al final de cada meca de mina, con todo lo demás ya colocado.
function Cuerpo.paso(model: Model, rig, dt: number, ahora: number)
	local m = preparar(model, rig)
	if not m then
		return
	end
	-- El de los demás: cada vez que sube PicaN ha dado un golpe en Pica.
	if not m.mio then
		local cuenta = model:GetAttribute("PicaN")
		if cuenta ~= m.cuenta then
			m.cuenta = cuenta
			local punto = model:GetAttribute("Pica")
			if typeof(punto) == "Vector3" then
				m.meta, m.golpe = punto, ahora
			end
		end
		m.activo = m.meta ~= nil and ahora - m.golpe < ESPERA
	end
	m.peso = math.clamp(m.peso + (if m.activo then dt / ENTRA else -dt / SALE), 0, 1)
	for _, b in m.brazos do
		b.salida = 0
	end
	if m.meta and m.peso > 0 then
		-- El blanco se desliza de una roca a la siguiente en vez de saltar.
		if not m.punto or m.peso <= dt / ENTRA then
			m.punto = m.meta
		else
			m.punto = m.punto:Lerp(m.meta, 1 - math.exp(-dt * 24))
		end
		mover(model, m, dt, ahora)
	else
		m.punto = nil
		m.falta, m.fuera = math.huge, 0
	end
	-- La broca coge velocidad enseguida y se frena poco a poco al soltar.
	m.rapidez = acerca(m.rapidez, if m.activo then PICAR else SUELTO, dt, if m.activo then 16 else 3)
	m.vuelta = (m.vuelta + dt * m.rapidez) % (math.pi * 2)
	for _, b in m.brazos do
		b.spin.motor.C0 = b.spin.c0 * CFrame.new(0, 0, -b.salida) * CFrame.Angles(0, 0, m.vuelta * b.sentido)
	end
	mochila(m, m.carga or model:GetAttribute("Carga") or 0, ahora)
end

return Cuerpo
