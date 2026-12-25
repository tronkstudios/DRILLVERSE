-- Lo que da cada roca. El servidor decide las tres tiradas (GameService.collect -> Remotes.Drops) y
-- aquí solo se dibujan, juntando las iguales:
--   * Mineral normal: UNA etiqueta «+3 Piedra» que sale de la roca y vuela a la mochila del HUD. Si
--     rompes otra roca igual antes de que salga, se suma a la misma. Sin tarjetas.
--   * Premio (tirada desde Drops.GIFT_TIER, brillante, tuercas o vale): tarjeta encima de la barra de
--     objetos, una por cosa distinta. El mineral normal de esa roca va en su etiqueta.
--   * Lo excepcional de verdad (mineral nuevo, álbum) sale además en la tarjeta grande de
--     RevealController (con sus modelos 3D); aquí no se repite como aviso de texto.
--   * Lo que no cabe no se enseña como ganado: de la mochila llena avisan el HUD y su aviso.
-- Las etiquetas y las tarjetas son siempre las mismas instancias: romper rocas no crea interfaz.
-- Cada premio se queda un mínimo (HOLD, HOLD_RARE); mientras tanto los siguientes esperan en una cola
-- corta y, si se llena, se cae el menos raro. Con «reducir movimiento» no hay vuelo ni animación.
-- Sin caja de regalo ni sorteo a la vista (josemi la quitó el 25-12): lo ganado se enseña directamente.
-- Iconos: el dibujo del mineral (Icons.art) con una marca de brillante; tuercas y vale con los suyos.
-- Si un mineral no tiene dibujo, vuelve el rombo de su color.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drops = require(Shared.Config.Drops)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local Formulas = require(Shared.Formulas)
local PicarEventos = require(Shared.PicarEventos)
local Theme = require(script.Parent.Theme)
local HudLayout = require(script.Parent.HudLayout)
local Hotbar = require(script.Parent.HotbarController)
local Spotlight = require(script.Parent.Spotlight)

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
local GIFT_TIER = Drops.GIFT_TIER or 3 -- desde qué rareza de tirada hay tarjeta (3 = desde «Veta rica»)
local BADGE = { shiny = "brillante" }
local PILLS = 3                      -- etiquetas a la vez (minerales distintos)
local PILL_HOLD, PILL_FLY = 0.45, 0.4 -- quieta sobre la roca / volando a la mochila
local ART = { tuercas = "tuerca", ticket = "vale" }

local gui, strip, row, cards = nil, nil, nil, {}
local stripScale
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

------------------------------------------------------------------ JUNTAR LO IGUAL
-- Separa las tiradas de una roca en mineral normal (cantidad que ha entrado en la mochila) y premios
-- (una entrada por cosa distinta, con la mejor rareza). Pura: se prueba sin pantalla.
function DropsController.juntar(results)
	local plain, prizes, byId = 0, {}, {}
	for _, result in results do
		local mineral = result.kind == "ore" or result.kind == "shiny"
		local amount = tonumber(result.amount) or 1
		local stored = tonumber(result.stored) or amount
		local tier = tonumber(result.tier) or 1
		if mineral and stored <= 0 then
			continue -- no ha cabido
		elseif result.kind == "ore" and tier < GIFT_TIER then
			plain += stored
			continue
		end
		local key = if mineral then result.kind else tostring(result.id)
		local entry = byId[key]
		if entry then
			entry.amount += amount
			entry.stored += stored
			if tier > entry.tier then
				entry.tier, entry.id = tier, result.id
			end
		else
			entry = { id = result.id, kind = result.kind, tier = tier, amount = amount, stored = stored }
			byId[key] = entry
			table.insert(prizes, entry)
		end
	end
	return plain, prizes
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
		slot.name.Text = string.format("+%d %s%s", stored, tostring(info.ore), kind == "shiny" and " brillante" or "")
		if stored < amount then
			slot.value.TextColor3 = COLORS.bad
			slot.value.Text = "No cabía todo"
		else
			local each = (tonumber(info.value) or 0) * (kind == "shiny" and Formulas.SHINY_MULTIPLIER or 1)
			slot.value.Text = "Valor " .. NumberFormat(each * stored)
		end
	elseif kind == "tuercas" then
		slot.name.Text = string.format("Tuercas x%d", amount)
		slot.value.Text = "Para subir robots"
	elseif kind == "ticket" then
		slot.name.Text = string.format("Vale de geoda x%d", amount)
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
	for i, slot in cards do
		local result = info.results[i]
		slot.card.Visible = result ~= nil
		if result then
			paint(slot, info, result)
			if still then
				slot.scale.Scale = 1
			else
				slot.scale.Scale = if i == 1 then 0.82 else 0.01 -- la primera sale ya; las demás, detrás
				task.delay((i - 1) * STAGGER, function()
					if token == mine then
						local big = (tonumber(result.tier) or 1) >= RARE_TIER
						TweenService:Create(slot.scale, TweenInfo.new(big and 0.28 or 0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
					end -- si ya llegó otra roca, su show pone la escala
				end)
			end
		end
	end
	task.wait(bestTier(info) >= RARE_TIER and HOLD_RARE or HOLD)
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

------------------------------------------------------------------ «+3 PIEDRA» A LA MOCHILA
local pills = {}

local function buildPill()
	local frame = make("Frame", {
		Name = "Ganado", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 38), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = COLORS.panel, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, Active = false,
	}, gui)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, frame)
	make("UIStroke", { Thickness = 2, Color = COLORS.ink }, frame)
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 12) }, frame)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5),
	}, frame)
	local art = Icons.art(frame, { Size = UDim2.fromOffset(30, 30), LayoutOrder = 1 })
	local label = Theme.text(frame, "heading", { Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, TextTruncate = Enum.TextTruncate.None, LayoutOrder = 2 })
	return { frame = frame, art = art, label = label, scale = make("UIScale", {}, frame), ore = nil, amount = 0, token = 0, flying = false }
end

-- Punto de la pantalla (en píxeles de este ScreenGui) de la roca, siempre dentro de los bordes.
local function rockPoint(position)
	local view = gui.AbsoluteSize
	local at = Vector2.new(view.X / 2, view.Y * 0.45)
	if typeof(position) == "Vector3" then
		local screen, seen = workspace.CurrentCamera:WorldToScreenPoint(position + Vector3.new(0, 3, 0))
		if seen then
			at = Vector2.new(screen.X, screen.Y) - gui.AbsolutePosition
		end
	end
	return Vector2.new(math.clamp(at.X, 80, math.max(view.X - 80, 80)), math.clamp(at.Y, 90, math.max(view.Y * 0.7, 90)))
end

local function bagPoint()
	local bag = Spotlight.find("bag")
	if not bag or bag.AbsoluteSize.X <= 0 then
		return nil
	end
	return bag.AbsolutePosition + Vector2.new(18, bag.AbsoluteSize.Y / 2) - gui.AbsolutePosition, bag
end

local function landed(bag)
	local scale = bag:FindFirstChild("Golpe") or make("UIScale", { Name = "Golpe" }, bag)
	scale.Scale = 1.12
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function fly(pill, mine)
	pill.flying = true
	local goal, bag = bagPoint()
	if not Theme.reducedMotion() and goal then
		local info = TweenInfo.new(PILL_FLY, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(pill.scale, info, { Scale = 0.45 }):Play()
		TweenService:Create(pill.frame, info, { Position = UDim2.fromOffset(goal.X, goal.Y) }):Play()
		task.wait(PILL_FLY)
		if pill.token == mine and bag.Parent then
			landed(bag)
		end
	end
	if pill.token == mine then
		pill.frame.Visible = false
		pill.ore, pill.amount, pill.flying = nil, 0, false
	end
end

-- Suma a la etiqueta de ese mineral si aún no ha salido volando; si no, coge una libre (o la más vieja).
local function gain(info, amount)
	local pill
	for _, other in pills do
		if other.ore == info.ore and not other.flying then
			pill = other
		end
	end
	local fresh = pill == nil
	if fresh then
		for _, other in pills do
			if not other.ore then
				pill = other
				break
			end
		end
		pill = pill or pills[1]
		pill.ore, pill.amount, pill.flying = info.ore, 0, false
		local at = rockPoint(info.position)
		for _, other in pills do -- dos minerales a la vez: una encima de otra
			if other ~= pill and other.ore and not other.flying and math.abs(other.frame.Position.Y.Offset - at.Y) < 40 then
				at -= Vector2.new(0, 42)
			end
		end
		pill.frame.Position = UDim2.fromOffset(at.X, at.Y)
		pill.art.Visible = Icons.setArt(pill.art, tostring(info.ore))
	end
	pill.amount += amount
	pill.token += 1
	local mine = pill.token
	pill.label.Text = string.format("+%s %s", NumberFormat(pill.amount), tostring(info.ore))
	pill.frame.Visible = not HudLayout.windowOpen()
	if Theme.reducedMotion() then
		pill.scale.Scale = 1
	else
		pill.scale.Scale = if fresh then 0.6 else 1.15
		TweenService:Create(pill.scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	task.delay(if Theme.reducedMotion() then 1 else PILL_HOLD, function()
		if pill.token == mine then
			fly(pill, mine)
		end
	end)
end

-- Lo que ha dado la roca, para Sonido, Efectos y Tutorial (Shared/PicarEventos).
local function announce(info)
	local stored, shiny = 0, false
	for _, result in info.results do
		if result.kind == "ore" or result.kind == "shiny" then
			stored += tonumber(result.stored) or tonumber(result.amount) or 1
			shiny = shiny or result.kind == "shiny"
		end
	end
	local best = math.clamp(bestTier(info), 1, 5)
	PicarEventos.emitir("recompensa", PicarEventos.fichaMineral(info.ore, {
		rareza = math.clamp(tonumber(info.rarity) or 1, 1, 5), nivel = info.nivel, posicion = info.position, grado = best,
		tiradas = info.results, mejor = best, cantidad = stored, valor = info.value, brillante = shiny, llena = info.full == true,
	}))
end

local function push(info)
	if type(info) ~= "table" or type(info.results) ~= "table" or #info.results == 0 then
		return
	end
	announce(info)
	local plain, prizes = DropsController.juntar(info.results)
	if plain > 0 then
		gain(info, plain)
	end
	if #prizes == 0 then
		return
	end
	info = table.clone(info)
	info.results = prizes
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
	local gutter = 12 -- sitio para que la tarjeta crezca al entrar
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
	-- Las tres tarjetas van en su fila, centradas.
	row = make("Frame", { Name = "Cartas", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, strip)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	stripScale = make("UIScale", {}, strip)
	for i = 1, Drops.ROLLS do
		cards[i] = buildCard(i)
	end
	for i = 1, PILLS do
		pills[i] = buildPill()
	end
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	player:GetAttributeChangedSignal("DescubrimientoHUD"):Connect(visibility)
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(visibility)
	place()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes:WaitForChild("Drops").OnClientEvent:Connect(push)
	-- Hallazgos: la tarjeta es de RevealController; aquí solo se cuenta que ha pasado y dónde.
	remotes:WaitForChild("Reveal").OnClientEvent:Connect(function(info)
		if type(info) == "table" then
			local mine = PicarEventos.ultimaRotura
			local grade = math.clamp(tonumber(info.rarity) or 3, 1, 6)
			PicarEventos.emitir("hallazgo", PicarEventos.fichaMineral(info.ore, {
				rareza = math.min(grade, 5), grado = grade, nivel = info.nivel or (mine and mine.nivel), tipo = info.kind, titulo = info.title, texto = info.text,
				color = info.color, posicion = info.position or (mine and os.clock() - mine.at < 1 and mine.posicion) or nil,
			}))
		end
	end)
end

return DropsController
