-- Pantalla del Renacer: «ahora / después» y el Taller del Renacer. Solo enseña y pide: el servidor
-- (RebirthService) comprueba, reinicia y guarda. Fórmulas y textos en Config/Rebirth.
--   * Cuando terminas una región (state.rebirthReady), sale un botón RENACER arriba y la ventana se
--     abre sola una vez por sesión. Desde la ventana: «Renacer» (pide confirmación con un segundo
--     toque) y la pestaña Taller para gastar los puntos.
--   * Remotos: Renacer (RemoteFunction "Info", "Renacer", "Mejorar") y Renacido (efecto de todos).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rebirth = require(Shared.Config.Rebirth)
local UiKit = require(script.Parent.UiKit)
local HudLayout = require(script.Parent.HudLayout)
local Icons = require(Shared.Icons)
local IconosTexto = require(Shared.IconosTexto)

local COLORS = UiKit.COLORS
local LEFT = Enum.TextXAlignment.Left
local GOLD = Color3.fromRGB(255, 205, 70)
local player = Players.LocalPlayer

local PERK_ICONS = { Speed = "rbDrillSpeed", Power = "rbStrongArm", Backpack = "rbBigBag", Sell = "rbSeller", Lucky = "rbLuckNose" }

local RenacerController = {}
local remote
local gui, window, hudButton
local info, state = nil, nil
local shownReady = false
local confirmAt = 0
local widgets = {}

local function ask(action, arg)
	if not remote then
		return false
	end
	local ok, success, result = pcall(remote.InvokeServer, remote, action, arg)
	if ok and success and type(result) == "table" then
		info = result
	end
	return ok and success
end

local function percent(mult)
	return string.format("+%d %%", math.floor((mult - 1) * 100 + 0.5))
end

local function fillList(frame, items, color)
	for _, child in frame:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	for i, text in items do
		UiKit.label(frame, {
			Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(8, 30 + (i - 1) * 24),
			Text = "• " .. text, TextXAlignment = LEFT, TextColor3 = color,
		}, true)
	end
end

local function render()
	if not window or not info then
		return
	end
	local w = widgets
	local region = info.regionName ~= "" and info.regionName or info.goalName
	w.goal.Text = if info.ok
		then string.format("¡Has terminado %s! Puedes renacer más fuerte.", region)
		else string.format("Termina %s (planta %d) para renacer. Llevas %d.", region, info.goal or 4, info.done or 0)
	w.now.Text = string.format("AHORA\nVender: %s\nRenaceres: %d", percent(info.sellNow or 1), info.count or 0)
	w.after.Text = string.format("DESPUÉS\nVender: %s\n+%d punto%s del Taller", percent(info.sellAfter or 1.5), info.points or 1, (info.points or 1) == 1 and "" or "s")
	fillList(w.lose, info.lose or {}, Color3.fromRGB(255, 140, 140))
	fillList(w.keep, info.keep or {}, Color3.fromRGB(130, 235, 140))
	w.go.setColor(if info.ok then COLORS.green else COLORS.grey)
	w.go.setText(if info.ok then (if os.clock() - confirmAt < 4 then "¿SEGURO? TOCA OTRA VEZ" else "RENACER") else "AÚN NO")
	w.points.Text = string.format("Puntos para gastar: %d", info.pointsLeft or 0)
	for _, perk in Rebirth.PERKS do
		local row = w.perks[perk.id]
		local level = (info.perks or {})[perk.id] or 0
		row.level.Text = string.format("%s: %s  ·  nivel %d / %d", perk.name, perk.text, level, perk.max)
		local can = level < perk.max and (info.pointsLeft or 0) > 0
		row.button.setColor(if can then COLORS.purple else COLORS.grey)
		row.button.setText(if level >= perk.max then "MÁXIMO" else "MEJORAR")
	end
end

local function build()
	gui = UiKit.new("ScreenGui", { Name = "Renacer", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	window = UiKit.window(gui, "Renacer", "RENACER", "rebirth", COLORS.purple, Vector2.new(620, 500), { "Renacer", "Taller" })
	window.frame:AddTag("PanelGrande")
	local page, taller = window.pages[1], window.pages[2]
	local w = widgets
	w.goal = UiKit.label(page, { Size = UDim2.new(1, 0, 0, 26), Text = "", TextXAlignment = LEFT }, true)
	w.now = UiKit.label(UiKit.box(page, { Size = UDim2.new(0.5, -6, 0, 86), Position = UDim2.fromOffset(0, 32) }, COLORS.row, 12), { Size = UDim2.fromScale(1, 1), Text = "" }, true)
	local afterBox = UiKit.box(page, { Size = UDim2.new(0.5, -6, 0, 86), Position = UDim2.new(0.5, 6, 0, 32) }, UiKit.tint(GOLD, 0.55), 12)
	w.after = UiKit.label(afterBox, { Size = UDim2.fromScale(1, 1), Text = "" }, true)
	w.lose = UiKit.box(page, { Size = UDim2.new(0.5, -6, 0, 160), Position = UDim2.fromOffset(0, 126) }, COLORS.well, 12, true)
	UiKit.label(w.lose, { Size = UDim2.new(1, -12, 0, 24), Position = UDim2.fromOffset(8, 4), Text = "Empiezas de nuevo", TextXAlignment = LEFT, TextColor3 = Color3.fromRGB(255, 140, 140) })
	w.keep = UiKit.box(page, { Size = UDim2.new(0.5, -6, 0, 160), Position = UDim2.new(0.5, 6, 0, 126) }, COLORS.well, 12, true)
	UiKit.label(w.keep, { Size = UDim2.new(1, -12, 0, 24), Position = UDim2.fromOffset(8, 4), Text = "Te lo quedas", TextXAlignment = LEFT, TextColor3 = Color3.fromRGB(130, 235, 140) })
	w.go = UiKit.button(page, { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.new(0, 0, 1, -56) }, "RENACER", COLORS.green, "rebirth", function()
		if not info or not info.ok then
			w.go.shake()
			return
		end
		if os.clock() - confirmAt > 4 then
			confirmAt = os.clock() -- un toque de más: un niño no renace sin querer
			render()
			return
		end
		confirmAt = 0
		if ask("Renacer") then
			window.close()
		else
			w.go.shake()
		end
		render()
	end)
	-- Taller del Renacer
	Icons.new(taller, IconosTexto.elige({ "rebirthPoint", "star" }) or "star", { Size = UDim2.fromOffset(26, 26) })
	w.points = UiKit.label(taller, { Size = UDim2.new(1, -32, 0, 26), Position = UDim2.fromOffset(32, 0), Text = "", TextXAlignment = LEFT })
	w.perks = {}
	for i, perk in Rebirth.PERKS do
		local row = UiKit.box(taller, { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 32 + (i - 1) * 62) }, COLORS.row, 12)
		Icons.new(row, IconosTexto.elige({ PERK_ICONS[perk.id] or perk.icon, perk.icon }) or "star", { Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) })
		local level = UiKit.label(row, { Size = UDim2.new(1, -220, 1, 0), Position = UDim2.fromOffset(60, 0), TextXAlignment = LEFT, Text = "" }, true)
		local button
		button = UiKit.button(row, { Size = UDim2.fromOffset(150, 46), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -5, 0.5, 0) }, "MEJORAR", COLORS.purple, nil, function()
			if not ask("Mejorar", perk.id) then
				button.shake()
			end
			render()
		end)
		w.perks[perk.id] = { level = level, button = button }
	end
end

function RenacerController.open(tab)
	if not window then
		build()
	end
	ask("Info")
	render()
	window.open(tab)
end

local function setReady(ready)
	if hudButton then
		hudButton.frame.Visible = ready == true
	end
	if ready and not shownReady then
		shownReady = true
		task.delay(1.5, RenacerController.open)
	end
end

function RenacerController.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remote = remotes:WaitForChild("Renacer", 30)
	if not remote then
		return
	end
	local hud = UiKit.new("ScreenGui", { Name = "RenacerBoton", ResetOnSpawn = false, DisplayOrder = 4 }, player:WaitForChild("PlayerGui"))
	hudButton = UiKit.button(hud, { Size = UDim2.fromOffset(170, 50), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70) }, "RENACER", COLORS.purple, "rebirth", function()
		RenacerController.open()
	end)
	hudButton.frame.Visible = false
	-- Va en la fila de eventos de la columna derecha (HudLayout), junto a los copos: antes iba suelto
	-- arriba al centro (y = 70) y tapaba la meta del taladro y, en móvil vertical, la tarjeta del
	-- objetivo (prueba tests/luau/hud_solapes.py, 19-12). Así se aparta con lo demás y nunca se pisa.
	HudLayout.adopt(hudButton.frame, HudLayout.eventRow(), 0)
	remotes:WaitForChild("State").OnClientEvent:Connect(function(newState)
		state = newState
		if type(state) == "table" then
			setReady(state.rebirthReady)
			if window and window.frame.Visible then
				ask("Info")
				render()
			end
		end
	end)
	remotes.OpenShop.OnClientEvent:Connect(function(key)
		if key == "Renacer" then
			RenacerController.open()
		end
	end)
end

return RenacerController
