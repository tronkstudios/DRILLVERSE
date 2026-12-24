-- Ajustes de sonido: botón de nota en la barra superior y panel con música, efectos y silenciar.
-- Botones de - y + en vez de deslizador: sirven igual con ratón, dedo y mando. Se guardan solos.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)

local RGB = Color3.fromRGB
local PANEL, INK, CYAN, OFF = RGB(23, 35, 51), RGB(10, 16, 26), RGB(52, 217, 255), RGB(60, 74, 94)
local BLUE, RED, GREEN, WHITE = RGB(60, 140, 240), RGB(225, 65, 70), RGB(60, 185, 85), Color3.new(1, 1, 1)
local STEPS = 10

local AudioSettings = {}
local state = { music = 0.7, sfx = 0.9, muted = false }
local rows = {}
local icon, muteLabel, muteButton, panel
local soundIcon, muteIcon -- dibujos «sound» y «soundOff» de Icons (sin Ui.icon, el texto de antes)
local saveId, touched, dirty = 0, false, false
local remembered = { music = 0.7, sfx = 0.9 } -- volumen al que vuelve un botón de sí/no del menú principal
local changed = Instance.new("BindableEvent")
AudioSettings.Changed = changed.Event -- avisa al menú principal para que pinte sus botones

local function apply()
	SoundController.setVolume("music", state.music)
	SoundController.setVolume("sfx", state.sfx)
	SoundController.setVolume("master", if state.muted then 0 else 1)
	changed:Fire()
	for key, row in rows do
		local filled = math.floor(state[key] * STEPS + 0.5)
		for i, cell in row.cells do
			cell.BackgroundColor3 = if i <= filled then CYAN else OFF
		end
		row.value.Text = filled * 10 .. " %"
	end
	if soundIcon and muteIcon then
		soundIcon.Visible = not state.muted
		muteIcon.Visible = state.muted
	elseif icon then
		icon.Text = if state.muted then "X" else "♪"
		icon.TextColor3 = if state.muted then RED else WHITE
	end
	if not muteLabel then
		return -- aún sin panel (el menú principal puede cambiar el sonido antes de start)
	end
	muteLabel.Text = if state.muted then "Activar sonido" else "Silenciar todo"
	muteButton.BackgroundColor3 = if state.muted then GREEN else RED
end

-- Guarda tras un respiro (así un -/+ repetido manda una sola vez) o enseguida con now = true
-- (al cerrar el panel), para no perder el último cambio si el jugador sale pronto.
local function save(now: boolean?)
	touched, dirty = true, true
	saveId += 1
	local id = saveId
	task.delay(if now then 0 else 0.8, function()
		-- Un cierre rápido puede coincidir con el límite de 300 ms del servidor.
		-- Solo se confirma la última edición y nunca se reenvía una anterior.
		for attempt = 1, 3 do
			if id ~= saveId then
				return
			end
			local remote = ReplicatedStorage:FindFirstChild("AudioAjustes")
			if remote then
				local ok, saved = pcall(remote.InvokeServer, remote, "save", {
					music = state.music, sfx = state.sfx, muted = state.muted,
				})
				if id ~= saveId then
					return
				end
				if ok and saved == true then
					dirty = false
					return
				end
			end
			if attempt < 3 then
				task.wait(0.4 * attempt)
			end
		end
	end)
end

-- Sonido de muestra al cambiar cada volumen: así se oye el nivel que queda (la música no tiene muestra).
local SAMPLE = { music = "click", sfx = "hit_stone" }

local function change(key: string, delta: number)
	state[key] = math.clamp(math.floor(state[key] * STEPS + 0.5) + delta, 0, STEPS) / STEPS
	state.muted = false
	apply()
	save()
	SoundController.play(SAMPLE[key] or "click")
end

local function setOpen(open: boolean)
	if panel.Visible == open then
		return
	end
	panel.Visible = open
	if not open and dirty then
		save(true)
	end
end

-- Para el menú principal: ¿se oye la música / los efectos?
function AudioSettings.isOn(key: string): boolean
	return not state.muted and (state[key] or 0) > 0
end

-- Botón de sí/no del menú principal (key = "music" o "sfx"). Apagar deja ese volumen a 0 y
-- recuerda el de antes; encender lo devuelve y quita «silenciar todo». Se guarda como el panel.
function AudioSettings.toggle(key: string)
	if state[key] == nil then
		return
	end
	if AudioSettings.isOn(key) then
		remembered[key] = state[key]
		state[key] = 0
	else
		state[key] = if state[key] > 0 then state[key] else remembered[key]
		state.muted = false
	end
	apply()
	save()
	SoundController.play("click")
end

function AudioSettings.start()
	local gui = Ui.make("ScreenGui", nil, {
		Name = "DrillverseAudio", ResetOnSpawn = false, DisplayOrder = 15, ClipToDeviceSafeArea = false,
		ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local button = Ui.make("TextButton", gui, {
		Name = "Sonido", Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
		BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, Text = "", BorderSizePixel = 0,
	})
	Ui.make("UICorner", button, { CornerRadius = UDim.new(1, 0) })
	if Ui.icon then
		-- Altavoz con ondas (sonido) o tachado (silencio), del pack de iconos del juego.
		local area = { Size = UDim2.fromScale(0.76, 0.76), Position = UDim2.fromScale(0.12, 0.12) }
		soundIcon = Ui.icon(button, "sound", area)
		muteIcon = Ui.icon(button, "soundOff", area)
		muteIcon.Visible = false
	else
		icon = Ui.make("TextLabel", button, {
			Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne, TextScaled = true, Text = "♪", TextColor3 = WHITE,
		})
	end

	-- El panel va centrado y en su propia capa: a la izquierda lo taparía el chat de Roblox.
	local layer = Ui.make("ScreenGui", nil, { Name = "DrillverseAudioPanel", ResetOnSpawn = false, DisplayOrder = 16, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	panel = Ui.make("Frame", layer, {
		Name = "Panel", Size = UDim2.fromOffset(300, 200), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = PANEL, BorderSizePixel = 0, Visible = false, Active = true,
	})
	Ui.make("UICorner", panel, { CornerRadius = UDim.new(0, 12) })
	Ui.make("UIStroke", panel, { Thickness = 3, Color = INK })
	Ui.scaled(panel)
	require(script.Parent.Controles).window(panel,function() setOpen(false) end)
	for i, def in { { "music", "Música" }, { "sfx", "Efectos" } } do
		local key, y = def[1], 8 + (i - 1) * 66
		Ui.text(panel, { Size = UDim2.fromOffset(160, 20), Position = UDim2.fromOffset(14, y), Text = def[2] })
		local row = { cells = {} }
		row.value = Ui.text(panel, { Size = UDim2.fromOffset(80, 20), Position = UDim2.new(1, -94, 0, y), TextXAlignment = Enum.TextXAlignment.Right })
		local _, less = Ui.button(panel, { Name = key .. "Menos", Size = UDim2.fromOffset(44, 36), Position = UDim2.fromOffset(12, y + 24), BackgroundColor3 = BLUE }, nil, function()
			change(key, -1)
		end)
		less.Text = "-"
		local _, more = Ui.button(panel, { Name = key .. "Mas", Size = UDim2.fromOffset(44, 36), Position = UDim2.new(1, -56, 0, y + 24), BackgroundColor3 = BLUE }, nil, function()
			change(key, 1)
		end)
		more.Text = "+"
		for c = 1, STEPS do
			row.cells[c] = Ui.make("Frame", panel, { Size = UDim2.fromOffset(13, 22), Position = UDim2.fromOffset(64 + (c - 1) * 17.5, y + 31), BorderSizePixel = 0 })
			Ui.make("UICorner", row.cells[c], { CornerRadius = UDim.new(0, 4) })
		end
		rows[key] = row
	end
	muteButton, muteLabel = Ui.button(panel, { Name = "Silenciar", Size = UDim2.new(1, -116, 0, 44), Position = UDim2.new(0, 12, 1, -54), BackgroundColor3 = RED }, nil, function()
		state.muted = not state.muted
		apply()
		save()
		SoundController.play("click")
	end)
	local _,done=Ui.button(panel,{Name="Hecho",Position=UDim2.new(1,-94,1,-54),Size=UDim2.fromOffset(82,44),BackgroundColor3=BLUE},nil,function() setOpen(false) end)
	done.Text="Listo"
	button.Activated:Connect(function()
		setOpen(not panel.Visible)
		SoundController.play("click")
	end)
	apply()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	layer.Parent = gui.Parent

	-- Lo guardado llega del servidor; si el jugador ya ha tocado algo, manda lo suyo.
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("AudioAjustes", 30)
		local ok, saved = pcall(function()
			return remote and remote:InvokeServer("load")
		end)
		if ok and type(saved) == "table" and not touched then
			state = {
				music = math.clamp(tonumber(saved.music) or state.music, 0, 1),
				sfx = math.clamp(tonumber(saved.sfx) or state.sfx, 0, 1),
				muted = saved.muted == true,
			}
			apply()
		end
	end)
end

return AudioSettings
