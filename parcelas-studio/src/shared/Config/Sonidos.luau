-- LA MEZCLA DE LOS SONIDOS PROPIOS (25-12). Un solo sitio para decidir qué suena con cada cosa y cuánto.
-- Los archivos están igualados de nivel (recursos/sonidos/crear/taller), así que aquí los volúmenes se comparan
-- entre sí: el doble de volumen son 6 dB. Lo que se repite va bajo y sin notas; lo importante lleva más capas,
-- no más ruido. Si los archivos no están (servidor sin subirlos), no se usa nada de esto y suena lo de siempre.
local Archivos = require(script.Parent.SonidosArchivos)

local Sonidos = {}

------------------------------------------------------------------ ARCHIVOS
local base: string? = nil -- carpeta local (Studio); nil si no están copiados o aún no han contestado
local llega: () -> ()
do
	local taller = script.Parent.Parent:FindFirstChild("AudioTaller")
	local ok, clips = pcall(function()
		return taller and require(taller)
	end)
	if ok and type(clips) == "table" then
		local RunService = game:GetService("RunService")
		if clips.propios then
			base = Archivos.CARPETA
		elseif RunService:IsStudio() and RunService:IsClient() then -- pueden tardar: AudioTaller los sigue mirando un minuto
			task.spawn(function()
				local hasta = os.clock() + 61
				while not clips.propios and os.clock() < hasta do
					task.wait(0.1)
				end
				if clips.propios then
					llega()
				end
			end)
		end
	end
end

-- La carpeta instalada puede ser de antes de la música: tiene su propio testigo, que mira MusicController. Si falta,
-- quitar("mus_") deja de ofrecer esos archivos locales y queda el número subido, si lo hay.
-- Con los ambientes y sus sonidos sueltos («amb_») pasa lo mismo.
Sonidos.TESTIGO_MUSICA, Sonidos.TESTIGO_AMBIENTE = "mus_plaza", "amb_plaza"
local quitados: { [string]: boolean } = {} -- por las cuatro primeras letras del nombre
local familias: { [string]: { any } } = {}
function Sonidos.quitar(prefijo: string)
	quitados[prefijo] = true
	table.clear(familias)
end

-- Archivo propio: su ruta local en Studio, su número si se ha subido a Roblox o nil si no está en ningún sitio.
function Sonidos.ruta(archivo: string): (string | number)?
	local ficha = Archivos.lista[archivo]
	if not ficha then
		return nil
	elseif base and not quitados[string.sub(archivo, 1, 4)] then
		return base .. archivo .. ".ogg"
	end
	return if ficha[3] ~= 0 then ficha[3] else nil
end

function Sonidos.segundos(archivo: string): number
	local ficha = Archivos.lista[archivo]
	return if ficha then ficha[1] else 0
end

-- Tomas de una familia: «golpe_stone» son golpe_stone_1, _2, _3... Un nombre suelto es una sola toma.
function Sonidos.tomas(archivo: string): { any }
	local lista = familias[archivo]
	if not lista then
		lista = {}
		local sola = Sonidos.ruta(archivo)
		if sola then
			table.insert(lista, { sola, 0, 1 })
		else
			local i = 1
			while Archivos.lista[archivo .. "_" .. i] do
				local ruta = Sonidos.ruta(archivo .. "_" .. i)
				if ruta then
					table.insert(lista, { ruta, 0, 1 })
				end
				i += 1
			end
		end
		familias[archivo] = lista
	end
	return lista
end

-- ¿Están los sonidos propios? Se mira el que se instala con todos los demás.
function Sonidos.listos(): boolean
	return Sonidos.ruta(Archivos.PRUEBA) ~= nil
end

-- fn(tarde) se llama en cuanto están los sonidos propios: ya mismo (false) o, si la carpeta contesta después de arrancar,
-- cuando conteste (true). Hasta entonces suena la reserva. Si no están, nunca.
local esperan: { (boolean) -> () } = {}
function Sonidos.alLlegar(fn: (boolean) -> ())
	if Sonidos.listos() then
		fn(false)
	else
		table.insert(esperan, fn)
	end
end
function llega()
	base = Archivos.CARPETA
	table.clear(familias)
	for _, fn in esperan do
		task.spawn(fn, true)
	end
	table.clear(esperan)
end

------------------------------------------------------------------ MINERALES
-- Cada uno de los sesenta: { material, tono, segundo material (por debajo), tono del segundo }. No hay dos iguales.
Sonidos.MINERAL = {
	-- 1 Pradera Pedrusca
	["Piedra"] = { "stone", 0.95 }, ["Arcilla"] = { "soft", 1 }, ["Carbón"] = { "coal", 0.95 }, ["Cobre"] = { "metal", 0.92 }, ["Oro"] = { "gold", 1 },
	-- 2 Bosque de Setas
	["Musgorita"] = { "soft", 1.12 }, ["Corteza"] = { "wood", 1 }, ["Esporita"] = { "soft", 1.3, "shell", 0.7 }, ["Jade"] = { "crystal", 0.74 }, ["Seta lunar"] = { "cosmic", 1, "wood", 1.3 },
	-- 3 Playa de Coral
	["Concha"] = { "shell", 1 }, ["Coral rosa"] = { "shell", 0.84 }, ["Aguamarina"] = { "crystal", 1.02 }, ["Ámbar"] = { "shell", 0.74, "wood", 1.25 }, ["Perla gigante"] = { "shell", 1.24, "crystal", 0.9 },
	-- 4 Cantera Vieja
	["Granito"] = { "stone", 0.84 }, ["Hierro"] = { "metal", 0.82 }, ["Plata"] = { "metal", 1.2 }, ["Malaquita"] = { "crystal", 0.82, "stone", 1.1 }, ["Diamante"] = { "crystal", 1.32, "gold", 1.4 },
	-- 5 Cueva de Cristal
	["Amatista"] = { "crystal", 0.92 }, ["Fluorita"] = { "crystal", 1.08 }, ["Cuarzo"] = { "crystal", 1.18 }, ["Zafiro"] = { "crystal", 0.86, "ice", 0.9 }, ["Ópalo"] = { "cosmic", 1.12, "crystal", 1.2 },
	-- 6 Mina Abandonada
	["Estaño"] = { "metal", 1.08 }, ["Plomo"] = { "metal", 0.7 }, ["Pirita"] = { "gold", 1.18, "coal", 1.1 }, ["Granate"] = { "crystal", 0.96, "coal", 0.9 }, ["Oro antiguo"] = { "gold", 0.86, "stone", 0.8 },
	-- 7 Gruta Helada
	["Escarcha"] = { "ice", 1.1 }, ["Cobalto"] = { "metal", 0.98, "ice", 1 }, ["Topacio azul"] = { "ice", 1.24, "crystal", 1.1 }, ["Platino"] = { "gold", 1.26, "ice", 1.1 }, ["Corazón helado"] = { "ice", 0.84, "crystal", 0.8 },
	-- 8 Volcán Burbujeante
	["Obsidiana"] = { "coal", 1.2, "crystal", 0.7 }, ["Azufre"] = { "soft", 0.9, "lava", 1.2 }, ["Rubí"] = { "crystal", 1.12, "lava", 1.1 }, ["Magmita"] = { "lava", 1 }, ["Corazón de lava"] = { "lava", 0.84, "cosmic", 0.8 },
	-- 9 Desierto de Ruinas
	["Arenisca"] = { "soft", 0.84, "stone", 1.2 }, ["Turquesa"] = { "stone", 1.26, "shell", 0.9 }, ["Lapislázuli"] = { "crystal", 0.79, "stone", 0.95 }, ["Cornalina"] = { "shell", 0.92, "crystal", 1.05 }, ["Ojo del faraón"] = { "gold", 0.94, "cosmic", 0.9 },
	-- 10 Islas Flotantes
	["Nubita"] = { "soft", 1.45, "cosmic", 1.5 }, ["Peridoto"] = { "crystal", 1.24 }, ["Cuarzo rosa"] = { "crystal", 1, "shell", 1.1 }, ["Celestita"] = { "cosmic", 1.22, "crystal", 1.3 }, ["Pluma solar"] = { "gold", 1.36, "cosmic", 1.3 },
	-- 11 Chatarrería de Robots
	["Chatarra"] = { "metal", 0.76, "coal", 1 }, ["Circuitos"] = { "metal", 1.32, "shell", 1.3 }, ["Acero negro"] = { "metal", 0.65 }, ["Titanio"] = { "metal", 1.14, "gold", 1.2 }, ["Chip cuántico"] = { "cosmic", 1.32, "metal", 1.4 },
	-- 12 Cumbre de la Tormenta
	["Pizarra"] = { "stone", 1.12, "shell", 0.76 }, ["Galvanita"] = { "metal", 1.02, "cosmic", 1.1 }, ["Electrum"] = { "gold", 1.1, "cosmic", 1.15 }, ["Cristal de rayo"] = { "crystal", 1.27, "cosmic", 1.4 }, ["Ojo del huracán"] = { "cosmic", 0.84, "ice", 0.8 },
}
Sonidos.RAREZA_TONO = { 0.95, 0.98, 1.02, 1.05, 1.08 } -- mineral que no esté en la tabla
Sonidos.PERLA = { "shell", 1.3, "crystal", 1.2 }

-- Material de RockFeel (seis) → archivo, para minerales nuevos.
Sonidos.MATERIAL = { stone = "stone", metal = "metal", crystal = "crystal", ice = "ice", lava = "lava", cosmic = "cosmic", soft = "soft", coal = "coal", gold = "gold", wood = "wood", shell = "shell" }

-- Con qué raspa la broca cada material: { bucle, tono }.
Sonidos.ROCE = {
	stone = { "roce_duro", 1 }, coal = { "roce_duro", 1.12 }, lava = { "roce_duro", 0.84 }, soft = { "roce_blando", 1 }, wood = { "roce_blando", 1.18 },
	metal = { "roce_metal", 1 }, gold = { "roce_metal", 1.16 }, crystal = { "roce_brillante", 1 }, ice = { "roce_brillante", 0.88 }, shell = { "roce_brillante", 0.94 }, cosmic = { "roce_brillante", 1.14 },
}

-- Profundidad. Cada capa baja un poco el tono, suma su propio carácter (hondo_golpe_N y hondo_rotura_N) y abre el eco.
-- 1 tierra suelta · 2 guijarros que ruedan · 3 hueco que contesta · 4 veta que canta · 5 abismo · 6 corazón de la montaña
Sonidos.CAPA = {
	{ tono = 1, golpe = 0, rotura = 0.2, eco = -80, cola = 1 },
	{ tono = 0.98, golpe = 0.1, rotura = 0.24, eco = -26, cola = 1.1 },
	{ tono = 0.955, golpe = 0.13, rotura = 0.27, eco = -22, cola = 1.5 },
	{ tono = 0.93, golpe = 0.13, rotura = 0.27, eco = -19, cola = 1.9 },
	{ tono = 0.905, golpe = 0.17, rotura = 0.33, eco = -17, cola = 2.4 },
	{ tono = 0.88, golpe = 0.16, rotura = 0.36, eco = -15, cola = 2.9 },
}

-- Motor según el taladro (Config/Drills, 1 a 14): cuatro voces, de juguete a turbina.
function Sonidos.motorDe(taladro: number?): string
	local id = taladro or 1
	return "motor_" .. (if id >= 12 then 4 elseif id >= 9 then 3 elseif id >= 5 then 2 else 1)
end

------------------------------------------------------------------ SONIDOS
-- { capas, separación mínima, importancia (1 adorno, 3 nunca se pierde), segundos que baja la música }
-- Una capa: { archivo, volumen, vary = cuánto cambia de tono, delay = segundos, voices }
local D: { [string]: any } = {}
local function def(nombre: string, capas: { any }, o: any?)
	D[nombre] = o or {}
	D[nombre].capas = capas
end

for _, m in { "stone", "soft", "coal", "metal", "gold", "crystal", "ice", "lava", "cosmic", "wood", "shell" } do
	def("hit_" .. m, { { "golpe_" .. m, 0.4, vary = 0.022 } }, { gap = 0.03, priority = 2, grupo = "contacto" })
	def("crack_" .. m, { { "grieta_" .. m, 0.28, vary = 0.04 } }, { gap = 0.06, priority = 1, grupo = "contacto" })
	def("break_" .. m, { { "rotura_" .. m, 0.56, vary = 0.03 } }, { priority = 3, grupo = "contacto" })
end
for n = 1, 6 do
	if n > 1 then -- en la primera capa solo se oye el mineral
		def("hondo_golpe_" .. n, { { "hondo_golpe_" .. n, 1, vary = 0.02 } }, { gap = 0.08, priority = 1, grupo = "contacto" }) -- el volumen, en CAPA
	end
	def("hondo_rotura_" .. n, { { "hondo_rotura_" .. n, 1, vary = 0.02 } }, { gap = 0.12, priority = 2, grupo = "contacto" })
	def("capa_llega_" .. n, { { "capa_llega_" .. n, 0.5, vary = 0 } }, { gap = 1, priority = 3, duck = 1.8 })
end
for r = 2, 5 do
	def("rareza_" .. r, { { "rareza_" .. r, ({ 0, 0.16, 0.2, 0.26, 0.34 })[r], vary = 0 } }, { gap = 0.1, priority = 3, duck = ({ 0, 0, 0, 0.9, 1.6 })[r] })
end
def("muerde", { { "muerde", 0.4, vary = 0.03 } }, { gap = 0.25, priority = 3, grupo = "contacto" }) -- la broca clava los dientes: primer contacto
def("cede", { { "cede", 0.36, vary = 0.03 } }, { gap = 0.2, priority = 2, grupo = "contacto" }) -- último golpe, antes de que el servidor conteste
def("debil", { { "debil", 0.4, vary = 0.02 } }, { gap = 0.08, priority = 3, grupo = "contacto" })
def("taladro_arranca", { { "taladro_arranca", 0.09, vary = 0.02 } }, { gap = 0.5, priority = 1, grupo = "contacto" })
def("taladro_para", { { "taladro_para", 0.07, vary = 0.02 } }, { gap = 0.5, priority = 1, grupo = "contacto" })
def("shine_3", { { "brillo_3", 0.07, vary = 0.02 } }, { gap = 0.12, priority = 1 })
def("shine_4", { { "brillo_4", 0.085, vary = 0.02 } }, { gap = 0.12, priority = 1 })
def("shine_5", { { "brillo_5", 0.1, vary = 0.01 } }, { gap = 0.2, priority = 1 })
def("stage", { { "etapa", 0.46, vary = 0.02 } }, { gap = 0.1, priority = 1, grupo = "contacto" })
def("streak", { { "racha", 0.19, vary = 0 } }, { priority = 3 })
def("streak_big", { { "racha_10", 0.34, vary = 0 } }, { gap = 1, priority = 3, duck = 0.9 })
def("pickup", { { "recoge", 0.2, vary = 0.01 } }, { gap = 0.025, priority = 1 })

-- Bloque de la Suerte: la sintonía del juego se queda a medias hasta que lo abres
def("suerte_aparece", { { "suerte_aparece", 0.4, vary = 0 } }, { gap = 1, priority = 3, duck = 1.4 })
def("suerte_golpe", { { "suerte_golpe", 0.42, vary = 0.012 } }, { gap = 0.03, priority = 2, grupo = "contacto" })
for e = 1, 3 do
	def("suerte_grieta_" .. e, { { "suerte_grieta_" .. e, 0.42 + 0.04 * e, vary = 0 } }, { gap = 0.3, priority = 3, duck = 0.8 })
end
def("suerte_aguanta", { { "suerte_aguanta", 0.34, vary = 0 } }, { gap = 1, priority = 3, duck = 0.9 })
def("suerte_estallido", { { "suerte_estallido", 0.8, vary = 0 } }, { gap = 0.5, priority = 3, duck = 2.4 })

-- Capas de la mina: el suelo cruje, cede y caes a la siguiente
def("capa_agotada", { { "capa_agotada", 0.34, vary = 0 }, { "capa_tiembla", 0.46, vary = 0 } }, { gap = 1, priority = 3, duck = 1.2 })
def("capa_quiebra", { { "capa_quiebra", 0.62, vary = 0 } }, { gap = 1, priority = 3, duck = 1.6 })
def("capa_caida", { { "capa_caida", 0.32, vary = 0 } }, { gap = 0.6, priority = 3 })
def("capa_lista", { { "capa_lista", 0.32, vary = 0 } }, { gap = 1, priority = 2 })
def("capa_fondo", { { "capa_fondo", 0.46, vary = 0 } }, { gap = 2, priority = 3, duck = 2.4 })
def("capa_sube", { { "capa_sube", 0.28, vary = 0 } }, { gap = 1, priority = 2 })
def("planta_down", { { "planta_baja", 0.5, vary = 0 } }, { gap = 1.5, priority = 3, duck = 1.4 })
def("mine_enter", { { "mina_entra", 0.42, vary = 0 } }, { gap = 2, priority = 3 })

-- Dinero y avance. Comprar y mejorar son familia: si suenan a la vez, manda la mejora
def("sell", { { "venta", 0.38, vary = 0.01 } }, { gap = 0.1, priority = 3 })
def("sell_more", { { "venta_buena", 0.4, vary = 0 } }, { gap = 0.3, priority = 3, duck = 0.8 })
def("sell_big", { { "venta_grande", 0.48, vary = 0 } }, { gap = 1, priority = 3, duck = 1.6 })
def("buy", { { "compra", 0.38, vary = 0.01 } }, { gap = 0.06, priority = 3, family = "compra", rank = 1 })
def("upgrade", { { "mejora", 0.38, vary = 0 } }, { gap = 0.25, priority = 3, family = "compra", rank = 2 })
def("unlock", { { "desbloqueo", 0.46, vary = 0 } }, { gap = 0.8, priority = 3, duck = 1.7 })
def("level_up", { { "nivel", 0.44, vary = 0 } }, { gap = 1, priority = 3, duck = 1.5 })
def("rebirth", { { "renacer", 0.5, vary = 0 } }, { gap = 2, priority = 3, duck = 2.6 })
def("travel", { { "viaje", 0.32, vary = 0 } }, { gap = 3, priority = 3 })
def("reward", { { "mision_hecha", 0.4, vary = 0 } }, { gap = 0.5, priority = 3 })
def("quest_new", { { "mision_nueva", 0.3, vary = 0 } }, { gap = 0.8, priority = 3 })
def("notice", { { "aviso", 0.28, vary = 0 } }, { gap = 0.5, priority = 3 })
def("bag_almost", { { "bolsa_casi", 0.3, vary = 0 } }, { gap = 3, priority = 3 })
def("flake", { { "cascabel_copo", 0.28, vary = 0.03 } }, { gap = 0.25, priority = 2 })
for g, v in { 0.28, 0.3, 0.34, 0.4, 0.48 } do
	def("reveal_" .. g, { { "premio_" .. g, v, vary = 0 } }, { gap = 0.1, priority = 3, duck = ({ nil, nil, 0.9, 1.4, 2 })[g] })
end
def("reveal_6", { { "premio_6", 0.52, vary = 0 } }, { gap = 1, priority = 3, duck = 2.8 })

-- Menús y guía
def("click", { { "clic", 0.22, vary = 0.02 } }, { gap = 0.04, priority = 1 })
def("error", { { "ui_no", 0.3, vary = 0 } }, { gap = 0.6, priority = 3 })
def("ui_abrir", { { "ui_abrir", 0.24, vary = 0 } }, { gap = 0.1, priority = 2 })
def("ui_cerrar", { { "ui_cerrar", 0.2, vary = 0 } }, { gap = 0.1, priority = 2 })
def("ui_pestana", { { "ui_pestana", 0.2, vary = 0.01 } }, { gap = 0.04, priority = 1 })
def("ui_elige", { { "ui_elige", 0.24, vary = 0 } }, { gap = 0.06, priority = 2 })
def("ui_contador", { { "ui_contador", 0.12, vary = 0.01 } }, { gap = 0.03, priority = 1 })
def("ui_no", { { "ui_no", 0.28, vary = 0 } }, { gap = 0.25, priority = 3 })
def("guia_paso", { { "guia_paso", 0.34, vary = 0 } }, { gap = 0.5, priority = 3 })
def("guia_destino", { { "guia_destino", 0.26, vary = 0 } }, { gap = 0.5, priority = 2 })
def("guia_fin", { { "guia_fin", 0.44, vary = 0 } }, { gap = 2, priority = 3, duck = 1.8 })
def("bujia_habla", { { "bujia", 0.13, vary = 0.06 } }, { gap = 0.045, priority = 1 })

-- Geodas (los decide el lote de geodas; aquí solo están los archivos)
def("geoda_muerde", { { "geoda_muerde", 0.42, vary = 0.02 } }, { gap = 0.3, priority = 3 })
def("geoda_grieta", { { "geoda_grieta", 0.4, vary = 0.03 } }, { gap = 0.03, priority = 3 }) -- se cuentan: tienen que oírse todas
def("geoda_abre", { { "geoda_abre", 0.46, vary = 0 } }, { gap = 0.2, priority = 3 })
def("geoda_ojos", { { "geoda_ojos", 0.34, vary = 0 } }, { gap = 0.5, priority = 3 })
def("geoda_golpe", { { "geoda_golpe", 0.5, vary = 0.03 } }, { gap = 0.12, priority = 3 })
def("geoda_estallido", { { "geoda_estallido", 0.6, vary = 0 } }, { gap = 1, priority = 3 })
def("geoda_pose", { { "geoda_pose", 0.5, vary = 0 } }, { gap = 2, priority = 3 })
def("geoda_contacto", { { "geoda_contacto", 0.42, vary = 0.02 } }, { gap = 0.05, priority = 3 }) -- cada golpe de la broca: el tono lo sube quien llama
def("geoda_dentro", { { "geoda_dentro", 0.5, vary = 0 } }, { gap = 0.6, priority = 3 }) -- dos golpes sordos desde dentro
def("geoda_punta", { { "geoda_punta", 0.48, vary = 0 } }, { gap = 0.6, priority = 3 }) -- la punta dorada asoma por la roca
def("geoda_robot", { { "geoda_robot", 0.52, vary = 0 } }, { gap = 1, priority = 3 }) -- sale el robot: remate de 1,8 s
def("geoda_meca", { { "geoda_meca", 0.66, vary = 0 } }, { gap = 3, priority = 3 }) -- el meca revienta la roca: estallido y tema, 6,7 s

-- Ayudantes: máquinas pequeñas, siempre por debajo de lo tuyo. La voz de cada oficio la pone SoundController.ayudante
for nombre, v in { hola = 0, sale = 0.2, vuelve = 0.2, recoge = 0.3, paso = 0.07, pica = 0.13, carga = 0.13, llena = 0.2, vende = 0.24, feliz = 0, duerme = 0.14 } do
	if v > 0 then
		def("ayudante_" .. nombre, { { "ayudante_" .. nombre, v, vary = 0.03 } }, { gap = if nombre == "paso" or nombre == "pica" then 0.05 else 0.2, priority = if v < 0.15 then 1 else 2 })
	end
end
for _, rol in { "picador", "acarreador", "buscador", "mecanico", "especialista", "guardian" } do
	for frase, v in { alegre = 0.2, si = 0.17, pregunta = 0.17 } do
		def("voz_" .. rol .. "_" .. frase, { { "voz_" .. rol .. "_" .. frase, v, vary = 0.02 } }, { gap = 0.25, priority = 2 })
	end
end
def("robotCobra", { { "ayudante_vende", 0.26, vary = 0.02 } }, { gap = 0.6, priority = 2 })

-- Pasos y sonidos sueltos del mundo (SonidoMundo): cerca del suelo de lo que se oye
for suelo, v in { hierba = 0.1, tierra = 0.1, piedra = 0.09, madera = 0.09, arena = 0.11, nieve = 0.11, metal = 0.075, cristal = 0.075 } do
	def("paso_" .. suelo, { { "paso_" .. suelo, v, vary = 0.05 } }, { gap = 0.12, priority = 1 })
end
for nombre, v in {
	amb_pajaro = 0.2, amb_rana = 0.15, amb_rafaga = 0.1, amb_trueno = 0.17, amb_pico = 0.16, gota = 0.2, piedrita = 0.15,
	tintineo = 0.13, hielo_cruje = 0.18, burbuja = 0.14, madera_cruje = 0.16, chapa_lejos = 0.15, zumbido = 0.09,
} do
	def(nombre, { { nombre, v, vary = 0.07 } }, { gap = 1, priority = 1, grupo = "ambiente" })
end

-- Mundo y suceso de la plaza
def("chispa_mundo", { { "chispa_mundo", 0.1, vary = 0.08 } }, { gap = 0.3, priority = 1 })
def("destello_mundo", { { "destello_mundo", 0.1, vary = 0.05 } }, { gap = 0.3, priority = 1 })
def("vapor_mundo", { { "vapor_mundo", 0.12, vary = 0.08 } }, { gap = 0.3, priority = 1 })
def("burbuja_mundo", { { "burbuja_mundo", 0.12, vary = 0.1 } }, { gap = 0.2, priority = 1 })
def("megaveta_aviso", { { "megaveta_aviso", 0.4, vary = 0 } }, { gap = 2, priority = 3, duck = 1.6 })
def("megaveta_sale", { { "megaveta_sale", 0.5, vary = 0 } }, { gap = 2, priority = 3, duck = 2 })
def("megaveta_raiz", { { "megaveta_raiz", 0.42, vary = 0 } }, { gap = 0.3, priority = 3 })
def("megaveta_rota", { { "megaveta_rota", 0.62, vary = 0 } }, { gap = 2, priority = 3, duck = 3 })
def("trineo_sube", { { "trineo_sube", 0.36, vary = 0 } }, { gap = 0.5, priority = 3 })
def("trineo_baja", { { "trineo_baja", 0.34, vary = 0 } }, { gap = 0.5, priority = 3 })

-- Mecas: los dieciséis sonidos de MechaConfig.Sounds y los sucesos de MecaEventos
for nombre, v in { jaw_open = 0.3, steam = 0.18, grip = 0.24, step = 0.3, vault = 0.26, jaw_close = 0.34, sit = 0.26, key = 0.26, system = 0.24, engine = 0.34, thrusters = 0.3, title = 0.4, fusion_fly = 0.3, fusion_lock = 0.36, fusion_boom = 0.46, glitch = 0.16 } do
	def("mecha_" .. nombre, { { "mecha_" .. nombre, v, vary = 0.03 } }, { gap = 0.05, priority = if nombre == "step" then 2 else 3 })
end
for nombre, v in { compra = 0.5, pieza = 0.34, listo = 0.42, equipa = 0.36, pinta = 0.26, llega = 0.46, arranca = 0.36, guarda = 0.3, golpe = 0.4, onda = 0.4, habil_lista = 0.22 } do
	def("meca_" .. nombre, { { "meca_" .. nombre, v, vary = if v < 0.4 then 0.03 else 0 } }, { gap = 0.06, priority = 3, duck = if nombre == "compra" then 2 else nil })
end
for _, clave in { "Embestida", "Pisoton", "Lanza", "Erupcion", "Salva", "Helice", "AgujeroNegro", "GigaFin" } do
	def("meca_hab_" .. clave, { { "meca_hab_" .. clave, if clave == "GigaFin" then 0.56 else 0.46, vary = 0.02 } }, { gap = 0.3, priority = 3 })
end

-- Bucles (SoundController.bucle): { volumen de cerca, studs hasta donde se oyen (0 = 2D), grupo de mezcla }
Sonidos.BUCLES = {
	ayudante_taladro = { 0.1, 60 }, trineo_marcha = { 0.24, 70 }, viento_marcha = { 0.12, 0, "ambiente" }, riel_marcha = { 0.2, 80 },
	cascada_agua = { 0.26, 110, "ambiente" }, cascada_hielo = { 0.22, 100, "ambiente" }, cascada_lava = { 0.26, 100, "ambiente" }, cascada_arena = { 0.18, 90, "ambiente" }, cascada_chispa = { 0.16, 80, "ambiente" }, cascada_aceite = { 0.2, 80, "ambiente" },
	maquina = { 0.14, 70, "ambiente" }, vapor = { 0.1, 60, "ambiente" }, fuego = { 0.16, 60, "ambiente" }, hangar = { 0.14, 0, "ambiente" }, suerte_llama = { 0.24, 90 },
	motor_1 = { 0.17, 0, "contacto" }, motor_2 = { 0.17, 0, "contacto" }, motor_3 = { 0.18, 0, "contacto" }, motor_4 = { 0.17, 0, "contacto" }, roce_duro = { 0.17, 0, "contacto" }, roce_blando = { 0.18, 0, "contacto" }, roce_metal = { 0.15, 0, "contacto" }, roce_brillante = { 0.12, 0, "contacto" },
}

------------------------------------------------------------------ MÚSICA Y AMBIENTE (MusicController)
-- Cada zona, la misma pieza en dos mezclas (paseando y picando) y su volumen en cada una. Va por debajo de los golpes.
local function zona(nombre: string)
	return { { calma = "mus_" .. nombre .. "_calma", viva = "mus_" .. nombre .. "_viva", volumen = { 0.38, 0.44 } } }
end
local function una(nombre: string, volumen: number)
	return { { calma = "mus_" .. nombre, volumen = { volumen } } }
end
Sonidos.MUSICA = {
	hub = una("plaza", 0.4), menu = una("menu", 0.44), hangar = una("hangar", 0.4), cueva = una("cueva", 0.36), bosque = zona("pradera"),
	meadow = zona("pradera"), mushroom = zona("setas"), coral = zona("coral"), quarry = zona("cantera"), crystal = zona("cristal"), mine = zona("mina"),
	ice = zona("hielo"), volcano = zona("volcan"), ruins = zona("ruinas"), islands = zona("islas"), scrap = zona("chatarra"), storm = zona("tormenta"),
}
Sonidos.MUSICA_NAVIDAD = { hub = una("navidad", 0.4) } -- con la Navidad encendida; el resto de sitios no cambia
Sonidos.DESCANSO = { zona = { 20, 40 }, cueva = { 12, 22 }, hub = { 10, 18 }, menu = { 2, 4 }, hangar = { 6, 12 } } -- s sin música entre vuelta y vuelta
-- Fondo de cada sitio: [contexto] = { archivo, volumen, velocidad }. Es un bucle sin nada que se reconozca al repetirse.
Sonidos.AMBIENTE = {
	hub = { "amb_plaza", 0.18 }, bosque = { "amb_pradera", 0.24 }, hangar = { "hangar", 0.16 }, cueva = { "amb_cueva", 0.28 },
	meadow = { "amb_pradera", 0.24 }, mushroom = { "amb_setas", 0.22 }, coral = { "amb_coral", 0.28 }, quarry = { "amb_cantera", 0.24 },
	crystal = { "amb_cristal", 0.24 }, mine = { "amb_mina", 0.26 }, ice = { "amb_hielo", 0.24 }, volcano = { "amb_volcan", 0.24 },
	ruins = { "amb_ruinas", 0.24 }, islands = { "amb_islas", 0.24 }, scrap = { "amb_chatarra", 0.2 }, storm = { "amb_tormenta", 0.24 },
}
-- Y lo que se reconoce va suelto: { sonido, cada cuántos segundos (de, a), a qué altura sobre ti (de, a) }. Sin altura, lejano.
Sonidos.SUELTOS = {
	hub = { { "amb_pajaro", 10, 22, 10, 22 } },
	meadow = { { "amb_pajaro", 5, 12, 8, 22 } },
	mushroom = { { "amb_rana", 7, 16, -2, 1 }, { "burbuja", 10, 22, -2, 3 }, { "amb_pajaro", 16, 34, 12, 24 } },
	coral = { { "burbuja", 9, 20, -2, 1 }, { "amb_rafaga", 16, 34 } },
	quarry = { { "amb_pico", 14, 30, 2, 12 }, { "piedrita", 9, 20, 2, 10 } },
	crystal = { { "tintineo", 6, 14, 4, 16 }, { "gota", 8, 18, 2, 12 } },
	mine = { { "madera_cruje", 9, 20, 3, 12 }, { "gota", 7, 16, 2, 12 }, { "amb_pico", 24, 50, 0, 8 } },
	ice = { { "hielo_cruje", 8, 18, 0, 12 }, { "amb_rafaga", 13, 28 } },
	volcano = { { "burbuja", 5, 12, -2, 1 }, { "piedrita", 11, 24, 4, 14 } },
	ruins = { { "amb_rafaga", 9, 20 }, { "piedrita", 11, 24, 2, 8 } },
	islands = { { "amb_rafaga", 9, 20 }, { "amb_pajaro", 9, 20, 2, 20 } },
	scrap = { { "chapa_lejos", 8, 18, 2, 14 }, { "zumbido", 9, 20, 1, 8 } },
	storm = { { "amb_trueno", 13, 30 }, { "amb_rafaga", 10, 22 } },
	cueva = { { "gota", 7, 16, 2, 12 }, { "piedrita", 14, 30, 4, 14 } }, -- más lo de su zona que también pasa bajo tierra
}
Sonidos.SUELTOS.bosque = Sonidos.SUELTOS.meadow
Sonidos.BAJO_TIERRA = { burbuja = true, tintineo = true, madera_cruje = true, hielo_cruje = true, chapa_lejos = true, zumbido = true }

-- Qué se pisa: por el material de la pieza y, si es plástico (casi todo el mapa), por la zona en la que estás.
Sonidos.PISO = {
	Grass = "hierba", LeafyGrass = "hierba", Ground = "tierra", Mud = "tierra", Fabric = "tierra", Wood = "madera", WoodPlanks = "madera",
	Sand = "arena", Salt = "arena", Snow = "nieve", Ice = "cristal", Glacier = "cristal", Glass = "cristal", Metal = "metal",
	DiamondPlate = "metal", CorrodedMetal = "metal", Foil = "metal", Slate = "piedra", Rock = "piedra", Basalt = "piedra", Brick = "piedra",
	Cobblestone = "piedra", Concrete = "piedra", Granite = "piedra", Marble = "piedra", Limestone = "piedra", Pavement = "piedra",
	Sandstone = "piedra", Asphalt = "piedra", Pebble = "piedra", CrackedLava = "piedra",
}
Sonidos.PISO_ZONA = {
	hub = "piedra", bosque = "hierba", meadow = "hierba", mushroom = "tierra", coral = "arena", quarry = "piedra", crystal = "piedra", mine = "tierra",
	ice = "nieve", volcano = "piedra", ruins = "arena", islands = "hierba", scrap = "metal", storm = "piedra", cueva = "piedra",
}

-- Convierte la tabla en capas de SoundController. Un sonido al que le falte un archivo se queda fuera: suena el de siempre.
function Sonidos.definiciones(): { [string]: any }
	local lista = {}
	if not Sonidos.listos() then
		return lista
	end
	for nombre, dato in D do
		local layers, entero = {}, true
		for _, capa in dato.capas do
			local tomas = Sonidos.tomas(capa[1])
			if #tomas == 0 then
				entero = false
				break
			end
			table.insert(layers, { takes = tomas, volume = capa[2], vary = capa.vary, delay = capa.delay, speed = capa.speed, voices = capa.voices, grupo = dato.grupo })
		end
		if entero then
			lista[nombre] = {
				layers = layers, gap = dato.gap, priority = dato.priority, duck = dato.duck, family = dato.family, rank = dato.rank,
			}
		end
	end
	return lista
end
Sonidos.TABLA = D -- para las pruebas

-- Los catorce instrumentos de Shared/Firmas: { archivo, volumen }. Todos en do y todos cambian de tono.
Sonidos.INSTRUMENTOS = {
	campana = { "inst_campana", 0.17 }, madera = { "inst_madera", 0.2 }, metal = { "inst_metal", 0.16 }, cristal = { "inst_cristal", 0.18 }, hielo = { "inst_hielo", 0.17 },
	tambor = { "inst_tambor", 0.3 }, destello = { "inst_destello", 0.12 }, coro = { "inst_coro", 0.13 }, chispa = { "inst_chispa", 0.12 }, fuego = { "inst_fuego", 0.17 },
	estallido = { "inst_estallido", 0.22 }, monedas = { "inst_monedas", 0.2 }, fanfarria = { "inst_fanfarria", 0.3 }, fanfarriaMayor = { "inst_fanfarriaMayor", 0.34 },
}
function Sonidos.instrumento(nombre: string): any?
	local own = Sonidos.INSTRUMENTOS[nombre]
	local ruta = own and Sonidos.ruta(own[1])
	return if ruta then { { ruta, 0, 1 }, 1, own[2], Sonidos.segundos(own[1]) } else nil
end

return Sonidos
