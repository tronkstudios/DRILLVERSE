SACUDE = 0
FUERZAS = {}
FX.pone("client/Combat/VFX", { shake = function(f, t) SACUDE += 1 table.insert(FUERZAS, f) end })
local Effects, Fx = FX.pide("client/Controllers/Effects"), FX.pide("client/Controllers/Fx")
local Fondo, Minas = FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxMinas")
local Capa = FX.pide("shared/CapaEventos")
Effects.start() Fx.start() FX.avanza(10)
ok("me ocupo del suelo roto", Capa.atendido("efectos", "suelo_roto"))
local function losas() local v = {} for _, p in workspace:GetDescendants() do if p.Name == "Losa" and p.Transparency < 1 then table.insert(v, p) end end return v end
local function info(nivel, destino) return { parcela = 1, nivel = nivel, destino = destino, centro = Vector3.zero, medio = Vector3.new(50, 1, 50), suelo = -12, caida = 12, dura = 0.9, dentro = true, mio = true } end
seccion("una bajada entera")
local n = #FX.emitidas
Capa.lanzar("capa_agotada", info(1, 2))
FX.avanza(0.3) ok("el suelo se raja", Fondo.gasto().hacesPuestos >= 8, Fondo.gasto().hacesPuestos)
ok("todavía sin losas", #losas() == 0)
FX.avanza(0.6)
Capa.lanzar("suelo_roto", info(1, 2)) FX.avanza(1 / 60)
local v = losas() local lados = FX.pide("client/Controllers/RockFeel").tier() + 2 ok("losas en su sitio", #v == lados * lados, #v)
local cubre = 0 for _, p in v do cubre += p.Size.X * p.Size.Z end ok("cubren el hueco", cubre > 100 * 100, cubre)
local bajas = 0 FX.avanza(0.35) for _, p in losas() do if p.Position.Y < -4 then bajas += 1 end end
ok("las del centro caen antes que las del borde", bajas >= 3 and bajas < #v, bajas)
ok("una sacudida", SACUDE == 1, SACUDE)
FX.suelo(-12) FX.raiz.CFrame = CFrame.new(0, -9, 0)
for i = 1, 12 do local r = FX.roca(Vector3.new(i * 3 - 18, -10, 6), 4, { atributos = { FieldId = 1, Fila = 2, RockId = if i % 4 == 0 then "Oro" else "Piedra" } }) end
Capa.lanzar("capa_llegada", info(2, 2)) Capa.lanzar("capa_lista", info(2, 2))
FX.avanza(2.5) ok("no queda ninguna losa a la vista", #losas() == 0, #losas())
local g = Fondo.gasto() ok("todo devuelto", g.hacesPuestos == 0 and g.turnos == 0 and g.pasos == 0)
local puf = 0 for i = n + 1, #FX.emitidas do if FX.emitidas[i].capa == "polvo" then puf += 1 end end ok("las rocas brotan con polvo", puf >= 8, puf)
seccion("última capa, mina ajena y casos raros")
n = #FX.emitidas Capa.lanzar("capa_agotada", info(6, 6)) FX.avanza(0.3) ok("la última capa no se raja", Fondo.gasto().hacesPuestos == 0)
Capa.lanzar("capa_fondo", info(6, 6)) FX.avanza(1.5) ok("sello dorado en el fondo", (function() for i = n + 1, #FX.emitidas do if FX.emitidas[i].capa == "sello" then return true end end return false end)())
local ajena = info(2, 3) ajena.dentro, ajena.mio, ajena.centro = false, false, Vector3.new(900, 0, 0)
n = #FX.emitidas SACUDE = 0 Capa.lanzar("capa_agotada", ajena) Capa.lanzar("suelo_roto", ajena) Capa.lanzar("capa_lista", ajena) FX.avanza(2)
ok("una mina lejana no dibuja ni sacude", #FX.emitidas == n and SACUDE == 0 and #losas() == 0, #FX.emitidas - n)
Capa.lanzar("capa_reinicio", info(1, 1)) FX.avanza(1)
for i = 1, 5 do Capa.lanzar("suelo_roto", info(i, i + 1)) FX.avanza(0.2) end FX.avanza(4)
ok("cinco bajadas seguidas no dejan restos", #losas() == 0 and Fondo.gasto().pasos == 0)
ok("parcela que no existe", pcall(function() local x = info(1, 2) x.parcela = 99 Capa.lanzar("capa_agotada", x) Capa.lanzar("suelo_roto", x) FX.avanza(2) end))
seccion("desde Fx.lanza")
ok("quiebra con aviso", Fx.lanza("quiebra", Vector3.new(0, -12, 0), { radio = 10, dura = 0.5, color = Color3.new(1, 0, 0) }) == true)
FX.avanza(0.55) ok("losas del tamaño pedido", (function() for _, p in losas() do if math.abs(p.Position.X) > 14 then return false end end return #losas() > 0 end)())
FX.avanza(3) ok("y se recogen", #losas() == 0)
seccion("lo que vio Codex: solo brotan las rocas de la fila, y la orilla no tiembla como el pozo")
FX.avanza(4) FX.suelo(0)
for _, p in FX.servicio("CollectionService"):GetTagged("Rock") do p:Destroy() end
FX.raiz.CFrame = CFrame.new(0, 3, 0)
FX.roca(Vector3.new(4, 2, 4), 4, { atributos = { FieldId = 1, Fila = 3, RockId = "Piedra" } })
FX.roca(Vector3.new(-4, 2, 4), 4, { atributos = { FieldId = 1, RockId = "Piedra", Temporal = true } })
FX.roca(Vector3.new(4, 2, -4), 4, { atributos = { FieldId = 1, RockId = "Prisma", PrismaOwner = 99 } })
FX.roca(Vector3.new(-4, 2, -4), 4, { atributos = { FieldId = 1, Fila = 2, RockId = "Piedra" } })
n = #FX.emitidas local quieta = info(3, 3) quieta.centro = Vector3.zero
Capa.lanzar("capa_lista", quieta) FX.avanza(1)
local brotes = 0 for i = n + 1, #FX.emitidas do if FX.emitidas[i].capa == "polvo" then brotes += 1 end end
ok("una roca de fila junto a una temporal, un Prisma ajeno y una de otra capa: un brote", brotes == 1, brotes)
FX.avanza(2) n = #FX.emitidas Capa.lanzar("capa_fondo", quieta) Capa.lanzar("capa_lista", quieta) FX.avanza(1)
brotes = 0 for i = n + 1, #FX.emitidas do if FX.emitidas[i].capa == "polvo" then brotes += 1 end end
ok("en el fondo, los dos avisos juntos brotan una vez", brotes == 1, brotes)
local function tiembla(donde, mio) FX.avanza(3) FX.raiz.CFrame = CFrame.new(donde) table.clear(FUERZAS) local i = info(1, 2) i.mio = mio Capa.lanzar("suelo_roto", i) FX.avanza(0.1) return FUERZAS[1] or 0 end
local dentro, borde, orilla, lejos, abajo = tiembla(Vector3.new(10, 3, 10), true), tiembla(Vector3.new(52, 3, 0), false), tiembla(Vector3.new(68, 3, 0), false), tiembla(Vector3.new(95, 3, 0), false), tiembla(Vector3.new(60, -57, -60), false)
print(string.format("    sacudida: pisando el suelo %.2f, borde %.2f, fondo de la orilla %.2f, a 45 studs %.2f, escalera abajo %.2f", dentro, borde, orilla, lejos, abajo))
ok("entera solo si lo pisas", dentro == 0.6 and borde < 0.25 and orilla < borde and lejos == 0 and abajo < borde)
ok("sin personaje no falla", (function() local antes = FX.jugador.Character FX.jugador._p.Character = nil local bien = pcall(function() Capa.lanzar("suelo_roto", info(1, 2)) Capa.lanzar("capa_llegada", info(2, 2)) FX.avanza(2) end) FX.jugador._p.Character = antes return bien end)())
