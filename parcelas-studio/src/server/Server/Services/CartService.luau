-- Carretillas para ir más rápido. Al cogerla se suelda delante del personaje y corre más; se deja
-- saltando o sacando el taladro, y vuelve sola a su aparcamiento.
-- OJO: en Parcelas NO hay ninguna en el mapa (josemi, 19-12: Botas en vez de carretilla). Sigue
-- lista por si vuelve y se prueba en Studio con la pista del final de este archivo.
--   CartService.stand(padre, cf): monta un aparcamiento (lo usa MapBuilder).
--   personaje: atributo "Riding" y ObjectValue "Cart" mientras la lleva (los usa CartController).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)
local Props = require(script.Parent.MapProps)

local box, dark, light = Models.box, Models.dark, Models.light
local C, RGB = CFrame.new, Color3.fromRGB

local SPEED = 2.6 -- cuántas veces más rápido que andando
local TOP_SPEED = 73 -- y como mucho esto (28 x 2,6, la de siempre): con las Botas al máximo pasaba de 100
local PARKED = 25 -- s que se queda donde la sueltas antes de volver sola a su aparcamiento

local CartService = {}
local riders = {} -- [personaje] = { cart, humanoid, speed (a pie), weld, pointer, connections }

------------------------------------------------------------------ MODELO
-- Origen: el suelo entre las varas, donde va quien la lleva; la rueda queda hacia -Z.
local function buildCart(parent, cf, color)
	local m = Instance.new("Model")
	m.Name = "Carretilla"
	local function b(x, y, z, sx, sy, sz, c, extra)
		return box(m, sx, sy, sz, cf * C(x, y, z), c, extra)
	end
	local frame = b(0, 1.5, -3.6, 2.6, 0.4, 4.6, Props.BEAM, { Name = "Base" })
	m.PrimaryPart = frame
	-- Cuba de chapa: fondo, cuatro paredes y borde claro.
	b(0, 1.95, -3.7, 3.2, 0.5, 4, dark(color, 0.2))
	for _, s in { -1, 1 } do
		b(s * 1.75, 2.7, -3.7, 0.4, 1.5, 4.6, color)
		b(s * 1.8, 3.55, -3.7, 0.65, 0.25, 5.2, light(color, 0.2))
		b(0, 2.7, -3.7 + s * 2.2, 3.1, 1.5, 0.4, dark(color, 0.08))
		b(0, 3.55, -3.7 + s * 2.35, 3, 0.25, 0.5, light(color, 0.2))
		-- Varas con empuñadura, patas y horquilla de la rueda.
		b(s * 1.25, 1.75, -1.2, 0.4, 0.45, 3.6, Props.WOOD[3])
		b(s * 1.25, 2, 0.6, 0.45, 0.5, 1.1, RGB(58, 52, 56))
		b(s * 1.25, 0.75, -2, 0.4, 1.5, 0.45, Props.IRON)
		b(s * 1.25, 0.12, -2, 0.7, 0.24, 1, dark(Props.IRON, 0.2))
		b(s * 0.65, 1.25, -6, 0.3, 0.4, 2, Props.IRON)
	end
	-- Carga de mineral en escalones.
	for i, o in { { -0.8, -4.9, 1.3 }, { 0.7, -4.4, 1.6 }, { -0.5, -3.2, 1.5 }, { 0.8, -2.6, 1.2 } } do
		b(o[1], 2.9 + o[3] / 4, o[2], o[3], o[3], o[3], i % 2 == 0 and RGB(206, 168, 84) or Props.STONE[i % 3 + 1])
	end
	-- Rueda de bloques; "Rueda" es su eje y la hace girar CartController.
	local hub = b(0, 1, -6.8, 0.75, 0.6, 0.6, Props.IRON, { Name = "Rueda" })
	for _, r in { { 2, 1.1 }, { 1.1, 2 }, { 1.6, 1.6 } } do
		b(0, 1, -6.8, r[1] == 1.6 and 0.42 or 0.5, r[1], r[2], r[1] == 1.6 and RGB(62, 58, 60) or RGB(48, 45, 48), { Name = "Llanta" })
	end
	for _, d in m:GetChildren() do
		d.CanCollide = false
	end
	CollectionService:AddTag(m, "Cart")
	m.Parent = parent
	return m
end

function CartService.stand(parent, cf)
	local m = Instance.new("Model")
	m.Name = "Aparcamiento"
	m.Parent = parent
	Props.planks(m, cf * C(0, 0, 4.4), 12.6, 2.2, 0.6, 2)
	for _, s in { -1, 1 } do
		box(m, 0.9, 8.6, 0.9, cf * C(s * 6, 4.3, 4.4), Props.BEAM, { CanCollide = true })
		box(m, 1.4, 0.4, 1.4, cf * C(s * 6, 8.8, 4.4), light(Props.BEAM, 0.15))
		box(m, 1.6, 0.7, 1.6, cf * C(s * 6, 0.35, 4.4), Props.STONE[2])
		buildCart(m, cf * C(s * 2.9, 0.1, 2.6), s < 0 and RGB(176, 92, 62) or RGB(92, 124, 132))
	end
	box(m, 12.8, 0.8, 0.8, cf * C(0, 7.9, 4.4), Props.BEAM)
	Props.hangingSign(m, cf * C(0, 5.6, 4.2), 10, 2.2, "CARRETILLAS")
	return m
end

------------------------------------------------------------------ MONTAR Y BAJAR
-- Al soltarla se queda en el suelo, derecha, donde estaba (y se puede volver a coger); si nadie
-- la coge en PARKED segundos, vuelve sola a su aparcamiento.
local function drop(cart, character)
	local base = cart.PrimaryPart
	base.Anchored = true
	local origin = base.CFrame * cart:GetAttribute("Grip"):Inverse()
	local look = Vector3.new(origin.LookVector.X, 0, origin.LookVector.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.zAxis
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { cart, character }
	-- Altura: la más alta bajo las patas y la rueda, para que no quede metida en un escalón.
	local y
	for _, ahead in { 0, 2, 6.8 } do
		local from = (CFrame.lookAt(origin.Position, origin.Position + look) * C(0, 3, -ahead)).Position
		local hit = workspace:Raycast(from, Vector3.new(0, -12, 0), params)
		if hit and (not y or hit.Position.Y > y) then
			y = hit.Position.Y
		end
	end
	base.Prompt.Enabled = true
	if not y then -- soltada sobre el vacío: a su aparcamiento, no se queda flotando
		cart:PivotTo(cart:GetAttribute("Parking"))
		return
	end
	local at = Vector3.new(origin.X, y, origin.Z)
	cart:PivotTo(CFrame.lookAt(at, at + look) * cart:GetAttribute("Grip"))
	local id = (cart:GetAttribute("Drop") or 0) + 1
	cart:SetAttribute("Drop", id)
	task.delay(PARKED, function()
		if cart.Parent and cart:GetAttribute("Drop") == id and base.Prompt.Enabled then
			cart:PivotTo(cart:GetAttribute("Parking"))
		end
	end)
end

function CartService.leave(character)
	local ride = riders[character]
	if not ride then
		return
	end
	riders[character] = nil
	for _, connection in ride.connections do
		connection:Disconnect()
	end
	character:SetAttribute("Riding", nil)
	if ride.pointer.Parent then
		ride.pointer:Destroy()
	end
	ride.weld:Destroy()
	if ride.cart.Parent then
		drop(ride.cart, character)
	end
	if ride.humanoid.Parent and ride.humanoid.Health > 0 then
		ride.humanoid.WalkSpeed = ride.speed
		-- Con la carretilla se guarda el taladro: al bajar vuelve a la mano.
		local player = Players:GetPlayerFromCharacter(character)
		local held = character:FindFirstChildOfClass("Tool")
		local tool = player and not held and player.Backpack:FindFirstChildOfClass("Tool")
		if tool then
			ride.humanoid:EquipTool(tool)
		end
	end
end

local function mount(player, cart)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local prompt = cart.PrimaryPart.Prompt
	if not root or not humanoid or humanoid.Health <= 0 or root.Anchored or riders[character] or not prompt.Enabled then
		return
	end
	prompt.Enabled = false
	humanoid:UnequipTools()
	local ground = humanoid.HipHeight + root.Size.Y / 2
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		ground = 3
	end
	local ride = { cart = cart, humanoid = humanoid, speed = humanoid.WalkSpeed, connections = {} }
	cart:SetAttribute("Drop", nil)
	-- Weld (no WeldConstraint): CartController le cambia C0 para que la rueda pise el suelo en las cuestas.
	cart:SetAttribute("Ground", ground)
	local weld = Instance.new("Weld")
	weld.Name = "Agarre"
	weld.C0 = C(0, -ground, -0.9) * cart:GetAttribute("Grip")
	weld.Part0, weld.Part1 = root, cart.PrimaryPart
	cart:PivotTo(root.CFrame * weld.C0)
	weld.Parent = cart.PrimaryPart
	cart.PrimaryPart.Anchored = false
	ride.weld = weld
	local pointer = Instance.new("ObjectValue")
	pointer.Name = "Cart"
	pointer.Value = cart
	pointer.Parent = character
	ride.pointer = pointer
	riders[character] = ride
	character:SetAttribute("Riding", true)
	local function pushing()
		return math.max(math.min(ride.speed * SPEED, TOP_SPEED), ride.speed)
	end
	humanoid.WalkSpeed = pushing()
	-- Si otra cosa cambia la velocidad a pie mientras la lleva (comprar Botas), se apunta: antes, al
	-- bajarse, se perdía la mejora.
	table.insert(ride.connections, humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if riders[character] == ride and math.abs(humanoid.WalkSpeed - pushing()) > 0.01 then
			ride.speed = humanoid.WalkSpeed
			humanoid.WalkSpeed = pushing()
		end
	end))
	table.insert(ride.connections, humanoid.Died:Connect(function()
		CartService.leave(character)
	end))
	-- Si te dan, sueltas la carretilla: en combate se va a pie.
	local health = humanoid.Health
	table.insert(ride.connections, humanoid.HealthChanged:Connect(function(now)
		if now < health - 0.5 then
			task.defer(CartService.leave, character)
		end
		health = now
	end))
	table.insert(ride.connections, character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			task.defer(CartService.leave, character)
		end
	end))
	table.insert(ride.connections, character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			CartService.leave(character)
		end
	end))
end

-- Deja la carretilla del mapa lista para moverse: soldada, sin peso y con su botón.
local function prepare(cart)
	local base, hub = cart.PrimaryPart, cart:FindFirstChild("Rueda")
	cart:SetAttribute("Parking", cart:GetPivot())
	-- De donde se agarra (origen del modelo) a su pieza principal.
	cart:SetAttribute("Grip", C(0, 1.5, -3.6))
	for _, part in cart:GetChildren() do
		if part ~= base then
			local weld
			if part == hub then
				weld = Instance.new("Weld")
				weld.C0 = base.CFrame:ToObjectSpace(hub.CFrame)
			else
				weld = Instance.new("WeldConstraint")
			end
			weld.Name = part == hub and "Eje" or "Union"
			weld.Part0, weld.Part1 = part.Name == "Llanta" and hub or base, part
			weld.Parent = part
			part.Anchored = false
			part.Massless = true
			part.CanTouch = false
		end
	end
	base.Massless = true
	base.CanTouch = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Prompt"
	prompt.ActionText = "Coger"
	prompt.ObjectText = "Carretilla"
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	prompt.Triggered:Connect(function(player)
		mount(player, cart)
	end)
end

------------------------------------------------------------------ PISTA DE PRUEBA (solo Studio)
-- Con el juego en marcha, en la vista del SERVIDOR: workspace:SetAttribute("PistaCarretilla", true)
-- Monta en el cielo, lejos del mapa, un aparcamiento con recta, cuestas de 12° y 25°, curvas,
-- escalón y un hueco para caer, y lleva allí a los jugadores. false la quita. No toca el mapa.
local TRACK_AT = Vector3.new(0, 900, 0)
local TRACK = { { 70, 0 }, { 40, 12 }, { 24, 0 }, { 40, -12 }, { 30, 0 }, { 26, 25 }, { 24, 0 }, { 26, -25 }, { 40, 0 } } -- { largo, cuesta }

local function buildTrack()
	local model = Instance.new("Model")
	model.Name = "PistaCarretilla"
	local solid = { CanCollide = true }
	local cursor = C(TRACK_AT)
	box(model, 44, 1, 44, cursor * C(0, -0.5, 22), Props.STONE[1], solid)
	for i, piece in TRACK do
		local slope = cursor * CFrame.Angles(math.rad(piece[2]), 0, 0)
		box(model, 24, 1, piece[1], slope * C(0, -0.5, -piece[1] / 2), Props.STONE[i % 3 + 1], solid)
		cursor = C((slope * C(0, 0, -piece[1])).Position)
	end
	-- Plaza de curvas con postes para el eslalon, un escalón de 1 stud y el borde para caer.
	box(model, 90, 1, 90, cursor * C(0, -0.5, -45), Props.STONE[2], solid)
	for i = 0, 4 do
		box(model, 1.5, 6, 1.5, cursor * C(if i % 2 == 0 then -8 else 8, 3, -14 - i * 15), Props.BEAM, solid)
	end
	box(model, 20, 1, 20, cursor * C(30, 0.5, -30), Props.STONE[3], solid)
	model.Parent = workspace
	for _, cart in CartService.stand(model, C(TRACK_AT + Vector3.new(14, 0, 24))):GetChildren() do
		if CollectionService:HasTag(cart, "Cart") then
			prepare(cart)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			player.Character:PivotTo(C(TRACK_AT + Vector3.new(0, 5, 10)))
		end
	end
	return model
end

local function watchTrack()
	local track
	local function refresh()
		local wanted = workspace:GetAttribute("PistaCarretilla") == true
		if wanted and not track then
			track = buildTrack()
		elseif not wanted and track then
			for character, ride in table.clone(riders) do
				if ride.cart:IsDescendantOf(track) then
					CartService.leave(character)
				end
			end
			track:Destroy()
			track = nil
		end
	end
	workspace:GetAttributeChangedSignal("PistaCarretilla"):Connect(refresh)
	refresh()
end

function CartService.start()
	for _, cart in CollectionService:GetTagged("Cart") do
		if cart:IsDescendantOf(workspace) then
			prepare(cart)
		end
	end
	if RunService:IsStudio() then
		watchTrack()
	end
end

return CartService
