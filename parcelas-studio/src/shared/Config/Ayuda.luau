-- «CÓMO SE JUEGA» (josemi, 25-12: «no se explica bien cómo mejorar la mochila, ni cómo luchar, ni las
-- mecánicas»). Lo dibuja Controllers/AyudaPanel; para cambiar lo que dice, basta con tocar esto.
-- Una página = una tira de dibujos que lo cuenta de un vistazo y cuatro tarjetas. Cada tarjeta: un dibujo,
-- dos frases cortas, el dato de tu partida y un botón que te lleva a hacerlo.
--   {palabra} en dorado · [[ACCION]] según teclado, dedo o mando (Config/Tutorial.INPUT)
local NumberFormat = require(script.Parent.Parent.NumberFormat)
local Upgrades = require(script.Parent.Upgrades)

local Ayuda = {}

Ayuda.PAGINAS = {
	{
		nombre = "LO PRIMERO", flechas = true,
		tira = { { "drill", "Pica" }, { "bag", "Llena" }, { "sell", "Vende" }, { "coins", "Cobra" }, { "up", "Mejora" } },
		tarjetas = {
			{ id = "picar", icono = "drill", titulo = "PICAR", frases = { "[[PICAR]].", "¿Tarda mucho? Te falta {taladro}." }, boton = "IR A PICAR", color = "blue" },
			{ id = "mochila", icono = "upBag", titulo = "MOCHILA", frases = { "Llena no puedes picar: {vende}.", "Se amplía en {Taladros}, {Mejoras}." }, boton = "AMPLIARLA", color = "green" },
			{ id = "taladro", icono = "drill02", titulo = "TALADRO NUEVO", frases = { "Rompe antes las piedras.", "Y abre {parcelas} mejores." }, boton = "VER TALADROS", color = "orange" },
			{ id = "robots", icono = "robot", titulo = "ROBOTS", frases = { "{Pican y venden} ellos solos.", "Cuantos más, más monedas." }, boton = "MIS ROBOTS", color = "blue" },
		},
	},
	{
		nombre = "LUCHAR Y EXPLORAR",
		tira = { { "attack", "Golpea" }, { "guard", "Aviso rojo: guardia" }, { "dodge", "Aviso naranja: esquiva" }, { "boost", "Especial" } },
		tarjetas = {
			{ id = "luchar", icono = "sword", titulo = "LUCHAR", frases = { "Mira el {suelo}: avisa del golpe.", "{Rojo}, guardia. {Naranja}, esquiva." }, boton = "PRACTICAR", color = "red" },
			{ id = "mina", icono = "mine", titulo = "BAJAR EN LA MINA", frases = { "Pica {toda la fila} y baja.", "Más hondo, {más minerales}." }, boton = "ELEGIR PARCELA", color = "blue" },
			{ id = "viajar", icono = "cart", titulo = "IR MÁS RÁPIDO", frases = { "Sube al {trineo} y sigue la senda.", "Las {Botas} también te aceleran." }, boton = "A LA PLAZA", color = "green" },
			{ id = "geodas", icono = "capsule", titulo = "GEODAS", frases = { "Taladra una y sale un {robot}.", "Están en la {plaza}." }, boton = "A LA PLAZA", color = "purple" },
		},
	},
}

-- Combate en pausa (Config/Combate): la segunda página habla solo de explorar.
if not require(script.Parent.Combate).ON then
	local pagina = Ayuda.PAGINAS[2]
	pagina.nombre = "EXPLORAR"
	pagina.tira = { { "mine", "Entra" }, { "drill", "Pica la fila" }, { "ore", "Baja" }, { "sell", "Vende" } }
	pagina.tarjetas[1] = { id = "cueva", icono = "ore", titulo = "CUEVAS", frases = { "Cada mina es {una cueva}.", "Abajo están las {piedras raras}." }, boton = "ELEGIR PARCELA", color = "purple" }
end

-- Lección de combate (Controllers/LeccionCombate): sale con el primer enemigo cerca, de una en una, y
-- cada paso se cumple HACIÉNDOLO. boton: 1 golpe, 2 guardia, 3 esquiva (BarraCombate).
Ayuda.LUCHAR = {
	{ id = "golpe", boton = 1, icono = "attack", titulo = "¡GOLPEA!", texto = { KeyboardAndMouse = "Haz {clic} en el enemigo", Touch = "Toca el botón {GOLPE}", Gamepad = "Pulsa {X / cuadrado}" } },
	{ id = "guardia", boton = 2, icono = "guard", titulo = "¡CÚBRETE!", rojo = true, texto = { KeyboardAndMouse = "Si avisa en {rojo}, mantén {C}", Touch = "Si avisa en {rojo}, mantén {GUARDIA}", Gamepad = "Si avisa en {rojo}, mantén {LT / L2}" } },
	{ id = "esquiva", boton = 3, icono = "dodge", titulo = "¡ESQUIVA!", naranja = true, texto = { KeyboardAndMouse = "Si avisa en {naranja}, pulsa {Q}", Touch = "Si avisa en {naranja}, toca {ESQUIVA}", Gamepad = "Si avisa en {naranja}, pulsa {B / círculo}" } },
}
-- Letrero sobre tu cabeza mientras un golpe va hacia ti (Combat/AvisoAtaque).
Ayuda.AVISO = {
	guardia = { titulo = "¡GUARDIA!", icono = "guard", texto = { KeyboardAndMouse = "Mantén {C}", Touch = "Mantén {GUARDIA}", Gamepad = "Mantén {LT / L2}" } },
	esquiva = { titulo = "¡ESQUIVA!", icono = "dodge", texto = { KeyboardAndMouse = "Pulsa {Q}", Touch = "Toca {ESQUIVA}", Gamepad = "Pulsa {B / círculo}" } },
	aguanta = { titulo = "¡AGUANTA!", icono = "guard", texto = { KeyboardAndMouse = "No sueltes {C}", Touch = "No sueltes", Gamepad = "No sueltes" } },
	suelta = { titulo = "¡ESQUIVA!", icono = "dodge", texto = { KeyboardAndMouse = "Suelta {C} y pulsa {Q}", Touch = "Suelta y toca {ESQUIVA}", Gamepad = "Suelta y pulsa {B / círculo}" } },
}

local function coins(n: number): string
	return NumberFormat(n) .. (if n == 1 then " moneda" else " monedas")
end

-- El dato de tu partida para cada tarjeta. perMinute = lo que venden tus robots (nil si aún no se sabe).
function Ayuda.dato(id: string, state, perMinute: number?): string
	if not state then
		return ""
	elseif id == "picar" then
		return "Tu mochila: " .. (state.backpackCount or 0) .. " de " .. (state.backpackCapacity or 0)
	elseif id == "mochila" then
		local cost, now = state.upgradeCosts and state.upgradeCosts.Backpack, state.backpackCapacity or 0
		if type(cost) == "number" then
			return string.format("Caben %d. Con %s, %d.", now, coins(cost), state.backpackNext or now + Upgrades.Backpack.perLevel)
		end
		return "Caben " .. now .. (if state.nextDrillPrice then ". Más, con otro taladro." else ". ¡Es la mayor!")
	elseif id == "taladro" then
		return if state.nextDrillPrice then state.nextDrillName .. ": " .. coins(state.nextDrillPrice) else "¡Ya tienes el mejor!"
	elseif id == "robots" then
		local n = perMinute and math.floor(perMinute) or 0
		return if n >= 1 then "Ganan " .. coins(n) .. " por minuto" else "Aún no tienes ninguno picando"
	end
	return ""
end

return Ayuda
