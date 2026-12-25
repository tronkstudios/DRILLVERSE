-- node pruebas/correr_ui.js mio hud:viaje_corto
-- Al viajar al puesto (josemi en Play, 25-12: la E de vender no se veía aunque funcionaba): el aviso del centro
-- se quita, la cámara queda detrás del personaje mirando al mostrador aunque el viaje sea corto, y con mando la
-- cruceta llega a los botones del aviso. Corren HudController, TravelController, AvisoCentral, FirstView y
-- PanelNav de verdad; el salto lo hace la prueba. No comprueba la cámara real de Roblox.
os = setmetatable({ clock = function() return clock end }, { __index = os })
game.ReplicatedStorage = replicated
STUBS["shared/Talla"] = function() return { shape = function(parent) local p = make("Part"); p.Parent = parent; return p end } end
STUBS["client/Controllers/IntroController"] = function() return { isRunning = function() return false end, started = function() return true end } end
moduleFor("client/Controllers/IntroController")
camera.WorldToScreenPoint = function() return Vector3.new(0, 0, 0), true end
-- Valores de serie de Roblox que el doble no trae.
local rawIndex = I.__index
I.__index = function(self, key)
	local value = rawIndex(self, key)
	if key == "Interactable" and value == nil then
		return true
	end
	return value
end
boot(false, Vector2.new(1280, 720))
local Hud = load("client/Controllers/HudController")
local Aviso = load("client/Controllers/AvisoCentral")
local FirstView = load("client/Controllers/FirstView")
local viajes = {}
local viajar = make("RemoteFunction")
viajar.Name = "Viajar"
rawset(viajar, "InvokeServer", function(_, kind) table.insert(viajes, kind) return true end)
viajar.Parent = remotesFolder
local yo = game:GetService("Players").LocalPlayer
yo.CameraMinZoomDistance, yo.CameraMaxZoomDistance = 0.5, 128
FirstView.start()
advance(1)
fire("State", gameState({ coins = 5, bag = 24 }))
fire("State", gameState({ coins = 5, bag = 25 }))
advance(0.5)
local function aviso()
	local gui = playerGui:FindFirstChild("DrillverseAvisoCentral")
	for _, d in gui:GetDescendants() do
		if d.Name == "Aviso" then return d end
	end
end
-- El personaje mira al norte (-Z); la cámara estaba al revés, mirando al sur.
local function coloca(giro)
	camera.CameraType = Enum.CameraType.Custom
	local cabeza = rootPart.Position + Vector3.new(0, 1.5, 0)
	camera.Focus = CFrame.new(cabeza)
	camera.CFrame = CFrame.lookAt(cabeza + Vector3.new(0, 5, -15 * giro), cabeza)
end
local function salta(studs)
	advance(0.2)
	local a = rootPart.Position + Vector3.new(studs, 0, 0)
	rootPart.Position = a
	rootPart.CFrame = CFrame.new(a)
	advance(0.4)
end
-- Detrás del personaje (que mira a -Z) = mirando adonde mira él.
local function mira() return camera.CFrame.Position.Z - rootPart.Position.Z end

print("Viaje corto al puesto")
check("la mochila llena enseña el aviso", aviso() ~= nil)
coloca(1)
salta(30)
check("sin viaje pedido, un tirón de 30 studs no mueve la cámara", mira() < 0, mira())
fire("State", gameState({ coins = 5, bag = 25 }))
Aviso.mochila()
advance(0.5)
check("(el aviso está a la vista)", aviso() ~= nil)
coloca(1)
Hud.goFromGuide("Sell")
advance(0.4)
check("pide el viaje al servidor", viajes[1] == "Sell", table.concat(viajes, ","))
salta(30)
check("el aviso ya no tapa el puesto", aviso() == nil)
check("la cámara queda detrás del personaje, mirando al mostrador", mira() > 5, mira())
local function lejos() return (camera.CFrame.Position - (rootPart.Position + Vector3.new(0, 1.5, 0))).Magnitude end
check("y a la distancia de serie como mucho, aunque antes estuviera más lejos (josemi, punto 18)", lejos() <= 12.6, lejos())
check("el tope de zoom del jugador se le devuelve", yo.CameraMaxZoomDistance == 128, yo.CameraMaxZoomDistance)
coloca(1)
salta(30)
check("solo ese salto: el siguiente tirón no la mueve", mira() < 0, mira())

print("Mando: del mundo a los botones del aviso")
services.UserInputService.PreferredInput = Enum.PreferredInput.Gamepad
load("client/Controllers/PanelNav").start()
Aviso.mochila()
advance(0.6)
local accion
for _, d in replicated:GetDescendants() do
	if d.Name == "Accesos" and d:IsA("InputAction") then accion = d end
end
services.GuiService.SelectedObject = nil
for _, b in aviso():GetDescendants() do
	if b:IsA("GuiButton") then b.Active = true end -- de serie en Roblox; el doble lo pone en falso
end
accion.Pressed:Fire()
local elegido = services.GuiService.SelectedObject
check("cruceta abajo elige VENDER", elegido ~= nil and elegido.Name == "Vender" and elegido:IsDescendantOf(aviso()), elegido and elegido.Name)
Aviso.cerrar()
advance(0.5)
check("al cerrarlo, el mando vuelve al personaje", services.GuiService.SelectedObject == nil)

for _, e in ERRORS do
	print("  · " .. string.sub(e, 1, 500))
end
print(string.format("\n%d bien, %d mal", passed, failed))
