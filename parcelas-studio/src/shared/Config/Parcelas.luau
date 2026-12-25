-- Modo parcelas (decisión de josemi, 19-12 noche): el juego vuelve a ser un incremental de farmeo.
--   * Una gran zona de farmeo: las 12 parcelas cuadradas del mapa de siempre (Fields[n].center).
--     En cada parcela solo cambian los minerales, tiene su puesto de VENDER y las rocas reaparecen.
--   * Para pasar a la siguiente parcela solo hace falta POTENCIA (Fields[n].requiredPower): sin
--     encargos ni personajes por el camino.
--   * El hub (el campamento del abeto) es solo para mejorar el taladro y la mochila y para el
--     gachapón. Se va y se vuelve con los botones TALADROS y MINAS, o por su puerta.
--   * El dinero del farmeo sirve para mejorarte y para comprar y mejorar robots, que pican solos
--     en la parcela que elijas y dejan lo que sacan en la Caja Fuerte (se vende en cualquier puesto).
-- Con ON = false todo vuelve a como estaba antes (regiones con mapa propio y minas por plantas).
-- Los números (potencia de cada parcela, precios, robots) son los de Config/Fields, Drills y Miners:
-- los ajusta el hilo de balance, no este módulo.
local Parcelas = {}

Parcelas.ON = true

-- false = se empieza en la plaza del árbol (hub): allí llega el tutorial de Bujía y por sus puertas se
-- va a las parcelas (josemi, 20-12). true = se aparece directamente en la parcela.
Parcelas.START_IN_FIELD = false

-- Velocidad andando sin Botas (antes 28, y la carretilla x2,6). josemi quiere ir más rápido sin
-- carretilla: base 30 y las Botas de la tienda de taladros suben hasta 42 (Config/Upgrades.Botas).
-- El horneado quita los aparcamientos de carretillas de las parcelas.
Parcelas.WALK_SPEED = 30

-- Texto corto del candado de una parcela. Con el balance de parcelas (hilo de balance, 19-12) cada
-- parcela la abre un taladro y las mejoras de Potencia nunca llegan: se nombra el taladro, que es
-- lo que el niño tiene que ir a comprar. Si ninguno llega, la potencia.
function Parcelas.lockText(power: number): string
	for _, drill in require(script.Parent.Drills) do
		if drill.power >= power then
			-- «la Perforadora», «la Barrena…»; «el Taladro…», «el Rompehielos».
			local first = string.match(drill.name, "^%S+") or ""
			return (if string.sub(first, -1) == "a" then "Necesitas la " else "Necesitas el ") .. drill.name
		end
	end
	return string.format("Necesitas %d de potencia", power)
end

-- Sitios de los robots al fondo de la parcela (lejos de la puerta): solo donde el suelo está llano y
-- libre, porque en varias parcelas hay decorado ahí y en las Islas Flotantes parte es vacío.
-- height(x, z) = altura de lo primero que hay bajando desde arriba, o nil. Los del centro, primero.
function Parcelas.robotSpots(field, height: (number, number) -> number?): { Vector3 }
	local back = if field.entry == "W" then 1 else -1
	local floor = field.center.Y
	local function flat(x: number, z: number): boolean
		for _, o in { { 0, 0 }, { 2, 2 }, { -2, 2 }, { 2, -2 }, { -2, -2 } } do
			local y = height(x + o[1], z + o[2])
			if not y or math.abs(y - floor) > 1.2 then
				return false
			end
		end
		return true
	end
	local spots = {}
	for _, depth in { 52, 46, 40 } do
		for _, z in { 0, 6, -6, 12, -12, 18, -18, 24, -24, 30, -30 } do
			local x = field.center.X + back * depth
			if flat(x, field.center.Z + z) then
				table.insert(spots, Vector3.new(x, floor, field.center.Z + z))
			end
		end
	end
	return spots
end

-- Con cueva, los ayudantes pican en su galería: dos filas de cinco ante la pared, mirando a ella.
function Parcelas.gallerySpots(point: CFrame): { Vector3 }
	local spots = {}
	for _, back in { 0, 5.5 } do
		for _, across in { 0, 4.6, -4.6, 9.2, -9.2 } do
			table.insert(spots, (point * CFrame.new(across, 0, back)).Position)
		end
	end
	return spots
end

-- Caminos de la salida norte de la plaza a las puertas de las parcelas 1 y 2. Están al lado desde el 25-12
-- (josemi: «que el trayecto no sea tan largo»): de 355 studs a 173, unos 6 s andando. Los pone
-- mapa/3-caminos.luau en el mapa guardado, los alumbra MapSenderos y los sigue la flecha de GuideController.
Parcelas.CAMINO = {
	Vector3.new(4, 2, -50), Vector3.new(4, 2, -98), Vector3.new(-14, 3, -136), Vector3.new(-52, 4, -172), Vector3.new(-66, 4, -177),
	Vector3.new(-86, 8, -180),
}
Parcelas.CAMINO2 = {
	Vector3.new(4, 2, -98), Vector3.new(10, 2, -110), Vector3.new(31, 10, -146), Vector3.new(56, 10, -173), Vector3.new(86, 10, -180),
}

return Parcelas
