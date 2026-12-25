-- Ventana Misiones (QuestController), con el código real: cerrarla de cualquier manera deja picar otra vez.
os = setmetatable({ clock = function() return clock end }, { __index = os })
services.ProximityPromptService = { PromptTriggered = newSignal() }
for _, name in { "CrateOpening", "NpcAnimator", "Babble" } do
	STUBS["client/Controllers/" .. name] = function()
		return { start = function() end, stopTalking = function() end, startTalking = function() end, find = function() end, talk = function() end, say = function() end, stop = function() end }
	end
	moduleFor("client/Controllers/" .. name)
end
STUBS["client/Controllers/GuideController"] = function() return {} end
moduleFor("client/Controllers/GuideController")
local function remote(name)
	local r = remotesFolder:FindFirstChild(name) or make("RemoteEvent")
	r.Name = name
	r.Parent = remotesFolder
	return r
end
local questState, questDialog = remote("QuestState"), remote("QuestDialog")
remote("LevelUp")
setScreen(Vector2.new(1366, 768))
load("client/Controllers/QuestController").start()
advance(0.2)

local function estado(npcs)
	return { npcs = npcs, zones = 1, tuercas = 40, used = 1, slots = 3, level = 2, xp = 5, xpNeed = 40, missions = {}, boardLevels = {} }
end
questState.OnClientEvent:Fire(estado({
	Bujia = { status = "active", step = 5, total = 10, text = "Abre el Bosque de Setas", progress = 0, goal = 2, reward = { crate = "Chatarra" } },
	Chispa = { status = "new" },
}))
advance(0.2)

local screen = player.PlayerGui:FindFirstChild("DrillverseMisiones")
local panel, lista
for _, d in screen:GetDescendants() do
	if d.ClassName == "ScrollingFrame" then
		lista, panel = d, d.Parent
	end
end
local function abre()
	player:SetAttribute("AbrirMisiones", (player:GetAttribute("AbrirMisiones") or 0) + 1)
	advance(0.5)
end
local function boton()
	for _, d in panel:GetDescendants() do
		if d:IsA("GuiButton") and not d:IsDescendantOf(lista) then
			return d
		end
	end
	return nil
end

print("Abrir y cerrar")
abre()
check("se abre y se apunta", panel.Visible and player:GetAttribute("OpenPanel") == "Misiones")
boton().Activated:Fire()
advance(0.6)
check("con la X se cierra", not panel.Visible)
check("y se puede volver a picar", player:GetAttribute("OpenPanel") == nil, tostring(player:GetAttribute("OpenPanel")))
abre()
questDialog.OnClientEvent:Fire("Bujia", { "¡Hola!" })
advance(0.6)
check("un diálogo la quita y suelta los controles", not panel.Visible and player:GetAttribute("OpenPanel") == nil, tostring(player:GetAttribute("OpenPanel")))
abre()
check("se puede abrir otra vez", panel.Visible and player:GetAttribute("OpenPanel") == "Misiones")
player:SetAttribute("OpenPanel", "Robots")
advance(0.6)
check("si se abre Robots, se aparta y no le quita el sitio", not panel.Visible and player:GetAttribute("OpenPanel") == "Robots", tostring(player:GetAttribute("OpenPanel")))
player:SetAttribute("OpenPanel", nil)
abre()
abre()
check("tocar la tarjeta dos veces la cierra", not panel.Visible and player:GetAttribute("OpenPanel") == nil)

print("Lista")
abre()
local filas, textos = 0, {}
for _, d in lista:GetChildren() do
	if d:IsA("GuiObject") and d.Visible then
		filas += 1
		check("fila " .. filas .. " elegible con el mando", d.Selectable == true)
		for _, t in d:GetDescendants() do
			if t:IsA("TextLabel") and t.Text ~= "" then table.insert(textos, t.Text) end
		end
	end
end
local todo = table.concat(textos, " | ")
check("dos personajes, los que están en el mapa", filas == 2, tostring(filas))
check("nombra la zona que toca", todo:find("Abre el Bosque de Setas", 1, true) ~= nil and todo:find("0 / 2", 1, true) ~= nil, todo)

print("Con mando (PanelNav de verdad)")
abre() -- la cierra
local input, guiService = services.UserInputService, services.GuiService
input.PreferredInput = Enum.PreferredInput.Gamepad
guiService.GetPropertyChangedSignal = guiService.GetPropertyChangedSignal or function() return { Connect = function() end } end
load("client/Controllers/PanelNav").start()
-- En Roblox los botones nacen con Active = true; el simulador los crea en false. Y PanelNav repasa el foco en Heartbeat.
local function activa()
	for _, d in screen:GetDescendants() do
		if d:IsA("GuiButton") then d.Active = true end
	end
end
local function late()
	for _ = 1, 4 do services.RunService.Heartbeat:Fire(0.1) end
	advance(0.1)
end
activa()
local Controls = load("client/Controllers/Controles")
local muchos = {}
for _, id in { "Bujia", "Chispa", "Azadon", "Trufa", "Percebe", "Barreno", "Lumi" } do
	muchos[id] = { status = "active", step = 1, total = 5, text = "Texto de " .. id, progress = 1, goal = 3 }
end
local grande = estado(muchos)
grande.zones = 12
questState.OnClientEvent:Fire(grande)
activa()
abre()
late()
local elegido = guiService.SelectedObject
check("al abrir, el foco entra en la ventana", elegido ~= nil and elegido:IsDescendantOf(panel), elegido and elegido.Name)
check("con la ventana abierta no se pica", Controls.foot() == false)
local ultima
for _, d in lista:GetChildren() do
	if d:IsA("GuiButton") and d.Visible and (not ultima or d.LayoutOrder > ultima.LayoutOrder) then
		ultima = d
	end
end
check("la última fila es un botón", ultima ~= nil)
if ultima then
	guiService.SelectedObject = ultima
	late()
	check("se queda elegida (antes PanelNav devolvía el foco a la X)", guiService.SelectedObject == ultima)
	local abajo = ultima.AbsolutePosition.Y + ultima.AbsoluteSize.Y - (lista.AbsolutePosition.Y + lista.AbsoluteSize.Y)
	local antes = lista.CanvasPosition.Y
	ultima.SelectionGained:Fire()
	check("y la lista baja hasta enseñarla", abajo <= 0 or lista.CanvasPosition.Y - antes >= abajo, string.format("sobresalía %d y ha bajado %d", abajo, lista.CanvasPosition.Y - antes))
end
boton().Activated:Fire()
advance(0.6)
check("al cerrar con la X se suelta el foco", guiService.SelectedObject == nil)
check("y con el mando también se puede picar", Controls.foot() == true, string.format("OpenPanel %s, VentanaCentro %s, PanelDeJuego %s", tostring(player:GetAttribute("OpenPanel")), tostring(player:GetAttribute("VentanaCentro")), tostring(player:GetAttribute("PanelDeJuego"))))
abre()
advance(0.3)
local cerrar = services.ContextActionService.bound and services.ContextActionService.bound.DrillverseCerrarVentana
if cerrar then
	cerrar("DrillverseCerrarVentana", Enum.UserInputState.Begin)
	advance(0.8)
	check("con B se cierra y se puede picar", not panel.Visible and Controls.foot() == true, tostring(player:GetAttribute("OpenPanel")))
end

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
