-- Brainbots (cliente): la tienda del Taller y los botones de piloto. Solo pide y dibuja: comprar,
-- mejorar, pilotar y cambiar de modo los decide BrainbotService en el servidor.
--   * El Taller se abre con su aviso (BrainbotFx "open") o con OpenShop "Brainbots".
--   * Cada Brainbot: modelo 3D, rareza, especial, modo, potencia y el botón que toque
--     (Comprar, Mejorar, Pilotar, Bajar). Los bloqueados dicen en qué zona se abren.
--   * Arriba: chatarra, núcleos y trofeos; abajo, lo que suelta cada bicho (probabilidades reales).
--   * Pilotando: botón MODO (tecla T o cruceta arriba en mando) a la derecha. La especial es el
--     botón de siempre (R / Y), que Abilities cambia solo al ver el atributo BrainbotAbility.
-- Bóveda: "HUD Design" (un botón grande por acción, 44 px mínimo) y "Paid Random Items and Odds
-- Disclosure in Practice" (aunque aquí nada se paga, las probabilidades se enseñan igual).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Brainbots = require(Shared.Config.Brainbots)
local Combat = require(Shared.Config.Combat)
local BrainbotModels = require(Shared.BrainbotModels)
local IconosTexto = require(Shared.IconosTexto)
local NumberFormat = require(Shared.NumberFormat)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local COLORS = UiKit.COLORS
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local GOLD = Color3.fromRGB(255, 210, 80)

local player = Players.LocalPlayer
local BrainbotController = {}

local remote, fx
local window, state = nil, nil
local header = {}
local rows = {}
local oddsLabel
local pilotGui, modeButton
local busy = false

local function rarityOf(def)
	return Brainbots.RARITY[def.rarity] or Brainbots.RARITY.C
end

local function costText(cost)
	local parts = { NumberFormat(cost.coins) .. " monedas" }
	if cost.scrap > 0 then
		table.insert(parts, cost.scrap .. " chatarra")
	end
	if cost.minerals > 0 then
		table.insert(parts, cost.minerals .. " minerales")
	end
	if cost.cores > 0 then
		table.insert(parts, cost.cores .. " núcleo")
	end
	return table.concat(parts, " · ")
end

local function render()
	if not window or not state then
		return
	end
	header.scrap.Text = "Chatarra: " .. NumberFormat(state.scrap or 0)
	header.cores.Text = "Núcleos: " .. NumberFormat(state.cores or 0)
	header.trophies.Text = "Trofeos: " .. NumberFormat(state.trophies or 0)
	for _, info in state.bots or {} do
		local row = rows[info.id]
		local def = Brainbots.byId[info.id]
		if row and def then
			local piloting = state.active == info.id
			row.level.Text = info.owned and string.format("Nivel %d/%d · potencia x%.2f", info.level, Brainbots.MAX_LEVEL, info.power)
				or string.format("Potencia x%.2f", info.power)
			if not info.unlocked then
				row.action.setText("Se abre en " .. info.zoneName)
				row.action.setColor(COLORS.row)
				row.cost.Text = ""
				row.act = nil
			elseif not info.owned then
				row.action.setText("Comprar")
				row.action.setColor(COLORS.green)
				row.cost.Text = NumberFormat(info.price) .. " monedas"
				row.act = { "buy", info.id }
			else
				row.action.setText(piloting and "Bajar" or "Pilotar")
				row.action.setColor(piloting and COLORS.red or COLORS.blue)
				row.act = { "pilot", piloting and "" or info.id }
				if info.nextCost then
					row.cost.Text = "Mejorar: " .. costText(info.nextCost)
						.. (info.stored and string.format(" (tienes %s en el almacén)", NumberFormat(info.stored)) or "")
				else
					row.cost.Text = "Nivel máximo"
				end
			end
			row.upgrade.frame.Visible = info.owned and info.nextCost ~= nil
		end
	end
end

local function request(action, arg)
	if busy or not remote then
		return
	end
	busy = true
	local ok, _, snapshot = pcall(remote.InvokeServer, remote, action, arg)
	busy = false
	if ok and type(snapshot) == "table" then
		state = snapshot
		render()
	end
end

local function build()
	local gui = UiKit.new("ScreenGui", { Name = "TallerBrainbots", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	window = UiKit.window(gui, "Brainbots", "TALLER DE BRAINBOTS", "bbWorkshop", COLORS.purple, Vector2.new(720, 560), {})
	window.frame:AddTag("PanelGrande")
	for i, names in { { "pveScrap", "scrap" }, { "pveCore", "gem" }, { "pveTrophy", "trophy" } } do
		Ui.icon(window.frame, IconosTexto.elige(names) or "info", { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(({ 16, 248, 478 })[i], 60) })
	end
	header.scrap = UiKit.label(window.frame, { Size = UDim2.fromOffset(170, 22), Position = UDim2.fromOffset(48, 62), TextXAlignment = LEFT })
	header.cores = UiKit.label(window.frame, { Size = UDim2.fromOffset(170, 22), Position = UDim2.fromOffset(280, 62), TextXAlignment = LEFT })
	header.trophies = UiKit.label(window.frame, { Size = UDim2.fromOffset(170, 22), Position = UDim2.fromOffset(510, 62), TextXAlignment = LEFT })
	local list = UiKit.grid(window.frame, { Size = UDim2.new(1, -28, 1, -150), Position = UDim2.fromOffset(14, 90) }, Vector2.new(668, 104))
	for i, def in Brainbots.List do
		local tier = rarityOf(def)
		local row = UiKit.box(list, { LayoutOrder = i, Size = UDim2.fromOffset(668, 104) }, COLORS.row, 12)
		local stage = UiKit.box(row, { Size = UDim2.fromOffset(92, 92), Position = UDim2.fromOffset(6, 6) }, UiKit.tint(tier.color, 0.6), 10, true)
		UiKit.viewport(stage, BrainbotModels.build(def, false), { Size = UDim2.fromScale(1, 1) }, math.rad(30))
		UiKit.label(row, { Size = UDim2.fromOffset(330, 24), Position = UDim2.fromOffset(108, 6), Text = def.name, TextXAlignment = LEFT, TextColor3 = tier.color:Lerp(Color3.new(1, 1, 1), 0.35) })
		local ability = Combat.Abilities[def.ability]
		local mode = Brainbots.MODES[def.mode]
		UiKit.label(row, {
			Size = UDim2.fromOffset(330, 18), Position = UDim2.fromOffset(108, 32), TextXAlignment = LEFT, TextColor3 = COLORS.soft,
			Text = string.format("%s · especial: %s · modo %s", tier.name, ability and ability.name or "?", mode and mode.name or def.mode),
		}, true)
		UiKit.label(row, { Size = UDim2.fromOffset(330, 18), Position = UDim2.fromOffset(108, 52), TextXAlignment = LEFT, Text = def.blurb or "" }, true)
		local level = UiKit.label(row, { Size = UDim2.fromOffset(330, 18), Position = UDim2.fromOffset(108, 74), TextXAlignment = LEFT, TextColor3 = GOLD }, true)
		local cost = UiKit.label(row, { Size = UDim2.fromOffset(210, 34), Position = UDim2.fromOffset(448, 64), TextXAlignment = RIGHT, TextWrapped = true }, true)
		local entry = { level = level, cost = cost }
		entry.action = UiKit.button(row, { Size = UDim2.fromOffset(128, 48), Position = UDim2.fromOffset(530, 8) }, "...", COLORS.row, nil, function()
			if entry.act then
				request(entry.act[1], entry.act[2])
			else
				entry.action.shake()
			end
		end)
		entry.upgrade = UiKit.button(row, { Size = UDim2.fromOffset(84, 48), Position = UDim2.fromOffset(440, 8) }, "Mejorar", COLORS.orange, nil, function()
			request("upgrade", def.id)
		end)
		rows[def.id] = entry
	end
	oddsLabel = UiKit.label(window.frame, { Size = UDim2.new(1, -36, 0, 40), Position = UDim2.new(0, 18, 1, -52), TextXAlignment = LEFT, TextWrapped = true, TextColor3 = COLORS.soft }, true)
end

local function renderOdds()
	if not oddsLabel or not state or type(state.odds) ~= "table" then
		return
	end
	local parts = {}
	for _, line in state.odds do
		table.insert(parts, line.label .. ": " .. line.text)
	end
	oddsLabel.Text = "Lo que sueltan los bichos (igual para todos): " .. table.concat(parts, "  ·  ")
end

function BrainbotController.open(snapshot)
	if not window then
		build()
	end
	if type(snapshot) == "table" then
		state = snapshot
	else
		request("state")
	end
	render()
	renderOdds()
	window.open()
end

------------------------------------------------------------------ PILOTAR
local function nextMode()
	local current = player:GetAttribute("BrainbotMode")
	for i, name in Brainbots.MODE_ORDER do
		if name == current then
			return Brainbots.MODE_ORDER[i % #Brainbots.MODE_ORDER + 1]
		end
	end
	return Brainbots.MODE_ORDER[1]
end

local MODE_ICONS = { Choque = "modeMelee", Lejos = "modeRanged", Escudo = "modeShield" }

local function refreshPilot()
	if not pilotGui then
		return
	end
	local piloting = type(player:GetAttribute("Brainbot")) == "string" and player:GetAttribute("Brainbot") ~= ""
	pilotGui.Enabled = piloting and not player:GetAttribute("Cinematic")
	local mode = Brainbots.MODES[player:GetAttribute("BrainbotMode") or ""]
	if mode then
		local gamepad = string.find(UserInputService:GetLastInputType().Name, "Gamepad") ~= nil
		modeButton.setText(string.format("MODO: %s  [%s]", string.upper(mode.name), gamepad and "↑" or "T"))
		local name = MODE_ICONS[player:GetAttribute("BrainbotMode")]
		local old = modeButton.frame:FindFirstChild("Icon")
		if name and old and old:GetAttribute("Kind") ~= name then
			old:Destroy()
			Ui.icon(modeButton.frame, name, { Size = UDim2.fromOffset(36, 36), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), ZIndex = 2 })
		end
	end
end

local function buildPilot()
	pilotGui = UiKit.new("ScreenGui", { Name = "PilotoBrainbot", ResetOnSpawn = false, DisplayOrder = 4, Enabled = false }, player:WaitForChild("PlayerGui"))
	-- A la derecha, por encima del botón de la especial: no tapa el joystick ni el botón de saltar.
	modeButton = UiKit.button(pilotGui, { Size = UDim2.fromOffset(190, 56), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 0.62, 0) }, "MODO", COLORS.purple, MODE_ICONS.Choque, function()
		request("mode", nextMode())
	end)
	player:GetAttributeChangedSignal("Brainbot"):Connect(refreshPilot)
	player:GetAttributeChangedSignal("BrainbotMode"):Connect(refreshPilot)
	player:GetAttributeChangedSignal("Cinematic"):Connect(refreshPilot)
	UserInputService.LastInputTypeChanged:Connect(refreshPilot)
	refreshPilot()
end

function BrainbotController.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = remotes:WaitForChild("Brainbot", 30)
	fx = remotes:WaitForChild("BrainbotFx", 30)
	if not remote or not fx then
		warn("[BrainbotController] faltan Remotes.Brainbot o BrainbotFx: ¿arrancó BrainbotService?")
		return
	end
	fx.OnClientEvent:Connect(function(kind, snapshot)
		if kind == "open" then
			BrainbotController.open(snapshot)
		elseif kind == "state" and type(snapshot) == "table" then
			state = snapshot
			if window and window.frame.Visible then
				render()
			end
		end
	end)
	remotes:WaitForChild("OpenShop").OnClientEvent:Connect(function(key)
		if key == "Brainbots" then
			BrainbotController.open()
		end
	end)
	buildPilot()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not pilotGui.Enabled then
			return
		end
		if input.KeyCode == Enum.KeyCode.T or input.KeyCode == Enum.KeyCode.DPadUp then
			request("mode", nextMode())
		end
	end)
	-- Botín del PvE: aviso corto con lo conseguido (el servidor ya lo guardó).
	local pveFx = remotes:WaitForChild("PveFx", 30)
	if pveFx then
		local Toasts = require(script.Parent.Toasts)
		pveFx.OnClientEvent:Connect(function(kind, info)
			if kind ~= "loot" or type(info) ~= "table" then
				return
			end
			local parts = {}
			if (info.scrap or 0) > 0 then
				table.insert(parts, "+" .. info.scrap .. " chatarra")
			end
			if (info.cores or 0) > 0 then
				table.insert(parts, "+" .. info.cores .. " núcleo")
			end
			if #parts > 0 then
				Toasts.show(table.concat(parts, " · "))
			end
		end)
	end
end

return BrainbotController
