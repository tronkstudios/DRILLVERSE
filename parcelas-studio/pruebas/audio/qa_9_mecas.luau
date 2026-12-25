-- Mecas: los avisos de MecaEventos, la subida a bordo de MechaController y las habilidades. Y las cargas a medias.
local AQUI = Vector3.new(0, 4, -8)

local function juego(faltan, estado)
	H.faltan = faltan
	local W = H.cliente()
	local J = { W = W, S = W.sonido }
	J.carga = W.service("ContentProvider")
	if estado then -- una ruta que no está puede quedarse en «None» en vez de en «Failure»
		function J.carga:GetAssetFetchStatus(id)
			return if faltan and tostring(id):find(faltan) then Enum.AssetFetchStatus[estado] else Enum.AssetFetchStatus.Success
		end
	end
	local remotos = Instance.new("Folder", W.G.game:GetService("ReplicatedStorage"))
	remotos.Name = "MechaRemotes"
	J.remoto = Instance.new("RemoteEvent", remotos)
	J.remoto.Name = "Event"
	J.E = W.control("SonidoEventos")
	J.avisos = W.require("shared/Mecha/MecaEventos")
	J.config = W.require("shared/Mecha/MechaConfig")
	J.S.preload(J.E.mecas) -- con archivos que faltan, les da un momento por si solo tardan
	task.wait(1)
	return J
end
local function fin()
	H.faltan = nil
end
local function caso(nombre, fn)
	if INSTALADOS then
		H.case(nombre, function()
			fn()
			fin()
		end)
	end
end

-- Cada aviso con la ficha que manda su autor, y lo que tiene que sonar.
local AVISOS = {
	{ "hangar_elegir", { id = 3, tuyo = false, alcanza = true }, "^mecha_grip" },
	{ "hangar_sin_saldo", { id = 3, falta = 100 }, "^mecha_glitch$" },
	{ "hangar_compra", { id = 3, precio = 10, segundos = 6, posicion = AQUI }, "^meca_compra$" },
	{ "montaje_pieza", { id = 3, grupo = "brazos", indice = 2, total = 9, posicion = AQUI }, "^meca_pieza" },
	{ "montaje_listo", { id = 3, posicion = AQUI, escala = 1 }, "^meca_listo$" },
	{ "meca_equipar", { id = 3 }, "^meca_equipa$" },
	{ "meca_pintar", { id = 3, pintura = 2 }, "^meca_pinta$" },
	{ "meca_llegada", { mio = true, id = 3, posicion = AQUI, modo = "mina", escala = 1 }, "^meca_llega$" },
	{ "meca_arranque", { mio = true, id = 3, posicion = AQUI, modo = "mina", escala = 1 }, "^meca_arranca$" },
	{ "meca_guardar", { mio = true, id = 3, posicion = AQUI }, "^meca_guarda$" },
	{ "meca_paso", { mio = true, id = 3, posicion = AQUI, escala = 1, pie = "R" }, "^mecha_step" },
	{ "meca_golpe", { mio = true, id = 3, posicion = AQUI, normal = Vector3.yAxis, mineral = "stone" }, "^meca_golpe" },
	{ "meca_onda", { mio = true, id = 3, posicion = AQUI, radio = 11, rocas = {} }, "^meca_onda$" },
	{ "meca_habilidad", { mio = true, clave = "Lanza", posicion = AQUI }, "^meca_hab_Lanza$" },
	{ "meca_habilidad_lista", { clave = "Lanza" }, "^meca_habil_lista$" },
}

caso("los avisos de mecas tienen dueño y cada uno suena una vez", function()
	local J = juego()
	for _, a in AVISOS do
		cierto(J.avisos.atendido("sonido", a[1]), a[1] .. " sin atender")
		task.wait(1)
		local d = H.marca()
		J.avisos.emitir(a[1], a[2])
		igual(#H.oido(d, a[3]), 1, a[1])
		igual(#H.oido(d), if a[1] == "hangar_sin_saldo" then 2 else 1, a[1] .. ", en total")
	end
end)

caso("no queda ningún aviso emitido en el juego sin quien lo haga sonar", function()
	local J = juego()
	-- El hangar abierto es de MusicController; la mochila llena ya suena en MecaMinaController.
	local otro = { hangar_abrir = true, hangar_cerrar = true, meca_mochila_llena = true }
	local n = 0
	for ruta, texto in SOURCES do
		if ruta:find("^client/") and not ruta:find("Sonido") then
			for nombre in texto:gmatch('Eventos%.emitir%("([%w_]+)"') do
				if nombre:find("^hangar_") or nombre:find("^montaje_") or nombre:find("^meca_") then
					n += 1
					cierto(otro[nombre] or J.avisos.atendido("sonido", nombre), nombre .. " (" .. ruta .. ") sin sonido")
				end
			end
		end
	end
	cierto(n >= 16, "solo he visto " .. n)
	cierto(not J.avisos.atendido("sonido", "meca_mochila_llena"), "la mochila llena sonaría dos veces")
end)

caso("si falta el archivo de un aviso, no se atiende: sigue la reserva del hangar", function()
	for _, a in { { "meca_equipa", "meca_equipar" }, { "meca_compra", "hangar_compra" }, { "meca_pieza", "montaje_pieza" }, { "meca_listo", "montaje_listo" } } do
		for _, estado in { "Failure", "None" } do
			local J = juego("/" .. a[1], estado)
			cierto(not J.avisos.atendido("sonido", a[2]), a[2] .. " con " .. estado)
			cierto(J.avisos.atendido("sonido", "meca_golpe"), "los demás siguen")
			local d = H.marca()
			J.avisos.emitir(a[2], { posicion = AQUI })
			igual(#H.oido(d), 0, a[2])
		end
	end
	local J = juego("/meca_pieza_[12]") -- con una toma de tres, basta
	cierto(J.avisos.atendido("sonido", "montaje_pieza"), "queda una toma")
end)

-- La función de verdad de MechaController, sola: es la que hace sonar la subida a bordo.
local function sfx(J)
	local texto = SOURCES["client/Client/Controllers/MechaController"]
	local ini = texto:find("local function sfx(", 1, true)
	local cierre = select(2, texto:find("\nend\n", ini, true))
	local mundo = J.W.workspace
	local function new(clase, datos, padre)
		local x = Instance.new(clase)
		for k, v in datos do
			x[k] = v
		end
		x.Parent = padre
		return x
	end
	local fn = loadstring("local Config, SoundService, new, workspace, task, Instance, Enum, Vector3 = ...\n" .. texto:sub(ini, cierre) .. "\nreturn sfx")
	return fn(J.config, J.W.G.game:GetService("SoundService"), new, mundo, task, Instance, Enum, Vector3)
end

caso("la subida a bordo y la fusión: el Sound de MechaController lleva el archivo propio, una sola vez", function()
	local J = juego()
	local toca = sfx(J)
	local n = 0
	for nombre in J.config.Sounds do
		n += 1
		local vistos = {}
		for _ = 1, if nombre == "step" then 12 elseif nombre == "grip" then 8 else 1 do
			local d = H.marca()
			toca(nombre, AQUI)
			local l = H.oido(d)
			igual(#l, 1, nombre)
			cierto(l[1].nombre:find("^mecha_" .. nombre), nombre .. " suena con " .. l[1].nombre)
			H.near(l[1].tono, 1, 0.041, nombre .. ", tono")
			cierto(l[1].vol > 0.1 and l[1].vol < 0.5, nombre .. ", volumen " .. l[1].vol)
			vistos[l[1].nombre] = true
		end
		local cuantos = 0
		for _ in vistos do
			cuantos += 1
		end
		igual(cuantos, if nombre == "step" then 3 elseif nombre == "grip" then 2 else 1, nombre .. ", tomas distintas")
	end
	igual(n, 16, "sonidos de MechaConfig")
	J.S.setVolume("sfx", 0.5) -- ese ajuste lo pone el grupo (Audio.client): aquí no se descuenta otra vez
	local d = H.marca()
	toca("engine")
	H.near(H.oido(d)[1].vol, 0.34, 1e-6, "volumen con los efectos a medias")
	cierto(SOURCES["client/Audio"]:find("object.SoundGroup = SoundController.sfxOutput", 1, true), "Audio.client ya no mete en Efectos los sonidos sin grupo")
end)

caso("si falta un sonido de la subida a bordo, suena el de antes; y un número ya subido no se toca", function()
	local J = juego("/mecha_engine")
	igual(J.config.Sounds.engine.speed, 0.6, "velocidad de la reserva")
	local d = H.marca()
	sfx(J)("engine")
	igual(H.nombres(d), "impact_explosion_03", "reserva")
	H.faltan = nil
	local W = H.cliente()
	Instance.new("Folder", W.G.game:GetService("ReplicatedStorage")).Name = "MechaRemotes"
	local config = W.require("shared/Mecha/MechaConfig")
	config.Sounds.title.id = 123
	W.sonido.preload(W.control("SonidoEventos").mecas)
	task.wait(1)
	igual(config.Sounds.title.id, 123, "número")
end)

caso("habilidades: la clave manda, la combinada suena con las dos, y avisa una vez al estar lista", function()
	local J = juego()
	local yo = J.W.yo
	yo:SetAttribute("ConMecha", true)
	local modelo = Instance.new("Model", J.W.workspace)
	modelo:SetAttribute("OwnerUserId", yo.UserId)
	local function lanza(clave, segundo)
		J.remoto.OnClientEvent:Fire("Ability", modelo, clave, AQUI, Vector3.zAxis, 10, {}, segundo)
	end
	for _, clave in { "Embestida", "Pisoton", "Lanza", "Erupcion", "Salva", "Helice", "AgujeroNegro", "GigaFin" } do
		local d = H.marca()
		lanza(clave)
		igual(H.nombres(d), "meca_hab_" .. clave, clave)
		J.remoto.OnClientEvent:Fire("AbilityHit", clave, AQUI, 10, {})
		igual(#H.oido(d), 1, clave .. " y sus golpes")
		task.wait(1)
	end
	task.wait(20)
	local d = H.marca()
	lanza("F3_5") -- cuerpo 3 (Lanza) y compañero 5 (Salva): 11 s
	task.wait(0.5)
	lanza("Salva", true)
	task.wait(10)
	igual(#H.oido(d, "^meca_habil_lista$"), 0, "avisa antes de tiempo")
	task.wait(1)
	igual(H.nombres(d), "meca_hab_Lanza meca_hab_Salva meca_habil_lista", "combinada")
	lanza("Lanza")
	yo:SetAttribute("ConMecha", nil) -- te bajas
	d = H.marca()
	task.wait(12)
	igual(#H.oido(d), 0, "avisa sin estar a bordo")
end)

caso("los mecas de otros suenan más bajo y en su sitio", function()
	local J = juego()
	for _, nombre in { "meca_paso", "meca_llegada", "meca_arranque", "meca_guardar" } do
		local v = {}
		for i, mio in { true, false } do
			task.wait(1)
			local d = H.marca()
			J.avisos.emitir(nombre, { mio = mio, id = 2, posicion = AQUI, escala = 1, pie = "R" })
			v[i] = H.oido(d)[1]
			cierto(v[i].donde, nombre .. " sin sitio")
		end
		cierto(v[2].vol < v[1].vol * 0.6, nombre .. ": " .. v[2].vol .. " de " .. v[1].vol)
	end
end)

caso("los 42 archivos de mecas tienen quien los haga sonar", function()
	local J = juego()
	local toca = sfx(J)
	J.W.yo:SetAttribute("ConMecha", true)
	local d = H.marca()
	for _ = 1, 40 do
		for _, a in AVISOS do
			J.avisos.emitir(a[1], a[2])
			task.wait(0.4)
		end
	end
	for nombre in J.config.Sounds do
		toca(nombre)
	end
	for _, clave in { "Embestida", "Pisoton", "Lanza", "Erupcion", "Salva", "Helice", "AgujeroNegro", "GigaFin" } do
		J.remoto.OnClientEvent:Fire("Ability", J.W.workspace, clave, AQUI)
		task.wait(1)
	end
	local oidos = {}
	for _, x in H.oido(d) do
		oidos[x.nombre] = true
	end
	local n = 0
	for ruta in ARCHIVOS do
		local nombre = archivoDe(ruta)
		if nombre:find("^mech?a_") then
			n += 1
			cierto(oidos[nombre], nombre .. " no suena nunca")
		end
	end
	igual(n, 42, "archivos")
end)

caso("cargas a medias: con una toma que no está (ruta o número) suenan las demás, sin huecos", function()
	for _, estado in { "Failure", "None" } do
		local J = juego("/paso_piedra_1%.", estado)
		local d = H.marca()
		for _ = 1, 24 do
			J.S.play("paso_piedra", AQUI)
			task.wait(0.4)
		end
		igual(#H.oido(d, "^paso_piedra_[234]$"), 24, "pasos con " .. estado)
		igual(#H.oido(d), 24, "y nada más")
	end
end)

caso("un archivo que tarda no se da por perdido, y si la comprobación falla con casi todos no se descarta ninguno", function()
	for _, que in { "tarda", "falla" } do
		local W = H.cliente()
		local carga = W.service("ContentProvider")
		function carga:GetAssetFetchStatus(id)
			return if esta(id) then Enum.AssetFetchStatus.Success else Enum.AssetFetchStatus.None
		end
		H.faltan = if que == "tarda" then "/paso_piedra" else "^rbxasset"
		task.delay(if que == "tarda" then 1 else 60, function()
			H.faltan = nil
		end)
		W.sonido.preload()
		cierto(W.sonido.propio("paso_piedra"), que .. ": paso_piedra")
		cierto(W.sonido.propio("meca_golpe"), que .. ": meca_golpe")
		task.wait(61)
	end
end)

if not INSTALADOS then
	H.case("sin los archivos propios, los mecas siguen con sus reservas", function()
		local J = juego()
		for _, a in AVISOS do
			cierto(not J.avisos.atendido("sonido", a[1]), a[1])
		end
		igual(J.config.Sounds.engine.speed, 0.6, "reserva")
	end)
end
