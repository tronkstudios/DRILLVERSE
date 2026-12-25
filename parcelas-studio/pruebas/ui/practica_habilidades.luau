-- La ventana de habilidades en todas las pantallas: cabe entera, nada se pisa, todo se toca con el dedo y los textos se
-- leen, también los avisos del servidor y los precios más largos. Se ejecuta como hud:practica_habilidades.
os = setmetatable({ clock = function() return clock end }, { __index = os })
game.ReplicatedStorage = replicated
boot(false, Vector2.new(1280, 720))
fire("QuestState", questState)
fire("State", gameState())
local PANTALLAS = table.clone(SCREENS)
table.insert(PANTALLAS, { name = "tele con mando 1920x1080", size = Vector2.new(1920, 1080), touch = false })
table.insert(PANTALLAS, { name = "móvil 705x338", size = Vector2.new(705, 338), touch = true })
table.insert(PANTALLAS, { name = "móvil 844x390", size = Vector2.new(844, 390), touch = true })
table.insert(PANTALLAS, { name = "móvil vertical 360x696", size = Vector2.new(360, 696), touch = true })
local yo = game:GetService("Players").LocalPlayer
local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
local remoto = make("RemoteFunction")
remoto.Name, remoto.Parent = "PracticaHabilidades", remotes
local contesta = nil
I.InvokeServer = function(o) if o.Name == "PracticaHabilidades" then return table.unpack(contesta) end end
local datos = yo:FindFirstChild("leaderstats") or make("Folder")
datos.Name, datos.Parent = "leaderstats", yo
local dinero = datos:FindFirstChild("Monedas") or make("NumberValue")
dinero.Name, dinero.Value, dinero.Parent = "Monedas", 0, datos
local Tienda = load("client/Controllers/PracticaTienda")
local Lista = load("shared/Config/PracticaHabilidades")
local tu = { id = "Quake" }
function tu:lleva(id) self.id = id end
yo:SetAttribute("HabilidadesMias", "Quake")
yo:SetAttribute("HabilidadPuesta", "Quake")
Tienda.start(tu)
Tienda.alterna()
local gui = playerGui:FindFirstChild("PracticaHabilidades")
local marco = gui:FindFirstChild("Ventana")

-- La letra más grande con la que un texto cabe en su caja (Roblox encoge hasta que cabe).
local function letra(label, w, h)
	local text, tope = tostring(label.Text), label:FindFirstChildOfClass("UITextSizeConstraint")
	local n, larga = utf8.len(text) or #text, 0
	for palabra in string.gmatch(text, "%S+") do larga = math.max(larga, utf8.len(palabra) or #palabra) end
	for size = (if tope then tope.MaxTextSize else 30), 6, -1 do
		local por = math.max(1, math.floor(w / (size * 0.56)))
		if larga <= por and math.ceil(n / por) * size * 1.15 <= h then return size end
	end
	return 5
end
local function texto(b) for _, o in b:GetDescendants() do if o.ClassName == "TextLabel" and o.Text ~= "" then return o end end end
local AVISOS = {
	"Tu compra se está guardando. No la pagues otra vez: aparecerá aquí", "No se ha podido guardar. No has pagado nada: prueba otra vez", "Se está guardando tu partida. No has pagado nada: prueba otra vez", "Espera: se está guardando tu compra. Después podrás cambiar",
	"No ha contestado. No la pagues otra vez: si se compró, aparecerá aquí", "El precio ha cambiado: ahora son 400K. Pulsa otra vez si lo quieres", "Te faltan 399.99K monedas",
}
local PIEZAS = { "Titulo", "Monedas", "Cerrar", "Frase", "Probar", "Comprar" }
for _, def in Lista.LISTA do table.insert(PIEZAS, def.id) end
for _, screen in PANTALLAS do
	setInput(screen.touch)
	setScreen(screen.size)
	gui.AbsoluteSize = screen.size
	advance(0.5)
	local peor, cual, mal = 99, "", {}
	local function mira(label, que)
		local _, _, w, h = real(label)
		local size = letra(label, w, h)
		if size < peor then peor, cual = size, que .. " «" .. label.Text .. "» en " .. math.floor(w) .. "x" .. math.floor(h) end
	end
	local vueltas = 0
	for _, saldo in { 0, 1e6, 987654321 } do
		dinero.Value = saldo
		for _, mias in { "Quake", "Quake,Charge,Whirl,Chain,Laser,Giga" } do
			yo:SetAttribute("HabilidadesMias", mias)
			for i, def in Lista.LISTA do
				marco:FindFirstChild(def.id).Activated:Fire()
				tu.id = if i % 2 == 0 then def.id else "Quake"
				for a = 0, if mias == "Quake" and i > 1 then #AVISOS else 0 do
					if a > 0 then
						contesta = { false, AVISOS[a], { motivo = "error" } }
						task.spawn(function() marco.Comprar.Activated:Fire() end)
						advance(4.2) -- y se suelta el freno
						check(screen.name .. ": se ve el aviso " .. a, marco.Frase.Text == AVISOS[a], marco.Frase.Text)
					end
					vueltas += 1
					local cajas = {}
					for _, nombre in PIEZAS do
						local o = marco:FindFirstChild(nombre)
						if nombre == "Monedas" and o.ClassName == "TextLabel" then o = o.Parent end
						if o.Visible then
							local x, y, w, h = real(o)
							cajas[nombre] = { x, y, w, h }
							if o.ClassName == "TextButton" and (w < 44 or h < 44) then mal[nombre .. string.format(" se toca mal: %dx%d", w, h)] = true end
							if x < -0.5 or y < -0.5 or x + w > screen.size.X + 0.5 or y + h > screen.size.Y + 0.5 then mal[nombre .. string.format(" se sale (%d,%d %dx%d)", x, y, w, h)] = true end
						end
					end
					for n1, c in cajas do
						for n2, d in cajas do
							if n1 < n2 and c[1] + 0.5 < d[1] + d[3] and d[1] + 0.5 < c[1] + c[3] and c[2] + 0.5 < d[2] + d[4] and d[2] + 0.5 < c[2] + c[4] then mal[n1 .. " pisa " .. n2] = true end
						end
					end
					mira(marco.Frase, "frase")
					mira(texto(marco.Comprar), "botón")
					if marco.Probar.Visible then mira(texto(marco.Probar), "probar") end
					mira(marco.Titulo, "título")
					for _, d2 in Lista.LISTA do
						mira(marco:FindFirstChild(d2.id).Nombre, "nombre")
						mira(marco:FindFirstChild(d2.id).Estado, "estado")
					end
				end
			end
		end
	end
	local _, _, mw, mh = real(marco)
	local lista = {}
	for que in mal do table.insert(lista, que) end
	check(screen.name .. ": cabe, no se pisa y se toca", #lista == 0, table.concat(lista, " | "))
	check(screen.name .. ": los textos se leen (12 px o más)", peor >= 12, peor .. " " .. cual)
	print(string.format("%-46s ventana %dx%d, letra más pequeña %d (%s)", screen.name, mw, mh, peor, cual))
end
for _, e in ERRORS do print("  · " .. string.sub(e, 1, 300)) end
check("sin errores", #ERRORS == 0, tostring(#ERRORS))
print(string.format("\n%d comprobaciones bien, %d mal", passed, failed))
if failed > 0 then error("hay fallos") end
