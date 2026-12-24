-- Picar: rocas «a 2 de vida» que no se dejaban picar y mochila llena (19-12).
-- Ejecutar: py tests/luau/qa_correr.py picar
--
-- Lo que se prueba sin Studio:
--   · Shared/DrillReach (lo que decide en el cliente si el taladro golpea o el personaje se acerca):
--     con el punto de golpe en el centro de la roca (el rayo no encontró la cara, como en el último
--     desgaste), el personaje pegado a la roca golpea; antes se quedaba «acercándose» para siempre.
--   · GameService real: una roca baja de vida en cada golpe hasta romperse, también por debajo
--     del 25 % (2 de 8); la vida con decimales no deja una roca «a 1»; con la mochila llena cada
--     pregunta del cliente (cada 2,5 s) recibe su aviso; el Bloque de la Suerte se puede picar.
-- Lo que NO se prueba aquí: rayos de verdad, física, animación ni sonido (eso, en Studio).
local V = H.Vector3
local START = V.new(-38, 5, 31) -- cantera de bienvenida

local function setup()
	local W = H.server()
	local player, data = W.join({ position = START })
	return W, player, data
end

local function notices(player, mark, text)
	local n = 0
	for _, args in H.sent("Notify", player, mark) do
		if tostring(args[1]):find(text, 1, true) then
			n += 1
		end
	end
	return n
end

-- Roca de prueba: bloque principal de 6 x 3 x 6 con el centro en center (el suelo a center.Y - 1,5).
local function wideRock(W, center)
	local rock = Instance.new("Part", W.workspace)
	rock.Name = "Rock"
	rock.Position = center
	rock.Size = V.new(6, 3, 6)
	return rock
end

------------------------------------------------------------------ CLIENTE (DrillReach)
H.case("pegado a una roca ancha: la cara más cercana está al alcance aunque el centro no", function()
	local W = H.server()
	local DrillReach = W.require("shared/DrillReach")
	local rock = wideRock(W, V.new(0, 1.5, 0))
	local root = V.new(-4.2, 3, 0) -- a 1,2 studs de la cara (el cuerpo no deja acercarse más)
	local reach = 3.95 -- lo que da DrillAnimator.reach() con el taladro de mano
	local centerGap = 4.2
	H.truthy(centerGap > reach, "el centro queda fuera del alcance (el caso del fallo)")
	local point, gap = DrillReach.surfacePoint(DrillReach.parts(rock), root, 0.9)
	H.truthy(point ~= nil, "hay cara")
	H.near(gap, 1.2, 1e-6, "distancia a la cara")
	H.near(point.X, -3, 1e-6, "la cara que mira al personaje")
	local action, useSurface = DrillReach.decide(centerGap, gap, reach, false)
	H.eq(action, "hit", "golpea")
	H.eq(useSurface, true, "en la cara, no en el centro")
end)

H.case("antes: con el punto en el centro se quedaba acercándose para siempre; ahora golpea", function()
	local W = H.server()
	local DrillReach = W.require("shared/DrillReach")
	-- Una roca con el bloque principal estrecho (2 de ancho) y una pieza ancha que no deja pasar:
	-- el personaje se queda a 4,6 studs de la cara del bloque principal y del centro a 5,6.
	local rock = Instance.new("Part", W.workspace)
	rock.Position, rock.Size = V.new(0, 1, 0), V.new(2, 2, 2)
	local skirt = Instance.new("Part", rock) -- falda de la roca, más ancha (con CanCollide)
	skirt.Position, skirt.Size, skirt.CanCollide = V.new(0, 0.25, 0), V.new(9, 0.5, 9), true
	local root = V.new(-5.6, 3, 0)
	local reach = 3.95
	local parts = DrillReach.parts(rock)
	H.eq(#parts, 2, "bloque principal y falda")
	-- Lo que hacía el código viejo: punto = centro (el rayo no dio con la cara a esa altura).
	local oldTouch = 5.6
	H.truthy(oldTouch > reach, "el viejo nunca golpeaba (se quedaba acercándose)")
	-- El nuevo: la cara más cercana a esa altura es la falda, a 1,1 studs.
	local _, gap = DrillReach.surfacePoint(parts, root, 0.4)
	H.near(gap, 1.1, 1e-6, "falda a 1,1")
	H.eq((DrillReach.decide(oldTouch, gap, reach, false)), "hit", "golpea la falda")
	-- A la altura del bloque estrecho (por encima de la falda) la cara está a 4,6: fuera del alcance.
	-- El personaje no avanza: a los 0,6 s golpea desde donde está.
	local _, high = DrillReach.surfacePoint({ rock }, root, 1.5)
	H.near(high, 4.6, 1e-6, "bloque estrecho a 4,6")
	local t = DrillReach.tracker()
	local hitAt = nil
	for frame = 0, 60 do
		local now = frame / 60
		local stalled = DrillReach.stalled(t, rock, high, now)
		if DrillReach.decide(oldTouch, high, reach, stalled) == "hit" then
			hitAt = now
			break
		end
	end
	H.truthy(hitAt ~= nil, "acaba golpeando")
	H.truthy(hitAt >= DrillReach.STALL_TIME and hitAt < DrillReach.STALL_TIME + 0.05, "a los 0,6 s, no antes: " .. tostring(hitAt))
end)

H.case("si se sigue acercando no golpea en el aire, y una roca lejana no se golpea nunca", function()
	local W = H.server()
	local DrillReach = W.require("shared/DrillReach")
	local rock = wideRock(W, V.new(0, 1.5, 0))
	local t = DrillReach.tracker()
	local reach = 3.95
	-- Se acerca 0,3 studs cada 0,25 s: nunca cuenta como atascado.
	local gap = 7
	for step = 0, 12 do
		local stalled = DrillReach.stalled(t, rock, gap, step * 0.25)
		H.eq(stalled, false, "paso " .. step .. ": se acerca")
		gap -= 0.3
	end
	-- Parado a 10 studs de la cara (lejos de verdad): aunque no se mueva, no golpea.
	local t2 = DrillReach.tracker()
	DrillReach.stalled(t2, rock, 10, 0)
	local stalled = DrillReach.stalled(t2, rock, 10, 5)
	H.eq(stalled, true, "atascado")
	H.eq((DrillReach.decide(12, 10, reach, stalled)), "approach", "lejos: no golpea")
	-- Otra roca: el reloj empieza de nuevo.
	local other = wideRock(W, V.new(20, 1.5, 0))
	H.eq(DrillReach.stalled(t2, other, 10, 5.1), false, "roca nueva")
end)

H.case("piezas: la flecha de la racha no cuenta y las que no chocan ni se tocan tampoco", function()
	local W = H.server()
	local DrillReach = W.require("shared/DrillReach")
	local rock = wideRock(W, V.new(0, 1.5, 0))
	local mark = Instance.new("Model", rock)
	mark.Name = "Mark"
	local arrow = Instance.new("Part", mark)
	arrow.CanCollide, arrow.CanQuery = false, true
	local ring = Instance.new("Part", rock) -- aro de rareza: ni choca ni se toca
	ring.CanCollide, ring.CanQuery = false, false
	local gem = Instance.new("Part", rock)
	gem.CanCollide, gem.CanQuery = false, true
	local parts = DrillReach.parts(rock)
	H.eq(#parts, 2, "roca y gema")
	H.eq(parts[1], rock, "la principal primero")
	H.eq(parts[2], gem, "la gema")
end)

------------------------------------------------------------------ SERVIDOR (GameService)
H.case("una roca de 8 baja en cada golpe y se rompe, también por debajo del 25 % (2 de 8)", function()
	local W, player, data = setup()
	local power = W.Formulas.power(data)
	H.truthy(power > 0, "potencia")
	local rock = W.rock(player, { hp = power * 2 + power * 0.25 }) -- 2 golpes y quedan 0,25 golpes
	rock:SetAttribute("MaxHP", rock:GetAttribute("HP"))
	local seen = {}
	for i = 1, 6 do
		if not rock:HasTag("Rock") then
			break
		end
		local before = rock:GetAttribute("HP")
		W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
		H.run(0.5)
		if rock:HasTag("Rock") then
			local after = rock:GetAttribute("HP")
			H.truthy(after < before, "golpe " .. i .. ": la vida baja (" .. before .. " -> " .. after .. ")")
			table.insert(seen, after / rock:GetAttribute("MaxHP"))
		end
	end
	H.eq(rock:HasTag("Rock"), false, "rota")
	H.eq(data.rocksBroken, 1, "cuenta la roca")
	H.truthy(seen[#seen] <= 0.25, "pasó por el último desgaste (" .. tostring(seen[#seen]) .. ")")
end)

H.case("vida con decimales: lo que queda por debajo de 0,001 no deja la roca «a 1»", function()
	local W, player, data = setup()
	local power = W.Formulas.power(data)
	local rock = W.rock(player, { hp = power + 0.0005 })
	W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
	H.run(0.5)
	H.eq(rock:HasTag("Rock"), false, "rota de un golpe")
	H.eq(data.rocksBroken, 1, "cuenta")
	-- Pero con algo de vida de verdad (0,01) sigue entera y pide otro golpe.
	local other = W.rock(player, { hp = power + 0.01 })
	W.remotes.Drill.OnServerEvent:Fire(player, other, false)
	H.run(0.5)
	H.eq(other:HasTag("Rock"), true, "sigue entera")
	H.near(other:GetAttribute("HP"), 0.01, 1e-9, "le queda 0,01")
end)

H.case("mochila llena: cada pregunta del cliente (cada 2,5 s) recibe su aviso, aunque llegue antes", function()
	local W, player, data = setup()
	W.fill(data, W.Formulas.backpackCapacity(data), 1)
	local rock = W.rock(player, { hp = 50 })
	local mark = H.mark()
	for _ = 1, 4 do
		W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
		H.run(2.3) -- la red puede adelantar la pregunta unas décimas
	end
	H.eq(notices(player, mark, "Mochila llena"), 4, "un aviso por pregunta")
	H.eq(rock:GetAttribute("HP"), 50, "la roca no se toca")
	-- Mantener pulsado más rápido (el cliente nunca lo hace) no inunda de avisos.
	local mark2 = H.mark()
	for _ = 1, 10 do
		W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
		H.run(0.4)
	end
	H.truthy(notices(player, mark2, "Mochila llena") <= 3, "como mucho uno cada 2 s")
end)

H.case("mochila llena: el Bloque de la Suerte sí se pica (el cliente ya no lo bloquea)", function()
	local W, player, data = setup()
	W.fill(data, W.Formulas.backpackCapacity(data), 1)
	local lucky = W.rock(player, { hp = 1000 })
	lucky:SetAttribute("Lucky", true)
	lucky:SetAttribute("OwnerId", player.UserId)
	local mark = H.mark()
	W.remotes.Drill.OnServerEvent:Fire(player, lucky, false)
	H.run(0.5)
	H.truthy(lucky:GetAttribute("HP") < 1000, "el golpe cuenta")
	H.eq(notices(player, mark, "Mochila llena"), 0, "sin aviso de mochila")
end)

H.finish("Picar")
