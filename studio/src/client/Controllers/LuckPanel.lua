-- Panel de Tesoros: qué puede salir al picar, con su probabilidad real, lo que vale en tu zona,
-- cuántos has encontrado y cuánto falta para el seguro. Los datos salen de Config/Treasures (la
-- misma tabla con la que tira el servidor) y de state.luck. Se abre desde la Mochila.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Minerals = require(Shared.Config.Minerals)
local Treasures = require(Shared.Config.Treasures)
local MineralModels = require(Shared.MineralModels)
local NumberFormat = require(Shared.NumberFormat)
local UiKit = require(script.Parent.UiKit)

local COLORS = UiKit.COLORS
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

local LuckPanel = {}
local window, state = nil, nil
local rows, bars = {}, {}

local function exact(n)
	return (tostring(math.floor(n)):reverse():gsub("(%d%d%d)(%d)", "%1.%2"):reverse())
end

local function render()
	if not window or not state then
		return
	end
	local luck = state.luck or { found = {} }
	local power = Fields[math.clamp(state.zones or 1, 1, #Fields)].requiredPower
	for id, row in rows do
		local count = luck.found[id] or 0
		row.value.Text = NumberFormat(math.floor(Treasures.byId[id].value * power * (state.multiplier or 1)))
		row.count.Text = count > 0 and "Encontrados: " .. NumberFormat(count) or "Sin encontrar"
		row.count.TextColor3 = count > 0 and Color3.fromRGB(120, 235, 130) or COLORS.soft
	end
	for _, pity in Treasures.PITY do
		local left = math.max(pity.rocks - (luck[pity.key] or 0), 1)
		bars[pity.key](1 - left / pity.rocks, string.format("%s o mejor: seguro en %s rocas como mucho", Minerals.RARITY[pity.rarity].name, exact(left)))
	end
end

local function build()
	local gui = UiKit.new("ScreenGui", { Name = "Tesoros", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	window = UiKit.window(gui, "Luck", "TESOROS", "gem", COLORS.purple, Vector2.new(620, 520), {})
	window.frame:AddTag("PanelGrande")
	UiKit.label(window.frame, {
		Size = UDim2.new(1, -36, 0, 20), Position = UDim2.fromOffset(18, 62), TextXAlignment = LEFT, TextColor3 = COLORS.soft,
		Text = "Cada roca de las zonas puede esconder uno. Misma suerte para todos.",
	}, true)
	local total = #Treasures.LIST
	for i, item in Treasures.LIST do
		local tier = Minerals.RARITY[item.rarity]
		local row = UiKit.box(window.frame, { Size = UDim2.new(1, -28, 0, 66), Position = UDim2.fromOffset(14, 88 + (total - i) * 71) }, COLORS.row, 12)
		local stage = UiKit.box(row, { Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(6, 6) }, UiKit.tint(tier.color, 0.6), 10, true)
		UiKit.viewport(stage, MineralModels.build(item), { Size = UDim2.fromScale(1, 1) }, math.rad(35))
		UiKit.label(row, { Size = UDim2.new(0.5, -72, 0, 26), Position = UDim2.fromOffset(72, 6), Text = item.id, TextXAlignment = LEFT, TextColor3 = tier.color:Lerp(Color3.new(1, 1, 1), 0.35) })
		local count = UiKit.label(row, { Size = UDim2.new(0.5, -72, 0, 18), Position = UDim2.fromOffset(72, 38), TextXAlignment = LEFT }, true)
		-- 4, 1, 0.25... en porcentaje, sin redondear a cero.
		local percent = string.format("%.3f", 100 / item.oneIn):gsub("0+$", ""):gsub("%.$", "")
		UiKit.label(row, { Size = UDim2.new(0.5, -14, 0, 26), Position = UDim2.new(0.5, 0, 0, 6), Text = string.format("1 de cada %s  (%s %%)", exact(item.oneIn), percent), TextXAlignment = RIGHT })
		UiKit.label(row, { Size = UDim2.new(0.28, 0, 0, 18), Position = UDim2.new(0.5, 0, 0, 38), Text = tier.name .. "  ·  vale", TextXAlignment = RIGHT, TextColor3 = COLORS.soft }, true)
		local value = UiKit.label(row, { Size = UDim2.new(0.22, -20, 0, 20), Position = UDim2.new(0.78, 6, 0, 37), TextXAlignment = RIGHT, TextColor3 = Color3.fromRGB(255, 210, 80) })
		rows[item.id] = { count = count, value = value }
	end
	for i, pity in Treasures.PITY do
		bars[pity.key] = UiKit.bar(window.frame, { Size = UDim2.new(1, -28, 0, 26), Position = UDim2.fromOffset(14, 450 + (i - 1) * 32) }, Minerals.RARITY[pity.rarity].color)
	end
end

function LuckPanel.open()
	if not window then
		build()
	end
	render()
	window.open()
end

function LuckPanel.start()
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("State").OnClientEvent:Connect(function(newState)
		state = newState
		if window and window.frame.Visible then
			render()
		end
	end)
end

return LuckPanel
