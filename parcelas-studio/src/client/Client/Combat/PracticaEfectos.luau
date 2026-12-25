-- Lo que se ve y se oye de cada cosa que pasa en la práctica. Escucha a Shared/PracticaEventos: un efecto por
-- contacto, nada que tape al personaje ni el aviso del rival, y con tope de piezas (Practica.TOPE). Si el módulo
-- Fx o el de sonido dicen «de esto me ocupo yo» (Eventos.atender), aquí no se hace.
--   Efectos.start()   Efectos.stop()   Efectos.tajo(personaje, golpe, contra)   Efectos.punteria(desde, mira, largo, ancho, llena)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Practica = require(Shared.Config.Practica)
local Eventos = require(Shared.PracticaEventos)
local Controllers = script.Parent.Parent.Controllers
local RockFeel = require(Controllers.RockFeel)
local Sonido = require(Controllers.SoundController)
local UiKit = require(Controllers.UiKit)
local Abilities = require(script.Parent.Abilities)
local Ataques = require(script.Parent.AtaquesEnemigos)
local Camara = require(script.Parent.PracticaCamara)
local Moves = require(script.Parent.Moves)
local Poses = require(script.Parent.Poses)
local VFX = require(script.Parent.VFX)

local player = Players.LocalPlayer
local Efectos = {}

local V, RGB, WHITE = Vector3.new, Color3.fromRGB, Color3.new(1, 1, 1)
local GOLD, HURT, CYAN = RGB(255, 205, 60), RGB(255, 84, 84), RGB(106, 237, 255)
local UP = Vector3.yAxis
local cables: { () -> () } = {}
local escudo: Part? = nil
local linea: Part? = nil
local estela = nil

------------------------------------------------------------------ AYUDAS
-- Con muchas piezas vivas, solo lo imprescindible.
local function sobra(): boolean
	return #VFX.folder():GetChildren() < (if VFX.small then Practica.TOPE.movil else Practica.TOPE.pc) * 0.7
end
-- Sonido propio si existe; si no, el del combate de siempre.
local function suena(evento: string, nombre: string, reserva: string, pos: Vector3?, tono: number?, volumen: number?)
	if Eventos.atendido("sonido", evento) then
		return
	elseif Sonido.hasSample(nombre) then
		Sonido.play(nombre, pos, tono, volumen, 2)
	else
		VFX.sound(reserva, pos, tono, volumen)
	end
end
local function raiz(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end
local function taladro(character: Model?): (Tool?, BasePart?)
	for _, item in if character then character:GetChildren() else {} do
		if item:IsA("Tool") and item:GetAttribute("DrillId") then
			local handle = item:FindFirstChild("Handle")
			return item, if handle and handle:IsA("BasePart") then handle else nil
		end
	end
	return nil, nil
end
local function acostado(at: Vector3): CFrame
	return CFrame.lookAt(at, at + UP)
end

------------------------------------------------------------------ TU TALADRO
-- El corte: sale al pulsar, con la herramienta cogida. La estela es una sola y se reutiliza.
function Efectos.tajo(character: Model, step: number, contra: boolean?)
	local heavy = step == 3
	local tool, handle = taladro(character)
	if not tool or not handle then
		return
	end
	local peak = Practica.GOLPE.contacto[step]
	tool:SetAttribute("GiroHasta", os.clock() + peak + 0.21)
	Poses.play(character, if contra then "DashStrike" elseif heavy then "Heavy" elseif step == 2 then "Slash" else "Thrust")
	local tint = if contra or heavy then GOLD else VFX.energyOf(character)
	if not VFX.quiet() then
		if not estela or estela.handle ~= handle then
			local z = tool:GetAttribute("BitTipZ") or -2.58
			local y = if tool:GetAttribute("ArmMounted") then 0 else 0.63
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Name, a.Position, a.Parent = "PracticaCorteA", V(0, y, z * 0.45), handle
			b.Name, b.Position, b.Parent = "PracticaCorteB", V(0, y, z * 1.02), handle
			local trail = Instance.new("Trail")
			trail.Name, trail.Attachment0, trail.Attachment1, trail.FaceCamera = "PracticaEstela", a, b, true
			trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(0.4, 0.5), NumberSequenceKeypoint.new(1, 1) })
			trail.WidthScale = NumberSequence.new(1, 0.06)
			trail.LightEmission, trail.MinLength, trail.Enabled, trail.Parent = 0.6, 0.075, false, handle
			estela = { handle = handle, trail = trail, a = a, b = b, turno = 0 }
		end
		local e = estela
		e.turno += 1
		local turno = e.turno
		e.trail.Color = ColorSequence.new(tint:Lerp(WHITE, 0.7), tint)
		e.trail.Lifetime = if heavy then 0.18 else 0.13
		task.delay(if heavy then 0.107 else 0.052, function()
			if estela == e and e.turno == turno then
				e.trail.Enabled = true
			end
		end)
		task.delay(peak + 0.083, function()
			if estela == e and e.turno == turno then
				e.trail.Enabled = false
			end
		end)
	end
	task.delay(if heavy then 0.1 else 0.024, function()
		if handle.Parent and tool.Parent == character then
			suena("golpe", "practica_corte", "Slash", handle.Position, if heavy then 0.79 elseif step == 2 then 1.12 else 1, if heavy then 0.9 else 0.7)
		end
	end)
end

-- Mientras cargas: una franja en el suelo con lo que alcanzaría ahora mismo. nil la quita.
function Efectos.punteria(desde: Vector3?, mira: Vector3?, largo: number?, ancho: number?, llena: boolean?)
	if not desde or not mira or not largo or not ancho then
		if linea then
			linea:Destroy()
			linea = nil
		end
		return
	end
	if not linea then
		linea = VFX.part({ Name = "PracticaPunteria", Size = V(1, 0.1, 1), Color = CYAN, Transparency = 0.72 })
	end
	local part = linea :: Part
	part.Size = V(ancho, 0.1, largo)
	part.CFrame = CFrame.lookAt(desde, desde + mira) * CFrame.new(0, 0.2, -largo / 2)
	part.Color = if llena then GOLD else CYAN
	part.Transparency = if llena then 0.58 else 0.72
end

------------------------------------------------------------------ EVENTOS
local al = {}

function al.golpe(info)
	local fuerte = info.paso == 3 or info.contra or info.fuerza >= 2
	local at, root = info.posicion, raiz()
	local color = if fuerte then GOLD else VFX.energyOf(player.Character)
	VFX.sparks(at, color, if fuerte then 16 else 8, if fuerte then 34 else 24)
	if fuerte and sobra() then
		VFX.star(at, GOLD, 11, 0.2)
		VFX.ring(CFrame.lookAt(at, at + info.direccion), GOLD, 0.6, 7, 0.24)
		VFX.dust(at - V(0, 2, 0), RGB(170, 176, 196), 8)
	else
		VFX.star(at, WHITE, 6, 0.16)
	end
	if info.puntos then
		VFX.damageNumber(at + V(0, 2.2, 0), (if fuerte then "¡-" else "-") .. info.puntos, if fuerte then GOLD else RGB(255, 246, 226))
	end
	suena("golpe", "practica_golpe", "Hit", at, if info.paso == 2 then 1.08 elseif fuerte then 0.88 else 1, if fuerte then 1 else 0.8)
	Camara.golpe(Practica.CAMARA.empuje[math.clamp(info.paso, 1, 3)])
	if fuerte and root then
		VFX.shake(0.22, 0.12)
		RockFeel.haptic("stage")
	end
end

function al.carga(info)
	local character = player.Character
	if info.fase == "empieza" then
		Moves.dibuja.Charge(player)
	elseif info.fase == "lista" then
		VFX.sparks(info.posicion, WHITE, 14, 26)
		suena("carga", "practica_carga_lista", "Warn", info.posicion, 1.5, 0.45)
		RockFeel.haptic("stage")
	else
		Moves.apagaCarga(player)
		Poses.hold(character, "ChargeHold", false)
		if info.fase == "suelta" then
			Moves.dibuja.Pierce(player, info.carga, info.giga)
			suena("carga", "practica_perfora", "Finisher", info.posicion, 1.05, 0.6)
		end
	end
end

local function disco(root: BasePart, color: Color3, size: number, seconds: number)
	local front = root.CFrame * CFrame.new(0, 0.3, -2.2) * CFrame.Angles(0, math.pi / 2, 0)
	local part = VFX.part({ Shape = Enum.PartType.Cylinder, Size = V(0.12, size * 0.7, size * 0.7), CFrame = front, Color = color, Transparency = 0.3 })
	VFX.tween(part, seconds, { Size = V(0.05, size * 1.4, size * 1.4), Transparency = 1 })
	task.delay(seconds + 0.05, part.Destroy, part)
end

local function sinEscudo()
	if escudo then
		escudo:Destroy()
		escudo = nil
	end
end
function al.guardia(info)
	local character, root = player.Character, raiz()
	Poses.hold(character, "Block", info.activa)
	sinEscudo()
	if info.activa and root then
		-- Un escudo tenue delante: se ve de un vistazo que estás cubierto y hacia dónde.
		local part = VFX.part({ Name = "PracticaEscudo", Shape = Enum.PartType.Cylinder, Size = V(0.1, 4.4, 4.4), Color = CYAN, Transparency = 0.76, CFrame = root.CFrame })
		part.Anchored, part.Massless = false, true
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = root, part, CFrame.new(0, 0.2, -2.3) * CFrame.Angles(0, math.pi / 2, 0)
		weld.Parent = part
		escudo = part
		suena("guardia", "practica_guardia", "Clash", root.Position, 1.25, 0.3)
	end
end

function al.parada(info)
	local character, root = player.Character, raiz()
	if not root then
		return
	end
	if info.perfecta then
		Poses.play(character, "Parry")
		disco(root, WHITE, 6.5, 0.28)
		VFX.star(info.posicion, WHITE, 15, 0.26)
		VFX.ring(acostado(root.Position - V(0, 2.4, 0)), CYAN, 1, 13, 0.32)
		VFX.sparks(info.posicion, GOLD, 18, 36)
		VFX.slam("¡PARADA!", RGB(255, 240, 200), 0.55, 0.3)
		VFX.shake(0.35, 0.16)
		suena("parada", "practica_parada", "Parry", info.posicion)
		RockFeel.haptic("break")
	else
		disco(root, CYAN, 4.4, 0.22)
		VFX.sparks(info.posicion, CYAN, 8, 22)
		VFX.shake(0.18, 0.1)
		suena("parada", "practica_guardia", "Parry", info.posicion, 0.77, 0.5)
		RockFeel.haptic("stage")
	end
end

function al.esquiva(info)
	local character, root = player.Character, raiz()
	if not character or not root then
		return
	end
	Poses.play(character, "Dodge")
	VFX.dust(root.Position - V(0, 2.5, 0), RGB(190, 198, 222), 8)
	if not VFX.quiet() and sobra() then
		for i = 0, if VFX.small then 0 else 1 do
			task.delay(i * 0.09, Abilities.sombra, character, VFX.energyOf(character), 0.3)
		end
	end
	suena("esquiva", "practica_esquiva", "Dodge", root.Position)
	if info.perfecta then
		VFX.ring(acostado(root.Position - V(0, 2.4, 0)), GOLD, 1, 10, 0.3)
		VFX.slam("¡PERFECTA!", GOLD, 0.5, 0.3)
	end
end

function al.recibe(info)
	local root = raiz()
	Poses.play(player.Character, "Hit")
	Ataques.herido(info.rival)
	if root then
		VFX.sparks(root.Position, HURT, 12, 24)
		VFX.star(root.Position, HURT, 9, 0.2)
		VFX.shake(0.4, 0.2)
		suena("recibe", "practica_recibe", "Slam", root.Position, 1.1, 0.7)
	end
	RockFeel.haptic("break")
end

function al.habilidad(info)
	Abilities.dibuja(player, info.id, info.posicion, info.direccion, info.puntos, info.color)
	VFX.slam(UiKit.upper(Combat.Abilities[info.id].name), info.color or GOLD, 0.6, 0.3)
	RockFeel.haptic("stage")
end

function al.rival_cae(info)
	local at = info.posicion + V(0, 2.5, 0)
	VFX.cubeBurst(at, { RGB(150, 156, 176), RGB(255, 232, 150) }, if VFX.small then 7 else 14, 20, info.posicion.Y)
	VFX.ring(acostado(info.posicion + V(0, 0.4, 0)), GOLD, 2, 15, 0.4)
	VFX.dust(info.posicion, RGB(170, 176, 196), if VFX.small then 8 else 18)
	suena("rival_cae", "practica_rival_cae", "Finisher", at, 0.95, 0.8)
end

------------------------------------------------------------------ EN MARCHA
function Efectos.start()
	if #cables > 0 then
		return
	end
	for evento, fn in al do
		table.insert(cables, Eventos.conectar(evento, function(info)
			if not Eventos.atendido("efectos", evento) then
				fn(info)
			end
		end))
	end
end

function Efectos.stop()
	for _, suelta in cables do
		suelta()
	end
	table.clear(cables)
	Efectos.punteria(nil)
	sinEscudo()
	Moves.apagaCarga(player)
	if estela then
		for _, object in { estela.trail, estela.a, estela.b } do
			object:Destroy()
		end
		estela = nil
	end
end

return Efectos
