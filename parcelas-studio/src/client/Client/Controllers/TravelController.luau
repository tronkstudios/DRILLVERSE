-- Botones de viaje del HUD (TALADROS, VENDER y MINAS): piden el viaje al servidor
-- (TravelService, remoto Remotes.Viajar) y lo acompañan con un fundido breve. MINAS abre una
-- ventana con las minas (zonas) abiertas; la última en la que estuvo va arriba, marcada, y se
-- toca una vez para ir. El servidor valida todo; aquí solo se pide y se dibuja.
--   local travel = TravelController.create(gui, { toast = toast })
--   travel.go("Drills" | "Sell")   travel.openMines()   travel.render(state)
--   travel.minesFrame              -- la ventana de minas (el HUD la trata como sus ventanas)
-- En pantalla táctil, al llegar a TALADROS o VENDER sale un botón para usar el puesto (ver «AL LLEGAR»).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Icons = require(Shared.Icons)
local Parcelas = require(Shared.Config.Parcelas)
local Regiones = require(Shared.Config.Regiones)
local HudLayout = require(script.Parent.HudLayout)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local COLORS = UiKit.COLORS
local ROW = 60 -- alto de cada mina en la lista (más de 44 px también encogida)

-- Cada mina con su paisaje (pradera, setas, coral, cantera, cristal...): zone01 a zone12.
local function zoneIcon(id: number): string
	local name = string.format("zone%02d", id)
	return if Icons.has(name) then name else "zone"
end

local TravelController = {}

function TravelController.create(gui: Instance, callbacks: { toast: (string) -> () })
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local state: any = nil
	local busy = false

	-- Fundido: un velo oscuro que sube y baja (sin movimiento: vale con «reducir movimiento»).
	local layer = UiKit.new("ScreenGui", { Name = "DrillverseViaje", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40 }, player:WaitForChild("PlayerGui"))
	local veil = UiKit.new("Frame", { Name = "Velo", Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.ink, BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, Active = false }, layer)
	local function fade(to: number, time: number)
		veil.Visible = true
		local tween = TweenService:Create(veil, TweenInfo.new(if Ui.reducedMotion() then 0.05 else time), { BackgroundTransparency = to })
		tween:Play()
		task.wait(if Ui.reducedMotion() then 0.05 else time)
		if to >= 1 then
			veil.Visible = false
		end
	end

	local function rootPart(): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end

	-- El servidor contesta lo mismo si ha viajado que si solo ha usado el mostrador de al lado: se
	-- distinguen por el salto del personaje. Devuelve una función que dice si lo ha habido (espera un
	-- segundo como mucho a que llegue la posición nueva).
	local function watchJump(): () -> boolean
		local root = rootPart()
		local last, jumped = root and root.Position, false
		local link = RunService.Heartbeat:Connect(function()
			local now = rootPart()
			if now then
				jumped = jumped or (last ~= nil and (now.Position - last).Magnitude > 8)
				last = now.Position
			end
		end)
		return function()
			local limit = os.clock() + 1
			while not jumped and os.clock() < limit do
				task.wait()
			end
			link:Disconnect()
			return jumped
		end
	end

	local arrive: (string) -> ()
	local leave: () -> ()

	local function go(kind: string, zone: number?)
		if busy then
			return
		end
		local remote = remotes:FindFirstChild("Viajar")
		if not remote then
			return
		end
		busy = true
		leave()
		task.spawn(function()
			local landed = if (kind == "Drills" or kind == "Sell") and HudLayout.profile().touch then watchJump() else nil
			SoundController.play("travel") -- fuuu y pop: se nota que viajas
			fade(0.35, 0.12)
			local okCall, ok, text = pcall(remote.InvokeServer, remote, kind, zone)
			fade(1, 0.25)
			if okCall and text then
				callbacks.toast(text)
			end
			busy = false
			if landed and landed() and okCall and ok then
				arrive(kind)
			end
			return ok
		end)
	end

	------------------------------------------------------------------ AL LLEGAR
	-- Botón para usar el puesto recién alcanzado sin tener que acertar en el mostrador con el dedo (en
	-- vertical fallaba). No abre ni vende por su cuenta: repite la misma petición y el servidor mide la
	-- distancia como siempre. Se va al usarlo, al alejarse o al abrir una ventana. El aviso normal del
	-- mostrador sigue igual.
	local ACCESS = { Drills = { text = "Abrir taller", icon = "drill" }, Sell = { text = "Vender ahora", icon = "coin" } }
	local AWAY = 14 -- studs desde donde te deja el viaje (a 6 del mostrador; el servidor admite 22)
	local AGAIN = 2.6 -- TravelService.COOLDOWN y una pizca: antes contestaría «Espera un momento»
	local access: { [string]: any } = {}
	local here: any = nil -- { kind, at, time, used }
	local watching: RBXScriptConnection? = nil

	leave = function()
		here = nil
		if watching then
			watching:Disconnect()
			watching = nil
		end
		for kind, button in access do
			button.frame.Visible = false
			button.setText(ACCESS[kind].text)
		end
	end

	-- De pie, centrado encima de la franja del joystick. Tumbado, entre las herramientas y el salto,
	-- donde cae el pulgar; si no cabe, encima de las herramientas.
	local function place(frame: GuiObject)
		local area, origin = (gui :: ScreenGui).AbsoluteSize, (gui :: ScreenGui).AbsolutePosition
		local screen = player:FindFirstChildOfClass("PlayerGui")
		local function find(...: string): GuiObject?
			local at: Instance? = screen
			for _, name in { ... } do
				at = at and at:FindFirstChild(name)
			end
			return if at and at:IsA("GuiObject") and at.Visible and at.AbsoluteSize.X > 0 then at else nil
		end
		local width = frame.Size.X.Offset
		local x, bottom = area.X / 2, area.Y - 14
		if area.Y > area.X then
			bottom = math.min(area.Y - 130, HudLayout.joystickTop() - origin.Y - 10)
		else
			local tools = find("DrillverseHotbar", "Herramientas")
			local jump = find("TouchGui", "TouchControlFrame", "JumpButton")
			local stick = find("TouchGui", "TouchControlFrame", "DynamicThumbstickFrame")
			local left = if stick then stick.AbsolutePosition.X + stick.AbsoluteSize.X - origin.X + 8 else 14
			local right = if jump then jump.AbsolutePosition.X - origin.X - 14 else area.X - 14
			local free = if tools then math.max(left, tools.AbsolutePosition.X + tools.AbsoluteSize.X - origin.X + 10) else left
			if right - free >= width then
				left = free
			elseif tools then
				bottom = tools.AbsolutePosition.Y - origin.Y - 8
			end
			x = math.clamp(x, left + width / 2, math.max(left + width / 2, right - width / 2))
		end
		frame.Position = UDim2.fromOffset(math.round(x), math.round(bottom))
	end

	local function check()
		local root = rootPart()
		if not here or not root or (root.Position - here.at).Magnitude > AWAY or HudLayout.windowOpen() or player:GetAttribute("OpenPanel")
			or (here.kind == "Sell" and state and (state.backpackCount or 0) <= 0) then
			leave()
			return
		end
		local frame = access[here.kind].frame
		frame.Visible = not HudLayout.menuOpen() and not player:GetAttribute("DialogoNpc") and not player:GetAttribute("PanelDeJuego")
		if frame.Visible then
			place(frame)
		end
	end

	arrive = function(kind: string)
		leave()
		local root = rootPart()
		if not root then
			return
		end
		here = { kind = kind, at = root.Position, time = os.clock(), used = false }
		local elapsed = 0
		watching = RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed >= 0.1 then
				elapsed = 0
				check()
			end
		end)
		check()
	end

	for kind, info in ACCESS do
		access[kind] = UiKit.button(gui, {
			Name = "Acceso" .. kind, Size = UDim2.fromOffset(188, 52), AnchorPoint = Vector2.new(0.5, 1), Visible = false, Selectable = false, ZIndex = 6,
		}, info.text, COLORS.green, info.icon, function()
			local from = here
			if not from or from.used then
				return
			end
			from.used = true
			access[kind].setText("Un momento")
			task.delay(math.max(0, from.time + AGAIN - os.clock()), function()
				if here == from then
					leave()
					go(kind)
				end
			end)
		end)
		access[kind].frame:SetAttribute("Acceso", true) -- la caja de Bujía lo respeta (BujiaDialogue)
	end

	------------------------------------------------------------------ VENTANA DE MINAS
	local window = UiKit.window(gui, "Minas", if Parcelas.ON then "PARCELAS" else "MINAS", "zone", COLORS.green, Vector2.new(520, 430), {})
	window.frame:SetAttribute("AnimarEntrada", nil)
	-- La lista ya tiene scroll. Aprovechar el área útil sin crear un segundo lienzo.
	window.ownCompact=true
	local zoom=window.frame:FindFirstChildOfClass("UIScale")
	local caption=UiKit.label(window.frame, {
		Size = UDim2.new(1, -36, 0, 22), Position = UDim2.fromOffset(18, 62), TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COLORS.soft, Text = if Parcelas.ON then "Toca una parcela para ir. Las cerradas se abren con un taladro mejor." else "Toca una mina para ir. Arriba, la última en la que estuviste.",
	}, true)
	local list = UiKit.grid(window.frame, { Size = UDim2.new(1, -28, 1, -100), Position = UDim2.fromOffset(14, 90) }, Vector2.new(0, 0))
	list:FindFirstChildOfClass("UIGridLayout"):Destroy()
	UiKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local function resizeMap()
		local a=Ui.available(gui)
		local small=a.X<568 or a.Y<473
		if zoom then
			zoom:SetAttribute("Lleno",small or nil)
			local base=if small then 1 else Ui.fitScale(gui,520,430)
			zoom:SetAttribute("Base",base)
			zoom.Scale=base
		end
		window.frame.Position=UDim2.fromScale(.5,.5)
		window.frame.Size=if small then UDim2.fromOffset(math.min(580,a.X-34),math.min(560,a.Y-30)) else UDim2.fromOffset(520,430)
		if caption and caption:IsA("TextLabel") then
			caption.Text=if small then "Elige un destino. Mejora tu taladro para abrir más." elseif Parcelas.ON then "Toca una parcela para ir. Las cerradas se abren con un taladro mejor." else "Elige una mina para viajar."
		end
	end
	Ui.onResize(gui,resizeMap)
	resizeMap()
	local rows: { [number]: any } = {}
	for _, field in Fields do
		local id = field.id
		local row = UiKit.button(list, { Name = "Mina" .. id, Size = UDim2.new(1, -8, 0, ROW), LayoutOrder = 100 + id }, field.name, COLORS.blue, zoneIcon(id), function()
			local zones = state and state.zones or 1
			if id > zones then
				rows[id].button.shake()
				callbacks.toast(Parcelas.ON and state and Regiones.texto(state, id) or "Esa mina aún está cerrada")
				return
			end
			window.close()
			go("Mine", id)
		end)
		-- El dibujo de la mina manda en la fila: grande, y el nombre a su derecha. Es una lista: todos los
		-- dibujos y nombres en la misma columna, pasado el remate dorado.
		row.frame:SetAttribute("Suelto", true)
		local picture = row.frame:FindFirstChild("Icon")
		if picture then
			picture.AnchorPoint = Vector2.new(0, 0.5)
			picture.Size, picture.Position = UDim2.fromOffset(48, 48), UDim2.new(0, 24, 0.5, 0)
		end
		local title = row.frame:FindFirstChildOfClass("TextLabel")
		if title then
			title.TextScaled = true
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.Size, title.Position = UDim2.new(1, -140, 1, -14), UDim2.fromOffset(84, 7)
		end
		local lock = Icons.new(row.frame, "lock", { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -22, 0.5, 0), Visible = false, ZIndex = 3 })
		rows[id] = { button = row, lock = lock }
	end

	local function renderMines()
		local zones = state and state.zones or 1
		local last = player:GetAttribute("UltimaMina") or 1
		for id, r in rows do
			local open = id <= zones
			local isLast = id == last and open
			-- La última va la primera y en verde; las cerradas, al final y en gris con candado.
			r.button.frame.LayoutOrder = if isLast then 0 elseif open then 100 + id else 200 + id
			r.button.setColor(if isLast then COLORS.green elseif open then COLORS.blue else COLORS.grey)
			r.button.setText(if isLast then Fields[id].name .. "  ·  aquí estabas" else Fields[id].name)
			r.button.setTextColor(if open then Color3.new(1, 1, 1) else COLORS.soft)
			r.lock.Visible = not open
		end
	end

	local function openMines()
		renderMines()
		list.CanvasPosition = Vector2.zero -- solo al abrir: con cada cambio de la partida se iba arriba mientras elegías
		window.open()
	end
	player:GetAttributeChangedSignal("UltimaMina"):Connect(function()
		if window.frame.Visible then
			renderMines()
		end
	end)

	return {
		go = go,
		openMines = openMines,
		minesFrame = window.frame,
		render = function(newState)
			state = newState
			if window.frame.Visible then
				renderMines()
			end
		end,
	}
end

return TravelController
