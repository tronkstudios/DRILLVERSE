-- Lenguaje de movimiento de la interfaz (bóveda: «UI Motion Language and Timing»). Todas las
-- animaciones nuevas pasan por aquí, con tiempos con nombre, para que todo se mueva igual:
--   * Entrar (enter): 0,22 s, sale de 0,92 con un rebote suave (Back Out). Acepta toques desde
--     el primer fotograma: nunca bloquea.
--   * Salir (exit): 0,14 s, más rápida que la entrada y sin rebote (Quad In). Solo oculta si al
--     acabar la intención sigue siendo cerrar (pulsar diez veces seguidas acaba donde toca).
--   * Pulsar (press): baja a 0,94 en 0,08 s y vuelve con rebote en 0,22 s.
--   * Destacar (pop): un golpe de tamaño de 0,3 s para llamar la atención sobre un cambio.
--   * Volar (fly): iconos que viajan de un punto a otro de la pantalla; el tiempo crece con la
--     raíz de la distancia (0,15 a 0,45 s), no con la distancia.
-- Con «reducir movimiento» (ajuste de Roblox o atributo ReducedMotion del jugador) no hay escala,
-- rebote ni vuelo: los cambios son inmediatos o un cambio de color.
-- Solo se animan UIScale, posición y transparencias (nada de Size bajo una lista: evita
-- recolocar todo el HUD en cada fotograma).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Motion = {}

Motion.ENTER = 0.22
Motion.EXIT = 0.14
Motion.PRESS_DOWN = 0.08
Motion.PRESS_UP = 0.22
Motion.POP = 0.3
Motion.FADE = 0.12
Motion.FROM = 0.92 -- escala de partida al entrar (desde 0 el rebote sería enorme)

function Motion.reduced(): boolean
	local player = Players.LocalPlayer
	if player and player:GetAttribute("ReducedMotion") then
		return true
	end
	local ok, value = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

-- Acercarse a un valor sin depender de los FPS: rate = rapidez (10 ≈ llega en un cuarto de segundo).
function Motion.approach(value: number, goal: number, rate: number, dt: number): number
	return value + (goal - value) * (1 - math.exp(-rate * dt))
end

-- Curva de 0 a 1 que se pasa un poco y vuelve (la misma forma que Back Out), para lo que no es un Tween.
function Motion.outBack(u: number): number
	local c = 1.9
	u = math.clamp(u, 0, 1) - 1
	return 1 + (c + 1) * u * u * u + c * u * u
end

function Motion.tween(object: Instance, time: number, goals: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local tween = TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goals)
	tween:Play()
	return tween
end

-- La UIScale con la que se anima un marco: la suya si ya tiene (una por objeto) o una nueva.
local function scaleOf(frame: GuiObject): UIScale
	local scale = frame:FindFirstChildOfClass("UIScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "Movimiento"
		scale.Parent = frame
	end
	return scale
end

-- Escala «de reposo» del marco: la que le pone su ventana (atributo Base de UiKit) o la actual.
local function restOf(scale: UIScale): number
	local base = scale:GetAttribute("Base")
	if type(base) == "number" then
		return base * (scale:GetAttribute("Pop") or 1)
	end
	local rest = scale:GetAttribute("Reposo")
	return if type(rest) == "number" then rest else scale.Scale
end

-- Intención de cada marco: cada llamada a enter/exit la cambia; una animación vieja que acaba
-- tarde ya no manda.
local intent: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local function nextIntent(frame: Instance): number
	local n = (intent[frame] or 0) + 1
	intent[frame] = n
	return n
end

-- Entrada: visible ya (se puede tocar desde el primer fotograma) y crece desde 0,92.
function Motion.enter(frame: GuiObject)
	nextIntent(frame)
	frame.Visible = true
	if Motion.reduced() then
		return
	end
	local scale = scaleOf(frame)
	local rest = restOf(scale)
	scale:SetAttribute("Reposo", rest)
	scale.Scale = rest * Motion.FROM
	Motion.tween(scale, Motion.ENTER, { Scale = rest }, Enum.EasingStyle.Back)
end

-- Salida: encoge un poco y se oculta al acabar, si nadie lo ha vuelto a abrir mientras.
-- onDone se llama al ocultarlo (también si es inmediato).
function Motion.exit(frame: GuiObject, onDone: (() -> ())?)
	local mine = nextIntent(frame)
	if not frame.Visible or Motion.reduced() then
		local scale = frame:FindFirstChildOfClass("UIScale")
		if scale and scale:GetAttribute("Reposo") ~= nil then
			scale.Scale = restOf(scale)
		end
		frame.Visible = false
		if onDone then
			onDone()
		end
		return
	end
	local scale = scaleOf(frame)
	local rest = restOf(scale)
	scale:SetAttribute("Reposo", rest)
	local tween = Motion.tween(scale, Motion.EXIT, { Scale = rest * Motion.FROM }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween.Completed:Connect(function(state)
		if intent[frame] ~= mine then
			return -- se volvió a abrir (o a cerrar) mientras tanto: manda la última orden
		end
		if state ~= Enum.PlaybackState.Completed then
			return
		end
		frame.Visible = false
		scale.Scale = rest
		if onDone then
			onDone()
		end
	end)
end

-- Anula una salida en curso (se vuelve a abrir con su propia animación) y devuelve el marco a su
-- escala de reposo, por si la salida lo dejó a medias.
function Motion.cancel(frame: GuiObject)
	nextIntent(frame)
	local scale = frame:FindFirstChildOfClass("UIScale")
	if scale and scale:GetAttribute("Reposo") ~= nil then
		scale.Scale = restOf(scale)
	end
end

-- Pulsar: aplasta un poco y vuelve con rebote. Con movimiento reducido no se mueve.
function Motion.press(button: GuiButton, scale: UIScale?)
	local s = scale or scaleOf(button)
	local function down()
		if Motion.reduced() then
			return
		end
		Motion.tween(s, Motion.PRESS_DOWN, { Scale = (s:GetAttribute("Reposo") or 1) * 0.94 })
	end
	local function up()
		if Motion.reduced() then
			s.Scale = s:GetAttribute("Reposo") or 1
			return
		end
		Motion.tween(s, Motion.PRESS_UP, { Scale = s:GetAttribute("Reposo") or 1 }, Enum.EasingStyle.Back)
	end
	button.MouseButton1Down:Connect(down)
	button.MouseButton1Up:Connect(up)
	button.MouseLeave:Connect(up)
end

-- Destacar un cambio: crece un poco y vuelve. Con movimiento reducido, nada.
-- Mientras dura se recuerda la escala de reposo: si se repite a mitad (monedas seguidas), la
-- segunda parte de ahí y no de la escala ya hinchada, que dejaba el marco cada vez más grande.
local popping: { [UIScale]: { rest: number, tween: Tween } } = setmetatable({}, { __mode = "k" }) :: any
function Motion.pop(frame: GuiObject, amount: number?)
	if Motion.reduced() then
		return
	end
	local scale = scaleOf(frame)
	local busy = popping[scale]
	local rest = if busy then busy.rest else restOf(scale)
	scale.Scale = rest * (1 + (amount or 0.12))
	local tween = Motion.tween(scale, Motion.POP, { Scale = rest }, Enum.EasingStyle.Back)
	popping[scale] = { rest = rest, tween = tween }
	tween.Completed:Connect(function()
		local now = popping[scale]
		if now and now.tween == tween then
			popping[scale] = nil
		end
	end)
end

-- Tiempo de un vuelo según la distancia en píxeles de pantalla (raíz, con suelo y techo).
function Motion.flyTime(distance: number): number
	return math.clamp(0.12 + 0.012 * math.sqrt(math.max(distance, 0)), 0.15, 0.45)
end

-- Fundido del fondo oscuro de las ventanas (se funde, nunca se escala).
function Motion.fade(frame: GuiObject, to: number, time: number?)
	if Motion.reduced() then
		frame.BackgroundTransparency = to
		return nil
	end
	return Motion.tween(frame, time or Motion.FADE, { BackgroundTransparency = to })
end

return Motion
