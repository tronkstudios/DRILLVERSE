-- node pruebas/correr_ui.js mio hud:mando_guia
-- Con mando, la cruceta abajo va derecha al botón que señala la guía (abajo y A), y lo que se mantenía pulsado se
-- suelta al abrir una ventana, al viajar y al montar, sin reanudarse hasta volver a pulsar (Codex, 25-12, 05:30).
-- Corren HudController, PanelNav, Controles y Spotlight de verdad. No comprueba un mando real.
os = setmetatable({ clock = function() return clock end }, { __index = os })
game.ReplicatedStorage = replicated
STUBS["shared/Talla"] = function() return { shape = function(parent) local p = make("Part"); p.Parent = parent; return p end } end
local rawIndex = I.__index
I.__index = function(self, key)
	local value = rawIndex(self, key)
	if key == "Interactable" and value == nil then
		return true
	end
	return value
end
boot(false, Vector2.new(1736, 752))
setScreen(Vector2.new(1736, 752))
advance(1)
fire("State", gameState({ coins = 5, bag = 3 }))
advance(0.5)
local Controls = load("client/Controllers/Controles")
local Spotlight = load("client/Controllers/Spotlight")
local GuiService = services.GuiService
Spotlight.start()

print("Lo mantenido se suelta")
local sueltas = 0
Controls.onCancel(function() sueltas += 1 end)
local function suelta(name, on)
	local before = sueltas
	on()
	check(name, sueltas > before, sueltas - before)
end
suelta("al abrir una ventana (OpenPanel)", function() player:SetAttribute("OpenPanel", "Drills") end)
local antes = sueltas
player:SetAttribute("OpenPanel", nil)
check("al cerrarla no hace falta soltar otra vez", sueltas == antes)
suelta("al viajar", function() player:SetAttribute("Viajando", "Hub") end)
player:SetAttribute("Viajando", nil)
suelta("al subirse al trineo", function() character:SetAttribute("Riding", true) end)
character:SetAttribute("Riding", nil)
suelta("en la vía", function() character:SetAttribute("OnRails", true) end)
character:SetAttribute("OnRails", nil)

print("Cruceta abajo, al botón que señala la guía")
services.UserInputService.PreferredInput = Enum.PreferredInput.Gamepad
load("client/Controllers/PanelNav").start()
advance(0.6)
local accion
for _, d in replicated:GetDescendants() do
	if d.Name == "Accesos" and d:IsA("InputAction") then accion = d end
end
local hud = playerGui:FindFirstChild("DrillverseHUD")
for _, b in hud:GetDescendants() do
	if b:IsA("GuiButton") then b.Active = true end -- de serie en Roblox; el doble lo pone en falso
end
GuiService.SelectedObject = nil
accion.Pressed:Fire()
check("sin guía, TALADROS como siempre", GuiService.SelectedObject ~= nil and GuiService.SelectedObject.Name == "Taladros", GuiService.SelectedObject and GuiService.SelectedObject.Name)
for key, name in { shopRobots = "Robots", viajeVender = "Vender", viajeMinas = "Minas" } do
	GuiService.SelectedObject = nil
	Spotlight.clear()
	Spotlight.show(key, "¡Aquí!", { seconds = 60 })
	accion.Pressed:Fire()
	local now = GuiService.SelectedObject
	check(key .. ": un toque y está en " .. name, now ~= nil and (now.Name == name or now.Parent.Name == name), now and now.Name)
end
Spotlight.clear()

for _, e in ERRORS do
	print("  · " .. string.sub(e, 1, 500))
end
print(string.format("\n%d bien, %d mal", passed, failed))
