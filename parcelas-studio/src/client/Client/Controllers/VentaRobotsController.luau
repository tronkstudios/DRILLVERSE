local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local HudLayout = require(script.Parent.HudLayout)
local Juice = require(script.Parent.Juice)
local Motion = require(script.Parent.Motion)
local SoundController = require(script.Parent.SoundController)
local UiKit = require(script.Parent.UiKit)
local COLORS = UiKit.COLORS
local player = Players.LocalPlayer
local Controller = {}
------------------------------------------------------------------ «TUS ROBOTS +N»
-- El contador de monedas es del HUD: se busca por su marca de tutorial, sin tocar ese archivo.
local counter
local function coinCounter()
	if counter and counter.Parent then
		return counter
	end
	for _, item in player.PlayerGui:GetDescendants() do
		if item:IsA("GuiObject") and item:GetAttribute("Tutorial") == "coins" then
			counter = item
			return item
		end
	end
	return nil
end

local gui, chip, chipSum, chipTurn = nil, nil, 0, 0
local function onSale(sale)
	local box = type(sale) == "table" and type(sale.paid) == "number" and coinCounter()
	if not box then
		return
	end
	if not gui then
		gui = UiKit.new("ScreenGui", { Name = "VentaRobots", ResetOnSpawn = false, DisplayOrder = 4, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player.PlayerGui)
		chip = UiKit.tag(gui, { AnchorPoint = Vector2.new(0.5, 0), Visible = false }, "", COLORS.green)
	end
	local base = gui.AbsolutePosition
	local target = box.AbsolutePosition + box.AbsoluteSize * Vector2.new(0.12, 0.5) - base
	-- Una sola etiqueta: si sigue a la vista, suma (nada de una por robot).
	chipSum = (if chip.Visible then chipSum else 0) + sale.paid
	chipTurn += 1
	local turn = chipTurn
	chip.Text = "Venta  +" .. NumberFormat(chipSum)
	chip.Position = UDim2.fromOffset(box.AbsolutePosition.X + box.AbsoluteSize.X / 2 - base.X, box.AbsolutePosition.Y + box.AbsoluteSize.Y + 8 - base.Y)
	chip.Visible = true
	if SoundController.hasSample("robotCobra") then SoundController.play("robotCobra") else SoundController.play("click", nil, 1.55, .4) end
	task.delay(2.4, function()
		if chipTurn == turn then
			chip.Visible = false
		end
	end)
	-- Rastro del puesto al contador, solo si el puesto se ve y el jugador no pide menos movimiento.
	local camera = workspace.CurrentCamera
	if Juice.reduced() or not camera or typeof(sale.at) ~= "Vector3" or (camera.CFrame.Position - sale.at).Magnitude > 180 then
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(sale.at + Vector3.new(0, 3, 0))
	if not onScreen then
		return
	end
	local origin = Vector2.new(point.X, point.Y)
	local flight = Motion.flyTime((origin - target).Magnitude)
	for i = 1, if HudLayout.compact() then 3 else 5 do
		task.delay((i - 1) * 0.08, function()
			local coin = Icons.new(gui, "coin", { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(origin.X, origin.Y) })
			local fly = TweenService:Create(coin, TweenInfo.new(flight, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(target.X, target.Y), Size = UDim2.fromOffset(16, 16) })
			fly.Completed:Once(function()
				coin:Destroy()
			end)
			fly:Play()
		end)
	end
end
function Controller.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes:WaitForChild("RobotVenta").OnClientEvent:Connect(onSale)
end
return Controller
