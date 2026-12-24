-- Ventana de la Caja Fuerte y su tutorial (reglas en Config/CajaFuerte y docs/regiones/PLAN.md §5).
-- Solo enseña y pide: el servidor (CajaFuerteService) guarda, vende y cierra cada paso del tutorial.
--   * Se abre con OpenShop "Caja" (puerta de la Caja, viaje «Caja») o con CajaController.open(),
--     por ejemplo desde la pestaña «Caja Fuerte» del vendedor de cada región.
--   * VENDER TODO pide "Vender"; si no estás junto a una puerta o un vendedor, el servidor dice
--     adónde ir y el botón lo recuerda.
--   * Tutorial: CajaFuerteTuto trae (paso, datos del paso, frases). Bujía o el vendedor lo dicen con
--     balbuceo y texto corto, y el foco señala `target` (si está en pantalla).
--   * El mapa avisa con CajaController.mapOpened() al abrirse (paso 5); si no, el servidor lo cierra
--     solo a los 10 s.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CajaFuerte = require(Shared.Config.CajaFuerte)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local BujiaDialogue = require(script.Parent.BujiaDialogue)
local Spotlight = require(script.Parent.Spotlight)
local UiKit = require(script.Parent.UiKit)

local COLORS = UiKit.COLORS
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local GOLD = Color3.fromRGB(255, 205, 70)
local player = Players.LocalPlayer

local CajaController = {}
local remote
local window, setBar, list, total, sellButton, hint
local info = nil
local rows = {}

local function ask(action)
	if not remote then
		return false
	end
	local ok, success, result = pcall(remote.InvokeServer, remote, action)
	if ok and type(result) == "table" then
		info = result
	end
	return ok and success == true
end

local function render()
	if not window or not info then
		return
	end
	for _, row in rows do
		row:Destroy()
	end
	table.clear(rows)
	for i, ore in info.ores or {} do
		local row = UiKit.box(list, { Size = UDim2.new(1, -8, 0, 40), LayoutOrder = i }, COLORS.row, 10)
		Icons.setArt(Icons.art(row, { Size = UDim2.fromOffset(32, 32), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) }), tostring(ore.id))
		UiKit.label(row, { Size = UDim2.new(0.6, -36, 1, 0), Position = UDim2.fromOffset(48, 0), Text = string.format("%s  x%s", ore.id, NumberFormat(ore.n)), TextXAlignment = LEFT }, true)
		UiKit.label(row, { Size = UDim2.new(0.4, -20, 1, 0), Position = UDim2.new(0.6, 0, 0, 0), Text = NumberFormat(math.floor(ore.coins)), TextXAlignment = RIGHT, TextColor3 = GOLD }, true)
		table.insert(rows, row)
	end
	if #rows == 0 then
		local empty = UiKit.label(list, { Size = UDim2.new(1, -8, 0, 60), Text = "Vacía. Tus robots la llenan mientras pican.", TextColor3 = COLORS.soft }, true)
		table.insert(rows, empty)
	end
	local fraction = (info.capacity or 1) > 0 and (info.coins or 0) / info.capacity or 0
	setBar(fraction, if info.full then "¡Llena! Vende para que tus robots sigan" else string.format("%d %% llena", math.floor(fraction * 100)), if info.full then COLORS.red else COLORS.green)
	total.Text = string.format("Te pagan: %s monedas", NumberFormat(info.pay or 0))
	sellButton.setColor(if (info.units or 0) > 0 and info.near then COLORS.green else COLORS.grey)
	hint.Text = if info.near then "" else "Ve a tu Caja Fuerte o a un vendedor para vender"
end

local function build()
	local gui = UiKit.new("ScreenGui", { Name = "CajaFuerte", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	window = UiKit.window(gui, "Caja", string.upper(CajaFuerte.NAME), "chestOpen", COLORS.gold, Vector2.new(560, 480), {})
	window.frame:AddTag("PanelGrande")
	UiKit.label(window.frame, { Size = UDim2.new(1, -36, 0, 22), Position = UDim2.fromOffset(18, 62), Text = "Lo que guardan tus robots. Nunca se pierde.", TextXAlignment = LEFT, TextColor3 = COLORS.soft }, true)
	local bar
	setBar, bar = UiKit.bar(window.frame, { Size = UDim2.new(1, -36, 0, 30), Position = UDim2.fromOffset(18, 90) }, COLORS.green)
	bar.Name = "Capacidad"
	list = UiKit.grid(window.frame, { Size = UDim2.new(1, -36, 0, 220), Position = UDim2.fromOffset(18, 128) }, Vector2.new(500, 40))
	local layout = list:FindFirstChildOfClass("UIGridLayout")
	if layout then
		layout:Destroy()
	end
	UiKit.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	total = UiKit.label(window.frame, { Size = UDim2.new(1, -36, 0, 26), Position = UDim2.fromOffset(18, 354), Text = "", TextColor3 = GOLD })
	hint = UiKit.label(window.frame, { Size = UDim2.new(1, -36, 0, 18), Position = UDim2.fromOffset(18, 380), Text = "", TextColor3 = COLORS.soft }, true)
	sellButton = UiKit.button(window.frame, { Size = UDim2.new(1, -36, 0, 56), Position = UDim2.new(0, 18, 1, -70) }, "VENDER TODO", COLORS.green, "coin", function()
		if not ask("Vender") then
			sellButton.shake()
		end
		render()
	end)
	sellButton.frame:SetAttribute("Tutorial", "venderTodo")
end

function CajaController.open(newInfo)
	if not window then
		build()
	end
	if type(newInfo) == "table" then
		info = newInfo
	else
		ask("Estado")
	end
	render()
	window.open()
end

-- Lo llama el mapa al abrirse (paso «Pon más robots en más minas»).
function CajaController.mapOpened()
	task.spawn(ask, "Mapa")
end

local function onTutorial(step, def, lines)
	if type(lines) == "table" and #lines > 0 then
		BujiaDialogue.start()
		BujiaDialogue.say(lines)
	end
	if type(def) == "table" and type(def.target) == "string" then
		task.delay(0.5, function()
			Spotlight.show(def.target, def.goal, { seconds = 8 })
		end)
	end
end

function CajaController.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = remotes:WaitForChild("CajaFuerte", 30)
	if not remote then
		return
	end
	remotes.OpenShop.OnClientEvent:Connect(function(key, payload)
		if key == "Caja" then
			CajaController.open(payload)
		end
	end)
	remotes:WaitForChild("CajaFuerteTuto").OnClientEvent:Connect(onTutorial)
	remotes.State.OnClientEvent:Connect(function(state)
		if type(state) == "table" and type(state.caja) == "table" and window and window.frame.Visible then
			local near = info and info.near
			info = state.caja
			info.near = near
			render()
		end
	end)
end

return CajaController
