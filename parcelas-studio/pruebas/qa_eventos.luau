-- El suceso cooperativo en el servidor: GameService, DataService, MapService, MissionService y PremiosService reales.
-- josemi, 25-12: «visible desde el camino y jugable también a solas. Aporte útil de principiantes, llegada tardía,
-- duración clara, premios proporcionados y garantizados por participación, sin robo por último golpe o pagos
-- duplicados. Evita spam, combates y bloqueos. Nada de recompensas de biomas aún cerrados.»
local V = H.Vector3

local function mundo(o)
	o = o or {}
	local extra = {
		["server/Services/MapBuilder"] = { LAND = { edge = V.new(0, 0, 0) }, HALF = 70 },
		["server/Services/VeinService"] = {
			rockBroken = function(_, rock) rock:SetAttribute("Vein", nil) end, -- como el de verdad: una veta, un premio
			collected = function() end, discovered = function() end, luckOf = function() return {} end,
		},
		["shared/Models"] = {
			rock = function(_, _, position, scale)
				local part = H.Instance.new("Part")
				part.Name, part.Position, part.CanCollide = "Rock", position + V.new(0, 2, 0), true
				part:SetAttribute("Radius", 3 * (scale or 1))
				part:SetAttribute("Height", 4 * (scale or 1))
				local bloque = H.Instance.new("Part", part)
				bloque.Name, bloque.CanCollide = "Bloque", true
				local adorno = H.Instance.new("Part", part)
				adorno.Name, adorno.CanCollide = "Adorno", false
				return part
			end,
			drillTool = function(def)
				local tool = H.Instance.new("Tool")
				tool:SetAttribute("DrillId", def.id)
				return tool
			end,
			applySkin = function() end,
		},
	}
	local W = H.server({
		name = o.name, backend = o.backend, studio = o.studio, placeId = o.placeId, realMissions = true, extraStubs = extra,
		stubs = setmetatable({}, { __newindex = function(t, k, v)
			if k ~= "server/Services/MapService" then -- el mapa, de verdad
				rawset(t, k, v)
			end
		end }),
	})
	W.MS = W.require("server/Services/MapService")
	W.M = W.require("shared/Config/Enganche").MEGAVETA
	W.Coop = W.require("server/Services/EventoCoop")
	W.Premios = W.require("server/Services/PremiosService")
	H.Instance.new("RemoteEvent", W.service("ReplicatedStorage").Remotes).Name = "Reveal"
	W.Premios.start(W.GS)
	-- Tres minas con veinte rocas de un golpe.
	W.minas = {}
	for id = 1, 3 do
		local model = H.Instance.new("Model", W.workspace)
		local folder = H.Instance.new("Folder", model)
		folder.Name = "Rocks"
		for i = 1, 20 do
			local rock, place = W.MS.spawnRock(W.Fields[id], W.Fields[id].center + V.new((i - 1) % 5 * 16 - 32, 0, math.floor((i - 1) / 5) * 16 - 24), folder)
			rock:SetAttribute("HP", 1)
			rock:SetAttribute("MaxHP", 1)
			place()
		end
		W.MS.fields[id], W.minas[id] = model, folder
	end
	-- El suelo y los choques que ve el servidor: lo normal es que haya suelo y nada en medio.
	W.suelo = function() return true end -- suelo(sitio) y ocupado(sitio): si hay algo sólido
	W.ocupado = function() return false end
	W.G.RaycastParams = { new = function() return {} end }
	W.G.OverlapParams = W.G.RaycastParams
	W.workspace.Raycast = function(_, from) return if W.suelo(from) then { Position = from - V.new(0, 4, 0) } else nil end
	W.workspace.GetPartBoundsInBox = function(_, cf) return if W.ocupado(cf.Position) then { W.minas[1] } else {} end
	W.Mega = W.require("server/Services/MegavetaService")
	W.Mega.start(W.GS)
	W.estado = W.service("ReplicatedStorage"):FindFirstChild("Megaveta")
	function W.roca()
		for _, item in W.workspace:GetChildren() do
			if item:GetAttribute("Megaveta") and item:HasTag("Rock") then
				return item
			end
		end
		return nil
	end
	function W.hasta(estado)
		for _ = 1, 30 * 700 do
			if W.estado:GetAttribute("Estado") == estado then
				return
			end
			H.run(1 / 30)
		end
		error("no llega a " .. estado)
	end
	-- Jugador junto a la Megaveta (o donde se diga) con su zona abierta.
	function W.entra(p)
		p = p or {}
		local player, data = W.join({ userId = p.userId, name = p.name, position = p.position or (W.M.POSITION + V.new(14, 3, 0)) })
		player.Character.HumanoidRootPart.Anchored = false
		if p.zonas then
			data.zones = math.max(data.zones, p.zonas)
		end
		if p.taladro then
			data.drill = p.taladro
			player:SetAttribute("PremiosListo", true) -- ya venía con él: no estrena los premios del día aquí
		end
		return player, data
	end
	return W
end

-- Cada uno golpea su roca a su ritmo, por el remoto, como lo manda su cliente.
local function pica(W, segundos, quienes)
	local fin, toca = H.CLOCK.now + segundos, {}
	while H.CLOCK.now < fin - 1e-6 do
		for i, q in quienes do
			toca[i] = toca[i] or H.CLOCK.now
			if H.CLOCK.now >= toca[i] - 1e-6 then
				toca[i] += 1 / (q.golpes or 4)
				local rock = if q.roca then q.roca() else W.roca()
				if rock and q.player.Parent then
					W.remotes.Drill.OnServerEvent:Fire(q.player, rock, false)
				end
			end
		end
		H.run(1 / 30)
	end
end

local function tarjetas(player, desde)
	local list = {}
	for _, args in H.sent("Reveal", player, desde) do
		if args[1].kind == "premio" then
			table.insert(list, args[1])
		end
	end
	return list
end

------------------------------------------------------------------ DURACIÓN CLARA
H.case("avisa 45 s antes, sale a la hora en punto y a los 150 s se va", function()
	local W = mundo()
	H.eq(W.estado:GetAttribute("Estado"), "espera")
	W.hasta("aviso")
	local aviso = H.CLOCK.now
	H.eq(W.roca(), nil, "todavía no hay roca")
	W.hasta("activa")
	H.near(H.CLOCK.now - aviso, W.M.WARN, 1.1, "segundos de aviso")
	H.near(H.time() % W.M.EVERY, 0, 1, "sale a la hora")
	H.eq(W.estado:GetAttribute("Fin"), H.time() - H.time() % W.M.EVERY + W.M.LIMIT, "hora límite")
	H.eq(W.estado:GetAttribute("HP"), 100) H.eq(W.estado:GetAttribute("MaxHP"), 100)
	local sale = H.CLOCK.now
	W.hasta("espera")
	H.near(H.CLOCK.now - sale, W.M.LIMIT, 1.1, "segundos que dura sin nadie")
	H.eq(W.roca(), nil, "la roca se ha ido")
	H.eq(W.estado:GetAttribute("Rotas") or 0, 0, "no cuenta como rota")
end)

H.case("a solas, con el primer taladro, se rompe y se cobra entero", function()
	local W = mundo()
	W.hasta("activa")
	local player, data = W.entra()
	local coins, desde, t0 = data.coins, H.mark(), H.CLOCK.now
	while W.estado:GetAttribute("Estado") == "activa" do
		pica(W, 1, { { player = player } })
	end
	H.near(H.CLOCK.now - t0, W.M.SOLO, 2.1, "segundos picando")
	H.near(data.coins - coins, W.Fields[1].requiredPower * W.M.COINS * W.Formulas.coinMultiplier(data), 1.01, "monedas")
	H.eq(#tarjetas(player, desde), 1, "tarjetas") H.eq(tarjetas(player, desde)[1].title, "¡Megaveta rota!")
	H.eq(W.estado:GetAttribute("Rotas"), 1) H.eq(W.estado:GetAttribute("Gente"), 1)
	H.eq(player:GetAttribute("MegavetaParte"), nil, "se limpia al acabar")
	H.eq(player:GetAttribute("MegavetaRaices"), nil, "y las raíces también")
	H.eq(#W.warnings, 0, W.warnings[1])
end)

------------------------------------------------------------------ REPARTO JUSTO
H.case("principiante y veterano: el mismo aporte, y cada uno cobra según su zona abierta", function()
	local W = mundo()
	W.hasta("activa")
	local nuevo, dn = W.entra({ name = "Nuevo" })
	local viejo, dv = W.entra({ name = "Viejo", zonas = 3, taladro = 8 })
	local cn, cv, desde = dn.coins, dv.coins, H.mark()
	pica(W, W.M.SOLO, { { player = nuevo, golpes = 3 }, { player = viejo, golpes = 6 } })
	H.eq(W.estado:GetAttribute("Estado"), "espera", "rota")
	H.near(dn.coins - cn, W.Fields[1].requiredPower * W.M.COINS * W.Formulas.coinMultiplier(dn), 1.01, "el nuevo, de la zona 1")
	H.near(dv.coins - cv, W.Fields[3].requiredPower * W.M.COINS * W.Formulas.coinMultiplier(dv), 1.01, "el veterano, de la 3")
	H.eq(tarjetas(nuevo, desde)[1].title, "¡Megaveta rota entre 2!")
	H.eq(tarjetas(viejo, desde)[1].title, "¡Megaveta rota entre 2!")
end)

H.case("quien llega tarde cobra su parte y no lo pone más difícil", function()
	local W = mundo()
	W.hasta("activa")
	local uno = W.entra({ name = "Uno" })
	pica(W, 35, { { player = uno } })
	local vida = W.estado:GetAttribute("HP")
	local tarde, dt = W.entra({ name = "Tarde" })
	local coins, desde = dt.coins, H.mark()
	pica(W, 1, { { player = uno }, { player = tarde } })
	H.truthy(W.estado:GetAttribute("HP") <= vida, "la vida no sube al entrar otro")
	local t0 = H.CLOCK.now
	while W.estado:GetAttribute("Estado") == "activa" do
		pica(W, 0.5, { { player = uno }, { player = tarde } })
	end
	H.truthy(H.CLOCK.now - t0 < W.M.SOLO - 35, "acaba antes que a solas")
	H.truthy(dt.coins - coins >= W.M.COINS * W.M.MIN_SHARE, "cobra al menos el mínimo")
	H.eq(#tarjetas(tarde, desde), 1)
	H.truthy(tarjetas(tarde, desde)[1].text:find("^%d+ %% · "), "dice qué parte le toca: " .. tarjetas(tarde, desde)[1].text)
end)

H.case("el último golpe no da nada: quien solo pega ese no cobra", function()
	local W = mundo()
	W.hasta("activa")
	local uno, d1 = W.entra({ name = "Uno" })
	local listo, d2 = W.entra({ name = "Listo" })
	while W.estado:GetAttribute("HP") > 2 do
		pica(W, 0.25, { { player = uno } })
	end
	local c1, c2, desde = d1.coins, d2.coins, H.mark()
	pica(W, 3, { { player = listo }, { player = uno } })
	H.eq(W.estado:GetAttribute("Estado"), "espera")
	H.near(d1.coins - c1, W.M.COINS * W.Formulas.coinMultiplier(d1), 1.01, "quien picó, entero")
	H.eq(d2.coins - c2, 0, "quien dio el último golpe") H.eq(#tarjetas(listo, desde), 0)
end)

H.case("si no se rompe a tiempo, la mitad de la parte de cada uno", function()
	local W = mundo()
	W.hasta("activa")
	local player, data = W.entra()
	local coins, desde = data.coins, H.mark()
	pica(W, W.M.PREMIO_ENTERO + 2, { { player = player } })
	W.hasta("espera")
	H.near(data.coins - coins, W.M.COINS * W.M.FAILED_SHARE * W.Formulas.coinMultiplier(data), 1.01, "monedas")
	H.eq(tarjetas(player, desde)[1].title, "La Megaveta se ha ido")
	H.truthy(tarjetas(player, desde)[1].text:find("^50 %% · "), tarjetas(player, desde)[1].text)
end)

H.case("la mochila llena no impide ayudar", function()
	local W = mundo()
	W.hasta("activa")
	local player, data = W.entra()
	W.fill(data, W.Formulas.backpackCapacity(data) + 5, 1)
	local coins, cuantos = data.coins, data.backpackCount
	pica(W, W.M.SOLO + 2, { { player = player } })
	H.eq(W.estado:GetAttribute("Estado"), "espera", "rota")
	H.truthy(data.coins > coins, "cobra") H.eq(data.backpackCount, cuantos, "y la mochila sigue igual")
end)

H.case("un premio, un aviso de misión", function()
	local W = mundo()
	W.hasta("activa")
	local player, data = W.entra({ taladro = 2 }) -- con el taladro 2 ya tiene misiones del día
	H.run(3)
	local s = W.Premios.stateOf(data)
	s.lista = { { kind = "megaveta", goal = 5, progress = 0, reward = { tuercas = 1 } } }
	pica(W, W.M.SOLO + 2, { { player = player } })
	H.eq(W.estado:GetAttribute("Estado"), "espera")
	H.eq(s.lista[1].progress, 1, "misión del día")
end)

------------------------------------------------------------------ SIN PAGOS DUPLICADOS NI PARTES PERDIDAS
H.case("quien se va antes cobra al volver, una sola vez, y no frena a nadie", function()
	local W = mundo()
	W.hasta("activa")
	local uno = W.entra({ name = "Uno" })
	local otro, d = W.entra({ name = "Otro", userId = 7 })
	pica(W, 15, { { player = uno }, { player = otro } })
	local coins, desde = d.coins, H.mark()
	W.leave(otro)
	local t0 = H.CLOCK.now
	while W.estado:GetAttribute("Estado") == "activa" do
		pica(W, 0.5, { { player = uno } })
	end
	H.truthy(H.CLOCK.now - t0 < W.M.SOLO - 15 + 0.6, "el otro no tarda más que si hubiera estado solo")
	local vuelve, dv = W.entra({ name = "Otro", userId = 7 })
	H.run(6)
	H.near(dv.coins - coins, math.floor(W.M.COINS * 0.5 * W.Formulas.coinMultiplier(dv)), 8, "su parte (unos 15 s de 30)")
	H.eq(#tarjetas(vuelve, desde), 1) H.eq(tarjetas(vuelve, desde)[1].title, "Te guardamos tu parte de la Megaveta")
	local despues = dv.coins
	W.leave(vuelve)
	local _, dw = W.entra({ name = "Otro", userId = 7 })
	H.run(6)
	H.eq(dw.coins, despues, "no se cobra otra vez al volver a entrar")
end)

H.case("cobrar aquí y saltar a otro servidor no da un segundo premio", function()
	local backend = H.newBackend()
	local A, B = mundo({ name = "a", backend = backend }), mundo({ name = "b", backend = backend })
	A.hasta("activa")
	local ayuda = {}
	for i = 1, 6 do
		ayuda[i] = { player = A.entra() }
	end
	local listo, da = A.entra({ name = "Listo", userId = 7 })
	table.insert(ayuda, { player = listo })
	pica(A, A.M.GRUPO + 2, ayuda)
	H.eq(A.estado:GetAttribute("Estado"), "espera", "rota en el primero")
	local coins = da.coins
	H.truthy(coins > 0, "cobrado en el primero")
	A.leave(listo)
	H.eq(B.estado:GetAttribute("Estado"), "activa", "en el otro sigue")
	local otra, db = B.entra({ name = "Listo", userId = 7 })
	local desde = H.mark()
	H.eq(db.coins, coins)
	H.run(2)
	H.eq(otra:GetAttribute("MegavetaYa"), true, "lo sabe desde que entra")
	pica(B, B.M.SOLO + 2, { { player = otra } })
	H.eq(B.estado:GetAttribute("Estado"), "espera", "ayuda a romper la segunda")
	H.eq(db.coins, coins, "pero no cobra otra vez") H.eq(#tarjetas(otra, desde), 0)
	-- La siguiente ya la cobra.
	B.hasta("activa")
	H.eq(otra:GetAttribute("MegavetaYa"), nil)
	pica(B, B.M.SOLO + 2, { { player = otra } })
	H.truthy(db.coins > coins, "la siguiente, sí")
end)

H.case("a medias en dos servidores se suma y se cobra una vez", function()
	local backend = H.newBackend()
	local A, B = mundo({ name = "a", backend = backend }), mundo({ name = "b", backend = backend })
	A.hasta("activa")
	local uno, da = A.entra({ userId = 7 })
	pica(A, 15, { { player = uno } })
	local coins = da.coins
	A.leave(uno)
	local dos, db = B.entra({ userId = 7 })
	H.run(1.5)
	H.truthy((dos:GetAttribute("MegavetaParte") or 0) >= 45, "se acuerda de lo aportado")
	local desde = H.mark()
	pica(B, B.M.SOLO + 2, { { player = dos } })
	H.near(db.coins - coins, B.M.COINS * B.Formulas.coinMultiplier(db), 1.01, "un premio entero")
	H.eq(#tarjetas(dos, desde), 1)
end)

H.case("quien se cae y vuelve en mitad del suceso sigue por donde iba, y cuenta como una persona", function()
	local W = mundo()
	W.hasta("activa")
	local uno = W.entra({ userId = 7 })
	pica(W, 15, { { player = uno } })
	W.leave(uno)
	local otra, data = W.entra({ userId = 7 })
	H.run(1.5)
	H.truthy((otra:GetAttribute("MegavetaParte") or 0) >= 45, "su parte sigue ahí")
	local desde = H.mark()
	pica(W, W.M.SOLO, { { player = otra } })
	H.eq(W.estado:GetAttribute("Estado"), "espera")
	H.eq(#tarjetas(otra, desde), 1) H.eq(tarjetas(otra, desde)[1].title, "¡Megaveta rota!", "sin contarle dos veces")
end)

H.case("en un servidor que no sabe cómo acabó, se cobra lo garantizado", function()
	local backend = H.newBackend()
	local A = mundo({ name = "a", backend = backend })
	A.hasta("activa")
	local uno, da = A.entra({ userId = 7 })
	pica(A, A.M.PREMIO_ENTERO + 1, { { player = uno } })
	local coins = da.coins
	A.leave(uno)
	H.run(A.M.LIMIT + 5)
	local B = mundo({ name = "b", backend = backend }) -- recién abierto
	local _, db = B.entra({ userId = 7 })
	H.run(6)
	H.near(db.coins - coins, B.M.COINS * B.M.FAILED_SHARE * B.Formulas.coinMultiplier(db), 1.01, "la mitad, seguro")
	H.eq(db.eventos.curso, nil)
end)

H.case("lo pendiente de otra Megaveta no se confunde con la que acaba ahora", function()
	local W = mundo()
	W.hasta("activa")
	local uno = W.entra({ name = "Uno" })
	pica(W, W.M.SOLO - 0.5, { { player = uno } })
	local recien, data = W.entra({ name = "Recién" }) -- entra con lo de otro día y la de ahora acaba enseguida
	W.Coop.libro(data).curso = { id = 5, aporte = 40, raices = 0 }
	local coins, desde = data.coins, H.mark()
	pica(W, 5, { { player = uno } })
	H.eq(W.estado:GetAttribute("Estado"), "espera", "acaba la de ahora")
	H.run(3)
	H.eq(#tarjetas(recien, desde), 1) H.eq(tarjetas(recien, desde)[1].title, "Te guardamos tu parte de la Megaveta")
	H.near(data.coins - coins, W.M.COINS * W.M.FAILED_SHARE * W.Formulas.coinMultiplier(data), 1.01, "lo garantizado de aquella")
end)

H.case("un premio que falla no impide que salga la siguiente", function()
	local W = mundo()
	local _, data = W.entra()
	H.run(3)
	data.eventos.curso = { id = 5, aporte = 40, raices = 0 }
	local reveal = W.Premios.reveal
	W.Premios.reveal = function() error("tarjeta rota") end
	W.hasta("activa")
	H.truthy(W.roca(), "la roca está en su sitio")
	W.Premios.reveal = reveal
	H.run(5)
	H.eq(W.estado:GetAttribute("Estado"), "activa")
	W.hasta("espera")
	H.eq(W.roca(), nil, "y se recoge al acabar")
end)

H.case("si está cambiando de sitio al acabar, su parte viaja con él", function()
	local W = mundo()
	W.hasta("activa")
	local uno = W.entra({ name = "Uno" })
	local viajero, d = W.entra({ name = "Viajero", userId = 7 })
	pica(W, 20, { { player = uno }, { player = viajero } })
	H.truthy(W.DS.prepareTeleport(viajero), "guardado para viajar")
	local coins = d.coins
	pica(W, W.M.SOLO, { { player = uno } })
	H.eq(W.estado:GetAttribute("Estado"), "espera")
	H.eq(d.coins, coins, "aquí ya no se paga: no se guardaría")
	W.leave(viajero)
	local _, dv = W.entra({ userId = 7 })
	H.run(6)
	H.truthy(dv.coins > coins, "se cobra al llegar")
end)

------------------------------------------------------------------ SIN SPAM NI BLOQUEOS
H.case("con doce personas picando, la vida se replica como mucho 4 veces por segundo", function()
	local W = mundo()
	W.hasta("activa")
	local todos = {}
	for i = 1, 12 do
		todos[i] = { player = W.entra(), golpes = 6 }
	end
	local cambios = 0
	W.estado:GetAttributeChangedSignal("HP"):Connect(function() cambios += 1 end)
	local desde = H.mark()
	pica(W, 20, todos)
	H.truthy(cambios > 10 and cambios <= 20 * 4 + 1, "cambios de vida en 20 s: " .. cambios)
	H.eq(#H.sent("RockBroken", nil, desde), 0, "ningún remoto por golpe")
	H.eq(#H.sent("Notify", nil, desde), 0, "ni avisos")
end)

H.case("no sale encima de nadie: es blanda hasta que se aparta", function()
	local W = mundo()
	W.hasta("aviso")
	local dentro = W.entra({ position = W.M.POSITION + V.new(2, 3, 1) })
	W.hasta("activa")
	local rock = W.roca()
	H.eq(rock.CanCollide, false, "se puede salir andando") H.eq(rock.Bloque.CanCollide, false)
	H.run(3)
	H.eq(rock.CanCollide, false, "sigue blanda mientras haya alguien dentro")
	W.moveTo(dentro, W.M.POSITION + V.new(16, 3, 0))
	H.run(1)
	H.eq(rock.CanCollide, true, "ya es sólida") H.eq(rock.Bloque.CanCollide, true)
	H.eq(rock.Adorno.CanCollide, false, "lo que era adorno sigue siéndolo")
end)

H.case("IR deja fuera de la roca, de pie y sin dejar a nadie atascado", function()
	local W = mundo()
	W.hasta("activa")
	local casa = W.Fields[1].center + V.new(0, 3, 0)
	local player = W.entra({ position = casa })
	H.eq(W.Mega.travel(player, "Volver"), false, "todavía no hay adónde volver")
	H.eq(W.Mega.travel(player, "Ir"), true)
	local root = player.Character.HumanoidRootPart
	local d = root.Position - W.M.POSITION
	local lejos = math.sqrt(d.X * d.X + d.Z * d.Z)
	H.truthy(lejos > W.roca():GetAttribute("Radius") + 3, "fuera de la roca: " .. lejos)
	H.truthy(lejos < W.roca():GetAttribute("Radius") + 12, "y al alcance del taladro: " .. lejos)
	H.eq(player:GetAttribute("MegavetaVolver"), true)
	H.eq(W.Mega.travel(player, "Volver"), false, "dos viajes seguidos, no")
	H.run(2)
	H.eq(W.Mega.travel(player, "Volver"), true)
	H.eq(root.Position.X, casa.X) H.eq(player:GetAttribute("MegavetaVolver"), nil)
	-- Un fallo a medio viaje no deja el botón muerto.
	H.run(2)
	player.Character.PivotTo = function() error("se cae") end
	W.Mega.travel(player, "Ir")
	player.Character.PivotTo = nil
	H.run(2)
	H.eq(W.Mega.travel(player, "Ir"), true, "se puede volver a intentar")
	for _, montado in { "OnRails", "Riding" } do
		H.run(2)
		player.Character:SetAttribute(montado, true)
		H.eq(W.Mega.travel(player, "Ir"), false, montado)
		player.Character:SetAttribute(montado, nil)
	end
	H.run(2)
	player:SetAttribute("MecaMontado", "Topo")
	H.eq(W.Mega.travel(player, "Ir"), false, "en meca")
end)

-- Prueba de Codex del 25-12 (CODEX-QA-2512, punto 9): IR desde la capa 6, la mina se queda vacía, a los tres minutos
-- vuelve a la capa 1 y VOLVER dejaba al jugador debajo del suelo.
H.case("VOLVER nunca deja bajo el suelo: si la mina ha cambiado, a su puerta", function()
	for _, caso in { "igual", "reiniciada", "sin suelo", "con una roca" } do
		local W = mundo()
		local mina = W.MS.fields[1]
		mina:SetAttribute("Nivel", 6)
		local hondo = W.Fields[1].center + V.new(10, -57, 5)
		local player = W.entra({ position = hondo })
		W.hasta("activa")
		H.eq(W.Mega.travel(player, "Ir"), true)
		H.run(185)
		if caso == "reiniciada" then
			mina:SetAttribute("Nivel", 1)
		elseif caso == "sin suelo" then
			W.suelo = function(at) return at.Y > -20 end
		elseif caso == "con una roca" then
			W.ocupado = function(at) return (at - hondo).Magnitude < 3 end
		end
		H.eq(W.Mega.travel(player, "Volver"), true, caso)
		local at = player.Character.HumanoidRootPart.Position
		if caso == "igual" then
			H.eq(at, hondo, "a su sitio")
		else
			H.eq(at, W.MS.parcelArrival(1).Position, caso .. ": a la puerta de su mina, que no se rompe")
		end
		H.eq(player:GetAttribute("MegavetaVolver"), nil)
	end
end)

-- Zonas.at solo llega a 60 studs por debajo de la mina, y la capa 6 de las cuevas nuevas ronda esa hondura.
H.case("más hondo de lo que Zonas.at reconoce, tampoco deja bajo el suelo", function()
	local W = mundo()
	W.MS.fields[1]:SetAttribute("Nivel", 6)
	local hondo = W.Fields[1].center + V.new(10, -82, 5)
	H.eq(W.MS.fieldAt(hondo), nil, "ahí Zonas.at no sabe qué mina es")
	local player = W.entra({ position = hondo })
	W.hasta("activa")
	W.Mega.travel(player, "Ir")
	H.run(185)
	W.MS.fields[1]:SetAttribute("Nivel", 1)
	H.eq(W.Mega.travel(player, "Volver"), true)
	H.eq(player.Character.HumanoidRootPart.Position, W.MS.parcelArrival(1).Position, "a la puerta")
end)

H.case("la mina que cambia mientras carga el sitio tampoco engaña: se mira otra vez al llegar", function()
	local W = mundo()
	W.MS.fields[1]:SetAttribute("Nivel", 6)
	local player = W.entra({ position = W.Fields[1].center + V.new(10, -57, 5) })
	W.hasta("activa")
	W.Mega.travel(player, "Ir")
	H.run(20)
	rawset(player, "RequestStreamAroundAsync", function() W.MS.fields[1]:SetAttribute("Nivel", 1) end)
	W.Mega.travel(player, "Volver")
	H.eq(player.Character.HumanoidRootPart.Position, W.MS.parcelArrival(1).Position)
end)

H.case("IR no lleva a una Megaveta en la que ya no da tiempo, y lo explica", function()
	local W = mundo()
	W.hasta("activa")
	local uno = W.entra({ name = "Uno" })
	local lejos = W.entra({ name = "Lejos", position = W.Fields[1].center + V.new(0, 3, 0) })
	pica(W, W.M.SOLO - 5, { { player = uno } })
	local desde = H.mark()
	H.eq(W.Mega.travel(lejos, "Ir"), false, "le quedan unos segundos")
	H.eq(#H.sent("Notify", lejos, desde), 1, "se le dice por qué")
	pica(W, 8, { { player = uno } })
	W.hasta("activa")
	H.eq(W.Mega.travel(lejos, "Ir"), true, "a la siguiente, sí")
	-- Sin nadie picando también se acaba el tiempo.
	local W2 = mundo()
	W2.hasta("activa")
	local otro = W2.entra({ position = W2.Fields[1].center + V.new(0, 3, 0) })
	H.run(W2.M.LIMIT - 5)
	H.eq(W2.Mega.travel(otro, "Ir"), false, "quedan 5 s de reloj")
end)

H.case("quien ya cobró esta en otro servidor puede ir a ayudar, sabiendo que no cobra otra vez", function()
	local W = mundo()
	W.hasta("activa")
	local player, data = W.entra({ position = W.Fields[1].center + V.new(0, 3, 0) })
	W.Coop.libro(data).ultimo = W.estado:GetAttribute("Suceso")
	H.run(2)
	local desde = H.mark()
	H.eq(W.Mega.travel(player, "Ir"), true)
	H.eq(#H.sent("Notify", player, desde), 1, "se le avisa")
	H.eq(player:GetAttribute("MegavetaVolver"), true, "y tiene cómo volver")
end)

-- Control de Codex de las 05:30, punto 9: tres casos en los que el viaje daba por bueno un sitio que no lo era.
H.case("tras La Estirpe, VOLVER no lleva a una mina que ya no está abierta: se anula y se explica", function()
	for _, hondura in { 3, -72 } do -- arriba, y en una capa más honda de lo que Zonas.at reconoce
		local W = mundo()
		local cantera = W.Fields[4].center + V.new(20, hondura, 5)
		local player, data = W.entra({ zonas = 4, position = cantera })
		W.hasta("activa")
		H.eq(W.Mega.travel(player, "Ir"), true)
		data.zones = 1
		W.moveTo(player, V.new(0, 6, 62)) -- reaparece en la plaza
		H.run(60)
		local desde = H.mark()
		H.eq(W.Mega.travel(player, "Volver"), false, "a " .. hondura)
		H.eq(player.Character.HumanoidRootPart.Position.Z, 62, "no se ha movido")
		H.eq(#H.sent("Notify", player, desde), 1, "se le dice por qué")
		H.eq(player:GetAttribute("MegavetaVolver"), nil, "y el botón se va")
		-- Quien no ha cambiado de zonas vuelve como siempre.
		local otro = W.entra({ name = "Otro", zonas = 4, position = cantera })
		W.hasta("activa")
		H.eq(W.Mega.travel(otro, "Ir"), true)
		H.run(5)
		H.eq(W.Mega.travel(otro, "Volver"), true)
		H.eq(otro.Character.HumanoidRootPart.Position, cantera)
	end
end)

H.case("VOLVER con la puerta ocupada: al lado, y si no cabe en ninguno, espera sin gastar la vuelta", function()
	local W = mundo()
	W.MS.fields[1]:SetAttribute("Nivel", 6)
	local player = W.entra({ position = W.Fields[1].center + V.new(10, -57, 5) })
	W.hasta("activa")
	W.Mega.travel(player, "Ir")
	H.run(5)
	W.MS.fields[1]:SetAttribute("Nivel", 1)
	local antes, desde = player.Character.HumanoidRootPart.Position, H.mark()
	W.ocupado = function() return true end
	H.eq(W.Mega.travel(player, "Volver"), false, "todo ocupado")
	H.eq(player.Character.HumanoidRootPart.Position, antes, "no se ha movido")
	H.eq(#H.sent("Notify", player, desde), 1, "se le dice por qué")
	H.eq(player:GetAttribute("MegavetaVolver"), true, "la vuelta sigue ahí")
	H.run(2)
	local puerta = W.MS.parcelArrival(1).Position
	W.ocupado = function(at) return (at - puerta).Magnitude < 3 end
	H.eq(W.Mega.travel(player, "Volver"), true, "al lado de la puerta")
	local at = player.Character.HumanoidRootPart.Position
	H.truthy((at - puerta).Magnitude >= 3 and (at - puerta).Magnitude <= 13, "cerca de la puerta: " .. tostring(at))
	local u, v = math.abs(at.X - W.Fields[1].center.X), math.abs(at.Z - W.Fields[1].center.Z)
	H.truthy(u > 50 and u < 70 and v < 50, "en la orilla, que no se rompe")
end)

H.case("IR con sitios ocupados elige uno libre; con todos ocupados no mueve a nadie y lo explica", function()
	local W = mundo()
	local casa = W.Fields[1].center + V.new(0, 3, 0)
	local player = W.entra({ position = casa })
	W.hasta("activa")
	W.ocupado = function() return true end
	local desde = H.mark()
	H.eq(W.Mega.travel(player, "Ir"), false)
	H.eq(player.Character.HumanoidRootPart.Position, casa, "no se ha movido")
	H.eq(#H.sent("Notify", player, desde), 1, "se le dice por qué")
	H.eq(player:GetAttribute("MegavetaVolver"), nil, "y no aparece una vuelta que no existe")
	H.run(2)
	W.ocupado = function(at) return at.X > -12 end -- solo queda libre el lado oeste
	H.eq(W.Mega.travel(player, "Ir"), true)
	H.truthy(player.Character.HumanoidRootPart.Position.X <= -12, "en uno libre")
end)

H.case("si mientras carga el sitio la Megaveta se acaba, no lleva a nadie para nada", function()
	for _, caso in { { quedan = 8.5, carga = 5 }, { quedan = 9, carga = 12 } } do
		local W = mundo()
		local casa = W.Fields[1].center + V.new(0, 3, 0)
		local player = W.entra({ position = casa })
		W.hasta("activa")
		H.run(W.estado:GetAttribute("Fin") - H.time() - caso.quedan)
		rawset(player, "RequestStreamAroundAsync", function() W.G.task.wait(caso.carga) end)
		local desde, ok = H.mark(), nil
		W.G.task.spawn(function() ok = W.Mega.travel(player, "Ir") end)
		H.run(caso.carga + 1)
		H.eq(ok, false, "con " .. caso.quedan .. " s y " .. caso.carga .. " de carga")
		H.eq(player.Character.HumanoidRootPart.Position, casa, "no se ha movido")
		H.eq(#H.sent("Notify", player, desde), 1, "se le dice por qué, una vez")
		H.eq(player:GetAttribute("MegavetaVolver"), nil)
	end
end)

------------------------------------------------------------------ RAÍCES EN LAS MINAS
local function raices(W, id)
	local list = {}
	for _, rock in W.minas[id]:GetChildren() do
		if rock:GetAttribute("Raiz") then
			H.truthy(rock:HasTag("RaizMegaveta"), "marca y etiqueta van juntas")
			table.insert(list, rock)
		end
	end
	return list
end
local function junto(W, player, rock)
	W.moveTo(player, rock.Position + V.new(5, 1, 0))
	W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
end

H.case("sin salir de su mina también ayuda: una raíz por jugador, y romperla cuenta", function()
	local W = mundo()
	local player, data = W.entra({ position = W.Fields[1].center + V.new(0, 3, 0) })
	H.eq(#raices(W, 1), 0, "fuera del suceso no hay raíces")
	W.hasta("activa")
	H.run(2)
	H.eq(#raices(W, 1), 1, "una para uno") H.eq(#raices(W, 2), 0, "en minas sin gente, ninguna")
	local rock = raices(W, 1)[1]
	H.eq(rock:GetAttribute("HP"), 1, "no cambia su vida")
	local cuantos = data.backpackCount
	junto(W, player, rock)
	H.run(0.3)
	H.truthy(data.backpackCount > cuantos, "da su mineral, como siempre")
	H.eq(data.eventos.curso.aporte, W.M.RAIZ, "segundos que vale") H.eq(data.eventos.curso.raices, 1)
	H.eq(player:GetAttribute("MegavetaRaices"), 1, "su pantalla se entera de que la rompió esa persona")
	H.eq(W.estado:GetAttribute("Raices"), 1)
	H.run(1)
	H.eq(#raices(W, 1), 0, "descansa un momento")
	H.run(W.M.RAIZ_ESPERA + 1)
	H.eq(#raices(W, 1), 1, "y brota otra")
	H.truthy(W.estado:GetAttribute("HP") < 100, "la Megaveta de la plaza lo nota")
end)

H.case("en la capa más honda también hay raíces, aunque Zonas.at ya no la reconozca", function()
	local W = mundo()
	W.entra({ position = W.Fields[1].center + V.new(0, -72, 0) })
	W.hasta("activa")
	H.run(2)
	H.eq(#raices(W, 1), 1)
end)

H.case("se puede ganar entera solo con raíces", function()
	local W = mundo()
	local player, data = W.entra({ position = W.Fields[1].center + V.new(0, 3, 0) })
	W.hasta("activa")
	local coins = data.lifetimeEarned
	while W.estado:GetAttribute("Estado") == "activa" do
		local rock = raices(W, 1)[1]
		if rock then
			data.backpack, data.backpackCount = {}, 0
			junto(W, player, rock)
		end
		H.run(1)
	end
	H.eq(W.estado:GetAttribute("Rotas"), 1, "rota desde la mina")
	H.near(data.lifetimeEarned - coins, W.M.COINS * W.Formulas.coinMultiplier(data), 1.01, "premio entero")
end)

H.case("nada de biomas cerrados: ni raíces ni premio de una zona sin abrir", function()
	local W = mundo()
	local player, data = W.entra({ position = W.Fields[2].center + V.new(0, 3, 0) }) -- solo tiene la 1
	W.hasta("activa")
	H.run(2)
	H.eq(#raices(W, 2), 0, "en la mina 2 no brota nada para quien no la tiene")
	local rock = W.minas[2]:GetChildren()[1]
	junto(W, player, rock)
	H.eq(rock.Parent, W.minas[2], "y sigue sin poder romper nada allí")
	H.eq((data.eventos or {}).curso, nil)
	W.entra({ position = W.Fields[2].center + V.new(8, 3, 0), zonas = 2 })
	H.run(2)
	H.eq(#raices(W, 2), 1, "para quien sí la tiene, una")
end)

H.case("las raíces son rocas normales y sin tocar; nunca vetas, sueltas, heladas ni ajenas", function()
	local W = mundo()
	local rocas = W.minas[1]:GetChildren()
	for i, rock in rocas do
		if i == 1 then
			rock:SetAttribute("Vein", true)
		elseif i == 2 then
			rock:SetAttribute("Temp", true)
		elseif i == 3 then
			rock:SetAttribute("Ice", 5)
		elseif i == 4 then
			rock:SetAttribute("OwnerId", 99)
		elseif i == 5 then
			rock:SetAttribute("Lucky", true)
		elseif i == 6 then
			rock:SetAttribute("MaxHP", 9)
		elseif i > 8 then
			rock:Destroy()
		end
	end
	for _ = 1, 4 do
		W.entra({ position = W.Fields[1].center + V.new(0, 3, 0) })
	end
	W.hasta("activa")
	H.run(3)
	H.eq(#raices(W, 1), 2, "solo las dos normales")
	for _, rock in raices(W, 1) do
		H.truthy(rock == rocas[7] or rock == rocas[8])
	end
end)

H.case("la raíz es una que se rompa pronto: antes la común de al lado que la dura que tienes pegada", function()
	local W = mundo()
	local player = W.entra({ position = W.Fields[1].center + V.new(0, 3, 0) })
	local rocas = W.minas[1]:GetChildren()
	table.sort(rocas, function(a, b)
		return (a.Position - W.Fields[1].center).Magnitude < (b.Position - W.Fields[1].center).Magnitude
	end)
	for i, rock in rocas do
		local hp = if i <= 3 then 80 else 4 -- las tres más cercanas, legendarias
		rock:SetAttribute("HP", hp)
		rock:SetAttribute("MaxHP", hp)
	end
	W.hasta("activa")
	H.run(2)
	H.eq(#raices(W, 1), 1) H.eq(raices(W, 1)[1]:GetAttribute("MaxHP"), 4)
	H.truthy(player.Parent)
end)

H.case("como mucho tres raíces por mina, y al acabar no queda ninguna", function()
	local W = mundo()
	for _ = 1, 6 do
		W.entra({ position = W.Fields[1].center + V.new(0, 3, 0) })
	end
	W.hasta("activa")
	H.run(3)
	H.eq(#raices(W, 1), W.M.RAICES)
	W.hasta("espera")
	H.eq(#raices(W, 1), 0)
	H.eq(#W.service("CollectionService"):GetTagged("RaizMegaveta"), 0, "etiquetas")
end)

H.case("romper una veta misteriosa durante el suceso vale como una raíz", function()
	local W = mundo()
	local player, data = W.entra({ position = W.Fields[1].center + V.new(0, 3, 0) })
	local veta = W.minas[1]:GetChildren()[20]
	veta:SetAttribute("Vein", true)
	W.hasta("activa")
	junto(W, player, veta)
	H.eq(data.eventos.curso.aporte, W.M.RAIZ) H.eq(W.estado:GetAttribute("Raices"), 1)
	-- Una roca cualquiera, no.
	for _, rock in W.minas[1]:GetChildren() do
		if not rock:GetAttribute("Raiz") and not rock:GetAttribute("Vein") then
			H.run(1)
			junto(W, player, rock)
			break
		end
	end
	H.eq(data.eventos.curso.aporte, W.M.RAIZ, "las demás rocas no cuentan")
end)

H.case("un fallo en las minas no deja el suceso atascado", function()
	local W = mundo()
	local player, data = W.entra()
	W.MS.fieldAt = function() error("mina a medio construir") end
	W.hasta("activa")
	pica(W, W.M.SOLO + 2, { { player = player } })
	H.eq(W.estado:GetAttribute("Estado"), "espera", "se rompe igual")
	H.truthy(data.coins > 0, "y se cobra")
end)

H.case("los robots no participan por ti", function()
	local W = mundo()
	local player, data = W.entra({ position = W.Fields[1].center + V.new(0, 3, 0) })
	W.hasta("activa")
	H.run(2)
	local rock = raices(W, 1)[1]
	W.GS.damageRock(rock, 100, player) -- así rompen los robots: sin collect
	H.run(1)
	H.eq((data.eventos or {}).curso, nil, "no apunta nada")
	H.eq(#raices(W, 1), 1, "y brota otra para el jugador")
end)

------------------------------------------------------------------ PARA LOS DEMÁS LOTES
H.case("alCobrar avisa una vez con lo que ha hecho cada uno, y un fallo ajeno no quita el premio", function()
	local W = mundo()
	local visto = {}
	W.Mega.alCobrar(function() error("lote ajeno roto") end)
	W.Mega.alCobrar(function(player, data, info) table.insert(visto, { player, data, info }) end)
	W.hasta("activa")
	local player, data = W.entra()
	local coins = data.coins
	pica(W, W.M.SOLO + 2, { { player = player } })
	H.eq(#visto, 1) H.eq(visto[1][1], player) H.eq(visto[1][2], data)
	local info = visto[1][3]
	H.eq(info.parte, 1) H.eq(info.rota, true) H.eq(info.gente, 1) H.eq(info.raices, 0) H.eq(info.tarde, false)
	H.eq(info.id, data.eventos.ultimo)
	H.truthy(data.coins > coins, "premio dado")
end)

H.case("se anuncia que ha caído con la forma de RockBroken que ha publicado Minerales", function()
	local W = mundo()
	W.hasta("activa")
	local player = W.entra()
	local desde = H.mark()
	pica(W, W.M.SOLO + 2, { { player = player } })
	local list = H.sent("RockBroken", nil, desde)
	H.eq(#list, 1)
	H.eq(list[1][3].mineral, "Megaveta") H.eq(list[1][3].rareza, 5) H.eq(list[1][3].nivel, 1)
	H.eq(list[1][3].privada, false) H.eq(list[1][3].de, nil, "no la rompe uno")
end)

H.case("hay un punto de guía a ras de suelo, fuera de la roca, y no estorba", function()
	local W = mundo()
	local guia
	for _, part in W.service("CollectionService"):GetTagged("PuntoGuia") do
		guia = if part:GetAttribute("Punto") == "megaveta" then part else guia
	end
	H.truthy(guia, "existe")
	H.eq(guia.CanCollide, false) H.eq(guia.CanQuery, false) H.eq(guia.CanTouch, false) H.eq(guia.Transparency, 1) H.eq(guia.Anchored, true)
	local d = guia.Position - W.M.POSITION
	H.truthy(math.sqrt(d.X * d.X + d.Z * d.Z) > 13, "fuera de la roca más ancha") H.near(guia.Position.Y, W.M.POSITION.Y, 1)
end)

H.case("en Studio se puede llamar con ProbarMegaveta; en el juego publicado no hace nada", function()
	for _, studio in { true, false } do
		local W = mundo({ studio = studio })
		H.run(20)
		W.workspace:SetAttribute("ProbarMegaveta", true)
		H.run(8)
		H.eq(W.estado:GetAttribute("Estado"), studio and "activa" or "espera", studio and "en Studio" or "publicado")
		if studio then
			local player, data = W.entra()
			pica(W, W.M.SOLO + 2, { { player = player } })
			H.truthy(data.coins > 0, "se cobra como una de verdad")
			local coins = data.coins
			W.hasta("activa") -- y la de la hora sale igual
			pica(W, W.M.SOLO + 2, { { player = player } })
			H.truthy(data.coins > coins, "la siguiente también")
		end
	end
end)

H.case("en el mundo abierto no hay Megaveta", function()
	local W = mundo({ placeId = 83856779197585 })
	H.eq(W.estado, nil)
end)

H.case("una partida antigua recibe su tabla vacía y no pierde nada", function()
	local W = mundo()
	local _, data = W.entra()
	local libro = W.Coop.libro(data)
	H.eq(libro, data.eventos) H.eq(libro.ultimo, 0) H.eq(libro.rotas, 0) H.eq(libro.curso, nil)
	H.eq(#H.badNumbers(data), 0)
end)

H.finish("Suceso cooperativo en el servidor")
