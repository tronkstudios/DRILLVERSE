-- Construye la línea de vagonetas (trazado en Config/Rails): lecho de grava a ras de
-- suelo, caballetes de madera donde va por el aire, un túnel y una estación por parada.
-- Cada estación deja una vagoneta esperando en su apartadero, con el atributo Station.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Rails = require(Shared.Config.Rails)
local Props = require(script.Parent.MapProps)
local Relief = require(script.Parent.MapRelief)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }
local WOOD, STONE, BEAM, IRON = Props.WOOD, Props.STONE, Props.BEAM, Props.IRON
local GRAVEL = RGB(140, 132, 120)
local LANES = { -Rails.LANE, Rails.LANE }
local spans, inTunnel -- tramos en túnel (se calculan más abajo, junto al túnel)

local MapRails = {}

------------------------------------------------------------------ VÍA
-- Trozos casi rectos: { s0, s1 }, más cortos en las curvas.
local function pieces()
	local list, s = {}, 0
	while s < Rails.length - 0.5 do
		local e = math.min(s + 20, Rails.length)
		local look = Rails.at(s).LookVector
		while e > s + 3 and (Rails.at(e).LookVector:Dot(look) < 0.9994 or Rails.at((s + e) / 2).LookVector:Dot(look) < 0.9996) do
			e -= 1
		end
		table.insert(list, { s, e })
		s = e
	end
	return list
end

local function between(s0, s1, x, y)
	local a, b = Rails.at(s0) * C(x, y, 0), Rails.at(s1) * C(x, y, 0)
	return CFrame.lookAt((a.Position + b.Position) / 2, b.Position), (a.Position - b.Position).Magnitude
end

local function track(model, groundAt)
	local count = 0
	local function breathe()
		count += 1
		if count % 120 == 0 then
			task.wait()
		end
	end
	for i, p in pieces() do
		local lift = i % 2 * 0.07 -- evita caras iguales en el solape de las curvas
		for _, lane in LANES do
			for _, x in { -1.6, 1.6 } do
				local cf, length = between(p[1], p[2], lane + x, 0)
				box(model, 0.36, 0.5, length + 0.1, cf * C(0, -0.3 + lift / 4, 0), IRON, SOFT)
				box(model, 0.62, 0.16, length + 0.1, cf * C(0, 0.02 + lift / 4, 0), light(IRON, 0.28), SOFT)
			end
		end
		local middle = Rails.at((p[1] + p[2]) / 2).Position
		if inTunnel((p[1] + p[2]) / 2) or middle.Y - groundAt(middle.X, middle.Z) < 3 then -- en el túnel, siempre lecho
			local cf, length = between(p[1], p[2], 0, -1.3)
			box(model, 14.6, 1, length + 0.3, cf * C(0, lift, 0), GRAVEL, { Name = "Via", CanCollide = true, CastShadow = false })
			box(model, 16.4, 1.2, length + 0.3, cf * C(0, lift - 0.7, 0), dark(GRAVEL, 0.1), { Name = "Via", CanCollide = true, CastShadow = false })
			local gap = middle.Y - groundAt(middle.X, middle.Z) - 2.6 -- terraplén hasta el suelo
			if gap > 0.2 and not inTunnel((p[1] + p[2]) / 2) then
				box(model, 16.4, gap + 0.6, length + 0.3, cf * C(0, lift - 1.3 - (gap + 0.6) / 2 + 0.1, 0), dark(GRAVEL, 0.18), { Name = "Via", CanCollide = true, CastShadow = false })
			end
		else
			for _, x in { -5.2, 5.2 } do -- largueros del caballete
				local cf, length = between(p[1], p[2], x, -1.7)
				box(model, 1.1, 1.5, length + 0.2, cf * C(0, lift, 0), BEAM, SOLID)
			end
			local cf, length = between(p[1], p[2], 0, -1.05)
			box(model, 3, 0.3, length, cf * C(0, lift, 0), WOOD[2], SOFT) -- pasarela de en medio
		end
		breathe()
	end
	local n = math.floor(Rails.length / 2.6)
	for i = 0, n do -- traviesas
		local long = 13.4 + i * 7 % 3 * 0.3
		box(model, long, 0.5, 1.2, Rails.at(i * Rails.length / n) * C(0, -0.72, 0), WOOD[i * 5 % 3 + 1], { CastShadow = false, CanCollide = true })
		breathe()
	end
	-- Caballetes: dos pies abiertos en tramos, travesaños y una riostra en cada cara.
	for s = 4, Rails.length - 4, 13 do
		local cf = Rails.at(s)
		local look = V(cf.LookVector.X, 0, cf.LookVector.Z)
		local flat = CFrame.lookAt(cf.Position, cf.Position + look)
		local drop = cf.Position.Y - 2.4 - groundAt(cf.Position.X, cf.Position.Z)
		local onPath = false -- un camino pasa por debajo justo aquí: este caballete no se pone
		for _, z in Rails.CROSSINGS or {} do
			if math.abs(cf.Position.Z - z) < 7 and Rails.lift(s) > 6 then
				onPath = true
			end
		end
		if drop > 0.8 and not inTunnel(s) and not onPath then
			box(model, 13.6, 1.1, 1.5, flat * C(0, -2.9, 0), BEAM, SOLID)
			local y, level = -3.4, 0
			local bottom = -2.4 - drop - 1
			while y > bottom do
				local h = math.min(8, y - bottom)
				local out = 5 + level * 0.55
				for _, side in { -1, 1 } do
					box(model, 1.3, h + 0.3, 1.3, flat * C(side * out, y - h / 2, 0), level % 2 == 0 and WOOD[1] or WOOD[3], SOLID)
				end
				if h > 4 then
					box(model, out * 2 + 2.4, 0.8, 0.7, flat * C(0, y - h + 0.6, 0), BEAM)
					local tilt = math.atan2(h - 1.4, out * 2 - 1)
					box(model, math.sqrt((h - 1.4) ^ 2 + (out * 2 - 1) ^ 2), 0.6, 0.4, flat * C(0, y - h / 2, level % 2 == 0 and 0.8 or -0.8) * A(0, 0, level % 2 == 0 and tilt or -tilt), WOOD[2], SOFT)
				end
				y -= h
				level += 1
			end
			if drop < 14 then
				for _, side in { -1, 1 } do
					box(model, 2.6, 1.4, 2.6, flat * C(side * (5 + (level - 1) * 0.55), bottom + 1.2, 0), STONE[2], SOLID)
				end
			end
		end
		breathe()
	end
end

-- Topes al principio y al final de la línea.
local function buffers(model)
	for _, e in { { 0, 1 }, { Rails.length, -1 } } do
		for _, lane in LANES do
			local at = Rails.at(e[1]) * C(lane, 0, -e[2] * 1.4)
			for _, x in { -1.6, 1.6 } do
				box(model, 0.9, 3, 0.9, at * C(x, 0.6, 0), BEAM, SOLID)
				box(model, 0.6, 1.1, 2, at * C(x, 0.4, e[2] * 1.2), IRON, SOLID)
			end
			box(model, 5, 1, 1, at * C(0, 1.7, 0), WOOD[1], SOLID)
			box(model, 1.2, 1.2, 1.4, at * C(0, 1.7, 0), RGB(168, 78, 66), SOFT)
		end
	end
end

-- Tramos en túnel, en distancia a lo largo de la vía: { s de entrada, s de salida }.
spans = {}
for _, t in Rails.TUNNELS do
	local first, last
	for s = 0, Rails.length do
		local z = Rails.at(s).Position.Z
		if z <= t[1] and z >= t[2] then
			first = first or s
			last = s
		end
	end
	if first then
		table.insert(spans, { first, last })
	end
end

function inTunnel(s)
	for _, span in spans do
		if s >= span[1] - 2 and s <= span[2] + 2 then
			return true
		end
	end
	return false
end

-- Túnel dentro del monte: anillos de roca cada 10 studs (siguen la pendiente) y, en cada
-- extremo, boca de mina con marco de vigas, peñas alrededor, farol y cartel.
local function tunnel(model)
	for n, span in spans do
		local count = math.ceil((span[2] - span[1]) / 10)
		for k = 0, count - 1 do
			local at = Rails.at(span[1] + 5 + k * 10)
			for _, s in { -1, 1 } do
				box(model, 3, 12.6, 10.4, at * C(s * 9.4, 4.4, 0), dark(Relief.ROCK, 0.14), SOLID)
				box(model, 1.2, 3 + k % 3, 4, at * C(s * 7.6, 1.4, 1), dark(Relief.ROCK, 0.24), SOLID)
			end
			box(model, 21, 2.2, 10.4, at * C(0, 11.8, 0), dark(Relief.ROCK, 0.08), SOLID)
			if k % 3 == 1 then -- entibado: dos postes y una viga
				for _, s in { -1, 1 } do
					box(model, 1.2, 9.6, 1.2, at * C(s * 7.2, 4.8, 0), BEAM, SOLID)
				end
				box(model, 15.6, 1.2, 1.4, at * C(0, 10.2, 0), BEAM, SOLID)
				Props.lantern(model, at * C(0, 8.2, 0.9), 0.7)
			end
		end
		for i, s in { span[1], span[2] } do
			local face = i == 1 and 1 or -1 -- la boca mira hacia fuera del túnel
			local at = Rails.at(s) * C(0, 0, face * 0.8)
			for _, x in { -1, 1 } do
				box(model, 1.8, 11, 1.8, at * C(x * 7.6, 5.5, 0), BEAM, SOLID)
				box(model, 2.6, 0.9, 2.6, at * C(x * 7.6, 0.45, 0), STONE[2], SOLID)
				box(model, 6, 15, 5, at * C(x * 12.6, 6.5, face * 1.5), dark(Relief.ROCK, 0.06), SOLID) -- peñas
				box(model, 4.4, 8, 4.2, at * C(x * 15.4, 3, face * 3), Relief.ROCK, SOLID)
				for k = 0, 2 do -- tornapuntas del marco
					box(model, 0.9, 0.9, 1.2, at * C(x * (6.4 - k * 0.8), 8.4 + k * 0.8, 0), light(BEAM, 0.08))
				end
			end
			box(model, 19.4, 1.8, 2, at * C(0, 11.9, 0), BEAM, SOLID)
			box(model, 30, 5, 5, at * C(0, 15.3, face * 1.5), dark(Relief.ROCK, 0.1), SOLID)
			Props.lantern(model, at * C(0, 9.4, face * 1.2), 0.8)
			Props.hangingSign(model, at * C(0, 13.6, face * 1.6) * A(0, face > 0 and math.pi or 0, 0), 9, 1.8, n == 1 and "TÚNEL DEL COLLADO" or "TÚNEL DE TITANES")
		end
	end
end

-- Pasos a nivel: tablones a la altura del raíl para cruzar andando o en carretilla, y una
-- cruz de San Andrés (blanca y roja) a cada lado del camino.
local function crossings(model, groundAt)
	for _, z in Rails.CROSSINGS or {} do
		local best, bestS = math.huge, nil
		for s = 0, Rails.length, 1 do
			local d = math.abs(Rails.at(s).Position.Z - z)
			if d < best then
				best, bestS = d, s
			end
		end
		if Rails.lift(bestS) > 6 then
			continue -- la vía va por el viaducto: el camino pasa por debajo, sin tablones ni señal
		end
		local at = Rails.at(bestS)
		local look = V(at.LookVector.X, 0, at.LookVector.Z)
		at = CFrame.lookAt(at.Position, at.Position + look)
		for i = 0, 5 do -- tablones de lado a lado, entre y junto a los raíles
			box(model, 15.6, 0.32, 1.12, at * C(0, -0.14, -3.1 + i * 1.24), WOOD[i % 3 + 1], { Name = "PasoANivel", CanCollide = true, CastShadow = false })
		end
		for _, side in { -1, 1 } do
			local post = at * C(side * 9.6, 0, side * 4.6)
			local foot = math.max(groundAt(post.X, post.Z) - at.Y, -6) -- el poste llega al suelo
			box(model, 0.45, 4.9 - foot, 0.45, post * C(0, (4.9 + foot) / 2, 0), RGB(64, 58, 52), SOLID)
			for _, tilt in { -1, 1 } do
				local arm = post * C(0, 4.3, 0.3) * A(0, math.rad(90), tilt * math.rad(38))
				box(model, 3.4, 0.5, 0.14, arm, RGB(232, 226, 210))
				for _, e in { -1.3, 1.3 } do
					box(model, 0.6, 0.52, 0.16, arm * C(e, 0, 0), RGB(176, 58, 48))
				end
			end
		end
	end
end

------------------------------------------------------------------ ESTACIONES
-- Andén de tablas con marquesina, cartel, banco, farol, panel de destinos y apartadero.
local function station(parent, def, groundAt)
	local m = Instance.new("Model")
	m.Name = "Estacion" .. def.id
	local at = Rails.at(def.s)
	local look = V(at.LookVector.X, 0, at.LookVector.Z)
	at = CFrame.lookAt(at.Position, at.Position + look)
	local ground = groundAt((at * C(16, 0, 0)).X, (at * C(16, 0, 0)).Z) - at.Y
	ground = math.max(ground, -14)

	-- Apartadero: lecho, traviesas, raíles y topes.
	box(m, 5.6, 1.2, 25, at * C(Rails.SIDING, -1.55, 0), GRAVEL, { Name = "Via", CanCollide = true, CastShadow = false })
	if ground < -3 then
		box(m, 5, 1.2, 24, at * C(Rails.SIDING, -2.7, 0), BEAM, SOLID)
	end
	for i = 0, 9 do
		box(m, 5, 0.5, 1.2, at * C(Rails.SIDING, -0.75, -11 + i * 2.44), WOOD[i % 3 + 1], { CastShadow = false, CanCollide = true })
	end
	for _, x in { -1.6, 1.6 } do
		box(m, 0.36, 0.5, 24, at * C(Rails.SIDING + x, -0.28, 0), IRON, SOFT)
		box(m, 0.62, 0.16, 24, at * C(Rails.SIDING + x, 0.04, 0), light(IRON, 0.28), SOFT)
	end

	-- Andén: -Z local mira a la vía; X corre a lo largo.
	local deck = at * C(Rails.SIDING + 7.4, 1.2, 0) * A(0, math.rad(90), 0)
	local W, D = 26, 8.4
	for i = 0, 5 do
		box(m, W - i % 2 * 0.3, 0.5, 1.3, deck * C(0, -0.25, -D / 2 + 0.7 + i * 1.4), WOOD[i * 2 % 3 + 1], SOLID)
	end
	box(m, W + 0.4, 0.9, 0.6, deck * C(0, -0.5, -D / 2 - 0.1), BEAM, SOLID)
	box(m, W, 0.3, 0.5, deck * C(0, 0.06, -D / 2 + 0.2), RGB(206, 178, 98), SOFT) -- línea de aviso
	box(m, W + 0.4, 0.9, 0.6, deck * C(0, -0.5, D / 2 + 0.1), BEAM, SOLID)
	local foot = ground - 1.2 -- del andén al suelo
	for i = 0, 4 do
		for _, z in { -D / 2 + 0.7, D / 2 - 0.7 } do
			local h = -foot + 0.4
			box(m, 1.1, h, 1.1, deck * C(-W / 2 + 1 + i * (W - 2) / 4, -0.5 - h / 2, z), BEAM, SOLID)
		end
	end
	if foot > -9 then -- escalones en los dos extremos y por detrás
		local n = math.max(1, math.ceil(-foot / 0.9) - 1)
		for i = 1, n do
			local y = foot + (n - i + 1) * (-foot / (n + 1))
			for _, s in { -1, 1 } do
				box(m, 1.6, 0.5, 5, deck * C(s * (W / 2 + i * 1.5 - 0.5), y - 0.25, 0.6), WOOD[i % 3 + 1], SOLID)
				box(m, 1.4, y - foot, 4, deck * C(s * (W / 2 + i * 1.5 - 0.5), (y + foot) / 2 - 0.4, 0.6), dark(WOOD[2], 0.3), SOLID)
			end
			box(m, 8, 0.5, 1.6, deck * C(0, y - 0.25, D / 2 + i * 1.5 - 0.4), WOOD[i % 3 + 1], SOLID)
			box(m, 7, y - foot, 1.4, deck * C(0, (y + foot) / 2 - 0.4, D / 2 + i * 1.5 - 0.4), dark(WOOD[2], 0.3), SOLID)
		end
	end

	-- Marquesina con el nombre colgado, banco, cajas, farol y palanca de señales.
	for _, x in { -8, 8 } do
		Props.post(m, deck * C(x, 0, 2.8), 9, 1)
		Props.post(m, deck * C(x, 0, -1.6), 9, 1)
		box(m, 0.8, 0.8, 4.6, deck * C(x, 8, 0.6), BEAM)
	end
	Props.roof(m, deck * C(0, 0, 0.6), 17.4, 5, 9.2, { RGB(122, 84, 62), RGB(110, 76, 57), RGB(134, 94, 70) }, 1.3)
	Props.hangingSign(m, deck * C(0, 7.2, -2.2), 13, 2.2, def.name)
	Props.bench(m, deck * C(-4, 0, 2))
	Props.crate(m, deck * C(5.4, 0, 2.4), 2.4, RGB(206, 168, 74))
	Props.sack(m, deck * C(2.8, 0, 2.6))
	Props.lamp(m, deck * C(11.4, 0, 2.6) * A(0, 0, 0))
	local lever = deck * C(-11, 0, -2)
	box(m, 1.6, 0.6, 1.6, lever * C(0, 0.3, 0), IRON, SOLID)
	box(m, 0.35, 3.4, 0.35, lever * C(0.5, 2, 0) * A(0, 0, math.rad(-18)), IRON)
	box(m, 0.7, 0.7, 0.7, lever * C(1.1, 3.6, 0), RGB(168, 78, 66))

	local cart = MapRails.cart(m, at * C(Rails.SIDING, 0, -4))
	cart.Name = "Vagoneta"
	local base = cart.PrimaryPart
	base:SetAttribute("Station", def.id)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Viajar"
	prompt.ObjectText = "Vagoneta"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	m.Parent = parent
end

-- Vagoneta de viaje. cf: punto entre los raíles, mirando adelante (-Z). Las ruedas se
-- llaman "Rueda" y las hace girar RailsController. La usan las estaciones y el viaje.
function MapRails.cart(parent, cf)
	local m = Instance.new("Model")
	m.Name = "VagonetaDeViaje"
	local paint = RGB(150, 82, 62)
	local base = box(m, 4, 0.7, 7, cf * C(0, 1.5, 0), BEAM, { Name = "Base" })
	m.PrimaryPart = base
	for _, z in { -2.3, 2.3 } do
		box(m, 4, 0.4, 0.4, cf * C(0, 0.8, z), IRON)
		for _, x in { -1.6, 1.6 } do
			box(m, 0.5, 1.5, 0.9, cf * C(x, 0.8, z), IRON, { Name = "Rueda" })
			box(m, 0.54, 0.9, 1.5, cf * C(x, 0.8, z), IRON, { Name = "Rueda" })
		end
	end
	for _, s in { -1, 1 } do -- costados: chapa pintada, remaches y borde
		box(m, 0.5, 2.2, 7, cf * C(s * 2.1, 2.9, 0), paint)
		box(m, 0.56, 0.5, 6.4, cf * C(s * 2.12, 2.6, 0), light(paint, 0.12))
		box(m, 0.8, 0.35, 7.4, cf * C(s * 2.1, 4.1, 0), RGB(206, 178, 98))
		for _, z in { -3, 0, 3 } do
			box(m, 0.7, 2.4, 0.5, cf * C(s * 2.16, 2.9, z), dark(paint, 0.25))
		end
		box(m, 1.4, 0.8, 0.8, cf * C(s * 1.1, 1.5, -3.9), IRON)
		box(m, 1.4, 0.8, 0.8, cf * C(s * 1.1, 1.5, 3.9), IRON)
	end
	box(m, 4, 2.2, 0.5, cf * C(0, 2.9, -3.3), dark(paint, 0.08))
	box(m, 4.6, 0.35, 0.8, cf * C(0, 4.1, -3.4), RGB(206, 178, 98))
	box(m, 4, 3.4, 0.5, cf * C(0, 3.4, 3.3), dark(paint, 0.08))
	box(m, 4.4, 0.4, 0.8, cf * C(0, 5.2, 3.3), RGB(206, 178, 98))
	box(m, 3.4, 0.5, 2, cf * C(0, 2.5, 1.6), WOOD[1]) -- asiento con respaldo
	box(m, 3.4, 1.8, 0.4, cf * C(0, 3.7, 2.8), WOOD[3])
	box(m, 3.6, 0.3, 6.2, cf * C(0, 1.95, 0), WOOD[2])
	box(m, 1.5, 1.5, 0.7, cf * C(0, 3, -3.8), IRON) -- farol delantero
	local lamp = box(m, 1, 1, 0.3, cf * C(0, 3, -4.2), Props.GLOW, SOFT)
	local glow = Instance.new("SpotLight")
	glow.Face, glow.Range, glow.Angle, glow.Brightness, glow.Color = Enum.NormalId.Front, 40, 70, 1.4, Props.GLOW
	glow.Parent = lamp
	m.Parent = parent
	return m
end

-- groundAt(x, z) = altura del suelo en cualquier punto del mundo.
function MapRails.build(groundAt)
	-- La vía que se construye ahora va por el viaducto: se apunta en el place para que el
	-- servidor y los clientes muevan las vagonetas a esa misma altura (ver Config/Rails).
	workspace:SetAttribute("ViaductoVias", true)
	Rails.elevated = true
	local model = Instance.new("Model")
	model.Name = "Vagonetas"
	model.Parent = workspace.Map
	track(model, groundAt)
	buffers(model)
	tunnel(model)
	crossings(model, groundAt)
	for _, def in ipairs(Rails.stations) do -- solo la lista: Rails.stations también se indexa por id
		station(model, def, groundAt)
		task.wait()
	end
	-- Hueco invisible sobre la vía: Props.plant no pone árboles donde ya hay algo, así que este
	-- pasillo deja la vía libre de copas. MapBuilder lo quita en cuanto acaba de plantar.
	local gap = Instance.new("Model")
	gap.Name = "HuecoVia"
	for s = 0, Rails.length, 14 do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanTouch, part.Transparency = true, false, false, 1
		part.Size = V(24, 26, 16)
		part.CFrame = Rails.at(s) * C(0, 11, 0)
		part.Parent = gap
	end
	gap.Parent = workspace
	return model
end

-- Rehace SOLO la vía en el mapa guardado (modo edición), sin hornear el mapa entero: quita el
-- modelo Vagonetas y lo construye otra vez con el trazado actual, apoyado en el mismo relieve
-- que usa MapBuilder. El túnel no hay que vaciarlo otra vez (ahí la vía no cambia de altura).
-- Devuelve el modelo nuevo y el antiguo (ya fuera del mapa) por si se quiere guardar de respaldo.
function MapRails.rebuild()
	local map = workspace:FindFirstChild("Map")
	assert(map, "no hay workspace.Map: abre el place con el mapa guardado")
	local old = map:FindFirstChild("Vagonetas")
	if old then
		old.Parent = nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local relief = {}
	for _, name in { "Superficie", "ValleDeLasMinas", "Subsuelo", "Alturas", "ParcelaMechas", "Entorno" } do
		table.insert(relief, map:FindFirstChild(name))
	end
	params.FilterDescendantsInstances = relief
	local model = MapRails.build(function(x, z)
		local hit = workspace:Raycast(V(x, 400, z), V(0, -600, 0), params)
		return hit and hit.Position.Y or -8
	end)
	local gap = workspace:FindFirstChild("HuecoVia") -- solo sirve mientras se plantan árboles
	if gap then
		gap:Destroy()
	end
	return model, old
end

-- Vacía el monte por dentro de los túneles: las montañas (MapBorder) se construyen después de la
-- vía, así que MapBuilder llama a esto al final. Cada pieza de Montanas que invade el tubo se
-- recorta con una caja (SubtractAsync); si queda entera dentro, se quita.
function MapRails.carve()
	local mountains = workspace.Map:FindFirstChild("Montanas")
	if not mountains then
		return 0
	end
	local count = 0
	for _, span in spans do
		local a, b = Rails.at(span[1] - 6).Position, Rails.at(span[2] + 6).Position
		local length = (b - a).Magnitude
		local hole = Instance.new("Part")
		hole.Anchored = true
		hole.Size = V(18.6, 11.4, length)
		hole.CFrame = CFrame.lookAt((a + b) / 2, b) * C(0, 5.2, 0)
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Include
		overlap.FilterDescendantsInstances = { mountains }
		for _, part in workspace:GetPartBoundsInBox(hole.CFrame, hole.Size, overlap) do
			if part:IsA("Part") or part:IsA("UnionOperation") then -- el monte ya trae uniones
				local ok, cut = pcall(function()
					return part:SubtractAsync({ hole }, Enum.CollisionFidelity.PreciseConvexDecomposition)
				end)
				if ok and cut then
					cut.Name, cut.Anchored, cut.UsePartColor = part.Name, true, true
					cut.Color, cut.Material, cut.CanCollide, cut.CastShadow = part.Color, part.Material, part.CanCollide, part.CastShadow
					cut.Transparency = part.Transparency
					cut.Parent = part.Parent
					part:Destroy()
					count += 1
				elseif not ok then
					part:Destroy() -- no se puede recortar (pieza dentro del tubo): fuera
					count += 1
				end
			end
			task.wait()
		end
		hole:Destroy()
	end
	return count
end

return MapRails
