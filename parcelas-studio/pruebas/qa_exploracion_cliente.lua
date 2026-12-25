------------------------------------------------------------------ PRUEBAS
local Ex, Fields, Piezas = require(GUION("Exploracion")), require(GUION("Fields")), require(GUION("ExploracionPiezas"))
local Gestos, Luz = require(GUION("ExploracionGestos")), require(GUION("ExploracionLuciernaga"))
local V, bien, mal = Vector3.new, 0, 0
local function caso(nombre, fn)
	local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback("", 2) end)
	if ok then bien += 1; print("  ok    " .. nombre) else mal += 1; print("  FALLA " .. nombre .. "\n        " .. tostring(err)) end
end
local function si(c, texto) if not c then error(texto, 2) end end
local function plano(a, b) local d = a - b return math.sqrt(d.X * d.X + d.Z * d.Z) end
local function foto(nombre, model)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local c, r, s, k = p.CFrame, p.CFrame.r, p.Size, p.Color or Color3.new(1, 1, 1)
			print(string.format('{"t":"%s","f":"%s","n":"%s","s":[%g,%g,%g],"cf":[%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g],"c":[%d,%d,%d],"neon":%s,"tr":%g},', nombre, p.Forma or "Cuña", p.Name,
				s.X, s.Y, s.Z, c.X, c.Y, c.Z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], k.R * 255, k.G * 255, k.B * 255, tostring(p.Material == Enum.Material.Neon), p.Transparency))
		end
	end
end

-- Los sitios como los deja el servidor
local function salida(f) return V(if f.entry == "E" then 1 else -1, 0, 0) end
local ficha = Instance.new("Configuration", game:GetService("ReplicatedStorage")) ficha.Name = "Exploracion"
for _, s in Ex.sitios() do
	local pos, mira = s.pos, salida(Fields[s.bioma])
	if s.tipo == "hito" then local v = s.ruta[#s.ruta]; mira = (V(v.X, pos.Y, v.Z) - pos).Unit end
	ficha:SetAttribute(s.clave, CFrame.lookAt(pos, pos + mira))
end
local function lugar(clave) return ficha:GetAttribute(clave) end

caso("Los 24 gestos: un minuto cada uno, sin errores, sin irse de su sitio y con vuelta al reposo exacta", function()
	for _, tipo in { "hito", "secreto" } do
		for b = 1, 12 do
			local cf = lugar(tipo .. "_" .. b)
			local model = Piezas.monta("Prueba", Piezas[tipo](b), cf)
			local m = Gestos.prepara(model)
			local lejos, efectos = 0, 0
			for i = 0, 1800 do
				RELOJ += 1 / 30
				local d = 24 + 16 * math.sin(i / 200)
				local ojo = cf * V(6 * math.sin(i / 90), 5, -d)
				Gestos.anima(m, tipo, b, {
					cerca = if tipo == "hito" then d else d / 3, ojo = ojo, sigue = 5, aqui = i % 600 < 300, quieto = false,
					cuenta = function(x) return x % 4 end, acento = function(x) return Fields[x].accent end,
					fx = function(_, p) efectos += 1; si((p - cf.Position).Magnitude < 24, "efecto lejos de su pieza") end, suena = function(_, p) si((p - cf.Position).Magnitude < 24, "sonido lejos") end,
				})
				for _, pieza in m.todas do
					lejos = math.max(lejos, (pieza.part.CFrame.Position - (cf * pieza.rest).Position).Magnitude)
				end
				si(m.todas[1].part.Transparency >= 0, "transparencia")
			end
			si(lejos < 9.6, tipo .. " " .. b .. " se va " .. lejos .. " studs")
			si(efectos < 60, tipo .. " " .. b .. " pide " .. efectos .. " efectos por minuto")
			Gestos.reposo(m)
			for _, pieza in m.todas do
				si((pieza.part.CFrame.Position - (cf * pieza.rest).Position).Magnitude < 1e-6 and pieza.part.Color == pieza.color and pieza.part.Transparency == pieza.tr, "no vuelve al reposo")
			end
		end
	end
end)

caso("El camino a cada sitio acaba donde ya cuenta como descubierto", function()
	for _, s in Ex.sitios() do
		local cf = lugar(s.clave)
		local camino = Luz.camino(s, cf)
		si(plano(camino[#camino], cf.Position) <= s.radio, s.clave .. " se queda a " .. plano(camino[#camino], cf.Position))
		if s.tipo == "hito" then
			si(math.abs(camino[1].X) <= 8, s.clave .. " no sale de la avenida")
		end
	end
end)

caso("El regreso de los hitos acaba en la avenida y el de los secretos en la puerta, sin cruzar el pozo", function()
	for _, s in Ex.sitios() do
		local cf, f = lugar(s.clave), Fields[s.bioma]
		local list = Luz.regreso(s, cf)
		local fin = list[#list]
		if s.tipo == "hito" then
			si(math.abs(fin.X) <= 8, s.clave .. " no vuelve a la avenida")
		else
			si(plano(fin, f.center) > 70 and math.abs(fin.X) < math.abs(f.center.X), s.clave .. " no acaba en la puerta")
		end
		if s.tipo == "secreto" and s.bioma ~= 10 then
			for i = 2, #list do
				for k = 0, 1, 0.05 do
					local q = list[i - 1]:Lerp(list[i], k) - f.center
					si(math.abs(q.X) > 50 or math.abs(q.Z) > 50, s.clave .. " cruza el pozo")
				end
			end
		end
	end
end)

caso("Sin hueco tras la cascada, el camino al secreto tampoco pasa por el pozo", function()
	for b = 1, 12 do
		local c, f = Fields[b].center, if Fields[b].entry == "E" then 1 else -1
		local cf = CFrame.lookAt(c + V(-66 * f, 0, 0), c)
		for _, q in if b == 10 then {} else Luz.camino(Ex.sitio(b, "secreto"), cf) do
			si(math.abs(q.X - c.X) > 50, "por encima del pozo " .. b)
		end
	end
	for _, s in Ex.sitios() do -- se deja la caché como estaba
		Luz.camino(s, lugar(s.clave))
	end
end)

caso("Proyectar y recorrer un camino son una la vuelta de la otra", function()
	local list = { V(0, 0, 0), V(30, 0, 0), V(30, 0, 40) }
	si(Luz.largo(list) == 70, "largo")
	for s = 0, 70, 3.5 do
		local a, d = Luz.proyecta(list, Luz.punto(list, s))
		si(math.abs(a - s) < 1e-6 and d < 1e-6, "en " .. s)
	end
	si(plano(Luz.punto(list, 500), V(30, 0, 40)) < 1e-9 and plano(Luz.punto(list, -5), V(0, 0, 0)) < 1e-9, "extremos")
end)

caso("Las torres: el tablero a su altura, la rampa une el suelo con él y se sube sin saltar", function()
	for b = 1, 12 do
		local s = Ex.sitio(b, "mirador")
		local fuera = if Fields[b].entry == "E" then 1 else -1
		local cf = CFrame.lookAt(s.pos, s.pos + V(fuera, 0, 0))
		local model = Piezas.monta("Torre", Piezas.mirador(b, s.lado * fuera), cf)
		local rampa, tablero = model:FindFirstChild("Rampa"), model:FindFirstChild("Tablero")
		si(math.abs(tablero.Position.Y + 0.35 - s.pos.Y) < 1e-6, "tablero " .. b)
		local a, z = rampa.CFrame * V(10.4, 0.3, 0), rampa.CFrame * V(-10.4, 0.3, 0)
		if a.Y > z.Y then a, z = z, a end -- a = abajo, z = arriba
		si(math.abs(a.Y - (s.pos.Y - 9)) < 0.5, "la rampa " .. b .. " acaba a " .. (a.Y - s.pos.Y + 9) .. " del suelo")
		si(math.abs(z.Y - s.pos.Y) < 0.35 and plano(z, s.pos) < 5, "la rampa " .. b .. " llega a " .. (z.Y - s.pos.Y) .. " del tablero")
		si((a.Z - s.pos.Z) * s.lado > 20 and plano(s.ruta[1], a) < 3.5, "la rampa " .. b .. " baja por el otro lado")
		si((z.Y - a.Y) / plano(a, z) < 0.6, "rampa " .. b .. " demasiado empinada")
		-- por el hueco de la rampa se pasa: ninguna barandilla ni poste a menos de 2 studs de su eje
		for _, p in model:GetChildren() do
			if p.CanCollide and p.Name ~= "Rampa" and p.Name ~= "Tablero" then
				local q = cf:PointToObjectSpace(p.Position)
				si(not (math.abs(q.Z) < 2 and q.X * s.lado * fuera > 4 and q.Y > -1), p.Name .. " tapa la rampa " .. b)
			end
		end
	end
end)

local function e(o) return { pos = o.pos, texto = o.texto or "000000000000", zona = o.zona or 1, guia = o.guia, vuelve = o.vuelve, perdido = o.perdido, lugar = lugar } end
caso("La luciérnaga nunca invita a una zona cerrada ni a algo ya visto", function()
	for _, s in Ex.sitios() do
		local pos = Luz.camino(s, lugar(s.clave))[1] + V(0, 3, 0)
		local plan = Luz.elige(e({ pos = pos, zona = s.bioma - 1 }))
		si(not plan or plan.bioma < s.bioma, s.clave .. " cerrada")
		plan = Luz.elige(e({ pos = pos, zona = 12, texto = "777777777777" }))
		si(not plan, s.clave .. " ya visto")
		si(Luz.elige(e({ pos = pos, zona = 12 })), s.clave .. " no invita")
	end
	si(not Luz.elige(e({ pos = V(0, 5, 0), zona = 12 })), "en la plaza no molesta")
end)

caso("GuiaRuta: solo a zonas abiertas, aunque el encargo la haya dejado puesta", function()
	for _, s in Ex.sitios() do
		local pos = Luz.camino(s, lugar(s.clave))[1] + V(0, 3, 0)
		local plan = Luz.elige(e({ pos = pos, zona = s.bioma - 1, guia = s.clave }))
		si(not plan or plan.bioma < s.bioma, "guía a " .. s.clave .. ", que está cerrada")
		plan = Luz.elige(e({ pos = pos, zona = s.bioma, guia = s.clave, texto = "777777777777" }))
		si(plan and plan.modo == "guia" and plan.clave == s.clave, "abierta y no guía a " .. s.clave)
	end
end)

caso("Dentro del pozo no sale: en ninguna capa ni por ningún motivo. En la orilla y en las islas, sí", function()
	for b, f in Fields do
		local s, lado = Ex.sitio(b, "secreto"), salida(f).X
		local vuelta = { sitio = s, camino = Luz.regreso(s, lugar(s.clave)) }
		if b ~= 10 then
			for capa = 1, 6 do
				for _, q in { { -49, 0 }, { -40, 0 }, { -40, 30 }, { 0, 0 }, { 40, -45 } } do
					local pos = f.center + V(q[1] * lado, 3 - 12 * (capa - 1), q[2])
					for modo, pide in { invita = {}, guia = { guia = s.clave }, vuelve = { vuelve = vuelta } } do
						pide.pos, pide.zona = pos, 12
						si(not Luz.elige(e(pide)), modo .. " desde el pozo " .. b .. ", capa " .. capa .. ", u " .. q[1])
					end
				end
			end
		end
		local plan = Luz.elige(e({ pos = f.center + V((if b == 10 then -40 else -57) * lado, 3, 20), zona = b }))
		si(plan and plan.clave == s.clave, "no invita desde la orilla " .. b)
	end
end)

------------------------------------------------------------------ EL JUEGO ENTERO: un jugador andando
local personaje = Instance.new("Model", workspace)
local root = Instance.new("Part", personaje) root.Name = "HumanoidRootPart"
JUGADOR.Character = personaje
JUGADOR:SetAttribute("Exploracion", "000000000000")
JUGADOR:SetAttribute("ExploracionZona", 1)
local modelos = {}
for b = 1, 12 do
	local s = Ex.sitio(b, "hito")
	local h = Piezas.monta("Hito_" .. b, Piezas.hito(b), lugar("hito_" .. b)) h.Parent = workspace
	Piezas.etiqueta(h, b, Piezas.HITO)
	local mo = Piezas.monta("Mojon_" .. b, Piezas.mojon(b), CFrame.new(s.mojon)) mo.Parent = workspace
	Piezas.etiqueta(mo, b, Piezas.MOJON)
	modelos[b] = h
end
root.CFrame = CFrame.new(0, 7, -100)
require(GUION("ExploracionController")).start()
local function corre(segundos, cada)
	for i = 1, math.floor(segundos * 30 + 0.5) do
		RELOJ += 1 / 30
		PASA()
		if cada then cada(i) end
		FRAME:Fire(1 / 30)
	end
end
local function bicho() return workspace:FindFirstChild("LuciernagaExplora") end
local function luzPos() for _, p in bicho():GetChildren() do if p.Name == "Luz" then return p.Position end end end
-- Anda detrás de la luciérnaga, como haría cualquiera, a 16 studs por segundo.
local function sigue(maximo, llega)
	local t = 0
	while t < maximo do
		local meta = bicho() and luzPos()
		if meta then
			local d = V(meta.X, 0, meta.Z) - V(root.Position.X, 0, root.Position.Z)
			if d.Magnitude > 3 then
				root.CFrame = CFrame.new(root.Position + d.Unit * math.min(16 / 30, d.Magnitude) + V(0, (meta.Y - 4.2 + 3 - root.Position.Y) * 0.1, 0))
			end
		end
		corre(1 / 30)
		t += 1 / 30
		if llega() then return t end
	end
	return nil
end

caso("Lejos de todo: ni luciérnaga, ni cartel, ni piezas sueltas", function()
	corre(3)
	si(not bicho(), "luciérnaga en la plaza")
	si(not workspace:FindFirstChild("Secreto_1"), "secreto lejos")
end)

local CARTEL = JUGADOR:FindFirstChild("PlayerGui")
caso("Junto al desvío: mojón apagado, cartel con la pista y luciérnaga esperando", function()
	root.CFrame = CFrame.new(-8, 7, -357)
	corre(3)
	local gui = CARTEL:FindFirstChild("PistaExplora")
	si(gui and gui.Enabled, "sin cartel")
	si(gui.Caja.Detalle.Text == Ex.sitio(1, "hito").pista, gui.Caja.Detalle.Text)
	si(bicho(), "sin luciérnaga")
	si(plano(luzPos(), root.Position) < 20, "luciérnaga a " .. plano(luzPos(), root.Position))
	si(workspace.Mojon_1.Cristal.Material == Enum.Material.SmoothPlastic, "mojón encendido antes de tiempo")
end)

caso("Quien sigue a la luciérnaga llega a las piedras, y al descubrirlas lo devuelve a la avenida", function()
	local meta = lugar("hito_1").Position
	local t = sigue(30, function() return plano(root.Position, meta) <= Ex.RADIO.hito end)
	si(t, "no llega; se queda en " .. tostring(root.Position))
	JUGADOR:SetAttribute("Exploracion", "200000000000")
	JUGADOR:SetAttribute("EnSitio", "hito_1")
	EFECTOS = {}
	corre(0.6)
	local fiesta = false
	for _, x in EFECTOS do fiesta = fiesta or x[1] == "hallazgo" end
	si(fiesta, "sin celebración")
	si(workspace.Mojon_1.Cristal.Material == Enum.Material.Neon, "mojón sin encender")
	JUGADOR:SetAttribute("EnSitio", nil)
	local v = sigue(30, function() return math.abs(root.Position.X) < 16 end)
	si(v, "no vuelve; se queda en " .. tostring(root.Position))
	print(string.format("        %.0f s de ida y %.0f s de vuelta", t, v))
end)

caso("Detrás de la cascada: la luz entra y sale del agua, el velo clarea y se llega dentro", function()
	local c = Fields[1].center
	local caida = Instance.new("Model", workspace) caida.Name = "Caida"
	local laminas = {}
	for i = 1, 3 do
		local l = Instance.new("Part", caida) l.Name, l.CFrame, l.Size = "Lamina", CFrame.new(c + V(-66.5 + i * 0.4, 14, 0)), V(0.4, 28, 12)
		laminas[i] = l
	end
	game:GetService("CollectionService"):AddTag(laminas[1], "Cascada")
	root.CFrame = CFrame.new(c + V(-40, 3, 30))
	corre(2)
	si(not bicho(), "llama a quien está picando en el pozo")
	root.CFrame = CFrame.new(c + V(-57, 3, 30)) -- la orilla
	corre(2)
	si(workspace:FindFirstChild("Secreto_1"), "el nido no está montado")
	local dentro, fuera = false, false
	corre(6, function()
		if bicho() then
			local x = luzPos().X - c.X
			dentro, fuera = dentro or x < -66.5, fuera or x > -63
		end
	end)
	si(dentro and fuera, "no entra y sale del agua")
	si(laminas[1].LocalTransparencyModifier < 0.2, "el velo clarea desde lejos")
	local meta = lugar("secreto_1").Position
	si(sigue(20, function() return plano(root.Position, meta) <= Ex.RADIO.secreto end), "no se llega; " .. tostring(root.Position - c))
	si(laminas[1].LocalTransparencyModifier > 0.2, "el velo no clarea de cerca")
	root.CFrame = CFrame.new(0, 7, -100)
	corre(1)
	si(not workspace:FindFirstChild("Secreto_1"), "el nido se queda puesto")
	si(laminas[1].LocalTransparencyModifier == 0, "el velo se queda aclarado")
end)

caso("Con la guía de los primeros minutos, de viaje o en vagoneta no sale nada mío", function()
	root.CFrame = CFrame.new(-8, 7, -357)
	JUGADOR:SetAttribute("Exploracion", "000000000000")
	corre(2)
	for _, quita in {
		function(on) JUGADOR:SetAttribute("GuiaNino", on or nil) end, function(on) JUGADOR:SetAttribute("Viajando", if on then "Playa" else nil) end,
		function(on) personaje:SetAttribute("OnRails", on or nil) end, function(on) JUGADOR:SetAttribute("Cinematic", on or nil) end,
		function(on) JUGADOR:SetAttribute("GuiaBujia", if on then "nueva" else "hecha") end, -- entre dos pasos GuiaNino se apaga
	} do
		si(bicho() and CARTEL.PistaExplora.Enabled, "tendría que verse")
		quita(true)
		corre(1)
		si(not bicho() and not CARTEL.PistaExplora.Enabled, "no se esconde")
		quita(false)
		corre(1)
	end
	JUGADOR:SetAttribute("OpenPanel", "Tienda")
	corre(1)
	si(not CARTEL.PistaExplora.Enabled, "el cartel tapa una ventana")
	JUGADOR:SetAttribute("OpenPanel", nil)
end)

caso("Un hallazgo durante la guía, de viaje o en una escena no pide su efecto; sin nada de eso, sí", function()
	local function hallazgos(nombre, valor)
		JUGADOR:SetAttribute("Exploracion", "000000000000")
		corre(1)
		JUGADOR:SetAttribute(nombre, valor)
		corre(1)
		EFECTOS = {}
		JUGADOR:SetAttribute("Exploracion", "200000000000")
		corre(1)
		local n = 0
		for _, x in EFECTOS do n += if x[1] == "hallazgo" then 1 else 0 end
		si(workspace.Mojon_1.Cristal.Material == Enum.Material.Neon, "el mojón se enciende igual")
		JUGADOR:SetAttribute(nombre, nil)
		EFECTOS = {}
		corre(1)
		for _, x in EFECTOS do si(x[1] ~= "hallazgo", "el efecto sale tarde, al acabar " .. nombre) end
		return n
	end
	root.CFrame = CFrame.new(lugar("hito_1").Position + V(0, 3, 6))
	for nombre, valor in { GuiaNino = true, GuiaBujia = "nueva", Viajando = "Playa", Cinematic = true } do
		si(hallazgos(nombre, valor) == 0, "con " .. nombre)
	end
	si(hallazgos("GuiaBujia", "hecha") == 1, "con la guía hecha, uno")
	root.CFrame = CFrame.new(0, 7, -100)
	corre(50)
end)

caso("Quien se pierde recibe ayuda a los 20 segundos y llega a la avenida", function()
	JUGADOR:SetAttribute("Exploracion", "777777777777")
	root.CFrame = CFrame.new(0, 7, -100)
	corre(50) -- los 36 de golpe son cosa de la prueba: que pase el acompañamiento
	root.CFrame = CFrame.new(250, 5, -750)
	corre(15)
	si(not bicho(), "demasiado pronto")
	corre(8)
	si(bicho(), "no aparece")
	si(sigue(60, function() return math.abs(root.Position.X) < 18.5 end), "no llega; " .. tostring(root.Position))
	root.CFrame = CFrame.new(10, 7, root.Position.Z)
	corre(2)
	si(not bicho(), "sigue molestando en la avenida")
	si(RUTAS <= 12, "demasiadas rutas calculadas: " .. RUTAS)
end)

caso("GuiaRuta: lleva al sitio que pide un encargo, aunque ya se conozca, y calla al llegar", function()
	root.CFrame = CFrame.new(0, 6, -470)
	JUGADOR:SetAttribute("ExploracionZona", 4)
	JUGADOR:SetAttribute("GuiaRuta", "hito_4")
	corre(1)
	si(bicho(), "no guía")
	si(sigue(30, function() return plano(root.Position, lugar("hito_4").Position) <= Ex.RADIO.hito end), "no llega")
	JUGADOR:SetAttribute("EnSitio", "hito_4")
	corre(1)
	si(not bicho(), "sigue guiando")
	JUGADOR:SetAttribute("ExploracionZona", 1)
	JUGADOR:SetAttribute("GuiaRuta", nil)
	JUGADOR:SetAttribute("EnSitio", nil)
end)

caso("Con la zona 1 abierta, ni el mojón de la caracola ni una GuiaRuta olvidada sacan nada de las cerradas", function()
	local function cartel() local g = CARTEL.PistaExplora return if g.Enabled then g.Caja.Titulo.Text .. " / " .. g.Caja.Detalle.Text else nil end
	local a, z = Ex.sitio(1, "hito").mojon, Ex.sitio(3, "hito").mojon
	JUGADOR:SetAttribute("Exploracion", "000000000000")
	root.CFrame = CFrame.new(0, 7, -100)
	corre(50)
	for k = -1, 4, 0.1 do -- del mojón 1 al 3 y un poco más allá
		root.CFrame = CFrame.new(a:Lerp(z, k) + V(0, 3, 0))
		corre(0.3)
		si(cartel() == nil or cartel():find(Ex.sitio(1, "hito").pista, 1, true), "a " .. k .. " dice: " .. tostring(cartel()))
	end
	root.CFrame = CFrame.new(z + V(0, 3, 0))
	JUGADOR:SetAttribute("ExploracionZona", 3)
	corre(0.6)
	si(cartel() and cartel():find(Ex.sitio(3, "hito").pista, 1, true), "abierta la 3, su pista: " .. tostring(cartel()))
	JUGADOR:SetAttribute("ExploracionZona", 1)
	JUGADOR:SetAttribute("Exploracion", "002000000000")
	corre(0.6)
	si(cartel() and cartel():find(Ex.sitio(3, "hito").nombre, 1, true), "si ya la conoce, su nombre: " .. tostring(cartel()))
	JUGADOR:SetAttribute("Exploracion", "000000000000")
	JUGADOR:SetAttribute("GuiaRuta", "hito_7")
	root.CFrame = CFrame.new(0, -36, -1300)
	corre(1)
	si(not bicho(), "guía al mamut con la zona cerrada")
	JUGADOR:SetAttribute("GuiaRuta", nil)
end)

caso("Cada hito tiene su voz, y si el lote de sonido trae una con ese nombre no se toca", function()
	for _, n in { "piedra_canta", "mamut_hielo", "caracola_mar", "luz_guia" } do
		si(VOCES_PUESTAS[n] and #VOCES_PUESTAS[n].layers > 0, "falta la voz " .. n)
	end
	si(VOCES_PUESTAS.campana_trueno == nil, "ha pisado la campana del lote de sonido")
end)

caso("Mirador: catalejo puesto y como mucho cuatro rótulos, con «¿Qué será eso?» en lo desconocido", function()
	JUGADOR:SetAttribute("Exploracion", "200000000000")
	JUGADOR:SetAttribute("ExploracionZona", 2)
	root.CFrame = CFrame.new(lugar("mirador_1").Position + V(0, 3, 0))
	JUGADOR:SetAttribute("EnSitio", "mirador_1")
	corre(1)
	si(workspace:FindFirstChild("Catalejo"), "sin catalejo")
	local vistos, nombres = 0, {}
	for _, g in CARTEL:GetChildren() do
		if g.Name == "RotuloExplora" and g.Enabled then vistos += 1; nombres[g:FindFirstChildOfClass("TextLabel").Text] = true end
	end
	si(vistos >= 2 and vistos <= 4, vistos .. " rótulos")
	si(nombres["Piedras Cantarinas"] and nombres["¿Qué será eso?"], "nombres")
	JUGADOR:SetAttribute("EnSitio", nil)
	corre(1)
	for _, g in CARTEL:GetChildren() do si(g.Name ~= "RotuloExplora" or not g.Enabled, "rótulo que se queda") end
end)

caso("Reducir movimiento: gestos quietos y sin parpadeos", function()
	QUIETO = true
	root.CFrame = CFrame.new(-60, 11, -351)
	corre(2)
	local antes = {}
	for i, p in modelos[1]:GetChildren() do antes[i] = p.CFrame.Position end
	corre(2)
	for i, p in modelos[1]:GetChildren() do si((p.CFrame.Position - antes[i]).Magnitude < 1e-9, "se mueve " .. p.Name) end
	QUIETO = false
end)

caso("El mapa llega y se va por trozos (streaming): sin restos ni errores", function()
	corre(1)
	QUITA(modelos[1], Piezas.HITO)
	corre(1)
	local h = Piezas.monta("Hito_1", Piezas.hito(1), lugar("hito_1")) h.Parent = workspace
	Piezas.etiqueta(h, 1, Piezas.HITO)
	corre(1)
	JUGADOR.Character = nil
	corre(1)
	JUGADOR.Character = personaje
	corre(1)
end)

caso("Coste: piezas de más, voces y tiempo por fotograma", function()
	JUGADOR:SetAttribute("Exploracion", "000000000000")
	JUGADOR:SetAttribute("ExploracionZona", 12)
	local peor, donde = 0, ""
	for _, s in Ex.sitios() do
		root.CFrame = CFrame.new(Luz.camino(s, lugar(s.clave))[1] + V(0, 3, 0))
		corre(1)
		local mias = 0
		for _, o in workspace:GetChildren() do
			if o.Name:match("^Secreto_") or o.Name == "Catalejo" or o.Name == "LuciernagaExplora" or o.Name == "RotuloExplora" then
				mias += #o:GetDescendants() + 1
			end
		end
		if mias > peor then peor, donde = mias, s.clave end
	end
	si(peor <= 45, "piezas locales: " .. peor .. " en " .. donde)
	root.CFrame = CFrame.new(-60, 11, -351)
	SONIDOS, EFECTOS = {}, {}
	local real = os.time and realTime or nil
	corre(60)
	print(string.format("        como mucho %d piezas de este cliente (%s); parado un minuto junto a un hito: %d sonidos y %d efectos", peor, donde, #SONIDOS, #EFECTOS))
	si(#SONIDOS <= 50, "sonidos: " .. #SONIDOS)
	SONIDOS = {}
	corre(30)
	si(#SONIDOS == 0, "sigue cantando para siempre")
end)

if FOTOS then -- { tipo, bioma, segundos desde que te acercas, distancia }
	for i, f in { { "hito", 1, 0.85, 20 }, { "hito", 2, 1.7, 20 }, { "hito", 4, 1, 14 }, { "hito", 7, 2.2, 20 }, { "hito", 8, 1, 14 }, { "hito", 9, 5, 20 }, { "hito", 10, 1.6, 20 }, { "hito", 11, 2.6, 20 }, { "hito", 12, 1.45, 14 },
		{ "secreto", 2, 1, 8 }, { "secreto", 5, 3, 5 }, { "secreto", 8, 2, 8 }, { "secreto", 11, 1, 8 } } do
		local model = Piezas.monta("Foto", Piezas[f[1]](f[2]), CFrame.new())
		local m = Gestos.prepara(model)
		for k = 0, math.floor(f[3] * 30) do
			RELOJ += 1 / 30
			Gestos.anima(m, f[1], f[2], { cerca = f[4], ojo = V(9.5, 4.5, -9), sigue = 5, aqui = true, quieto = false, cuenta = function(b) return if b < 5 then 3 elseif b == 5 then 1 else 0 end,
				acento = function(b) return Fields[b].accent end, fx = function() end, suena = function() end })
		end
		foto(f[1] .. " " .. f[2], model)
	end
end
print(string.format("\nExploración del mundo (cliente): %d bien, %d fallan", bien, mal))
if mal > 0 then error("hay pruebas que fallan", 0) end
