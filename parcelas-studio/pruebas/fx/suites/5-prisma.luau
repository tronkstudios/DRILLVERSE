FX.pone("client/Combat/VFX", { shake = function() end })
local Effects, Fx = FX.pide("client/Controllers/Effects"), FX.pide("client/Controllers/Fx")
local Fondo, Prisma = FX.pide("client/Controllers/FxFondo"), FX.pide("client/Controllers/PrismaVisual")
Effects.start() Fx.start() FX.avanza(8)
local function vive(rig, segundos, reducido) FX.avanza(segundos, function() rig.update(FX.ahora(), reducido == true, 12) end) end
local function latidos(rig, segundos) local n = #FX.emitidas vive(rig, segundos) local k = 0 for i = n + 1, #FX.emitidas do if FX.emitidas[i].capa == "onda_dentro" then k += 1 end end return k end
seccion("late más deprisa cuanto menos le queda")
local rig = Prisma.new(Vector3.new(0, 0, 0), 0.4, true)
vive(rig, 3)
ok("entero: sin aro en el suelo", latidos(rig, 5) == 0)
local r = {} for e = 1, 3 do rig.hit(Vector3.new(0, 2, 2), Vector3.new(0, 2, 9), 1) rig.setStage(e) vive(rig, 1) r[e] = latidos(rig, 6) end
print("    latidos en 6 s: " .. table.concat(r, ", "))
ok("cada etapa, más seguidos", r[1] >= 3 and r[2] > r[1] and r[3] > r[2])
ok("curva del latido", Prisma.latido(0) == 0 and Prisma.latido(1) == 0 and Prisma.latido(0.22) > 0.99 and Prisma.latido(0.6) < 0.4)
ok("la punta alta sigue a la vista", rig.topY() > 3)
seccion("estalla y no deja nada")
local n = #FX.emitidas
rig.shatter() FX.avanza(0.1) ok("primero se junta la luz", rig.model.Parent ~= nil)
FX.avanza(0.4) ok("el modelo se quita", rig.model.Parent == nil)
local vistas = {} for i = n + 1, #FX.emitidas do vistas[FX.emitidas[i].capa] = true end
for _, c in { "junta", "onda", "sello", "fogonazo", "copo" } do ok("con " .. c, vistas[c] == true) end
local trozos = 0 for _, p in workspace:GetDescendants() do if p.Name == "Trozo" and p.Transparency < 1 then trozos += 1 end end
ok("prismas en abanico", trozos >= 9, trozos)
FX.avanza(4) local g = Fondo.gasto() ok("todo devuelto", g.hacesPuestos == 0 and g.turnos == 0 and g.pasos == 0)
seccion("con menos movimiento no late ni implosiona, pero se ve que se rompe")
FX.jugador:SetAttribute("ReducedMotion", true)
rig = Prisma.new(Vector3.zero, 0, true) rig.setStage(3) n = #FX.emitidas vive(rig, 4, true)
ok("quieto", #FX.emitidas == n, #FX.emitidas - n)
rig.shatter() FX.avanza(1.5) ok("se quita", rig.model.Parent == nil) ok("con destellos suaves", #FX.emitidas > n + 3)
FX.jugador:SetAttribute("ReducedMotion", nil)
seccion("el de otro jugador")
rig = Prisma.new(Vector3.zero, 0, false) rig.setStage(2) n = #FX.emitidas vive(rig, 3) ok("late sin aro", #FX.emitidas == n) rig.shatter() FX.avanza(2) ok("se quita", rig.model.Parent == nil)
