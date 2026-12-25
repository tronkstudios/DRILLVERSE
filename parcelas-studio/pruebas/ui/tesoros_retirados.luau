-- Tesoros retirados (josemi, 25-12): ni panel, ni probabilidades. El botón de la mochila abre ahora la COLECCIÓN y lo
-- que ya se había ganado se sigue viendo y se puede lucir.
os = setmetatable({ clock = function() return clock end }, { __index = os })
STUBS["shared/VitrinaModelo"] = function()
	local function modelo() local m = make("Model") make("Part").Parent = m return m end
	return { muestra = modelo, urna = modelo }
end
local arrancadas = 0
STUBS["client/Controllers/VitrinaController"] = function() -- se prueba aparte, en cli_vitrina.luau
	return { start = function() arrancadas += 1 end }
end
setScreen(Vector2.new(1366, 768))
for _, name in { "State", "Coleccion" } do
	local remote = make("RemoteEvent")
	remote.Name = name
	function remote:FireServer() end
	remote.Parent = remotesFolder
end
local Treasures = load("shared/Config/Treasures")
local LuckPanel = load("client/Controllers/LuckPanel")
LuckPanel.start()
flush()
remotesFolder.State.OnClientEvent:Fire({ zones = 3, multiplier = 1, luck = { rare = 5, legend = 9, found = { ["Reloj de minero"] = 2 } } })
flush()
check("el sorteo está apagado", Treasures.ON == false and Treasures.roll({ rare = 0, legend = 0, found = {} }, 1) == nil)
local button = make("TextButton")
button.Parent = newGui()
LuckPanel.aviso(button)
check("el botón de la mochila sigue ahí, sin punto rojo", button.Visible and not button.PuntoColeccion.Visible)
LuckPanel.open()
flush()
advance(0.4)
check("abre la colección y no el panel de antes", playerGui:FindFirstChild("Tesoros") == nil and playerGui.Coleccion.Coleccion.Visible)
local function textos()
	local out = {}
	for _, d in playerGui:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and shown(d) then table.insert(out, d.Text) end
	end
	return table.concat(out, " | ")
end
local todo = textos()
for _, d in playerGui.Coleccion:GetDescendants() do
	if d.Name == "VerVitrina" then d.Activated:Fire() end
end
flush()
advance(0.4)
local vitrina = textos()
check("sin «1 de cada N», ni seguros, ni porcentajes", not (todo .. vitrina):find("de cada") and not (todo .. vitrina):find("seguro en") and not (todo .. vitrina):find("%%"), todo)
check("lo ya ganado se sigue viendo", vitrina:find("Reloj de minero", 1, true) ~= nil, vitrina)
print(string.format("%d bien, %d mal", passed, failed))
if failed > 0 then error("hay pruebas que fallan", 0) end
