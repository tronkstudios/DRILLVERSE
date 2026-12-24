-- QA · Todos los puestos de VENDER, uno a uno, en el SERVIDOR del Play (hilo del mapa, 18-12-2026).
-- Se ejecuta desde un Script del juego (comparte GameService con él), no desde la barra de comandos.
-- Por cada pieza con Shop = "Sell" del mapa y por cada lado (E, O, S, N) a 0,6 del alcance:
--   * ¿hay sitio para estar de pie? (piezas que chocan en una caja de 2x5x2)
--   * con mochila preparada: vende una vez, cobra exactamente lo tasado y vacía la mochila
--   * segunda pulsación al instante: no cobra (mochila vacía)
-- Y una vez por puesto, lejos (alcance + 15): no vende y la mochila sigue igual.
-- Restaura monedas, mochila y posición al acabar. Una sola cuenta: Play en solitario.
local SSS = game:GetService("ServerScriptService").Server.Services
local GameService = require(SSS.GameService)
local DataService = require(SSS.DataService)
local SellLogic = require(SSS.SellLogic)
local Formulas = require(game:GetService("ReplicatedStorage").Shared.Formulas)

local player = game:GetService("Players"):GetPlayers()[1]
assert(player, "sin jugador")
local data = DataService.get(player)
assert(data, "sin datos")
local character = player.Character
local root = character:WaitForChild("HumanoidRootPart")
local home = root.CFrame
local coins0, bag0, count0 = data.coins, data.backpack, data.backpackCount

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { character }
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances = { character }

local function fill()
	data.backpack = { Piedra = { id = "Piedra", normal = 5, shiny = 1, value = 2 } }
	data.backpackCount = 6
end

local function stand(pos)
	local hit = workspace:Raycast(pos + Vector3.new(0, 25, 0), Vector3.new(0, -80, 0), params)
	local ground = hit and hit.Position.Y or pos.Y
	local feet = Vector3.new(pos.X, ground, pos.Z)
	local blocking = 0
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(feet + Vector3.new(0, 3, 0)), Vector3.new(2, 5, 2), overlap) do
		if part.CanCollide and part.Transparency < 1 then
			blocking += 1
		end
	end
	root.CFrame = CFrame.new(feet + Vector3.new(0, 3, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	return blocking == 0
end

local stalls = {}
for _, d in workspace:WaitForChild("Map"):GetDescendants() do
	if d:IsA("BasePart") and d:GetAttribute("Shop") == "Sell" then
		table.insert(stalls, d)
	end
end
table.sort(stalls, function(a, b)
	return a:GetFullName() < b:GetFullName()
end)

local SIDES = { E = Vector3.new(1, 0, 0), O = Vector3.new(-1, 0, 0), S = Vector3.new(0, 0, 1), N = Vector3.new(0, 0, -1) }
local lines, fails, sold, blocked = {}, 0, 0, 0
for i, stall in stalls do
	local prompt = stall:FindFirstChildOfClass("ProximityPrompt")
	local reach = prompt and prompt.MaxActivationDistance or math.max(stall.Size.X, stall.Size.Z) / 2 + 4
	local cells = {}
	for _, side in { "E", "O", "S", "N" } do
		local free = stand(stall.Position + SIDES[side] * reach * 0.6)
		task.wait(0.27) -- intervalo mínimo entre ventas (0,25 s)
		fill()
		local expected = SellLogic.appraise(data.backpack, Formulas.SHINY_MULTIPLIER)
		local before = data.coins
		local ok, paid = GameService.sell(player)
		local again, why = GameService.sell(player)
		local good = ok == true and paid == expected and data.coins - before == expected and data.backpackCount == 0
			and next(data.backpack) == nil and again == false
		if good then
			sold += 1
		end
		if not free then
			blocked += 1
		end
		if not good then
			fails += 1
		end
		table.insert(cells, string.format("%s:%s%s", side, if good then "ok" else ("FALLA(" .. tostring(paid) .. "/" .. tostring(why) .. ")"), if free then "" else "*"))
	end
	-- lejos: no vende y la mochila sigue
	stand(stall.Position + Vector3.new(reach + 15, 0, 0))
	task.wait(0.27)
	fill()
	local okFar, whyFar = GameService.sell(player)
	local farGood = okFar == false and whyFar == "far" and data.backpackCount == 6
	if not farGood then
		fails += 1
	end
	local p = stall.Position
	table.insert(lines, string.format("%2d %-46s (%4.0f,%3.0f,%4.0f) aviso %s %s · %s · lejos %s",
		i, stall:GetFullName():gsub("^Workspace%.Map%.", ""):sub(1, 46), p.X, p.Y, p.Z,
		prompt and (prompt.Enabled and "sí" or "APAGADO") or "pisar", prompt and string.format("%.0f", reach) or "",
		table.concat(cells, " "), if farGood then "ok" else ("FALLA " .. tostring(whyFar))))
	if i % 6 == 0 then
		task.wait()
	end
end

data.coins, data.backpack, data.backpackCount = coins0, bag0, count0
root.CFrame = home
GameService.syncNow(player)
return string.format("%d puestos · %d ventas buenas de %d · %d fallos · %d lados sin sitio (*)\n%s",
	#stalls, sold, #stalls * 4, fails, blocked, table.concat(lines, "\n"))
