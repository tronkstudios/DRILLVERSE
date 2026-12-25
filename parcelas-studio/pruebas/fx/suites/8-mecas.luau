FX.pone("client/Combat/VFX", { shake = function() end })
FX.remoto("Sold")
local Fx, Fondo, Mecas, Vuelos = FX.pide("client/Controllers/Fx"), FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxMecas"), FX.pide("client/Controllers/FxVuelos")
local Eventos, Picar = FX.pide("shared/Mecha/MecaEventos"), FX.pide("shared/PicarEventos")
Fx.start() FX.avanza(10)
local function capas(desde) local c = {} for i = desde + 1, #FX.emitidas do local e = FX.emitidas[i] c[e.capa] = (c[e.capa] or 0) + 1 end return c end
local function mide(fn, s) local n = #FX.emitidas fn() FX.avanza(s or 2.5) return capas(n), #FX.emitidas - n end
local aqui = Vector3.new(0, 0, 0)
local function info(t) local i = { jugador = FX.jugador, mio = true, id = 1, posicion = aqui, escala = 1 } for k, v in t or {} do i[k] = v end return i end
seccion("todo lo del contrato se atiende y se dibuja")
for _, e in { "hangar_compra", "montaje_pieza", "montaje_listo", "meca_equipar", "meca_pintar", "meca_llegada", "meca_arranque", "meca_guardar", "meca_paso", "meca_onda", "meca_rotura", "meca_habilidad_lista", "meca_mochila_llena" } do
	ok("atiendo " .. e, Eventos.atendido("efectos", e))
	local _, n = mide(function() Eventos.emitir(e, info({ grupo = "brazos", indice = 1, total = 6, pie = "L", radio = 12, rocas = { Vector3.new(4, 1, 0), Vector3.new(-6, 1, 2) }, pintura = 2, segundos = 3, precio = 500 })) end)
	ok("se ve " .. e, n >= 1, n)
end
ok("sonido y tutorial siguen con lo suyo", not Eventos.atendido("sonido", "meca_golpe") and not Eventos.atendido("efectos", "hangar_abrir"))
seccion("las ocho habilidades, cada una distinta")
local firmas = {}
for _, clave in { "Embestida", "Pisoton", "Lanza", "Erupcion", "Salva", "Helice", "AgujeroNegro", "GigaFin" } do
	local pico = 0 local n = #FX.emitidas
	Eventos.emitir("meca_habilidad", info({ clave = clave, origen = aqui, direccion = Vector3.new(0, 0, -1), alcance = 18, rocas = { Vector3.new(3, 1, -9), Vector3.new(-4, 1, -12) } }))
	FX.avanza(3, function() pico = math.max(pico, Fondo.gasto().hacesPuestos) end)
	local c = capas(n) local claves = {} for k in c do table.insert(claves, k) end table.sort(claves) local f = table.concat(claves, "+") .. (if pico > 0 then "+haces" else "")
	local suma = 0 for i = n + 1, #FX.emitidas do suma += FX.emitidas[i].n end
	print(string.format("    %-13s %3d partículas, %2d haces: %s", clave, suma, pico, f))
	ok("se ve " .. clave, #FX.emitidas - n >= 4, #FX.emitidas - n) ok("no se parece a otra: " .. clave, firmas[f] == nil, firmas[f]) firmas[f] = clave
	ok("recoge " .. clave, Fondo.gasto().hacesPuestos == 0 and Fondo.gasto().pasos == 0 and Fondo.gasto().turnos == 0 and Vuelos.vivos() == 0)
end
ok("una clave nueva no falla", select(2, mide(function() Eventos.emitir("meca_habilidad", info({ clave = "Rara", origen = aqui, direccion = Vector3.zero, alcance = 0 / 1 })) end)) >= 1)
ok("sin datos no falla", pcall(function() for e in Mecas.EVENTOS do Eventos.emitir(e, {}) Eventos.emitir(e, { posicion = "x", rocas = 3, escala = "y", direccion = 1 }) end FX.avanza(3) end))
seccion("el golpe, una sola vez")
local roca = FX.roca(Vector3.new(0, 2, 0), 5, { atributos = { FieldId = 1, RockId = "Cobre", HP = 50, MaxHP = 100, Radius = 2.5, Height = 5 } })
local golpe = info({ roca = roca, posicion = Vector3.new(0, 3, 2.5), normal = Vector3.new(0, 0, 1), color = Color3.fromRGB(214, 120, 60), rareza = 2, vida = 0.5 })
local _, solo = mide(function() Eventos.emitir("meca_golpe", golpe) end, 1) ok("sin PicarEventos lo pinto yo", solo >= 2, solo)
local _, uno = mide(function() Picar.golpe(roca, golpe.posicion, golpe.normal, { fuente = "meca", fuerza = 1.7, mio = true }) end, 1)
local _, dos = mide(function() Eventos.emitir("meca_golpe", golpe) Picar.golpe(roca, golpe.posicion, golpe.normal, { fuente = "meca", fuerza = 1.7, mio = true }) end, 1)
local _, tres = mide(function() Picar.golpe(roca, golpe.posicion, golpe.normal, { fuente = "meca", fuerza = 1.7, mio = true }) Eventos.emitir("meca_golpe", golpe) end, 1)
ok("con los dos avisos, en cualquier orden, uno", dos <= uno + 1 and tres <= uno + 1, `{uno} {dos} {tres}`)
seccion("los de otros no mandan")
local otro = FX.crea("Player") otro.Name = "Otro"
local _, mia = mide(function() Eventos.emitir("meca_llegada", info()) end) local _, suya = mide(function() Eventos.emitir("meca_llegada", info({ mio = false, jugador = otro, posicion = Vector3.new(6, 0, -6) })) end)
ok("se ve algo menos", suya >= 1 and suya <= mia, `{mia} {suya}`)
ok("lejos, nada", select(2, mide(function() Eventos.emitir("meca_llegada", info({ mio = false, posicion = Vector3.new(0, 0, -400) })) Eventos.emitir("meca_paso", info({ posicion = Vector3.new(0, 0, -80) })) end)) == 0)
seccion("gasto de un meca andando y picando a la vez")
local n, suma = #FX.emitidas, 0 local antes
FX.avanza(6, function(t) local f = math.floor(t * 60 + 0.5) if f == 240 then antes = FX.instancias() end if f % 24 == 0 then Eventos.emitir("meca_paso", info({ pie = "L" })) end if f % 15 == 0 then Picar.golpe(roca, golpe.posicion, golpe.normal, { fuente = "meca", fuerza = 1.7, mio = true }) end if f % 90 == 0 then Eventos.emitir("meca_onda", info({ radio = 12, rocas = { Vector3.new(4, 1, 0) } })) end end)
for i = n + 1, #FX.emitidas do suma += FX.emitidas[i].n end
print(string.format("    %.0f partículas/s", suma / 6)) ok("dentro del presupuesto", suma / 6 <= Fondo.CUPO[FX.pide("client/Controllers/RockFeel").tier()].total, suma / 6) ok("sin crear instancias", FX.instancias() == antes, FX.instancias() - antes)
seccion("comodidad")
FX.jugador:SetAttribute("ReducedMotion", true) FX.jugador:SetAttribute("ReducedFlashes", true) FX.avanza(1)
local c = mide(function() for _, clave in { "GigaFin", "Lanza", "AgujeroNegro", "Pisoton" } do Eventos.emitir("meca_habilidad", info({ clave = clave, origen = aqui, direccion = Vector3.new(0, 0, -1), alcance = 18 })) end Eventos.emitir("montaje_listo", info()) end, 4)
ok("ni barridos ni fogonazos", not c.onda and not c.aro and not c.onda_polvo and not c.fogonazo and not c.destello) ok("pero se ven", next(c) ~= nil)
