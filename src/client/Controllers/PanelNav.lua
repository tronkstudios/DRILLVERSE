-- Ventanas grandes cómodas con mando (bóveda: "every menu reachable and closable with a gamepad").
--   * Al abrir una ventana jugando con mando, se selecciona su primer botón (arriba a la izquierda).
--   * B cierra la ventana abierta (solo mientras hay una; si no, B sigue siendo de combate).
--   * Las ventanas se marcan con la etiqueta "PanelGrande" (HUD, Misiones, Mis robots, cápsulas).
--   * Mientras hay una ventana centrada abierta (las que no llevan el atributo Lateral), el
--     jugador lleva el atributo VentanaCentro y las columnas de botones laterales se apartan.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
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
		panel.Visible = false
	end
	if player:GetAttribute("OpenPanel") then
		player:SetAttribute("OpenPanel", nil)
	end
	GuiService.SelectedObject = nil
end

local function refresh()
	local centered = false
	for _, panel in openPanels() do
		if not panel:GetAttribute("Lateral") then
			centered = true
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
