-- La Megaveta a la vista: lo que pinta en el mundo el suceso de minería compartida (MegavetaService).
--   * Una columna de luz en la plaza desde el aviso, por encima de la roca y del árbol: se ve desde el camino.
--   * Un disco en el suelo donde va a salir, para apartarse a tiempo.
--   * Un cartel: de cerca, el tiempo, la vida y tu premio; de lejos, solo el nombre y el tiempo.
--   * En tu mina, las raíces (EventoRaices): rocas normales que también cuentan como ayuda.
-- No manda nada al servidor ni pone botones: IR y VOLVER siguen en la ficha de PremiosController.
-- Coste: todo se crea una vez, en el primer aviso, y se reutiliza. Cuatro repasos por segundo mientras dura y
-- ninguno el resto del tiempo. Nada se cuelga de las rocas: RockWearController copia lo que llevan dentro.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared.Config.Enganche).MEGAVETA
local Zonas = require(Shared.Zonas)
local RockFeel = require(script.Parent.RockFeel)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Theme)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local make = Theme.make
local V = Vector3.new

local TICK = 0.25 -- s entre repasos
local NEAR = 60 -- studs: de cerca, el cartel entero. La misma distancia que usa la ficha
local TOP = 125 -- lo que sube la columna: la roca llega a 35 y el árbol a 42
local REACH = 110 -- studs hasta los que se señala una raíz de tu mina
local CYAN, GOLD, GREY = M.ROCK.color, Theme.COLORS.coins, Theme.COLORS.grey
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds" -- la luz suave de los demás efectos

local EventoController = {}
local public -- ReplicatedStorage.Megaveta
local Fx -- los efectos del lote 5, si están
local place -- pieza invisible con el tamaño de la roca, de la que cuelga todo; nil hasta el primer aviso
local disc, aura
local column, roots = {}, {} -- haces
local near, far, rootSign -- carteles
local running = false
local quiet -- la etiqueta de vida de la roca, apagada mientras se ve un cartel mío
local helped = false -- si has ayudado en esta. Al romperse, el servidor borra tu parte en el mismo instante
local broken = 0 -- raíces tuyas en esta

------------------------------------------------------------------ PIEZAS
local function point(position)
	local at = make("Attachment", nil, place)
	at.WorldPosition = position
	return at
end

local function light(name, width, fade)
	return make("Beam", {
		Name = name, Attachment0 = point(M.POSITION), Attachment1 = point(M.POSITION + V(0, TOP, 0)), Width0 = width, Width1 = width,
		FaceCamera = true, Segments = 1, CurveSize0 = 0, CurveSize1 = 0, Color = ColorSequence.new(CYAN), LightEmission = 0.7, LightInfluence = 0,
		Texture = GLOW, TextureMode = Enum.TextureMode.Stretch, TextureLength = 1, TextureSpeed = 0, Transparency = NumberSequence.new(fade), Enabled = false,
	}, place)
end

local function sign(name, width, height, position)
	local gui = make("BillboardGui", {
		Name = name, Size = UDim2.fromOffset(width, height), AlwaysOnTop = true, LightInfluence = 0,
		ClipsDescendants = false, ResetOnSpawn = false, Enabled = false,
	}, point(position))
	local card = Theme.card(gui, { Size = UDim2.fromOffset(width, height), BackgroundTransparency = 0.1 }, Theme.COLORS.panel, CYAN)
	return { gui = gui, point = gui.Parent, card = card, scale = make("UIScale", nil, card) }
end

local function build()
	local p = M.POSITION
	place = make("Part", {
		Name = "EventoMegaveta", Size = V(24, 33, 24), Position = p + V(0, 16.5, 0), Transparency = 1, CastShadow = false,
		Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
	}, workspace)
	disc = make("Part", {
		Name = "Aro", Shape = Enum.PartType.Cylinder, Size = V(0.2, 27, 27), CFrame = CFrame.new(p + V(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = CYAN, Material = Enum.Material.SmoothPlastic, Transparency = 0.6, CastShadow = false,
		Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false,
	})
	column = { light("Columna", 20, 0.35), light("Columna", 7, 0.1) } -- un halo ancho y el centro
	for i = 1, M.RAICES do
		roots[i] = light("Raiz", 2.6, 0.1)
	end

	near = sign("Cartel", 212, 86, p + V(0, 6.5, 0))
	Theme.text(near.card, "heading", { Size = UDim2.fromOffset(120, 22), Position = UDim2.fromOffset(12, 6), Text = "MEGAVETA", TextColor3 = CYAN })
	near.time = Theme.text(near.card, "heading", { Size = UDim2.fromOffset(58, 22), Position = UDim2.fromOffset(142, 6), TextXAlignment = Enum.TextXAlignment.Right })
	near.life = UiKit.bar(near.card, { Size = UDim2.fromOffset(188, 22), Position = UDim2.fromOffset(12, 30) }, CYAN)
	near.share = UiKit.bar(near.card, { Size = UDim2.fromOffset(188, 22), Position = UDim2.fromOffset(12, 56) }, GOLD)

	far = sign("Lejos", 196, 34, p + V(0, 26, 0))
	far.text = Theme.text(far.card, "heading", { Size = UDim2.fromOffset(188, 26), Position = UDim2.fromOffset(4, 4), TextXAlignment = Enum.TextXAlignment.Center })

	rootSign = sign("Raiz", 176, 46, p)
	Theme.text(rootSign.card, "label", { Size = UDim2.fromOffset(168, 18), Position = UDim2.fromOffset(4, 5), Text = "RAÍZ DE MEGAVETA", TextColor3 = CYAN, TextXAlignment = Enum.TextXAlignment.Center })
	rootSign.text = Theme.text(rootSign.card, "label", { Size = UDim2.fromOffset(168, 18), Position = UDim2.fromOffset(4, 23), TextXAlignment = Enum.TextXAlignment.Center })
end

------------------------------------------------------------------ REPASO
local function clock(seconds)
	seconds = math.max(math.floor(seconds), 0)
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Cuánto llevas ganado: relleno de la barra, texto y color.
local function share()
	local percent = player:GetAttribute("MegavetaParte") or 0
	if player:GetAttribute("MegavetaYa") then
		return 1, "Ya cobraste esta", GREY
	elseif percent <= 0 then
		return 0, "Pica para ganar premio", GOLD
	elseif percent >= 100 then
		return 1, "¡Premio completo!", GOLD
	end
	return percent / 100, "Tu premio " .. percent .. " %", GOLD
end

-- La etiqueta de vida de la roca dice lo mismo que mis carteles, y en un móvil se pisarían: se ve una o los otros.
local function hushRock(hush)
	if hush and not quiet then
		for _, item in workspace:GetChildren() do
			if item:GetAttribute("Megaveta") then
				quiet = item:FindFirstChild("Health")
			end
		end
	end
	if quiet then
		quiet.Enabled = not hush
		quiet = if hush then quiet else nil
	end
end

-- La mina en la que estás. La capa más honda ronda el límite de altura de Zonas.at: ahí se mira desde arriba.
local function mineAt(position)
	return Zonas.at(position) or Zonas.at(position + V(0, Zonas.HEIGHT, 0))
end

-- Las raíces de esa mina, la más cercana primero.
local function myRoots(from)
	local zone, list = mineAt(from), {}
	for _, rock in zone and CollectionService:GetTagged("RaizMegaveta") or {} do
		local away = (rock.Position - from).Magnitude
		if away < REACH and rock:GetAttribute("FieldId") == zone then
			table.insert(list, { rock = rock, away = away })
		end
	end
	table.sort(list, function(a, b)
		return a.away < b.away
	end)
	return list
end

local function showRoots(list)
	local most = if RockFeel.tier() == 1 then 1 else #roots
	for i, beam in roots do
		local rock = if i <= most and list[i] then list[i].rock else nil
		if rock then
			local top = rock.Position + V(0, (rock:GetAttribute("Height") or 4) - rock.Size.Y / 2, 0)
			beam.Attachment0.WorldPosition, beam.Attachment1.WorldPosition = top - V(0, 1, 0), top + V(0, 8, 0)
			if i == 1 then
				rootSign.point.WorldPosition = top + V(0, 6.5, 0) -- por encima de su etiqueta de vida
			end
		end
		beam.Enabled = rock ~= nil
	end
	local _, text = share()
	rootSign.text.Text = if (player:GetAttribute("MegavetaParte") or 0) > 0 then text else "Rómpela para ayudar"
	rootSign.gui.Enabled = list[1] ~= nil
end

local function refresh()
	local active = public:GetAttribute("Estado") == "activa"
	local left = (public:GetAttribute(if active then "Fin" else "Proxima") or 0) - workspace:GetServerTimeNow()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local from = root and root.Position
	local close = from ~= nil and (from - M.POSITION).Magnitude < NEAR
	local ready = from ~= nil and player:GetAttribute("PremiosListo") == true -- antes de su primer taladro manda la guía

	local view = workspace.CurrentCamera.ViewportSize
	local scale = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.9, 1.3) -- con 0,9 el texto menor queda en 12,6 px
	for _, s in { near, far, rootSign } do
		if s.scale.Scale ~= scale then
			s.scale.Scale = scale
			s.gui.Size = UDim2.fromOffset(s.card.Size.X.Offset * scale, s.card.Size.Y.Offset * scale)
		end
	end

	for _, beam in column do
		beam.Enabled = true
	end
	disc.Parent = if active then nil else place
	near.gui.Enabled = close
	far.gui.Enabled = ready and not close and not mineAt(from)
	hushRock(active and (near.gui.Enabled or far.gui.Enabled))
	helped = player:GetAttribute("MegavetaParte") ~= nil
	if close then
		near.time.Text = clock(left)
		if active then
			local life = math.ceil((public:GetAttribute("HP") or 0) / math.max(public:GetAttribute("MaxHP") or 1, 1) * 100)
			local people = public:GetAttribute("Gente") or 0
			near.life(life / 100, "Vida " .. life .. " %" .. (if people > 1 then " · sois " .. people else ""))
			near.share(share())
		else
			near.life(1 - left / M.WARN, "Va a salir aquí")
			near.share(0, "Se rompe entre todos")
		end
	else
		far.text.Text = (if active then "MEGAVETA " else "MEGAVETA en ") .. clock(left)
	end
	showRoots(if ready and active then myRoots(from) else {})

	if active and Fx and not aura then
		aura = Fx.aura("cristal", place, { color = CYAN, talla = 2 })
	end
end

local function hide()
	disc.Parent = nil
	for _, list in { column, roots } do
		for _, beam in list do
			beam.Enabled = false
		end
	end
	for _, s in { near, far, rootSign } do
		s.gui.Enabled = false
	end
	hushRock(false)
	if aura then
		aura.quita()
		aura = nil
	end
end

local function run()
	if not place then
		build()
	end
	local ok, err = pcall(function()
		while public:GetAttribute("Estado") ~= "espera" do
			refresh()
			task.wait(TICK)
		end
	end)
	hide() -- también si algo falla: que no se quede nada pintado
	running = false
	if not ok then
		warn("[EventoController]", err)
	end
end

------------------------------------------------------------------ MOMENTOS
local function fx(name, position, options)
	if Fx then
		options.color = CYAN
		Fx.lanza(name, position, options)
	end
end

local function wake()
	if not running and public:GetAttribute("Estado") ~= "espera" then
		running = true
		task.spawn(run)
	end
end

local function onPhase()
	wake()
	local phase = public:GetAttribute("Estado")
	if phase == "aviso" and player:GetAttribute("PremiosListo") then
		SoundController.play("megaveta_aviso")
	elseif phase == "activa" then
		SoundController.play("megaveta_sale", M.POSITION)
		fx("onda", M.POSITION + V(0, 1, 0), { talla = 3 })
	end
end

local function onBroken()
	SoundController.play("megaveta_rota", M.POSITION)
	fx("fiesta", M.POSITION + V(0, 18, 0), { talla = 2, mio = helped })
end

-- Has roto una raíz: las luces suben desde ti. De una en una: al volver a entrar llega la cuenta entera de golpe.
local function onRoot()
	local before, root = broken, player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	broken = player:GetAttribute("MegavetaRaices") or 0
	if root and broken == before + 1 then
		SoundController.play("megaveta_raiz")
		fx("rastro", root.Position + V(0, 2, 0), { hasta = root.Position + V(0, 18, 0) })
	end
end

function EventoController.start()
	public = ReplicatedStorage:WaitForChild("Megaveta", 20)
	if not public then
		return -- en el mundo abierto no hay
	end
	local module = script.Parent:FindFirstChild("Fx")
	local ok, effects = pcall(require, module)
	Fx = if module and ok then effects else nil
	public:GetAttributeChangedSignal("Estado"):Connect(onPhase)
	public:GetAttributeChangedSignal("Rotas"):Connect(onBroken)
	player:GetAttributeChangedSignal("MegavetaRaices"):Connect(onRoot)
	broken = player:GetAttribute("MegavetaRaices") or 0
	wake() -- quien entra a mitad la ve, sin el sonido de un aviso que ya pasó
end

return EventoController
