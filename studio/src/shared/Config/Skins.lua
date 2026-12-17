-- Aspectos de broca. Solo cambian el color de la broca: ni potencia ni velocidad.
-- Se conservan al cambiar de taladro (data.skin) y los pinta Models.applySkin.
--   pass   = pase que lo da (clave de Products.GamePasses)
--   bright = color de los tramos claros; shade = color de los oscuros; tip = punta
local RGB = Color3.fromRGB

local Skins = {}

Skins.list = {
	{ id = "Neon", pass = "SkinNeon", name = "Broca Neón", bright = RGB(52, 217, 255), shade = RGB(18, 70, 150), tip = RGB(225, 250, 255), material = Enum.Material.Neon, glow = RGB(52, 217, 255) },
	{ id = "Pionera", pass = "Starter", name = "Broca Pionera", bright = RGB(255, 205, 70), shade = RGB(190, 95, 25), tip = RGB(255, 250, 220), material = Enum.Material.Metal, reflectance = 0.15, glow = RGB(255, 190, 70) },
}

Skins.byId, Skins.byPass = {}, {}
for _, skin in Skins.list do
	Skins.byId[skin.id] = skin
	Skins.byPass[skin.pass] = skin
end

-- ¿Puede llevarlo? Depende solo del pase, que el servidor comprueba en cada sesión.
function Skins.owned(data, id)
	local skin = Skins.byId[id]
	return skin ~= nil and data.passes ~= nil and data.passes[skin.pass] == true
end

return Skins
