-- Lo que pasa DESPUÉS de comprar un taladro, para que el salto se note en las manos:
--   1. Al cerrarse la tienda, la broca nueva encaja y su núcleo se enciende (DrillAnimator.install).
--   2. De vuelta en las rocas, una igual a la que enseñó el taller se marca con
--      «Antes 30 golpes · ahora 10». Es solo una pista: vale cualquier roca que piques.
--   3. Al romperla cuenta los golpes de verdad: «¡10 golpes!  Antes 30».
-- No mueve al jugador ni la cámara y se corta en cuanto taladras. Los golpes de antes y de ahora
-- salen de la potencia real de cada momento y de la vida de esa roca (Shared/Salto).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Salto = require(ReplicatedStorage:WaitForChild("Shared").Salto)
local DrillAnimator = require(script.Parent.DrillAnimator)
local HudLayout = require(script.Parent.HudLayout)
local Motion = require(script.Parent.Motion)

local player = Players.LocalPlayer
local RGB = Color3.fromRGB

local SEE = 80 -- studs a los que se marca la roca
local WAIT = 180 -- s que dura la pista desde la compra
local RESULT = 2.6 -- s del cartel con el resultado
local SEARCH = 0.5

local SaltoController = {}

local before = nil -- { drill, power, leap } del último estado
local trial = nil -- { drill, from, to, rock, field, fitted, till }
local mark = nil -- { gui, title, line, glow, rock }

local function build()
	local gui = Instance.new("BillboardGui")
	gui.Name = "SaltoCartel"
	gui.Size = UDim2.fromOffset(210, 54)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 7.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = SEE + 20
	gui.ResetOnSpawn = false
	local function line(y: number, height: number, color: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = color
		label.Size = UDim2.new(1, 0, 0, height)
		label.Position = UDim2.fromOffset(0, y)
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2.5
		stroke.Color = RGB(10, 16, 28)
		stroke.Parent = label
		return label
	end
	local title = line(0, 28, RGB(120, 240, 130))
	local detail = line(29, 21, RGB(255, 255, 255))
	local glow = Instance.new("Highlight")
	glow.Name = "SaltoRoca"
	glow.FillTransparency = 1
	glow.OutlineColor = RGB(120, 240, 130)
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	gui.Parent = player:WaitForChild("PlayerGui")
	glow.Parent = gui
	mark = { gui = gui, title = title, line = detail, glow = glow, rock = nil }
	return mark
end

local function hide()
	if mark then
		mark.gui.Enabled = false
		mark.glow.Enabled = false
		mark.rock = nil
	end
end

local function hitsOn(rock: Instance): (number, number)
	local hp = rock:GetAttribute("MaxHP") or 1
	return Salto.hits(hp, (trial :: any).from), Salto.hits(hp, (trial :: any).to)
end

local function point(rock: BasePart)
	local m = mark or build()
	if m.rock == rock then
		return
	end
	local old, new = hitsOn(rock)
	m.rock = rock
	m.gui.Adornee = rock
	m.title.Text = "¡Pruébalo aquí!"
	m.line.Text = string.format("Antes %d golpes · ahora %d", old, new)
	m.gui.Enabled = true
	m.glow.Adornee = rock
	m.glow.Enabled = true
end

local function whole(rock: Instance): boolean
	return rock:IsA("BasePart") and rock:IsDescendantOf(workspace) and not rock:GetAttribute("Lucky") and not rock:GetAttribute("OwnerId")
		and (rock:GetAttribute("HP") or 0) >= (rock:GetAttribute("MaxHP") or 1)
end

-- La más cercana igual a la del taller; si no hay, la de más golpes que tengas a mano.
local function search(): BasePart?
	local t = trial :: any
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local same, near, other, most = nil, SEE, nil, 2
	for _, rock in CollectionService:GetTagged("Rock") do
		if whole(rock) and (rock:GetAttribute("FieldId") or 99) <= t.zones then
			local distance = ((rock :: BasePart).Position - root.Position).Magnitude
			if distance < SEE then
				if rock:GetAttribute("RockId") == t.rock and distance < near then
					same, near = rock, distance
				end
				local old, new = hitsOn(rock)
				if old > most and new < old then
					other, most = rock, old
				end
			end
		end
	end
	return same or other
end

local function finish(position: Vector3, old: number, count: number)
	trial = nil
	local m = mark or build()
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain
	m.rock = nil
	m.glow.Enabled = false
	m.gui.Adornee = anchor
	m.title.Text = if count == 1 then "¡1 golpe!" else string.format("¡%d golpes!", count)
	m.line.Text = string.format("Antes eran %d", old)
	m.gui.Enabled = true
	if not Motion.reduced() then
		m.gui.Size = UDim2.fromOffset(150, 38)
		Motion.tween(m.gui, 0.25, { Size = UDim2.fromOffset(210, 54) }, Enum.EasingStyle.Back)
	end
	task.delay(RESULT, function()
		if m.gui.Adornee == anchor then
			hide()
		end
		anchor:Destroy()
	end)
end

-- Cuenta los golpes que tú das a la roca que picas, por los descensos de su vida.
local watched = nil -- { rock, count, old, position, links }
local function unwatch()
	if watched then
		for _, link in watched.links do
			link:Disconnect()
		end
		watched = nil
	end
end

local function watch(rock: BasePart)
	unwatch()
	if rock:GetAttribute("Lucky") then
		return
	end
	local hp = rock:GetAttribute("HP") or 0
	-- El primer golpe puede haber llegado ya: se cuenta por la vida que falta. Si falta más, la
	-- empezaste con otro taladro o la pica otro jugador, y no sirve para comparar.
	local given = ((rock:GetAttribute("MaxHP") or 1) - hp) / (trial :: any).to
	local clean = given <= 2.01
	local w = { rock = rock, count = math.floor(given + 0.5), old = hitsOn(rock), position = rock.Position, links = {}, last = hp, clean = clean }
	watched = w
	local function done()
		if watched ~= w then
			return
		end
		unwatch()
		if trial and w.clean and w.old >= 3 and w.count >= 1 and w.count < w.old then
			finish(w.position, w.old, w.count)
		end
	end
	table.insert(w.links, rock:GetAttributeChangedSignal("HP"):Connect(function()
		local value = rock:GetAttribute("HP") or 0
		if value < w.last then
			w.count += 1
		end
		w.last = value
		if value <= 1e-3 then
			done()
		end
	end))
	table.insert(w.links, rock.AncestryChanged:Connect(function()
		if not rock:IsDescendantOf(workspace) then
			if w.last > 1e-3 then
				w.count += 1 -- el último golpe la quita antes de que llegue su vida a cero
			end
			done()
		end
	end))
end

local running = false
local function run()
	if running then
		return
	end
	running = true
	task.spawn(function()
		local nextSearch = 0
		while trial do
			local t = trial
			local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
			local ready = tool and tool:GetAttribute("DrillId") == t.drill
			if ready and not t.fitted and not HudLayout.windowOpen() then
				t.fitted = true
				DrillAnimator.install()
			end
			if t.fitted then
				local work = DrillAnimator.working()
				if work and (not watched or watched.rock ~= work) then
					watch(work)
				end
				-- Con la guía de Bujía en marcha, ella ya señala la roca: aquí solo se cuentan los golpes.
				if os.clock() > nextSearch then
					nextSearch = os.clock() + SEARCH
					local marked = mark and mark.rock
					if player:GetAttribute("GuiaNino") == true or HudLayout.windowOpen() then
						hide()
					elseif not (marked and marked:IsDescendantOf(workspace) and (marked == work or whole(marked))) then
						local rock = work or search()
						if rock then
							point(rock)
						else
							hide()
						end
					end
				end
				if os.clock() > t.till then
					trial = nil
					hide()
				end
			end
			task.wait(0.05)
		end
		unwatch()
		running = false
	end)
end

-- Con cada estado que llega del servidor.
function SaltoController.render(state)
	DrillAnimator.setPower(state.power)
	local old = before
	if old and state.drill == old.drill + 1 and state.power > old.power then
		hide()
		unwatch()
		trial = {
			drill = state.drill, from = old.power, to = state.power, zones = state.zones,
			rock = old.leap and old.leap.rock, fitted = false, till = os.clock() + WAIT,
		}
		run()
	elseif trial and state.drill == trial.drill then
		trial.to, trial.zones = state.power, state.zones -- mejoras o zona nueva mientras lo pruebas
	end
	before = { drill = state.drill, power = state.power, leap = state.leap }
end

return SaltoController
