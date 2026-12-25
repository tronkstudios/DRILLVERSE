FX.pone("client/Combat/VFX", { shake = function() end })
local vende = FX.remoto("Sold")
local cifras = FX.crea("Folder", FX.jugador) cifras.Name = "leaderstats"
local monedas = FX.crea("IntValue", cifras) monedas.Name = "Monedas" monedas.Value = 100
local puerta = Instance.new("Part") puerta.Size = Vector3.new(2, 14, 26) puerta.CFrame = CFrame.new(30, 7, -20) puerta:SetAttribute("FieldId", 2) puerta.CanCollide = true puerta.Parent = workspace puerta:AddTag("FieldBarrier")
local vieja = Instance.new("Part") vieja.Size = Vector3.new(2, 14, 26) vieja.CFrame = CFrame.new(-30, 7, -20) vieja:SetAttribute("FieldId", 1) vieja.CanCollide = true vieja.Parent = workspace vieja:AddTag("FieldBarrier")
local Fx, Fondo, Venta, Hall, Vuelos, Feel = FX.pide("client/Controllers/Fx"), FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxVenta"), FX.pide("client/Controllers/FxHallazgos"), FX.pide("client/Controllers/FxVuelos"), FX.pide("client/Controllers/RockFeel")
local Picar = FX.pide("shared/PicarEventos")
Fx.start() FX.avanza(1) vieja.CanCollide = false
local function taladro(id) local t = Instance.new("Tool") t.Name = "T" .. id t:SetAttribute("DrillId", id) local h = Instance.new("Part") h.Name = "Handle" h.Size = Vector3.new(1, 1, 3) h.CFrame = CFrame.new(1, 3, 8) h.Parent = t return t end
local uno = taladro(1) uno.Parent = FX.jugador.Character FX.jugador.Character.ChildAdded:Fire(uno)
local function capas(desde) local c = {} for i = desde + 1, #FX.emitidas do local e = FX.emitidas[i] c[e.capa] = (c[e.capa] or 0) + 1 end return c end
local function mide(fn, s) local n = #FX.emitidas fn() FX.avanza(s or 3) return capas(n), #FX.emitidas - n end
FX.avanza(9)
seccion("al entrar no se celebra nada")
ok("ni la puerta que ya tenías ni el taladro que ya llevabas", #FX.emitidas == 0, #FX.emitidas)

seccion("venta")
local mesa = Instance.new("Part") mesa.Size = Vector3.new(8, 3, 3) mesa.CFrame = CFrame.new(0, 1.5, 0) mesa:SetAttribute("Shop", "Sell") mesa.Parent = workspace
local otra = Instance.new("Part") otra.CFrame = CFrame.new(3, 1, 5) otra:SetAttribute("Shop", "Drills") otra.Parent = workspace
ok("encuentra el mostrador de vender, no el de taladros", Venta.mostrador(FX.raiz) == mesa)
Venta.apunta(Color3.fromRGB(200, 80, 40)) Venta.apunta(Color3.fromRGB(80, 220, 250), "crystal")
local n = #FX.emitidas vende(100) FX.avanza(0.1) ok("tus minerales saltan", Vuelos.vivos() == 4, Vuelos.vivos())
FX.avanza(0.5) ok("y vuelven monedas", Vuelos.vivos() >= 5, Vuelos.vivos())
FX.avanza(3) local c = capas(n) ok("el puesto responde", c.fuente == 1 and c.onda == 1 and (c.aro or 0) == 1, `{c.fuente} {c.onda} {c.aro}`)
ok("una venta normal no levanta columna", Fondo.gasto().hacesPuestos == 0 and not c.copo) ok("todo ha llegado", Vuelos.vivos() == 0, Vuelos.vivos())
mide(function() vende(100) end) c = mide(function() vende(130) end) ok("una buena, estrellas", (c.copo or 0) >= 1)
n = #FX.emitidas vende(900) FX.avanza(0.5) ok("una enorme, columna", Fondo.gasto().hacesPuestos >= 2, Fondo.gasto().hacesPuestos) FX.avanza(3) ok("y se recoge", Fondo.gasto().hacesPuestos == 0 and Vuelos.vivos() == 0)
ok("sin cantidad no falla", select(2, mide(function() vende(nil) vende(0) vende("x") end)) == 0)
mesa:Destroy() c, n = mide(function() vende(300) end) ok("sin mostrador cerca también se ve", n >= 5, n)
FX.avanza(2)
local antes = FX.instancias() for i = 1, 6 do vende(200 + i * 60) FX.avanza(1.2) end FX.avanza(3) for i = 1, 6 do vende(500 + i * 60) FX.avanza(1.2) end local uso = FX.instancias() FX.avanza(3) for i = 1, 6 do vende(900 + i * 60) FX.avanza(1.2) end
ok("vender no crea instancias una vez hechas las reservas", FX.instancias() == uso, FX.instancias() - uso)
FX.avanza(4)

seccion("compras y taladro")
c, n = mide(function() monedas.Value = 40 end) ok("comprar: un aro y brasas", c.onda == 1 and c.brasa == 1 and n == 2, n)
c, n = mide(function() monedas.Value = 90 end) ok("ganar monedas no es comprar", n == 0, n)
local dos = taladro(2)
c, n = mide(function() monedas.Value = 10 uno.Parent = nil dos.Parent = FX.jugador.Character FX.jugador.Character.ChildAdded:Fire(dos) end)
ok("taladro nuevo: luz por la broca, destello y sello", (c.guino or 0) >= 4 and c.destello == 1 and c.sello == 1, `{c.guino} {c.destello} {c.sello}`) ok("sin la fiesta pequeña encima", c.onda == 1, c.onda)
c, n = mide(function() FX.jugador.Character.ChildAdded:Fire(dos) end) ok("volver a sacarlo no se celebra", n == 0, n)
c, n = mide(function() FX.jugador.Character.ChildAdded:Fire(uno) end) ok("al renacer vuelve el primero, sin fiesta", n == 0, n)
c, n = mide(function() FX.jugador.Character.ChildAdded:Fire(dos) end) ok("y volver a comprar el segundo sí se celebra", c.sello == 1, n)

seccion("parcela que se abre")
c, n = mide(function() puerta.CanCollide = false end) ok("láminas, sello y onda", (c.astilla or 0) >= 3 and c.sello == 1 and (c.onda or 0) >= 1, n)
c, n = mide(function() puerta.CanCollide = false end) ok("solo una vez", n == 0, n)
puerta.CanCollide = true FX.avanza(2) c, n = mide(function() puerta.CanCollide = false end) ok("tras renacer, otra vez", n > 4, n)
puerta.CFrame = CFrame.new(900, 7, 0) puerta.CanCollide = true FX.avanza(2) c, n = mide(function() puerta.CanCollide = false end) ok("lejos: solo a tus pies", c.sello == 1 and not c.astilla)

seccion("mochila llena")
local function premio(t) local i = { mio = true, posicion = Vector3.new(0, 2, 0), color = Color3.fromRGB(200, 80, 40), material = "stone", mejor = 1, grado = 1 } for k, v in t do i[k] = v end Picar.emitir("recompensa", i) end
c = mide(function() premio({ llena = true }) end) ok("se nota", c.aro == 1 and c.fuente == 1) c, n = mide(function() premio({ llena = true }) end) ok("una vez hasta que vendas", n == 0, n)
mide(function() vende(50) end) c = mide(function() premio({ llena = true }) end) ok("y otra después de vender", c.aro == 1)

seccion("la suerte de cada roca")
c, n = mide(function() premio({ mejor = 1 }) premio({ mejor = 2 }) end) ok("común y poco común, nada", n == 0, n)
local por = {} for m = 3, 5 do local x = #FX.emitidas premio({ mejor = m }) FX.avanza(0.15) por[m] = Vuelos.vivos() FX.avanza(3) c = capas(x) ok("llega: " .. m, c.aro == 1 and Vuelos.vivos() == 0, c.aro) end
ok("una luz más por escalón", por[3] == 1 and por[4] == 2 and por[5] == 3, `{por[3]} {por[4]} {por[5]}`)
c = mide(function() premio({ mejor = 1, brillante = true }) end) ok("brillante: abanico", (c.copo or 0) >= 3, c.copo)
seccion("hallazgos")
local function halla(tipo, t) local i = { mio = true, tipo = tipo, posicion = Vector3.new(0, 2, 0), color = Color3.fromRGB(90, 200, 255), grado = 4 } for k, v in t or {} do i[k] = v end Picar.emitir("hallazgo", i) end
for _, tipo in { "vein", "treasure", "ore", "shiny", "profundidad", "premio", "navidad", "lucky", "otro" } do c, n = mide(function() halla(tipo) end, 4) ok(tipo, n >= 2, n) end
ok("sin sitio, en ti", select(2, mide(function() halla("vein", { posicion = false, color = false, grado = false }) end, 4)) >= 2)
c = mide(function() halla("ore") premio({ mejor = 5 }) end, 4) ok("hallazgo y premio juntos: una sola fiesta", Fondo.gasto().hacesPuestos == 0 and (c.onda or 0) == 0, c.onda)
ok("sin restos", Vuelos.vivos() == 0 and Fondo.gasto().turnos == 0 and Fondo.gasto().pasos == 0)

seccion("sin personaje y con comodidad")
local cuerpo = FX.jugador.Character FX.jugador.Character = nil
ok("nadie falla sin personaje", pcall(function() vende(10) premio({ mejor = 5, llena = true }) halla("ore") FX.avanza(1) end)) FX.jugador.Character = cuerpo
FX.jugador:SetAttribute("ReducedMotion", true) FX.jugador:SetAttribute("ReducedFlashes", true) FX.avanza(1)
n = #FX.emitidas vende(9000) premio({ mejor = 5 }) halla("treasure") FX.avanza(0.4) ok("sin vuelos", Vuelos.vivos() == 0, Vuelos.vivos()) FX.avanza(3)
c = capas(n) ok("ni ondas ni destellos", not c.onda and not c.aro and not c.destello and not c.fogonazo) ok("pero se nota", (c.guino or 0) >= 1, c.guino)
FX.jugador:SetAttribute("ReducedMotion", nil) FX.jugador:SetAttribute("ReducedFlashes", nil) FX.avanza(1)

seccion("el golpe del meca no se dibuja dos veces")
local Effects, Roca = FX.pide("client/Controllers/Effects"), FX.pide("client/Controllers/FxRoca")
local roca = FX.roca(Vector3.new(0, 2, 0), 5, { atributos = { FieldId = 1, RockId = "Cobre", HP = 50, MaxHP = 100, Radius = 2.5, Height = 5 } })
local ficha = Picar.fichaGolpe(roca, Vector3.new(0, 3, 2.5), Vector3.new(0, 0, 1), { fuente = "meca", mio = true, fuerza = 1.6 })
local _, sola = mide(function() Roca.golpe(ficha) end, 1)
local otraFicha = table.clone(ficha)
local _, doble = mide(function() Effects.impact(otraFicha.posicion, otraFicha.piedra, otraFicha.color, otraFicha.material, otraFicha.normal, 0, 1.6, otraFicha) Picar.emitir("impacto", otraFicha) end, 1)
ok("una vez", doble <= sola + 1 and doble >= 1, `{sola} {doble}`)
