-- Ventanas grandes cómodas con mando (bóveda: "every menu reachable and closable with a gamepad").
--   * Al abrir una ventana jugando con mando, se selecciona su primer botón (arriba a la izquierda).
--   * B cierra la ventana abierta (solo mientras hay una; si no, B sigue siendo de combate).
--   * Las ventanas se marcan con la etiqueta "PanelGrande" (HUD, Misiones, Mis robots, cápsulas).
--   * Mientras hay una ventana centrada abierta (las que no llevan el atributo Lateral), el
--     jugador lleva el atributo VentanaCentro y las columnas de botones laterales se apartan.
--   * Con una ventana centrada abierta, tocar fuera (en el mundo, no en un botón) la cierra, como
--     en los simuladores populares. Una ventana con el atributo SinFondo no pone ese fondo.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Motion = require(script.Parent.Motion)
local PanelNav = {}
local CLOSE_ACTION = "DrillverseCerrarVentana"

local function usingGamepad()
	local last = UserInputService:GetLastInputType()
	return last.Name:find("Gamepad") ~= nil
end

local function openPanels()
	local list = {}
	for _, panel in CollectionService:GetTagged("PanelGrande") do
		if panel:IsA("GuiObject") and panel.Visible and panel:IsDescendantOf(player.PlayerGui) then
			table.insert(list, panel)
		end
	end
	return list
end

-- El botón visible más arriba y a la izquierda de la ventana.
local function firstButton(panel)
	local best
	for _, d in panel:GetDescendants() do
		if d:IsA("GuiButton") and d.Visible and d.Selectable and d.AbsoluteSize.X > 0 then
			local p = d.AbsolutePosition
			if not best or p.Y < best.AbsolutePosition.Y - 4 or (math.abs(p.Y - best.AbsolutePosition.Y) <= 4 and p.X < best.AbsolutePosition.X) then
				best = d
			end
		end
	end
	return best
end

local function closeAll()
	for _, panel in openPanels() do
		Motion.exit(panel) -- sale rápida y sin rebote; la orden más nueva manda
	end
	if player:GetAttribute("OpenPanel") then
		player:SetAttribute("OpenPanel", nil)
	end
	GuiService.SelectedObject = nil
end

-- Fondo para cerrar tocando fuera (móvil): un botón transparente que cubre la pantalla por
-- DEBAJO de todo lo demás del ScreenGui (ZIndex -10). Solo recibe los toques que no caen en la
-- ventana ni en un botón del HUD, y solo existe mientras hay una ventana centrada abierta.
-- Oscurece un poco el mundo (color fijo, sin animación) para que la ventana destaque.
local backdrops = {}

local function backdropFor(screen)
	local backdrop = backdrops[screen]
	if backdrop and backdrop.Parent == screen then
		return backdrop
	end
	backdrop = Instance.new("TextButton")
	backdrop.Name = "FondoCerrarVentana"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BorderSizePixel = 0
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.6
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.ZIndex = -10
	backdrop.Selectable = false -- con mando no se puede elegir: se cierra con B
	backdrop.Visible = false
	backdrop.Activated:Connect(function()
		closeAll()
	end)
	backdrop.Parent = screen
	backdrops[screen] = backdrop
	return backdrop
end

local function refresh()
	local centered = false
	for _, panel in openPanels() do
		if not panel:GetAttribute("Lateral") then
			centered = true
		end
	end
	-- Un fondo por ScreenGui con alguna ventana centrada abierta.
	local dim = {}
	for _, panel in openPanels() do
		local screen = panel:FindFirstAncestorWhichIsA("ScreenGui")
		-- Ventanas sueltas en el ScreenGui o dentro del marco que las desplaza en móvil (UiKit).
		local loose = panel.Parent == screen or (panel.Parent ~= nil and panel.Parent.Parent == screen and string.find(panel.Parent.Name, "^Desplazar") ~= nil)
		if screen and loose and not panel:GetAttribute("Lateral") and not panel:GetAttribute("SinFondo") then
			dim[screen] = true
			local backdrop = backdropFor(screen)
			if not backdrop.Visible then
				-- El fondo se funde (nunca se escala) con el mismo tiempo que entra la ventana.
				backdrop.BackgroundTransparency = 1
				backdrop.Visible = true
				Motion.fade(backdrop, 0.6, Motion.ENTER)
			end
		end
	end
	for screen, backdrop in backdrops do
		if not dim[screen] then
			backdrop.Visible = false
		end
	end
	if (player:GetAttribute("VentanaCentro") or false) ~= centered then
		player:SetAttribute("VentanaCentro", centered or nil)
	end
	if #openPanels() > 0 then
		ContextActionService:BindActionAtPriority(CLOSE_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				closeAll()
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction(CLOSE_ACTION)
		local selected = GuiService.SelectedObject
		if selected and not selected:IsDescendantOf(player.PlayerGui) then
			GuiService.SelectedObject = nil
		end
	end
end

-- Entrada con rebote para las ventanas marcadas con el atributo AnimarEntrada.
local TweenService = game:GetService("TweenService")
local function popIn(panel)
	local home = panel:GetAttribute("PosicionBase") or panel.Position
	panel:SetAttribute("PosicionBase", home)
	local reduced = player:GetAttribute("ReducedMotion") or GuiService.ReducedMotionEnabled
	if reduced then
		panel.Position = home
		return
	end
	panel.Position = home + UDim2.fromOffset(0, 40)
	TweenService:Create(panel, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = home }):Play()
end

local function watch(panel)
	if not panel:IsA("GuiObject") then
		return
	end
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible and panel:GetAttribute("AnimarEntrada") then
			popIn(panel)
		elseif panel.Visible and not panel:GetAttribute("AnimaSola") then
			-- Las demás ventanas grandes entran todas igual: crecen desde 0,92 con rebote suave.
			Motion.enter(panel)
		end
		refresh()
		if panel.Visible and usingGamepad() then
			task.defer(function()
				local button = firstButton(panel)
				if button then
					GuiService.SelectedObject = button
				end
			end)
		end
	end)
end

function PanelNav.start()
	for _, panel in CollectionService:GetTagged("PanelGrande") do
		watch(panel)
	end
	CollectionService:GetInstanceAddedSignal("PanelGrande"):Connect(watch)
	refresh()
end

return PanelNav
