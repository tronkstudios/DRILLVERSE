-- Ejecutar solo en el cliente de una copia de Studio con Play, después de cargar.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient(), "Requiere cliente de Studio")
local stats = game:GetService("Stats")
local folder = game:GetService("ReplicatedStorage"):WaitForChild("Remotes", 10)
assert(folder and folder:FindFirstChild("State"), "Falta Remotes.State")
local connections, counts = {}, {}
local all, during, quiet = {}, {}, {}
local received, full, slow = false, 0, 0
local start = os.clock()
local initial = stats:GetTotalMemoryUsageMb()
local peak = initial
for _, name in {"State", "QuestState", "PremiosEstado", "Drops"} do
    local remote = folder:FindFirstChild(name)
    if remote and remote:IsA("RemoteEvent") then
        counts[name] = 0
        table.insert(connections, remote.OnClientEvent:Connect(function(packet)
            counts[name] += 1
            if name == "State" then
                received = true
                if type(packet) == "table" and packet.miners then full += 1 end
            end
        end))
    end
end
table.insert(connections, run.RenderStepped:Connect(function(dt)
    local ms = dt * 1000
    table.insert(all, ms)
    table.insert(if received then during else quiet, ms)
    received = false
    if ms > 50 then slow += 1 end
end))
local ok, err = pcall(function()
    repeat
        task.wait(1)
        peak = math.max(peak, stats:GetTotalMemoryUsageMb())
    until os.clock()-start >= 60
end)
for _, conn in connections do conn:Disconnect() end
assert(ok, tostring(err))
local duration = os.clock()-start
local function report(label, values)
    table.sort(values)
    local n = #values
    if n == 0 then print(label, "sin muestras") return end
    local function p(q) return values[math.ceil(q*n)] end
    print(string.format("%s n=%d P50/P95/P99/max ms %.2f %.2f %.2f %.2f",label,n,p(.5),p(.95),p(.99),p(1)))
end
report("Total", all)
report("Coincide con State", during)
report("Sin State", quiet)
print("FPS medios",#all/duration,"frames >50 ms",slow,"State con robots",full)
print("MB inicial, máximo muestreado, final",initial,peak,stats:GetTotalMemoryUsageMb())
for name,n in counts do print(name,n,"eventos/s",n/duration) end
