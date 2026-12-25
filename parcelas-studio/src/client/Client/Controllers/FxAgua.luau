-- Las cascadas, vistas. La lámina que corre la pone el mapa; aquí va lo que levanta al caer.
--   pie: donde golpea (bruma, gotas)     poza: aros que se abren     labio: gotas sueltas arriba     caida: algo que baja con ella
-- Seis tipos (atributo Tipo de la pieza «Cascada») y cada uno se mueve a su manera, no solo cambia de color:
--   agua salta y deja bruma · hielo respira escarcha · lava escupe y humea · arena rebota a ras · chispa suelta arcos · aceite gotea
-- Entrar en la poza salpica y andar por ella deja aros.
-- Todo es AMBIENTE: sale de lo que sobra del presupuesto. Sueltan de una en una y en sitios distintos, para que se vea
-- una franja a lo ancho y no montones.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Fx = require(script.Parent.Fx)
local FxFondo = require(script.Parent.FxFondo)
local FxPaleta = require(script.Parent.FxPaleta)
local RockFeel = require(script.Parent.RockFeel)

local FxAgua = {}

local RGB = Color3.fromRGB
local ARRIBA = Vector3.yAxis
local AMBIENTE = FxFondo.AMBIENTE
local azar = Random.new()
local emite = FxFondo.emite

-- Encendidas a la vez y cada cuánto sueltan, por calidad.
local A_LA_VEZ = { 1, 2, 3 }
local PAUSA = { 2, 1.3, 1 }

-- { donde, capa, cuántas, cada (s), color, talla, ritmo, abre }. color: "lamina" es el de la pieza, aclarado.
local TIPOS: { [string]: { any } } = {
	agua = {
		{ "pie", "bruma", 1, 0.1, RGB(228, 243, 250), 1, 0.7, 70 },
		{ "pie", "escarcha", 1, 0.07, RGB(246, 252, 255), 1.4, 0.8, 80 }, -- espuma pegada a la caída
		{ "pie", "gota", 2, 0.13, RGB(236, 248, 255), 2, 0.6, 50 },
		{ "poza", "onda_polvo", 1, 0.8, RGB(244, 251, 255), 1 },
		{ "labio", "gota", 2, 0.5, "lamina", 1.4, 0.3, 60 },
	},
	hielo = {
		{ "pie", "bruma", 1, 0.12, RGB(218, 240, 253), 1, 0.5, 84 },
		{ "pie", "escarcha", 1, 0.12, RGB(240, 250, 255), 1.4, 0.5, 85 },
		{ "caida", "copo", 1, 0.11, RGB(232, 248, 255), 1.4, 0.5, 60 },
		{ "caida", "guino", 1, 0.7, RGB(200, 240, 255), 1.4 },
	},
	lava = {
		{ "pie", "brasa", 2, 0.09, RGB(255, 190, 84), 2, 1.1, 60 }, -- amarillas: sobre la lava, el naranja no se ve
		{ "pie", "gota", 2, 0.16, RGB(255, 214, 110), 2, 0.7, 40 },
		{ "poza", "humo", 1, 0.22, RGB(96, 80, 78), 2, 0.8, 40 },
		{ "pie", "halo", 1, 0.9, FxPaleta.COLOR.calor, 1.4 },
		{ "poza", "fuente", 4, 1.3, RGB(255, 196, 80), 1.4, 0.45, 20 }, -- una burbuja que revienta
	},
	arena = {
		{ "pie", "bruma", 1, 0.12, "lamina", 1, 0.8, 84 },
		{ "pie", "polvo", 1, 0.08, "lamina", 2, 1, 84 },
		{ "pie", "gota", 3, 0.18, "lamina", 1.4, 0.5, 60 }, -- granos que botan
		{ "caida", "polvo_lento", 1, 0.45, "lamina", 1, 0.2, 40 },
	},
	chispa = {
		{ "pie", "chispa", 3, 0.1, RGB(255, 244, 176), 2, 0.9, 80 }, -- amarillo pálido: sobre el azul, el azul no se ve
		{ "pie", "halo", 1, 0.8, "lamina", 1.4 },
		{ "poza", "mota", 2, 0.26, "lamina", 1.4, 0.4 },
		{ "caida", "guino", 1, 0.5, RGB(236, 248, 255), 1.4 },
		{ "rayo", "", 1, 0.8, RGB(214, 240, 255) },
	},
	aceite = {
		{ "pie", "gota", 2, 0.12, RGB(176, 142, 190), 2, 0.6, 42 },
		{ "poza", "burbuja", 2, 0.5, RGB(196, 156, 220), 2, 0.3 },
		{ "poza", "onda_polvo", 1, 1.1, RGB(150, 122, 160), 0.7 },
		{ "caida", "guino", 1, 1.1, RGB(214, 150, 255), 1 }, -- el brillo irisado
	},
}
FxAgua.TIPOS = TIPOS

type Caida = { pieza: BasePart, tipo: string, color: Color3, pie: Vector3, centro: Vector3, radio: number, lado: Vector3, frente: Vector3, ancho: number, alto: number, relojes: { number }, lejos: number }
local activas: { [BasePart]: Caida } = {}
local orden: { Caida } = {}

-- Medidas de una caída. Se releen dos veces por segundo: al abrirse una capa, el pie del pozo baja.
local function mide(c: Caida)
	local p = c.pieza
	local cf, s = p.CFrame, p.Size
	local anchaEnZ = s.Z >= s.X
	c.lado = if anchaEnZ then cf.ZVector else cf.XVector
	c.ancho = tonumber(p:GetAttribute("Ancho")) or math.max(s.X, s.Z)
	c.alto = tonumber(p:GetAttribute("Alto")) or s.Y
	local suelo = tonumber(p:GetAttribute("Suelo")) or cf.Y - c.alto / 2
	c.pie = Vector3.new(cf.X, suelo + 0.25, cf.Z)
	-- Hacia dónde mira: lo dicen las vetas del mapa, que van por delante de la lámina; si no hay, hacia la cámara.
	local fuera = if anchaEnZ then cf.XVector else cf.ZVector
	local veta = p:FindFirstChildOfClass("Attachment")
	local signo = if veta then (if anchaEnZ then veta.CFrame.X else veta.CFrame.Z) else 0
	if math.abs(signo) < 0.05 then
		local camara = workspace.CurrentCamera
		signo = if camara then (camara.CFrame.Position - cf.Position):Dot(fuera) else 1
	end
	c.frente = if signo >= 0 then fuera else -fuera
	c.radio = tonumber(p:GetAttribute("Poza")) or c.ancho / 2
	c.centro = c.pie + c.frente * math.min(c.radio * 0.8, 7.5)
	c.tipo = tostring(p:GetAttribute("Tipo") or "agua")
	c.color = p.Color:Lerp(FxPaleta.COLOR.blanco, if c.tipo == "aceite" then 0.3 elseif c.tipo == "chispa" then 0.2 else 0.5)
end

local revisa = 0
local function cercanas(ahora: number)
	if ahora < revisa then
		return
	end
	revisa = ahora + 0.5
	local lejos = RockFeel.limits().others
	local lista = {}
	for _, pieza in CollectionService:GetTagged("Cascada") do
		if pieza:IsA("BasePart") and pieza:IsDescendantOf(workspace) then
			-- La distancia es al pie, que es donde hay algo que ver.
			local pie = Vector3.new(pieza.Position.X, tonumber(pieza:GetAttribute("Suelo")) or pieza.Position.Y - pieza.Size.Y / 2, pieza.Position.Z)
			local d = FxFondo.distancia(pie)
			if d < lejos then
				table.insert(lista, { p = pieza, d = d })
			end
		end
	end
	table.sort(lista, function(a, b)
		return a.d < b.d
	end)
	local antes = activas
	activas = {}
	table.clear(orden)
	for i = 1, math.min(#lista, A_LA_VEZ[RockFeel.tier()]) do
		local pieza = lista[i].p
		local c = antes[pieza] or { pieza = pieza, relojes = {} } :: any
		mide(c)
		c.lejos = 1 + lista[i].d / 70 -- la de al fondo suelta menos
		activas[pieza] = c
		table.insert(orden, c)
	end
end

local function suelta(c: Caida, fila: any)
	local donde, capa = fila[1], fila[2]
	local color = if fila[5] == "lamina" then c.color else fila[5]
	local alli = c.lado * azar:NextNumber(-0.46, 0.46) * c.ancho
	if donde == "rayo" then
		-- Del borde de la caída a la roca de al lado: ahí el fondo es oscuro y se ve.
		local lado = c.lado * (if azar:NextNumber() < 0.5 then 1 else -1)
		local arriba = c.pie + lado * c.ancho * 0.45 + c.frente * 1.5 + ARRIBA * azar:NextNumber(0.2, 0.6) * c.alto
		FxFondo.rayo(arriba, arriba + lado * azar:NextNumber(5, 10) - ARRIBA * azar:NextNumber(-2, 7), color, 0.42, 0.26, AMBIENTE)
		return
	end
	local p, hacia
	if donde == "pie" then
		p, hacia = c.pie + alli + c.frente * 1.4, (ARRIBA + c.frente * 0.45)
	elseif donde == "poza" then
		local a, r = azar:NextNumber(0, 6.28), math.sqrt(azar:NextNumber()) * c.radio * 0.8
		p, hacia = c.centro + (c.lado * math.cos(a) + c.frente * math.sin(a)) * r, ARRIBA
		if capa == "onda_polvo" then
			p = c.pie:Lerp(c.centro, azar:NextNumber(0.2, 0.7)) -- los aros salen de donde cae
		end
	elseif donde == "labio" then
		p, hacia = c.pie + alli + c.frente * 1.6 + ARRIBA * c.alto * azar:NextNumber(0.75, 0.97), c.frente
	else -- caida
		p, hacia = c.pie + alli + c.frente * 2 + ARRIBA * c.alto * azar:NextNumber(0.15, 0.9), -ARRIBA
	end
	emite(capa, p, hacia, color, fila[3], AMBIENTE, fila[6], fila[7], fila[8])
end

------------------------------------------------------------------ PISAR LA POZA
local dentro: { [Player]: { c: Caida, toca: number } } = {}

local function pozas(ahora: number)
	for _, jugador in Players:GetPlayers() do
		local cuerpo = jugador.Character
		local r = cuerpo and cuerpo:FindFirstChild("HumanoidRootPart")
		local en: Caida? = nil
		if r and r:IsA("BasePart") then
			for _, c in orden do
				local d = r.Position - c.centro
				if d.Y > -1 and d.Y < 10 and Vector3.new(d.X, 0, d.Z).Magnitude < c.radio then
					en = c
					break
				end
			end
		end
		local antes = dentro[jugador]
		if en then
			local raiz = r :: BasePart
			local pies = Vector3.new(raiz.Position.X, en.pie.Y, raiz.Position.Z)
			local mio = jugador == Players.LocalPlayer
			if not antes or antes.c ~= en then
				dentro[jugador] = { c = en, toca = ahora + 0.4 }
				Fx.lanza("salpica", pies, { tipo = en.tipo, color = en.color, talla = 0.8, mio = mio })
			elseif antes.toca <= ahora then
				local v = raiz.AssemblyLinearVelocity
				if Vector3.new(v.X, 0, v.Z).Magnitude > 4 then
					antes.toca = ahora + 0.28
					local clase = if mio then FxFondo.MIO else FxFondo.OTROS
					emite(if en.tipo == "arena" then "polvo" else "gota", pies, ARRIBA, en.color, 3, clase, 0.7, 0.55, 45)
					emite("onda_polvo", pies, nil, en.color, 1, clase, 0.5)
				end
			end
		elseif antes then
			dentro[jugador] = nil
		end
	end
end

------------------------------------------------------------------ BUCLE
local turno, miraPozas = 0, 0
local function paso(_dt: number, ahora: number)
	cercanas(ahora)
	if #orden == 0 then
		return
	end
	if ahora >= miraPozas then
		miraPozas = ahora + 0.1
		pozas(ahora)
	end
	local pausa = PAUSA[RockFeel.tier()] * (if RockFeel.reducedMotion() then 2 else 1)
	local quedan = if RockFeel.tier() == 3 then 2 else 1 -- puñados por fotograma
	for i = 1, #orden do -- por turnos, para que la de más cerca no se lo lleve todo
		local c = orden[(turno + i) % #orden + 1]
		local filas = TIPOS[c.tipo] or TIPOS.agua
		for k, fila in filas do
			local toca = c.relojes[k]
			if not toca then
				c.relojes[k] = ahora + azar:NextNumber(0, fila[4])
			elseif toca <= ahora then
				c.relojes[k] = ahora + fila[4] * pausa * c.lejos * azar:NextNumber(0.75, 1.25)
				turno += i
				suelta(c, fila)
				quedan -= 1
				if quedan <= 0 then
					return
				end
				break
			end
		end
	end
end

function FxAgua.activas(): { Caida }
	return orden
end

function FxAgua.start()
	Players.PlayerRemoving:Connect(function(jugador)
		dentro[jugador] = nil
	end)
	FxFondo.cada("Agua", paso)
end

return FxAgua
