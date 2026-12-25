-- CATÁLOGO DE MECAS DE MINA: lo que cuesta cada meca y lo que hace por ti al picar. Son cuentas puras (no
-- crea nada): las usan el servidor (MechaService, MecaMina), el catálogo del hangar (HangarController), el
-- tablón, los robots (progreso hacia el siguiente meca) y las pruebas.
-- Un meca es un número (1 a 8, los de aquí) o un texto («geo_granate», los que salen de las geodas).
--
-- Reglas (josemi, 25-12-2026): «picar, vender, equipar ayudantes y ahorrar monedas del juego para conseguir
-- mecas». Solo se compran con monedas ganadas jugando, de uno en uno y en orden. Nunca con Robux.
--   * El precio va con el taladro de su momento (Config/Drills): si cambian los precios de los taladros,
--     los mecas cambian con ellos. Es el mismo para todos: nunca depende de lo que lleves ahorrado.
--   * Un meca no abre zonas: eso lo sigue haciendo el taladro (Formulas.fieldUnlocked).
--   * pica    = cuántas veces más rápido rompe la roca que tu taladro a mano.
--     mineral = cuánto más vale lo que saca (la mochila se llena igual, pero de mineral mejor).
--     rocas   = a cuántas llega cada golpe: la que miras entera y las vecinas a la mitad.
--     paso    = cuánto más rápido anda que tú a pie (las Botas también le sirven).
local Shared = script.Parent.Parent
local Drills = require(Shared.Config.Drills)

local Catalogo = {}

Catalogo.RITMO = 3.2 -- golpes por segundo del taladro del meca: menos golpes que a mano, pero más gordos
Catalogo.VECINAS = 0.5 -- parte del golpe que llega a las rocas de al lado
Catalogo.RADIO_VECINAS = 11 -- studs, de centro a centro de roca
Catalogo.ALCANCE = 16 -- studs desde el piloto hasta la cara de la roca, en llano: lo que da el brazo estirado

-- taladro y parte = el precio es esa parte de lo que cuesta ese taladro. obra = segundos de montaje a la vista.
Catalogo.LISTA = {
	{ id = 1, taladro = 6, parte = 0.65, pica = 1.5, mineral = 1.15, rocas = 2, broca = { 4.4, 2.4 }, piston = 2.8, paso = 1.08, obra = 12,
		lema = "Hecho con piezas sueltas. El primero no se olvida." },
	{ id = 2, taladro = 8, parte = 0.3, pica = 1.7, mineral = 1.22, rocas = 2, broca = { 4.4, 2.9 }, piston = 2.9, paso = 1.1, obra = 15,
		lema = "Mandíbula de piedra y pies que hacen temblar el suelo." },
	{ id = 3, taladro = 9, parte = 0.32, pica = 1.95, mineral = 1.3, rocas = 3, broca = { 5.6, 2.3 }, piston = 3, paso = 1.12, obra = 18,
		lema = "Una lanza larga que parte la roca por la mitad." },
	{ id = 4, taladro = 10, parte = 0.35, pica = 2.2, mineral = 1.38, rocas = 3, broca = { 4.8, 3.4 }, piston = 3.1, paso = 1.14, obra = 21,
		lema = "Un solo ojo, un taladro enorme y lava por dentro." },
	{ id = 5, taladro = 11, parte = 0.35, pica = 2.5, mineral = 1.46, rocas = 4, broca = { 5.4, 2.5 }, piston = 3.3, paso = 1.17, obra = 25,
		lema = "Ligero, con alas y cañones. Nació para volar." },
	{ id = 6, taladro = 12, parte = 0.35, pica = 2.8, mineral = 1.55, rocas = 4, broca = { 4.8, 2.4 }, piston = 3.4, paso = 1.2, obra = 30,
		lema = "Dos taladros a la vez y una estela que no se apaga." },
	{ id = 7, taladro = 13, parte = 0.35, pica = 3.2, mineral = 1.65, rocas = 5, broca = { 5.2, 3.4 }, piston = 3.5, paso = 1.23, obra = 35,
		lema = "Lleva un trozo de noche en la espalda." },
	{ id = 8, taladro = 14, parte = 0.35, pica = 3.6, mineral = 1.8, rocas = 6, broca = { 5.6, 3.1 }, piston = 3.6, paso = 1.26, obra = 40,
		lema = "El último taladro. Después de él no queda roca en pie." },
}
Catalogo.MAX = #Catalogo.LISTA

-- Dos cifras y ceros: 139.750 -> 140.000. Así el precio se lee de un vistazo.
local function redondo(n: number): number
	local base = 10 ^ math.max(math.floor(math.log10(math.max(n, 1))) - 1, 0)
	return math.floor(n / base + 0.5) * base
end

function Catalogo.precio(id: number): number?
	local meca = Catalogo.LISTA[id]
	return meca and redondo(Drills[math.min(meca.taladro, #Drills)].price * meca.parte)
end

for id, meca in Catalogo.LISTA do
	meca.precio = Catalogo.precio(id)
end

-- El siguiente que se puede comprar con este nivel (nivel = el mejor meca que tienes, 0 = ninguno).
function Catalogo.siguiente(nivel: number)
	return Catalogo.LISTA[nivel + 1]
end

-- Progreso hacia el siguiente meca, para cualquier pantalla: { id, precio, falta, parte }. nil = ya los tienes todos.
function Catalogo.progreso(monedas: number, nivel: number)
	local meca = Catalogo.siguiente(nivel)
	if not meca then
		return nil
	end
	local precio = meca.precio :: number
	return {
		id = meca.id,
		precio = precio,
		falta = math.max(math.ceil(precio - monedas), 0),
		parte = math.clamp(monedas / precio, 0, 1),
	}
end

-- Definición de un meca de geoda, o nil si no existe (o si su lista, Config/GeodaMecas, todavía no está en el juego).
function Catalogo.geoda(id: any): any
	local modulo = type(id) == "string" and Shared.Config:FindFirstChild("GeodaMecas")
	return modulo and (require :: any)(modulo).def(id) or nil
end

-- El nombre que ve el jugador.
function Catalogo.nombre(id: any): string
	local def = if type(id) == "string" then Catalogo.geoda(id) else (require :: any)(script.Parent.MechaConfig).Mechas[id]
	return def and def.name or "meca"
end

-- Con qué fila de LISTA pica: los comprados, con la suya; los de geoda, con la del mejor que tengas (o la del primero).
function Catalogo.fuerza(id: any, nivel: number): number
	return if type(id) == "number" then id else math.max(nivel, 1)
end

-- Vida que quita cada golpe del meca, con la fuerza y el ritmo de tu taladro de ahora.
function Catalogo.golpe(id: number, fuerza: number, golpesPorSegundo: number): number
	local meca = Catalogo.LISTA[id]
	return fuerza * golpesPorSegundo * meca.pica / Catalogo.RITMO
end

return Catalogo
