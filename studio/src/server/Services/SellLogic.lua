-- Cálculo puro de la venta de la mochila. No usa servicios de Roblox, así que se prueba con
-- el luau de consola (tests/luau/test_sell_logic.luau).
--
-- Orden de una venta (nota «Server Authority and Validation»: nada que pueda ceder el turno
-- entre comprobar y escribir): take() copia y vacía la mochila de una vez, el que llama paga, y
-- si el pago falla restore() la devuelve. Así una segunda petición ve la mochila ya vacía y no
-- puede cobrar dos veces, y un error no se lleva los minerales.
local SellLogic = {}

local function finite(x)
	return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

local function amount(x)
	if x == nil then
		return 0
	end
	return if finite(x) and x >= 0 then x else nil
end

-- Valor de la mochila sin el multiplicador de monedas.
-- Devuelve total, unidades y entradas dañadas (valor o cantidades que no son números válidos:
-- no se pagan). Devuelve nil si el total no es finito.
function SellLogic.appraise(backpack, shinyMultiplier)
	local total, items, bad = 0, 0, 0
	if type(backpack) ~= "table" then
		return 0, 0, 0
	end
	for _, entry in backpack do
		local value = type(entry) == "table" and entry.value
		local normal = type(entry) == "table" and amount(entry.normal)
		local shiny = type(entry) == "table" and amount(entry.shiny)
		if finite(value) and value >= 0 and normal and shiny then
			total += value * (normal + shiny * shinyMultiplier)
			items += normal + shiny
		else
			bad += 1
		end
	end
	if not finite(total) then
		return nil
	end
	return total, items, bad
end

-- Copia y vacía la mochila. Devuelve la venta pendiente de pago, o nil y el motivo.
function SellLogic.take(data, shinyMultiplier)
	if type(data) ~= "table" then
		return nil, "invalid"
	end
	if (data.backpackCount or 0) <= 0 and next(data.backpack or {}) == nil then
		return nil, "empty"
	end
	local total, items, bad = SellLogic.appraise(data.backpack, shinyMultiplier)
	if not total then
		return nil, "invalid" -- no se toca la mochila
	end
	local sale = {
		backpack = data.backpack,
		backpackCount = data.backpackCount,
		total = total,
		items = items,
		bad = bad,
	}
	data.backpack = {}
	data.backpackCount = 0
	return sale
end

-- Devuelve a la mochila lo que se quitó en take(). Si mientras tanto ha entrado algo nuevo,
-- se suma en vez de pisarlo.
function SellLogic.restore(data, sale)
	local current = data.backpack
	data.backpack = sale.backpack
	data.backpackCount = (sale.backpackCount or 0) + (data.backpackCount or 0)
	if type(current) ~= "table" then
		return
	end
	for key, entry in current do
		local old = data.backpack[key]
		if old then
			old.normal = (old.normal or 0) + (entry.normal or 0)
			old.shiny = (old.shiny or 0) + (entry.shiny or 0)
		else
			data.backpack[key] = entry
		end
	end
end

-- ¿Está el punto dentro del alcance? Distancias en studs; sin raíces cuadradas.
function SellLogic.withinReach(dx, dy, dz, reach)
	if not (finite(dx) and finite(dy) and finite(dz) and finite(reach)) then
		return false
	end
	return dx * dx + dy * dy + dz * dz <= reach * reach
end

return SellLogic
