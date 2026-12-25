-- Misiones en pantallas pequeñas (QA de Codex, 25-12): la letra del diálogo (9,54 px a 320 de ancho) y la X (38,5 px a
-- 568 x 220). Código real; medidas calculadas con la escala, no vistas en un móvil.
os = setmetatable({ clock = function() return clock end }, { __index = os })
services.ProximityPromptService = { PromptTriggered = newSignal() }
-- Mide como un texto real con saltos de línea: ancho medio de letra 0,52.
services.TextService = { GetTextSize = function(_, texto, tam, _, caja)
	local largo = (utf8.len(texto) or #texto) * tam * 0.52
	local lineas = math.max(1, math.ceil(largo / math.max(caja.X * 0.92, 1)))
	return Vector2.new(math.min(largo, caja.X), lineas * tam)
end }
for _, name in { "CrateOpening", "NpcAnimator", "Babble" } do
	STUBS["client/Controllers/" .. name] = function()
		return { start = function() end, stopTalking = function() end, startTalking = function() end, find = function() end, talk = function() end, say = function() end, stop = function() end }
	end
	moduleFor("client/Controllers/" .. name)
end
STUBS["client/Controllers/GuideController"] = function() return {} end
moduleFor("client/Controllers/GuideController")
for _, name in { "QuestState", "QuestDialog", "LevelUp" } do
	local r = remotesFolder:FindFirstChild(name) or make("RemoteEvent")
	r.Name, r.Parent = name, remotesFolder
end
setScreen(Vector2.new(1366, 768))
load("client/Controllers/QuestController").start()
advance(0.2)
remotesFolder.QuestState.OnClientEvent:Fire({ npcs = { Bujia = { status = "new" } }, zones = 1, tuercas = 40, used = 1, slots = 3, level = 2, xp = 5, xpNeed = 40, missions = {}, boardLevels = {} })
advance(0.2)

local LARGA = "¡Te doy la bienvenida a Drillverse! Aquí cada roca esconde algo. Ayúdame y te doy robots."
local screen = player.PlayerGui:FindFirstChild("DrillverseMisiones")
local function escala(objeto)
	local total = 1
	while objeto and objeto ~= screen do
		local zoom = objeto:FindFirstChildOfClass("UIScale")
		total *= if zoom then zoom.Scale else 1
		objeto = objeto.Parent
	end
	return total
end
local function letrero(texto)
	for _, d in screen:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == texto then return d end
	end
	return nil
end
for _, s in { { 320, 568 }, { 320, 480 }, { 360, 800 }, { 375, 667 }, { 568, 220 }, { 568, 320 }, { 800, 360 }, { 1366, 768 } } do
	setScreen(Vector2.new(s[1], s[2]))
	advance(0.1)
	local nombre = s[1] .. "x" .. s[2]
	remotesFolder.QuestDialog.OnClientEvent:Fire("Bujia", { LARGA, "¡Hola!" })
	advance(8)
	local texto = letrero(LARGA)
	local caja = texto and texto.Parent
	check(nombre .. ": habla", caja ~= nil and caja.Visible)
	if caja then
		local zoom = escala(texto)
		check(nombre .. ": letra legible", texto.TextSize * zoom >= 13.9, string.format("%.2f px", texto.TextSize * zoom))
		check(nombre .. ": la caja cabe de ancho", caja.Size.X.Offset * zoom <= s[1] - 16, string.format("%.0f", caja.Size.X.Offset * zoom))
		local alto = (caja.Size.Y.Offset + 26) * zoom + 18 -- con la pestaña del nombre
		check(nombre .. ": y de alto", alto <= s[2], string.format("%.0f", alto))
		local ancho = caja.Size.X.Offset + texto.Size.X.Offset
		local pide = services.TextService:GetTextSize(LARGA, texto.TextSize, nil, Vector2.new(ancho, 2000)).Y * texto.LineHeight
		check(nombre .. ": se lee entera", pide <= caja.Size.Y.Offset + texto.Size.Y.Offset, string.format("pide %.0f y hay %.0f", pide, caja.Size.Y.Offset + texto.Size.Y.Offset))
		local retrato = caja:FindFirstChildWhichIsA("ViewportFrame", true).Parent
		check(nombre .. ": no pisa el retrato", texto.Position.X.Offset >= retrato.Position.X.Offset + retrato.Size.X.Offset + 8 and retrato.Position.Y.Offset + retrato.Size.Y.Offset <= caja.Size.Y.Offset)
	end
	player:SetAttribute("AbrirMisiones", (player:GetAttribute("AbrirMisiones") or 0) + 1)
	advance(0.5)
	local cerrar = screen:FindFirstChild("Cerrar", true)
	check(nombre .. ": la X se toca con el dedo", cerrar ~= nil and cerrar.Size.X.Offset * escala(cerrar.Parent) >= 43.9, cerrar and string.format("%.1f px", cerrar.Size.X.Offset * escala(cerrar.Parent)))
	cerrar.Activated:Fire()
	advance(0.4)
end
