-- Música y voces de Drillverse. Los efectos de sonido siguen en Config/Assets.lua (y los del combate en
-- Config/Combat.lua > Sounds).
--
-- Sube los OGG en Studio (View > Asset Manager > Bulk Import), copia cada ID (clic derecho > Copy Asset ID) y
-- pégalo aquí. Con id = 0 esa pieza no suena (la música) o usa un sonido de Roblox de reserva (las voces).
-- También puedes poner el ID de una canción de la biblioteca gratuita de Roblox (Creator Store > Audio > Music).
local Audio = {}

Audio.Music = {
	-- assets/music/music_lobby.ogg: «Pradera», tranquila (86 BPM, bucle de 45 s)
	lobby = { id = 0, volume = 0.35 },
	-- assets/music/music_combat.ogg: «Frenesí», para pelear (160 BPM, bucle de 24 s)
	combat = { id = 0, volume = 0.4 },
	fadeToCombat = 1.0, -- segundos del fundido al entrar en combate
	fadeToLobby = 3.0, -- y al salir
	combatHold = 9, -- segundos sin golpes para dar el combate por terminado
}

-- Voces de balbuceo (assets/sounds/babble_<voz>.ogg). vary = variación de tono de cada sílaba.
Audio.Babble = {
	grave = { id = 0, volume = 0.5, vary = 0.05 },
	medio = { id = 0, volume = 0.5, vary = 0.06 },
	agudo = { id = 0, volume = 0.45, vary = 0.07 },
	anciano = { id = 0, volume = 0.5, vary = 0.05 },
	nina = { id = 0, volume = 0.45, vary = 0.08 },
	robot = { id = 0, volume = 0.45, vary = 0.03 },
}
-- Mientras una voz tenga id = 0 suena este pitido corto de Roblox (más grave o más agudo según la voz).
Audio.BabbleFallback = "rbxasset://sounds/electronicpingshort.wav"
Audio.Babble.grave.fallbackSpeed = 0.7
Audio.Babble.medio.fallbackSpeed = 0.9
Audio.Babble.agudo.fallbackSpeed = 1.15
Audio.Babble.anciano.fallbackSpeed = 0.8
Audio.Babble.nina.fallbackSpeed = 1.35
Audio.Babble.robot.fallbackSpeed = 1.0

return Audio
