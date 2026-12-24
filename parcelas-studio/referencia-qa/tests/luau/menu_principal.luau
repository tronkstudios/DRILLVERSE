-- Pruebas del menú principal (Controllers/MainMenu) y de su arranque desde IntroController.
-- tests/luau/menu_principal.py le pone delante el doble de interfaz de tiendas_ui.luau.

------------------------------------------------------------------ DOBLES QUE FALTAN
V3.Cross = function(a, b) return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
-- Tweens que acaban al momento y avisan con Completed.
services.TweenService.Create = function(_, object, _, goal)
	local done = { Wait = function() end, Connect = function(_, f) f() end }
	return {
		Play = function()
			for k, v in goal do
				object[k] = v
			end
		end,
		Cancel = function() end,
		Completed = done,
	}
end
-- BindableEvent con Wait (el doble de señales no lo trae).
local rawNew = Instance.new
Instance.new = function(className, parent)
	local object = rawNew(className, parent)
	if className == "BindableEvent" then
		local handlers, waiting = {}, {}
		local signal = {}
		function signal:Connect(fn)
			table.insert(handlers, fn)
			return { Connected = true, Disconnect = function() end }
		end
		signal.Once = signal.Connect
		function signal:Wait()
			table.insert(waiting, coroutine.running())
			return coroutine.yield()
		end
		object.__signals.Event = signal
		rawset(object, "__fire", function(...)
			for _, h in table.clone(handlers) do
				h(...)
			end
			local list = waiting
			waiting = {}
			for _, co in list do
				local ok, err = coroutine.resume(co, ...)
				if not ok then
					error(err)
				end
			end
		end)
	end
	return object
end
local rawFire = I.Fire
function I:Fire(...)
	local fire = rawget(self, "__fire")
	if fire then
		return fire(...)
	end
	return rawFire(self, ...)
end
local coreGui = {}
services.StarterGui = { SetCoreGuiEnabled = function(_, kind, on) table.insert(coreGui, { kind.Name, on }) end }
services.ContentProvider = { PreloadAsync = function() end }

-- Personaje en la plaza.
local character = make("Model")
character.Name = "Personaje"
local root = make("Part")
root.Name = "HumanoidRootPart"
root.Position = Vector3.new(0, 3, 0)
root.CFrame = CFrame.new(0, 3, 0)
root.Parent = character
local humanoid = make("Humanoid")
humanoid.Name = "Humanoid"
humanoid.Parent = character
character.Parent = workspace
player.Character = character

-- Controles del personaje (PlayerModule).
local controls = { enabled = true }
function controls:Disable() self.enabled = false end
function controls:Enable() self.enabled = true end
local playerScripts = make("Folder")
playerScripts.Name = "PlayerScripts"
playerScripts.Parent = player
STUBS["PlayerModule"] = function()
	return { GetControls = function() return controls end }
end
local playerModule = make("ModuleScript")
playerModule.Name = "PlayerModule"
rawset(playerModule, "__path", "PlayerModule")
playerModule.Parent = playerScripts

-- Audio y Bujía: solo se apunta lo que piden.
local musicScene, sceneLog = nil, {}
local audio = { music = true, sfx = true }
local audioChanged = make("BindableEvent")
local talks = 0
STUBS["client/Controllers/MusicController"] = function()
	return { setScene = function(name) musicScene = name table.insert(sceneLog, tostring(name)) end }
end
STUBS["client/Controllers/AudioSettings"] = function()
	return {
		Changed = audioChanged.Event,
		isOn = function(key) return audio[key] end,
		toggle = function(key) audio[key] = not audio[key] audioChanged:Fire() end,
	}
end
STUBS["client/Controllers/NpcAnimator"] = function()
	return { talk = function() talks += 1 end }
end
for _, path in { "client/Controllers/MusicController", "client/Controllers/AudioSettings", "client/Controllers/NpcAnimator" } do
	moduleFor(path)
end

-- Un HUD encendido, uno apagado y los controles táctiles de Roblox.
local hud = newGui()
hud.Enabled = true
local hidden = make("ScreenGui")
hidden.Name = "VentanaCerrada"
hidden.Enabled = false
hidden.Parent = playerGui
local touchGui = make("ScreenGui")
touchGui.Name = "TouchGui"
touchGui.Enabled = true
touchGui.Parent = playerGui
services.GuiService.TouchControlsEnabled = true
camera.CameraType = Enum.CameraType.Custom
camera.FieldOfView = 70

------------------------------------------------------------------ ARRANQUE: SIN LOGOS, CON MENÚ
print("== Intro apagada, menú encendido")
local IntroConfig = load("shared/Config/Intro")
IntroConfig.Enabled = false
local Intro = load("client/Controllers/IntroController")
local MainMenu = load("client/Controllers/MainMenu")
check("el menú está activo por configuración", MainMenu.enabled())

local finishedCount = 0
Intro.Finished:Connect(function() finishedCount += 1 end)
local co = task.spawn(Intro.play)
advance(0.5)
check("el menú cuenta como intro en marcha (todo espera)", Intro.isRunning() and Intro.started())
check("sin logos, inLogos es false (la música del menú puede sonar)", not Intro.inLogos())
check("el menú está abierto", MainMenu.isOpen())
local gui = playerGui:FindFirstChild("DrillverseMenu")
check("hay ScreenGui del menú, sin reiniciarse al reaparecer", gui ~= nil and gui.ResetOnSpawn == false)
check("el menú va por encima del HUD y por debajo de la intro", gui and gui.DisplayOrder > 100 and gui.DisplayOrder < 1000)
check("el HUD se esconde", hud.Enabled == false)
check("los controles táctiles de Roblox se apagan con GuiService, no tocando TouchGui", services.GuiService.TouchControlsEnabled == false and touchGui.Enabled == true)
check("el personaje no se mueve con el menú", controls.enabled == false)
check("suena la música del menú", musicScene == "menu")
check("CoreGui apagado mientras está el menú", #coreGui > 0 and coreGui[#coreGui][2] == false)

local menu = gui:FindFirstChild("Menu")
local play = gui:FindFirstChild("Jugar", true)
local title = gui:FindFirstChild("Titulo", true)
check("título DRILLVERSE", title and title.Text == "DRILLVERSE")
check("botón JUGAR con texto y triángulo", play and play:FindFirstChild("Texto").Text == "JUGAR" and play:FindFirstChild("Triangulo") ~= nil)
check("el menú aparece con fundido", menu.GroupTransparency == 0)
check("con mando, JUGAR ya está seleccionado", services.GuiService.SelectedObject == play)
check("los toques fuera de los botones no llegan al mundo", gui:FindFirstChild("Seguro", true).Active == true)
local musicButton = gui:FindFirstChild("Musica", true)
local soundButton = gui:FindFirstChild("Efectos", true)
check("botones redondos de música y efectos con icono", musicButton and soundButton and musicButton:FindFirstChild("Icono_music") ~= nil and soundButton:FindFirstChild("Icono_sound") ~= nil)

-- Tamaño del botón JUGAR en un móvil en horizontal: Size en escala, con mínimo de 200 x 80.
local constraint = play:FindFirstChildOfClass("UISizeConstraint")
check("JUGAR nunca baja de 200 x 80 px (dedo de un niño)", constraint and constraint.MinSize.X >= 200 and constraint.MinSize.Y >= 80)
local rowConstraint = gui:FindFirstChild("Sonido", true):FindFirstChildOfClass("UISizeConstraint")
check("los botones de sonido miden al menos 56 px", rowConstraint and rowConstraint.MinSize.Y >= 56)

-- Música y sonido: la X roja sigue al estado.
check("con todo encendido no hay X", not musicButton:FindFirstChild("Apagado").Visible and not soundButton:FindFirstChild("Apagado").Visible)
musicButton.Activated:Fire()
check("apagar la música pinta la X en su botón", audio.music == false and musicButton:FindFirstChild("Apagado").Visible)
check("y no en el de efectos", not soundButton:FindFirstChild("Apagado").Visible)
musicButton.Activated:Fire()
check("volver a encenderla quita la X", audio.music == true and not musicButton:FindFirstChild("Apagado").Visible)

-- Un script enciende su ventana mientras está el menú: se queda escondida y se respeta al cerrar.
hidden.Enabled = true
check("una ventana que se abre con el menú sigue escondida", hidden.Enabled == false)
local late = newGui()
late.Name = "AvisoTardio"
late.Enabled = true
late.Parent = playerGui
playerGui.ChildAdded:Fire(late) -- el doble no avisa solo al emparentar
check("una ScreenGui nueva durante el menú también se esconde", late.Enabled == false)

-- Cámara: la toma el menú y Bujía saluda.
check("la cámara es del menú (Scriptable)", camera.CameraType.Name == "Scriptable")
services.RunService.RenderStepped:Fire(1 / 60)
advance(1)
services.RunService.RenderStepped:Fire(1 / 60)
check("sin Bujía cerca, plano de respaldo sobre el personaje", camera.CFrame ~= nil)
check("Bujía hace su gesto al abrir el menú", talks >= 1)

-- Si el niño tarda, sale la mano de «toca aquí».
local hand = play:FindFirstChild("Mano")
check("la mano de ayuda empieza escondida", hand and hand.Visible == false)
advance(8)
check("a los pocos segundos sin pulsar sale la mano sobre JUGAR", hand.Visible == true)
check("la mano usa un icono que existe", ICON_NAMES["tap"] == true)

-- Espacio no juega si lo usa la interfaz; Intro sí.
services.UserInputService.InputBegan:Fire({ KeyCode = Enum.KeyCode.Space }, true)
advance(0.1)
check("Espacio sobre un cuadro de texto no cierra el menú", Intro.isRunning())
services.UserInputService.InputBegan:Fire({ KeyCode = Enum.KeyCode.Return }, false)
advance(2)
check("Intro (teclado) pulsa JUGAR", not Intro.isRunning())
check("el juego ha empezado: Finished avisa una vez", finishedCount == 1)
check("se quita la música del menú", musicScene == nil)
check("el HUD vuelve", hud.Enabled == true)
check("lo que otro script abrió durante el menú se ve al cerrar", hidden.Enabled == true and late.Enabled == true)
check("vuelven los controles táctiles", services.GuiService.TouchControlsEnabled == true)
check("vuelve el movimiento", controls.enabled == true)
check("la cámara vuelve a seguir al personaje", camera.CameraType.Name == "Custom" and camera.CameraSubject == humanoid)
check("vuelve el campo de visión de antes", camera.FieldOfView == 70)
check("el menú se destruye", gui.Parent == nil)
check("CoreGui vuelve, sin la mochila de Roblox", (function()
	local all, backpack = nil, nil
	for _, call in coreGui do
		if call[1] == "All" then all = call[2] end
		if call[1] == "Backpack" then backpack = call[2] end
	end
	return all == true and backpack == false
end)())
check("JUGAR suena", table.find(sounds, "click") ~= nil)
check("la música del menú se pidió una sola vez", #sceneLog == 2 and sceneLog[1] == "menu" and sceneLog[2] == "nil")

-- Reaparecer no vuelve a abrir el menú.
local before = #playerGui.__children
Intro.play()
check("una segunda llamada no vuelve a enseñar el menú", playerGui:FindFirstChild("DrillverseMenu") == nil and #playerGui.__children == before)

------------------------------------------------------------------ CÁLCULO DEL PLANO
print("== Plano de Bujía")
local cf = CFrame.new(10, 0, 0)
local ok, shot = pcall(MainMenu.bujiaShot, cf)
check("el plano de Bujía se calcula sin errores", ok, tostring(shot))

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
