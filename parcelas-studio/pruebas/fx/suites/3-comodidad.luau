FX.pone("client/Combat/VFX", { shake = function() SACUDE = (SACUDE or 0) + 1 end })
local Effects, Fx = FX.pide("client/Controllers/Effects"), FX.pide("client/Controllers/Fx")
local Fondo, Roca, Minas = FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxRoca"), FX.pide("client/Controllers/FxMinas")
Effects.start() Fx.start() FX.avanza(8)
local function capasDe(fn) FX.avanza(3) local n = #FX.emitidas fn() FX.avanza(2.5) local t = {} for i = n + 1, #FX.emitidas do t[FX.emitidas[i].capa] = true end return t end
local roca = FX.roca(Vector3.new(0, 2, 0), 4)
local function todo()
	for nivel = 1, 6 do
		local i = { mio = true, fuente = "mano", mineral = "Oro", rareza = 5, grado = 5, nivel = nivel, material = "crystal", color = Color3.fromRGB(255, 208, 40), piedra = roca.Color, posicion = roca.Position, normal = Vector3.zAxis, roca = roca, suelo = 0, radio = 2.5, calor = 1, golpe = 1, vida = 0.5, fuerza = 1, primero = true, debil = true, ultimo = true, etapa = 3 }
		Roca.golpe(i) Roca.etapa(i) Roca.rotura(i) FX.avanza(0.7)
	end
	for nombre in Fx.SUELTOS do Fx.lanza(nombre, Vector3.new(0, 1, 0), { mio = true, grado = 6 }) FX.avanza(0.5) end
end
local function luces() local n = 0 for _, l in workspace.Terrain:GetDescendants() do if l.ClassName == "PointLight" and l.Enabled then n += 1 end end return n end

seccion("reducir destellos")
FX.jugador:SetAttribute("ReducedFlashes", true)
local vistas, encendidas = nil, 0
vistas = capasDe(function() todo() encendidas = luces() end)
ok("sin fogonazos ni destellos bruscos", not vistas.fogonazo and not vistas.destello)
ok("con su versión tranquila", vistas.halo and vistas.guino)
ok("sin luces que se encienden", encendidas == 0, encendidas)
ok("el aro se queda", vistas.onda == true)
FX.jugador:SetAttribute("ReducedFlashes", nil)

seccion("reducir movimiento")
FX.jugador:SetAttribute("ReducedMotion", true)
SACUDE = 0
vistas = capasDe(function() todo() Minas.quiebra(Vector3.zero, { radio = 30 }) end)
for _, c in { "onda", "aro", "onda_polvo", "onda_dentro", "junta", "fogonazo", "destello" } do ok("sin " .. c, not vistas[c]) end
local losas = 0 for _, p in workspace:GetDescendants() do if p.Name == "Losa" and p.Transparency < 1 then losas += 1 end end
ok("sin losas volando", losas == 0, losas)
ok("sin sacudida", SACUDE == 0, SACUDE)
local n = 0 for _ in vistas do n += 1 end ok("pero algo se ve", n >= 6, n)
FX.jugador:SetAttribute("ReducedMotion", nil)

seccion("con todo encendido, como mucho tres fogonazos por segundo")
FX.avanza(3) local antes = #FX.emitidas
for _ = 1, 40 do Roca.rotura({ mio = true, fuente = "mano", mineral = "Oro", rareza = 5, grado = 5, nivel = 1, material = "stone", color = Color3.new(1, 0.8, 0.2), piedra = roca.Color, posicion = roca.Position, roca = roca, suelo = 0, radio = 2.5, calor = 1 }) FX.avanza(0.1) end
local peor = 0
for i = antes + 1, #FX.emitidas do local e = FX.emitidas[i] if e.capa == "fogonazo" then local k = 0 for j = antes + 1, #FX.emitidas do local o = FX.emitidas[j] if o.capa == "fogonazo" and o.t >= e.t and o.t < e.t + 1 then k += 1 end end peor = math.max(peor, k) end end
ok("tres por segundo", peor <= 3 and peor > 0, peor)
