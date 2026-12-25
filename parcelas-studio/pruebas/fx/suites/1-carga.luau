seccion("todos los módulos de efectos se cargan y arrancan sin avisos")
FX.pone("client/Combat/VFX", { shake = function() end })
for _, n in { "FxPaleta", "FxFondo", "FxTrozos", "FxVuelos", "FxGrietas", "FxRoca", "Effects", "FxMinas", "FxRobots", "PrismaVisual", "Fx" } do
	local bien, r = pcall(FX.pide, "client/Controllers/" .. n)
	ok("carga " .. n, bien, r)
end
local Effects, Fx = FX.pide("client/Controllers/Effects"), FX.pide("client/Controllers/Fx")
Effects.start() Fx.start() Fx.start()
FX.avanza(8)
local Paleta = FX.pide("client/Controllers/FxPaleta")
seccion("la paleta está completa y bien formada")
for nombre, c in Paleta.CAPAS do
	ok(nombre .. ": tamaño en pares", #c.tamano % 2 == 0 and c.tamano[1] == 0 and c.tamano[#c.tamano - 1] == 1)
	ok(nombre .. ": alfa en pares", #c.alfa % 2 == 0 and c.alfa[1] == 0 and c.alfa[#c.alfa - 1] == 1)
	for i = 2, #c.alfa, 2 do ok(nombre .. ": alfa de 0 a 1", c.alfa[i] >= 0 and c.alfa[i] <= 1) end
	for i = 3, #c.tamano, 2 do ok(nombre .. ": tiempos en orden", c.tamano[i] >= c.tamano[i - 2]) end
	for i = 3, #c.alfa, 2 do ok(nombre .. ": tiempos en orden (alfa)", c.alfa[i] >= c.alfa[i - 2]) end
	if c.traza then ok(nombre .. ": con aplasta", c.aplasta ~= nil) end
	if c.suave then ok(nombre .. ": su versión suave existe", Paleta.CAPAS[c.suave] ~= nil and Paleta.CAPAS[c.suave].suave == nil) end
	ok(nombre .. ": textura", Paleta.TEXTURAS and (function() for _, t in Paleta.TEXTURAS do if t == c.Texture then return true end end return false end)())
end
for nombre, m in Paleta.MATERIAL do
	for _, lista in { m.golpe, m.rotura, { m.roce } } do for _, f in lista do ok(nombre .. ": capa " .. tostring(f[1]), Paleta.CAPAS[f[1]] ~= nil) end end
	ok(nombre .. ": con grieta", Paleta.GRIETA[nombre] ~= nil)
	ok(nombre .. ": trozo tallado", ({ Roca = true, Cristal = true, Ala = true })[m.trozo.molde] == true)
end
ok("seis honduras", #Paleta.NIVEL == 6)
seccion("lo que promete el contrato existe")
for _, n in { "compra", "mejora", "desbloqueo", "venta", "monedas", "hallazgo", "aparece", "desaparece", "polvo", "pisada", "onda", "llamada", "brillo", "columna", "rastro", "chispas", "vapor", "estallido", "fiesta", "rayo", "salpica", "burbujas", "copos", "hojas", "esporas", "brasas", "quiebra", "aterriza" } do
	ok("Fx.lanza " .. n, Fx.lanza(n, Vector3.new(0, 1, 0), { mio = true }) == true)
	FX.avanza(1.2)
end
for _, n in { "motas", "brasas", "chispas", "vapor", "humo", "burbujas", "copos", "esporas", "arena", "cristal", "tesoro", "portal", "forja", "foco", "rocio", "luciernagas" } do
	ok("aura " .. n, Fx.AURAS[n] ~= nil)
end
ok("nombre que no existe: false y sin fallo", Fx.lanza("nada", Vector3.zero) == false)
ok("sitio que no vale: false", Fx.lanza("polvo", nil) == false and Fx.lanza("polvo", "ahí") == false)
Fx.aura("nada", workspace).quita()
FX.avanza(3)
