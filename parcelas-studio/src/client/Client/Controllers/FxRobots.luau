-- Los ayudantes, vistos: la broca toca la pared, el mineral salta a la mochila, la mochila se llena y cobran en el
-- puesto. Escucha Shared/RobotEventos (lote de robots) y no decide nada: ni dinero ni carga.
--   pica    chispa y pellizco de polvo en la punta de cada broca, según lo que pica
--   carga   una piedra del color del mineral salta de la pared a su mochila; cuanto más llena, más brilla al caer
--   llena   la mochila rebosa: aro y dos piedras que asoman
--   vende   las monedas van del puesto a ti si es tuyo; si es de otro, un guiño dorado
--   paso    polvo mínimo, solo de los que están cerca
-- Todo cuenta como «de los demás» en el presupuesto (FxFondo.OTROS): nunca quita sitio a tus golpes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FxFondo = require(script.Parent.FxFondo)
local FxPaleta = require(script.Parent.FxPaleta)
local FxVuelos = require(script.Parent.FxVuelos)
local RockFeel = require(script.Parent.RockFeel)

local FxRobots = {}

local ARRIBA = Vector3.yAxis
local COLOR = FxPaleta.COLOR
local CERCA = 42 -- studs: más lejos solo se ve la venta
local PASOS = 26

-- Dónde lleva la mochila (o, si no la encuentra, la espalda).
local function mochila(robot: Instance?): Instance?
	if not robot then
		return nil
	end
	local pieza = robot:FindFirstChild("Mochila", true)
	if pieza and pieza:IsA("Model") then
		pieza = pieza.PrimaryPart or pieza:FindFirstChildWhichIsA("BasePart", true)
	end
	if pieza and (pieza:IsA("BasePart") or pieza:IsA("Attachment")) then
		return pieza
	end
	return if robot:IsA("Model") then (robot :: Model).PrimaryPart else nil
end

FxRobots.EVENTOS = {
	pica = function(info: any)
		local puntas = info.puntas
		if type(puntas) ~= "table" or FxFondo.distancia(info.posicion) > CERCA then
			return
		end
		local color = if typeof(info.color) == "Color3" then info.color else COLOR.oro
		local material = RockFeel.materialOfColor(color)
		local receta = FxPaleta.MATERIAL[material] or FxPaleta.MATERIAL.stone
		local tintas = { color = color, piedra = color:Lerp(Color3.fromRGB(130, 124, 120), 0.6), nivel = 1 }
		for i, punta in puntas do
			-- De la pared hacia el robot: es lo que salta al tocar.
			local fuera = info.posicion - punta
			fuera = Vector3.new(fuera.X, 0.4, fuera.Z)
			local tinta = FxPaleta.tinta(receta.roce[3], tintas)
			FxFondo.emite(receta.roce[1], punta, fuera, tinta, 2, FxFondo.OTROS, receta.roce[4] or 0.7, 0.8)
			if i == 1 then
				FxFondo.emite("contacto", punta, nil, FxPaleta.tinta(receta.punto, tintas), 1, FxFondo.OTROS, 0.5)
				FxFondo.emite("polvo", punta, fuera, FxPaleta.polvo(tintas.piedra, 1), 1, FxFondo.OTROS, 0.5)
			end
		end
	end,
	carga = function(info: any)
		if FxFondo.distancia(info.posicion) > CERCA then
			return
		end
		local color = if typeof(info.color) == "Color3" then info.color else COLOR.oro
		local destino = mochila(info.robot) or info.posicion + ARRIBA * 2
		local frente = info.posicion
		if info.robot and info.robot:IsA("Model") and info.robot.PrimaryPart then
			frente += info.robot.PrimaryPart.CFrame.LookVector * 2.4
		end
		local llena = math.clamp((info.carga or 0) / math.max(info.capacidad or 1, 1), 0, 1)
		FxVuelos.lanza({
			forma = "mena", color = color, desde = frente + ARRIBA * 0.8, hasta = destino, cuantas = 1, salto = 3, alto = 17, espera = 0.26,
			talla = 0.8, clase = FxFondo.OTROS,
			alLlegar = function(_, donde)
				FxFondo.emite("astilla", donde, ARRIBA, FxPaleta.energia(color), 2 + 3 * llena, FxFondo.OTROS, 0.7, 0.6, 70)
			end,
		})
	end,
	llena = function(info: any)
		if FxFondo.distancia(info.posicion) > CERCA then
			return
		end
		local pieza = mochila(info.robot)
		local donde = (if pieza then FxVuelos.meta(pieza) else nil) or info.posicion + ARRIBA * 2
		FxFondo.emite("aro", donde, nil, COLOR.oro, 1, FxFondo.OTROS, 0.7)
		FxFondo.emite("fuente", donde, ARRIBA, COLOR.oro, 6, FxFondo.OTROS, 0.7, 0.8, 30)
	end,
	vende = function(info: any)
		local puesto = if typeof(info.puesto) == "Vector3" then info.puesto else info.posicion + ARRIBA * 2
		local yo = Players.LocalPlayer.Character
		local raiz = yo and yo:FindFirstChild("HumanoidRootPart")
		if info.mio and raiz and FxFondo.distancia(puesto) < 90 then
			FxVuelos.lanza({
				forma = "moneda", color = COLOR.moneda, desde = puesto, hasta = raiz, cuantas = FxRobots.monedas(info.monedas), salto = 6, alto = 22,
				espera = 0.4, clase = FxFondo.OTROS, suelo = puesto.Y - 3,
			})
		end
		FxFondo.emite("guino", puesto + ARRIBA, nil, COLOR.oro, 1, FxFondo.OTROS, 1.4)
		FxFondo.emite("fuente", puesto, ARRIBA, COLOR.oro, 5, FxFondo.OTROS, 0.7, 0.9, 35)
	end,
	paso = function(info: any)
		if FxFondo.distancia(info.posicion) < PASOS and RockFeel.tier() > 1 then
			FxFondo.emite("polvo", info.posicion - ARRIBA * 0.2, ARRIBA, Color3.fromRGB(206, 194, 176), 1, FxFondo.AMBIENTE, 0.5, 0.5, 60)
		end
	end,
	feliz = function(info: any)
		FxFondo.emite("fuente", info.posicion + ARRIBA * 2, ARRIBA, COLOR.oro, 7, FxFondo.OTROS, 0.7, 0.9, 45)
		FxFondo.emite("guino", info.posicion + ARRIBA * 3, nil, COLOR.oro, 1, FxFondo.OTROS, 1)
	end,
}

-- Cuántas monedas se ven volar: crece despacio con lo que se cobra (3 a 9).
function FxRobots.monedas(cantidad: any): number
	local n = tonumber(cantidad) or 0
	return math.clamp(3 + math.floor(math.log10(math.max(n, 1))), 3, 9)
end

function FxRobots.start()
	local modulo = Shared:FindFirstChild("RobotEventos")
	if not modulo then
		return
	end
	local RobotEventos = require(modulo) :: any
	local mios = {}
	for nombre, fn in FxRobots.EVENTOS do
		table.insert(mios, nombre)
		RobotEventos.conectar(nombre, fn)
	end
	RobotEventos.atender("efectos", mios)
end

return FxRobots
