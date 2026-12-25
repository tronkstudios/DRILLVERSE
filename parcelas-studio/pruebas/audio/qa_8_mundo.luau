-- Pasos, cascadas, sonidos sueltos y fondo de cada zona (SonidoMundo y Sonidos.AMBIENTE).
local PLAZA = Vector3.new(0, 12, 0)
local FONDOS = ARCHIVOS["rbxasset://sounds/drillverse_2512/amb_plaza.ogg"] ~= nil -- con --ambientes
local FONDO = { "pradera", "setas", "coral", "cantera", "cristal", "mina", "hielo", "volcan", "ruinas", "islas", "chatarra", "tormenta" }

local function juego(o)
	o = o or {}
	local W = H.cliente({ posicion = PLAZA })
	local mapa = Instance.new("Folder", W.workspace)
	mapa.Name = "Map"
	local campos = W.require("shared/Config/Fields")
	for id, campo in campos do
		local parcela = Instance.new("Model", mapa)
		parcela.Name = campo.name
		if id ~= 10 then
			parcela:SetAttribute("Cueva", 12)
		end
	end
	local J = { W = W, campos = campos, mapa = mapa, cuerpo = W.yo.Character, raiz = W.yo.Character.HumanoidRootPart }
	J.humano = J.cuerpo:FindFirstChildOfClass("Humanoid")
	J.humano.FloorMaterial = Enum.Material.SmoothPlastic
	local corre = Instance.new("Sound", J.raiz)
	corre.Name, corre.Volume = "Running", 0.5
	J.corre = corre
	J.M = W.control("MusicController")
	J.mundo = W.control("SonidoMundo")
	function J.ir(p)
		J.raiz.Position = p
		W.camara.CFrame = CFrame.new(p.X, p.Y + 6, p.Z + 12)
	end
	function J.zona(id, dy)
		J.ir(campos[id].center + Vector3.new(0, 3 - (dy or 0), 0))
	end
	function J.anda(velocidad, segundos) -- va y viene por la zona, sin salir de ella
		local ida = J.raiz.Position
		local t, sentido, x = 0, 1, 0
		while t < segundos do
			local ini = CLOCK.now
			task.wait(1 / 30) -- un fotograma del reloj simulado
			local dt = CLOCK.now - ini
			t += dt
			x += velocidad * dt * sentido
			if math.abs(x) > 25 then
				sentido = -sentido
			end
			J.ir(ida + Vector3.new(x, 0, 0))
		end
		J.ir(ida)
	end
	J.M.start()
	J.mundo.start()
	task.wait(1)
	return J
end
local function abiertos(patron)
	local l = {}
	for s in ABIERTOS do
		local n = archivoDe(s.SoundId)
		if s.IsPlaying and s.Volume > 0.002 and n:find(patron) then
			table.insert(l, s)
		end
	end
	return l
end

if not INSTALADOS then
	H.case("sin los archivos propios no cambia nada: siguen los pasos de Roblox", function()
		local J = juego()
		J.anda(16, 5)
		igual(#H.oido(0, "^paso_"), 0, "pasos")
		igual(J.corre.Volume, 0.5, "volumen de los pasos de Roblox")
	end)
end
local function caso(nombre, fn)
	if INSTALADOS then
		H.case(nombre, fn)
	end
end

caso("pasos: uno cada zancada, según el suelo y la zona, y ninguno al parar, saltar, montar o viajar", function()
	local J = juego()
	igual(J.corre.Volume, 0, "los de Roblox se callan")
	for id, tipo in { "hierba", "tierra", "arena", "piedra", "piedra", "tierra", "nieve", "piedra", "arena", "hierba", "metal", "piedra" } do
		J.zona(id)
		task.wait(1)
		local d = H.marca()
		J.anda(16, 6)
		local n = #H.oido(d, "^paso_" .. tipo)
		cierto(n >= 15 and n <= 20, "zona " .. id .. ": " .. n .. " pasos de " .. tipo)
		igual(#H.oido(d, "^paso_"), n, "zona " .. id .. ": de otro suelo")
	end
	J.zona(4, 36)
	task.wait(1)
	local d = H.marca()
	J.humano.FloorMaterial = Enum.Material.WoodPlanks
	J.anda(16, 2)
	cierto(#H.oido(d, "^paso_madera") >= 5, "madera")
	d = H.marca()
	J.humano.FloorMaterial = Enum.Material.SmoothPlastic
	J.anda(34, 6)
	local n = #H.oido(d, "^paso_piedra")
	cierto(n >= 18 and n <= 30, "corriendo: " .. n)
	task.wait(0.2)
	d = H.marca()
	task.wait(3)
	J.humano.FloorMaterial = Enum.Material.Air
	J.anda(16, 3)
	J.humano.FloorMaterial = Enum.Material.SmoothPlastic
	J.cuerpo:SetAttribute("Riding", true)
	J.anda(30, 3)
	J.cuerpo:SetAttribute("Riding", nil)
	J.W.yo:SetAttribute("MecaMontado", 2)
	J.anda(16, 3)
	J.W.yo:SetAttribute("MecaMontado", nil)
	for id = 1, 12 do
		J.zona(id)
		task.wait(0.1)
	end
	igual(#H.oido(d, "^paso_"), 0, "pasos que no son")
end)

-- josemi, 25-12: sin paso_piedra_1 salían 18 de 24 pasos; sin las cuatro, ninguno y con los de Roblox callados.
caso("pasos con archivos que faltan: suenan los que hay; sin ninguno, los de Roblox en ese suelo", function()
	for _, estado in { "Failure", "None" } do
		for _, faltan in { "/paso_piedra_1%.", "/paso_piedra_[123]%.", "/paso_piedra_%d%." } do
			H.faltan = faltan
			local J = juego()
			local carga = J.W.service("ContentProvider")
			function carga:GetAssetFetchStatus(id)
				return if tostring(id):find(faltan) then Enum.AssetFetchStatus[estado] else Enum.AssetFetchStatus.Success
			end
			J.W.sonido.preload()
			J.zona(4)
			task.wait(1)
			local d = H.marca()
			J.anda(16, 8)
			local todas = faltan == "/paso_piedra_%d%."
			local n = #H.oido(d, "^paso_")
			local que = faltan .. " con " .. estado
			if todas then
				igual(n, 0, que)
				igual(J.corre.Volume, 0.5, que .. ": los de Roblox")
			else
				cierto(n >= 21 and n <= 26, que .. ": " .. n .. " pasos")
				igual(#H.oido(d, faltan:sub(2, -3) .. "$"), 0, que .. ": de los que no están")
				igual(J.corre.Volume, 0, que .. ": los de Roblox")
			end
			J.zona(1) -- en la hierba están todos
			task.wait(1)
			d = H.marca()
			J.anda(16, 6)
			cierto(#H.oido(d, "^paso_hierba") >= 15, que .. ": hierba")
			igual(J.corre.Volume, 0, que .. ": en la hierba, los de Roblox")
			H.faltan = nil
		end
	end
end)

local function cascada(J, tipo, x, z, alto, suelo)
	local p = Instance.new("Part", J.mapa)
	p.Name, p.Size, p.Position = "Agua", Vector3.new(12, alto, 1), Vector3.new(x, suelo + alto / 2, z)
	for k, v in { Tipo = tipo, Ancho = 12, Alto = alto, Suelo = suelo, Poza = 6 } do
		p:SetAttribute(k, v)
	end
	p:AddTag("Cascada")
	return p
end
caso("cascadas: suenan las tres más cercanas, desde el punto más próximo, y se apagan al irse", function()
	local J = juego()
	local c = J.campos[1].center
	local cerca = cascada(J, "agua", c.X + 20, c.Z, 40, c.Y)
	cascada(J, "hielo", c.X + 40, c.Z, 40, c.Y)
	cascada(J, "arena", c.X - 50, c.Z, 40, c.Y)
	cascada(J, "lava", c.X + 70, c.Z, 40, c.Y)
	cascada(J, "nada", c.X + 5, c.Z, 40, c.Y) -- un tipo que no conozco no molesta
	J.zona(1)
	task.wait(2)
	local l = abiertos("^cascada_")
	igual(#l, 3, "cuántas suenan")
	igual(#abiertos("^cascada_lava"), 0, "la cuarta")
	local agua = abiertos("^cascada_agua")[1]
	H.near(agua.Parent.WorldPosition.Y, J.W.camara.CFrame.Position.Y, 0.1, "altura del agua")
	cierto(agua.Volume > abiertos("^cascada_hielo")[1].Volume, "la más cercana no manda")
	igual(agua.SoundGroup.Name, J.W.sonido.ambienceOutput.Name, "grupo")
	J.ir(Vector3.new(c.X + 20, c.Y + 90, c.Z)) -- muy por encima del agua
	task.wait(2)
	igual(#abiertos("^cascada_"), 0, "se oyen con la montaña en medio")
	cerca:SetAttribute("Suelo", c.Y - 36) -- se abre el suelo: el agua cae hasta la capa de abajo
	cerca:SetAttribute("Alto", 76)
	J.zona(1, 36)
	task.wait(2)
	igual(#abiertos("^cascada_"), 1, "abajo solo la que llega")
	cerca:Destroy()
	task.wait(2)
	igual(#abiertos("^cascada_"), 0, "la que ya no existe")
end)

caso("cada zona tiene su fondo; bajo tierra, el de cueva; con el hangar abierto, el suyo", function()
	local J = juego()
	task.wait(3)
	igual(#abiertos("^amb_plaza$"), if FONDOS then 1 else 0, "plaza")
	for id, nombre in if FONDOS then FONDO else {} do
		J.zona(id)
		task.wait(8)
		igual(#abiertos("^amb_" .. nombre .. "$"), 1, "zona " .. id)
		local fondos = 0
		for _, s in abiertos("^amb_") do
			if s.Looped then
				fondos += 1
			end
		end
		igual(fondos, 1, "fondos a la vez en la zona " .. id)
	end
	J.zona(8, 12)
	task.wait(5)
	igual(#abiertos("^amb_cueva$"), if FONDOS then 1 else 0, "cueva")
	J.W.require("shared/Mecha/MecaEventos").emitir("hangar_abrir", {})
	task.wait(4)
	igual(#abiertos("^hangar$"), 1, "hangar")
end)

caso("sueltos: variados y espaciados, sin pájaros ni truenos bajo tierra, y callados al picar o en el menú", function()
	local J = juego()
	local FUERA = { "pajaro", "rana", "rafaga", "trueno", "pico" }
	local function sueltos(d)
		local l = {}
		for _, x in H.oido(d) do
			if not x.sound.Looped and x.grupo == J.W.sonido.ambienceOutput.Name then
				table.insert(l, x)
			end
		end
		return l
	end
	for id = 1, 12 do
		for _, dy in { 0, 24 } do
			if dy > 0 and id == 10 then
				continue
			end
			J.zona(id, dy)
			local d = H.marca()
			task.wait(180)
			local l = sueltos(d)
			cierto(#l >= (if FONDOS or dy > 0 then 8 else 0) and #l <= 45, string.format("zona %d a %d studs: %d en 3 minutos", id, dy, #l))
			for i, x in l do
				cierto(i == 1 or x.t - l[i - 1].t >= 2.49, "dos seguidos en la zona " .. id)
				if x.donde then
					local lejos = (x.donde - J.W.camara.CFrame.Position).Magnitude
					cierto(lejos > 16 and lejos < 48, "a " .. lejos .. " studs")
				end
				for _, fuera in if dy > 0 then FUERA else {} do
					cierto(not x.nombre:find(fuera), x.nombre .. " bajo tierra en la zona " .. id)
				end
			end
		end
	end
	J.zona(1)
	local roca = H.roca(J.W, { id = "Piedra", hp = 1e6 })
	task.wait(4)
	local fin = CLOCK.now + 6
	while CLOCK.now < fin do
		J.W.sonido.hit(roca)
		task.wait(0.22)
	end
	local d = H.marca()
	fin = CLOCK.now + 90
	while CLOCK.now < fin do
		J.W.sonido.hit(roca)
		task.wait(0.22)
	end
	igual(#sueltos(d), 0, "sueltos mientras picas")
	J.M.setScene("menu")
	task.wait(3)
	d = H.marca()
	task.wait(120)
	igual(#sueltos(d), 0, "sueltos en el menú")
end)

caso("con los 437 de antes, sin los 31 nuevos: no se pide ninguno que falte y lo demás suena", function()
	H.faltan = "/amb_"
	local J = juego()
	for id = 1, 12 do
		J.zona(id)
		task.wait(60)
	end
	J.anda(16, 3)
	J.W.sonido.preload()
	igual(H.nombres(0, "^amb_"), "", "archivos que no están")
	local pedidos = 0
	for _, id in J.W.pedidos do
		if tostring(id):find("/amb_", 1, true) then
			pedidos += 1
		end
	end
	igual(pedidos, if FONDOS then 1 else 0, "ambientes que se piden (solo el testigo)")
	cierto(#H.oido(0, "^paso_piedra") > 5, "pasos")
	cierto(#H.oido(0, "^hielo_cruje") > 0 and #H.oido(0, "^gota") > 0, "sueltos que ya estaban")
	cierto(#H.oido(0, "^mus_") > 5, "música")
	H.faltan = nil
end)

caso("con los efectos a cero todo se calla, y dos horas andando por el mapa no amontonan nada", function()
	local J = juego()
	for i = 1, 12 do
		local c = J.campos[i].center
		cascada(J, if i % 2 == 0 then "agua" else "arena", c.X + 30, c.Z + 20, 50, c.Y)
	end
	J.W.sonido.setVolume("sfx", 0)
	J.zona(1)
	task.wait(2)
	local d = H.marca()
	J.anda(16, 10)
	igual(#H.oido(d, "^paso_"), 0, "pasos con los efectos a cero")
	igual(#abiertos("^cascada_"), 0, "cascadas con los efectos a cero")
	J.W.sonido.setVolume("sfx", 0.9)
	local mas = 0
	for vuelta = 1, 100 do
		J.zona((vuelta * 5) % 12 + 1, if vuelta % 3 == 0 then 24 else 0)
		J.anda(16, 4)
		task.wait(68)
		local n = 0
		for s in ABIERTOS do
			if s.IsPlaying then
				n += 1
			end
		end
		mas = math.max(mas, n)
	end
	cierto(mas <= 14, "sonidos a la vez: " .. mas)
end)
