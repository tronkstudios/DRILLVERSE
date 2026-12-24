-- Prueba de punta a punta desde el cliente: cuenta nueva sin guardado, solo la cantera de la plaza.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local player = Players.LocalPlayer
local remotes = RS:WaitForChild("Remotes")
local log, state, quest = {}, nil, nil
local t0 = os.clock()
local function note(s) table.insert(log, string.format("%5.1fs %s", os.clock() - t0, s)) end
local c1 = remotes.State.OnClientEvent:Connect(function(s) state = s end)
local c2 = remotes.QuestState.OnClientEvent:Connect(function(q) quest = q end)
local c3 = remotes.Notify.OnClientEvent:Connect(function(t) note("aviso: " .. tostring(t)) end)
local root = player.Character:WaitForChild("HumanoidRootPart")
local folder = workspace:FindFirstChild("CanteraBienvenida")
note("rocas en la cantera: " .. (folder and #folder:GetChildren() or -1))
remotes.Request:InvokeServer("Noop") -- fuerza un State/QuestState
task.wait(0.5)
local function bujia() return quest and quest.npcs and quest.npcs.Bujia end
note("Bujía: paso " .. tostring(bujia() and bujia().step) .. " " .. tostring(bujia() and bujia().status))
local function breakOne()
	local best, bd
	for _, r in CS:GetTagged("Rock") do
		if r:GetAttribute("Starter") and r:IsDescendantOf(workspace) then
			local d = (r.Position - root.Position).Magnitude
			if not bd or d < bd then best, bd = r, d end
		end
	end
	if not best then return nil end
	root.CFrame = CFrame.new(best.Position + Vector3.new(0, 3, 6))
	local id = best:GetAttribute("RockId")
	local hits = 0
	while best:HasTag("Rock") and best.Parent and hits < 200 do
		remotes.Drill:FireServer(best, false)
		hits += 1
		task.wait(0.36)
	end
	return id, hits
end
for i = 1, 5 do
	local id, hits = breakOne()
	note(string.format("roca %d: %s en %d golpes · mochila %s", i, tostring(id), hits or -1, state and (state.backpackCount .. "/" .. state.backpackCapacity) or "?"))
end
task.wait(0.5)
note("Bujía: paso " .. tostring(bujia().step) .. " · " .. tostring(bujia().text))
-- vender en el puesto de la plaza
local sell
for _, d in workspace.Map:GetDescendants() do
	if d:IsA("BasePart") and d:GetAttribute("Shop") == "Sell" and (not sell or (d.Position - root.Position).Magnitude < (sell.Position - root.Position).Magnitude) then sell = d end
end
root.CFrame = CFrame.new(sell.Position + Vector3.new(0, 3, 8))
task.wait(0.3)
local guard = 0
while bujia().step == 2 and guard < 6 do
	guard += 1
	local ok = remotes.Request:InvokeServer("Sell")
	task.wait(0.4)
	note(string.format("venta %d: ok=%s monedas=%s progreso=%s/%s", guard, tostring(ok), tostring(state.coins), tostring(bujia().progress), tostring(bujia().goal)))
	if bujia().step == 2 then
		root.CFrame = CFrame.new(-30, 6, 30)
		for i = 1, 4 do breakOne() end
		root.CFrame = CFrame.new(sell.Position + Vector3.new(0, 3, 8))
		task.wait(0.3)
	end
end
note("tras vender: paso " .. tostring(bujia().step) .. " monedas " .. tostring(state.coins))
local ok = remotes.Request:InvokeServer("Drill")
task.wait(0.5)
note("compra taladro: " .. tostring(ok) .. " · taladro " .. tostring(state.drill or state.drillName) .. " · paso " .. tostring(bujia().step) .. " · " .. tostring(bujia().text))
local id, hits = breakOne()
note("con el taladro de mano: " .. tostring(id) .. " en " .. tostring(hits) .. " golpes")
c1:Disconnect() c2:Disconnect() c3:Disconnect()
return table.concat(log, "\n")
