-- EL AVATAR DEL JUGADOR VA SENTADO EN LA CABINA, a la vista de todos. Nunca se cambia por un muñeco.
--
-- La postura es una animación suya: la de sentarse que trae su propio Animate (o la de Roblox si no la tiene), en
-- bucle y con prioridad Action, puesta desde su cliente. Una animación sirve igual con cuerpos de Motor6D que con los
-- nuevos de AnimationConstraint (AvatarJointUpgrade): el Animator busca cada articulación por su nombre y escribe en
-- Transform, que tienen las dos clases, y Roblox la enseña a los demás. Girar C0 a mano, como se hacía, solo vale con
-- Motor6D: AnimationConstraint no tiene C0 y el avatar se quedaba de pie.
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local SENTADO = "rbxassetid://2506281703" -- la de sentarse de Roblox para R15

local Piloto = {}
local pista: AnimationTrack?

local function suAnimacion(animate: Instance?): string
	local sit = animate and animate:FindFirstChild("sit")
	local propia = sit and sit:FindFirstChildWhichIsA("Animation")
	return if propia and propia.AnimationId ~= "" then propia.AnimationId else SENTADO
end

-- ¿Ya le ha doblado las piernas el servidor girando C0? Entonces no se dobla dos veces.
local function posado(char: Model): boolean
	local cadera = char:FindFirstChild("LeftHip", true)
	if not cadera or not cadera:IsA("Motor6D") then
		return false
	end
	local _, angulo = cadera.C0:ToAxisAngle()
	return math.abs(angulo) > 0.3
end

function Piloto.sentar(si: boolean)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if pista then
		pista:Stop(0.15)
		pista:Destroy()
		pista = nil
	end
	if not char or not humanoid then
		return
	end
	local animate = char:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		animate.Enabled = not si -- dentro de la cabina no valen las de andar, saltar ni caer
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not si or not animator then
		return
	end
	for _, otra in animator:GetPlayingAnimationTracks() do
		otra:Stop(0.1)
	end
	-- Con cuerpo R6 el servidor lo deja de pie en la cabina.
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 or posado(char) then
		return
	end
	local animacion = Instance.new("Animation")
	animacion.AnimationId = suAnimacion(animate)
	local bien, nueva = pcall(animator.LoadAnimation, animator, animacion)
	if bien and nueva then
		nueva.Priority = Enum.AnimationPriority.Action
		nueva.Looped = true
		nueva:Play(0.15)
		pista = nueva
	end
end

return Piloto
