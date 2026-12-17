-- Reparto del HUD por zonas (bóveda: "HUD Design", "Safe Areas and Insets", "Phone and Tablet UI").
-- Un solo sitio decide dónde va cada pieza y cuándo se aparta, para que los módulos no se pisen:
--   * Arriba al centro: la banda de recursos (HudController).
--   * Arriba a la derecha, en columna y sin solaparse: la tarjeta del objetivo (GuideController),
--     los avisos de evento (copos, Megaveta) y el carril de avisos (Toasts, uno a la vez).
--   * Izquierda: los accesos (HudController). En pantallas bajas se pliegan en un botón «Menú».
--   * Abajo a la izquierda: el nivel (QuestController). En móvil va dentro del menú.
--   * El centro queda libre para jugar.
-- Estados: con una ventana centrada abierta (atributo VentanaCentro) se apartan accesos, tarjeta
-- y eventos; al taladrar sin parar (atributo Taladrando) se pliega lo secundario tras 0,5 s y
-- vuelve 0,8 s después de soltar. Los avisos nunca se ocultan (una compra siempre se confirma).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local HudLayout = {}

local MARGIN, GAP = 14, 8
local gui, scale, right, events, lane
local changed = Instance.new("BindableEvent")
HudLayout.Changed = changed.Event -- se dispara al cambiar el tamaño de pantalla o el estado
HudLayout.folded = false

local function viewport()
	return workspace.CurrentCamera.ViewportSize
end

-- Misma escala que el resto de la interfaz (Ui.scaled), para que todo encaje.
function HudLayout.scale()
	local view = viewport()
	return math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
end

-- Pantalla baja o estrecha (móvil en horizontal, ventana pequeña): HUD compacto.
function HudLayout.compact()
	local view = viewport()
	return view.Y < 500 or view.X < 700
end

function HudLayout.windowOpen()
	return player:GetAttribute("VentanaCentro") == true
end

local function make(class, parent, props)
	local object = Instance.new(class)
	for key, value in props or {} do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function place()
	if not gui then
		return
	end
	scale.Scale = HudLayout.scale()
	-- Bajo la barra de Roblox si ésta ocupa la esquina derecha; si no, pegado arriba.
	local inset = GuiService.TopbarInset
	local top = if inset.Max.X > 0 and inset.Max.X < viewport().X - 40 then inset.Max.Y + 6 else 8
	right.Position = UDim2.new(1, -MARGIN, 0, top)
	changed:Fire()
end

local function build()
	gui = make("ScreenGui", nil, { Name = "DrillverseHudDerecha", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	right = make("Frame", gui, {
		Name = "ColumnaDerecha", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	scale = make("UIScale", right)
	make("UIListLayout", right, {
		Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	})
	events = make("Frame", right, {
		Name = "Eventos", LayoutOrder = 2, Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	})
	make("UIListLayout", events, {
		Padding = UDim.new(0, GAP), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Right, Wraps = true,
	})
	lane = make("Frame", right, { Name = "Avisos", LayoutOrder = 3, Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
	gui.Parent = player:WaitForChild("PlayerGui")
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
	place()
end

local function ensure()
	if not gui then
		build()
	end
end

-- Contenedores de la columna derecha (para la tarjeta, los eventos y los avisos).
function HudLayout.rightColumn()
	ensure()
	return right
end
function HudLayout.eventRow()
	ensure()
	return events
end
function HudLayout.toastLane()
	ensure()
	return lane
end

-- Mete en una zona una pieza creada por otro módulo. La escala la pone la zona y la posición
-- deja de importar (la coloca la lista).
function HudLayout.adopt(frame, parent, order)
	-- Su escala propia se queda en 1 (no se borra: algún módulo la consulta por nombre).
	for _, child in frame:GetChildren() do
		if child:IsA("UIScale") then
			child.Scale = 1
			child:GetPropertyChangedSignal("Scale"):Connect(function()
				if child.Scale ~= 1 then
					child.Scale = 1
				end
			end)
		end
	end
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.LayoutOrder = order or 0
	frame.Parent = parent
end

-- Para que un módulo pida recolocar tras cambiar algo suyo (por ejemplo el atributo Oculta).
function HudLayout.refresh()
	changed:Fire()
end

-- Plegado al taladrar: 0,5 s después de empezar se pliega; 0,8 s después de soltar vuelve.
local foldToken = 0
local function onDrilling()
	foldToken += 1
	local token = foldToken
	local drilling = player:GetAttribute("Taladrando") == true
	task.delay(drilling and 0.5 or 0.8, function()
		if token == foldToken and HudLayout.folded ~= drilling then
			HudLayout.folded = drilling
			changed:Fire()
		end
	end)
end

function HudLayout.start()
	ensure()
	player:GetAttributeChangedSignal("Taladrando"):Connect(onDrilling)
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(function()
		changed:Fire()
	end)
	-- Con una ventana centrada abierta, los eventos se apartan (la tarjeta se aparta sola y los
	-- avisos nunca: una compra siempre se confirma).
	HudLayout.Changed:Connect(function()
		events.Visible = not HudLayout.windowOpen()
	end)
end

return HudLayout
