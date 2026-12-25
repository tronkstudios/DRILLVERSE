-- El juego normal: con el interruptor de la práctica apagado, no crea, no escucha y no carga nada. Se apaga aquí, porque la
-- copia jugable lo lleva encendido; lo que tiene que estar siempre apagado es el combate de verdad.
ES("Combate.ON sigue en false", CARGA("shared/Config/Combate").ON == false)
SUSTITUTOS["shared/Config/Combate"], CARGADOS["shared/Config/Combate"] = { ON = false, PRACTICA = false }, nil
CARGA("shared/Config/Combate")
PERSONAJE("AnimationConstraint", CFrame.new(10, 3, 20))
TALADRO(1)
-- La pieza del mapa puede quedarse puesta: sin el interruptor no es más que una pieza invisible.
local pieza = Instance.new("Part")
pieza.Transparency, pieza.Anchored, pieza.Parent = 1, true, workspace
pieza:AddTag("PracticaEntrada")
local gui = JUGADOR.PlayerGui
local cargados, cables, hijos, mundo = 0, CONEXIONES, #gui:GetChildren(), #workspace:GetChildren()
for _ in CARGADOS do cargados += 1 end
-- La línea de arranque, tal cual va en init.client.
local Controllers = MODULES["client/Controllers/PracticaController"].Parent
assert(loadstring("local Controllers = ... ; " .. ARRANQUES.cliente))(Controllers)
CORRE(7)
assert(loadstring("local Services, GameService, DataService = ... ; " .. ARRANQUES.servidor))(MODULES["server/Services/PracticaHabilidadesService"].Parent, {}, {})
CORRE(1)
ES("la línea de arranque no carga ni el módulo", CARGADOS["client/Controllers/PracticaController"] == nil)
ES("ni la del servidor: no hay habilidades que comprar", CARGADOS["server/Services/PracticaHabilidadesService"] == nil and #AVISOS == 0 and JUGADOR:GetAttribute("HabilidadPuesta") == nil)
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(1)
ES("no se entra aunque se pida", Practicar.entra() == false and not Practicar.dentro())
JUGADOR:SetAttribute("PracticaCombate", true)
CORRE(1)
ES("ni con el atributo", not Practicar.dentro())
local ahora = 0
for _ in CARGADOS do ahora += 1 end
ES("no carga sus módulos", ahora == cargados + 1, ahora - cargados)
ES("ni una conexión", CONEXIONES == cables, CONEXIONES - cables)
ES("ni una pantalla", #gui:GetChildren() == hijos)
ES("ni una pieza", #workspace:GetChildren() == mundo and #pieza:GetChildren() == 0)
ES("ni un paso por fotograma", next(BINDS) == nil)
RESUMEN()
