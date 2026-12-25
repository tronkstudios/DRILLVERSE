-- Lo que haces con lo ganado, visto en el mundo: vender, estrenar taladro, abrir una parcela y llenar la mochila.
--   venta     tus minerales saltan de tu espalda al mostrador, el puesto responde con oro y las monedas van a ti;
--             cuanto mejor es para lo que sueles sacar, más fiesta (la misma regla que el sonido: normal, buena, enorme)
--   estreno   un taladro mejor en la mano: la luz lo recorre de la empuñadura a la punta y hay un sello a tus pies
--   compra    cualquier otra compra (te bajan las monedas): un aro pequeño y nada más
--   parcela   la puerta que se abre salta en láminas de luz y una columna la señala desde lejos
--   llena     la mochila rebosa: aro dorado a tu espalda y las piedras que ya no caben
-- No decide ni pide nada: mira lo que ya llega (Sold, la herramienta en la mano, las puertas y tus monedas).
-- Se conecta tarde a los remotos: lo que se manda antes de que alguien escuche solo lo recibe el primero.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local FxFondo = require(script.Parent.FxFondo)
local FxPaleta = require(script.Parent.FxPaleta)
local FxTrozos = require(script.Parent.FxTrozos)
local FxVuelos = require(script.Parent.FxVuelos)
local RockFeel = require(script.Parent.RockFeel)

local FxVenta = {}

local ARRIBA = Vector3.yAxis
local COLOR = FxPaleta.COLOR
local MIO = FxFondo.MIO
local ESPERA = 3 -- s tras arrancar: los demás ya escuchan sus remotos
local CALMA = 8 -- s al entrar en los que nada se celebra (puertas y taladro que ya tenías)
local PUESTO = 42 -- studs a los que se busca el mostrador
local GUARDA = 6 -- colores distintos que se recuerdan de lo último picado
local LAMINA = { molde = "Ala", alarga = 1.8, fino = 0.16, material = Enum.Material.Neon, cae = 30, bota = 0.1, mineral = 1, alfa = 0.15 }
local yo = Players.LocalPlayer
local azar = Random.new()

local function raiz(): BasePart?
	local cuerpo = yo.Character
	local r = cuerpo and cuerpo:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end
FxVenta.raiz = raiz

-- El suelo que pisas.
local function pies(r: BasePart): Vector3
	return Vector3.new(r.Position.X, FxFondo.suelo(r.Position, 3) + 0.12, r.Position.Z)
end
FxVenta.pies = pies

local function espalda(r: BasePart): Vector3
	return (r.CFrame * CFrame.new(0, 0.7, 1.2)).Position
end

------------------------------------------------------------------ LO ÚLTIMO PICADO
-- Para que al mostrador salten tus minerales y no unas piedras cualesquiera.
local picado: { any } = {}
function FxVenta.apunta(color: Color3, material: string?)
	for i, m in picado do
		if m.color == color then
			table.remove(picado, i)
			break
		end
	end
	table.insert(picado, 1, { color = color, forma = if material == "crystal" or material == "ice" or material == "cosmic" then "cristal" else "mena" })
	picado[GUARDA + 1] = nil
end

------------------------------------------------------------------ VENTA
-- Grado de una venta: 1 normal, 2 buena, 3 enorme, comparada con tus ventas de antes (igual que SoundController.sold).
local media: number?, ventas = nil, 0
function FxVenta.grado(cantidad: number): number
	local grado = 1
	if cantidad > 0 then
		local antes = media
		if antes and antes > 0 then
			local veces = cantidad / antes
			grado = if veces >= 2 then 3 elseif veces >= 1.15 then 2 else 1
		end
		ventas += 1
		media = if antes then antes + (cantidad - antes) * (if ventas < 4 then 0.5 else 0.25) else cantidad
	end
	return grado
end

-- El mostrador donde estás vendiendo, o nil. Solo se busca al vender.
function FxVenta.mostrador(r: BasePart): BasePart?
	local mejor: BasePart?, cerca = nil, math.huge
	for _, p in workspace:GetPartBoundsInRadius(r.Position, PUESTO) do
		if p:GetAttribute("Shop") == "Sell" then
			local d = (p.Position - r.Position).Magnitude
			if d < cerca then
				mejor, cerca = p, d
			end
		end
	end
	return mejor
end

local celebrado = -10 -- última fiesta grande: una compra pequeña no la repite

function FxVenta.vende(cantidad: any)
	local r = raiz()
	local total = tonumber(cantidad) or 0
	if not r or total <= 0 then
		return
	end
	local grado = FxVenta.grado(total)
	celebrado = FxFondo.ahora()
	local puesto = FxVenta.mostrador(r)
	local mesa = if puesto then puesto.Position + ARRIBA * (puesto.Size.Y / 2 + 0.3) else (r.CFrame * CFrame.new(0, 0.2, -4)).Position
	local suelo = pies(r).Y

	-- 1. Lo que llevabas salta al mostrador. Con poca calidad, pocas: el sitio que queda es para las monedas.
	local menas = math.min(2 + 2 * grado, math.floor(FxVuelos.TOPE[RockFeel.tier()] * 0.4))
	for i = 1, menas do
		local m = picado[(i - 1) % math.max(#picado, 1) + 1] or { color = COLOR.moneda, forma = "mena" }
		FxVuelos.lanza({
			forma = m.forma, color = m.color, desde = espalda(r), hasta = mesa, cuantas = 1, salto = 3, alto = 19 + 2 * (i % 3), espera = 0.2 + 0.045 * i,
			talla = 1.1, clase = MIO, suelo = suelo,
			alLlegar = if i % 2 == 1 then function(_, donde)
				FxFondo.emite("chispa", donde, ARRIBA, FxPaleta.energia(m.color), 4, MIO, 1, 0.8, 70)
			end else nil,
		})
	end
	table.clear(picado)

	-- 2. El puesto responde y las monedas van hacia ti.
	FxFondo.luego(0.36, function()
		FxFondo.emite("fuente", mesa, ARRIBA, COLOR.oro, 6 + 4 * grado, MIO, 1)
		FxFondo.emite("onda", mesa - ARRIBA * 0.2, nil, COLOR.oro, 1, MIO, 0.5 + 0.2 * grado)
		local monedas = 2 + 4 * grado
		local llegadas = 0
		FxVuelos.lanza({
			forma = "moneda", color = COLOR.moneda, desde = mesa + ARRIBA * 0.6, hasta = r, cuantas = monedas, salto = 6 + grado, alto = 20 + 3 * grado,
			espera = 0.36, entre = 0.045, clase = MIO, suelo = suelo,
			alLlegar = function(_, donde)
				llegadas += 1
				if llegadas == 1 then -- la primera en llegar enciende; las demás caen encima
					FxFondo.emite("aro", donde, nil, COLOR.oro, 1, MIO, 0.5 + 0.2 * grado)
				elseif llegadas % 3 == 0 then
					FxFondo.emite("brasa", donde, ARRIBA, COLOR.oro, 3, MIO, 1, 1, 40)
				end
			end,
		})
		if grado >= 2 then
			FxFondo.emite("copo", mesa + ARRIBA, ARRIBA, COLOR.oro, 4 * grado, MIO, 1, 1.3, 120)
		end
		if grado >= 3 then -- la venta de tu vida: columna y papelillos
			FxFondo.columna(mesa, COLOR.oro, 15, 1.6, 1.3, MIO)
			for _, color in { COLOR.oro, COLOR.bien, COLOR.rayo } do
				FxTrozos.suelta({ posicion = mesa + ARRIBA, piedra = color, mineral = color, trozo = FxPaleta.PAPEL, cuantos = 5, fuerza = 19, talla = 0.36, hacia = ARRIBA, suelo = suelo, vida = 1.6 })
			end
		end
	end)
end

------------------------------------------------------------------ TALADRO NUEVO
-- Dónde acaba la broca: su attachment de punta o, si no, el frente de la empuñadura (mira hacia -Z).
local function punta(util: Instance, mango: BasePart): Vector3
	local p = util:FindFirstChild("DrillTip", true) or util:FindFirstChild("Punta", true)
	if p and p:IsA("Attachment") then
		return p.WorldPosition
	elseif p and p:IsA("BasePart") then
		return p.Position
	end
	return (mango.CFrame * CFrame.new(0, 0, -3)).Position
end

function FxVenta.estrena(util: Instance)
	local r = raiz()
	local mango = util:FindFirstChild("Handle")
	if not r or not mango or not mango:IsA("BasePart") then
		return
	end
	celebrado = FxFondo.ahora()
	local siguiente = 0
	FxFondo.anima(0.55, function(u) -- la luz va de la mano a la punta
		if u >= siguiente and mango.Parent then
			siguiente += 0.2
			FxFondo.emite("guino", mango.Position:Lerp(punta(util, mango), u), nil, COLOR.oro:Lerp(COLOR.blanco, u * 0.5), 1, MIO, 0.7 + 0.7 * u)
		end
	end, function()
		if mango.Parent then
			local p = punta(util, mango)
			FxFondo.emite("destello", p, nil, COLOR.oro, 1, MIO, 1.4)
			FxFondo.emite("chispa_larga", p, mango.CFrame.LookVector, COLOR.moneda, 12, MIO, 1, 0.7, 70)
			FxFondo.emite("aro", p, nil, COLOR.oro, 1, MIO, 0.7)
		end
	end)
	local piso = pies(r)
	FxFondo.emite("sello", piso, nil, COLOR.oro, 1, MIO, 1)
	FxFondo.luego(0.5, FxFondo.emite, "onda", piso, nil, COLOR.oro, 1, MIO, 1)
	FxFondo.luego(0.5, FxFondo.emite, "brasa", piso, ARRIBA, COLOR.oro, 12, MIO, 1, 1.5, 24)
end

-- El taladro que llevas. Solo hay uno: si aparece otro mejor es que lo has estrenado; si es peor, has renacido.
local llevas: number? = nil
local function mira(cuerpo: Instance)
	local function util(hijo: Instance)
		local id = hijo:IsA("Tool") and hijo:GetAttribute("DrillId")
		if type(id) ~= "number" then
			return
		end
		if llevas and id > llevas and FxFondo.ahora() > CALMA then
			task.delay(0.15, FxVenta.estrena, hijo) -- cuando ya está en la mano
		end
		llevas = id
	end
	for _, hijo in cuerpo:GetChildren() do
		util(hijo)
	end
	cuerpo.ChildAdded:Connect(util)
end

------------------------------------------------------------------ COMPRA CUALQUIERA
function FxVenta.compra()
	local r = raiz()
	if not r or FxFondo.ahora() - celebrado < 1.2 then
		return
	end
	celebrado = FxFondo.ahora()
	local piso = pies(r)
	FxFondo.emite("onda", piso, nil, COLOR.bien, 1, MIO, 0.7)
	FxFondo.emite("brasa", piso, ARRIBA, COLOR.bien, 6, MIO, 1, 1.2, 24)
end

local function monederos()
	local cifras = yo:WaitForChild("leaderstats", 30)
	local monedas = cifras and cifras:WaitForChild("Monedas", 30)
	if not monedas then
		return
	end
	local antes = tonumber((monedas :: any).Value) or 0
	monedas:GetPropertyChangedSignal("Value"):Connect(function()
		local ahora = tonumber((monedas :: any).Value) or 0
		if ahora < antes and FxFondo.ahora() > CALMA then
			FxFondo.luego(0.3, FxVenta.compra) -- da tiempo a que llegue el taladro, que tiene su propia fiesta
		end
		antes = ahora
	end)
end

------------------------------------------------------------------ PARCELA ABIERTA
function FxVenta.abre(puerta: BasePart)
	local campo = Fields[puerta:GetAttribute("FieldId")]
	local color = FxPaleta.energia(if campo then campo.accent or campo.stone else COLOR.oro)
	celebrado = FxFondo.ahora()
	local r = raiz()
	if r then -- la mano que la abre: a tus pies, estés donde estés
		local piso = pies(r)
		FxFondo.emite("sello", piso, nil, color, 1, MIO, 1)
		FxFondo.emite("copo", r.Position, ARRIBA, color, 8, MIO, 1.4, 1.6, 120)
		FxFondo.luego(0.3, FxFondo.emite, "onda", piso, nil, color, 1, MIO, 1.4)
	end
	local s = puerta.Size
	local ancho = if s.X > s.Z then Vector3.new(s.X, 0, 0) else Vector3.new(0, 0, s.Z)
	local pie = puerta.CFrame * CFrame.new(0, -s.Y / 2, 0)
	if not FxFondo.seVe(puerta.Position, MIO, 200) then
		return
	end
	FxFondo.columna(pie.Position, color, 34, 3, 2.2, MIO)
	if FxFondo.distancia(puerta.Position) > 110 then
		return
	end
	for i = 1, 4 do -- salta en láminas, de abajo arriba
		FxFondo.luego((i - 1) * 0.07, function()
			local donde = puerta.CFrame * CFrame.new(ancho * azar:NextNumber(-0.42, 0.42) + ARRIBA * s.Y * (i / 4 - 0.55))
			FxTrozos.suelta({ posicion = donde.Position, piedra = color, mineral = color, trozo = LAMINA, cuantos = 7, fuerza = 15, talla = 0.95, suelo = pie.Y, vida = 1.1 })
			FxFondo.emite("astilla", donde.Position, ARRIBA, color, 5, MIO, 1.4, 1, 180)
		end)
	end
	FxFondo.luego(0.1, FxFondo.emite, "onda", pie.Position + ARRIBA * 0.2, nil, color, 1, MIO, 2)
end

local cerradas: { [BasePart]: number } = {} -- puerta cerrada -> desde cuándo
local vigiladas = setmetatable({}, { __mode = "k" }) :: { [Instance]: boolean }
local function vigila(puerta: Instance)
	if not puerta:IsA("BasePart") or vigiladas[puerta] then
		return
	end
	vigiladas[puerta] = true
	local function mirala()
		local abierta = not puerta.CanCollide
		if not abierta then
			cerradas[puerta] = cerradas[puerta] or FxFondo.ahora()
		elseif cerradas[puerta] then
			local desde = cerradas[puerta]
			cerradas[puerta] = nil
			-- Al entrar se abren de golpe las que ya tenías: eso no es una fiesta.
			if desde >= 0 and FxFondo.ahora() - desde > 1.5 and FxFondo.ahora() > CALMA then
				FxVenta.abre(puerta)
			end
		end
	end
	mirala()
	puerta:GetPropertyChangedSignal("CanCollide"):Connect(mirala)
end

------------------------------------------------------------------ MOCHILA LLENA
local rebosa = false -- ya se ha dicho; se vuelve a decir después de vender
function FxVenta.llena()
	local r = raiz()
	if rebosa or not r then
		return
	end
	rebosa = true
	local donde = espalda(r)
	FxFondo.emite("aro", donde, nil, COLOR.oro, 1, MIO, 1)
	FxFondo.emite("fuente", donde, ARRIBA, COLOR.oro, 8, MIO, 0.7, 0.8, 34)
	for i = 1, 2 do
		local m = picado[i] or { color = COLOR.moneda }
		FxTrozos.suelta({ posicion = donde, piedra = m.color, mineral = m.color, trozo = FxPaleta.MATERIAL.stone.trozo, cuantos = 2, fuerza = 11, talla = 0.55, hacia = ARRIBA, suelo = pies(r).Y, vida = 1.2 })
	end
	FxFondo.luego(0.5, FxFondo.emite, "guino", donde + ARRIBA * 1.4, nil, COLOR.oro, 1, MIO, 1.4)
end

------------------------------------------------------------------ ARRANQUE
function FxVenta.start()
	RockFeel.start()
	if yo.Character then
		mira(yo.Character)
	end
	yo.CharacterAdded:Connect(mira)
	CollectionService:GetInstanceAddedSignal("FieldBarrier"):Connect(vigila)
	for _, puerta in CollectionService:GetTagged("FieldBarrier") do
		vigila(puerta)
	end
	task.spawn(monederos)
	local picar = Shared:FindFirstChild("PicarEventos")
	if picar then
		(require(picar) :: any).conectar("recompensa", function(info: any)
			if typeof(info.color) == "Color3" then
				FxVenta.apunta(info.color, info.material)
			end
			if info.llena then
				FxVenta.llena()
			end
		end)
	end
	local remotos = ReplicatedStorage:WaitForChild("Remotes")
	local vendido = remotos:WaitForChild("Sold") :: RemoteEvent
	task.wait(ESPERA)
	vendido.OnClientEvent:Connect(function(cantidad)
		rebosa = false
		FxVenta.vende(cantidad)
	end)
end

return FxVenta
