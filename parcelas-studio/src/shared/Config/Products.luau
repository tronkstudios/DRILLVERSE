-- Catálogo de Robux. Los IDs se crean en el Creator Dashboard (Monetización) y se pegan aquí.
-- Con ID 0 NO se vende y la tienda ni aparece. Para revisarla en Studio sin IDs (sale como
-- "PRÓXIMAMENTE"), pon PREVIEW = true; déjalo en false para enseñar el juego.
--
-- NORMAS DE LA CASA (DRILLVERSE.md, sección 7, y normas de Roblox):
--   * Nada de azar de pago: no se venden vales, suerte ni cápsulas. Las cápsulas son solo jugando.
--   * No vender nunca monedas: las tiradas con monedas pasarían a ser azar de pago.
--   * Un producto repetible SIEMPRE se entrega: Roblox no devuelve los Robux de una compra sin
--     resolver. Los topes se aplican al ofrecerlo, nunca al entregarlo.
local RunService = game:GetService("RunService")

local PREVIEW = false

local Products = {
	DevProducts = {
		MineSlot = 0,    -- +1 hueco de robot para siempre
		MechaDorado = 0, -- 1 Robot Dorado (ola 2)
	},
	GamePasses = {
		SkinNeon = 0,    -- aspecto Broca Neón
		Starter = 0,     -- pack de inicio: robot Tractorón + Broca Pionera
		DoubleCoins = 0, -- x2 monedas (ola 3)
		Vip = 0,         -- +2 huecos de robot (ola 3)
	},
}

-- RETENIDOS (24-12-2026, revisión de vías de dinero a azar): aunque un día tengan ID, no se ofrecen
-- mientras haya premios al azar que se paguen con monedas del juego: aceleran las monedas que los
-- pagan o tocan el combate. Quien ya tenga uno lo conserva: la entrega y los derechos
-- (MonetizationService) no pasan por aquí.
Products.HELD = {
	DoubleCoins = "x2 monedas: paga más premios al azar",
	Vip = "más robots: más monedas para premios al azar",
	MineSlot = "más robots: más monedas para premios al azar",
	MechaDorado = "robot con producción y combate",
	Starter = "lleva un robot que produce y pelea",
}

-- Lo que enseña la tienda: un solo aspecto, sin ventaja.
-- testPrice = precio de prueba: solo se ve en Studio. En el juego
-- se enseña siempre el precio real que da Roblox (puede cambiar por región).
Products.CATALOG = {
	{ name = "SkinNeon", kind = "pass", testPrice = 49 },
}

Products.STARTER = { robot = "Tractoron", skin = "Pionera" } -- contenido fijo, sin azar
Products.VIP_SLOTS = 2

function Products.idOf(name)
	return Products.DevProducts[name] or Products.GamePasses[name] or 0
end

function Products.onSale(name)
	return Products.idOf(name) ~= 0 and Products.HELD[name] == nil
end

-- ¿Se enseña la tienda? Solo si hay algo a la venta (o en la vista previa de Studio).
function Products.shopVisible()
	if PREVIEW and RunService:IsStudio() then
		return true
	end
	for _, item in Products.CATALOG do
		if Products.onSale(item.name) then
			return true
		end
	end
	return false
end

return Products
