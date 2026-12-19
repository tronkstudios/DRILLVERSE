--!strict
-- Textos que entran al juego (DRILLVERSE, 19-12-2026). Módulo de datos que NO está conectado a nada.
--
-- josemi: «no metamos mucha historia… lo que quiero es que entiendan el juego y lo jueguen más».
-- Por eso aquí solo hay frases que dicen QUÉ HACER, más las correcciones de textos que ya existen.
-- El lore (Nubarrón, la vagoneta, el final, el diario…) se queda en PROPUESTA.md como documento
-- de fondo y no se integra.
--
-- Reglas: de 2 a 6 palabras por bocadillo, nunca más de 8; como mucho dos seguidos; nunca un botón
-- «Siguiente». Cada frase va con un gesto y una señal en el mundo (flecha, brillo), así que quien no
-- lee también sabe qué hacer. Mientras sale el bocadillo suena el balbuceo de quien habla.
-- Ids de personaje: los de Config/Quests.lua, más los vendedores nuevos (DonBellota, Champi, Pila).
-- Número de mina = número de zona de Config/Fields.lua.

local Dialogos = {}

Dialogos.MAX_PALABRAS = 8

-- Balbuceo: tono multiplica el tono del sonido base; ritmo, sílabas por segundo. Se afinan probando.
Dialogos.Voces = {
	Bujia = { tono = 1.35, ritmo = 14 },
	Azadon = { tono = 0.75, ritmo = 7 },
	Chispa = { tono = 1.5, ritmo = 16 },
	DonBellota = { tono = 1.6, ritmo = 15 },
	Champi = { tono = 0.9, ritmo = 6 },
	Pila = { tono = 1.2, ritmo = 12 },
	Mina = { tono = 1.0, ritmo = 10 }, -- personajes de mina que no tienen voz propia
}

-- Bujía: guía del primer minuto. Bocadillo sobre su cabeza; la tarjeta de GuideController sigue
-- llevando la instrucción con icono (¡Pica aquí!, ¡Vende aquí!).
Dialogos.Bujia = {
	saludo = "¡Hola! Soy Bujía. ¡A picar!", -- sustituye a hello en Quests.lua
	pica = "¡Pica esa roca!",              -- al aparecer; señala la roca
	creceLaPiedra = "¡Mira! La piedra vuelve.", -- 3.ª roca: enseña que las rocas reaparecen
	robot = "¡Toma, un robot! Pica contigo.", -- 5.ª roca: premio Minibot
	vende = "¡Ahora, a vender!",           -- señala al vendedor
	taladro = "¡Compra un taladro mejor!", -- cuando ya tiene monedas para el Taladro de mano
	mina = "¡A la mina!",                  -- siguiente destino (boca del Monte Pedrusco)
}

-- Tutorial de la Caja Fuerte (plan de regiones §5.3): sale la primera vez que un robot guarda algo.
Dialogos.CajaFuerte = {
	guardado = "¡Tu robot guardó minerales!",
	ven = "Están en la Caja Fuerte. ¡Ven!",
	vende = "¡Vende desde aquí!",
	llena = "¡Llena! Ven a vender.",
}

-- Vendedores: una frase al vender. Los mismos precios en los tres.
Dialogos.Vendedores = {
	DonBellota = { region = 1, nombre = "Don Bellota", compra = "¡Minerales! ¡Los compro todos!" },
	Champi = { region = 2, nombre = "Champi", compra = "Plop. ¿Qué me traes hoy?" },
	Pila = { region = 3, nombre = "Pila", compra = "¡Bip! Te los compro." },
}

-- Personaje de cada mina: saludo corto que sustituye a hello en Quests.lua (más corto que el de hoy).
-- Lo que pide cada uno ya lo dice la tarjeta de misión.
Dialogos.Minas = {
	[1] = { npc = "Azadon", saludo = "¡Hola! Pica y te premio." },
	[2] = { npc = "Trufa", saludo = "Aquí la piedra brota sola." },
	[3] = { npc = "Percebe", saludo = "¡Ah del taladro! ¡A pescar piedras!" },
	[4] = { npc = "Barreno", saludo = "Aquí se pica fuerte." },
	[5] = { npc = "Lumi", saludo = "Los cristales cantan. ¡Pica!" },
	[6] = { npc = "Candil", saludo = "Sigue los raíles. ¡A picar!" },
	[7] = { npc = "Nilo", saludo = "Brrr. Lo bueno, bajo el hielo." },
	[8] = { npc = "Fragua", saludo = "¡Cuidado, que quema!" },
	[9] = { npc = "Duna", saludo = "Estas ruinas eran una mina." },
	[10] = { npc = "Brisa", saludo = "¡Mira qué alto estamos!" },
	[11] = { npc = "Chatarron", saludo = "Todo esto eran robots." },
	[12] = { npc = "Voltio", saludo = "Cada rayo da energía." },
}

-- Chispa (misiones sin fin): sustituye a hello en Quests.lua.
Dialogos.Chispa = { saludo = "¿Te aburres? ¡Toma misión!" }

-- Nombre grande al entrar en cada región, sin más texto.
Dialogos.Regiones = { "Bosque Pedrusco", "Valle de las Setas Gigantes", "Tierras de la Tormenta" }

-- Misiones de Bujía (Quests.lua): solo cambian los textos; metas y premios, como estén en el place.
Dialogos.MisionesBujia = {
	[1] = "Rompe 5 rocas",
	[2] = "Vende a Don Bellota",
	[3] = "Compra el Taladro de mano",
}

-- Correcciones de textos que ya existen (no añaden historia, la quitan o la aclaran).
Dialogos.Correcciones = {
	-- Legacy.LESSONS[n].say
	Lecciones = {
		[2] = "Yo tardé en salir del Bosque.",
		[4] = "Hay bichos. ¡Ve con robots!",
		[6] = "Ese jefe es duro. ¡Tú puedes!",
	},
	-- Quitar de Legacy.HEIR_NAMES: chocan con un personaje y con una mina.
	HerederosQuitar = { "Chispa", "Coral" },
	-- Al poner número a un descendiente, quitar el tratamiento: «Abuelo Azadón» → «Azadón II».
	TratamientosQuitar = { "Abuelo", "Tío", "Doña", "Don", "Capitán", "Pilota", "Arqueóloga" },
}

return Dialogos
