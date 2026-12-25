FX.pone("client/Combat/VFX", { shake = function() end })
local Effects, Fx = FX.pide("client/Controllers/Effects"), FX.pide("client/Controllers/Fx")
local Fondo, Paleta, Roca = FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxPaleta"), FX.pide("client/Controllers/FxRoca")
local Grietas, Trozos, Feel = FX.pide("client/Controllers/FxGrietas"), FX.pide("client/Controllers/FxTrozos"), FX.pide("client/Controllers/RockFeel")
Effects.start() Fx.start()
FX.avanza(8) -- se llenan las reservas
local MATERIALES = { "stone", "metal", "crystal", "ice", "lava", "cosmic" }
local function info(roca, datos)
	local i = { mio = true, fuente = "mano", mineral = "Oro", rareza = 1, grado = 1, nivel = 1, material = "stone", color = Color3.fromRGB(255, 208, 40), piedra = roca.Color,
		posicion = roca.Position + Vector3.new(0, 0.6, roca.Size.Z / 2), normal = Vector3.new(0, 0.2, 1).Unit, roca = roca, suelo = 0, alto = 4, radio = 2.5, calor = 0, golpe = 1, vida = 1, fuerza = 1, intensidad = 0.2 }
	for k, v in datos or {} do i[k] = v end
	return i
end
local function desde(n) local t = {} for i = n + 1, #FX.emitidas do table.insert(t, FX.emitidas[i]) end return t end

seccion("un minuto picando a 7 golpes por segundo: nada se crea por golpe y se respeta el presupuesto")
for tier = 1, 3 do
	local real = Feel.tier Feel.tier = function() return tier end
	local limites = Feel.limits Feel.limits = function() return ({ { scale = 0.4, chips = 24, numbers = 6, others = 45 }, { scale = 0.7, chips = 50, numbers = 10, others = 80 }, { scale = 1, chips = 90, numbers = 14, others = 130 } })[tier] end
	Feel.count = function(n) return math.max(math.floor(n * Feel.limits().scale + 0.5), 1) end
	local antes, inicio, calentado = #FX.emitidas, FX.ahora(), nil
	local maxHaces, maxTrozos = 0, 0
	for n = 0, 59 do
		local roca = FX.roca(Vector3.new(n % 5 * 7 - 14, 2, 0), 4)
		local m = MATERIALES[n % 6 + 1]
		for g = 1, 7 do
			local i = info(roca, { material = m, nivel = n % 6 + 1, grado = n % 5 + 1, golpe = g, primero = g == 1, ultimo = g == 7, vida = 1 - g / 7, debil = g == 4 })
			Effects.impact(i.posicion, i.piedra, i.color, m, i.normal, 0, 1, i)
			if g == 3 or g == 5 then Effects.stage(roca.Position + Vector3.new(0, 2, 0), i.piedra, i.color, m, g // 2, 0, Roca.con(i, "etapa", g // 2)) end
			FX.avanza(1 / 7, function() maxHaces = math.max(maxHaces, Fondo.gasto().hacesPuestos) maxTrozos = math.max(maxTrozos, Trozos.vivos()) end)
		end
		roca:Destroy()
		Effects.rockBreak(roca.Position, roca.Color, Color3.fromRGB(255, 208, 40), m, FX.raiz, n % 3 == 0, "Oro", nil, info(roca, { material = m, nivel = n % 6 + 1, grado = n % 5 + 1, posicion = roca.Position }))
		if n == 29 then calentado = FX.instancias() end
	end
	local nuevas = FX.instancias() - calentado
	ok("calidad " .. tier .. ": sin piezas nuevas en el segundo medio minuto (menos las 30 rocas)", nuevas <= 30 + 8, nuevas)
	local porSegundo, peor = {}, 0
	for _, e in desde(antes) do local s = math.floor(e.t) porSegundo[s] = (porSegundo[s] or 0) + e.n end
	for _, n in porSegundo do peor = math.max(peor, n) end
	local total, segundos = 0, 0 for _, n in porSegundo do total += n segundos += 1 end
	print(string.format("    calidad %d: %.0f partículas/s de media, %d en el peor segundo (tope %d + reserva), %d haces, %d trozos", tier, total / segundos, peor, Fondo.CUPO[tier].total, maxHaces, maxTrozos))
	ok("calidad " .. tier .. ": partículas dentro del presupuesto", peor <= Fondo.CUPO[tier].total * 2, peor)
	ok("calidad " .. tier .. ": media dentro del presupuesto", total / segundos <= Fondo.CUPO[tier].total, total / segundos)
	ok("calidad " .. tier .. ": haces dentro del tope", maxHaces <= Fondo.CUPO[tier].haces, maxHaces)
	ok("calidad " .. tier .. ": trozos dentro del tope", maxTrozos <= Feel.limits().chips, maxTrozos)
	FX.avanza(5)
	local g = Fondo.gasto()
	ok("calidad " .. tier .. ": al parar se devuelve todo", g.hacesPuestos == 0 and g.turnos == 0 and g.pasos == 0 and Trozos.vivos() == 0 and Grietas.vivas() == 0, g.hacesPuestos .. "/" .. g.turnos .. "/" .. g.pasos .. "/" .. Trozos.vivos() .. "/" .. Grietas.vivas())
	Feel.tier, Feel.limits = real, limites
end

seccion("cada material y cada hondura se distinguen por la forma, sin mirar el color")
local function huella(datos)
	FX.avanza(3)
	local n = #FX.emitidas
	local roca = FX.roca(Vector3.new(0, 2, 0), 4)
	local i = info(roca, datos) i.posicion = roca.Position
	Roca.rotura(i) FX.avanza(1)
	roca:Destroy()
	local capas = {}
	for _, e in desde(n) do capas[e.capa] = (capas[e.capa] or 0) + e.n end
	local t = {} for c, k in capas do table.insert(t, c .. (if k > 6 then "+" else "")) end table.sort(t)
	return table.concat(t, " ")
end
local vistas = {}
for nivel = 1, 6 do
	local h = huella({ nivel = nivel, material = "stone" })
	ok("hondura " .. nivel .. " no repite dibujo", vistas[h] == nil, h) vistas[h] = nivel
end
table.clear(vistas)
for _, m in MATERIALES do local h = huella({ material = m }) ok(m .. " no repite dibujo", vistas[h] == nil, h) vistas[h] = m end

seccion("la rareza suma por escalones")
local function capas(datos) local h = huella(datos) return function(c) return string.find(" " .. h .. " ", " " .. c .. "%+? ") ~= nil end end
local g1, g3, g4, g5 = capas({ grado = 1 }), capas({ grado = 3 }), capas({ grado = 4 }), capas({ grado = 5 })
ok("grado 1 sin destellos ni aros", not g1("destello") and not g1("fogonazo") and not g1("onda"))
ok("grado 3 con destello", g3("destello") and not g3("onda"))
ok("grado 4 con aro", g4("onda"))
FX.avanza(3) local antes = Fondo.gasto().hacesPuestos
local roca = FX.roca(Vector3.new(0, 2, 0), 4) Roca.rotura(info(roca, { grado = 5, posicion = roca.Position })) FX.avanza(0.1)
ok("grado 5 con columna", Fondo.gasto().hacesPuestos >= antes + 2)
FX.avanza(3)

seccion("la capa 6 junta la luz antes de romper; lo de otro jugador es más pequeño")
local n = #FX.emitidas
Roca.rotura(info(roca, { nivel = 6, posicion = roca.Position })) FX.avanza(0.08)
local solo = true for _, e in desde(n) do if e.capa ~= "junta" and e.capa ~= "onda_dentro" then solo = false end end
ok("primero solo la luz que entra", solo and #desde(n) >= 2, #desde(n))
FX.avanza(3)
local function suma(datos) FX.avanza(3) local a = #FX.emitidas Roca.rotura(info(roca, datos)) FX.avanza(1) local s = 0 for _, e in desde(a) do s += e.n end return s end
local mia, suya = suma({ posicion = roca.Position, grado = 3 }), suma({ posicion = roca.Position, grado = 3, mio = false })
ok("la de otro, menos de dos tercios", suya < mia * 0.67, suya .. " de " .. mia)
ok("la ficha no se toca", (function() local i = info(roca, {}) local copia = table.clone(i) Roca.golpe(i) Roca.etapa(i) Roca.rotura(i) for k, v in i do if copia[k] ~= v then return false end end return true end)())

seccion("sin ficha (código antiguo) también se dibuja")
FX.avanza(3) n = #FX.emitidas
Effects.impact(Vector3.new(0, 2, 2), Color3.new(0.5, 0.5, 0.5), Color3.new(1, 0.5, 0.2), "metal", Vector3.new(0, 0, 1), 0, 1.2)
Effects.stage(Vector3.new(0, 4, 0), Color3.new(0.5, 0.5, 0.5), Color3.new(1, 0.5, 0.2), "metal", 2, 0)
Effects.rockBreak(Vector3.new(0, 2, 0), Color3.new(0.5, 0.5, 0.5), Color3.new(1, 0.5, 0.2), "metal", FX.raiz, true, "Cobre", function() end)
Effects.chips(Vector3.new(0, 2, 0), Color3.new(0.5, 0.5, 0.5), Color3.new(1, 0.5, 0.2), "stone", 6, 10, { size = 0.4 })
ok("ha dibujado", #desde(n) > 6, #desde(n))
local llegan = 0
Effects.rockBreak(Vector3.new(0, 2, 0), Color3.new(0.5, 0.5, 0.5), Color3.new(1, 0.5, 0.2), "stone", FX.raiz, true, "Cobre", function() llegan += 1 end)
FX.avanza(3) ok("las gemas llegan a ti", llegan >= 4, llegan)

seccion("nada de cubos")
local cubos = 0
for _, p in workspace:GetDescendants() do
	if p:IsA("BasePart") and (p.Name == "Trozo" or p.Name == "Losa" or p.Name == "Vuelo") then
		if p.ClassName == "Part" and p.Shape == Enum.PartType.Block then cubos += 1 end
		local molde = rawget(p, "_idMalla") -- «Bisel», «Suave» y «Diamante» son cajas con las esquinas matadas
		if molde == "mBisel" or molde == "mSuave" or molde == "mDiamante" then cubos += 1 end
	end
end
ok("ningún fragmento es un cubo", cubos == 0, cubos)
