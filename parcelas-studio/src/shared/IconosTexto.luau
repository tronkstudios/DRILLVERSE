-- Qué dibujo acompaña a cada texto: premios, avisos, misiones y personajes que hablan.
-- Un solo sitio para que ninguna recompensa ni diálogo salga sin icono. Uso:
--   IconosTexto.texto("+5 tuercas")          -> "nutPile"
--   IconosTexto.premio({ coins = 100 })      -> "coinPile"
--   IconosTexto.personaje("Bujia")           -> "charBujia"
-- Cada entrada es una lista por orden de preferencia: si el primer dibujo aún no se ha entregado
-- (assets/icons/chatgpt), se usa el siguiente, y el bueno entra solo cuando llega a IconExtra.
local Icons = require(script.Parent.Icons)

local IconosTexto = {}

local function elige(names: { string }): string?
	for _, name in names do
		if Icons.has(name) then
			return name
		end
	end
	return nil
end
IconosTexto.elige = elige

-- Se mira en orden y gana la primera que aparezca en el texto (en minúsculas): primero lo raro y
-- concreto, al final lo genérico (monedas sale en casi todos los premios).
local REGLAS: { { any } } = {
	{ "caja fuerte", "vaultFull", "vault" },
	{ "caja de chatarra", "crateChatarra", "chest", "gift" },
	{ "caja de engranajes", "crateEngranajes", "chest", "gift" },
	{ "caja estelar", "crateEstelar", "chest", "gift" },
	{ "bloque de la suerte", "luckyBlock", "luck" },
	{ "bloques de la suerte", "luckyBlock", "luck" },
	{ "lluvia de minerales", "lbOreRain", "ore" },
	{ "taladro turbo", "lbTurbo", "speed" },
	{ "robots a tope", "lbRobots", "robotLevelUp", "robot" },
	{ "saco de monedas", "lbCoinSack", "coins" },
	{ "tuercas y vale", "lbNutsTicket", "nut" },
	{ "prismático", "prism03", "gem" },
	{ "broca arcoíris", "tipRainbow2", "drill" },
	{ "taladro prisma", "prismDrill", "drill" },
	{ "megaveta", "megavein", "gem" },
	{ "misiones de hoy", "questReady", "noticeQuest", "star" },
	{ "misión", "noticeQuest", "questReady", "star" },
	{ "encargo", "questReady", "noticeQuest", "star" },
	{ "lección", "talentSabio", "noticeQuest", "star" },
	{ "del día", "noticeDaily", "gift" },
	{ "trofeo brillante", "pveTrophyShiny", "trophy" },
	{ "trofeo", "pveTrophy", "trophy" },
	{ "chatarra salvaje", "pveScrap", "scrap" },
	{ "núcleo", "pveCore", "gem" },
	{ "cacería", "pveHunt", "sword" },
	{ "oleada", "pveHunt", "sword" },
	{ "bichos", "pveHunt", "foeCangrejito", "sword" },
	{ "pvp activado", "pvpOn", "sword" },
	{ "pvp desactivado", "pvpOff", "heart" },
	{ "derrotado", "bossDown", "pveBoss", "trophy" },
	{ "destruido", "bossDown", "pveBoss", "trophy" },
	{ "jefe", "pveBoss", "trophy" },
	{ "renacido", "rebirth", "star" },
	{ "nuevo taladro", "drill" },
	{ "robodéx", "regionBook", "robot" },
	{ "zona abierta", "noticeZone", "zoneNew", "zone" },
	{ "nivel", "noticeLevel", "level" },
	{ "cofre", "chestOpen", "chest" },
	{ "mena gigante", "mutGigantes", "ore" },
	{ "eco de la era", "ecoEra", "mutEco", "star" },
	{ "ecos", "ecoEra", "mutEco", "star" },
	{ "meteorito", "meteorRain", "boost" },
	{ "supernova", "meteorRain", "star" },
	{ "montaña de oro", "coinPile", "coins" },
	{ "racha", "streak", "boost" },
	{ "combo", "comboX3", "streak", "boost" },
	{ "dos de ", "comboX3", "streak", "boost" },
	{ "roca cargada", "chargedRock", "power" },
	{ "veta", "chargedRock", "megavein", "ore" },
	{ "fusión", "skillFusion", "robot" },
	{ "pintura", "bbPaint", "star" },
	{ "mecha", "mechaReady", "robot" },
	{ "al álbum", "discover", "gem" },
	{ "brillante", "rarity5", "gem" },
	{ "vale", "ticketStack", "ticket" },
	{ "robot", "noticeRobot", "robot" },
	{ "hueco", "robotSlotEmpty", "robot" },
	{ "tuerca", "nutPile", "nut" },
	{ "chatarra", "pveScrap", "scrap" },
	{ "experiencia", "xp" },
	{ "mineral", "ore" },
	{ "mena", "ore" },
	{ "moneda", "coinPile", "coins" },
}

function IconosTexto.texto(text: string?): string?
	if type(text) ~= "string" or text == "" then
		return nil
	end
	local lower = string.lower(text)
	for _, regla in REGLAS do
		if string.find(lower, regla[1], 1, true) then
			return elige(table.move(regla, 2, #regla, 1, {}))
		end
	end
	return nil
end

-- Tabla de premio (Quests, Enganche): se enseña lo más valioso que lleve dentro.
function IconosTexto.premio(reward: { [string]: any }?): string?
	if type(reward) ~= "table" then
		return nil
	end
	if reward.robot or reward.robot2 then
		return elige({ "noticeRobot", "robot" })
	elseif reward.crate then
		return IconosTexto.caja(reward.crate)
	elseif reward.slot then
		return elige({ "robotSlotEmpty", "robot" })
	elseif reward.tickets then
		return elige({ "ticketStack", "ticket" })
	elseif reward.tuercas then
		return elige({ "nutPile", "nut" })
	end
	return elige({ "coinPile", "coins" })
end

function IconosTexto.caja(id: any): string?
	return elige({ "crate" .. tostring(id), "chest", "gift" })
end

-- Cara en 2D de quien habla (retratos charNombre). nil si todavía no está dibujada.
function IconosTexto.personaje(id: any): string?
	return elige({ "char" .. tostring(id) })
end

return IconosTexto
