-- HANGAR DE MECAS en el servidor: compra con el precio a la vista, obra, equipar y picar montado. Usa el código real
-- de MechaService, MecaMina, MecaCatalogo, Compra y GameService; los modelos y el mundo gigante son dobles.
local V = H.Vector3

-- Lista de mecas de geoda con la misma forma que la del lote 13.
local GEODA = { geo_granate = { id = "geo_granate", name = "Puño Granate", base = 1, geoda = true }, geo_rubi = { id = "geo_rubi", name = "Corona Rubí", base = 7, geoda = true } }

local function mundo(o)
	o = o or {}
	local paredes = {}
	local W
	local extra = {
		["shared/Mecha/MechaModels"] = setmetatable({
			weld = function() end, setEmitters = function() end, box = function() end, DEBRIS_GROUP = "x",
		}, { __index = function() return function() end end }),
		["shared/Mecha/MecaForja"] = { publicar = function() end },
		["shared/BrocaHelicoidal"] = { publicar = function() end },
		["shared/Config/GeodaMecas"] = if SOURCES["shared/Config/GeodaMecas"] then nil else { def = function(id) return GEODA[id] end }, -- la de verdad, si está
		["shared/Config/Combate"] = { ON = false, PRACTICA = false },
		["server/Services/CombatService"] = { setEnabled = function(player, si) player:SetAttribute("CombatDisabled", (not si) or nil) end },
		["server/Services/MechaWorld"] = {},
	}
	extra["shared/Mecha/MecaModelos"] = {
		construir = function(id, op)
			local m = W.G.Instance.new("Model")
			local base = W.G.Instance.new("Part", m)
			base.Name = "HumanoidRootPart"
			base.Size = V.new(2, 0.4, 2)
			m.PrimaryPart = base
			m:SetAttribute("PilotoY", 8.05)
			m:SetAttribute("CockpitFloor", 6.9)
			m:SetAttribute("Quien", id)
			m:SetAttribute("Casco", op and op.casco)
			return m
		end,
		soltar = function() end,
	}
	W = H.server({ extraStubs = extra, backend = o.backend, name = o.name })
	W.G.RaycastParams = { new = function() return {} end }
	W.workspace.GetServerTimeNow = function() return H.time() end
	-- Suelo en y = 2 y las paredes que ponga la prueba: { x1, x2 } corta los rayos que las cruzan en X; { techo = y } es un techo.
	W.workspace.Raycast = function(_, desde, hacia)
		local mejor
		local function apunta(t, pieza)
			if t >= 0 and t <= 1 and (not mejor or t < mejor.t) then
				mejor = { t = t, Position = desde + hacia * t, Instance = pieza, Normal = V.new(0, 1, 0) }
			end
		end
		if hacia.Y < 0 then
			apunta((2 - desde.Y) / hacia.Y, W.suelo)
		end
		for _, p in paredes do
			if p.techo and hacia.Y > 0 then
				apunta((p.techo - desde.Y) / hacia.Y, W.pared)
			elseif p.x and hacia.X ~= 0 then
				apunta((p.x - desde.X) / hacia.X, W.pared)
			end
		end
		return mejor
	end
	W.suelo = W.G.Instance.new("Part", W.workspace)
	W.pared = W.G.Instance.new("Part", W.workspace)
	W.paredes = paredes
	W.MS = W.require("server/Services/MechaService")
	W.Mina = W.require("server/Services/MecaMina")
	W.Cat = W.require("shared/Mecha/MecaCatalogo")
	W.MS.start({ world = false })
	W.mr = W.service("ReplicatedStorage"):FindFirstChild("MechaRemotes")
	function W.pide(player, ...)
		local args, r = table.pack(...), nil
		task.spawn(function()
			r = table.pack(W.mr.Request.OnServerInvoke(player, table.unpack(args, 1, args.n)))
		end)
		H.run(0)
		return table.unpack(r or {}, 1, r and r.n or 0)
	end
	function W.haz(player, accion, dato)
		W.mr.Action.OnServerEvent:Fire(player, accion, dato)
		H.run(0)
	end
	return W
end

local function entra(W, p)
	local player, data = W.join(p or { userId = 501, position = V.new(0, 5, 0) })
	local h = player.Character:FindFirstChildOfClass("Humanoid")
	h.RigType = "R15"
	h.HipHeight, h.JumpPower, h.JumpHeight, h.UseJumpPower = 2, 50, 7.2, false
	player.Character.HumanoidRootPart.Size, player.Character.HumanoidRootPart.Anchored = V.new(2, 2, 1), false
	return player, data
end

local function conMeca(W, nivel, p)
	local player, data = entra(W, p)
	data.mecha = { tier = nivel, equipped = nivel, paint = 1, kills = 0, broken = 0 }
	W.haz(player, "Sync")
	return player, data
end

-- Lo que quita un golpe del meca a una roca enorme, en golpes de tu taladro por segundo.
local function fuerza(W, p, d)
	local vida = 1e15
	local roca = W.rock(p, { hp = vida, position = V.new(p.Character.HumanoidRootPart.Position.X + 8, 4, 0) })
	d.backpackCount = 0
	H.run(1.2)
	W.haz(p, "Picar", { roca = roca })
	local quita = vida - roca:GetAttribute("HP")
	roca:Destroy()
	return quita
end

H.case("El primer meca no se regala con el taladro 13: hay que comprarlo; quien ya lo tenía lo conserva", function()
	local W = mundo()
	local p, d = entra(W)
	d.drill, d.coins = 14, 0
	W.haz(p, "Sync")
	H.eq(d.mecha.tier, 0, "sin regalo") H.eq(p:GetAttribute("MecaEquipado"), nil) H.eq(p:GetAttribute("MecaSiguiente"), 1)
	W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), nil, "no se pilota sin comprar")
	H.eq(W.pide(p, "Equip", 1), false) H.eq(W.pide(p, "Paint", 2), false)
	H.eq(W.pide(p, "Buy", 1, { precio = W.Cat.precio(1) }), false, "sin saldo") H.eq(d.coins, 0)
	d.coins = W.Cat.precio(1)
	H.run(1)
	H.eq(W.pide(p, "Buy", 1, { precio = W.Cat.precio(1) }), true)
	W.haz(p, "Call") W.haz(p, "Sync")
	H.eq(p:GetAttribute("MecaMontado"), nil, "con la obra a medias tampoco") H.eq(d.mecha.tier, 0) H.eq(W.pide(p, "Equip", 1), false)
	H.run(W.Cat.LISTA[1].obra + 2)
	W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), 1, "terminada la obra, sí")
	local p2, d2 = entra(W, { userId = 502, position = V.new(40, 5, 0) })
	d2.drill, d2.coins, d2.mecha = 13, 0, { tier = 1, equipped = 1, paint = 3, kills = 2, broken = 9 }
	W.haz(p2, "Sync")
	H.eq(d2.mecha.tier, 1, "lo ya ganado se conserva") H.eq(d2.mecha.paint, 3) H.eq(p2:GetAttribute("MecaEquipado"), 1)
end)

H.case("De viaje no se compra, ni se equipa, ni se pinta: la partida ya ha salido", function()
	local W = mundo()
	local p, d = conMeca(W, 3)
	d.geodas = { mecas = { geo_granate = true } }
	d.coins = W.Cat.precio(4)
	local seguro, abierta = W.DS.isTeleporting, W.DS.abierta
	W.DS.isTeleporting = function() return true end
	if abierta then W.DS.abierta = function() return false end end -- la pregunta equivalente del guardado de Geodas
	for _, pide in { { "Buy", 4, { precio = W.Cat.precio(4) } }, { "Equip", 1 }, { "Equip", "geo_granate" }, { "Paint", 2 }, { "Paint", 2, "geo_granate" } } do
		H.run(1)
		local ok, _, info = W.pide(p, table.unpack(pide, 1, 3))
		H.eq(ok, false, pide[1]) H.eq(info.motivo, "cerrado", pide[1])
	end
	H.eq(d.coins, W.Cat.precio(4)) H.eq(d.mecha.equipped, 3) H.eq(d.mecha.puesto, nil) H.eq(d.mecha.paint, 1) H.eq(d.mecha.pinturas, nil) H.eq(d.mechaBuild, nil)
	W.DS.isTeleporting, W.DS.abierta = seguro, abierta
	H.run(1)
	H.eq(W.pide(p, "Equip", 1), true, "al llegar, sí")
end)

H.case("La pintura es de cada meca de geoda; los del hangar comparten la suya", function()
	local W = mundo()
	local p, d = entra(W)
	d.geodas = { mecas = { geo_granate = true, geo_rubi = true } }
	W.haz(p, "Sync")
	local ok, texto, info = W.pide(p, "Paint", 3)
	H.eq(ok, true, "solo con geodas también se pinta") H.eq(info.id, "geo_granate", "pinta el que llevas") H.eq(d.mecha.pinturas.geo_granate, 3) H.eq(d.mecha.paint, 1)
	d.mecha.tier, d.mecha.equipped = 1, 1
	H.eq(W.pide(p, "Equip", "geo_rubi"), true)
	ok, texto, info = W.pide(p, "Paint", 2)
	H.eq(info.id, "geo_rubi", "la geoda, no el 1") H.eq(d.mecha.pinturas.geo_rubi, 2) H.eq(d.mecha.paint, 1, "el 1 sigue de fábrica")
	H.run(1)
	ok, texto, info = W.pide(p, "Paint", 4, 1)
	H.eq(info.id, 1) H.eq(d.mecha.paint, 4) H.eq(d.mecha.pinturas.geo_rubi, 2)
	H.eq(W.pide(p, "Paint", 2, "geo_zafiro"), false, "no es suyo") H.eq(W.pide(p, "Paint", 2, 5), false) H.eq(W.pide(p, "Paint", 2, {}), false)
	H.eq(d.mecha.pinturas.geo_zafiro, nil)
end)

H.case("Compra con el precio a la vista: cobra justo, una sola vez, y empieza la obra", function()
	local W = mundo()
	local p, d = entra(W)
	local precio = W.Cat.precio(1)
	d.coins = precio - 1
	local ok, texto, info = W.pide(p, "Buy", 1, { precio = precio })
	H.eq(ok, false, "sin saldo") H.eq(info.motivo, "monedas") H.eq(info.falta, 1) H.eq(d.coins, precio - 1, "no cobra")
	d.coins = precio + 7
	ok, texto, info = W.pide(p, "Buy", 1, { precio = precio - 1 })
	H.eq(ok, false, "precio viejo") H.eq(info.motivo, "precio") H.eq(info.precio, precio) H.eq(d.coins, precio + 7, "no cobra")
	ok, texto, info = W.pide(p, "Buy", 1)
	H.eq(info.motivo, "precio", "sin precio a la vista no hay compra")
	ok, texto, info = W.pide(p, "Buy", 1, { precio = precio })
	H.eq(ok, true, "compra: " .. tostring(texto)) H.eq(d.coins, 7, "precio exacto") H.eq(info.id, 1) H.eq(info.precio, precio)
	H.eq(info.segundos, W.Cat.LISTA[1].obra) H.eq(d.mecha.tier, 0, "aún no es suyo") H.eq(p:GetAttribute("MecaObra"), 1)
	-- Respuesta perdida o segundo toque: ni error ni segundo cobro.
	d.coins = precio * 3
	ok, texto, info = W.pide(p, "Buy", 1, { precio = precio })
	H.eq(ok, true) H.eq(info.motivo, "repetida") H.eq(d.coins, precio * 3, "no cobra dos veces")
	ok, texto, info = W.pide(p, "Buy", 2, { precio = W.Cat.precio(2) })
	H.eq(ok, false) H.eq(info.motivo, "obra")
	H.run(W.Cat.LISTA[1].obra + 1.5)
	H.eq(d.mecha.tier, 1, "terminado") H.eq(d.mecha.equipped, 1, "puesto") H.eq(d.mechaBuild, nil)
	H.eq(p:GetAttribute("MecaNivel"), 1) H.eq(p:GetAttribute("MecaEquipado"), 1) H.eq(p:GetAttribute("MecaObra"), nil)
	H.eq(#H.sent("Event", p) > 0, true)
	ok, texto, info = W.pide(p, "Buy", 1, { precio = precio })
	H.eq(info.motivo, "ya") H.eq(d.coins, precio * 3)
end)

H.case("En orden, y con peticiones raras no pasa nada", function()
	local W = mundo()
	local p, d = entra(W)
	d.coins = 1e13
	local ok, _, info = W.pide(p, "Buy", 3, { precio = W.Cat.precio(3) })
	H.eq(ok, false) H.eq(info.motivo, "orden") H.eq(d.coins, 1e13)
	for _, id in { 0, 9, -1, 1.5, 0 / 0, math.huge, "1", {}, true } do
		H.run(0.3)
		H.eq(W.pide(p, "Buy", id, { precio = 1 }), false, "id " .. tostring(id))
	end
	H.run(2)
	for _, visto in { false, 1, "x", {}, { precio = "1" }, { precio = 0 / 0 }, { precio = -5 } } do
		H.run(0.3)
		ok, _, info = W.pide(p, "Buy", 1, visto)
		H.eq(ok, false) H.eq(info.motivo, "precio")
	end
	H.run(2)
	for _, accion in { "purchase", 1, {}, false, "buy" } do
		H.eq(W.pide(p, accion, 1, { precio = W.Cat.precio(1) }), false)
	end
	H.eq(d.coins, 1e13, "saldo intacto") H.eq(d.mecha.tier, 0)
end)

H.case("Los ocho, uno detrás de otro, al precio del catálogo", function()
	local W = mundo()
	local p, d = entra(W)
	for id, ficha in W.Cat.LISTA do
		d.coins = ficha.precio
		H.eq(p:GetAttribute("MecaSiguiente") == id or id == 1, true, "siguiente")
		local ok, texto = W.pide(p, "Buy", id, { precio = ficha.precio })
		H.eq(ok, true, "compra " .. id .. " " .. tostring(texto)) H.eq(d.coins, 0)
		H.run(ficha.obra + 1.5)
		H.eq(d.mecha.tier, id) H.eq(d.mecha.equipped, id)
	end
	H.eq(p:GetAttribute("MecaSiguiente"), nil) H.eq(p:GetAttribute("MecaProgreso"), nil)
end)

H.case("Dos pulsaciones a la vez y un guardado que tarda: un solo cobro, y la venta de un robot no se pierde", function()
	local W = mundo()
	local p, d = entra(W)
	local precio = W.Cat.precio(1)
	d.coins = precio * 2
	local guardados = 0
	W.DS.confirmar = function(player, cambio)
		local data = W.DS.get(player)
		cambio(data)
		guardados += 1
		H.task.wait(3)
		return true
	end
	local r = {}
	for i = 1, 4 do
		task.spawn(function() r[i] = table.pack(W.mr.Request.OnServerInvoke(p, "Buy", 1, { precio = precio })) end)
	end
	H.run(1)
	d.coins += 500 -- vende un robot mientras se guarda
	H.run(3)
	local buenas = 0
	for i = 1, 4 do if r[i] and r[i][1] then buenas += 1 end end
	H.eq(guardados, 1, "un guardado") H.eq(buenas, 1, "una compra") H.eq(d.coins, precio + 500, "un cobro y la venta sigue")
end)

H.case("Si el guardado falla no se cobra, y la venta que entró en medio se queda", function()
	local W = mundo()
	local p, d = entra(W)
	local precio = W.Cat.precio(1)
	d.coins = precio
	W.DS.confirmar = function(player, cambio)
		local data = W.DS.get(player)
		H.task.wait(1)
		return false, "guardado" -- el módulo de datos no aplica nada si no puede guardar
	end
	local r
	task.spawn(function() r = table.pack(W.mr.Request.OnServerInvoke(p, "Buy", 1, { precio = precio })) end)
	H.run(0.5)
	d.coins += 40
	H.run(1)
	H.eq(r[1], false) H.eq(r[3].motivo, "comprobando") H.eq(d.coins, precio + 40) H.eq(d.mechaBuild, nil)
	H.eq(r[2]:find("no se ha cobrado", 1, true), nil, "no afirma lo que no sabe")
	-- Mientras no se aclara no se vende otra vez, aunque se pulse.
	local seguro = W.DS.save
	local fallos = 0
	W.DS.save = function() fallos += 1 return false end
	local ok, _, info = W.pide(p, "Buy", 1, { precio = precio })
	H.eq(ok, false) H.eq(info.motivo, "comprobando")
	H.run(12)
	H.truthy(fallos >= 2, "lo intenta varias veces") H.eq(d.coins, precio + 40, "sin cobro")
	W.DS.save = function() return true end
	W.DS.confirmar = nil
	H.run(25)
	H.eq(W.pide(p, "Buy", 1, { precio = precio }), true, "aclarado: se puede volver a comprar")
	H.eq(d.coins, 40, "un solo cobro")
	W.DS.save = seguro
end)

H.case("Se pierde la respuesta del almacén pero la compra quedó hecha: un cobro y un meca", function()
	local W = mundo()
	local p, d = entra(W)
	local precio = W.Cat.precio(1)
	d.coins = precio * 3
	local seguro = W.DS.save
	W.DS.save = function() return true end
	W.DS.confirmar = function(player, cambio)
		task.delay(1, cambio, W.DS.get(player)) -- el módulo de datos lo aclara un poco después
		return false, "guardado"
	end
	local ok, _, info = W.pide(p, "Buy", 1, { precio = precio })
	H.eq(ok, false) H.eq(info.motivo, "comprobando")
	H.run(4)
	H.eq(d.coins, precio * 2, "un cobro") H.truthy(d.mechaBuild or d.mecha.tier == 1, "y su obra")
	W.DS.confirmar = nil
	W.pide(p, "Buy", 1, { precio = precio })
	H.eq(d.coins, precio * 2, "pulsar otra vez no cobra")
	-- Si revienta a medias tampoco se queda bloqueado.
	H.run(W.Cat.LISTA[1].obra + 2)
	H.eq(d.mecha.tier, 1)
	d.coins = W.Cat.precio(2)
	W.DS.confirmar = function() error("sin red") end
	ok, _, info = W.pide(p, "Buy", 2, { precio = W.Cat.precio(2) })
	H.eq(ok, false) H.eq(info.motivo, "comprobando")
	W.DS.confirmar = nil
	H.run(4)
	H.eq(W.pide(p, "Buy", 2, { precio = W.Cat.precio(2) }), true, "se puede volver a comprar")
	W.DS.save = seguro
end)

-- Un almacén que escribe de verdad y puede quedarse sin contestar (pierde) o no recibir nada (muerto).
local function almacen()
	local function copia(x)
		if type(x) ~= "table" then return x end
		local c = {}
		for k, v in x do c[k] = copia(v) end
		return c
	end
	local s = { datos = {}, pierde = 0, muerto = false }
	function s:GetAsync(k) return copia(s.datos[k]) end
	function s:UpdateAsync(k, cambia)
		if s.muerto then error("sin red") end
		local nuevo = cambia(copia(s.datos[k]), { GetUserIds = function() return {} end, GetMetadata = function() return {} end })
		if nuevo == nil then return nil end
		s.datos[k] = copia(nuevo)
		if s.pierde > 0 then s.pierde -= 1 error("escrito, pero sin respuesta") end
		return copia(nuevo)
	end
	return s
end

H.case("Con el guardado seguro de verdad: respuesta perdida, almacén caído y salida a medias; siempre un cobro o ninguno", function()
	local W = mundo()
	if not W.DS.abierta then return end -- el DataService de Geodas todavía no está en la base
	local s = almacen()
	W.DS.useTestStore(s)
	local p, d = entra(W, { userId = 888, position = V.new(0, 5, 0) })
	local precio = W.Cat.precio(1)
	local function compra(id)
		local r
		task.spawn(function() r = table.pack(W.mr.Request.OnServerInvoke(p, "Buy", id, { precio = W.Cat.precio(id) })) end)
		return function() return r end
	end
	-- 1) Se escribe tres veces y no contesta ninguna.
	d.coins, s.pierde = precio * 3, 3
	local dice = compra(1)
	H.run(15)
	H.eq(dice()[1], false) H.eq(dice()[3].motivo, "comprobando") H.eq(dice()[2]:find("no se ha cobrado", 1, true), nil)
	H.run(40)
	H.eq(d.coins, precio * 2, "un cobro") H.eq(d.mecha.tier, 1, "y su meca, solo")
	-- 2) El almacén no recibe nada: ni cobro ni obra, y al volver se puede repetir.
	d.coins, s.muerto = W.Cat.precio(2), true
	dice = compra(2)
	H.run(30)
	H.eq(dice()[1], false) H.eq(d.mechaBuild, nil)
	s.muerto = false
	H.run(60)
	H.eq(d.coins, W.Cat.precio(2), "sin cobro") H.eq(d.mecha.tier, 1)
	dice = compra(2)
	H.run(2)
	H.eq(dice()[1], true, "se repite") H.eq(d.coins, 0)
	H.run(W.Cat.LISTA[2].obra + 2)
	H.eq(d.mecha.tier, 2)
	-- 3) Sin respuesta, y se va antes de saberlo: en el almacén queda la compra entera.
	d.coins, s.pierde = W.Cat.precio(3) + 5, 99
	dice = compra(3)
	H.run(12)
	W.leave(p)
	H.run(30)
	s.pierde = 0
	local guardada
	for _, v in s.datos do guardada = v end
	H.eq(guardada.coins, 5, "un cobro guardado") H.truthy(guardada.mechaBuild and guardada.mechaBuild.id == 3 or guardada.mecha.tier == 3, "con su obra")
end)

H.case("Con las geodas de verdad: los ocho se equipan, se pilotan, pican con la fuerza de tu mejor nivel y guardan su pintura", function()
	if not SOURCES["shared/Config/GeodaMecas"] then return end -- el lote de Geodas todavía no está en la base
	local W = mundo()
	local Geo = W.require("shared/Config/GeodaMecas")
	H.eq(#Geo.LISTA, 8)
	local p, d = entra(W, { userId = 990, position = V.new(0, 5, 0) })
	d.mecha.tier = 3
	d.geodas = d.geodas or {}
	d.geodas.mecas = {}
	for i, meca in Geo.LISTA do
		H.eq(W.pide(p, "Equip", meca.id), false, meca.id .. ": aún no es suyo")
		d.geodas.mecas[meca.id] = true
		p:SetAttribute("MecasGeoda", Geo.texto(d))
		H.eq(W.pide(p, "Equip", meca.id), true, meca.id)
		H.eq(p:GetAttribute("MecaEquipado"), meca.id)
		local def = W.Cat.def and W.Cat.def(meca.id) or Geo.def(meca.id)
		H.eq(def.base, meca.base) H.eq(def.geoda, true)
		H.eq(W.Cat.fuerza(meca.id, d.mecha.tier), 3, "la fuerza del mejor que tiene, no la de su base")
		H.eq(W.pide(p, "Paint", 1 + i % 3, meca.id), true) H.eq(d.mecha.pinturas[meca.id], 1 + i % 3)
		H.eq(d.mecha.tier, 3, "no regala nivel") H.eq(d.mecha.paint or 1, 1, "ni pinta los del hangar")
		H.run(1)
	end
end)

H.case("El saldo baja mientras se guarda: no se compra en negativo", function()
	local W = mundo()
	local p, d = entra(W)
	local precio = W.Cat.precio(1)
	d.coins = precio
	W.DS.confirmar = function(player, cambio)
		H.task.wait(1)
		local ok = cambio(W.DS.get(player))
		return ok ~= false, ok == false and "monedas" or nil
	end
	local r
	task.spawn(function() r = table.pack(W.mr.Request.OnServerInvoke(p, "Buy", 1, { precio = precio })) end)
	H.run(0.5)
	d.coins -= 10
	H.run(1)
	H.eq(r[1], false, "no compra") H.eq(d.coins, precio - 10) H.eq(d.mechaBuild, nil)
end)

H.case("La obra sigue al salir del juego", function()
	local backend = H.newBackend()
	local W = mundo({ backend = backend })
	local p, d = entra(W)
	d.coins = W.Cat.precio(1)
	H.eq(W.pide(p, "Buy", 1, { precio = W.Cat.precio(1) }), true)
	H.run(1)
	W.leave(p)
	H.run(60)
	local W2 = mundo({ backend = backend, name = "otro" })
	local p2, d2 = entra(W2)
	H.run(2)
	H.eq(d2.mecha.tier, 1, "listo al volver") H.eq(d2.coins, 0) H.eq(p2:GetAttribute("MecaEquipado"), 1)
end)

H.case("Los de geoda se equipan sin subir de nivel ni pisar una obra", function()
	local W = mundo()
	local p, d = entra(W)
	H.eq(W.pide(p, "Equip", "geo_granate"), false, "no es suyo")
	d.geodas = { mecas = { geo_granate = true, geo_inventado = true } }
	p:SetAttribute("MecasGeoda", "geo_granate")
	H.eq(W.pide(p, "Equip", "geo_inventado"), false, "no existe")
	H.eq(W.pide(p, "Equip", "geo_rubi"), false, "no es suyo")
	d.coins = W.Cat.precio(1)
	H.eq(W.pide(p, "Buy", 1, { precio = W.Cat.precio(1) }), true)
	H.eq(W.pide(p, "Equip", "geo_granate"), true)
	H.eq(p:GetAttribute("MecaEquipado"), "geo_granate") H.eq(d.mecha.tier, 0) H.eq(d.mechaBuild.id, 1, "la obra sigue")
	H.eq(p:GetAttribute("MecaNivel"), 0)
	W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), "geo_granate", "se puede pilotar") H.eq(p:GetAttribute("MecaModo"), "mina")
	local primera = fuerza(W, p, d)
	H.run(W.Cat.LISTA[1].obra + 2)
	H.eq(d.mecha.tier, 1) H.eq(p:GetAttribute("MecaMontado"), "geo_granate", "no se cambia montado") H.eq(p:GetAttribute("MecaEquipado"), "geo_granate")
	H.eq(W.pide(p, "Equip", 1), true) H.eq(p:GetAttribute("MecaEquipado"), 1) H.eq(p:GetAttribute("MecaMontado"), 1, "cambia de meca sin bajarse")
	H.eq(W.pide(p, "Equip", "geo_granate"), true)
	H.run(1)
	H.near(fuerza(W, p, d), primera, primera * 1e-6, "con la fuerza del primero")
	-- Montado en el de geoda mientras acaba la obra del 2: desde ese momento pica con la fuerza del 2.
	d.coins = W.Cat.precio(2)
	H.eq(W.pide(p, "Buy", 2, { precio = W.Cat.precio(2) }), true)
	H.run(W.Cat.LISTA[2].obra + 2)
	H.eq(d.mecha.tier, 2) H.eq(p:GetAttribute("MecaMontado"), "geo_granate")
	H.near(fuerza(W, p, d) / primera, W.Cat.golpe(2, 1, 1) / W.Cat.golpe(1, 1, 1), 1e-6, "con la del mejor, sin bajarse")
	H.near(p.Character:FindFirstChildOfClass("Humanoid").WalkSpeed, W.Formulas.walkSpeed(d) * W.Cat.LISTA[2].paso, 0.01, "y su paso")
end)

H.case("Subir y bajar deja al avatar como estaba; se guarda solo al viajar, en un raíl, al caer y al irse", function()
	local W = mundo()
	local p, d = conMeca(W, 2)
	local h = p.Character:FindFirstChildOfClass("Humanoid")
	local paso = W.Formulas.walkSpeed(d)
	h.WalkSpeed = paso
	W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), 2) H.eq(p:GetAttribute("CombatDisabled"), true)
	H.near(h.HipHeight, 8.05 - 1, 0.01) H.near(h.WalkSpeed, paso * W.Cat.LISTA[2].paso, 0.01)
	H.eq(#W.service("CollectionService"):GetTagged("Mecha"), 1)
	H.run(1)
	W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), nil) H.eq(p:GetAttribute("CombatDisabled"), nil) H.eq(h.HipHeight, 2) H.near(h.WalkSpeed, paso, 0.01)
	H.eq(#W.service("CollectionService"):GetTagged("Mecha"), 0, "sin restos")
	for _, caso in {
		function() p.Character:SetAttribute("Riding", true) end,
		function() p:SetAttribute("Viajando", "Bosque") end,
		function() h.Health = 0 end,
		function() W.moveTo(p, V.new(300, 5, 0)) end, -- viaje corto dentro del mismo mapa
		function() h.SeatPart = W.suelo end,
	} do
		h.Health, h.SeatPart = 100, nil
		p.Character:SetAttribute("Riding", nil) p:SetAttribute("Viajando", nil)
		W.moveTo(p, V.new(0, 5, 0))
		H.run(1)
		W.haz(p, "Call")
		H.eq(p:GetAttribute("MecaMontado"), 2)
		caso()
		H.run(0.9)
		H.eq(p:GetAttribute("MecaMontado"), nil, "guardado")
	end
	h.Health, h.SeatPart = 100, nil
	p:SetAttribute("Viajando", nil)
	W.moveTo(p, V.new(0, 5, 0))
	W.haz(p, "Call")
	for i = 1, 8 do -- andando a buen paso no se guarda
		W.moveTo(p, V.new(i * 12, 5, 0))
		H.run(0.4)
	end
	H.eq(p:GetAttribute("MecaMontado"), 2, "andando sigue montado")
	W.haz(p, "Call")
	H.run(1)
	W.moveTo(p, V.new(0, 5, 0))
	W.haz(p, "Call")
	W.leave(p)
	H.eq(#W.service("CollectionService"):GetTagged("Mecha"), 0, "al irse no queda el meca")
end)

H.case("No se sube sin meca, bajo techo, sin suelo ni de viaje", function()
	local W = mundo()
	local p, d = entra(W)
	W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), nil, "sin meca")
	d.mecha = { tier = 1, equipped = 1, paint = 1 }
	table.insert(W.paredes, { techo = 12 })
	H.run(1) W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), nil, "techo bajo")
	table.clear(W.paredes)
	W.moveTo(p, V.new(0, 60, 0))
	H.run(1) W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), nil, "en el aire")
	W.moveTo(p, V.new(0, 5, 0))
	p:SetAttribute("Viajando", "Bosque")
	H.run(1) W.haz(p, "Call")
	H.eq(p:GetAttribute("MecaMontado"), nil, "de viaje")
end)

H.case("Picar montado: rompe, llena la mochila y paga lo del catálogo; a pie no se suma", function()
	local W = mundo()
	local p, d = conMeca(W, 1)
	W.haz(p, "Call")
	local raiz = p.Character.HumanoidRootPart
	local fuerza = W.Cat.golpe(1, W.Formulas.power(d), W.Formulas.hitsPerSecond(d))
	local roca = W.rock(p, { hp = fuerza * 2.5, position = V.new(8, 4, 0) })
	H.run(1)
	W.haz(p, "Picar", { roca = roca })
	H.near(roca:GetAttribute("HP"), fuerza * 1.5, fuerza * 0.01, "un golpe")
	W.haz(p, "Picar", { roca = roca })
	W.haz(p, "Picar", { roca = roca }) W.haz(p, "Picar", { roca = roca }) W.haz(p, "Picar", { roca = roca })
	H.truthy(roca:GetAttribute("HP") > 0 or d.backpackCount == 1, "el ritmo lo pone el servidor")
	W.remotes.Drill.OnServerEvent:Fire(p, roca)
	H.run(2)
	W.haz(p, "Picar", { roca = roca })
	H.run(1)
	W.haz(p, "Picar", { roca = roca })
	H.truthy(d.backpackCount >= 1, "mineral en la mochila")
	local m = W.Mina.jinete(p).modelo
	H.truthy(m:GetAttribute("PicaN") >= 2, "los demás ven los golpes") H.truthy(m:GetAttribute("Pica"), "punto de contacto")
	local antes = d.backpackCount
	local otra = W.rock(p, { hp = 1, position = V.new(8, 4, 3) })
	W.remotes.Drill.OnServerEvent:Fire(p, otra)
	H.run(0.5)
	H.eq(d.backpackCount, antes, "la herramienta de mano no pica montado")
end)

H.case("Distancia, altura, pared, zona cerrada, mina ajena y mochila llena", function()
	local W = mundo()
	local p, d = conMeca(W, 1)
	W.haz(p, "Call")
	local function intenta(o, antes)
		H.run(1.2)
		local roca = W.rock(p, o)
		W.haz(p, "Picar", { roca = roca })
		local dio = roca:GetAttribute("HP") ~= o.hp
		roca:Destroy()
		return dio
	end
	local v = 1e9
	H.eq(intenta({ hp = v, position = V.new(8, 4, 0) }), true, "a mano")
	H.eq(intenta({ hp = v, position = V.new(30, 4, 0) }), false, "lejos")
	H.eq(intenta({ hp = v, position = V.new(8, -10, 0) }), false, "capa de abajo")
	H.eq(intenta({ hp = v, position = V.new(8, 40, 0) }), false, "muy arriba")
	table.insert(W.paredes, { x = 4 })
	H.eq(intenta({ hp = v, position = V.new(8, 4, 0) }), false, "detrás de una pared")
	table.clear(W.paredes)
	H.eq(intenta({ hp = v, field = 9, position = V.new(8, 4, 0) }), false, "zona cerrada")
	H.eq(intenta({ hp = v, owner = 999, position = V.new(8, 4, 0) }), false, "mina ajena")
	H.eq(intenta({ hp = v, owner = p.UserId, position = V.new(8, 4, 0) }), true, "la suya")
	d.backpackCount = W.Formulas.backpackCapacity(d)
	H.eq(intenta({ hp = v, position = V.new(8, 4, 0) }), false, "mochila llena")
	H.run(1.2)
	for _, sin in { "Lucky", "Megaveta" } do
		local roca = W.rock(p, { hp = v, position = V.new(8, 4, 0) })
		roca:SetAttribute(sin, true)
		H.run(1.2)
		W.haz(p, "Picar", { roca = roca })
		H.truthy(roca:GetAttribute("HP") < v, sin .. " se pica con la mochila llena")
		roca:Destroy()
	end
	d.backpackCount = 0
	for _, raro in { 5, "roca", {}, false, { roca = 1 }, { roca = p }, { roca = W.suelo } } do
		W.haz(p, "Picar", raro)
	end
	H.eq(#H.schedErrors, 0, "sin errores")
end)

H.case("Alcanza a las vecinas de su parcela y a ninguna otra", function()
	local W = mundo()
	local p, d = conMeca(W, 3)
	W.haz(p, "Call")
	H.run(1)
	local v = 1e9
	local a = W.rock(p, { hp = v, position = V.new(8, 4, 0) })
	local b = W.rock(p, { hp = v, position = V.new(8, 4, 6) })
	local c = W.rock(p, { hp = v, position = V.new(8, 4, -7) })
	local lejos = W.rock(p, { hp = v, position = V.new(8, 4, 40) })
	local ajena = W.rock(p, { hp = v, owner = 999, position = V.new(8, 4, 5) })
	local abajo = W.rock(p, { hp = v, position = V.new(8, -6, 0) })
	local suerte = W.rock(p, { hp = v, position = V.new(9, 4, 4) })
	suerte:SetAttribute("Lucky", true)
	W.haz(p, "Picar", { roca = a })
	local golpe = v - a:GetAttribute("HP")
	H.truthy(golpe > 0, "da a la señalada")
	H.near(v - b:GetAttribute("HP"), golpe / 2, golpe * 0.01) H.near(v - c:GetAttribute("HP"), golpe / 2, golpe * 0.01)
	for nombre, r in { lejos = lejos, ajena = ajena, abajo = abajo, suerte = suerte } do
		H.eq(r:GetAttribute("HP"), v, nombre)
	end
end)

H.case("La vecina que tapa una pared ni recibe daño ni gasta el sitio de otra", function()
	local W = mundo()
	local p, d = conMeca(W, 1)
	W.haz(p, "Call")
	H.run(1)
	local v = 1e9
	table.insert(W.paredes, { x = 9 })
	local a = W.rock(p, { hp = v, position = V.new(6, 4, 0) })
	local tapada = W.rock(p, { hp = v, position = V.new(12, 4, 0) })
	local vista = W.rock(p, { hp = v, position = V.new(6, 4, 8) })
	W.haz(p, "Picar", { roca = a })
	local golpe = v - a:GetAttribute("HP")
	H.truthy(golpe > 0)
	H.eq(tapada:GetAttribute("HP"), v, "detrás de la pared, intacta")
	H.eq(W.Cat.LISTA[1].rocas, 2, "el primero alcanza una vecina")
	H.near(v - vista:GetAttribute("HP"), golpe * W.Cat.VECINAS, golpe * 0.01, "la que se ve sí, aunque esté más lejos")
end)

H.case("Avalancha de peticiones: se corta sin afectar a otro jugador", function()
	local W = mundo()
	local p, d = conMeca(W, 1)
	local q, e = conMeca(W, 1, { userId = 777, position = V.new(100, 5, 0) })
	for _ = 1, 500 do W.mr.Action.OnServerEvent:Fire(p, "Sync") end
	local mandados = #H.sent("Event", p)
	H.truthy(mandados < 80, "respuestas " .. mandados)
	W.haz(q, "Call")
	H.eq(q:GetAttribute("MecaMontado"), 1, "el otro juega normal")
end)

H.finish("Hangar de mecas")
