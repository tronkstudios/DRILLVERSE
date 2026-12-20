-- Botones de viaje del HUD (TALADROS, VENDER y MINAS): piden el viaje al servidor
-- (TravelService, remoto Remotes.Viajar) y lo acompañan con un fundido breve. MINAS abre una
-- ventana con las minas (zonas) abiertas; la última en la que estuvo va arriba, marcada, y se
-- toca una vez para ir. El servidor valida todo; aquí solo se pide y se dibuja.
--   local travel = TravelController.create(gui, { toast = toast })
--   travel.go("Drills" | "Sell")   travel.openMines()   travel.render(state)
--   travel.minesFrame              -- la ventana de minas (el HUD la trata como sus ventanas)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Icons = require(Shared.Icons)
local Parcelas = require(Shared.Config.Parcelas)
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

	local function go(kind: string, zone: number?)
		if busy then
			return
		end
		local remote = remotes:FindFirstChild("Viajar")
		if not remote then
			return
		end
		busy = true
		task.spawn(function()
			SoundController.play("travel") -- fuuu y pop: se nota que viajas
			fade(0.35, 0.12)
			local okCall, ok, text = pcall(remote.InvokeServer, remote, kind, zone)
			fade(1, 0.25)
			if okCall and text then
				callbacks.toast(text)
			end
			busy = false
			return ok
		end)
	end

	------------------------------------------------------------------ VENTANA DE MINAS
	local window = UiKit.window(gui, "Minas", if Parcelas.ON then "PARCELAS" else "MINAS", "zone", COLORS.green, Vector2.new(520, 430), {})
	window.frame:SetAttribute("AnimarEntrada", nil)
	UiKit.label(window.frame, {
		Size = UDim2.new(1, -36, 0, 22), Position = UDim2.fromOffset(18, 62), TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COLORS.soft, Text = if Parcelas.ON then "Toca una parcela para ir. Las cerradas se abren con un taladro mejor." else "Toca una mina para ir. Arriba, la última en la que estuviste.",
	}, true)
	local list = UiKit.grid(window.frame, { Size = UDim2.new(1, -28, 1, -100), Position = UDim2.fromOffset(14, 90) }, Vector2.new(0, 0))
	list:FindFirstChildOfClass("UIGridLayout"):Destroy()
	UiKit.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local rows: { [number]: any } = {}
	for _, field in Fields do
		local id = field.id
		local row = UiKit.button(list, { Name = "Mina" .. id, Size = UDim2.new(1, -8, 0, ROW), LayoutOrder = 100 + id }, field.name, COLORS.blue, zoneIcon(id), function()
			local zones = state and state.zones or 1
			if id > zones then
				rows[id].button.shake()
				callbacks.toast(if Parcelas.ON then Parcelas.lockText(Fields[id].requiredPower) else "Esa mina aún está cerrada")
				return
			end
			window.close()
			go("Mine", id)
		end)
		-- El dibujo de la mina manda en la fila: grande, y el nombre a su derecha.
		local picture = row.frame:FindFirstChild("Icon")
		if picture then
			picture.Size, picture.Position = UDim2.fromOffset(50, 50), UDim2.new(0, 8, 0.5, 0)
		end
		local title = row.frame:FindFirstChildOfClass("TextLabel")
		if title then
			title.Size, title.Position = UDim2.new(1, -112, 1, -14), UDim2.fromOffset(66, 7)
		end
		local lock = Icons.new(row.frame, "lock", { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Visible = false, ZIndex = 3 })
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
		list.CanvasPosition = Vector2.zero
	end

	local function openMines()
		renderMines()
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
