-- Texto de cada mineral para la mochila: una descripción corta.
-- La rareza sale de su posición en la zona (Config/Fields.lua): 1 = común ... 5 = legendario.
local Minerals = {}

Minerals.RARITY = {
	{ name = "Común",      color = Color3.fromRGB(170, 176, 190) },
	{ name = "Poco común", color = Color3.fromRGB(90, 200, 110) },
	{ name = "Raro",       color = Color3.fromRGB(70, 150, 255) },
	{ name = "Épico",      color = Color3.fromRGB(175, 95, 240) },
	{ name = "Legendario", color = Color3.fromRGB(255, 190, 40) },
	{ name = "Mítico",     color = Color3.fromRGB(255, 70, 120) }, -- solo tesoros (Config/Treasures)
}

Minerals.DESCRIPTION = {
	-- Pradera Pedrusca
	["Piedra"] = "La de toda la vida. Por algo se empieza.",
	["Arcilla"] = "Blandita y naranja. Se deshace casi sola.",
	["Carbón"] = "Mancha las manos, pero se vende bien.",
	["Cobre"] = "Brilla como una moneda recién hecha.",
	["Oro"] = "El sueño de cualquier minero novato.",
	-- Bosque de Setas
	["Musgorita"] = "Piedra cubierta de musgo que huele a lluvia.",
	["Corteza"] = "Madera tan vieja que ya es piedra.",
	["Esporita"] = "Suelta un polvillo que hace estornudar.",
	["Jade"] = "Verde, liso y fresquito al tacto.",
	["Seta lunar"] = "Solo brilla cuando nadie la mira.",
	-- Playa de Coral
	["Concha"] = "Si te la acercas al oído, se oye el mar.",
	["Coral rosa"] = "Crece en ramitas. Cuidado, que pincha.",
	["Aguamarina"] = "Una gota de mar convertida en cristal.",
	["Ámbar"] = "Resina dorada con una burbuja dentro.",
	["Perla gigante"] = "A saber de qué tamaño era la ostra.",
	-- Cantera Vieja
	["Granito"] = "Dura, moteada y muy cabezota.",
	["Hierro"] = "Pesa lo suyo. Los robots lo adoran.",
	["Plata"] = "Reluce tanto que sirve de espejo.",
	["Malaquita"] = "Tiene anillos verdes, como un árbol.",
	["Diamante"] = "No hay nada más duro. Ni más caro.",
	-- Cueva de Cristal
	["Amatista"] = "Cristales morados que crecen en racimo.",
	["Fluorita"] = "Cubos perfectos de colores de caramelo.",
	["Cuarzo"] = "Transparente y afilado como el hielo.",
	["Zafiro"] = "Azul profundo, como el fondo de la cueva.",
	["Ópalo"] = "Cambia de color según lo gires.",
	-- Mina Abandonada
	["Estaño"] = "Gris y humilde, pero nunca falla.",
	["Plomo"] = "Que no se te caiga en el pie.",
	["Pirita"] = "El oro de los tontos. Engaña a cualquiera.",
	["Granate"] = "Rojo oscuro, como una granada madura.",
	["Oro antiguo"] = "Lo dejaron aquí unos mineros hace siglos.",
	-- Gruta Helada
	["Escarcha"] = "Cristalitos de hielo que nunca se derriten.",
	["Cobalto"] = "Azul intenso y frío como un témpano.",
	["Topacio azul"] = "Un trozo de cielo de invierno.",
	["Platino"] = "Más raro que el oro y el doble de serio.",
	["Corazón helado"] = "Late muy despacio. Y congela los dedos.",
	-- Volcán Burbujeante
	["Obsidiana"] = "Cristal negro nacido de la lava.",
	["Azufre"] = "Amarillo chillón. Huele fatal.",
	["Rubí"] = "Rojo fuego, forjado en el volcán.",
	["Magmita"] = "Todavía está caliente. No la guardes en el bolsillo.",
	["Corazón de lava"] = "El centro del volcán en la palma de tu mano.",
	-- Desierto de Ruinas
	["Arenisca"] = "Arena apretada durante mil años.",
	["Turquesa"] = "El azul favorito de los faraones.",
	["Lapislázuli"] = "Azul noche con motas doradas.",
	["Cornalina"] = "Naranja como un atardecer en el desierto.",
	["Ojo del faraón"] = "Dicen que te sigue con la mirada.",
	-- Islas Flotantes
	["Nubita"] = "Tan ligera que casi sale volando.",
	["Peridoto"] = "Verde lima, traído por el viento.",
	["Cuarzo rosa"] = "Rosa suave, como una nube al amanecer.",
	["Celestita"] = "Cubos azul cielo que flotan un poquito.",
	["Pluma solar"] = "Cayó de un pájaro hecho de luz.",
	-- Chatarrería de Robots
	["Chatarra"] = "Tornillos, tuercas y un trozo de tostadora.",
	["Circuitos"] = "Aún le parpadea alguna lucecita.",
	["Acero negro"] = "El blindaje de los robots más duros.",
	["Titanio"] = "Ligero, resistente y carísimo.",
	["Chip cuántico"] = "Sabe la respuesta antes de que preguntes.",
	-- Cumbre de la Tormenta
	["Pizarra"] = "Láminas grises que guardan la lluvia.",
	["Galvanita"] = "Da calambre si la tocas con las manos mojadas.",
	["Electrum"] = "Oro y plata fundidos por un rayo.",
	["Cristal de rayo"] = "Un relámpago atrapado en un cristal.",
	["Ojo del huracán"] = "Dentro hay una tormenta en miniatura.",
}

for _, item in require(script.Parent.Treasures).LIST do
	Minerals.DESCRIPTION[item.id] = item.text
end

-- De qué está hecho cada mineral al picarlo: chispas, fragmentos, rebote del taladro y (si Sonido quiere)
-- sonido. Antes salía de la zona o de la forma de su veta y la arcilla, la corteza y la arenisca soltaban
-- chispas de metal, y las cinco rocas de media docena de zonas se sentían igual.
--   stone cascote y polvo   metal chispas largas   crystal astillas   ice esquirlas y vaho
--   lava brasas y humo      cosmic fragmentos que casi flotan
Minerals.MATERIAL = {
	["Piedra"] = "stone", ["Arcilla"] = "stone", ["Carbón"] = "stone", ["Cobre"] = "metal", ["Oro"] = "metal",
	["Musgorita"] = "stone", ["Corteza"] = "stone", ["Esporita"] = "stone", ["Jade"] = "crystal", ["Seta lunar"] = "cosmic",
	["Concha"] = "crystal", ["Coral rosa"] = "crystal", ["Aguamarina"] = "crystal", ["Ámbar"] = "crystal", ["Perla gigante"] = "crystal",
	["Granito"] = "stone", ["Hierro"] = "metal", ["Plata"] = "metal", ["Malaquita"] = "crystal", ["Diamante"] = "crystal",
	["Amatista"] = "crystal", ["Fluorita"] = "crystal", ["Cuarzo"] = "crystal", ["Zafiro"] = "crystal", ["Ópalo"] = "cosmic",
	["Estaño"] = "metal", ["Plomo"] = "metal", ["Pirita"] = "metal", ["Granate"] = "crystal", ["Oro antiguo"] = "metal",
	["Escarcha"] = "ice", ["Cobalto"] = "metal", ["Topacio azul"] = "crystal", ["Platino"] = "metal", ["Corazón helado"] = "ice",
	["Obsidiana"] = "crystal", ["Azufre"] = "lava", ["Rubí"] = "crystal", ["Magmita"] = "lava", ["Corazón de lava"] = "lava",
	["Arenisca"] = "stone", ["Turquesa"] = "stone", ["Lapislázuli"] = "crystal", ["Cornalina"] = "crystal", ["Ojo del faraón"] = "metal",
	["Nubita"] = "cosmic", ["Peridoto"] = "crystal", ["Cuarzo rosa"] = "crystal", ["Celestita"] = "crystal", ["Pluma solar"] = "cosmic",
	["Chatarra"] = "metal", ["Circuitos"] = "metal", ["Acero negro"] = "metal", ["Titanio"] = "metal", ["Chip cuántico"] = "cosmic",
	["Pizarra"] = "stone", ["Galvanita"] = "metal", ["Electrum"] = "metal", ["Cristal de rayo"] = "crystal", ["Ojo del huracán"] = "cosmic",
	-- Rocas que no están en Config/Fields: sonaban y saltaban como piedra.
	["Perla"] = "crystal", ["Geoda gigante"] = "crystal",
}

return Minerals
