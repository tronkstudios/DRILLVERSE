FX.pone("client/Combat/VFX", { shake = function() end })
local Fx, Fondo, Agua, Cuevas, Feel = FX.pide("client/Controllers/Fx"), FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxAgua"), FX.pide("client/Controllers/FxCuevas"), FX.pide("client/Controllers/RockFeel")
local camara = workspace.CurrentCamera
local function mira(desde, hasta) camara.CFrame = CFrame.lookAt(desde, hasta) end
FX.raiz.CFrame = CFrame.new(0, 3, 200) mira(Vector3.new(0, 8, 210), Vector3.new(0, 4, 190))
Fx.start() FX.avanza(2)
local function cuenta(desde) local c, suma = {}, 0 for i = desde + 1, #FX.emitidas do local e = FX.emitidas[i] c[e.capa] = (c[e.capa] or 0) + e.n suma += e.n end return c, suma end
local function mide(s, cadaUno) local n = #FX.emitidas FX.avanza(s, cadaUno) return cuenta(n) end
local function caida(tipo, x, z, extra)
	local m = Instance.new("Model") m.Name = "Caida" m.Parent = workspace
	local p = Instance.new("Part") p.Name = "Lamina" p.Size = Vector3.new(0.5, 30, 14) p.CFrame = CFrame.new(x, 15, z) p.Color = Color3.fromRGB(96, 176, 214) p.Parent = m
	for k, v in { Tipo = tipo, Ancho = 14, Alto = 30, Suelo = 0, Poza = 9 } do p:SetAttribute(k, v) end for k, v in extra or {} do p:SetAttribute(k, v) end
	local a = Instance.new("Attachment") a.CFrame = CFrame.new(1.8, 15, 0) a.Parent = p
	p:AddTag("Cascada") return p, m
end
seccion("lejos de todo, nada")
ok("sin caídas ni cuevas no se suelta nada", select(2, mide(3)) == 0)

seccion("los seis tipos de caída")
local firmas = {}
for i, tipo in { "agua", "hielo", "lava", "arena", "chispa", "aceite" } do
	local x = i * 400 local p, m = caida(tipo, x, 0) mira(Vector3.new(x + 34, 9, 4), Vector3.new(x, 4, 0))
	local rayos = 0
	local c, suma = mide(6, function() rayos = math.max(rayos, Fondo.gasto().hacesPuestos) end)
	local claves = {} for k in c do table.insert(claves, k) end table.sort(claves) local f = table.concat(claves, "+") .. (if rayos > 0 then "+rayo" else "")
	print(string.format("    %-7s %3.0f partículas/s: %s", tipo, suma / 6, f))
	ok(tipo .. " se ve y no abusa", suma / 6 >= 4 and suma / 6 <= 60, suma / 6) ok(tipo .. " no se parece a otra", firmas[f] == nil, firmas[f]) firmas[f] = true
	m:Destroy() FX.avanza(1) ok("al irse, para", select(2, mide(1.5)) == 0)
end

seccion("dónde nace")
local p, m = caida("agua", 0, 0) mira(Vector3.new(34, 9, 4), Vector3.new(0, 4, 0)) local n = #FX.emitidas FX.avanza(5)
local fuera, atras = 0, 0 for i = n + 1, #FX.emitidas do local d = FX.emitidas[i].cf.Position if math.abs(d.Z) > 9.5 or d.Y < -0.5 or d.Y > 31 then fuera += 1 end if d.X < 0 then atras += 1 end end
ok("a lo ancho de la lámina y sin salirse", fuera == 0, fuera) ok("siempre por delante", atras == 0, atras)
p:SetAttribute("Suelo", -36) FX.avanza(1) n = #FX.emitidas FX.avanza(3) local abajo = 0 for i = n + 1, #FX.emitidas do if FX.emitidas[i].cf.Position.Y < -30 then abajo += 1 end end
ok("si se abre una capa, el pie baja con ella", abajo > 5, abajo) p:SetAttribute("Suelo", 0) FX.avanza(1)
mira(Vector3.new(-14, 5, 0), Vector3.new(0, 4, 0)) ok("desde el hueco de detrás también", select(2, mide(2)) > 4)

seccion("pisar la poza")
mira(Vector3.new(34, 9, 4), Vector3.new(0, 4, 0)) p:SetAttribute("Tipo", "aceite") FX.avanza(3)
FX.raiz.CFrame = CFrame.new(8, 3, 0) FX.raiz.AssemblyLinearVelocity = Vector3.zero n = #FX.emitidas FX.avanza(0.3) local c = cuenta(n) ok("entrar salpica", c.gota and c.onda == 1, `{c.gota} {c.onda}`)
FX.raiz.AssemblyLinearVelocity = Vector3.new(12, 0, 0) n = #FX.emitidas FX.avanza(2) local aros = 0 for i = n + 1, #FX.emitidas do local e = FX.emitidas[i] if e.capa == "onda_polvo" and (e.cf.Position - Vector3.new(8, 0.25, 0)).Magnitude < 0.6 then aros += 1 end end ok("andar deja aros", aros >= 5 and aros <= 8, aros)
FX.raiz.CFrame = CFrame.new(60, 3, 0) FX.raiz.AssemblyLinearVelocity = Vector3.zero FX.avanza(1) m:Destroy()

seccion("cuántas a la vez")
local grupo = {} for i = 1, 6 do local _, g = caida("agua", 0, (i - 3) * 18) table.insert(grupo, g) end mira(Vector3.new(40, 9, 0), Vector3.new(0, 4, 0)) FX.avanza(1)
ok("solo las más cercanas", #Agua.activas() == Feel.tier(), #Agua.activas()) c, n = mide(5) print(string.format("    seis caídas juntas: %.0f partículas/s", n / 5)) ok("dentro del cupo de ambiente", n / 5 <= Fondo.CUPO[Feel.tier()].ambiente, n / 5)
for _, g in grupo do g:Destroy() end FX.avanza(1)

seccion("las cuevas")
local function zona(id, g, x, y, alto) local z = Instance.new("Part") z.Name = "Zona" z.Size = Vector3.new(140, alto, 140) z.CFrame = CFrame.new(x, y, 0) z.Transparency = 1 z:SetAttribute("Parcela", id) z:SetAttribute("Galeria", g) z.Parent = workspace z:AddTag("CuevaZona") return z end
local vistas = {}
for _, id in { 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12 } do
	local x = 5000 + id * 400 local z = zona(id, 1, x, 20, 50) mira(Vector3.new(x + 40, 8, 0), Vector3.new(x, 5, 0))
	FX.avanza(1) local par, gal, uno = Cuevas.estado() ok("reconoce la cueva " .. id, par == id and gal == 1, `{par} {gal}`)
	local pico, cerca = 0, math.huge n = #FX.emitidas FX.avanza(8, function() pico = math.max(pico, Fondo.gasto().hacesPuestos) end) local _, suma = cuenta(n)
	for i = n + 1, #FX.emitidas do cerca = math.min(cerca, (FX.emitidas[i].cf.Position - camara.CFrame.Position).Magnitude) end
	local honda = zona(id, 3, x, 20, 50) FX.avanza(1) local _, g3, tres = Cuevas.estado() local _, mas = mide(8)
	print(string.format("    cueva %2d: %4.1f partículas/s en la orilla, %4.1f en lo hondo", id, suma / 8, mas / 8))
	ok("se ve", suma >= 8 or pico > 0, suma) ok("abajo hay más", g3 == 3 and tres > uno and mas > suma * 0.8, `{uno} {tres} {suma} {mas}`) ok("ni pegado a la cámara ni abuso", cerca > 5 and mas / 8 < 40, cerca)
	z:Destroy() honda:Destroy() FX.avanza(1)
end
ok("fuera, nada", select(2, mide(3)) == 0) ok("una parcela sin cueva no falla", pcall(function() local z = zona(10, 1, 0, 20, 50) mira(Vector3.new(0, 8, 0), Vector3.new(20, 5, 0)) FX.avanza(2) z:Destroy() FX.avanza(1) end))

seccion("el trineo")
local cuerpo = FX.jugador.Character local x = 0
local function corre(s, rapidez, giro, raizDe) local r = raizDe or FX.raiz local a, sitio = 0, r.CFrame.Position return mide(s, function(_, dt) a += (giro or 0) * dt sitio += Vector3.new(math.sin(a), 0, -math.cos(a)) * rapidez * dt r.CFrame = CFrame.new(sitio) * CFrame.Angles(0, -a, 0) if r == FX.raiz then camara.CFrame = CFrame.lookAt(sitio + Vector3.new(0, 7, 12), sitio) end end) end
FX.raiz.CFrame = CFrame.new(0, 3, 0) FX.piso(Enum.Material.Grass, Color3.fromRGB(96, 150, 70))
ok("a pie, nada", select(2, corre(2, 30)) == 0)
cuerpo:SetAttribute("Riding", true) c = mide(0.4) ok("al subir se nota", c.onda == 1 and (c.copo or 0) >= 1)
c, n = corre(3, 44) ok("hierba: polvo", (c.polvo or 0) >= 15 and not c.chispa_larga, c.polvo) print(string.format("    a toda marcha: %.0f partículas/s", n / 3)) ok("sin gastar de más", n / 3 < 60, n / 3)
local _, recto = corre(3, 40) local _, curva = corre(3, 40, 2.4) ok("en las curvas, más", curva > recto, `{recto} {curva}`)
c = corre(0.5, 0) ok("frenar en seco levanta polvo", (c.polvo or 0) >= 4, c.polvo) ok("parado, nada", select(2, corre(2, 0)) == 0)
FX.piso(Enum.Material.Snow, Color3.fromRGB(240, 246, 255)) corre(0.5, 40) c = corre(2, 40) ok("nieve: escarcha", (c.escarcha or 0) > 8 and not c.polvo) FX.piso(Enum.Material.Metal) corre(0.5, 40) c = corre(2, 40) ok("metal: chispas", (c.chispa_larga or 0) > 8 and not c.escarcha)
FX.piso(Enum.Material.Sand, Color3.fromRGB(230, 200, 140)) corre(0.4, 30)
local sitio = FX.raiz.CFrame.Position n = #FX.emitidas FX.avanza(1, function(t, dt) sitio += Vector3.new(0, 0, -30) * dt FX.raiz.CFrame = CFrame.new(sitio.X, 3 + 40 * t * (1 - t) , sitio.Z) camara.CFrame = CFrame.lookAt(sitio + Vector3.new(0, 9, 14), sitio) end) c = cuenta(n) corre(0.3, 30) local d = cuenta(n) ok("saltar y caer: aterriza una vez", (d.onda_polvo or 0) == 1, d.onda_polvo)
FX.raiz.CFrame = CFrame.new(900, 3, 0) camara.CFrame = CFrame.lookAt(Vector3.new(900, 9, 14), Vector3.new(900, 3, 0)) ok("un teletransporte no es velocidad", select(2, mide(0.5)) <= 6)
cuerpo:SetAttribute("Riding", nil) c = mide(1) ok("al bajar, un soplo", (c.polvo or 0) >= 1 and (c.polvo or 0) <= 8, c.polvo) ok("y ya está", select(2, corre(1, 40)) == 0)
FX.raiz.CFrame = CFrame.new(0, 4.6, 0) cuerpo:SetAttribute("Riding", true) FX.avanza(0.5) x = #FX.emitidas FX.avanza(2, function(t) FX.raiz.CFrame = CFrame.new(0, 4.6, -40 * t) camara.CFrame = CFrame.lookAt(Vector3.new(0, 12, 12 - 40 * t), Vector3.new(0, 4, -40 * t)) end) c = cuenta(x) ok("un trineo más alto no va volando", (c.polvo or 0) > 8, c.polvo) cuerpo:SetAttribute("Riding", nil) FX.avanza(1)
cuerpo:SetAttribute("OnRails", true) corre(0.4, 40) c = corre(2, 40) ok("en la vía, chispas", (c.chispa_larga or 0) > 8, c.chispa_larga) cuerpo:SetAttribute("OnRails", nil) FX.avanza(0.5)
local otro, suya = FX.entra("Otro", camara.CFrame.Position + Vector3.new(4, -6, -25)) otro.Character:SetAttribute("Riding", true) FX.avanza(0.4) c = corre(0.8, 25, 0, suya) ok("el de otro también se ve", next(c) ~= nil)
suya.CFrame = CFrame.new(3000, 3, 0) FX.avanza(0.5) ok("lejos, no", select(2, corre(2, 40, 0, suya)) == 0) suya.CFrame = CFrame.new(camara.CFrame.Position + Vector3.new(4, -6, -25)) c = mide(0.3) ok("si ya venía subido, no se celebra", not c.onda, c.onda) otro.Character:SetAttribute("Riding", nil)

seccion("comodidad")
FX.jugador:SetAttribute("ReducedMotion", true) FX.jugador:SetAttribute("ReducedFlashes", true) FX.avanza(1)
FX.piso(Enum.Material.Grass, Color3.fromRGB(96, 150, 70)) cuerpo:SetAttribute("Riding", true) FX.avanza(0.5) c = corre(3, 40) ok("sin estela continua", (c.polvo or 0) == 0, c.polvo) cuerpo:SetAttribute("Riding", nil) FX.avanza(1)
local _, g = caida("chispa", 0, 0) mira(Vector3.new(34, 9, 4), Vector3.new(0, 4, 0)) c = mide(6) ok("la caída, más tranquila y sin aros", not c.onda_polvo and next(c) ~= nil) g:Destroy() FX.avanza(2)
ok("no queda nada prestado", Fondo.gasto().hacesPuestos == 0 and Fondo.gasto().pasos == 0, Fondo.gasto().hacesPuestos)
