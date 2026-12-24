-- SOLO PARA LA DEMO EN STUDIO. Escribe /demo en el chat durante un Play y tendrás al Minibot,
-- al Tractorón y al Robot Dorado trabajando en tu mina. Repetirlo no los duplica.
-- En el juego publicado no hace nada: ni siquiera crea el comando. Tampoco actúa si la partida
-- se guarda de verdad. Para quitarlo, borra este script.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Formulas = require(ReplicatedStorage:WaitForChild("Shared").Formulas)
local Services = game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services.DataService)
local GameService = require(Services.GameService)
local MissionService = require(Services.MissionService)

local ROBOTS = { "Minibot", "Tractoron", "MechaDorado" }

local function prepare(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if not DataService.isTestSession(player) then
		GameService.notify(player, "/demo solo funciona en partidas de prueba sin guardado")
		return
	end
	for _, id in ROBOTS do
		data.miners[id] = math.max(data.miners[id] or 0, 1)
		data.followers[id] = nil -- en la mina, no de acompañante
	end
	data.mine.ExtraSlots += math.max(Formulas.minerCount(data) - Formulas.mineSlots(data), 0)
	GameService.MinersChangedFire(player)
	GameService.sync(player)
	MissionService.sync(player)
	GameService.notify(player, "Demo lista: tres robots trabajan en tu mina")
end

local command = Instance.new("TextChatCommand")
command.Name = "DemoPreparada"
command.PrimaryAlias = "/demo"
command.Triggered:Connect(function(source)
	local player = Players:GetPlayerByUserId(source.UserId)
	if player then
		prepare(player)
	end
end)
command.Parent = TextChatService
