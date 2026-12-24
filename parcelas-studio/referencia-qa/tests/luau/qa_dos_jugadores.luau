-- Dos jugadores en el mismo servidor con el GameService real: partidas separadas, ventas a la
-- vez, la mina de otro, la misma roca a la vez, avisos solo a quien toca y salida de uno.
-- Ejecutar: py tests/luau/qa_correr.py dos_jugadores
local V = H.Vector3
local NEAR = V.new(78, 5, 8)

local function setup()
	local W = H.server()
	local a, da = W.join({ name = "Ana", position = NEAR })
	local b, db = W.join({ name = "Beto", position = NEAR + V.new(2, 0, 0) })
	return W, a, da, b, db
end

local function prompt(W, player)
	W.sellPoint:FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(player)
end

H.case("cada uno tiene su partida (tablas distintas, claves distintas)", function()
	local W, a, da, b, db = setup()
	H.truthy(da ~= db, "misma tabla de datos")
	H.truthy(da.backpack ~= db.backpack, "misma mochila")
	H.truthy(da.upgrades ~= db.upgrades, "mismas mejoras")
	local store = W.backend.stores.DrillversePlayerData_v2
	H.truthy(store["player_" .. a.UserId] and store["player_" .. b.UserId], "una clave por jugador")
end)

H.case("Ana vende: Beto no cobra, conserva su mochila y no recibe el aviso", function()
	local W, a, da, b, db = setup()
	W.fill(da, 10, 5)
	W.fill(db, 4, 7)
	local mark = H.mark()
	prompt(W, a)
	H.run(0.3)
	H.eq(da.coins, 50, "Ana cobra")
	H.eq(db.coins, 0, "Beto no cobra")
	H.eq(db.backpackCount, 4, "mochila de Beto")
	H.eq(#H.sent("Sold", b, mark), 0, "Beto no recibe Sold")
	H.eq(#H.sent("Sold", a, mark), 1, "Ana recibe Sold")
	H.eq(b.leaderstats.Monedas.Value, 0, "leaderstats de Beto")
end)

H.case("los dos venden en el mismo instante: cada uno cobra lo suyo una vez", function()
	local W, a, da, b, db = setup()
	W.fill(da, 10, 5)
	W.fill(db, 4, 7)
	prompt(W, a)
	prompt(W, b)
	prompt(W, a)
	prompt(W, b)
	H.run(0)
	H.eq(da.coins, 50, "Ana")
	H.eq(db.coins, 28, "Beto")
	H.eq(da.backpackCount + db.backpackCount, 0, "mochilas vacías")
end)

H.case("Ana no puede picar en la mina de Beto", function()
	local W, a, da, b, db = setup()
	local rock = W.rock(a, { owner = b.UserId })
	local mark = H.mark()
	W.remotes.Drill.OnServerEvent:Fire(a, rock, false)
	H.run(0.5)
	H.eq(da.rocksBroken, 0, "rocas de Ana")
	H.truthy(rock:HasTag("Rock"), "roca de Beto entera")
	local said = H.sent("Notify", a, mark)
	H.truthy(#said == 1 and tostring(said[1][1]):find("otro jugador"), "aviso a Ana")
end)

H.case("la misma roca de 1 PV a la vez: solo uno se la lleva", function()
	local W, a, da, b, db = setup()
	local rock = W.rock(a)
	W.moveTo(b, rock.Position + V.new(-3, 0, 0))
	W.remotes.Drill.OnServerEvent:Fire(a, rock, false)
	W.remotes.Drill.OnServerEvent:Fire(b, rock, false)
	H.run(0.5)
	H.eq(da.rocksBroken + db.rocksBroken, 1, "rocas rotas entre los dos")
	H.eq(da.backpackCount > 0 and db.backpackCount == 0, true, "el premio es de quien la rompió")
end)

H.case("una compra de Ana manda State solo a Ana", function()
	local W, a, da, b, db = setup()
	da.coins = 60
	local mark = H.mark()
	W.request(a, "Drill")
	H.run(0.3)
	H.truthy(#H.sent("State", a, mark) >= 1, "State a Ana")
	H.eq(#H.sent("State", b, mark), 0, "State a Beto")
	H.eq(db.drill, 1, "taladro de Beto")
end)

H.case("Ana sale: su partida se guarda y suelta; Beto sigue jugando igual", function()
	local W, a, da, b, db = setup()
	da.coins, db.coins = 123, 45
	W.leave(a)
	H.eq(W.DS.get(a), nil, "caché de Ana")
	H.eq(W.DS.get(b), db, "partida de Beto en memoria")
	local saved = W.backend.stores.DrillversePlayerData_v2["player_" .. a.UserId]
	H.eq(saved.coins, 123, "monedas guardadas de Ana")
	H.eq(saved.session, nil, "sesión de Ana suelta")
	W.fill(db, 3, 3)
	prompt(W, b)
	H.run(0)
	H.eq(db.coins, 54, "Beto vende después")
end)

H.finish("Dos jugadores")
