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
local Controls = require(script.Parent.Controles)
local PanelNav = {}
local opened, clock = setmetatable({}, {__mode="k"}), 0
local CLOSE_ACTION = "DrillverseCerrarVentana"


local function openPanels()
	local list = {}
	for _, panel in CollectionService:GetTagged("PanelGrande") do
		if panel:IsA("GuiObject") and panel.Visible and Controls.visible(panel) then
			table.insert(list, panel)
		end
	end
	table.sort(list, function(a,b)
		local sa,sb = a:FindFirstAncestorWhichIsA("ScreenGui"), b:FindFirstAncestorWhichIsA("ScreenGui")
		local oa,ob = sa and sa.DisplayOrder or 0,sb and sb.DisplayOrder or 0
		if oa ~= ob then return oa > ob end
		return (opened[a] or 0) > (opened[b] or 0)
	end)
	return list
end

-- Solo botones alcanzables. Las pestañas ocultas pueden tener hijos Visible=true.
local function eligible(button)
	return button and button:IsA("GuiButton") and button.Active and button.Selectable
		and button.AbsoluteSize.X > 0 and button.AbsoluteSize.Y > 0 and Controls.visible(button)
end

local function buttons(root)
	local items = {}
	for _, button in root:GetDescendants() do
		if eligible(button) then table.insert(items,button) end
	end
	table.sort(items,function(a,b)
		local pa,pb=a.AbsolutePosition,b.AbsolutePosition
		if a.SelectionOrder~=b.SelectionOrder then return a.SelectionOrder < b.SelectionOrder end
		if pa.Y~=pb.Y then return pa.Y<pb.Y end
		if pa.X~=pb.X then return pa.X<pb.X end
		return a.Name<b.Name
	end)
	return items
end

local function focus(panel)
	if not Controls.pad() or GuiService.MenuIsOpen then return end
	local selected=GuiService.SelectedObject
	if eligible(selected) and (not panel or selected:IsDescendantOf(panel)) then return end
	GuiService.SelectedObject=panel and buttons(panel)[1] or nil
end

local function closeAll()
	local top=openPanels()[1]
	if top then
		if not Controls.close(top) then
			Motion.exit(top)
			if player:GetAttribute("OpenPanel") then player:SetAttribute("OpenPanel", nil) end
		end
	else
		player:SetAttribute("MenuAbierto",nil)
		GuiService.SelectedObject=nil
	end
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

-- Salto y joystick no deben capturar pulsaciones mientras la ventana ocupa la pantalla.
local savedTouch=nil
local function updateTouch(open)
 if open and UserInputService.TouchEnabled and savedTouch==nil then
  savedTouch=GuiService.TouchControlsEnabled
  if savedTouch then GuiService.TouchControlsEnabled=false end
 elseif not open and savedTouch~=nil then
  if savedTouch then GuiService.TouchControlsEnabled=true end
  savedTouch=nil
 end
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
	local top=openPanels()[1]
	local leaving = player:GetAttribute("PanelDeJuego") and not top
	player:SetAttribute("PanelDeJuego",top and true or nil)
	updateTouch(top~=nil)
	if leaving and Controls.pad() then
		-- Roblox puede elegir el botón de detrás al ocultar el panel. Liberar el mando
		-- tras ese cambio, solo al volver al mundo y nunca al cambiar de subpágina.
		GuiService.SelectedObject=nil
		game:GetService("RunService").Heartbeat:Once(function()
			if not openPanels()[1] and not GuiService.MenuIsOpen and not player:GetAttribute("MenuAbierto") then
				GuiService.SelectedObject=nil
			end
		end)
	end
	task.defer(function()
		if top==openPanels()[1] then focus(top) end
	end)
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
	panel.SelectionGroup = true
	for _,dir in {"Up","Down","Left","Right"} do panel["SelectionBehavior"..dir] = Enum.SelectionBehavior.Stop end
	local function order()
		if panel.Visible then clock+=1 opened[panel]=clock end
	end
	order()
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		order()
		if panel.Visible and panel:GetAttribute("AnimarEntrada") then
			popIn(panel)
		elseif panel.Visible and not panel:GetAttribute("AnimaSola") then
			-- Las demás ventanas grandes entran todas igual: crecen desde 0,92 con rebote suave.
			Motion.enter(panel)
		end
		refresh()
			end)
end

function PanelNav.start()
	-- Lo elegido con mando se marca igual en todas las ventanas: marco dorado con filo azul.
	PanelNav.selection = require(script.Parent.Filigrana).seleccion()
	pcall(function() -- si fallara, queda el marco de Roblox y la navegación sigue igual
		player.PlayerGui.SelectionImageObject = PanelNav.selection
	end)
	for _, panel in CollectionService:GetTagged("PanelGrande") do
		watch(panel)
	end
	CollectionService:GetInstanceAddedSignal("PanelGrande"):Connect(function(panel)
		watch(panel)
		task.defer(refresh)
	end)
	CollectionService:GetInstanceRemovedSignal("PanelGrande"):Connect(function() task.defer(refresh) end)
	local function goToHud()
		if GuiService.SelectedObject or openPanels()[1] or not Controls.pad() or player:GetAttribute("DialogoNpc") then return end
		-- Con el aviso del centro a la vista, la cruceta lleva a sus botones (vender, más sitio, comprar).
		local aviso=player:GetAttribute("AvisoCentro") and player.PlayerGui:FindFirstChild("DrillverseAvisoCentral")
		local suyo=aviso and buttons(aviso)[1]
		if suyo then GuiService.SelectedObject=suyo return end
		-- Si la guía señala un botón, derecha a ese: cruceta abajo y A.
		local ok,Spotlight=pcall(require,script.Parent.Spotlight)
		local key=ok and Spotlight.current and Spotlight.current()
		local marked=key and Spotlight.find(key)
		if marked and not marked:IsA("GuiButton") then marked=marked:FindFirstChildWhichIsA("GuiButton",true) end
		if eligible(marked) then GuiService.SelectedObject=marked return end
		local hud=player.PlayerGui:FindFirstChild("DrillverseHUD")
		local first=hud and hud:FindFirstChild("Taladros",true)
		if not eligible(first) then first=hud and hud:FindFirstChild("Menu",true) end
		if eligible(first) then GuiService.SelectedObject=first end
	end
	Controls.bind("Accesos", Enum.KeyCode.DPadDown,goToHud)
	-- Con los botones superiores también se llega a los controles de listas largas.
	local function step(dir)
		local selected=GuiService.SelectedObject
		local top=openPanels()[1]
		if not top and not selected then return end
		local items=buttons(top or player.PlayerGui)
		if #items>0 then
			local index=table.find(items,selected) or (dir>0 and 0 or 1)
			GuiService.SelectedObject=items[(index-1+dir)%#items+1]
		end
	end
	Controls.bind("Anterior",Enum.KeyCode.ButtonL1,function() step(-1) end)
	Controls.bind("Siguiente",Enum.KeyCode.ButtonR1,function() step(1) end)
	ContextActionService:BindActionAtPriority(CLOSE_ACTION,function(_,state)
		if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
		if openPanels()[1] or GuiService.SelectedObject or player:GetAttribute("MenuAbierto") then
			if state==Enum.UserInputState.Begin then closeAll() end
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end,false,Enum.ContextActionPriority.High.Value,Enum.KeyCode.ButtonB)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if not Controls.pad() then GuiService.SelectedObject=nil end
		task.defer(refresh)
	end)
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		if GuiService.SelectedObject then Controls.cancel() end
	end)
	-- Si una compra reconstruye la fila o desaparece el botón, recupera el foco.
	local elapsed=0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<.16 then return end
		elapsed=0
		if not Controls.pad() then return end
		local top=openPanels()[1]
		if top then focus(top) end
	end)
	refresh()
end

return PanelNav
