-- Vagonetas en pantalla: panel de destinos y viaje. Cada cliente calcula dónde va cada
-- vagoneta con la hora del servidor, así que se ven suaves aunque haya retraso.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Rails = require(ReplicatedStorage:WaitForChild("Shared").Config.Rails)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local RGB = Color3.fromRGB
local player = Players.LocalPlayer
local SEAT = CFrame.new(0, 4.7, 1.3)
local RATTLE = "rbxasset://sounds/action_footsteps_plastic.mp3"

local RailsController = {}
local trips = {} -- [carpeta] = { ride, start, rider, cart, wheels, spin, sound }
local fov

------------------------------------------------------------------ PANEL
local panel, rows, title
local function close()
	panel.Visible = false
	GuiService.SelectedObject = nil
end

local function show(from, zones)
	if player:GetAttribute("OpenPanel") then
		player:SetAttribute("OpenPanel", nil)
	end
	title.Text = "Estación: " .. Rails.stations[from].name
	local first
	for i, station in ipairs(Rails.stations) do
		local row = rows[i]
		local here, locked = station.id == from, zones < station.zone
		row.button.BackgroundColor3 = here and Ui.COLORS.row or locked and Ui.COLORS.grey or RGB(150, 98, 62)
		row.button.Active = not here and not locked
		row.button.Selectable = row.button.Active
		row.name.Text = station.name
		row.note.Text = here and "Estás aquí" or locked and "Zona " .. station.zone or math.ceil(Rails.ride(from, station.id).time) .. " s"
		first = first or (row.button.Active and row.button)
	end
	panel.Visible = true
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = first
	end
end

local function buildPanel()
	local gui = Ui.make("ScreenGui", nil, { Name = "Vagonetas", ResetOnSpawn = false, DisplayOrder = 7, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	-- Pegado a la derecha (no en medio de la pantalla); se cierra con la X o tocando fuera.
	panel = Ui.frame(gui, { Size = UDim2.fromOffset(360, 74 + #Rails.stations * 50), Position = UDim2.new(1, -18, 0.52, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = RGB(74, 54, 42), Visible = false, Active = true })
	Ui.scaled(panel)
	title = Ui.text(panel, { Size = UDim2.new(1, -70, 0, 32), Position = UDim2.fromOffset(16, 12) })
	local x = Ui.button(panel, { Size = UDim2.fromOffset(50, 50), Position = UDim2.new(1, -56, 0, 6), BackgroundColor3 = Ui.COLORS.red, ZIndex = 4 }, nil, close)
	x.Name = "Cerrar"
	UiKit.dock(panel, close)
	panel.Position = UDim2.new(1, -18, 0.52, 0)
	x:FindFirstChildOfClass("TextLabel").Text = "X"
	rows = {}
	for i, station in ipairs(Rails.stations) do
		local button, name = Ui.button(panel, { Size = UDim2.new(1, -32, 0, 42), Position = UDim2.fromOffset(16, 8 + i * 50), AutoButtonColor = true }, nil, function()
			if rows[i].button.Active then
				close()
				ReplicatedStorage.Remotes.RideRails:InvokeServer(station.id)
			end
		end)
		name.Size, name.Position = UDim2.new(1, -116, 1, -16), UDim2.fromOffset(12, 8)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local note = Ui.text(button, { Size = UDim2.new(0, 88, 1, -20), Position = UDim2.new(1, -98, 0, 10), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = RGB(255, 226, 150) })
		rows[i] = { button = button, name = name, note = note }
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	player:GetAttributeChangedSignal("OpenPanel"):Connect(function()
		if player:GetAttribute("OpenPanel") then
			close()
		end
	end)
end

------------------------------------------------------------------ VIAJE
local function add(folder)
	local from, to = folder:GetAttribute("From"), folder:GetAttribute("To")
	local cart = ReplicatedStorage:WaitForChild("VagonetaDeViaje"):Clone()
	local wheels = {}
	for _, part in cart:GetChildren() do
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		if part.Name == "Rueda" then
			wheels[part] = cart.PrimaryPart.CFrame:ToObjectSpace(part.CFrame)
		end
	end
	local sound = Instance.new("Sound")
	sound.SoundId = RATTLE
	sound.Looped = true
	sound.Volume = 0.5
	sound.RollOffMaxDistance = 90
	sound.Parent = cart.PrimaryPart
	cart.Parent = workspace
	sound:Play()
	trips[folder] = { ride = Rails.ride(from, to), start = folder:GetAttribute("Start"), rider = folder:GetAttribute("Rider"), cart = cart, wheels = wheels, spin = 0, sound = sound }
end

local function remove(folder)
	local trip = trips[folder]
	if trip then
		trips[folder] = nil
		trip.cart:Destroy()
		if trip.rider == player.UserId and fov then
			workspace.CurrentCamera.FieldOfView = fov
			fov = nil
		end
	end
end

local function update(dt)
	local now = workspace:GetServerTimeNow()
	for _, trip in trips do
		local pose, speed = Rails.pose(trip.ride, now - trip.start)
		local rush = speed / Rails.SPEED
		local t = os.clock()
		-- Traqueteo: salta un poco en cada junta y se balancea con la velocidad.
		pose *= CFrame.new(0, math.abs(math.sin(t * 17)) * 0.1 * rush, 0) * CFrame.Angles(math.sin(t * 13) * 0.008 * rush, 0, math.sin(t * 8) * 0.022 * rush)
		trip.cart:PivotTo(pose * CFrame.new(0, 1.5, 0))
		trip.spin = (trip.spin - speed * dt / 0.75) % (math.pi * 2)
		for wheel, offset in trip.wheels do
			local axle = CFrame.new(offset.Position)
			wheel.CFrame = trip.cart.PrimaryPart.CFrame * axle * CFrame.Angles(trip.spin, 0, 0) * axle:ToObjectSpace(offset)
		end
		trip.sound.PlaybackSpeed = 0.6 + rush * 1.6
		trip.sound.Volume = 0.15 + rush * 0.5
		local rider = Players:GetPlayerByUserId(trip.rider)
		local root = rider and rider.Character and rider.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.CFrame = pose * SEAT
		end
		if rider == player then
			fov = fov or workspace.CurrentCamera.FieldOfView
			workspace.CurrentCamera.FieldOfView = fov + rush * 16
		end
	end
end

function RailsController.start()
	buildPanel()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes:WaitForChild("OpenRails").OnClientEvent:Connect(show)
	local folder = workspace:WaitForChild("Viajes")
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(remove)
	for _, child in folder:GetChildren() do
		add(child)
	end
	RunService:BindToRenderStep("Vagonetas", Enum.RenderPriority.Camera.Value - 1, update)
end

return RailsController
