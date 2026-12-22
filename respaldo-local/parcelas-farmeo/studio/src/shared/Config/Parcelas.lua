-- Modo parcelas (decisión de desarrollo, 19-12 noche): el juego vuelve a ser un incremental de farmeo.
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

-- Velocidad andando sin Botas (antes 28, y la carretilla x2,6). desarrollo quiere ir más rápido sin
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

return Parcelas
