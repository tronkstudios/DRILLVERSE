-- Las capas de la mina en pantalla. Las cuenta el servidor (MinaNiveles) y llegan como atributos del modelo de cada
-- parcela: Nivel, Quedan, Total, Destino, Fase, Baja y Cueva (studs que baja el suelo; nil si esa mina no tiene cueva).
--   * ficha: dentro de una mina, bajo la meta, «CAPA 2 de 6» y las rocas que quedan para que el suelo se rompa;
--   * debajo, en tu última zona abierta, las seis capas que llevas para abrir la siguiente (Config/Regiones);
--   * avisos: convierte esos cambios en Shared/CapaEventos (el suelo cruje, cede, aterrizas...). Ahí se conectan los
--     efectos, el sonido y la guía; si nadie atiende la rotura, aquí hay una sencilla de reserva.
-- No bloquea nada ni para los controles.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CapaEventos = require(Shared.CapaEventos)
local Fields = require(Shared.Config.Fields)
local Icons = require(Shared.Icons)
local Niveles = require(Shared.Config.Niveles)
local Regiones = require(Shared.Config.Regiones)
local Zonas = require(Shared.Zonas)
local VFX = require(script.Parent.Parent.Combat.VFX)
local HudLayout = require(script.Parent.HudLayout)
local Motion = require(script.Parent.Motion)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Theme)

local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(255, 214, 90)
local FILA, META = 24, 18 -- alto de cada fila de la ficha
local POZO = 50 -- media anchura del hueco de una mina (mapa/4-cuevas.luau)
local LESSONS = 2 -- veces que se explica por qué conviene bajar

local MinaNivel = {}
local chip, title, count, setBar, meta, metaText
local pips: { any } = {} -- las seis capas que abren la zona siguiente
local place: (() -> ())? = nil
local current: number? = nil -- mina en la que estás
local partida: any = nil -- lo último que ha mandado el servidor (HudController)
local told = 0

local function modelOf(id: number): Instance?
	local map = workspace:FindFirstChild("Map")
	return map and map:FindFirstChild(Fields[id].name)
end

local function raiz(): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

------------------------------------------------------------------ LO QUE DICE (sin pantalla: se prueba)
function MinaNivel.texto(nivel: number, narrow: boolean?): string
	return if narrow then "CAPA " .. nivel else string.format("CAPA %d de %d", nivel, Niveles.MAX)
end

-- cede = al acabar esta fila el suelo se rompe (la última capa aguanta y la fila vuelve a salir).
function MinaNivel.quedan(n: number, cede: boolean?): string
	return if n <= 0 then (if cede then "¡Abajo!" else "¡Otra fila!") elseif n == 1 then "¡Queda 1!" else "Quedan " .. n
end

-- La fila de abajo: qué zona se abre con las capas de esta mina y cuántas llevas. nil si ya está abierta.
function MinaNivel.meta(state: any, zona: number, capas: number, narrow: boolean?): (string?, number)
	local siguiente = Fields[zona + 1]
	if not state or state.zones ~= zona or not siguiente then
		return nil, 0
	elseif Regiones.falta(state, zona + 1) == "taladro" then
		return if narrow then "Falta taladro" else Regiones.texto(state, zona + 1), Regiones.CAPAS
	end
	return if narrow then "Siguiente zona" else "Abre " .. siguiente.name, capas
end

------------------------------------------------------------------ FICHA
-- La monta HudController: band y goal son su banda de recursos y su meta.
function MinaNivel.ficha(gui: Instance, band: Frame, goal: Frame, scaled: (Frame) -> ())
	chip = Theme.card(gui, {
		Name = "MinaNivel", Size = UDim2.fromOffset(300, FILA), AnchorPoint = Vector2.new(0.5, 0), Visible = false,
	}, Theme.COLORS.panel, Theme.COLORS.ink, 12)
	chip:FindFirstChild("Borde").Thickness = 2
	scaled(chip)
	local fila = Theme.make("Frame", { Name = "Fila", Size = UDim2.new(1, 0, 0, FILA), BackgroundTransparency = 1 }, chip)
	Icons.new(fila, "mine", { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), ZIndex = 2 })
	title = Theme.text(fila, "caption", { Name = "Capa", Size = UDim2.new(0.42, -34, 1, 0), Position = UDim2.fromOffset(34, 0), TextColor3 = GOLD, ZIndex = 2 })
	local bar
	bar, setBar = Theme.bar(fila, { Name = "Barra", Size = UDim2.new(0.3, 0, 0, 8), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.42, 0.5), ZIndex = 2 }, Theme.COLORS.info)
	bar.Fill.ZIndex = 3
	count = Theme.text(fila, "caption", { Name = "Quedan", Size = UDim2.new(0.28, -16, 1, 0), Position = UDim2.new(0.72, 6, 0, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2 })
	meta = Theme.make("Frame", { Name = "Siguiente", Size = UDim2.new(1, 0, 0, META), Position = UDim2.fromOffset(0, FILA - 2), BackgroundTransparency = 1, Visible = false }, chip)
	metaText = Theme.text(meta, "caption", { Name = "Texto", Position = UDim2.fromOffset(12, 0), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2 })
	for i = 1, Regiones.CAPAS do
		local back, set = Theme.bar(meta, { Name = "Capa" .. i, AnchorPoint = Vector2.new(1, 0.5), ZIndex = 2 }, GOLD)
		back.Fill.ZIndex = 3
		pips[i] = { back = back, set = set }
	end
	place = function()
		local s = HudLayout.scale()
		local compact = HudLayout.compact()
		local top = band.AbsolutePosition.Y + band.AbsoluteSize.Y + 5
		if goal.Visible then
			top += 26 * s + 4
		end
		local width = if compact then HudLayout.bandWidth() else 330
		local narrow = width < 280
		local model = current and modelOf(current)
		-- La fila de la zona siguiente se aparta al taladrar sin parar en el móvil y mientras guía Bujía (una meta a la vez).
		local texto, capas = MinaNivel.meta(partida, current or 0, player:GetAttribute("MisCapas") or 0, narrow)
		local two = texto ~= nil and player:GetAttribute("GuiaNino") ~= true and not (compact and HudLayout.folded)
			and top + (FILA + META) * s <= HudLayout.joystickTop()
		local tall = if two then FILA + META else FILA
		meta.Visible = two
		if two then
			local wide, step = if narrow then 10 else 15, if narrow then 12 else 18
			metaText.Text = texto
			metaText.Size = UDim2.new(1, -24 - step * Regiones.CAPAS, 1, 0)
			for i, pip in pips do
				pip.back.Size = UDim2.fromOffset(wide, 8)
				pip.back.Position = UDim2.new(1, -10 - (Regiones.CAPAS - i) * step, 0.5, 0)
				pip.set(capas - i + 1, nil, true)
			end
		end
		chip.Position = UDim2.fromOffset(band.AbsolutePosition.X + band.AbsoluteSize.X / 2, top)
		chip.Size = UDim2.fromOffset(width, tall)
		-- Ni con una ventana, ni con la bandeja del menú, ni en combate, ni donde llegaría al joystick.
		chip.Visible = model ~= nil and model:GetAttribute("Nivel") ~= nil and not HudLayout.windowOpen() and not HudLayout.menuOpen()
			and top + tall * s <= HudLayout.joystickTop() and (player:GetAttribute("CombatField") or 0) == 0
		HudLayout.setRow(if chip.Visible then tall + 4 else 0)
	end
	for _, signal in { band:GetPropertyChangedSignal("AbsoluteSize"), band:GetPropertyChangedSignal("AbsolutePosition"), goal:GetPropertyChangedSignal("Visible"), HudLayout.Changed } do
		signal:Connect(place)
	end
	place()
	return chip
end

local function refresh()
	if not chip then
		return
	end
	local model = current and modelOf(current)
	if model then
		local nivel, left, total = model:GetAttribute("Nivel") or 1, model:GetAttribute("Quedan") or 0, model:GetAttribute("Total") or 1
		title.Text = MinaNivel.texto(nivel, chip.Size.X.Offset < 280)
		count.Text = MinaNivel.quedan(left, model:GetAttribute("Cueva") ~= nil and nivel < Niveles.MAX)
		count.TextColor3 = if left <= 3 then Theme.COLORS.info else Theme.COLORS.text
		setBar(1 - left / math.max(total, 1), nil, true)
	end
	if place then
		place()
	end
end

-- HudController, con cada cambio de la partida: qué zona es la última abierta y qué taladro llevas.
function MinaNivel.estado(state: any)
	partida = state
	refresh()
end

------------------------------------------------------------------ AVISOS
local function lanza(nombre: string, id: number, model: Instance, nivel: number, destino: number, mio: boolean?)
	local centro, paso = Fields[id].center, model:GetAttribute("Cueva") or 0
	local function suelo(n: number): number
		return centro.Y - paso * (n - 1)
	end
	CapaEventos.lanzar(nombre, {
		parcela = id, nivel = nivel, destino = destino,
		centro = Vector3.new(centro.X, suelo(nivel), centro.Z), medio = Vector3.new(POZO, 1, POZO),
		suelo = suelo(destino), caida = suelo(nivel) - suelo(destino), dura = Niveles.PAUSA,
		dentro = id == current, mio = mio == true,
	})
end

local function lesson(text: string)
	if told < LESSONS then
		told += 1
		task.delay(0.25, function()
			local line = VFX.slam(text, Color3.new(1, 1, 1), 1.6, 0.4)
			line.Size, line.Rotation = UDim2.fromScale(0.7, 0.055), 0
		end)
	end
end

-- El suelo acaba de ceder: si estabas encima, espera a que pises la capa de abajo.
local function cae(id: number, model: Instance, nivel: number, destino: number)
	local root = raiz()
	if id ~= current or not root then
		return
	end
	local paso = model:GetAttribute("Cueva") or 0
	local suelo = Fields[id].center.Y - paso * (nivel - 1)
	local d = root.Position - Fields[id].center
	if not CapaEventos.atendido("efectos", "suelo_roto") and not Motion.reduced() then
		VFX.shake(0.55, 1.1)
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			VFX.dust(root.Position + Vector3.new(math.cos(a) * 15, -2.4, math.sin(a) * 15), Fields[id].stone:Lerp(Color3.new(1, 1, 1), 0.35), 9)
		end
	end
	if not SoundController.hasSample("capa_quiebra") then
		SoundController.play("planta_down", nil, 1 - (destino - 1) * 0.06)
	end
	if math.abs(d.X) > POZO or math.abs(d.Z) > POZO or root.Position.Y < suelo then
		return -- en la orilla, en la escalera o ya más abajo
	end
	local limit = os.clock() + 4
	while os.clock() < limit do
		task.wait(0.03)
		root = raiz()
		local humanoid = root and root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then
			return
		elseif root.Position.Y < suelo - paso * 0.5 and humanoid.FloorMaterial ~= Enum.Material.Air then
			lanza("capa_llegada", id, model, destino, destino, true)
			return
		end
	end
end

local function watch(id: number, model: Instance)
	local baja, nivel = model:GetAttribute("Baja") or 0, model:GetAttribute("Nivel") or 1
	local rota = false -- entre la última roca y la fila siguiente
	model:GetAttributeChangedSignal("Baja"):Connect(function()
		local now = model:GetAttribute("Baja") or 0
		if now > baja then
			-- Destino llega antes que Baja: si no cambia, es el fondo.
			local from, to = model:GetAttribute("Nivel") or 1, model:GetAttribute("Destino") or 1
			rota = true
			if from ~= to and model:GetAttribute("Cueva") then
				lanza("capa_agotada", id, model, from, to)
				if id == current then
					VFX.slam("¡EL SUELO SE ROMPE!", Color3.new(1, 1, 1), Niveles.PAUSA - 0.1, 0.3)
				end
			else
				lanza("capa_fondo", id, model, from, from)
				if id == current then
					VFX.slam(if from == to then "¡OTRA FILA!" else "¡CAPA " .. to .. "!", GOLD, 1.3, 0.3)
					lesson(if from == to then "El fondo: aquí están los mejores" else "Cada capa, mejores minerales")
				end
			end
		end
		baja = now
	end)
	model:GetAttributeChangedSignal("Fase"):Connect(function()
		local fase, to = model:GetAttribute("Fase"), model:GetAttribute("Destino") or 1
		if fase == "cae" then
			local from = math.max(to - 1, 1)
			lanza("suelo_roto", id, model, from, to)
			task.spawn(cae, id, model, from, to)
		elseif fase == "pica" then
			local now = model:GetAttribute("Nivel") or 1
			rota = false
			lanza("capa_lista", id, model, now, now)
			if id == current and model:GetAttribute("Cueva") and now > 1 and baja > 0 and now ~= nivel then
				VFX.slam("¡CAPA " .. now .. "!", GOLD, 1.3, 0.3)
				lesson("Más hondo, mejores minerales")
			end
			nivel = now
			refresh()
		end
	end)
	model:GetAttributeChangedSignal("Nivel"):Connect(function()
		local now = model:GetAttribute("Nivel") or 1
		if now < nivel and not rota then -- vacía un rato: la mina vuelve arriba
			nivel = now
			lanza("capa_reinicio", id, model, now, now)
		end
	end)
	for _, name in { "Nivel", "Quedan" } do
		model:GetAttributeChangedSignal(name):Connect(function()
			if id == current then
				refresh()
			end
		end)
	end
end

function MinaNivel.actual(): number?
	return current
end

function MinaNivel.start()
	local map = workspace:WaitForChild("Map")
	for id, field in Fields do
		task.spawn(function()
			local model = map:WaitForChild(field.name, 60)
			if model then
				watch(id, model)
			end
		end)
	end
	for _, name in { "CombatField", "GuiaNino", "MisCapas" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	task.spawn(function()
		while true do
			local root = raiz()
			local id = root and Zonas.at(root.Position)
			if id ~= nil and not Fields[id] then
				id = nil
			end
			if id ~= current then
				current = id
				refresh()
			end
			task.wait(0.3)
		end
	end)
end

return MinaNivel
