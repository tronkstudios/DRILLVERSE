-- Arranque del audio. Va en su propio script para no tocar el resto del cliente: escucha los
-- remotos que ya existen (nivel, cajas, geodas, avisos) y les pone sonido.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Controllers = script.Parent:WaitForChild("Client"):WaitForChild("Controllers")
local SoundController = require(Controllers:WaitForChild("SoundController"))
local MusicController = require(Controllers:WaitForChild("MusicController"))
local AudioSettings = require(Controllers:WaitForChild("AudioSettings"))
local IntroController = require(Controllers:WaitForChild("IntroController"))
local SonidoEventos = require(Controllers:WaitForChild("SonidoEventos"))
local SonidoMundo = require(Controllers:WaitForChild("SonidoMundo"))
local Miners = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Miners"))
local Firmas = require(ReplicatedStorage.Shared:WaitForChild("Firmas"))
local Sonidos = require(ReplicatedStorage.Shared.Config:WaitForChild("Sonidos"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")

AudioSettings.start()
task.spawn(SoundController.preload, SonidoEventos.mecas) -- los mecas, cuando ya se sabe qué archivos han cargado
Sonidos.alLlegar(SonidoEventos.start) -- capas de la mina y Bloque de la Suerte

-- Todo sonido sin grupo (combate, mechas, vagonetas, pasos) pasa por Efectos: así el volumen y
-- silenciar funcionan con todo.
local function route(object: Instance)
	if object:IsA("Sound") and not object.SoundGroup then
		object.SoundGroup = SoundController.sfxOutput
	end
end
for _, root in { workspace, SoundService, Players.LocalPlayer:WaitForChild("PlayerGui") } do
	root.DescendantAdded:Connect(route)
	for _, object in root:GetDescendants() do
		route(object)
	end
end

-- Cada robot suena según su función y su rareza. En una tirada de varios, los corrientes van breves.
local function reveal(robotId, brief)
	local name = Firmas.forRobot(robotId, brief)
	if name then
		SoundController.play(name)
	end
end

local function on(name: string, callback)
	task.spawn(function()
		local remote = remotes:WaitForChild(name, 60)
		if remote then
			remote.OnClientEvent:Connect(callback)
		end
	end)
end

on("LevelUp", function()
	SoundController.play("level_up")
end)
-- Renacer: solo suena en quien renace (los demás reciben el aviso de texto).
on("Renacido", function(who, _times)
	if who == Players.LocalPlayer then
		SoundController.play("rebirth")
	end
end)
-- Las cajas y los robots de regalo suenan al abrirse (CrateOpening), no al llegar el aviso.
-- Las tarjetas salen una a una; las épicas o mejores esperan más (mismos tiempos que GachaController).
on("GachaResult", function(_, results)
	if results[1] and results[1].kind then return end
	for _, result in results do
		if result.kind=="boost" then
			SoundController.play("upgrade")
			continue
		elseif result.kind=="combat" then
			continue
		end
		reveal(result.id, #results > 1)
		local def = Miners.byId[result.id]
		task.wait(if def and Miners.RARITY[def.rarity].order >= 4 then 0.45 else 0.14)
	end
end)
-- Vetas, álbum y brillantes ya suenan con su tarjeta (RevealController).
-- Cada aviso del servidor suena según lo que cuenta. Se mira en este orden y suena solo el primero que
-- encaja: error (no se puede), mejora, zona nueva, premio, aviso suave. Los textos son los de Notify.
local NOTICES = {
	{ "error", { "te faltan", "cerrada", "no caben", "es de otro", "no es la tuya", "necesitas el taladro", "aterriza", "aterrizad", "baja al suelo", "espera a que", "ya abriste", "no puedes", "no se pudo", "ha fallado", "⚠" } },
	{ "upgrade", { "¡nuevo taladro", "¡un hueco más" } },
	{ "unlock", { "¡zona abierta", "mecha guardado", "mechas separados", "¡fusión" } },
	{ "hallazgo_cofre", { "¡cofre escondido" } },
	{ "hallazgo_mena", { "¡mena gigante" } },
	{ "hallazgo_jefe", { "¡jefe derrotado", "¡piloto derrotado" } },
	{ "reward", { "premio:", "hecho", "misión cumplida", "vale de geoda", "¡robot dorado", "¡eco de la era", "tu mina te ha dado", "¡combo", "¡encargo nivel" } },
	{ "quest_new", { "misión 1 de", "misión 2 de", "misión 3 de", "misión 4 de", "misión 5 de", "misión 6 de", "misión 7 de", "misión 8 de", "misión 9 de", "nueva misión" } },
	{ "notice", { "pica un poco más", "¡lluvia de meteoritos", "¡roca cargada", "¡dos de ", "demo lista" } },
}
on("Notify", function(text)
	if type(text) ~= "string" then
		return
	end
	local lower = text:lower()
	for _, entry in NOTICES do
		for _, word in entry[2] do
			if lower:find(word, 1, true) then
				SoundController.play(entry[1] == "unlock" and Firmas.forZone(text) or entry[1]) -- cada zona, con su melodía
				return
			end
		end
	end
end)
-- Viajar a otro mapa (también por las entradas del campamento): el servidor pone Viajando mientras dura.
Players.LocalPlayer:GetAttributeChangedSignal("Viajando"):Connect(function()
	if Players.LocalPlayer:GetAttribute("Viajando") then
		SoundController.play("travel")
	end
end)
-- Mochila casi llena: al pasar del 80 % suena un aviso suave, una vez (vuelve a avisar tras vender).
task.spawn(function()
	local state = remotes:WaitForChild("State", 60)
	local warned = false
	if state then
		state.OnClientEvent:Connect(function(data)
			local count = type(data) == "table" and tonumber(data.backpackCount)
			local capacity = type(data) == "table" and tonumber(data.backpackCapacity)
			if not count or not capacity or capacity <= 0 then
				return
			end
			local fill = count / capacity
			if fill >= 0.8 and fill < 1 and not warned then
				warned = true
				SoundController.play("bag_almost")
			elseif fill < 0.5 then
				warned = false
			end
		end)
	end
end)
-- Copos de la misión de Navidad: cascabel cada vez que suben.
task.spawn(function()
	local folder = ReplicatedStorage:WaitForChild("Navidad", 60)
	local remote = folder and folder:WaitForChild("Estado", 30)
	local flakes: number? = nil
	if remote then
		remote.OnClientEvent:Connect(function(state)
			local now = type(state) == "table" and tonumber(state.flakes)
			if now then
				if flakes and now > flakes then
					SoundController.play("flake")
				end
				flakes = now
			end
		end)
	end
end)

-- La música entra cuando acaban los logos, nunca encima. Si hay menú principal, suena la del menú
-- (MainMenu pide la escena "menu") y al pulsar JUGAR se funde con la del sitio.
local waitedFrom = os.clock()
while not (IntroController.started and IntroController.started()) and os.clock() - waitedFrom < 5 do
	task.wait(0.1) -- la intro la lanza otro script, que puede arrancar después de este
end
while if IntroController.inLogos then IntroController.inLogos() else IntroController.isRunning() do
	task.wait(0.25)
end
MusicController.start()
Sonidos.alLlegar(SonidoMundo.start) -- pasos, cascadas y sonidos sueltos de cada zona
