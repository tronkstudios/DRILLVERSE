-- QA · Venta y tutorial desde el CLIENTE en Studio, con el remoto de verdad (serialización real).
-- Lo ejecuta el hilo del mapa. Requisitos: Play en solitario con cuenta nueva (API Services
-- desactivado: cada Play empieza de cero). Ejecutar en el contexto del CLIENTE. Tarda 1-2 min.
-- Mueve al personaje y vende; no deja nada a medias en el servidor.
-- Cubre lo que no cubren prueba_venta_servidor ni prueba_primer_bucle_cliente:
--   * Request "Sell" tres veces a la vez desde el cliente: un solo Sold y State coherente.
--   * Vender lejos: false, mochila intacta y aviso. Mochila vacía: el aviso no se repite.
--   * Pasos del tutorial que llegan por TutorialEstado, en orden, y que el cliente no los adelanta.
--   * Informe (no falla) del HUD: texto de monedas y mochila, y si hay un VENDER visible.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
assert(RunService:IsStudio() and RunService:IsClient(), "Solo en el cliente de una prueba de Studio")
local player = Players.LocalPlayer
local remotes = RS:WaitForChild("Remotes")
local root = player.Character:WaitForChild("HumanoidRootPart")
local home = root.CFrame

local out = {}
local function check(name, cond, extra)
	table.insert(out, (if cond then "OK    " else "FALLA ") .. name .. (if extra ~= nil then "  [" .. tostring(extra) .. "]" else ""))
end
local function info(text)
	table.insert(out, "INFO  " .. text)
end

local state, sold, notes, steps = nil, {}, {}, {}
local conns = {
	remotes.State.OnClientEvent:Connect(function(s)
		state = s
	end),
	remotes.Sold.OnClientEvent:Connect(function(n)
		table.insert(sold, n)
	end),
	remotes.Notify.OnClientEvent:Connect(function(t)
		table.insert(notes, tostring(t))
	end),
}
local tutEvent = RS:FindFirstChild("TutorialEstado")
local tutAsk = RS:FindFirstChild("TutorialPeticion")
if tutEvent then
	table.insert(conns, tutEvent.OnClientEvent:Connect(function(s)
		if s and s.step and steps[#steps] ~= s.step then
			table.insert(steps, s.step)
		end
	end))
end
-- La cuenta de prueba empieza con la mochila vacía. Sell devuelve State.
remotes.Request:InvokeServer("Sell")
task.wait(0.5)
assert(state, "no llega State")

local function sellPart()
	local best
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Shop") == "Sell" and (not best or (d.Position - root.Position).Magnitude < (best.Position - root.Position).Magnitude) then
			best = d
		end
	end
	return best
end
local function breakOne()
	local best, bd
	for _, r in CS:GetTagged("Rock") do
		if r:GetAttribute("Starter") and r:IsDescendantOf(workspace) and not r:GetAttribute("OwnerId") then
			local d = (r.Position - root.Position).Magnitude
			if not bd or d < bd then
				best, bd = r, d
			end
		end
	end
	if not best then
		return false
	end
	root.CFrame = CFrame.new(best.Position + Vector3.new(0, 3, 6))
	local hits = 0
	while best:HasTag("Rock") and best.Parent and hits < 200 do
		remotes.Drill:FireServer(best, false)
		hits += 1
		task.wait(0.36)
	end
	task.wait(0.3)
	return true
end
local function count(list, pattern)
	local n = 0
	for _, t in list do
		if t:find(pattern) then
			n += 1
		end
	end
	return n
end

local ok, err = pcall(function()
	-- Tutorial: estado al entrar y peticiones que no deben adelantar nada
	local tut = tutAsk and tutAsk:InvokeServer("get")
	local fresh = tut and tut.status == "active"
	if tut then
		info("tutorial al entrar: estado " .. tostring(tut.status) .. ", paso " .. tostring(tut.step))
		tutAsk:InvokeServer("begin", "KeyboardAndMouse")
		for _, bad in { "done", "power", "sell", "complete" } do
			tutAsk:InvokeServer(bad)
		end
		local after = tutAsk:InvokeServer("get")
		check("el cliente no adelanta el tutorial", after and after.step == tut.step, after and after.step)
		if tut.step then
			table.insert(steps, 1, tut.step)
		end
	else
		info("no hay TutorialPeticion en ReplicatedStorage")
	end

	-- Picar hasta tener algo en la mochila
	for _ = 1, 3 do
		if not breakOne() then
			break
		end
	end
	check("al picar entra mineral en la mochila", state.backpackCount > 0, state.backpackCount .. "/" .. tostring(state.backpackCapacity))

	-- HUD (informe): cifras de monedas y mochila, y VENDER visible tras picar
	local gui = player:FindFirstChildOfClass("PlayerGui")
	for _, key in { "coins", "bag" } do
		local found
		for _, d in gui:GetDescendants() do
			if d:GetAttribute("Tutorial") == key then
				found = d
				break
			end
		end
		local text = found and (found:IsA("TextLabel") or found:IsA("TextButton")) and found.Text or nil
		if found and not text then
			for _, d in found:GetDescendants() do
				if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text:find("%d") then
					text = d.Text
					break
				end
			end
		end
		info(string.format("HUD %s: %s · texto «%s»", key, found and found:GetFullName() or "sin elemento con atributo Tutorial", tostring(text)))
	end
	local vender = 0
	for _, d in gui:GetDescendants() do
		if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text:upper():find("VENDER") and d.Visible then
			vender += 1
		end
	end
	info("textos VENDER visibles en pantalla tras picar: " .. vender)

	-- Vender lejos: no vende, mochila intacta, aviso
	local farCount = state.backpackCount
	local farOk = remotes.Request:InvokeServer("Sell")
	task.wait(0.4)
	local sp = sellPart()
	local farDistance = sp and (sp.Position - root.Position).Magnitude or -1
	if farDistance > 40 then
		check("lejos del puesto no vende", farOk == false and state.backpackCount == farCount, string.format("%.0f studs", farDistance))
		check("lejos: avisa de ir a VENDER", count(notes, "VENDER") >= 1)
	else
		info("la cantera está a menos de 40 studs del puesto: caso lejos omitido")
	end

	-- Vender tres veces a la vez: un solo Sold y State coherente
	assert(sp, "no encuentro el puesto de VENDER (atributo Shop = Sell)")
	root.CFrame = CFrame.new(sp.Position + Vector3.new(0, 3, 6))
	task.wait(0.5)
	local coins0 = state.coins
	table.clear(sold)
	for _ = 1, 3 do
		task.spawn(remotes.Request.InvokeServer, remotes.Request, "Sell")
	end
	task.wait(1.2)
	check("tres Sell a la vez: un solo cobro", #sold == 1, #sold .. " Sold")
	check("monedas del State = antes + lo cobrado", state.coins == coins0 + (sold[1] or 0), state.coins .. " = " .. coins0 .. " + " .. tostring(sold[1]))
	check("mochila vacía en el State", state.backpackCount == 0)

	-- Mochila vacía: Sell repetido, el aviso no se repite
	table.clear(notes)
	for _ = 1, 5 do
		remotes.Request:InvokeServer("Sell")
	end
	task.wait(0.3)
	check("mochila vacía: aviso como mucho una vez", count(notes, "vac") <= 1, count(notes, "vac") .. " avisos")

	-- Tutorial completo (solo cuenta nueva): vender hasta 60 monedas, comprar taladro y estrenarlo
	if fresh then
		for _ = 1, 12 do
			if state.coins >= 60 then
				break
			end
			for _ = 1, 3 do
				breakOne()
			end
			root.CFrame = CFrame.new(sp.Position + Vector3.new(0, 3, 6))
			task.wait(0.4)
			remotes.Request:InvokeServer("Sell")
			task.wait(0.4)
		end
		check("llega a 60 monedas", state.coins >= 60, state.coins)
		remotes.Request:InvokeServer("Drill")
		task.wait(0.5)
		breakOne()
		task.wait(1)
		local final = tutAsk:InvokeServer("get")
		check("tutorial terminado", final and final.status == "done", final and (tostring(final.status) .. "/" .. tostring(final.step)))
		local seq = table.concat(steps, ">")
		local order = { "rock", "bag", "sell", "drill", "power", "done" }
		local pos, ordered = 0, true
		for _, step in steps do
			local i = table.find(order, step)
			if not i or i < pos then
				ordered = false
			end
			pos = i or pos
		end
		check("pasos en orden y sin volver atrás", ordered, seq)
	else
		info("cuenta con partida: se omite el tutorial completo (desactiva API Services para empezar de cero)")
	end
end)

for _, c in conns do
	c:Disconnect()
end
root.CFrame = home
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
return table.concat(out, "\n")
