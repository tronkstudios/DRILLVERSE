-- «No se explica bien cómo luchar» (josemi, 25-12). Cuando un golpe va hacia TI, sale sobre tu cabeza qué
-- hacer: escudo rojo «¡GUARDIA!» o flecha naranja «¡ESQUIVA!», con su tecla, y un aro que se cierra: cuando
-- toca el dibujo, llega el golpe. Solo uno a la vez: el más urgente. Los textos, en Config/Ayuda.AVISO.
--   AvisoAtaque.start()
--   AvisoAtaque.mira(root, cubierto, directo?) -> amenaza?   en cada repaso del combate (CombatController)
--      directo = { hit, unblockable, tecla } o false: la sala de práctica ya sabe cuándo llega y no hace falta buscar
--   AvisoAtaque.zona(centro, radio, segundos)      onda que llega después (pisotón doble)
--   AvisoAtaque.stop()                             quita el letrero y deja de trabajar
--   AvisoAtaque.bien()                             lo has parado o esquivado: tras unas cuantas, letrero breve
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ayuda = require(Shared.Config.Ayuda)
local Combat = require(Shared.Config.Combat)
local Icons = require(Shared.Icons)
local BujiaDialogue = require(script.Parent.Parent.Controllers.BujiaDialogue)
local HudLayout = require(script.Parent.Parent.Controllers.HudLayout)

local player = Players.LocalPlayer
local AvisoAtaque = {}

local RED, ORANGE, GREEN = Color3.fromRGB(255, 72, 72), Color3.fromRGB(255, 158, 40), Color3.fromRGB(86, 214, 120)
local INK, WHITE = Color3.fromRGB(12, 21, 49), Color3.new(1, 1, 1)
local MEDAL = 60 -- px del dibujo; el aro empieza a 2,1 veces y se cierra hasta él
local LEARNED = 8 -- golpes bien parados o esquivados hasta que el letrero se queda en lo justo
local SLACK = 3 -- studs de margen: mejor avisar de más que de menos

-- Por si Config/Ayuda se queda sin estos textos mientras el combate está en pausa.
local AVISO = Ayuda.AVISO or {
	guardia = { titulo = "¡GUARDIA!", icono = "guard", texto = {} },
	esquiva = { titulo = "¡ESQUIVA!", icono = "dodge", texto = {} },
	aguanta = { titulo = "¡AGUANTA!", icono = "guard", texto = {} },
	suelta = { titulo = "¡ESQUIVA!", icono = "dodge", texto = {} },
}

local seen = setmetatable({}, { __mode = "k" }) -- [modelo] = { at, windup, name }
local zones = {}
local good = 0
local sign = nil
local current = nil -- { hit, from, kind }

------------------------------------------------------------------ QUÉ VA HACIA TI
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
-- ¿Estás dentro del carril que sale del enemigo hacia donde mira?
local function ahead(pivot: CFrame, delta: Vector3, half: number, length: number): boolean
	local look = flat(pivot.LookVector)
	if look.Magnitude < 0.01 then
		return false
	end
	look = look.Unit
	local along = delta:Dot(look)
	return along > -2 and along <= length and (delta - look * along).Magnitude <= half
end

-- Cuándo llega el golpe de un enemigo (os.clock) si va hacia ti, con las cuentas del servidor
-- (CombatService.updateEnemy); nil si no te toca.
function AvisoAtaque.llegada(def, name: string, at: number, windup: number, size: number, pivot: CFrame, me: Vector3): number?
	local delta = flat(me - pivot.Position)
	local d = delta.Magnitude
	local ready = at + windup
	if def.radius then -- pisotones, giro, mecha y salida del suelo: el círculo
		return if d <= def.radius + size / 2 + SLACK then ready + def.strike * (if name == "Burrow" then 0.3 else 0.5) else nil
	elseif def.distance then -- embestida
		return if ahead(pivot, delta, def.width / 2 + size / 2 + SLACK, def.distance + size) then ready + math.min(def.strike, d / def.distance * def.strike) else nil
	elseif def.speed then -- disparos
		local half = SLACK + (if def.spread then math.tan(math.rad(def.spread * (def.count or 1) / 2)) * d else 1)
		return if ahead(pivot, delta, half, def.range + size) then ready + def.strike * 0.3 + d / def.speed else nil
	end
	return if d <= def.range + size / 2 + SLACK then ready + def.strike * 0.5 else nil
end

local function scan(me: Vector3, now: number)
	local best, bestDef = nil, nil
	local folder = workspace:FindFirstChild("CombatEnemies")
	for _, model in if folder then folder:GetChildren() else {} do
		local state = model:GetAttribute("State")
		local entry = seen[model]
		if state == "Windup" then
			if not entry or entry.done then
				entry = { at = now, windup = model:GetAttribute("WindupTime") or 0.7, name = model:GetAttribute("Attack") or "Thrust" }
				seen[model] = entry
			end
		elseif entry and (state ~= "Strike" or not model.Parent) then
			-- Un disparo sigue volando cuando el enemigo ya descansa.
			entry.done = true
			if state ~= "Recover" or not entry.flying then
				seen[model] = nil
				entry = nil
			end
		end
		local def = entry and Combat.Attacks[entry.name]
		if def and model:IsA("Model") then
			entry.flying = def.speed ~= nil
			local hit = if entry.done then entry.hit else AvisoAtaque.llegada(def, entry.name, entry.at, entry.windup, model:GetAttribute("Size") or 5, model:GetPivot(), me)
			entry.hit = hit
			if hit and hit > now - 0.05 and (not best or hit < best) then
				best, bestDef = hit, def
			elseif entry.done and (not hit or hit <= now) then
				seen[model] = nil
			end
		end
	end
	for i = #zones, 1, -1 do
		local zone = zones[i]
		if now > zone.hit then
			table.remove(zones, i)
		elseif flat(me - zone.center).Magnitude <= zone.radius + 1 and (not best or zone.hit < best) then
			best, bestDef = zone.hit, zone
		end
	end
	return best, bestDef
end

------------------------------------------------------------------ LETRERO
local function make(class: string, parent: Instance?, props): any
	local object = Instance.new(class)
	for key, value in props do
		(object :: any)[key] = value
	end
	object.Parent = parent
	return object
end
local function round(parent: Instance, radius: UDim)
	make("UICorner", parent, { CornerRadius = radius })
end

local function build()
	local gui = make("BillboardGui", nil, {
		Name = "AvisoAtaque", ResetOnSpawn = false, AlwaysOnTop = true, LightInfluence = 0, Enabled = false, Active = false,
		Size = UDim2.fromOffset(330, 130),
	})
	local body = make("Frame", gui, { Name = "Cuerpo", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(250, 76) })
	local scale = make("UIScale", body, {})
	local plate = make("Frame", body, { Name = "Placa", BackgroundColor3 = INK, BackgroundTransparency = 0.08, BorderSizePixel = 0, Position = UDim2.fromOffset(38, 8), Size = UDim2.new(1, -38, 1, -16) })
	round(plate, UDim.new(0, 16))
	local rim = make("UIStroke", plate, { Thickness = 3, Color = RED, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local title = make("TextLabel", plate, { Name = "Titulo", BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = 27, TextColor3 = WHITE, Position = UDim2.fromOffset(44, 5), Size = UDim2.new(1, -54, 0, 28), Text = "" })
	make("UIStroke", title, { Thickness = 2, Color = INK })
	local key = make("TextLabel", plate, { Name = "Tecla", BackgroundTransparency = 1, RichText = true, Font = Enum.Font.FredokaOne, TextSize = 18, TextColor3 = Color3.fromRGB(214, 226, 244), Position = UDim2.fromOffset(44, 33), Size = UDim2.new(1, -54, 0, 20), Text = "" })
	local medal = make("Frame", body, { Name = "Medalla", BackgroundColor3 = RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(38, 38), Size = UDim2.fromOffset(MEDAL, MEDAL), ZIndex = 3 })
	round(medal, UDim.new(1, 0))
	make("UIGradient", medal, { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(170, 170, 190)) })
	make("UIStroke", medal, { Thickness = 3, Color = WHITE })
	local pictures = {}
	for _, name in { "guard", "dodge" } do
		pictures[name] = Icons.new(medal, name, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.84), ZIndex = 4, Visible = false })
	end
	local ring = make("Frame", body, { Name = "Aro", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = medal.Position, Size = medal.Size, ZIndex = 5 })
	round(ring, UDim.new(1, 0))
	local ringStroke = make("UIStroke", ring, { Thickness = 5, Color = WHITE })
	sign = { gui = gui, body = body, scale = scale, plate = plate, rim = rim, title = title, key = key, medal = medal, pictures = pictures, ring = ring, ringStroke = ringStroke, kind = nil }
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- Letrero breve: quien ya sabe, y siempre en pantallas bajas (ahí la tecla es el propio botón, que se
-- ilumina en la barra, y arriba no sobra sitio).
local function brief(): boolean
	return good >= LEARNED or HudLayout.compact()
end

local function paint(kind: string, direct)
	local info = AVISO[kind]
	local color = if kind == "aguanta" then GREEN elseif kind == "guardia" then RED else ORANGE
	local short = brief()
	sign.kind, sign.short, sign.device = kind, short, BujiaDialogue.device()
	sign.rim.Color, sign.medal.BackgroundColor3 = color, color
	sign.title.Text = info.titulo
	local key = if direct and direct.tecla then direct.tecla[kind] else info.texto[sign.device]
	sign.direct = direct and direct.tecla
	sign.key.Text = if key then BujiaDialogue.format(key) else ""
	sign.key.Visible = not short
	sign.plate.Position, sign.plate.Size = UDim2.fromOffset(38, if short then 18 else 8), if short then UDim2.fromOffset(196, 40) else UDim2.new(1, -38, 1, -16)
	for name, picture in sign.pictures do
		picture.Visible = name == info.icono
	end
end

local function hide()
	current = nil
	if sign and sign.gui.Enabled then
		sign.gui.Enabled = false
	end
end

local function draw()
	if not current or not sign then
		return
	end
	local now = os.clock()
	local left = current.hit - now
	if left <= -0.05 then
		hide()
		return
	end
	-- Quieto con «reducir movimiento»: el aro no se cierra, se vacía de color.
	local u = math.clamp(left / math.max(current.hit - current.from, 0.2), 0, 1)
	local still = player:GetAttribute("ReducedMotion") or player:GetAttribute("ReducirMovimiento")
	local size = MEDAL * (if still then 1.15 else 1 + 1.1 * u)
	sign.ring.Size = UDim2.fromOffset(size, size)
	sign.ringStroke.Transparency = if still then 1 - u else 0.1 + 0.35 * u
	sign.ringStroke.Color = if left < 0.28 then Color3.fromRGB(255, 236, 130) else WHITE
	sign.scale.Scale = sign.base * (if still then 1 else 1 + 0.14 * math.max(0, 1 - (now - current.from) / 0.16))
end

------------------------------------------------------------------ API
function AvisoAtaque.mira(root: BasePart?, blocking: boolean, direct: any?)
	if not sign then
		return nil
	end
	local now = os.clock()
	local hit, def = nil, nil
	if direct ~= nil then
		if direct then
			hit, def = direct.hit, direct
		end
	elseif root then
		hit, def = scan(root.Position, now)
	end
	if not hit then
		hide()
		return nil
	end
	local hard = def.unblockable == true
	-- En la práctica esquivar baja la guardia solo: no hay que soltarla antes.
	local kind = if hard then (if blocking and not direct then "suelta" else "esquiva") elseif blocking then "aguanta" else "guardia"
	if not current or math.abs(current.hit - hit) > 0.25 then
		current = { hit = hit, from = now }
	end
	current.hit = hit
	if sign.kind ~= kind or sign.short ~= brief() or sign.device ~= BujiaDialogue.device() or sign.direct ~= (direct and direct.tecla) then
		paint(kind, direct)
	end
	local head = root.Parent and root.Parent:FindFirstChild("Head") or root
	if sign.gui.Adornee ~= head then
		sign.gui.Adornee = head
	end
	if not sign.gui.Enabled then
		-- Encima de la cabeza y, en pantallas altas, por encima de los rótulos de los enemigos.
		local compact = HudLayout.compact()
		sign.base = if compact then 0.8 else 1
		sign.gui.StudsOffsetWorldSpace = Vector3.new(0, if compact then 1 else 2.2, 0)
		sign.gui.SizeOffset = Vector2.new(0, (6 + MEDAL / 2 * sign.base) / 130)
		sign.gui.Enabled = true
	end
	return { hit = hit, unblockable = hard }
end

function AvisoAtaque.fuera()
	hide()
end

function AvisoAtaque.zona(center: Vector3, radius: number, seconds: number)
	table.insert(zones, { center = center, radius = radius, hit = os.clock() + seconds, unblockable = true })
end

function AvisoAtaque.bien()
	good += 1
end

-- Practicar otra vez: vuelve el letrero entero con su tecla.
function AvisoAtaque.repasar()
	good = 0
end

local link = nil

-- Devuelve true si lo ha arrancado esta llamada: quien lo arranca puede pararlo.
function AvisoAtaque.start(): boolean
	if sign then
		return false
	end
	build()
	link = RunService.RenderStepped:Connect(draw)
	return true
end

function AvisoAtaque.stop()
	if not sign then
		return
	end
	link:Disconnect()
	sign.gui:Destroy()
	sign, link, current = nil, nil, nil
	table.clear(zones)
end

return AvisoAtaque
