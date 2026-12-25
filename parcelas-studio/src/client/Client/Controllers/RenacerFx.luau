-- Celebración del Renacer en pantalla (encargo de animaciones, 19-12). Las ventanas del Renacer y
-- del Taller son de RenacerController (hilo del renacer); esto solo pone el momento de fiesta
-- cuando el servidor anuncia que TÚ has renacido (remoto Renacido: jugador, veces).
--   * Destello blanco corto, «¡RENACISTE!» que entra con rebote y estrellas que salen en corona.
--   * Dura 1,6 s, no captura toques y no tapa el juego más de lo necesario: se puede seguir.
--   * Con «reducir movimiento»: sin destello ni estrellas; el cartel aparece y se va.
--   * Con «reducir destellos»: todo menos el destello blanco.
-- Los demás jugadores ya reciben un aviso del servidor («¡X ha renacido!»).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(Shared.Icons)
local Motion = require(script.Parent.Motion)
local RockFeel = require(script.Parent.RockFeel)
local SoundController = require(script.Parent.SoundController)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local COLORS = UiKit.COLORS
local HOLD = 1.6
local STARS = 10

local RenacerFx = {}
local gui = nil
local playing = 0

local function build()
	gui = UiKit.new("ScreenGui", { Name = "RenacerFiesta", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, Enabled = false }, player:WaitForChild("PlayerGui"))
end

function RenacerFx.play(times: number?)
	if not gui then
		build()
	end
	playing += 1
	local mine = playing
	gui:ClearAllChildren()
	gui.Enabled = true
	local reduced = Motion.reduced()
	if not reduced and not RockFeel.reducedFlashes() then
		local flash = UiKit.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.35, BorderSizePixel = 0, Active = false }, gui)
		Motion.tween(flash, 0.3, { BackgroundTransparency = 1 })
	end
	local card = UiKit.box(gui, {
		Size = UDim2.fromOffset(360, 116), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Active = false,
	}, COLORS.purple, 22)
	UiKit.scaled(card)
	Icons.new(card, "star", { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(14, 26) })
	UiKit.label(card, { Size = UDim2.new(1, -100, 0, 52), Position = UDim2.fromOffset(88, 14), Text = "¡RENACISTE!", TextColor3 = Color3.fromRGB(255, 222, 90) })
	UiKit.label(card, { Size = UDim2.new(1, -100, 0, 30), Position = UDim2.fromOffset(88, 70), Text = if times then "Renacido x" .. tostring(times) else "", TextColor3 = COLORS.soft }, true)
	Motion.pop(card, 0.35)
	SoundController.play("rebirth")
	if not reduced then
		-- Corona de estrellas que sale del cartel y se apaga.
		local center = Vector2.new(0.5, 0.38)
		for i = 1, STARS do
			local angle = (i / STARS) * math.pi * 2
			local star = Icons.new(gui, "star", { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(center.X, center.Y) })
			if star:IsA("GuiObject") then
				star.Active = false
			end
			local reach = 210 + (i % 3) * 30
			Motion.tween(star, Motion.flyTime(reach) + 0.25, {
				Position = UDim2.new(center.X, math.cos(angle) * reach, center.Y, math.sin(angle) * reach * 0.6),
			}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	end
	task.delay(HOLD, function()
		if playing ~= mine then
			return -- otro renacer más nuevo ya está en pantalla
		end
		Motion.exit(card, function()
			if playing == mine then
				gui:ClearAllChildren()
				gui.Enabled = false
			end
		end)
	end)
end

function RenacerFx.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Renacido", 30)
	if not remote then
		return
	end
	remote.OnClientEvent:Connect(function(who, times)
		if who == player then
			RenacerFx.play(tonumber(times))
		end
	end)
end

return RenacerFx
