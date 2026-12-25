FX.pone("client/Combat/VFX", { shake = function() end })
local Fx, Fondo, Robots, Vuelos = FX.pide("client/Controllers/Fx"), FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxRobots"), FX.pide("client/Controllers/FxVuelos")
Fx.start() FX.avanza(8)
local bot = Instance.new("Model") bot.Name = "Minibot" bot.Parent = workspace
local cuerpo = Instance.new("Part") cuerpo.Size = Vector3.new(2, 3, 2) cuerpo.CFrame = CFrame.new(5, 2, 0) cuerpo.Parent = bot bot.PrimaryPart = cuerpo
local moch = Instance.new("Part") moch.Name = "Mochila" moch.CFrame = CFrame.new(5, 3, 1) moch.Parent = bot
local base = { robot = bot, id = "Minibot:1", rol = "picador", caracter = "alegre", mio = true, privada = false, posicion = cuerpo.Position }
local function con(t) local c = table.clone(base) for k, v in t do c[k] = v end return c end
local function cuenta(fn, s) local n = #FX.emitidas fn() FX.avanza(s or 1.5) return #FX.emitidas - n end
seccion("robots")
ok("la broca toca", cuenta(function() Robots.EVENTOS.pica(con({ puntas = { Vector3.new(4, 2, -2), Vector3.new(6, 2, -2) }, color = Color3.fromRGB(255, 132, 52) })) end) >= 3)
ok("sin puntas no falla", pcall(Robots.EVENTOS.pica, con({ puntas = nil })) and pcall(Robots.EVENTOS.pica, con({ puntas = {} })))
Robots.EVENTOS.carga(con({ color = Color3.fromRGB(255, 132, 52), carga = 3, capacidad = 6 })) FX.avanza(0.1) ok("una piedra vuela a la mochila", Vuelos.vivos() == 1, Vuelos.vivos()) FX.avanza(2) ok("y llega", Vuelos.vivos() == 0)
ok("sin robot no falla", pcall(Robots.EVENTOS.carga, con({ robot = false, color = nil }))) FX.avanza(2)
Robots.EVENTOS.vende(con({ monedas = 1200, puesto = Vector3.new(8, 3, 0) })) FX.avanza(0.1) ok("monedas hacia ti", Vuelos.vivos() == 6, Vuelos.vivos()) FX.avanza(3) ok("y llegan", Vuelos.vivos() == 0)
Robots.EVENTOS.vende(con({ mio = false, puesto = Vector3.new(8, 3, 0) })) FX.avanza(0.05) ok("las de otro no vuelan a ti", Vuelos.vivos() == 0)
for _, e in { "llena", "feliz", "paso" } do ok(e, cuenta(function() Robots.EVENTOS[e](con({ pie = 1 })) end) >= 1) end
ok("monedas a la vista: 3 a 9", Robots.monedas(nil) == 3 and Robots.monedas(9) == 3 and Robots.monedas(1e12) == 9)
seccion("dieciocho robots picando no se comen tus golpes")
local n = #FX.emitidas local suma = 0
FX.avanza(4, function(t) if math.floor(t * 60) % 3 == 0 then Robots.EVENTOS.pica(con({ puntas = { Vector3.new(4, 2, -2), Vector3.new(6, 2, -2) }, color = Color3.fromRGB(255, 132, 52) })) end end)
for i = n + 1, #FX.emitidas do suma += FX.emitidas[i].n end
print(string.format("    %.0f partículas/s con %d golpes de robot por segundo; quedan %.0f para ti", suma / 4, 20, Fondo.gasto().saldo))
ok("siempre queda la parte tuya", Fondo.gasto().saldo >= Fondo.CUPO[2].total * 0.3, Fondo.gasto().saldo)
seccion("etiquetas")
local function pieza(attrs, tag) local p = Instance.new("Part") p.Size = Vector3.new(4, 4, 4) p.CFrame = CFrame.new(3, 2, 0) for k, v in attrs do p:SetAttribute(k, v) end p.Parent = workspace p:AddTag(tag) return p end
local p = pieza({ Fx = "brasas" }, "FxAura") ok("aura por etiqueta", cuenta(function() end, 4) >= 4)
p:SetAttribute("FxFuerza", 0) FX.avanza(1) ok("se apaga con FxFuerza 0", cuenta(function() end, 3) == 0) p:Destroy() FX.avanza(1) ok("se olvida al quitarla", (Fx.cuantasAuras()) == 0, (Fx.cuantasAuras()))
p = pieza({ Fx = "hallazgo", FxTalla = 2 }, "FxPunto") ok("quieto hasta que cambia", cuenta(function() end) == 0) ok("cada pulso, un efecto", cuenta(function() p:SetAttribute("FxPulso", 1) end) >= 1 and cuenta(function() p:SetAttribute("FxPulso", 2) end) >= 1)
p:Destroy() ok("sin pieza, sin efecto", cuenta(function() p:SetAttribute("FxPulso", 3) end) == 0)
seccion("auras por código")
local lote = {} for i = 1, 30 do lote[i] = Fx.aura("motas", (function() local q = Instance.new("Part") q.CFrame = CFrame.new(i, 2, 0) q.Parent = workspace return q end)()) end
FX.avanza(2) local todas, cerca = Fx.cuantasAuras() ok("treinta puestas, encendidas las que tocan por calidad", todas == 30 and cerca == ({ 4, 8, 14 })[FX.pide("client/Controllers/RockFeel").tier()], todas .. "/" .. cerca)
for _, a in lote do a.fuerza(0.5) a.color(Color3.new(1, 0, 0)) a.quita() end FX.avanza(1) ok("todas quitadas", (Fx.cuantasAuras()) == 0)
for nombre in Fx.AURAS do local a = Fx.aura(nombre, cuerpo, { talla = 1 }) ok("se ve " .. nombre, cuenta(function() end, 5) >= 1) a.quita() end
