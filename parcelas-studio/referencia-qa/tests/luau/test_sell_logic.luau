-- Comprueba SellLogic con Luau suelto (sin Roblox): luau tests/luau/test_sell_logic.luau
-- Precio de la mochila, vaciado antes de pagar, sin doble cobro aunque el pago ceda el turno,
-- mochila devuelta si el pago falla, entradas dañadas y alcance.
local SellLogic = require("../../studio/src/server/Services/SellLogic")

local SHINY = 5 -- Formulas.SHINY_MULTIPLIER
local passed, failed = 0, 0
local function check(name, condition)
	if condition then
		passed += 1
	else
		failed += 1
		print("FALLA: " .. name)
	end
end

local function profile(backpack, count)
	return { coins = 0, lifetimeEarned = 0, backpack = backpack, backpackCount = count }
end

-- Copia de GameService.addCoins con un multiplicador fijo.
local function addCoins(data, amount, multiplier)
	amount = math.max(math.floor(amount * multiplier), 1)
	data.coins += amount
	data.lifetimeEarned += amount
	return amount
end

-- La venta de GameService (trySell) sin Roblox: take, pagar, restore si falla.
local function sell(data, pay)
	local sale, reason = SellLogic.take(data, SHINY)
	if not sale then
		return false, reason
	end
	local ok, result = pcall(pay, data, sale.total)
	if not ok then
		SellLogic.restore(data, sale)
		return false, "error"
	end
	return true, result
end

-- 1. Precio: igual que la fórmula anterior (valor × (normales + brillantes × 5)).
do
	local total, items, bad = SellLogic.appraise({
		["1:piedra"] = { normal = 25, shiny = 0, value = 1 },
		["1:cobre"] = { normal = 3, shiny = 2, value = 4 },
	}, SHINY)
	check("precio de la mochila", total == 25 + 4 * (3 + 2 * 5))
	check("unidades", items == 30)
	check("sin entradas dañadas", bad == 0)
end

-- 2. Una venta normal: cobra una vez y vacía.
do
	local data = profile({ a = { normal = 25, shiny = 0, value = 1 } }, 25)
	local ok, paid = sell(data, function(d, total)
		return addCoins(d, total, 1)
	end)
	check("venta normal cobra 25", ok and paid == 25 and data.coins == 25)
	check("venta normal vacía la mochila", data.backpackCount == 0 and next(data.backpack) == nil)
	local again, reason = sell(data, function(d, total)
		return addCoins(d, total, 1)
	end)
	check("segunda venta seguida no cobra", not again and reason == "empty" and data.coins == 25)
end

-- 3. Sin doble abono aunque el pago ceda el turno: la segunda petición llega en medio.
do
	local data = profile({ a = { normal = 10, shiny = 1, value = 2 } }, 11)
	local second
	local first = coroutine.wrap(function()
		return sell(data, function(d, total)
			coroutine.yield() -- aquí entra la otra petición
			return addCoins(d, total, 1)
		end)
	end)
	first()
	second = table.pack(sell(data, function(d, total)
		return addCoins(d, total, 1)
	end))
	local ok, paid = first()
	check("primera petición cobra", ok and paid == 2 * (10 + 5))
	check("segunda petición en medio no cobra", second[1] == false and second[2] == "empty")
	check("saldo final de una sola venta", data.coins == 30)
end

-- 4. El pago falla: la mochila vuelve entera y no se cobra nada.
do
	local data = profile({ a = { normal = 7, shiny = 1, value = 3 } }, 8)
	local ok, reason = sell(data, function()
		error("fallo simulado")
	end)
	check("pago fallido devuelve error", not ok and reason == "error")
	check("mochila devuelta", data.backpackCount == 8 and data.backpack.a.normal == 7 and data.backpack.a.shiny == 1)
	check("sin monedas tras el fallo", data.coins == 0)
	local again, paid = sell(data, function(d, total)
		return addCoins(d, total, 1)
	end)
	check("se puede volver a vender tras el fallo", again and paid == 3 * (7 + 5))
end

-- 5. restore suma lo que entró mientras tanto en vez de pisarlo.
do
	local data = profile({ a = { normal = 4, shiny = 0, value = 1 } }, 4)
	local sale = SellLogic.take(data, SHINY)
	data.backpack.a = { normal = 1, shiny = 1, value = 1 }
	data.backpack.b = { normal = 2, shiny = 0, value = 9 }
	data.backpackCount = 4
	SellLogic.restore(data, sale)
	check("restore suma la misma veta", data.backpack.a.normal == 5 and data.backpack.a.shiny == 1)
	check("restore conserva la veta nueva", data.backpack.b and data.backpack.b.normal == 2)
	check("restore suma el contador", data.backpackCount == 8)
end

-- 6. Valores dañados: NaN o infinito en una entrada no se pagan; un total infinito no vende.
do
	local nan = 0 / 0
	local total, items, bad = SellLogic.appraise({
		ok = { normal = 2, shiny = 0, value = 5 },
		nanValue = { normal = 1, shiny = 0, value = nan },
		negative = { normal = -3, shiny = 0, value = 5 },
		infCount = { normal = math.huge, shiny = 0, value = 1 },
		notTable = 7,
	}, SHINY)
	check("solo se paga la entrada sana", total == 10 and items == 2)
	check("cuatro entradas dañadas", bad == 4)
	local data = profile({ a = { normal = 1, shiny = 0, value = 1e308 }, b = { normal = 1, shiny = 0, value = 1e308 } }, 2)
	local sale, reason = SellLogic.take(data, SHINY)
	check("total infinito no vende", sale == nil and reason == "invalid")
	check("total infinito no toca la mochila", data.backpackCount == 2 and data.backpack.a ~= nil)
end

-- 7. Mochila vacía, contador desfasado y perfil raro.
do
	local _, reason = SellLogic.take(profile({}, 0), SHINY)
	check("mochila vacía", reason == "empty")
	local data = profile({}, 3) -- contador sin contenido
	local sale = SellLogic.take(data, SHINY)
	check("contador desfasado se corrige sin pagar", sale and sale.total == 0 and data.backpackCount == 0)
	local _, bad = SellLogic.take(nil, SHINY)
	check("perfil inexistente", bad == "invalid")
	local legacy = profile({ a = { normal = 4, value = 2 } }, 4) -- partida vieja sin campo shiny
	local s2 = SellLogic.take(legacy, SHINY)
	check("entrada sin shiny cuenta como 0", s2 and s2.total == 8 and s2.bad == 0)
end

-- 8. Alcance.
do
	check("dentro del alcance", SellLogic.withinReach(10, 2, 10, 26))
	check("en el borde", SellLogic.withinReach(26, 0, 0, 26))
	check("fuera del alcance", not SellLogic.withinReach(20, 0, 20, 26))
	check("NaN fuera", not SellLogic.withinReach(0 / 0, 0, 0, 26))
	check("infinito fuera", not SellLogic.withinReach(math.huge, 0, 0, 26))
end

print(string.format("SellLogic: %d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan")
end
