-- Puertas de viaje de la región 1 (cliente): candado sobre la entrada de cada sitio que aún no tienes
-- abierto, con su aviso «Ver qué falta» en vez de «Viajar», y el cartel a pantalla completa mientras
-- cambias de mapa (atributo Viajando del jugador, lo pone TravelService). Solo pinta: el servidor
-- decide si se entra y dice lo que falta.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(Shared.Icons)
local Mapas = require(Shared.Config.Mapas)
local Ui = require(script.Parent.Ui)

local BosqueController = {}
BosqueController.LONGEST = 8 -- segundos: si algo va mal, el cartel se quita solo
local TAG = "PuertaViaje"
local zones = 1 -- última zona abierta (estado del servidor)

local function badge(door)
	local gui = door:FindFirstChild("Candado")
	if gui then
		return gui
	end
	gui = Instance.new("BillboardGui")
	gui.Name = "Candado"
	gui.Size = UDim2.fromOffset(150, 110)
	gui.StudsOffset = Vector3.new(0, 1, 3) -- 3 studs hacia la cámara: la luz del portal no lo corta
	gui.MaxDistance = 130
	gui.LightInfluence = 0
	gui.Parent = door
	Icons.new(gui, "lock", { Name = "Icono", Size = UDim2.fromOffset(70, 70), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
	local text = Instance.new("TextLabel")
	text.Name = "Texto"
	text.Size = UDim2.new(1, 0, 0, 34)
	text.Position = UDim2.fromOffset(0, 72)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.2
	text.Text = "CERRADA"
	text.Parent = gui
	return gui
end

-- Zona que hay que tener abierta para pasar por esa puerta.
local function needed(door): number
	local id = door:GetAttribute("Zona")
	local map = Mapas.byId(id)
	return map and (map.minZone or map.zone) or 1
end

local function refresh(door)
	if not door:IsA("BasePart") then
		return
	end
	local open = zones >= needed(door)
	if not open or door:FindFirstChild("Candado") then
		badge(door).Enabled = not open
	end
	local prompt = door:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = if open then "Viajar" else "Ver qué falta"
	end
end

function BosqueController.setZones(value)
	zones = value or 1
	for _, door in CollectionService:GetTagged(TAG) do
		refresh(door)
	end
end

------------------------------------------------------------------ CARTEL DE VIAJE
local function buildScreen(player)
	local layer = Instance.new("ScreenGui")
	layer.Name = "CartelViaje"
	layer.ResetOnSpawn = false
	layer.IgnoreGuiInset = true
	layer.DisplayOrder = 60
	layer.Enabled = false
	local veil = Instance.new("CanvasGroup")
	veil.Name = "Velo"
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Color3.fromRGB(22, 36, 61)
	veil.BorderSizePixel = 0
	veil.GroupTransparency = 1
	veil.Parent = layer
	Icons.new(veil, "zone", { Name = "Icono", Size = UDim2.fromOffset(110, 110), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.48) })
	local text = Instance.new("TextLabel")
	text.Name = "Texto"
	text.AnchorPoint = Vector2.new(0.5, 0)
	text.Position = UDim2.fromScale(0.5, 0.52)
	text.Size = UDim2.new(0.8, 0, 0, 54)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Parent = veil
	layer.Parent = player:WaitForChild("PlayerGui")
	return layer, veil, text
end

local function travelScreen()
	local player = Players.LocalPlayer
	local layer, veil, text = buildScreen(player)
	local turn = 0
	local function fade(to, seconds)
		local tween = TweenService:Create(veil, TweenInfo.new(if Ui.reducedMotion() then 0.05 else seconds), { GroupTransparency = to })
		tween:Play()
		return tween
	end
	local function hide(mine)
		task.wait(0.25) -- un respiro para que se dibuje el sitio nuevo
		if turn ~= mine then
			return
		end
		fade(1, 0.35).Completed:Wait()
		if turn == mine then
			layer.Enabled = false
		end
	end
	player:GetAttributeChangedSignal("Viajando"):Connect(function()
		turn += 1
		local mine = turn
		local name = player:GetAttribute("Viajando")
		if not name then
			hide(mine)
			return
		end
		text.Text = "Viajando a " .. name .. "..."
		layer.Enabled = true
		fade(0, 0.2)
		task.delay(BosqueController.LONGEST, function()
			if turn == mine then
				hide(mine)
			end
		end)
	end)
end

function BosqueController.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(door)
		task.defer(refresh, door) -- el aviso llega detrás de la pieza
	end)
	for _, door in CollectionService:GetTagged(TAG) do
		refresh(door)
	end
	task.spawn(travelScreen)
end

return BosqueController
