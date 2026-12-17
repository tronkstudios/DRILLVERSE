-- Línea de vagonetas: trazado, estaciones y velocidad. Servidor y cliente calculan la
-- misma posición a partir de la distancia recorrida, así que el viaje no usa física.
--   Rails.at(s) -> CFrame de la vía a s studs del principio (mira hacia el final)
--   Rails.near(x, z) -> distancia a la vía y su altura (nil si queda lejos)
--   Rails.ride(desde, hasta) -> { s0, s1, time }; Rails.pose(viaje, t) -> CFrame, velocidad
local V, C = Vector3.new, CFrame.new

local Rails = {}
Rails.SPEED = 92     -- studs por segundo: casi seis veces más que andando
Rails.ACCEL = 38
Rails.LANE = 3.5     -- cada sentido va por su vía, a la derecha del eje
Rails.SIDING = 9.6   -- apartadero de cada estación, entre la vía y el andén
Rails.SWITCH = 30    -- studs que tarda en pasar de la vía al apartadero

-- Puntos del trazado { x, altura, z, radio de la curva }. La altura es la del raíl. Sacados del
-- mapa v18 cada 10 studs: la vía va por el oeste de la plaza y baja por x = -44, entre el camino
-- central y los campos, a ras de suelo (el raíl 1 stud por encima, con balasto debajo) para que
-- se pueda cruzar andando. Solo va en caballetes en la bajada al Subsuelo y en la subida al
-- túnel que atraviesa el monte entre Subsuelo y Alturas. Acaba en Alturas, por x = -76, al pie
-- del monte: a la tierra de titanes se sigue andando por el paso, porque al otro lado están la
-- PuertaColosal y el MercadoDeMechas (de mechas).
local POINTS = {
	{ -18, 1.0, 152 }, { -24, 2.0, 152 }, { -34, 2.0, 152 }, { -44, 3.0, 152 }, { -58, 3.0, 152 },
	{ -64, 3.0, 152 }, { -100, 3.0, 152, 30 }, { -100, 9.0, 120 }, { -100, 10.0, 110 }, { -100, 10.0, 100 },
	{ -100, 7.0, 90 }, { -100, 7.0, 80 }, { -100, 7.0, 70 }, { -100, 4.0, 60 }, { -100, 3.0, 50 },
	{ -100, 3.0, 40 }, { -100, 3.0, 30 }, { -100, 3.0, 20 }, { -100, 3.0, 10 }, { -100, 3.0, 0 },
	{ -100, 3.0, -10 }, { -100, 3.0, -20 }, { -100, 3.0, -30 }, { -100, 5.0, -70, 30 }, { -81.7, 8.0, -96.2 },
	{ -76, 7.9, -104.4 }, { -70, 11.0, -113 }, { -66.6, 11.0, -117.9 }, { -44, 6.0, -150, 30 }, { -44, 5.0, -182 },
	{ -44, 5.0, -192 }, { -44, 5.0, -202 }, { -44, 6.0, -212 }, { -44, 6.0, -222 }, { -44, 6.0, -232 },
	{ -44, 6.0, -242 }, { -44, 6.0, -252 }, { -44, 6.0, -262 }, { -44, 6.0, -272 }, { -44, 5.0, -282 },
	{ -44, 7.0, -292 }, { -44, 7.0, -302 }, { -44, 7.0, -312 }, { -44, 7.0, -322 }, { -44, 7.0, -332 },
	{ -44, 7.0, -342 }, { -44, 7.0, -352 }, { -44, 7.0, -362 }, { -44, 8.0, -372 }, { -44, 11.0, -382 },
	{ -44, 14.0, -392 }, { -44, 14.0, -402 }, { -44, 14.0, -412 }, { -44, 14.0, -422 }, { -44, 14.0, -432 },
	{ -44, 13.0, -442 }, { -44, 13.0, -452 }, { -44, 12.0, -462 }, { -44, 12.0, -472 }, { -44, 11.0, -482 },
	{ -44, 8.0, -492 }, { -44, 11.0, -502 }, { -44, 10.0, -512 }, { -44, 10.0, -522 }, { -44, 11.0, -532 },
	{ -44, 14.0, -542 }, { -44, 14.0, -552 }, { -44, 11.0, -562 }, { -44, 8.0, -572 }, { -44, 5.0, -582 },
	{ -44, 2.0, -592 }, { -44, 2.0, -602 }, { -44, 2.0, -612 }, { -44, 2.0, -622 }, { -44, 4.0, -632 },
	{ -44, 7.0, -642 }, { -44, 10.0, -652 }, { -44, 10.0, -662 }, { -44, 10.0, -672 }, { -44, 12.0, -682 },
	{ -44, 15.0, -692 }, { -44, 18.0, -702 }, { -44, 18.0, -712 }, { -44, 16.0, -722 }, { -44, 13.9, -732 },
	{ -44, 11.9, -742 }, { -44, 9.9, -752 }, { -44, 7.8, -762 }, { -44, 5.8, -772 }, { -44, 3.7, -782 },
	{ -44, 1.7, -792 }, { -44, -0.3, -802 }, { -44, -2.4, -812 }, { -44, -4.4, -822 }, { -44, -6.4, -832 },
	{ -44, -8.5, -842 }, { -44, -10.5, -852 }, { -44, -12.5, -862 }, { -44, -14.6, -872 }, { -44, -16.6, -882 },
	{ -44, -18.6, -892 }, { -44, -20.7, -902 }, { -44, -22.7, -912 }, { -44, -24.8, -922 }, { -44, -26.8, -932 },
	{ -44, -28.8, -942 }, { -44, -30.9, -952 }, { -44, -32.9, -962 }, { -44, -34.9, -972 }, { -44, -37.0, -982 },
	{ -44, -39.0, -992 }, { -44, -39.0, -1002 }, { -44, -39.0, -1012 }, { -44, -39.0, -1022 }, { -44, -38.5, -1032 },
	{ -44, -39.0, -1042 }, { -44, -39.0, -1052 }, { -44, -39.0, -1062 }, { -44, -39.0, -1072 }, { -44, -39.0, -1082 },
	{ -44, -39.0, -1092 }, { -44, -39.0, -1102 }, { -44, -39.0, -1112 }, { -44, -39.0, -1122 }, { -44, -39.0, -1132 },
	{ -44, -39.0, -1142 }, { -44, -39.0, -1152 }, { -44, -39.0, -1162 }, { -44, -39.0, -1172 }, { -44, -39.0, -1182 },
	{ -44, -39.0, -1192 }, { -44, -39.0, -1202 }, { -44, -39.0, -1212 }, { -44, -39.0, -1222 }, { -44, -39.0, -1232 },
	{ -44, -39.0, -1242 }, { -44, -39.0, -1252 }, { -44, -39.0, -1262 }, { -44, -38.5, -1272 }, { -44, -37.5, -1282 },
	{ -44, -29.1, -1316 }, { -44, -20.6, -1350 }, { -44, -12.2, -1384 }, { -44, -3.8, -1418 }, { -44, 4.6, -1452 },
	{ -44, 13.0, -1486 }, { -44, 21.5, -1520 }, { -44, 29.9, -1554 }, { -44, 38.3, -1588 }, { -44, 40.8, -1598 }, { -44, 41.0, -1622 },
	{ -44, 41.0, -1632 }, { -44, 41.0, -1642 }, { -44, 41.1, -1652 }, { -44, 41.1, -1662 }, { -44, 41.0, -1672 },
	{ -44, 41.0, -1682 }, { -44, 41.5, -1692 }, { -44, 41.1, -1702 }, { -44, 41.0, -1712 }, { -44, 41.0, -1722 },
	{ -44, 41.1, -1732 }, { -44, 41.1, -1742 }, { -44, 41.0, -1752 }, { -44, 41.0, -1762 }, { -44, 41.1, -1772 },
	{ -44, 41.1, -1782 }, { -44, 41.0, -1792 }, { -44, 41.0, -1802 }, { -44, 41.1, -1812 }, { -44, 41.1, -1822 },
	{ -44, 41.0, -1832 }, { -44, 41.0, -1842 }, { -44, 41.1, -1852 }, { -44, 41.1, -1862 }, { -44, 41.0, -1872 },
	{ -44, 41.0, -1914, 20 }, { -76, 41.0, -1958, 20 }, { -76, 41.1, -1990 }, { -76, 41.0, -2000 }, { -76, 41.1, -2010 },
	{ -76, 41.1, -2026 },
}

-- Tramos en túnel (z de entrada y de salida, por x = -44): boca de mina en cada extremo.
Rails.TUNNELS = { { -1500, -1606 } }

-- VIADUCTO. Antes la vía iba a ras de suelo de punta a punta y los caminos a los campos del oeste
-- y a los puestos de venta la cruzaban por seis pasos a nivel: las vagonetas pasaban a 92 studs
-- por segundo a través de quien cruzaba, y el balasto (un escalón de 1 stud con traviesas) frenaba
-- a quien iba andando o empujando la carretilla. Ahora, de la Plaza en adelante, la vía sube
-- `height` studs sobre su perfil de siempre y va en caballetes: se pasa andando POR DEBAJO, por
-- cualquier sitio, y arriba no hay peatones. Solo baja al suelo donde tiene que tocarlo:
--   * en cada estación (`flat` studs a cada lado del andén, llanos, para subir y bajar),
--   * en la boca del túnel y al final de la línea.
-- Entre el llano y la altura completa hay una rampa de `ramp` studs. El tramo Minas-Plaza (dentro
-- del pueblo, sin caminos que lo crucen) se queda como estaba.
-- Altura libre bajo las vigas: height - 2,5 = 8,5 studs (un personaje mide unos 5,5).
Rails.VIADUCT = { height = 11, flat = 24, ramp = 56, tunnelFlat = 12, from = "Plaza" }

-- Pasos de peatones (z por donde cruzan los caminos a los campos del oeste y al puesto de venta).
-- Donde la vía va alta, MapRails deja ese hueco sin caballete y el camino pasa por debajo. Donde
-- sigue a ras de suelo (dentro del llano de una estación) pone tablones y la señal de cruce.
Rails.CROSSINGS = { -308, -612, -1029, -1270, -1690, -1930 }

-- Estaciones en orden. x, z = centro del andén en la vía; zone = zona que hay que tener abierta.
Rails.stations = {
	{ id = "Minas", name = "Minas privadas", x = -46, z = 152, zone = 1 },
	{ id = "Plaza", name = "Plaza", x = -100, z = 62, zone = 1 },
	-- flat = 34: el camino de z = -308 cruza dentro del llano de esta estación (a 30 studs del andén).
	{ id = "Superficie", name = "Superficie", x = -44, z = -338, zone = 1, flat = 34 },
	{ id = "Subsuelo", name = "Subsuelo", x = -44, z = -1110, zone = 5 },
	{ id = "Alturas", name = "Alturas", x = -44, z = -1770, zone = 9 },
	-- flat = 14: así la vía ya va a toda su altura sobre el camino de z = -1930 (a 71 studs).
	{ id = "Mechas", name = "Paso de titanes", x = -76, z = -1995, zone = 12, flat = 14 },
}

------------------------------------------------------------------ TRAZADO
local samples = {} -- un punto por stud (perfil a ras de suelo)
local lifts          -- cuánto sube el viaducto en cada punto (se rellena más abajo)
local cells = {}   -- [casilla de 8 studs] = { índices de samples }

local function emit(p, carry)
	local last = samples[#samples]
	if not last then
		samples[1] = p
		return 0
	end
	local gap = (p - last).Magnitude
	while gap >= 1 do
		last += (p - last).Unit
		table.insert(samples, last)
		gap = (p - last).Magnitude
	end
	return carry
end

do
	local function at(i)
		return V(POINTS[i][1], POINTS[i][2], POINTS[i][3])
	end
	emit(at(1))
	for i = 2, #POINTS - 1 do
		local a, p, b = at(i - 1), at(i), at(i + 1)
		local r = math.min(POINTS[i][4] or 0, (p - a).Magnitude * 0.48, (b - p).Magnitude * 0.48)
		local from, to = p + (a - p).Unit * r, p + (b - p).Unit * r
		for k = 0, 24 do -- esquina redondeada
			local t = k / 24
			emit(from:Lerp(p, t):Lerp(p:Lerp(to, t), t))
		end
	end
	emit(at(#POINTS))
	for i = 1, #samples, 2 do
		local s = samples[i]
		local key = math.floor(s.X / 8) * 100000 + math.floor(s.Z / 8)
		cells[key] = cells[key] or {}
		table.insert(cells[key], i)
	end
end
Rails.length = #samples - 1

local function point(s)
	s = math.clamp(s, 0, Rails.length)
	local i = math.floor(s)
	local a = samples[i + 1]
	local b = samples[i + 2]
	local p = b and a:Lerp(b, s - i) or a
	if Rails.elevated and lifts then
		local la, lb = lifts[i + 1], lifts[i + 2]
		p += V(0, lb and la + (lb - la) * (s - i) or la, 0)
	end
	return p
end

function Rails.at(s)
	s = math.clamp(s, 0, Rails.length)
	local back, ahead = point(math.max(s - 2, 0)), point(math.min(s + 2, Rails.length))
	return CFrame.lookAt(Vector3.zero, ahead - back) + point(s)
end

function Rails.near(x, z)
	local best, height = math.huge, nil
	local cx, cz = math.floor(x / 8), math.floor(z / 8)
	for dx = -3, 3 do
		for dz = -3, 3 do
			for _, i in cells[(cx + dx) * 100000 + cz + dz] or {} do
				local s = samples[i]
				local d = math.sqrt((s.X - x) ^ 2 + (s.Z - z) ^ 2)
				if d < best then
					best, height = d, s.Y + (Rails.elevated and lifts and lifts[i] or 0)
				end
			end
		end
	end
	return best, height
end

for i, station in ipairs(Rails.stations) do
	station.index = i
	local best = math.huge
	for k, s in samples do
		local d = (s.X - station.x) ^ 2 + (s.Z - station.z) ^ 2
		if d < best then
			best, station.s = d, k - 1
		end
	end
	Rails.stations[station.id] = station
end

------------------------------------------------------------------ VIADUCTO
-- Cuánto sube la vía sobre su perfil a ras de suelo, a s studs del principio (0 = no sube).
lifts = table.create(#samples, 0)
do
	local via = Rails.VIADUCT
	local first = Rails.stations[via.from]
	-- Sitios donde la vía toca el suelo: { desde s, hasta s, studs llanos a cada lado }.
	local anchors = { { 0, first.s, via.flat } }
	for _, station in ipairs(Rails.stations) do
		if station.index >= first.index then
			table.insert(anchors, { station.s, station.s, station.flat or via.flat })
		end
	end
	for _, tunnel in Rails.TUNNELS do
		local from, to
		for k, p in samples do
			if p.Z <= tunnel[1] and p.Z >= tunnel[2] then
				from = from or k - 1
				to = k - 1
			end
		end
		if from then
			table.insert(anchors, { from, to, via.tunnelFlat })
		end
	end
	table.insert(anchors, { #samples - 1, #samples - 1, via.flat })
	for k = 1, #samples do
		local s, t = k - 1, 1
		for _, anchor in anchors do
			local d = math.max(anchor[1] - s, s - anchor[2], 0)
			t = math.min(t, math.clamp((d - anchor[3]) / via.ramp, 0, 1))
		end
		lifts[k] = via.height * t * t * (3 - 2 * t)
	end
end

-- El mapa está horneado en el place: las piezas de la vía son las que se construyeron la última
-- vez. Por eso el viaducto solo cuenta si la vía guardada ya se hizo con él: MapRails.build lo
-- apunta en workspace (atributo «ViaductoVias», que se guarda con el place y llega al cliente
-- con el propio Workspace). Sin ese atributo todo sigue a ras de suelo, como la vía antigua, y
-- las vagonetas nunca vuelan por encima de unos raíles que no se han movido.
Rails.elevated = workspace:GetAttribute("ViaductoVias") == true

function Rails.lift(s)
	if not Rails.elevated then
		return 0
	end
	return lifts[math.clamp(math.floor(s + 0.5), 0, Rails.length) + 1]
end

------------------------------------------------------------------ VIAJE
function Rails.ride(from, to)
	local s0, s1 = Rails.stations[from].s, Rails.stations[to].s
	local distance = math.abs(s1 - s0)
	local top = math.min(Rails.SPEED, math.sqrt(distance * Rails.ACCEL))
	local ramp = top / Rails.ACCEL
	return { s0 = s0, s1 = s1, top = top, ramp = ramp, distance = distance, time = 2 * ramp + (distance - top * ramp) / top }
end

-- Posición de la vagoneta a los t segundos: el suelo entre sus ruedas, mirando adelante.
function Rails.pose(ride, t)
	t = math.clamp(t, 0, ride.time)
	local done, speed
	local left = ride.time - t
	if t < ride.ramp then
		done, speed = Rails.ACCEL * t * t / 2, Rails.ACCEL * t
	elseif left < ride.ramp then
		done, speed = ride.distance - Rails.ACCEL * left * left / 2, Rails.ACCEL * left
	else
		done, speed = ride.top * (ride.ramp / 2 + t - ride.ramp), ride.top
	end
	local forward = ride.s1 > ride.s0
	local cf = Rails.at(ride.s0 + (forward and done or -done))
	-- Del apartadero a su vía al salir, y al revés al llegar (smoothstep).
	local e = math.clamp(math.min(done, ride.distance - done) / Rails.SWITCH, 0, 1)
	e = e * e * (3 - 2 * e)
	local side = Rails.SIDING + ((forward and Rails.LANE or -Rails.LANE) - Rails.SIDING) * e
	cf *= C(side, 0, 0)
	return forward and cf or cf * CFrame.Angles(0, math.pi, 0), speed
end

return Rails
