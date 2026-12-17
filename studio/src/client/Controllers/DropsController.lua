-- Las TRES recompensas de cada roca, a la vista: una franja de tres tarjetas encima de la barra
-- de objetos. El servidor decide las tres tiradas (GameService.collect -> Remotes.Drops) y aquí
-- solo se dibujan: nombre, cantidad, rareza de la tirada (color del borde y texto) y valor.
--
-- Para que no se pisen ni pasen volando:
--   * Las tres tarjetas son siempre las mismas instancias: cada roca solo cambia sus textos y
--     colores (romper rocas no crea ni destruye interfaz).
--   * Cada roca se queda en pantalla un mínimo (HOLD). Si traía algo épico o mejor, más tiempo
--     (HOLD_RARE). Mientras tanto las siguientes esperan en una cola corta.
--   * Si la cola se llena, se cae la roca menos rara: lo excepcional nunca se pierde.
--   * Las tarjetas entran una detrás de otra (STAGGER) para que se lea que son tres tiradas.
--   * Con «reducir movimiento» no hay animación, solo el cambio.
-- Lo excepcional de verdad (mineral nuevo, álbum, brillante) sigue saliendo además en la tarjeta
-- grande de RevealController; aquí no se repite como aviso de texto.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drops = require(Shared.Config.Drops)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local Formulas = require(Shared.Formulas)
local Theme = require(script.Parent.Theme)
local HudLayout = require(script.Parent.HudLayout)

local player = Players.LocalPlayer
local COLORS = Theme.COLORS
local make = Theme.make

local DropsController = {}

local CARD_W, CARD_H, GAP = 168, 54, 8
local HOLD, HOLD_RARE = 0.35, 1.8   -- segundos mínimos en pantalla (normal / con algo épico o mejor)
local LINGER = 2.6                  -- sin rocas nuevas, la franja se va a los LINGER segundos
local STAGGER = 0.07                -- retraso entre tarjetas al entrar
local MAX_QUEUE = 3
local RARE_TIER = 4

local gui, strip, cards = nil, nil, {}
local queue, busy, token = {}, false, 0

local function bestTier(info)
	local best = 1
	for _, result in info.results do
		best = math.max(best, tonumber(result.tier) or 1)
	end
	return best
end

------------------------------------------------------------------ UNA TARJETA
local function buildCard(index)
	local card = Theme.card(strip, {
		Name = "Tirada" .. index, Size = UDim2.fromOffset(CARD_W, CARD_H), LayoutOrder = index,
	}, COLORS.panel, COLORS.ink, Theme.RADIUS.s)
	local stroke = card:FindFirstChild("Borde")
	local scale = make("UIScale", {}, card)
	-- Icono: rombo del color del mineral (o la tuerca / el vale).
	local well = make("Frame", { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = COLORS.well, BorderSizePixel = 0 }, card)
	make("UICorner", { CornerRadius = UDim.new(0, Theme.RADIUS.s) }, well)
	local gem = make("Frame", { Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = 45, BorderSizePixel = 0 }, well)
	make("UICorner", { CornerRadius = UDim.new(0, 3) }, gem)
	local gemStroke = make("UIStroke", { Thickness = 2, Color = COLORS.ink }, gem)
	local nut = Icons.new(well, "nut", { Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false })
	local ticket = Icons.new(well, "ticket", { Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false })
	-- Textos: qué es y cuánto / rareza de la tirada / valor.
	local name = Theme.text(card, "label", { Size = UDim2.new(1, -58, 0, 18), Position = UDim2.fromOffset(52, 7) })
	local rarity = Theme.text(card, "caption", { Size = UDim2.new(1, -58, 0, 14), Position = UDim2.fromOffset(52, 25) })
	local value = Theme.text(card, "caption", { Size = UDim2.new(1, -58, 0, 14), Position = UDim2.fromOffset(52, 38), TextColor3 = COLORS.coins })
	return { card = card, stroke = stroke, scale = scale, gem = gem, gemStroke = gemStroke, nut = nut, ticket = ticket, name = name, rarity = rarity, value = value }
end

local function paint(slot, info, result)
	local entry = Drops.byId[result.id]
	local tier = Theme.rarity(result.tier)
	local amount = tonumber(result.amount) or 1
	local stored = tonumber(result.stored) or amount
	local kind = result.kind
	slot.gem.Visible = kind == "ore" or kind == "shiny"
	slot.nut.Visible = kind == "tuercas"
	slot.ticket.Visible = kind == "ticket"
	slot.stroke.Color = tier.color
	slot.rarity.TextColor3 = tier.color
	slot.rarity.Text = tier.name .. (entry and (" · " .. entry.name) or "")
	slot.value.TextColor3 = COLORS.coins
	if kind == "ore" or kind == "shiny" then
		slot.gem.BackgroundColor3 = info.color or COLORS.soft
		slot.gemStroke.Color = kind == "shiny" and COLORS.text or COLORS.ink
		slot.name.Text = string.format("%s%s x%d", tostring(info.ore), kind == "shiny" and " brillante" or "", amount)
		if stored < amount then
			slot.value.TextColor3 = COLORS.bad
			slot.value.Text = stored == 0 and "Mochila llena" or string.format("Solo caben %d", stored)
		else
			local each = (tonumber(info.value) or 0) * (kind == "shiny" and Formulas.SHINY_MULTIPLIER or 1)
			slot.value.Text = "Valor " .. NumberFormat(each * amount)
		end
	elseif kind == "tuercas" then
		slot.name.Text = string.format("Tuercas x%d", amount)
		slot.value.Text = "Para subir robots"
	elseif kind == "ticket" then
		slot.name.Text = string.format("Vale de cápsula x%d", amount)
		slot.value.Text = "Úsalo en una máquina"
	else
		slot.name.Text = entry and entry.name or "?"
		slot.value.Text = ""
	end
end

------------------------------------------------------------------ COLA
local function show(info)
	token += 1
	local mine = token
	local still = Theme.reducedMotion()
	strip.Visible = not HudLayout.windowOpen()
	for i, slot in cards do
		local result = info.results[i]
		slot.card.Visible = result ~= nil
		if result then
			paint(slot, info, result)
			if not still then
				slot.scale.Scale = 0.82
				task.delay((i - 1) * STAGGER, function()
					if token == mine then
						local big = (tonumber(result.tier) or 1) >= RARE_TIER
						TweenService:Create(slot.scale, TweenInfo.new(big and 0.28 or 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
					else
						slot.scale.Scale = 1
					end
				end)
			end
		end
	end
	task.wait(bestTier(info) >= RARE_TIER and HOLD_RARE or HOLD)
	-- Sin nada más en cola, se queda un rato y se va sola.
	task.delay(LINGER, function()
		if token == mine and not busy then
			strip.Visible = false
		end
	end)
end

local function run()
	if busy then
		return
	end
	busy = true
	while #queue > 0 do
		local ok, err = pcall(show, table.remove(queue, 1))
		if not ok then
			warn("[Drops] " .. tostring(err))
		end
	end
	busy = false
end

local function push(info)
	if type(info) ~= "table" or type(info.results) ~= "table" or #info.results == 0 then
		return
	end
	table.insert(queue, info)
	if #queue > MAX_QUEUE then
		local lowest = 1
		for i, other in queue do
			if bestTier(other) < bestTier(queue[lowest]) then
				lowest = i
			end
		end
		table.remove(queue, lowest)
	end
	task.spawn(run)
end

------------------------------------------------------------------ ARRANQUE
local function place()
	-- Encima de la barra de objetos (78 px + margen, con su misma escala).
	local scale = HudLayout.scale()
	strip.Position = UDim2.new(0.5, 0, 1, -math.floor((18 + 78) * scale) - 10)
end

function DropsController.start()
	gui = make("ScreenGui", { Name = "DrillverseRecompensas", ResetOnSpawn = false, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	strip = make("Frame", {
		Name = "Tiradas", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(Drops.ROLLS * CARD_W + (Drops.ROLLS - 1) * GAP, CARD_H),
		BackgroundTransparency = 1, Visible = false, Active = false,
	}, gui)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, strip)
	Theme.scaled(strip, 0.5, 1.1)
	for i = 1, Drops.ROLLS do
		cards[i] = buildCard(i)
	end
	place()
	HudLayout.Changed:Connect(place)
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(function()
		if HudLayout.windowOpen() then
			strip.Visible = false
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Drops").OnClientEvent:Connect(push)
end

return DropsController
