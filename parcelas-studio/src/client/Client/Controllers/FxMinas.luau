-- La mina por capas, vista: el suelo cruje, se quiebra y cae; aterrizas en una nube de polvo y brotan las rocas
-- de la capa nueva. Escucha Shared/CapaEventos (lo lanza el integrador con lo que dice el servidor) y aquí solo se
-- dibuja: la caída, los atributos y las rocas no son de este módulo.
--   capa_agotada   el suelo se raja desde el centro, asoma la luz de abajo y saltan piedrecitas
--   suelo_roto     losas irregulares que ceden del centro hacia fuera, se inclinan y caen (sustituyen a las de reserva)
--   capa_llegada   tus pies: aro de polvo, cascotes y una sacudida corta
--   capa_lista     cada roca brota con su puñado de polvo; las raras, además, con un guiño de su color
--   capa_fondo     la fila vuelve entera: un sello dorado en el suelo
--   capa_reinicio  la mina vacía vuelve arriba: solo polvo
-- También Fx.lanza("quiebra", centro, { radio, color, piedra, dura, caida }) y Fx.lanza("aterriza", punto, {...}).
-- Con «reducir movimiento»: ni losas volando ni sacudida; el suelo se raja, se levanta polvo y ya está.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Looks = require(Shared.MineralLooks)
local Talla = require(Shared.Talla)
local FxFondo = require(script.Parent.FxFondo)
local FxGrietas = require(script.Parent.FxGrietas)
local FxPaleta = require(script.Parent.FxPaleta)
local FxTrozos = require(script.Parent.FxTrozos)
local RockFeel = require(script.Parent.RockFeel)

local FxMinas = {}

local ARRIBA = Vector3.yAxis
local LADOS = { 3, 4, 5 } -- losas por lado, por calidad (9, 16 o 25 en total)
local GROSOR = 2.4
local BROTES = { 6, 10, 14 } -- rocas que brotan con efecto, las más cercanas
local GRAVEDAD = 150
local azar = Random.new()

------------------------------------------------------------------ COLORES
-- Piedra y luz de una capa: la luz es la del mejor mineral que asoma a esa hondura.
function FxMinas.colores(parcela: any, nivel: number): (Color3, Color3)
	local campo = Fields[parcela]
	if not campo then
		return Color3.fromRGB(126, 118, 120), FxPaleta.COLOR.oro
	end
	local mejor = campo.rocks[math.clamp(math.ceil(nivel * #campo.rocks / 6), 1, #campo.rocks)]
	return campo.stone, FxPaleta.energia(mejor.color)
end

------------------------------------------------------------------ LOSAS
local losas: { BasePart } = {}
local ocupadas = false

local function losa(i: number): BasePart
	local p = losas[i]
	if not p or not p.Parent then
		p = Talla.make("Roca")
		if not Talla.has("Roca") then
			(p :: any).Shape = if i % 2 == 0 then Enum.PartType.Wedge else Enum.PartType.CornerWedge
		end
		p.Name = "Losa"
		FxFondo.pieza(p)
		p.Transparency = 1
		losas[i] = p
	end
	return p
end

-- Plan de la caída, sin pantalla: { sitio, espera, vuelco, eje, talla } de cada losa. Las del centro ceden antes.
function FxMinas.plan(radio: number, lados: number): { any }
	local lista = {}
	local celda = radio * 2 / lados
	for x = 1, lados do
		for z = 1, lados do
			local px = -radio + (x - 0.5) * celda
			local pz = -radio + (z - 0.5) * celda
			local lejos = math.sqrt(px * px + pz * pz) / radio
			local eje = Vector3.new(-pz, 0, px)
			table.insert(lista, {
				sitio = Vector3.new(px + azar:NextNumber(-0.08, 0.08) * celda, 0, pz + azar:NextNumber(-0.08, 0.08) * celda),
				espera = math.max(lejos * 0.42 + azar:NextNumber(-0.05, 0.08), 0),
				-- Se inclina hacia el centro, que es el lado que se queda sin apoyo.
				eje = if eje.Magnitude > 0.1 then eje.Unit else Vector3.xAxis,
				vuelco = azar:NextNumber(0.7, 1.7),
				talla = Vector3.new(celda * azar:NextNumber(1.02, 1.2), GROSOR * azar:NextNumber(0.8, 1.35), celda * azar:NextNumber(1.02, 1.2)),
				gira = azar:NextNumber(0, 6.28),
			})
		end
	end
	return lista
end

-- ¿Hay suelo de esa capa en ese punto? La esquina de la escalera no se rompe: de ahí no cae nada.
local function haySuelo(suelos: { BasePart }?, x: number, z: number): boolean
	for _, p in suelos or {} do
		local d = p.CFrame:PointToObjectSpace(Vector3.new(x, p.Position.Y, z))
		if math.abs(d.X) <= p.Size.X / 2 and math.abs(d.Z) <= p.Size.Z / 2 then
			return true
		end
	end
	return not suelos or #suelos == 0
end

local function caenLosas(centro: Vector3, radio: number, piedra: Color3, material: Enum.Material, caida: number, clase: number, suelos: { BasePart }?)
	if ocupadas then
		return
	end
	ocupadas = true
	local plan = {}
	for _, l in FxMinas.plan(radio, LADOS[RockFeel.tier()]) do
		if haySuelo(suelos, centro.X + l.sitio.X, centro.Z + l.sitio.Z) then
			table.insert(plan, l)
		end
	end
	local piezas, sitios = {}, {}
	for i, l in plan do
		local p = losa(i)
		p.Size = l.talla
		p.Color = piedra:Lerp(Color3.new(0, 0, 0), azar:NextNumber(0, 0.22))
		p.Material = material
		p.Transparency = 0
		piezas[i] = p
		l.base = CFrame.new(centro + l.sitio - ARRIBA * (l.talla.Y * 0.5)) * CFrame.Angles(0, l.gira, 0)
		sitios[i] = l.base
	end
	workspace:BulkMoveTo(piezas, sitios, Enum.BulkMoveMode.FireCFrameChanged)
	local fondo = -(caida + GROSOR * 1.5)
	local dura = 1.5
	FxFondo.anima(dura, function(u)
		local s = u * dura
		for i, l in plan do
			local t = s - l.espera
			if t <= 0 then
				-- Antes de ceder tiembla en el sitio.
				local tiembla = math.max(1 + t * 6, 0) * 0.12
				sitios[i] = l.base + Vector3.new(0, math.sin(s * 70 + i) * tiembla, 0)
			else
				local y = -(3 * t + 0.5 * GRAVEDAD * t * t)
				if y < fondo then
					y = fondo - (t * 2) -- ya ha tocado la capa de abajo: se hunde en ella
					if not l.llego then
						l.llego = true
						local donde = l.base.Position + ARRIBA * (GROSOR * 0.5 - caida + 0.2)
						if i % 2 == 1 then
							FxFondo.emite("polvo_lento", donde, ARRIBA, l.polvo, 4, clase, 2.8, 1.6)
						end
					end
				end
				sitios[i] = CFrame.new(l.base.Position + ARRIBA * y) * CFrame.fromAxisAngle(l.eje, l.vuelco * math.min(t * 1.6, 1)) * l.base.Rotation
			end
		end
		workspace:BulkMoveTo(piezas, sitios, Enum.BulkMoveMode.FireCFrameChanged)
	end, function()
		for i, p in piezas do
			p.Transparency = 1
			sitios[i] = FxFondo.FUERA
		end
		workspace:BulkMoveTo(piezas, sitios, Enum.BulkMoveMode.FireCFrameChanged)
		ocupadas = false
	end)
	local polvo = FxPaleta.polvo(piedra, 3)
	for _, l in plan do
		l.polvo = polvo
	end
end

------------------------------------------------------------------ MOMENTOS
-- El suelo cruje: se raja, asoma la luz y saltan piedrecitas cada vez más seguidas.
function FxMinas.cruje(centro: Vector3, radio: number, piedra: Color3, luz: Color3, dura: number, clase: number)
	FxGrietas.raja(centro + ARRIBA * 0.08, radio, luz, dura + 0.12, clase, nil)
	local polvo = FxPaleta.polvo(piedra, 3)
	local veces = if RockFeel.reducedMotion() then 2 else 5
	for i = 1, veces do
		FxFondo.luego(dura * (i / veces) ^ 0.7 * 0.95, function()
			local a, r = azar:NextNumber(0, 6.28), radio * azar:NextNumber(0.12, 0.7)
			local donde = centro + Vector3.new(math.cos(a) * r, 0.2, math.sin(a) * r)
			FxFondo.emite("vapor", donde, ARRIBA, polvo, 3 + i, clase, 1.4, 1.2)
			if not RockFeel.reducedMotion() then
				FxTrozos.suelta({
					posicion = donde, piedra = piedra, mineral = luz, trozo = FxPaleta.MATERIAL.stone.trozo, cuantos = 2 + i, fuerza = 9 + 2 * i,
					talla = 0.45, suelo = centro.Y, vida = 0.8,
				})
			end
		end)
	end
end

-- El suelo cede ahora.
function FxMinas.quiebra(centro: Vector3, datos: any)
	local clase = datos.clase or FxFondo.MIO
	if not FxFondo.seVe(centro, clase, 220) and FxFondo.distancia(centro) > (datos.radio or 20) * 2 then
		return
	end
	local radio, piedra = datos.radio or 20, datos.piedra or Color3.fromRGB(126, 118, 120)
	local luz = FxPaleta.energia(datos.color or FxPaleta.COLOR.oro)
	local caida = datos.caida or 12
	local polvo = FxPaleta.polvo(piedra, 3)
	if not RockFeel.reducedMotion() then
		caenLosas(centro, radio, piedra, datos.material or Enum.Material.Slate, caida, clase, datos.suelos)
	end
	-- Donde estás tú (o el centro): el soplo de aire que sube al abrirse el hueco.
	local aqui = datos.aqui or centro
	FxFondo.emite("onda_polvo", aqui + ARRIBA * 0.3, nil, polvo, 1, clase, 2)
	FxFondo.emite("vapor", aqui, ARRIBA, polvo, 9, clase, 2, 1.5, 40)
	FxFondo.emite("mota", aqui + ARRIBA * 1.5, ARRIBA, luz, 12, clase, 1.4, 1.6, 80)
	for i = 1, ({ 3, 5, 8 })[RockFeel.tier()] do
		local a = i * 2.39996
		local r = radio * math.sqrt(i / 8) * 0.85
		FxFondo.luego(0.05 + i * 0.05, FxFondo.emite, "polvo_lento", centro + Vector3.new(math.cos(a) * r, 0.5, math.sin(a) * r), ARRIBA, polvo, 4, clase, 2.8, 1.4)
	end
end

-- Llegas a la capa nueva.
function FxMinas.aterriza(pies: Vector3, datos: any)
	local clase = datos.clase or FxFondo.MIO
	local piedra = datos.piedra or Color3.fromRGB(126, 118, 120)
	local polvo = FxPaleta.polvo(piedra, 2)
	local fuerza = datos.fuerza or 1
	FxFondo.emite("onda_polvo", pies + ARRIBA * 0.2, nil, polvo, 1, clase, if fuerza > 1.2 then 1.4 else 1)
	FxFondo.emite("polvo", pies + ARRIBA * 0.3, ARRIBA, polvo, 9 * fuerza, clase, 1.4, 1.2, 80)
	if datos.color then
		FxFondo.emite("onda", pies + ARRIBA * 0.15, nil, FxPaleta.energia(datos.color), 1, clase, 0.7)
	end
	if not RockFeel.reducedMotion() then
		FxTrozos.suelta({
			posicion = pies + ARRIBA * 0.3, piedra = piedra, mineral = datos.color or piedra, trozo = FxPaleta.MATERIAL.stone.trozo,
			cuantos = 7 * fuerza, fuerza = 11, talla = 0.36, radio = 1.4, suelo = pies.Y, vida = 0.7,
		})
	end
end

-- Las rocas de la capa brotan: las más cercanas primero. Solo las de la fila (atributo Fila): ni las que ponen
-- otros un rato (gigantes, perlas...) ni el Prisma de otro jugador.
local brotadas: { [number]: number } = {}
function FxMinas.brotan(parcela: number, nivel: number, centro: Vector3, clase: number, veces: number?)
	local ahora = FxFondo.ahora()
	if ahora - (brotadas[parcela] or -10) < 1.5 then
		return
	end
	local camara = workspace.CurrentCamera
	local ojo = if camara then camara.CFrame.Position else centro
	local lista = {}
	for _, roca in CollectionService:GetTagged("Rock") do
		if roca:IsA("BasePart") and roca:GetAttribute("FieldId") == parcela and roca:GetAttribute("Fila") == nivel then
			local lejos = (roca.Position - ojo).Magnitude
			if lejos < 90 then
				table.insert(lista, { roca = roca, lejos = lejos })
			end
		end
	end
	if #lista > 0 then
		brotadas[parcela] = ahora
	elseif veces and veces > 0 then -- las rocas pueden tardar un pelín más que el aviso
		FxFondo.luego(0.25, FxMinas.brotan, parcela, nivel, centro, clase, veces - 1)
	end
	table.sort(lista, function(a, b)
		return a.lejos < b.lejos
	end)
	for i = 1, math.min(#lista, BROTES[RockFeel.tier()]) do
		local roca = lista[i].roca :: BasePart
		FxFondo.luego((i - 1) * 0.045, function()
			if not roca.Parent then
				return
			end
			local pie = Vector3.new(roca.Position.X, roca.Position.Y - roca.Size.Y / 2 + 0.2, roca.Position.Z)
			FxFondo.emite("polvo", pie, ARRIBA, FxPaleta.polvo(roca.Color, nivel), 5, clase, 2, 1, 75)
			local rareza = Looks.tier(tostring(roca:GetAttribute("RockId")))
			if rareza >= 3 then
				local color = roca:GetAttribute("OreColor")
				local energia = FxPaleta.energia(if typeof(color) == "Color3" then color else Looks.rarityColor(tostring(roca:GetAttribute("RockId"))))
				FxFondo.emite("guino", roca.Position + ARRIBA * roca.Size.Y * 0.4, nil, energia, 1, clase, if rareza >= 5 then 2 else 1.4)
				if rareza >= 4 then
					FxFondo.emite("onda", pie, nil, energia, 1, clase, 0.7)
				end
			end
		end)
	end
end

------------------------------------------------------------------ EVENTOS
-- El suelo de esa capa tal como está en el mapa: color, material, las piezas que se rompen y el centro a su altura. El
-- aviso trae la altura de la ficha de la zona, y en dos minas el suelo queda un poco por encima: la grieta no se veía.
local function sueloDe(info: any): (Color3?, Enum.Material?, { BasePart }, Vector3)
	local mapa = workspace:FindFirstChild("Map")
	local cuevas = mapa and mapa:FindFirstChild("Cuevas")
	local cueva = cuevas and cuevas:FindFirstChild("Cueva_" .. tostring(info.parcela))
	local arriba, paso = cueva and tonumber(cueva:GetAttribute("Suelo1")), cueva and tonumber(cueva:GetAttribute("Paso"))
	local centro = if arriba and paso then Vector3.new(info.centro.X, arriba - paso * (info.nivel - 1), info.centro.Z) else info.centro
	local capa = cueva and cueva:FindFirstChild("Capa_" .. tostring(info.nivel))
	local suelo = capa and capa:FindFirstChild("Suelo")
	local piezas = {}
	if suelo then
		if suelo:IsA("BasePart") then
			table.insert(piezas, suelo)
		end
		for _, p in suelo:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(piezas, p)
			end
		end
	end
	local una = piezas[1]
	return una and una.Color, una and una.Material, piezas, centro
end

local function pies(): Vector3?
	local personaje = game:GetService("Players").LocalPlayer.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if raiz then raiz.Position - ARRIBA * 3 else nil
end

local function medioDe(info: any): Vector3
	return if typeof(info.medio) == "Vector3" then info.medio else Vector3.new(info.radio or 50, 1, info.radio or 50)
end

local function radioDe(info: any): number
	local medio = medioDe(info)
	return math.max(math.min(medio.X, medio.Z), 6)
end

-- Cuánto te toca a ti que el suelo ceda, de 0 a 1: entero si lo estás pisando; en la orilla, en la escalera o en otra
-- capa solo se nota cerca del borde, y a 40 studs ya nada.
function FxMinas.alcance(info: any, yo: Vector3?): number
	if not yo or not info.dentro then
		return 0
	end
	local medio = medioDe(info)
	local fuera = math.max(math.abs(yo.X - info.centro.X) - medio.X, math.abs(yo.Z - info.centro.Z) - medio.Z, 0)
	local alto = math.abs(yo.Y - info.centro.Y)
	if fuera == 0 and alto < 6 then
		return 1
	end
	return 0.35 * math.clamp(1 - (fuera + alto * 0.5) / 40, 0, 1)
end

-- Lo que dicen los eventos de capa, cada uno con su dibujo. `sacude` es VFX.shake: se busca al arrancar.
FxMinas.sacude = nil :: ((number, number) -> ())?
local function sacude(fuerza: number, dura: number)
	if FxMinas.sacude and not RockFeel.reducedMotion() then
		FxMinas.sacude(fuerza, dura)
	end
end

FxMinas.EVENTOS = {
	capa_agotada = function(info: any)
		if info.destino == info.nivel then
			return -- la última capa no se rompe
		end
		local suya, _, _, centro = sueloDe(info)
		local piedra, luz = FxMinas.colores(info.parcela, info.destino or info.nivel + 1)
		local clase = if info.dentro then FxFondo.MIO else FxFondo.OTROS
		FxMinas.cruje(centro, math.min(radioDe(info), 34), suya or piedra, luz, info.dura or 0.9, clase)
	end,
	suelo_roto = function(info: any)
		local suya, material, suelos, centro = sueloDe(info)
		local piedra, luz = FxMinas.colores(info.parcela, info.destino or info.nivel + 1)
		local yo = pies()
		local toca = FxMinas.alcance(info, yo)
		local medio = medioDe(info)
		FxMinas.quiebra(centro, {
			radio = radioDe(info), piedra = suya or piedra, material = material, color = luz, caida = info.caida or 12, suelos = suelos,
			clase = if info.dentro then FxFondo.MIO else FxFondo.OTROS,
			-- El soplo sube donde estás o, desde la orilla, en el borde del hueco que te queda más cerca.
			aqui = if yo and info.dentro then Vector3.new(
				math.clamp(yo.X, centro.X - medio.X * 0.9, centro.X + medio.X * 0.9), centro.Y,
				math.clamp(yo.Z, centro.Z - medio.Z * 0.9, centro.Z + medio.Z * 0.9)) else nil,
		})
		if toca > 0.05 then
			sacude(0.6 * toca, if toca >= 1 then 0.9 else 0.5)
		end
	end,
	capa_llegada = function(info: any)
		if info.mio then
			local piedra, luz = FxMinas.colores(info.parcela, info.nivel)
			FxMinas.aterriza(pies() or info.centro, { piedra = piedra, color = luz, fuerza = 1.3 })
			sacude(0.35, 0.3)
		end
	end,
	capa_lista = function(info: any)
		if info.dentro then
			FxMinas.brotan(info.parcela, info.nivel, info.centro, FxFondo.MIO, 3)
		end
	end,
	-- Solo el sello: la fila tarda casi un segundo en volver y la hace brotar «capa_lista», como en las demás.
	capa_fondo = function(info: any)
		if info.dentro then
			local yo = pies() or info.centro
			FxFondo.emite("sello", yo + ARRIBA * 0.15, nil, FxPaleta.COLOR.oro, 1, FxFondo.MIO, 2)
			FxFondo.emite("brasa", yo, ARRIBA, FxPaleta.COLOR.oro, 14, FxFondo.MIO, 1.4, 1.5, 60)
		end
	end,
	capa_reinicio = function(info: any)
		if FxFondo.distancia(info.centro) < 90 then
			local piedra = FxMinas.colores(info.parcela, 1)
			FxFondo.emite("polvo_lento", info.centro + ARRIBA, ARRIBA, FxPaleta.polvo(piedra, 1), 8, FxFondo.OTROS, 4, 1.4)
		end
	end,
}

function FxMinas.start()
	pcall(function()
		FxMinas.sacude = (require(script.Parent.Parent.Combat.VFX) :: any).shake
	end)
	local modulo = Shared:FindFirstChild("CapaEventos")
	if modulo then
		local CapaEventos = require(modulo) :: any
		CapaEventos.atender("efectos", { "suelo_roto" })
		for nombre, fn in FxMinas.EVENTOS do
			CapaEventos.conectar(nombre, fn)
		end
	end
	-- Las losas se tallan de una en una mientras se carga: son la primera bajada, no un tirón.
	task.spawn(function()
		task.wait(6)
		for i = 1, LADOS[2] ^ 2 do
			losa(i)
			task.wait()
		end
	end)
end

return FxMinas
