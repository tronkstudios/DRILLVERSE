local suenan = 0
FX.pone("client/Controllers/SoundController", { audible = function() return true end, hasSample = function() return true end, play = function() suenan += 1 end })
local VFX, Fondo, Grietas, Feel = FX.pide("client/Combat/VFX"), FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/FxGrietas"), FX.pide("client/Controllers/RockFeel")
local camara = workspace.CurrentCamera camara.CFrame = CFrame.lookAt(Vector3.new(0, 8, 22), Vector3.new(0, 3, 0))
local ORO, AQUI = Color3.fromRGB(255, 200, 60), Vector3.new(0, 3, 0)
local function capas(desde) local c = {} for i = desde + 1, #FX.emitidas do local e = FX.emitidas[i] c[e.capa] = (c[e.capa] or 0) + 1 end return c end
local function mide(fn, s) local n = #FX.emitidas fn() FX.avanza(s or 1.5) return capas(n), #FX.emitidas - n end
VFX.start() VFX.start() FX.avanza(1)

seccion("los nombres de siempre")
for _, n in { "folder", "gui", "part", "tween", "sound", "sparks", "dust", "flash", "ring", "star", "trail", "lightning", "streak", "pillar", "scorch", "motes", "fovPunch", "energyDrill", "cubeBurst", "screenFlash", "slam", "damageNumber", "lighting", "shake", "shakeOffset", "energyOf", "drillTip", "start", "quiet" } do ok("VFX." .. n, type(VFX[n]) == "function") end
ok("reloj", VFX.timeScale == 1)

seccion("cada uno dibuja algo suyo")
local SUELTOS = {
	sparks = function() VFX.sparks(AQUI, ORO, 20, 30) end, dust = function() VFX.dust(AQUI, ORO, 25) end, flash = function() VFX.flash(AQUI, ORO, 6, 0.3) end,
	ring = function() VFX.ring(CFrame.lookAt(AQUI, AQUI + Vector3.yAxis), ORO, 1, 14, 0.4) end, star = function() VFX.star(AQUI, ORO, 7, 0.4) end,
}
for n, fn in SUELTOS do local _, k = mide(fn) ok(n .. " suelta partículas", k >= 1, k) end
local HACES = {
	lightning = function() VFX.lightning(AQUI, AQUI + Vector3.new(6, 2, 0), ORO, 6, 1, 0.12) end, streak = function() VFX.streak(AQUI, Vector3.new(1, 0, 0), ORO, 9, 0.3) end,
	pillar = function() VFX.pillar(AQUI, ORO, 3, 16, 0.6) end, scorch = function() VFX.scorch(Vector3.new(0, 0.1, 0), 9, 2.5) end,
}
for n, fn in HACES do fn() FX.avanza(0.05) ok(n .. " usa haces", Fondo.gasto().hacesPuestos >= 1, Fondo.gasto().hacesPuestos) FX.avanza(4) ok(n .. " los devuelve", Fondo.gasto().hacesPuestos == 0, Fondo.gasto().hacesPuestos) end

seccion("no crea nada en cada golpe")
local function pelea(veces) for _ = 1, veces do for _, fn in SUELTOS do fn() end for _, fn in HACES do fn() end VFX.damageNumber(AQUI, "12", ORO) VFX.screenFlash(ORO, 0.3, 0.5) FX.avanza(0.4) end FX.avanza(4) end
pelea(12) pelea(12) local antes = FX.instancias() pelea(30) ok("treinta golpes seguidos, cero instancias nuevas", FX.instancias() == antes, FX.instancias() - antes)

seccion("reducir destellos")
local c = mide(function() for _ = 1, 10 do VFX.flash(AQUI, ORO, 6, 0.3) FX.avanza(0.05) end end) ok("como mucho tres fogonazos seguidos", (c.fogonazo or 0) >= 1 and c.fogonazo <= 3, c.fogonazo)
local function velo() for _, f in VFX.gui():GetChildren() do if f.ClassName == "Frame" then return f end end end
local tween = VFX.tween local pico = 1 VFX.tween = function(f, ...) if f.ClassName == "Frame" then pico = f.BackgroundTransparency end return tween(f, ...) end
VFX.screenFlash(ORO, 0.3, 1) ok("la pantalla nunca se tapa del todo", pico >= 0.29 and velo() ~= nil, pico)
FX.jugador:SetAttribute("ReducedFlashes", true) FX.avanza(1)
c = mide(function() VFX.flash(AQUI, ORO, 6, 0.3) end) ok("sin fogonazo", c.fogonazo == nil and next(c) ~= nil)
VFX.screenFlash(ORO, 0.3, 1) ok("el velo, tenue", pico >= 0.8, pico) FX.jugador:SetAttribute("ReducedFlashes", nil)

seccion("reducir movimiento")
FX.jugador:SetAttribute("ReducedMotion", true) FX.avanza(1)
VFX.shake(1, 1) ok("sin sacudida", VFX.shakeOffset() == Vector3.zero) VFX.streak(AQUI, Vector3.xAxis, ORO, 9) ok("sin rayas", Fondo.gasto().hacesPuestos == 0)
c = mide(SUELTOS.ring) ok("la onda pasa a guiño quieto", c.onda == nil and c.guino == 1) FX.jugador:SetAttribute("ReducedMotion", nil) FX.avanza(1)

seccion("monedas del contador")
local Juice = FX.pide("client/Controllers/Juice")
local gui = Instance.new("ScreenGui") gui.Parent = FX.jugador.PlayerGui local caja = Instance.new("Frame") caja.Parent = gui
local valor = Instance.new("TextLabel") valor.Name = "Valor" valor.Position, valor.Size = UDim2.fromScale(0, 0), UDim2.fromScale(1, 1) valor.Parent = caja
caja.AbsolutePosition, caja.AbsoluteSize, gui.AbsolutePosition = Vector2.new(20, 20), Vector2.new(160, 40), Vector2.zero
camara.WorldToViewportPoint = function() return Vector3.new(640, 420, 10), true end
local function vuelan() local n = 0 for _, h in gui:GetChildren() do if h ~= caja and h.Visible ~= false then n += 1 end end return n end
Juice.sold(caja, 5000, false) FX.avanza(0.5) ok("esperan a que lleguen las del puesto", vuelan() == 0, vuelan()) FX.avanza(0.7) ok("y salen", vuelan() >= 4 and vuelan() <= 14, vuelan())
FX.avanza(4) ok("todas se recogen", vuelan() == 0, vuelan()) for _ = 1, 3 do Juice.sold(caja, 9e6, false) FX.avanza(3) end antes = FX.instancias() for _ = 1, 5 do Juice.sold(caja, 9e6, false) FX.avanza(3) end
ok("vender cinco veces más no crea ninguna", FX.instancias() == antes, FX.instancias() - antes)
FX.jugador:SetAttribute("ReducedMotion", true) Juice.sold(caja, 9e6, false) FX.avanza(1.2) ok("con «reducir movimiento» no vuelan", vuelan() == 0) FX.jugador:SetAttribute("ReducedMotion", nil)

seccion("plantas al viento")
local Sway = FX.pide("client/Controllers/PlantSway") camara.CFrame = CFrame.new(3000, 5, 0) local plantas = {}
for i = 1, 40 do local p = Instance.new("Part") p.Size = Vector3.new(1, 3, 1) p.CFrame = CFrame.new(3000 + i * 4, 2, 0) p:SetAttribute("Pivot", Vector3.new(3000 + i * 4, 0, 0)) p:SetAttribute("Sway", 3) p.Parent = workspace p:AddTag("Sway") plantas[i] = { p = p, base = p.CFrame } end
Sway.start() FX.avanza(1) local function torcidas() local n = 0 for _, x in plantas do if (x.p.CFrame.Position - x.base.Position).Magnitude + math.abs(x.p.CFrame.b - x.base.b) > 1e-6 then n += 1 end end return n end
local media = torcidas() ok("se mecen las de cerca", media >= 20 and media <= 23, media)
local nivel = Feel.tier Feel.tier = function() return 1 end FX.avanza(0.5) ok("con poca calidad, menos", torcidas() < media, torcidas()) Feel.tier = nivel FX.avanza(0.5)
FX.jugador:SetAttribute("ReducedMotion", true) FX.avanza(0.5) ok("con «reducir movimiento», todas a su sitio", torcidas() == 0, torcidas()) FX.jugador:SetAttribute("ReducedMotion", nil)

seccion("vida del prado")
FX.pone("client/Controllers/FxCuevas", { estado = function() return FX.cueva or 0, 1, 0 end })
local mapa = Instance.new("Folder") mapa.Name = "Map" mapa.Parent = workspace FX.servicio("Lighting").ClockTime = 14
camara.CFrame = CFrame.new(6000, 6, 0) local copa = Instance.new("Part") copa.Size = Vector3.new(12, 8, 12) copa.CFrame = CFrame.new(6010, 16, 0) copa:SetAttribute("Sway", 1.1) copa.Parent = workspace copa:AddTag("Sway")
workspace.Raycast = function(_, desde, dir) if dir.Y < 0 then return { Position = Vector3.new(desde.X, 0, desde.Z), Normal = Vector3.yAxis, Instance = copa, Material = Enum.Material.Grass } end end
FX.pide("client/Controllers/AmbientLife").start() local casa = workspace.VidaCliente
local function vivos() local n = 0 for _, p in casa:GetChildren() do if p.Position.Y < 1500 and p.Transparency < 1 then n += 1 end end return n end
FX.avanza(12) ok("mariposas y hojas", vivos() >= 14 and vivos() <= 21, vivos()) FX.avanza(30) antes = FX.instancias() FX.avanza(90) ok("noventa segundos sin crear nada", FX.instancias() == antes, FX.instancias() - antes)
FX.servicio("Lighting").ClockTime = 22 FX.avanza(3) local luces = 0 for _, p in casa:GetChildren() do if p:FindFirstChildOfClass("PointLight") and p.Position.Y < 1500 then luces += 1 end end ok("de noche, luciérnagas", luces == 7, luces) FX.servicio("Lighting").ClockTime = 14
FX.cueva = 4 FX.avanza(2) ok("dentro de una cueva, ninguna", vivos() == 0, vivos()) FX.cueva = 0 FX.avanza(6) ok("al salir vuelven", vivos() >= 14, vivos())
FX.jugador:SetAttribute("ReducedMotion", true) FX.avanza(2) ok("con «reducir movimiento», ninguna", vivos() == 0, vivos()) FX.jugador:SetAttribute("ReducedMotion", nil)
local malos = 0 for _, p in casa:GetChildren() do if p.ClassName == "Part" and p.Shape == Enum.PartType.Block then malos += 1 end end ok("nada de cubos", malos == 0, malos)

seccion("luz de cada zona")
local Zona, Campos = FX.pide("client/Controllers/ZonaAmbiente"), FX.pide("shared/Config/Fields") Zona.set(1) ok("la pradera, luz natural", FX.servicio("Lighting"):FindFirstChild("AmbienteZona") == nil)
local tonos, raros = {}, 0 for id = 2, #Campos do Zona.set(id) local e = FX.servicio("Lighting").AmbienteZona local t = e.TintColor local clave = `{t.R}{t.G}{t.B}` if tonos[clave] or math.min(t.R, t.G, t.B) < 0.7 or math.abs(e.Brightness) > 0.07 then raros += 1 end tonos[clave] = true end
ok("doce zonas, cada una la suya y todas suaves", raros == 0, raros) Zona.set(nil) ok("fuera, luz natural", FX.servicio("Lighting").AmbienteZona.TintColor == Color3.new(1, 1, 1))
