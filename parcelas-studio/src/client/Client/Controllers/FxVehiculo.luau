-- El trineo de viaje y las vagonetas, vistos: la estela del color del suelo, el derrape, la frenada y el salto.
-- Sale solo de lo que ya tiene el personaje (atributos Riding y OnRails), así que vale para cualquier vehículo que los use.
--   hierba y tierra: polvo     nieve y hielo: escarcha y copos     metal: chispas     agua: gotas     vías: chispas de rueda
-- También los de otros, si están cerca. Con «reducir movimiento» solo queda el polvo de las frenadas.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Fx = require(script.Parent.Fx)
local FxFondo = require(script.Parent.FxFondo)
local FxPaleta = require(script.Parent.FxPaleta)
local RockFeel = require(script.Parent.RockFeel)

local FxVehiculo = {}

local RGB = Color3.fromRGB
local ARRIBA = Vector3.yAxis
local METAL = RGB(255, 178, 74)
local CERCA = 60 -- studs para los de otros
local LENTO, RAPIDO = 7, 30 -- studs/s: desde cuándo hay estela y cuándo va entera
local azar = Random.new()
local emite = FxFondo.emite
local yo = Players.LocalPlayer

-- Qué levanta cada suelo: { capa, cuántas, talla, ritmo, abre }.
local HIELO = { capa = "escarcha", n = 2, talla = 1, ritmo = 0.8, abre = 55, suma = "copo", color = RGB(230, 246, 255) }
local CHISPA = { capa = "chispa_larga", n = 3, talla = 0.7, ritmo = 0.5, abre = 45, color = METAL }
local AGUA = { capa = "gota", n = 4, talla = 1, ritmo = 0.7, abre = 50 }
local TIERRA = { capa = "polvo", n = 2, talla = 1, ritmo = 0.7, abre = 50 }
local SUELOS: { [Enum.Material]: any } = {
	[Enum.Material.Ice] = HIELO, [Enum.Material.Snow] = HIELO, [Enum.Material.Glacier] = HIELO,
	[Enum.Material.Metal] = CHISPA, [Enum.Material.DiamondPlate] = CHISPA, [Enum.Material.CorrodedMetal] = CHISPA,
	[Enum.Material.Water] = AGUA,
	[Enum.Material.Sand] = { capa = "polvo", n = 3, talla = 1.4, ritmo = 0.8, abre = 60 },
}

type Viaje = {
	modo: string, sitio: Vector3?, v: Vector3, toca: number, mira: number, suelo: any, color: Color3, y: number, aire: number, freno: number, alto: number?,
}
local viajes: { [Player]: Viaje } = {}
local aPie: { [Player]: boolean } = {} -- a quién hemos visto andando: solo así se sabe que acaba de subirse

------------------------------------------------------------------ SUELO
local filtro = RaycastParams.new()
filtro.FilterType = Enum.RaycastFilterType.Exclude
filtro.RespectCanCollide = true -- las cajas invisibles de las cuevas no son suelo
local filtroAt = -10

-- Qué hay debajo: receta, color y altura. Una vez cada 0,12 s por vehículo.
local function pisa(raiz: BasePart, ahora: number): (any, Color3?, number?)
	if ahora - filtroAt > 1 then
		filtroAt = ahora
		local fuera: { Instance } = CollectionService:GetTagged("Cart")
		for _, jugador in Players:GetPlayers() do
			local cuerpo = jugador.Character
			if cuerpo then
				table.insert(fuera, cuerpo)
				local lleva = cuerpo:FindFirstChild("Cart")
				if lleva and lleva:IsA("ObjectValue") and lleva.Value then
					table.insert(fuera, lleva.Value)
				end
			end
		end
		filtro.FilterDescendantsInstances = fuera
	end
	local toca = workspace:Raycast(raiz.Position, Vector3.new(0, -14, 0), filtro)
	if not toca then
		return nil, nil, nil
	end
	local pieza = toca.Instance
	local color = if pieza:IsA("Terrain") then pieza:GetMaterialColor(toca.Material) elseif pieza:IsA("BasePart") then pieza.Color else RGB(180, 168, 150)
	return SUELOS[toca.Material] or TIERRA, color, toca.Position.Y
end

local function levanta(receta: any, color: Color3, p: Vector3, hacia: Vector3, por: number, clase: number)
	local tinta = receta.color or (if receta.capa == "polvo" then FxPaleta.polvo(color) else color:Lerp(FxPaleta.COLOR.blanco, 0.4))
	emite(receta.capa, p, hacia, tinta, math.max(math.floor(receta.n * por + 0.5), 1), clase, receta.talla, receta.ritmo, receta.abre)
	if receta.suma and azar:NextNumber() < 0.4 * por then
		emite(receta.suma, p, hacia, tinta, 1, clase, 0.7, 0.8, 60)
	end
end

------------------------------------------------------------------ MARCHA
local function modoDe(cuerpo: Model): string?
	return if cuerpo:GetAttribute("OnRails") then "via" elseif cuerpo:GetAttribute("Riding") then "suelo" else nil
end

local function marcha(jugador: Player, cuerpo: Model, raiz: BasePart, dt: number, ahora: number)
	local modo = modoDe(cuerpo)
	local viaje = viajes[jugador]
	local mio = jugador == yo
	local clase = if mio then FxFondo.MIO else FxFondo.OTROS
	if not modo then
		aPie[jugador] = true
		if viaje then -- se baja
			viajes[jugador] = nil
			if viaje.modo == "suelo" then
				emite("polvo", Vector3.new(raiz.Position.X, viaje.y + 0.2, raiz.Position.Z), ARRIBA, FxPaleta.polvo(viaje.color), 5, clase, 1, 0.8, 80)
			end
		end
		return
	end
	if not viaje or viaje.modo ~= modo then -- se sube
		viaje = { modo = modo, sitio = raiz.Position, v = Vector3.zero, toca = ahora + 0.2, mira = 0, suelo = TIERRA, color = RGB(180, 168, 150), y = raiz.Position.Y - 3, aire = 0, freno = 0 }
		viajes[jugador] = viaje
		local subiendo = aPie[jugador]
		aPie[jugador] = nil
		if modo == "suelo" and subiendo then
			local y = FxFondo.suelo(raiz.Position, 3)
			viaje.y = y
			emite("onda", Vector3.new(raiz.Position.X, y + 0.15, raiz.Position.Z), nil, FxPaleta.COLOR.oro, 1, clase, 0.7)
			emite("copo", raiz.Position - ARRIBA, ARRIBA, FxPaleta.COLOR.oro, 5, clase, 0.7, 1, 80)
		end
		return
	end
	local v = (raiz.Position - (viaje.sitio or raiz.Position)) / math.max(dt, 1 / 240)
	viaje.sitio = raiz.Position
	if v.Magnitude > 260 then -- un teletransporte no es velocidad
		viaje.v = Vector3.zero
		return
	end
	local antes = viaje.v
	viaje.v = antes:Lerp(v, math.min(dt * 12, 1)) -- la de otros llega a saltos
	local plana = Vector3.new(viaje.v.X, 0, viaje.v.Z)
	local rapidez = plana.Magnitude
	if modo == "via" then
		if rapidez > LENTO and viaje.toca <= ahora then
			viaje.toca = ahora + 0.14 * (if RockFeel.tier() == 1 then 2 else 1)
			local atras = -plana.Unit
			local lado = atras:Cross(ARRIBA) * (if azar:NextNumber() < 0.5 then 1.3 else -1.3)
			emite("chispa_larga", raiz.Position - ARRIBA * 2.9 + lado + atras * 1.5, atras + ARRIBA * 0.35, METAL, 3, clase, 0.7, 0.45, 24)
		end
		return
	end
	if viaje.mira <= ahora then
		viaje.mira = ahora + 0.12
		local suelo, color, y = pisa(raiz, ahora)
		if suelo then
			viaje.suelo, viaje.color, viaje.y = suelo, color :: Color3, y :: number
		end
		-- Cada vehículo lleva a su altura: se aprende la suya y volar es subir por encima de ella.
		local alto = if y then raiz.Position.Y - y else math.huge
		local suya = viaje.alto or math.min(alto, 5)
		viaje.alto = if alto < suya then alto else suya + (math.min(alto, 9) - suya) * 0.02
		if alto > suya + 1.8 then
			viaje.aire += 0.12
		else
			if viaje.aire > 0.3 then -- ha saltado y cae
				Fx.lanza("aterriza", Vector3.new(raiz.Position.X, y + 0.15, raiz.Position.Z), { piedra = viaje.color, talla = math.clamp(0.8 + viaje.aire * 0.6, 0.8, 1.6), mio = mio })
			end
			viaje.aire = 0
		end
	end
	if viaje.aire > 0 or rapidez < 0.5 then
		return
	end
	local rumbo = plana.Unit
	local pies = Vector3.new(raiz.Position.X, viaje.y + 0.2, raiz.Position.Z)
	-- Frenar de golpe levanta polvo por delante.
	local plantes = Vector3.new(antes.X, 0, antes.Z)
	viaje.freno = math.max(viaje.freno + (plantes.Magnitude - rapidez) - dt * 30, 0)
	if viaje.freno > 9 then
		viaje.freno = 0
		for _, s in { -1, 1 } do
			levanta(viaje.suelo, viaje.color, pies + rumbo * 2 + rumbo:Cross(ARRIBA) * s * 1.3, rumbo + ARRIBA * 0.5, 2.5, clase)
		end
	end
	if rapidez < LENTO or viaje.toca > ahora or RockFeel.reducedMotion() then
		return
	end
	local por = math.clamp((rapidez - LENTO) / (RAPIDO - LENTO), 0.25, 1)
	viaje.toca = ahora + (if RockFeel.tier() == 1 then 0.2 else 0.1) / math.max(por, 0.4)
	-- Al girar, el patín de fuera es el que muerde: sale más y hacia ese lado.
	local giro = if plantes.Magnitude > 1 then plantes.Unit:Cross(rumbo).Y / math.max(dt, 1 / 240) else 0
	local fuera = rumbo:Cross(ARRIBA) * (if giro > 0 then 1 else -1)
	if math.abs(giro) > 1.4 and rapidez > 14 then
		levanta(viaje.suelo, viaje.color, pies + fuera * 1.4, fuera - rumbo * 0.4 + ARRIBA * 0.45, 1 + math.min(math.abs(giro) * 0.4, 1.2), clase)
	else
		local s = if azar:NextNumber() < 0.5 then 1.3 else -1.3
		levanta(viaje.suelo, viaje.color, pies - rumbo * 1.8 + rumbo:Cross(ARRIBA) * s, ARRIBA * 0.6 - rumbo, por, clase)
	end
end

local function paso(dt: number, ahora: number)
	for _, jugador in Players:GetPlayers() do
		local cuerpo = jugador.Character
		local raiz = cuerpo and cuerpo:FindFirstChild("HumanoidRootPart")
		if cuerpo and raiz and raiz:IsA("BasePart") and (jugador == yo or FxFondo.distancia(raiz.Position) < CERCA) then
			marcha(jugador, cuerpo, raiz, dt, ahora)
		else
			viajes[jugador], aPie[jugador] = nil, nil
		end
	end
end

function FxVehiculo.start()
	Players.PlayerRemoving:Connect(function(jugador)
		viajes[jugador], aPie[jugador] = nil, nil
	end)
	FxFondo.cada("Vehiculo", paso)
end

return FxVehiculo
