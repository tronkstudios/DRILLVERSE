-- QA · Reconexión y bloqueo de sesión en Studio (servidor), con el motor real.
-- Lo ejecuta el hilo del mapa. Requisitos: Play en solitario con «Permitir acceso de Studio a
-- los servicios de API» DESACTIVADO (así DataService no tiene DataStore y nada real se toca).
-- Usa jugadores de mentira (tablas) y un DataStore de mentira que serializa con JSON, como la red.
-- Tarda unos 30 s: dos casos esperan de verdad los 12 s de llegada de DataService.
-- Al terminar, haz Stop: el DataStore de mentira se queda puesto hasta el final de esta sesión.
-- Cubre lo que tests/luau/qa_reconexion.luau no puede: task.wait, os.time y HttpService reales y
-- que la partida del jugador real se pueda guardar (JSON) sin perder campos.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
assert(RunService:IsStudio() and RunService:IsServer(), "Solo en el servidor de una prueba de Studio")
local DataService = require(game:GetService("ServerScriptService").Server.Services.DataService)

local out = {}
local function check(name, cond, extra)
	table.insert(out, (if cond then "OK    " else "FALLA ") .. name .. (if extra ~= nil then "  [" .. tostring(extra) .. "]" else ""))
end

local real = Players:GetPlayers()[1]
if real and not DataService.isTestSession(real) then
	return "PARADO: esta sesión guarda en un DataStore real. Desactiva el acceso a API Services (Configuración del juego > Seguridad) y repite."
end

-- 0. La partida del jugador real sobrevive a JSON (lo que hace Roblox al guardar).
if real and DataService.get(real) then
	local data = DataService.get(real)
	local ok, text = pcall(HttpService.JSONEncode, HttpService, data)
	check("la partida real se puede serializar", ok, not ok and text or #text .. " bytes")
	if ok then
		local back = HttpService:JSONDecode(text)
		check("JSON conserva monedas, mochila y taladro", back.coins == data.coins and back.backpackCount == data.backpackCount and back.drill == data.drill)
		local lost = {}
		for key, value in data do
			if back[key] == nil and type(value) ~= "function" then
				table.insert(lost, key)
			end
		end
		check("ningún campo se pierde al guardar", #lost == 0, table.concat(lost, ", "))
	end
end

-- DataStore de mentira con copia JSON al leer y al escribir.
-- El autoguardado del jugador real puede ejecutarse durante las esperas.
-- Cada aserción vigila su clave, y se registra cualquier escritura ajena.
local rows, writes, total = {}, {}, 0
local function count(player)
	return writes["player_" .. player.UserId] or 0
end
local fake = {}
function fake:UpdateAsync(key, transform)
	local old = rows[key] and HttpService:JSONDecode(rows[key]) or nil
	local new = transform(old)
	if new == nil then
		return nil
	end
	rows[key] = HttpService:JSONEncode(new)
	writes[key] = (writes[key] or 0) + 1
	total += 1
	return HttpService:JSONDecode(rows[key])
end
local function row(id)
	return rows["player_" .. id] and HttpService:JSONDecode(rows["player_" .. id])
end
DataService.useTestStore(fake)

local nextId = -9000
local function fakePlayer(teleportData)
	nextId -= 1
	local p = { UserId = nextId, Name = "QA" .. -nextId, Parent = Players, kicked = nil }
	function p:GetJoinData()
		return { TeleportData = teleportData }
	end
	function p:Kick(message)
		self.kicked = message
	end
	return p
end
local function twin(p, teleportData) -- el mismo usuario entrando otra vez (otro objeto Player)
	local q = fakePlayer(teleportData)
	q.UserId = p.UserId
	return q
end

local ok, err = pcall(function()
	-- 1. Nueva, salir y volver
	local p = fakePlayer()
	local data = DataService.load(p)
	check("partida nueva", data and data.coins == 0 and data.drill == 1)
	check("sesión escrita", row(p.UserId) and row(p.UserId).session ~= nil)
	data.coins, data.drill = 345, 2
	data.backpack = { ["qa:recon"] = { normal = 7, shiny = 1, value = 3 } }
	data.backpackCount = 8
	DataService.release(p)
	check("al salir se suelta la sesión", row(p.UserId).session == nil)
	local q = twin(p)
	local back = DataService.load(q)
	check("al volver: monedas y taladro", back and back.coins == 345 and back.drill == 2)
	check("al volver: mochila entera", back and back.backpackCount == 8 and back.backpack["qa:recon"] and back.backpack["qa:recon"].shiny == 1)

	-- 2. Sesión viva en otro servidor: espera 12 s y expulsa sin escribir
	local before = count(q)
	local other = twin(q)
	local t0 = os.clock()
	local got = DataService.load(other)
	check("con la sesión abierta en otro sitio no carga", got == nil and other.kicked ~= nil, string.format("%.1f s", os.clock() - t0))
	check("y no escribe", count(q) == before)
	DataService.release(q)

	-- 3. Servidor caído: sesión sin renovar hace 200 s
	local dead = fakePlayer()
	rows["player_" .. dead.UserId] = HttpService:JSONEncode({ coins = 12, saveId = 2, session = { id = "caido", t = os.time() - 200 } })
	local d3 = DataService.load(dead)
	check("tras un servidor caído se puede entrar", d3 and d3.coins == 12)
	DataService.release(dead)

	-- 4. Sesión robada: este servidor deja de guardar y expulsa
	local s = fakePlayer()
	local ds = DataService.load(s)
	local r = row(s.UserId)
	r.session = { id = "intruso", t = os.time() }
	r.coins = 999
	rows["player_" .. s.UserId] = HttpService:JSONEncode(r)
	ds.coins = 1
	check("guardar con la sesión robada falla", DataService.save(s) == false and s.kicked ~= nil)
	DataService.release(s)
	check("y no pisa al nuevo dueño", row(s.UserId).coins == 999)

	-- 5. Viaje entre places: el destino espera el saveId del origen
	local t = fakePlayer()
	local dt = DataService.load(t)
	dt.coins = 210
	local saveId = DataService.prepareTeleport(t)
	check("prepareTeleport devuelve saveId", saveId ~= nil, saveId)
	local w = count(t)
	DataService.release(t)
	check("al salir hacia otro place no se vuelve a escribir", count(t) == w)
	local arrive = twin(t, { saveId = saveId })
	local da = DataService.load(arrive)
	check("llega con lo guardado", da and da.coins == 210)
	DataService.release(arrive)

	-- 6. Llegada antes que el guardado del origen: espera y expulsa
	local early = twin(arrive, { saveId = (saveId or 0) + 5 })
	local w2, allBefore = count(early), total
	local previous = rows["player_" .. early.UserId]
	check("partida vieja: no carga", DataService.load(early) == nil and early.kicked ~= nil)
	check("partida vieja: no escribe", count(early) == w2 and rows["player_" .. early.UserId] == previous,
		string.format("escrituras en su clave %d, totales %d", count(early) - w2, total - allBefore))
end)
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
table.insert(out, "Haz Stop ahora: el DataStore de mentira sigue puesto en esta sesión.")
return table.concat(out, "\n")
