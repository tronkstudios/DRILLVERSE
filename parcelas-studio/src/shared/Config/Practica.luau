-- Combate de práctica (lote 12, pruebas internas). Todo lo que se puede equilibrar sin tocar código.
-- Los números de siempre (alcance, guardia, esquiva, ataques de los enemigos) siguen en Config/Combat; aquí
-- va solo lo que la práctica añade. Nada de esto se carga si Config/Combate.PRACTICA es false.
local RunService = game:GetService("RunService")
local Combat = require(script.Parent.Combat)

local Practica = {}

-- Segundo cerrojo, por si el interruptor se queda encendido: Studio, el dueño del juego y estos UserId.
Practica.PROBADORES = {} :: { [number]: boolean }
function Practica.esProbador(player: Player): boolean
	return RunService:IsStudio() or Practica.PROBADORES[player.UserId] == true
		or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end

------------------------------------------------------------------ ENTRADA
-- La pieza que se ponga en el mapa con esta etiqueta es la entrada (ver Client/Combat/PracticaPuerta).
Practica.ENTRADA = {
	etiqueta = "PracticaEntrada",
	distancia = 11, -- studs desde los que sale «Entrar»
	espera = 6, -- s: si para entonces no ha aparecido ninguna, sale el botón PRACTICAR en la pantalla
}

------------------------------------------------------------------ SALA
Practica.SALA = {
	altura = 350, -- studs por encima de donde estabas
	radio = 42, -- del suelo
	limite = 38, -- hasta donde llegan los pies (muro invisible)
	rival = 13, -- a esta distancia de ti empieza el rival
}

------------------------------------------------------------------ TU TALADRO
Practica.PUNTERIA = {
	alcance = Combat.AIM_ASSIST_RANGE or 18, -- más lejos no se corrige la dirección
	cono = 62, -- grados a cada lado de una dirección clara (puntero, palanca o teclas)
	conoSuave = 100, -- a cada lado de la cámara, si no señalas nada
	cerca = 11, -- sin nadie delante: el más cercano a menos de esto
	pega = 0.3, -- ventaja del último rival, para no saltar de uno a otro
	giro = 0.09, -- segundos en encararte del todo
}
Practica.GOLPE = {
	contacto = { 0.148, 0.174, 0.369 }, -- cuándo toca la broca (igual que se dibuja)
	espera = { 0.36, 0.38, 0.6 }, -- hasta poder dar el siguiente
	fuerza = { 1, 1, Combat.COMBO_FINISHER_MULT or 2.2 },
	arco = 75, -- grados a cada lado de donde miras
	tope = 3.4, -- studs entre tú y el borde del rival al llegar
	avance = { 7, 6, 10 }, -- lo más que te acerca cada golpe
	empuje = { 0.8, 0.8, 5 }, -- lo que retrocede el rival
	cola = 0.28, -- un botón pulsado antes de tiempo espera esto y no se pierde
}
Practica.CARGA = {
	empieza = Combat.HOLD_TIME or 0.28, -- manteniendo el primer golpe
	llena = Combat.Moves.Pierce.chargeTime, -- 0,9 s
	minima = Combat.Moves.Pierce.minCharge,
	paso = 0.55, -- andas a esta parte de tu velocidad
	empuje = { 5, 11 },
	aturde = { 0.7, 1.5 },
	gira = 300, -- grados por segundo a los que apuntas mientras cargas
}
Practica.GUARDIA = {
	parada = Combat.PARRY_WINDOW, -- 0,22 s: levantarla justo antes del golpe
	margenRed = 0.12, -- como mucho, lo que se perdona por la conexión
	frente = 0.1, -- coseno: cubre algo más de medio círculo
	gira = 420, -- grados por segundo: te encara sola con quien te ataca
	rearme = Combat.BLOCK_REARM,
	velocidad = Combat.BLOCK_WALKSPEED,
	recarga = { bloqueo = 0.8, parada = 2.5, esquiva = 1.5 }, -- segundos que adelanta tu habilidad
}
Practica.ESQUIVA = {
	espera = Combat.DODGE_COOLDOWN,
	invulnerable = Combat.DODGE_INVULN,
	distancia = 14, -- studs
	dura = 0.24,
	contra = Combat.COUNTER_WINDOW,
}
Practica.CONTRA = { fuerza = 2.6, aturde = 1, dura = Combat.COUNTER_WINDOW }
Practica.BARRIDO = { radio = Combat.Moves.Sweep.radius, fuerza = 1, empuje = 9, aturde = 0.6, espera = 0.7, contacto = 0.16 }
Practica.RECIBE = { aturde = 0.38, empuje = 7, gracia = 0.9 }

------------------------------------------------------------------ RIVAL
Practica.RIVAL = {
	nombre = "Muñeco de práctica",
	tipo = "Grunt",
	talla = 4.6,
	vida = 16, -- en golpes normales
	velocidad = 10,
	cerca = 6.5, -- studs entre los dos cuerpos cuando se para a pegar
	vuelve = 1.5, -- segundos desde que cae hasta que se monta otra vez
	fijaPunteria = 0.3, -- deja de girarse este tiempo antes de una embestida, un disparo o un pisotón
	aturdeFuerte = 0.55, -- tercer golpe del combo
}
-- Qué ataca. Se cambia con un botón; «Todo» no repite dos veces seguidas.
Practica.MODOS = {
	{ id = "todo", nombre = "TODO", icono = "sword", ataques = { "Thrust", "Jab", "Charge", "Slam", "Spin", "Shot" } },
	{ id = "golpes", nombre = "GOLPES", icono = "guard", ataques = { "Thrust", "Jab" } },
	{ id = "embiste", nombre = "EMBISTE", icono = "guard", ataques = { "Charge" } },
	{ id = "pisoton", nombre = "PISOTÓN", icono = "dodge", ataques = { "Slam" } },
	{ id = "dispara", nombre = "DISPARA", icono = "guard", ataques = { "Shot" } },
	{ id = "quieto", nombre = "QUIETO", icono = "attack", ataques = {} },
}
Practica.RITMOS = {
	{ id = "lento", nombre = "LENTO", aviso = 1.5, pausa = 1.5 },
	{ id = "normal", nombre = "NORMAL", aviso = 1, pausa = 1 },
	{ id = "rapido", nombre = "RÁPIDO", aviso = 0.8, pausa = 0.6 },
}

------------------------------------------------------------------ CÁMARA
Practica.CAMARA = {
	ayuda = true, -- false: la cámara no se mueve nunca sola
	espera = 0.75, -- segundos sin tocarla antes de ayudar
	angulo = 24, -- grados: con el rival más centrado que esto, quieta
	rapidez = 2.6, -- lo que se acerca por segundo (exponencial)
	tope = 120, -- grados por segundo como mucho
	inclina = 17, -- grados hacia abajo como poco: se ven las marcas del suelo
	zoom = 15, -- studs: más cerca, tu personaje tapa el aviso
	empuje = { 0.12, 0.14, 0.3 }, -- studs que avanza con cada golpe (solo posición, nunca giro)
}

------------------------------------------------------------------ COSTE
Practica.TOPE = { movil = 40, pc = 110 } -- piezas de efectos vivas a la vez; pasado el tope, solo lo imprescindible

------------------------------------------------------------------ PASOS
-- Uno a uno y haciéndolo. `modo` y `ritmo` son los del rival mientras dura el paso; `boton` es el que se ilumina
-- (1 golpe, 2 guardia, 3 esquiva, 4 habilidad). {tecla} se cambia por la del aparato que uses.
Practica.PASOS = {
	{ id = "golpe", boton = 1, veces = 3, modo = "quieto", ritmo = "lento", titulo = "¡GOLPEA!", texto = "Pulsa {tecla} cerca del muñeco" },
	{ id = "carga", boton = 1, veces = 1, modo = "quieto", ritmo = "lento", titulo = "¡CARGA!", texto = "Mantén {tecla} y suelta al llenarse" },
	{ id = "guardia", boton = 2, veces = 2, modo = "golpes", ritmo = "lento", titulo = "¡CÚBRETE!", texto = "Aviso rojo: mantén {tecla}" },
	{ id = "parada", boton = 2, veces = 1, modo = "golpes", ritmo = "lento", titulo = "¡JUSTO A TIEMPO!", texto = "Pulsa {tecla} cuando se cierre el aro" },
	{ id = "esquiva", boton = 3, veces = 2, modo = "pisoton", ritmo = "lento", titulo = "¡ESQUIVA!", texto = "Aviso naranja: pulsa {tecla}" },
	{ id = "habilidad", boton = 4, veces = 1, modo = "quieto", ritmo = "lento", titulo = "¡TU HABILIDAD!", texto = "Pulsa {tecla} cerca del muñeco" },
}
Practica.FIN = { titulo = "¡YA SABES LUCHAR!", texto = "Practica a tu ritmo" }
-- Tras un golpe recibido: qué tocaba hacer.
Practica.CONSEJO = { guardia = "Rojo: guardia", esquiva = "Naranja: esquiva", espalda = "Encara al rival" }

return Practica
