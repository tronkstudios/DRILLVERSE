-- Los fragmentos que saltan de una roca: tallados (Roca, Cristal o Ala, los moldes de Talla), nunca cubos.
-- No usan la física del motor: un solo bucle los mueve todos y salen de una reserva con el tope de RockFeel.
--   suelta{ posicion, piedra, mineral, trozo, cuantos, fuerza, suelo, hacia, talla, radio, corona, vida }
--     trozo   receta de FxPaleta.MATERIAL[x].trozo      hacia   vector al que tienden
--     radio   salen del borde de un círculo, hacia fuera (una etapa)
--     corona  salen en abanico hacia arriba, apuntando a donde van (una drusa)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Talla = require(Shared.Talla)
local FxFondo = require(script.Parent.FxFondo)
local RockFeel = require(script.Parent.RockFeel)

local FxTrozos = {}

local BLANCO = Color3.new(1, 1, 1)
local azar = Random.new()

type Trozo = {
	pieza: BasePart, molde: string, posicion: Vector3, vel: Vector3, giro: CFrame, vueltas: Vector3, talla: Vector3,
	edad: number, paso: number, vida: number, suelo: number, cae: number, bota: number,
}
local vivos: { Trozo } = {}
local libres: { [string]: { BasePart } } = {}
local piezas: { BasePart } = {}
local sitios: { CFrame } = {}

local function crea(molde: string): BasePart
	local p = Talla.make(molde)
	if not Talla.has(molde) then -- sin moldes en el lugar: una cuña, que tampoco es un cubo
		(p :: any).Shape = if molde == "Ala" then Enum.PartType.Wedge else Enum.PartType.CornerWedge
	end
	p.Name = "Trozo"
	return FxFondo.pieza(p)
end

local function toma(molde: string): BasePart
	local lista = libres[molde]
	local p = lista and table.remove(lista)
	return if p and p.Parent then p else crea(molde)
end

local function guarda(t: Trozo)
	t.pieza.Transparency = 1
	t.pieza.CFrame = FxFondo.FUERA
	local lista = libres[t.molde]
	if not lista then
		lista = {}
		libres[t.molde] = lista
	end
	table.insert(lista, t.pieza)
end

function FxTrozos.suelta(o: any)
	local receta = o.trozo
	local tope = RockFeel.limits().chips
	local n = RockFeel.count(o.cuantos)
	local fuerza, talla = o.fuerza, o.talla or 0.42
	local hacia = if o.hacia and o.hacia.Magnitude > 0.1 then o.hacia.Unit * fuerza * 0.8 else Vector3.zero
	local vuelta = azar:NextNumber(0, 6.28)
	for i = 1, n do
		if #vivos >= tope then
			return
		end
		local mineral = azar:NextNumber() < receta.mineral
		local p = toma(receta.molde)
		local m = talla * azar:NextNumber(0.6, 1.35)
		local size = Vector3.new(m * azar:NextNumber(0.75, 1.15), m * receta.alarga * azar:NextNumber(0.85, 1.25), m * (receta.fino or 1) * azar:NextNumber(0.75, 1.1))
		p.Size = size
		p.Material = if mineral and receta.neon then Enum.Material.Neon else receta.material
		p.Color = (if mineral then o.mineral else receta.color or o.piedra):Lerp(BLANCO, azar:NextNumber(0, 0.2))
		p.Transparency = receta.alfa or 0
		local a = vuelta + i / n * 6.28
		local fuera = Vector3.new(math.cos(a), 0, math.sin(a))
		local donde, vel, giro, vueltas = o.posicion, nil :: any, nil :: any, nil :: any
		if o.corona then
			vel = (fuera * 0.62 + Vector3.new(0, 1.15, 0)) * fuerza * azar:NextNumber(0.85, 1.1)
			donde += fuera * (o.radio or 0.6)
			giro = CFrame.lookAt(Vector3.zero, vel) * CFrame.Angles(-math.pi / 2, 0, 0)
			vueltas = Vector3.zero
		else
			vel = hacia + Vector3.new(azar:NextNumber(-1, 1), azar:NextNumber(0.5, 1.5), azar:NextNumber(-1, 1)) * fuerza
			if o.radio then
				donde += fuera * o.radio * azar:NextNumber(0.7, 1)
				vel += fuera * fuerza * 0.7
			end
			giro = CFrame.Angles(azar:NextNumber(0, 6.28), azar:NextNumber(0, 6.28), 0)
			vueltas = Vector3.new(azar:NextNumber(-16, 16), azar:NextNumber(-16, 16), azar:NextNumber(-16, 16))
		end
		table.insert(vivos, {
			pieza = p, molde = receta.molde, posicion = donde, vel = vel, giro = giro, vueltas = vueltas, talla = size,
			edad = 0, paso = 4, vida = (o.vida or 1) * azar:NextNumber(0.7, 1.25), suelo = o.suelo + math.min(size.X, size.Y, size.Z) / 2,
			cae = o.cae or receta.cae, bota = receta.bota,
		})
	end
end

local function mueve(dt: number)
	if #vivos == 0 then
		return
	end
	table.clear(piezas)
	table.clear(sitios)
	for i = #vivos, 1, -1 do
		local t = vivos[i]
		t.edad += dt
		if t.edad >= t.vida or not t.pieza.Parent then
			if t.pieza.Parent then
				guarda(t)
			end
			vivos[i] = vivos[#vivos]
			vivos[#vivos] = nil
			continue
		end
		local vel = t.vel - Vector3.new(0, t.cae * dt, 0)
		local donde = t.posicion + vel * dt
		if donde.Y < t.suelo and vel.Y < 0 then
			donde = Vector3.new(donde.X, t.suelo, donde.Z)
			vel = Vector3.new(vel.X * 0.6, -vel.Y * t.bota, vel.Z * 0.6)
			t.vueltas *= 0.55
			if math.abs(vel.Y) < 3 then
				vel = Vector3.new(vel.X * 0.5, 0, vel.Z * 0.5)
				t.vueltas = Vector3.zero
			end
		end
		t.vel, t.posicion = vel, donde
		if t.vueltas ~= Vector3.zero then
			local g = t.vueltas * dt
			t.giro *= CFrame.Angles(g.X, g.Y, g.Z)
		end
		-- Al final encogen en vez de desaparecer de golpe: en cuatro pasos, que cambiar el tamaño de una talla cuesta.
		local paso = math.ceil((t.vida - t.edad) / (t.vida * 0.3) * 4)
		if paso < t.paso then
			t.paso = paso
			t.pieza.Size = t.talla * (math.max(paso, 0.4) / 4.4)
		end
		table.insert(piezas, t.pieza)
		table.insert(sitios, CFrame.new(donde) * t.giro)
	end
	workspace:BulkMoveTo(piezas, sitios, Enum.BulkMoveMode.FireCFrameChanged)
end
FxTrozos.paso = mueve

function FxTrozos.vivos(): number
	return #vivos
end

local empezado = false
function FxTrozos.start()
	if empezado then
		return
	end
	empezado = true
	FxFondo.cada("Trozos", mueve)
	-- Unos cuantos de cada molde, para que la primera rotura no los tenga que hacer.
	task.spawn(function()
		for molde, n in { Roca = 14, Cristal = 10, Ala = 8 } do
			libres[molde] = libres[molde] or {}
			for _ = 1, n do
				local p = crea(molde)
				p.Transparency = 1
				table.insert(libres[molde], p)
			end
			task.wait()
		end
	end)
end

return FxTrozos
