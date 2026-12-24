-- Aspectos de broca. Solo cambian el color de la broca: ni potencia ni velocidad.
-- Se conservan al cambiar de taladro (data.skin) y los pinta Models.applySkin.
--   pass   = pase que lo da (clave de Products.GamePasses)
--   bright = color de los tramos claros; shade = color de los oscuros; tip = punta
local RGB = Color3.fromRGB

local Skins = {}

Skins.list = {
	{ id = "Neon", pass = "SkinNeon", name = "Broca Neón", bright = RGB(52, 217, 255), shade = RGB(18, 70, 150), tip = RGB(225, 250, 255), material = Enum.Material.Neon, glow = RGB(52, 217, 255) },
	{ id = "Pionera", pass = "Starter", name = "Broca Pionera", bright = RGB(255, 205, 70), shade = RGB(190, 95, 25), tip = RGB(255, 250, 220), material = Enum.Material.Metal, reflectance = 0.15, glow = RGB(255, 190, 70) },
	-- Del Bloque de la Suerte (Config/LuckyBlock): solo se ganan picando, una por región.
	{ id = "PrismaBosque", lucky = true, name = "Broca Arcoíris Dorada", bright = RGB(255, 214, 90), shade = RGB(255, 120, 60), tip = RGB(255, 255, 230), material = Enum.Material.Neon, glow = RGB(255, 200, 80) },
	{ id = "PrismaValle", lucky = true, name = "Broca Arcoíris Violeta", bright = RGB(200, 120, 255), shade = RGB(60, 210, 255), tip = RGB(250, 235, 255), material = Enum.Material.Neon, glow = RGB(190, 120, 255) },
	{ id = "PrismaTormenta", lucky = true, name = "Broca Arcoíris Tormenta", bright = RGB(90, 255, 200), shade = RGB(255, 70, 170), tip = RGB(235, 255, 250), material = Enum.Material.Neon, glow = RGB(110, 255, 220) },
	{ id = "TaladroPrisma", lucky = true, name = "Taladro Prisma", bright = RGB(255, 255, 255), shade = RGB(120, 200, 255), tip = RGB(255, 240, 120), material = Enum.Material.Glass, reflectance = 0.3, glow = RGB(200, 240, 255) },
}

Skins.byId, Skins.byPass = {}, {}
for _, skin in Skins.list do
	Skins.byId[skin.id] = skin
	if skin.pass then
		Skins.byPass[skin.pass] = skin
	end
end

-- ¿Puede llevarlo? Los de pase dependen del pase, que el servidor comprueba en cada sesión; los
-- del Bloque de la Suerte, de data.lucky.owned (se conservan al renacer).
function Skins.owned(data, id)
	local skin = Skins.byId[id]
	if skin == nil then
		return false
	end
	if skin.lucky then
		local lucky = data.lucky
		return type(lucky) == "table" and type(lucky.owned) == "table" and lucky.owned[id] == true
	end
	return data.passes ~= nil and data.passes[skin.pass] == true
end

return Skins
