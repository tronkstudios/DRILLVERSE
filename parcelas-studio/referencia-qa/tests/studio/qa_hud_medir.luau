-- QA · Mide el HUD en el CLIENTE de un Play (hilo de mapa, 19-12-2026).
-- Se instala como ModuleScript temporal y se llama desde execute_luau (Client):
--   require(ReplicatedStorage.QA_Hud)() -> texto con medidas
-- Por cada ScreenGui activa toma sus piezas de primer nivel visibles (y las de las columnas del HUD),
-- y cuenta: solapes entre piezas, piezas fuera de pantalla, texto más pequeño dibujado, textos que
-- no caben (TextFits) y botones más pequeños que 44 px. Incluye el joystick y el salto táctiles.
-- Todas las AbsolutePosition comparten origen (bajo la barra de Roblox), así que se comparan directas.
return function(label)
	local Players = game:GetService("Players")
	local GuiService = game:GetService("GuiService")
	local UserInputService = game:GetService("UserInputService")
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local view = workspace.CurrentCamera.ViewportSize
	local inset = GuiService:GetGuiInset()
	local W, H = view.X, view.Y - inset.Y -- zona de la interfaz bajo la barra

	-- Paneles y capas que no son HUD (ventanas, efectos a pantalla completa): no cuentan en solapes.
	local SKIP_GUI = { Freecam = true, CombatFxGui = true, Carretilla = true, AbilityHud = true, MechaHud = true }
	local SKIP_CHILD = { PanelGrande = true }

	local function visibleChain(obj)
		local o = obj
		while o and not o:IsA("LayerCollector") do
			if o:IsA("GuiObject") and not o.Visible then
				return false
			end
			o = o.Parent
		end
		return o ~= nil and o.Enabled
	end
	local function drawn(obj)
		if obj.AbsoluteSize.X < 2 or obj.AbsoluteSize.Y < 2 then
			return false
		end
		if obj.BackgroundTransparency < 0.95 then
			return true
		end
		for _, d in obj:GetDescendants() do
			if d:IsA("GuiObject") and visibleChain(d) and ((d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.TextTransparency < 1
				or (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" and d.ImageTransparency < 1
				or d.BackgroundTransparency < 0.95 and d.AbsoluteSize.X > 2) then
				return true
			end
		end
		return false
	end

	local pieces = {}
	local function add(name, obj)
		if obj and obj:IsA("GuiObject") and visibleChain(obj) and drawn(obj) then
			table.insert(pieces, { name = name, obj = obj, p = obj.AbsolutePosition, s = obj.AbsoluteSize })
		end
	end
	local columns = { ColumnaDerecha = true, Eventos = true, Avisos = true, Accesos = true }
	for _, gui in pg:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and not SKIP_GUI[gui.Name] and gui.Name ~= "TouchGui" then
			for _, child in gui:GetChildren() do
				if child:IsA("GuiObject") and not child:HasTag("PanelGrande") then
					if columns[child.Name] then
						for _, sub in child:GetChildren() do
							if sub:IsA("GuiObject") and columns[sub.Name] then
								for _, leaf in sub:GetChildren() do
									add(gui.Name .. "." .. child.Name .. "." .. sub.Name .. "." .. leaf.Name, leaf)
								end
							else
								add(gui.Name .. "." .. child.Name .. "." .. sub.Name, sub)
							end
						end
					else
						add(gui.Name .. "." .. child.Name, child)
					end
				end
			end
		end
	end
	-- Controles táctiles de Roblox (joystick y salto), si los hay.
	local touch = pg:FindFirstChild("TouchGui")
	local touchFrame = touch and touch.Enabled and touch:FindFirstChild("TouchControlFrame")
	if touchFrame then
		for _, name in { "ThumbstickFrame", "DynamicThumbstickFrame", "JumpButton" } do
			local f = touchFrame:FindFirstChild(name)
			if f then
				add("TOQUE." .. name, f)
			end
		end
	end

	-- Solapes (un rectángulo dentro de otro de la misma pieza no cuenta: se ignoran padres e hijos).
	local overlaps = {}
	for i = 1, #pieces do
		for j = i + 1, #pieces do
			local a, b = pieces[i], pieces[j]
			if not a.obj:IsDescendantOf(b.obj) and not b.obj:IsDescendantOf(a.obj) then
				local x = math.min(a.p.X + a.s.X, b.p.X + b.s.X) - math.max(a.p.X, b.p.X)
				local y = math.min(a.p.Y + a.s.Y, b.p.Y + b.s.Y) - math.max(a.p.Y, b.p.Y)
				if x > 1 and y > 1 then
					table.insert(overlaps, string.format("%s × %s (%dx%d)", a.name, b.name, x, y))
				end
			end
		end
	end
	local outside = {}
	for _, piece in pieces do
		local topbar = piece.obj:FindFirstAncestorWhichIsA("ScreenGui")
		if topbar and topbar.IgnoreGuiInset then
			continue -- botones propios metidos en la barra de Roblox (sonido, comodidad)
		end
		if piece.p.X < -1 or piece.p.Y < -1 or piece.p.X + piece.s.X > W + 1 or piece.p.Y + piece.s.Y > H + 1 then
			table.insert(outside, piece.name)
		end
	end
	-- Texto y botones dentro de las piezas medidas.
	local minText, minTextName, cut, minTap, minTapName = math.huge, "", {}, math.huge, ""
	for _, piece in pieces do
		for _, d in { piece.obj, table.unpack(piece.obj:GetDescendants()) } do
			if d:IsA("GuiObject") and visibleChain(d) and d.AbsoluteSize.Y > 1 then
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.TextTransparency < 1 then
					local lines = select(2, string.gsub(d.ContentText, "\n", "")) + 1
					local k = 1 -- tamaño dibujado: TextSize por las UIScale de sus antepasados
					local o = d
					while o and not o:IsA("LayerCollector") do
						local sc = o:FindFirstChildWhichIsA("UIScale")
						if sc then
							k *= sc.Scale
						end
						o = o.Parent
					end
					local px = if d.TextScaled then d.TextBounds.Y / lines else d.TextSize * k
					if px > 0 and px < minText then
						minText, minTextName = px, piece.name .. ">" .. d.Name .. "«" .. string.sub(d.ContentText, 1, 18) .. "»"
					end
					if not d.TextFits then
						table.insert(cut, piece.name .. ">" .. d.Name .. "«" .. string.sub(d.ContentText, 1, 18) .. "»")
					end
				end
				if d:IsA("GuiButton") and d.Active then
					local side = math.min(d.AbsoluteSize.X, d.AbsoluteSize.Y)
					if side < minTap then
						minTap, minTapName = side, piece.name .. ">" .. d.Name
					end
				end
			end
		end
	end
	local list = {}
	for _, piece in pieces do
		table.insert(list, string.format("  %s [%d,%d %dx%d]", piece.name, piece.p.X, piece.p.Y, piece.s.X, piece.s.Y))
	end
	table.sort(list)
	return string.format("== %s · pantalla %dx%d (zona %dx%d) · entrada %s · táctil %s\nsolapes %d%s\nfuera %d%s\ntexto mínimo %.1f px (%s)\ntextos que no caben %d%s\nbotón mínimo %s px (%s)\npiezas:\n%s",
		label or "", view.X, view.Y, W, H, tostring(UserInputService.PreferredInput), tostring(touchFrame ~= nil),
		#overlaps, #overlaps > 0 and (": " .. table.concat(overlaps, "; ")) or "",
		#outside, #outside > 0 and (": " .. table.concat(outside, ", ")) or "",
		minText, minTextName, #cut, #cut > 0 and (": " .. table.concat(cut, "; ")) or "",
		minTap == math.huge and "-" or tostring(minTap), minTapName, table.concat(list, "\n"))
end
