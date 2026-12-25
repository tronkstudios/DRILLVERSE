-- Comprar con el precio a la vista (josemi, 25-12: «la compra lleva el precio que vio el jugador; si ha cambiado, el
-- servidor no cobra, refresca y se vuelve a confirmar»). Una sola regla para robots, geodas y hangar.
--   Cliente: manda con la petición visto = { precio = el número que enseñaba el botón }.
--   Servidor: local texto, info = Compra.revisar(visto, precio, saldo); si hay texto, no se cobra nada.
--   Respuesta de todas las compras: ok, texto, info
--     info.motivo = "precio" (ha cambiado: pintar info.precio y volver a preguntar) | "monedas" (info.falta)
--                 | "lleno" | "cerrado" | "repetida" | "ocupado" | "guardado" (los pone cada tienda)
local NumberFormat = require(script.Parent.NumberFormat)

local Compra = {}

function Compra.revisar(visto: any, precio: number, saldo: number): (string?, { [string]: any }?)
	local dicho = if type(visto) == "table" then visto.precio else nil
	if type(dicho) ~= "number" or dicho ~= precio then
		return "El precio ha cambiado: ahora son " .. NumberFormat(precio) .. ". Pulsa otra vez si lo quieres", { motivo = "precio", precio = precio }
	end
	if saldo < precio then
		return "Te faltan " .. NumberFormat(math.ceil(precio - saldo)) .. " monedas", { motivo = "monedas", precio = precio, falta = math.ceil(precio - saldo) }
	end
	return nil, nil
end

return Compra
