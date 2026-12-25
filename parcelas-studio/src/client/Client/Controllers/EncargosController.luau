-- Encargos de exploración en pantalla (Config/Encargos): la parte de arriba de la ventana Misiones, donde se elige
-- uno, y lo que dice la tarjeta del objetivo mientras está puesto. Sin ventana propia ni botones nuevos.
-- Todo sale de QuestState.encargos: elegir, contar y pagar es cosa del servidor (EncargosService).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Encargos = require(Shared.Config.Encargos)
local Fields = require(Shared.Config.Fields)
local Quests = require(Shared.Config.Quests)
local Icons = require(Shared.Icons)
local IconosTexto = require(Shared.IconosTexto)
local NumberFormat = require(Shared.NumberFormat)
local Zonas = require(Shared.Zonas)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local COLORS = Ui.COLORS
local GOLD = Color3.fromRGB(255, 214, 90)

local EncargosController = {}
EncargosController.ORDEN = 50 -- sitio en la lista: detrás de lo que está por cobrar, delante de lo demás
local datos, abiertas = nil, 1 -- QuestState.encargos (nil = aún no se ofrecen) y zonas abiertas
local bioma, pedida = 1, nil -- zona que se enseña; la del tablón que se acaba de tocar
local elegidoEn = nil -- parcela en la que estabas al elegirlo (0 = fuera de todas)
local lista, ventana, enfoca -- los pone QuestController
local cabecera, nota
local filas = {}

local function raiz()
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function puesto()
	return datos and datos.activo and Encargos.byId[datos.activo] or nil
end

-- La zona que se enseña al abrir: la que pisas si le queda alguno, la del encargo puesto o la última con alguno.
local function zonaInicial()
	local root, def = raiz(), puesto()
	local here = root and Zonas.at(root.Position)
	if here and here <= abiertas and not Encargos.completo(here, datos.hechos) then
		return here
	elseif def then
		return def.bioma
	end
	for z = abiertas, 1, -1 do
		if not Encargos.completo(z, datos.hechos) then
			return z
		end
	end
	return abiertas
end

------------------------------------------------------------------ VENTANA MISIONES
local ocupado = false
local function toca(def)
	if ocupado then
		return
	end
	ocupado = true
	local dejar = datos ~= nil and datos.activo == def.id
	local ok, hecho = pcall(function()
		return ReplicatedStorage.Remotes:WaitForChild("Encargos"):InvokeServer(if dejar then "deja" else "elige", def.id)
	end)
	ocupado = false
	if ok and hecho and not dejar then
		local root = raiz()
		elegidoEn = root and Zonas.at(root.Position) or 0
		ventana.Visible = false -- ¡a por él! La tarjeta del objetivo ya dice a dónde
	end
end

-- Tope de letra de un texto que ya se ajusta solo (Theme.fit): sin él, una frase corta crecería hasta llenar su caja.
local function letra(label, px)
	label:FindFirstChildOfClass("UITextSizeConstraint").MaxTextSize = px
	return label
end

local function marco(object, radius)
	Ui.make("UICorner", object, { CornerRadius = UDim.new(0, radius) })
	return Ui.make("UIStroke", object, { Thickness = 3, Color = COLORS.ink, LineJoinMode = Enum.LineJoinMode.Round, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

-- Cambia de zona. Da la vuelta al llegar al final: así las flechas no aparecen y desaparecen bajo el mando.
local function flecha(texto, x, paso)
	local button = Ui.make("TextButton", cabecera.frame, {
		Name = if paso < 0 then "Anterior" else "Siguiente", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		Size = UDim2.fromOffset(46, 46), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), BackgroundColor3 = COLORS.blue,
	})
	marco(button, 12)
	Ui.text(button, { Size = UDim2.new(1, -8, 1, -10), Position = UDim2.fromOffset(4, 5), TextXAlignment = Enum.TextXAlignment.Center, Text = texto })
	button.SelectionGained:Connect(function()
		enfoca(cabecera.frame)
	end)
	button.Activated:Connect(function()
		bioma = (bioma - 1 + paso) % math.max(abiertas, 1) + 1
		EncargosController.repasa()
	end)
	return button
end

local function nuevaFila(index)
	local fila = { frame = Ui.make("TextButton", lista, {
		Name = "Encargo" .. index, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Size = UDim2.new(1, -14, 0, 86),
		BackgroundColor3 = COLORS.row, LayoutOrder = EncargosController.ORDEN + index,
	}) }
	fila.borde = marco(fila.frame, 10)
	fila.arte = Icons.art(fila.frame, { Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0) })
	fila.titulo = Ui.text(fila.frame, { Size = UDim2.new(1, -160, 0, 20), Position = UDim2.fromOffset(58, 4), TextColor3 = GOLD })
	fila.texto = letra(Ui.text(fila.frame, { Size = UDim2.new(1, -160, 0, 34), Position = UDim2.fromOffset(58, 25), TextWrapped = true }), 15)
	Ui.icon(fila.frame, "coins", { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(58, 61) })
	fila.monedas = Ui.text(fila.frame, { Size = UDim2.fromOffset(64, 18), Position = UDim2.fromOffset(82, 62), TextColor3 = GOLD, TextStrokeTransparency = 1 })
	Ui.icon(fila.frame, "nut", { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(150, 61) })
	fila.tuercas = Ui.text(fila.frame, { Size = UDim2.fromOffset(40, 18), Position = UDim2.fromOffset(174, 62), TextColor3 = GOLD, TextStrokeTransparency = 1 })
	fila.cuenta = Ui.text(fila.frame, { Size = UDim2.fromOffset(64, 18), Position = UDim2.fromOffset(222, 62), TextStrokeTransparency = 1 })
	-- Lo que pasa al tocar la fila, escrito a la derecha. El botón es la fila entera.
	fila.chapa = Ui.make("Frame", fila.frame, { Size = UDim2.fromOffset(84, 40), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), BackgroundColor3 = COLORS.green, BorderSizePixel = 0 })
	marco(fila.chapa, 12)
	fila.accion = letra(Ui.text(fila.chapa, { Size = UDim2.new(1, -10, 1, -14), Position = UDim2.fromOffset(5, 7), TextXAlignment = Enum.TextXAlignment.Center }), 20)
	fila.frame.SelectionGained:Connect(function()
		enfoca(fila.frame)
	end)
	fila.frame.Activated:Connect(function()
		if fila.def then
			toca(fila.def)
		end
	end)
	filas[index] = fila
	return fila
end

-- El dibujo de cada encargo: su mineral, o un icono de los de siempre.
local ICONO = { paseo = "route", hangar = "robot", oficio = "star", fondo = "mine" }
local function dibuja(fila, def)
	if fila.dibujo == def.id then
		return
	end
	fila.dibujo = def.id
	if fila.icono then
		fila.icono:Destroy()
		fila.icono = nil
	end
	local mineral = if def.tipo == "mena" then def.pasos[1].id else nil
	if not Icons.setArt(fila.arte, mineral) then
		fila.icono = Ui.icon(fila.frame, ICONO[def.tipo] or "ore", { Name = "Icono", Size = UDim2.fromOffset(42, 42), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) })
	end
end

function EncargosController.repasa()
	if not lista then
		return
	end
	local on = datos ~= nil
	cabecera.frame.Visible, nota.frame.Visible = on, false
	if not on then
		for _, fila in filas do
			fila.frame.Visible = false
		end
		return
	end
	bioma = math.clamp(bioma, 1, math.max(abiertas, 1))
	local quien = Quests.byId[Encargos.QUIEN[bioma]]
	local cara = IconosTexto.personaje(quien.id) or "talk"
	if cabecera.cara ~= cara then
		if cabecera.icono then
			cabecera.icono:Destroy()
		end
		cabecera.cara = cara
		cabecera.icono = Ui.icon(cabecera.frame, cara, { Name = "Cara", Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0) })
	end
	local varias = abiertas > 1
	cabecera.antes.Visible, cabecera.luego.Visible = varias, varias
	cabecera.titulo.Text = "Encargos de " .. quien.name
	local hechos, total = 0, 0
	for _, def in Encargos.deBioma(bioma) do
		if datos.hechos[def.id] then
			hechos, total = hechos + 1, total + 1
		elseif Encargos.posible(def) then
			total += 1
		end
	end
	cabecera.texto.Text = string.format("%s  ·  %d de %d", Fields[bioma].name, hechos, total)

	local oferta = Encargos.oferta(bioma, datos.hechos, datos.activo)
	for i = 1, Encargos.A_LA_VISTA do
		local fila, def = filas[i] or nuevaFila(i), oferta[i]
		fila.def = def
		fila.frame.Visible = def ~= nil
		if def then
			local activo = datos.activo == def.id
			local curso = datos.curso and datos.curso[def.id]
			local paso = curso and def.pasos[curso[1]]
			local coins, tuercas = Encargos.premio(def)
			dibuja(fila, def)
			fila.titulo.Text = def.titulo
			fila.texto.Text = Encargos.frase(def)
			fila.monedas.Text, fila.tuercas.Text = NumberFormat(coins), tostring(tuercas)
			fila.cuenta.Text = if #def.pasos > 1 and curso and curso[1] > 1 then string.format("%d / %d", curso[1] - 1, #def.pasos)
				elseif paso and (paso.n or 1) > 1 and curso[2] > 0 then string.format("%d / %d", curso[2], paso.n) else ""
			fila.borde.Color = if activo then GOLD else COLORS.ink
			fila.accion.Text = if activo then "Dejar" else "Elegir"
			fila.chapa.BackgroundColor3 = if activo then COLORS.grey else COLORS.green
		end
	end
	-- Debajo, la última pista que te han dado aquí, para volver a leerla.
	local ultima = datos.pista and Encargos.byId[datos.pista]
	local frase = if #oferta == 0 then "¡Todo hecho aquí!" else nil
	if ultima and ultima.bioma == bioma then
		frase = (if frase then frase .. " " else "") .. "Pista: " .. ultima.pista
	end
	nota.frame.Visible = frase ~= nil
	nota.texto.Text = frase or ""
end

------------------------------------------------------------------ TARJETA DEL OBJETIVO
-- Pieza invisible en el sitio al que hay que ir: la flecha y las huellas de la guía van hacia una pieza.
local marca
local function senala(at: Vector3)
	if not marca or not marca.Parent then
		marca = Instance.new("Part")
		marca.Name = "SitioEncargo"
		marca.Anchored, marca.CanCollide, marca.CanQuery, marca.CanTouch = true, false, false, false
		marca.Transparency, marca.Size = 1, Vector3.new(2, 1, 2)
		local folder = Instance.new("Folder")
		folder.Name = "GuiaEncargo"
		marca.Parent = folder
		folder.Parent = workspace
	end
	marca.Position = at
	return marca
end

local function llano(v: Vector3): number
	return math.sqrt(v.X ^ 2 + v.Z ^ 2)
end

-- El tramo que toca del camino a pie: el más cercano, o el siguiente si ya está al lado o lo ha pasado.
local function tramo(root, camino)
	local best, distance = #camino, math.huge
	for i, at in camino do
		local d = llano(at - root.Position)
		if d < distance then
			best, distance = i, d
		end
	end
	local after = camino[best + 1]
	if after and (distance < 14 or llano(after - root.Position) < llano(after - camino[best])) then
		best += 1
	end
	return camino[best]
end

-- La roca más cercana de esa zona que cumpla `vale`, o nil.
local function roca(root, zona, vale)
	local best, distance = nil, 200
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:IsA("BasePart") and rock:GetAttribute("FieldId") == zona and not rock:GetAttribute("OwnerId") and not rock:GetAttribute("Starter") then
			local d = (rock.Position - root.Position).Magnitude
			if d < distance and vale(rock) then
				best, distance = rock, d
			end
		end
	end
	return best
end

-- Cómo se reconoce la roca del truco de cada zona (MechanicsService). Donde no hay ninguna, lo explica la tarjeta.
local SENAL = { [2] = "Mini", [3] = "Pearl", [4] = "Explosive", [7] = "Ice", [10] = "Giant", [12] = "Charged" }
local function especial(zona)
	return function(rock)
		if zona == 1 then
			return rock:FindFirstChild("Mark") ~= nil
		end
		local value = SENAL[zona] and rock:GetAttribute(SENAL[zona])
		return value ~= nil and value ~= false and value ~= 0
	end
end

local LEJOS = 420 -- studs: más allá, mejor viajar que seguir una flecha
local PUERTA = 150 -- studs: en la avenida, junto a su arco, se entra andando

local aPie = nil -- «mirador_3»: el sitio al que lleva ahora la flecha

local function objetivo(state, how)
	local def, root = puesto(), raiz()
	if not def or not root or (state and state.backpackCount >= state.backpackCapacity) then
		return nil
	end
	-- Si has entrado por tu cuenta en otra parcela, no te pide que vuelvas: el encargo espera y manda la tarjeta de
	-- siempre. En la plaza, o donde lo elegiste, sí dice a dónde ir.
	local here = Zonas.at(root.Position)
	if here and here ~= def.bioma and here ~= elegidoEn then
		return nil
	end
	local paso = def.pasos[datos.paso or 1]
	local n, goal = datos.cuenta or 0, paso.n or 1
	local progress, count = nil, nil
	if goal > 1 then
		progress, count = n / goal, string.format("%d / %d", n, goal)
	end
	local function di(head, text, where)
		return "encargo", head, text, progress, where, def.titulo, count
	end
	local zona = Fields[def.bioma]
	local viaja = Quests.viajaZona(def.bioma)

	if paso.que == "ir" then
		local sitio = Encargos.destino(def.bioma, paso.a)
		if not sitio then
			return nil
		end
		local camino = table.clone(sitio.ruta or {})
		table.insert(camino, sitio.pos)
		local at = tramo(root, camino)
		local cerca = llano(at - root.Position) <= LEJOS
		if paso.a == "hangar" then
			return di("Visita el hangar", if cerca then "Ahí se construyen los mecas" else "Está en la plaza", if cerca then senala(at) else nil)
		elseif not cerca then
			return di(viaja, "Toca PARCELAS", nil)
		end
		aPie = sitio.clave
		return di(if paso.a == "mirador" then "Sube al mirador" else "Busca " .. sitio.nombre, sitio.pista or sitio.nombre, senala(at))
	elseif here ~= def.bioma then
		-- El centro de su arco, a ras de suelo (el mismo punto que MapBuilder).
		local arco = zona.center + Vector3.new(if zona.entry == "E" then Zonas.HALF - 2 else 2 - Zonas.HALF, 0, 0)
		if (arco - root.Position).Magnitude <= PUERTA then
			return di("Entra por el arco", zona.name, senala(arco))
		end
		return di(viaja, "Toca PARCELAS", nil)
	elseif paso.que == "mena" then
		local rock = roca(root, def.bioma, function(r)
			return r:GetAttribute("RockId") == paso.id
		end)
		return di("Consigue " .. paso.id, if rock then how.pick else "Rompe rocas y baja de capa: saldrá", rock or "Roca")
	elseif paso.que == "truco" then
		return di(zona.missions[3].text, zona.hint, roca(root, def.bioma, especial(def.bioma)))
	end
	local map = workspace:FindFirstChild("Map")
	local model = map and map:FindFirstChild(zona.name)
	local capa = model and model:GetAttribute("Nivel") or 1
	if capa < paso.capa then
		return di("Baja a la capa " .. paso.capa, string.format("Rompe todas las rocas: quedan %d", model and model:GetAttribute("Quedan") or 0), "Roca")
	end
	return di("Pica las rocas de aquí", how.pick, "Roca")
end

-- Gancho de GuideController.objective: clave, título, detalle, progreso, destino, sitio y cuenta; nil si no hay
-- encargo puesto o si antes hay que vender. «Roca» como destino = la roca más a mano, que la busca la guía.
function EncargosController.objetivo(state, how)
	aPie = nil
	local out = table.pack(objetivo(state, how))
	if player:GetAttribute("GuiaRuta") ~= aPie then
		player:SetAttribute("GuiaRuta", aPie) -- la luciérnaga de Exploración va al mismo sitio que la flecha
	end
	return table.unpack(out, 1, out.n)
end

------------------------------------------------------------------ ARRANQUE
-- Los tablones solo invitan cuando ya hay encargos: durante la guía de Bujía, una sola cosa a la vez.
local function tablon(prompt)
	prompt.Enabled = datos ~= nil
end

-- Llega un QuestState nuevo.
function EncargosController.pinta(state)
	local antes = datos ~= nil
	datos, abiertas = state.encargos, state.zones or 1
	if datos then
		datos.hechos = datos.hechos or {}
		Encargos.hangar = datos.hangar
	end
	if antes ~= (datos ~= nil) then
		for _, prompt in CollectionService:GetTagged("TablonEncargos") do
			tablon(prompt)
		end
	end
	if datos and not antes then
		bioma = zonaInicial()
	end
	EncargosController.repasa()
end

-- list y panel = los de Misiones; abre() enseña la ventana; muestra(fila) la deja entera a la vista en la lista.
function EncargosController.monta(list, panel, abre, muestra)
	lista, ventana, enfoca = list, panel, muestra
	local frame = Ui.make("Frame", list, { Name = "Encargos", Size = UDim2.new(1, -14, 0, 58), BackgroundColor3 = COLORS.panel:Lerp(COLORS.blue, 0.35), BorderSizePixel = 0, LayoutOrder = EncargosController.ORDEN, Visible = false })
	marco(frame, 10)
	cabecera = { frame = frame }
	cabecera.titulo = Ui.text(frame, { Size = UDim2.new(1, -170, 0, 22), Position = UDim2.fromOffset(58, 7), TextColor3 = GOLD })
	cabecera.texto = Ui.text(frame, { Size = UDim2.new(1, -170, 0, 18), Position = UDim2.fromOffset(58, 31) })
	cabecera.antes, cabecera.luego = flecha("<", -58, -1), flecha(">", -7, 1)
	nota = { frame = Ui.make("Frame", list, { Name = "Pista", Size = UDim2.new(1, -14, 0, 40), BackgroundTransparency = 1, LayoutOrder = EncargosController.ORDEN + 9, Visible = false }) }
	nota.texto = letra(Ui.text(nota.frame, { Size = UDim2.new(1, -16, 1, -4), Position = UDim2.fromOffset(8, 2), TextWrapped = true, TextColor3 = Color3.fromRGB(205, 222, 255) }), 16)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible and datos then
			bioma = if pedida and pedida <= abiertas then pedida else zonaInicial()
			pedida = nil
			EncargosController.repasa()
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who == player and prompt:HasTag("TablonEncargos") and datos and not panel.Visible then
			pedida = prompt:GetAttribute("Bioma")
			abre()
		end
	end)
	for _, prompt in CollectionService:GetTagged("TablonEncargos") do
		tablon(prompt)
	end
	CollectionService:GetInstanceAddedSignal("TablonEncargos"):Connect(tablon)
	require(script.Parent.GuideController).encargo = EncargosController.objetivo
end

return EncargosController
