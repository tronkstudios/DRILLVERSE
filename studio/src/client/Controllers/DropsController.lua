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
-- grande de RevealController (con sus modelos 3D); aquí no se repite como aviso de texto.
--
-- Iconos: el dibujo del mineral de la roca (assets/icons/minerales, Icons.art), con una marca
-- de x1/x2/x4 o de brillante; tuercas y vale con sus dibujos. Si un mineral no tiene dibujo,
-- vuelve el rombo de su color.
-- Regalo: solo si la roca ha dado un premio de verdad (una tirada desde Drops.GIFT_TIER, «Veta
-- rica» o mejor, que haya entrado en la mochila, o tuercas o un vale). Sale cerrado a la izquierda de las tres tarjetas,
-- se abre y entonces aparecen las tres tiradas reales: no enseña nada que no se haya ganado.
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
local Hotbar = require(script.Parent.HotbarController)

local player = Players.LocalPlayer
local COLORS = Theme.COLORS
local make = Theme.make

local DropsController = {}

local CARD_W, CARD_H, GAP = 168, 54, 8
local HOLD, HOLD_RARE = 0.35, 1.8   -- segundos mínimos en pantalla (normal / con algo épico o mejor)
local LINGER = 1.65                  -- sin rocas nuevas, la franja se va a los LINGER segundos
local STAGGER = 0.07                -- retraso entre tarjetas al entrar
local MAX_QUEUE = 3
local RARE_TIER = 4
local OPEN, OPEN_RARE = 0.15, 0.35  -- lo que tarda el regalo en abrirse (normal / épico o mejor)
local GIFT_TIER = Drops.GIFT_TIER or 3 -- desde qué rareza de tirada sale el regalo (3 = desde «Veta rica»)
local BADGE = { ore1 = "mineralx1", ore2 = "mineralx2", ore4 = "mineralx4", shiny = "brillante" }
local ART = { tuercas = "tuerca", ticket = "vale" }

local gui, strip, row, cards = nil, nil, nil, {}
local gift, giftScale, stripScale
local showing = false
local function visibility()
	strip.Visible = showing and not HudLayout.windowOpen() and not player:GetAttribute("DescubrimientoHUD")
end
local queue, busy, token = {}, false, 0

local function bestTier(info)
	local best = 1
	for _, result in info.results do
		best = math.max(best, tonumber(result.tier) or 1)
	end
	return best
end

-- ¿Ha dado la roca algo más que mineral normal, y lo ha recibido el jugador?
local function prize(info)
	for _, result in info.results do
		local kind = result.kind
		local stored = tonumber(result.stored) or tonumber(result.amount) or 1
		if (tonumber(result.tier) or 1) >= GIFT_TIER and ((kind ~= "ore" and kind ~= "shiny") or stored > 0) then
			return true
		end
	end
	return false
end

------------------------------------------------------------------ UNA TARJETA
local function buildCard(index)
	-- El hueco fija el sitio en la fila; la tarjeta crece dentro de él sin mover a las otras.
	local holder = make("Frame", { Name = "Hueco" .. index, Size = UDim2.fromOffset(CARD_W, CARD_H), LayoutOrder = index, BackgroundTransparency = 1 }, row)
	local card = Theme.card(holder, {
		Name = "Tirada" .. index, Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	}, COLORS.panel, COLORS.ink, Theme.RADIUS.s)
	local stroke = card:FindFirstChild("Borde")
	local scale = make("UIScale", {}, card)
	-- Icono: dibujo del mineral (o de las tuercas / el vale) con su marca; sin dibujo, el rombo de color.
	local well = make("Frame", { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = COLORS.well, BorderSizePixel = 0 }, card)
	make("UICorner", { CornerRadius = UDim.new(0, Theme.RADIUS.s) }, well)
	local gem = make("Frame", { Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = 45, BorderSizePixel = 0 }, well)
	make("UICorner", { CornerRadius = UDim.new(0, 3) }, gem)
	local gemStroke = make("UIStroke", { Thickness = 2, Color = COLORS.ink }, gem)
	local art = Icons.art(well, { Size = UDim2.fromOffset(32, 32), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	local badge = Icons.art(well, { Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 5, 1, 5), ZIndex = 2 })
	-- Textos: qué es y cuánto / rareza de la tirada / valor.
	local name = Theme.text(card, "label", { Size = UDim2.new(1, -58, 0, 18), Position = UDim2.fromOffset(52, 7) })
	local rarity = Theme.text(card, "caption", { Size = UDim2.new(1, -58, 0, 14), Position = UDim2.fromOffset(52, 25) })
	local value = Theme.text(card, "caption", { Size = UDim2.new(1, -58, 0, 14), Position = UDim2.fromOffset(52, 38), TextColor3 = COLORS.coins })
	local count = Theme.text(card, "label", {
		Size = UDim2.fromOffset(31, 32), Position = UDim2.fromOffset(48, 11),
		TextXAlignment = Enum.TextXAlignment.Center, TextScaled = true, Visible = false,
	})
	make("UITextSizeConstraint", { MinTextSize = 10, MaxTextSize = 19 }, count)
	return { holder = holder, count = count, card = card, stroke = stroke, scale = scale, gem = gem, gemStroke = gemStroke, art = art, badge = badge, name = name, rarity = rarity, value = value }
end

local function paint(slot, info, result)
	local entry = Drops.byId[result.id]
	local tier = Theme.rarity(result.tier)
	local amount = tonumber(result.amount) or 1
	local stored = tonumber(result.stored) or amount
	local kind = result.kind
	local mineral = kind == "ore" or kind == "shiny"
	local drawn = Icons.setArt(slot.art, if mineral then tostring(info.ore) else ART[kind])
	slot.gem.Visible = mineral and not drawn
	Icons.setArt(slot.badge, if mineral then BADGE[result.id] else nil)
	slot.stroke.Color = tier.color
	slot.count.Text = "×" .. tostring(if mineral then stored else amount)
	slot.count.TextColor3 = if mineral and stored < amount then COLORS.bad else COLORS.text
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
	showing = true
	visibility()
	-- Regalo: cerrado, se abre y después salen las tarjetas. Con «reducir movimiento», ya abierto.
	local open = 0
	local hasGift = prize(info)
	gift.Visible = hasGift
	giftScale.Scale = 1
	if hasGift then
		Icons.setArt(gift, if still then "regaloAbierto" else "regalo")
		if not still then
			open = bestTier(info) >= RARE_TIER and OPEN_RARE or OPEN
			task.delay(open, function()
				if token == mine then
					Icons.setArt(gift, "regaloAbierto")
					giftScale.Scale = 1.16
					TweenService:Create(giftScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
			end)
		end
	end
	for i, slot in cards do
		local result = info.results[i]
		slot.card.Visible = result ~= nil
		if result then
			paint(slot, info, result)
			if still then
				slot.scale.Scale = 1
			else
				slot.scale.Scale = if hasGift then 0.01 else 0.82 -- con regalo, la tarjeta no se ve hasta abrirlo
				task.delay(open + (i - 1) * STAGGER, function()
					if token == mine then
						local big = (tonumber(result.tier) or 1) >= RARE_TIER
						TweenService:Create(slot.scale, TweenInfo.new(big and 0.28 or 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
					end -- si ya llegó otra roca, su show pone la escala: no destapar antes de su regalo
				end)
			end
		end
	end
	task.wait(open + (bestTier(info) >= RARE_TIER and HOLD_RARE or HOLD))
	-- Sin nada más en cola, se queda un rato y se va sola.
	task.delay(LINGER, function()
		if token == mine and not busy then
			showing = false
			visibility()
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
	local view = gui.AbsoluteSize
	local m = Hotbar.metrics(view.X, view.Y)
	local short = m.compact or m.prizeWidth < 590
	local width = if short then 82 else CARD_W
	local rowWidth = Drops.ROLLS * width + (Drops.ROLLS - 1) * GAP
	-- Reserva sitio para el regalo y para la animación en el lateral izquierdo.
	local gutter = CARD_H + GAP + 12
	local scale = math.min(if short then 0.81 else 1, m.prizeWidth / (rowWidth + gutter + 8))
	stripScale.Scale = scale
	strip.Size = UDim2.fromOffset(rowWidth, CARD_H)
	strip.Position = UDim2.new(0.5, math.floor(math.max(0, (rowWidth + gutter * 2) * scale - m.prizeWidth) / 2), 1, -m.prizes)
	for _, slot in cards do
		slot.holder.Size = UDim2.fromOffset(width, CARD_H)
		slot.name.Visible = not short
		slot.rarity.Visible = not short
		slot.value.Visible = not short
		slot.count.Visible = short
	end
end

function DropsController.start()
	gui = make("ScreenGui", { Name = "DrillverseRecompensas", ResetOnSpawn = false, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	strip = make("Frame", {
		Name = "Tiradas", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(Drops.ROLLS * CARD_W + (Drops.ROLLS - 1) * GAP, CARD_H),
		BackgroundTransparency = 1, Visible = false, Active = false,
	}, gui)
	-- Las tres tarjetas van en su fila, centradas; el regalo cuelga a la izquierda, fuera de la
	-- fila, para que aparecer o no aparecer no mueva las tarjetas.
	row = make("Frame", { Name = "Cartas", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, strip)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	gift = Icons.art(strip, { Name = "Regalo", Size = UDim2.fromOffset(CARD_H, CARD_H), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -GAP, 0.5, 0), Visible = false })
	giftScale = make("UIScale", {}, gift)
	stripScale = make("UIScale", {}, strip)
	for i = 1, Drops.ROLLS do
		cards[i] = buildCard(i)
	end
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	player:GetAttributeChangedSignal("DescubrimientoHUD"):Connect(visibility)
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(visibility)
	place()
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Drops").OnClientEvent:Connect(push)
end

return DropsController
