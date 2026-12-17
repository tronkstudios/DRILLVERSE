-- Arranque del audio. Va en su propio script para no tocar el resto del cliente: escucha los
-- remotos que ya existen (nivel, cajas, cápsulas, avisos) y les pone sonido.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Controllers = script.Parent:WaitForChild("Client"):WaitForChild("Controllers")
local SoundController = require(Controllers:WaitForChild("SoundController"))
local MusicController = require(Controllers:WaitForChild("MusicController"))
local AudioSettings = require(Controllers:WaitForChild("AudioSettings"))
local IntroController = require(Controllers:WaitForChild("IntroController"))
local Miners = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Miners"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")

AudioSettings.start()
task.spawn(SoundController.preload)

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

local function reveal(robotId)
	local def = Miners.byId[robotId]
	if def then
		local order = Miners.RARITY[def.rarity].order + (if def.mutation then 1 else 0)
		SoundController.play("reveal_" .. math.clamp(order, 1, 5))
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
on("CrateOpened", function(_, robotId)
	reveal(robotId)
end)
on("RobotGot", function(robotId, from)
	if from == "quest" or from == "mythic" then
		reveal(robotId)
	end
end)
-- Las tarjetas salen una a una; las épicas o mejores esperan más (mismos tiempos que GachaController).
on("GachaResult", function(_, results)
	for _, result in results do
		reveal(result.id)
		local def = Miners.byId[result.id]
		task.wait(if def and Miners.RARITY[def.rarity].order >= 4 then 0.45 else 0.14)
	end
end)
-- Vetas, álbum y brillantes ya suenan con su tarjeta (RevealController).
on("Notify", function(text)
	if type(text) ~= "string" then
		return
	end
	local lower = text:lower()
	for _, word in { "te faltan", "cerrada", "no caben", "es de otro" } do
		if lower:find(word, 1, true) then
			SoundController.play("error")
			return
		end
	end
	if lower:find("premio", 1, true) or lower:find("hecho", 1, true) then
		SoundController.play("reward")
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

-- La música entra cuando acaba la intro, nunca encima.
while IntroController.isRunning() do
	task.wait(0.25)
end
MusicController.start()
