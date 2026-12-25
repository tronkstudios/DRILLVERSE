-- Tarjeta de hallazgo (RevealController) con lo de la colección: la muestra única sale con su nombre y su modelo, y la
-- zona completa con su rótulo. Lo de siempre (mineral nuevo) no cambia.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local hechos = {}
STUBS["shared/VitrinaModelo"] = function()
	return { muestra = function(id) table.insert(hechos, id) local m = make("Model") make("Part").Parent = m return m end }
end
STUBS["client/Controllers/HotbarController"] = function()
	return { metrics = function() return { compact = false, prizeWidth = 500, prizes = 200 } end }
end
local remoto = make("RemoteEvent")
remoto.Name = "Reveal"
remoto.Parent = remotesFolder
setScreen(Vector2.new(1366, 768))
local Reveal = load("client/Controllers/RevealController")
Reveal.start()
flush()
local function tarjeta()
	local holder = playerGui:FindFirstChild("Revelacion"):FindFirstChild("Holder")
	return holder:FindFirstChild("Hallazgo")
end
local function letra(nombre)
	local card = tarjeta()
	for _, d in if card then card:GetDescendants() else {} do
		if d.Name == nombre and d.__props.ClassName == "TextLabel" then return d.Text end
	end
	return nil
end
local function hayModelo()
	for _, d in tarjeta():GetDescendants() do
		if d.__props.ClassName == "ViewportFrame" then return true end
	end
	return false
end
remoto.OnClientEvent:Fire({ kind = "muestra", rarity = 5, ore = "Trébol de piedra", color = Color3.new(1, 1, 1), title = "Trébol de piedra", text = "Lúcela desde la Mochila, en COLECCIÓN" })
advance(0.3)
check("rótulo de muestra única", letra("Categoria") == "MUESTRA ÚNICA", tostring(letra("Categoria")))
check("con su nombre y dónde verla", letra("Titulo") == "Trébol de piedra" and letra("Detalle") == "Lúcela desde la Mochila, en COLECCIÓN", tostring(letra("Titulo")) .. " / " .. tostring(letra("Detalle")))
check("y su modelo en 3D", #hechos == 1 and hechos[1] == "Trébol de piedra" and hayModelo())
advance(16)
remoto.OnClientEvent:Fire({ kind = "zona", rarity = 5, color = Color3.new(1, 1, 1), title = "Pradera Pedrusca", text = "Tienes sus 16 muestras" })
advance(0.3)
check("rótulo de zona completa", letra("Categoria") == "ZONA COMPLETA" and letra("Titulo") == "Pradera Pedrusca", tostring(letra("Categoria")))
check("sin montar otro modelo", #hechos == 1)
advance(16)
remoto.OnClientEvent:Fire({ kind = "ore", rarity = 2, ore = "Cobre", title = "¡Nuevo: Cobre!", text = "Mineral descubierto" })
advance(0.3)
check("un mineral nuevo sale como siempre", letra("Categoria") == "NUEVO MINERAL" and letra("Titulo") == "Cobre" and #hechos == 1, tostring(letra("Categoria")))
advance(16)
for kind, rotulo in { explora = "LUGAR DESCUBIERTO", profundidad = "RÉCORD" } do -- los mandan Exploración y Minerales
	remoto.OnClientEvent:Fire({ kind = kind, rarity = 3, title = "Prueba", text = "Texto" })
	advance(0.3)
	check("rótulo de " .. kind, letra("Categoria") == rotulo, tostring(letra("Categoria")))
	advance(16)
end
print(string.format("%d bien, %d mal", passed, failed))
if failed > 0 then error("hay pruebas que fallan", 0) end
