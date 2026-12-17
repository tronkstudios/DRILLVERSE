-- Hitos de la primera sesión (guía DRILLVERSE.md, sección 8).
-- Solo cuentas nuevas, una vez por jugador y versión de introducción. Los hitos pueden
-- llegar en distinto orden, así que cada uno es un evento propio (LogCustomEvent) y no un
-- paso de embudo. Se apuntan en los datos para no repetirlos entre sesiones.
-- No se envía ningún dato personal: solo el nombre del hito y la versión.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")

local Onboarding = {}
Onboarding.listener = nil -- lo pone TutorialService: (player, data, hito, isNew) cada vez que pasa, no solo la primera

Onboarding.VERSION = 1 -- súbelo si cambia la introducción: los hitos se vuelven a medir
Onboarding.ACTIVE_SECONDS = 300
Onboarding.KEYS = { joined = true, first_rock = true, first_robot = true, first_sale = true, first_drill = true, active_5m = true, zone_2 = true }

-- Al cargar los datos. isNew = cuenta sin ningún progreso.
function Onboarding.playerLoaded(player, data, isNew)
	local state = data.onboarding
	if type(state) ~= "table" or state.version ~= Onboarding.VERSION then
		state = { version = Onboarding.VERSION, tracked = isNew == true, logged = {} }
		data.onboarding = state
	end
	if Onboarding.listener then
		Onboarding.listener(player, data, "loaded", isNew)
	end
	if not state.tracked then
		return
	end
	Onboarding.log(player, data, "joined")
	task.delay(Onboarding.ACTIVE_SECONDS, function()
		if player.Parent == Players then
			Onboarding.log(player, data, "active_5m")
		end
	end)
end

function Onboarding.log(player, data, key)
	if Onboarding.listener and data and Onboarding.KEYS[key] then
		Onboarding.listener(player, data, key)
	end
	local state = data and data.onboarding
	if not Onboarding.KEYS[key] or type(state) ~= "table" or not state.tracked or state.logged[key] then
		return
	end
	state.logged[key] = os.time()
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, "onboarding_" .. key .. "_v" .. Onboarding.VERSION)
	end)
	if not ok then
		warn("[Onboarding]", key, err)
	end
end

return Onboarding
