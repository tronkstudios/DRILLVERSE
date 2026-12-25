-- La urna a la espalda: quién la lleva, cuántas se montan a la vez, que siga al cuerpo sin estorbar y que se quite
-- cuando toca (vehículo, meca, caído, sin pieza o fuera del servidor). Modelos de verdad (VitrinaModelo).
local V = Vector3.new
local function torso(character)
	local part = Instance.new("Part", character)
	part.Name = "UpperTorso"
	part.Size = V(2, 1.6, 1)
	part.CFrame = character.HumanoidRootPart.CFrame
	character.Humanoid.Health = 100
	return part
end
local function luce(player, id, variante, peana)
	player:SetAttribute("VitrinaPeana", peana or 1)
	player:SetAttribute("VitrinaVariante", variante or "normal")
	player:SetAttribute("VitrinaPieza", id)
end
local function urna(player)
	local found, n = nil, 0
	for _, d in player.Character and player.Character:GetChildren() or {} do
		if d.Name == "Vitrina" then found = d n += 1 end
	end
	return found, n
end
local function world(touch)
	local W = H.client({ position = V(0, 3, 0) })
	W.STUBS["client/Controllers/HudLayout"] = { profile = function() return { touch = touch == true } end }
	torso(W.player.Character)
	W.vitrina = W.require("client/Controllers/VitrinaController")
	W.vitrina.start()
	-- Otro jugador a tantos studs, ya con cuerpo.
	W.otros = {}
	function W.otro(at, id)
		local p = Instance.new("Player")
		p.Name = "Otro" .. (#W.otros + 1)
		rawset(p, "UserId", 100 + #W.otros)
		p.Parent = W.Players
		torso(W.giveCharacter(p, V(at, 3, 0)))
		table.insert(W.otros, p)
		if id then luce(p, id) end
		return p
	end
	function W.cuantas()
		local n = if urna(W.player) then 1 else 0
		for _, p in W.otros do n += if urna(p) then 1 else 0 end
		return n
	end
	return W
end
local function mueve(p, x)
	for _, part in p.Character:GetChildren() do
		if part:IsA("BasePart") then part.CFrame = CFrame.new(x, 3, 0) end
	end
end

H.case("sin nada elegido no se monta nada", function()
	local W = world()
	W.otro(10)
	H.run(2)
	H.eq(W.cuantas(), 0)
end)

H.case("la tuya: a la espalda, pegada al cuerpo y sin estorbar", function()
	local W = world()
	luce(W.player, "Oro", "brillante", 3)
	H.run(1.2)
	local model, n = urna(W.player)
	H.eq(n, 1, "una sola")
	local cuerpo, piezas = W.player.Character.UpperTorso, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			piezas += 1
			H.eq(part.Anchored, false, "suelta") H.eq(part.Massless, true, "sin peso")
			H.eq(part.CanCollide, false, "no choca") H.eq(part.CanTouch, false, "no toca") H.eq(part.CanQuery, false, "no tapa lo que señalas") H.eq(part.CastShadow, false, "sin sombra")
			local at = cuerpo.CFrame:PointToObjectSpace(part.Position)
			H.truthy(at.Z > 0.5 and at.Z < 2 and math.abs(at.X) < 1 and at.Y > -1.2 and at.Y < 1.6, string.format("detrás del cuerpo: %.2f, %.2f, %.2f", at.X, at.Y, at.Z))
			local weld = part:FindFirstChildOfClass("Weld")
			H.truthy(weld and weld.Part0 == cuerpo and weld.Part1 == part, "soldada al torso")
			H.near((cuerpo.CFrame * weld.C0).Position.Z, part.Position.Z, 0.001, "y en su sitio")
		end
	end
	H.truthy(piezas >= 5 and piezas <= 11, "piezas: " .. piezas)
end)

H.case("cambiar de pieza, de variante o de base la cambia; guardarla la quita", function()
	local W = world()
	luce(W.player, "Oro")
	H.run(1.2)
	local primera = urna(W.player)
	for _, cambio in { { "Cobre", "normal", 1 }, { "Cobre", "honda", 1 }, { "Cobre", "honda", 2 } } do
		luce(W.player, table.unpack(cambio))
		H.run(1.2)
		local ahora, n = urna(W.player)
		H.eq(n, 1, "una sola")
		H.truthy(ahora ~= primera, "cambia con " .. table.concat(cambio, " "))
		primera = ahora
	end
	H.run(3)
	H.eq(urna(W.player), primera, "si nada cambia, no se vuelve a montar")
	W.player:SetAttribute("VitrinaPieza", nil)
	H.run(1.2)
	H.eq(urna(W.player), nil, "guardada")
end)

H.case("con mucha gente solo se montan las 6 más cercanas, 4 en móvil, y la tuya siempre", function()
	for _, caso in { { false, 6 }, { true, 4 } } do
		local W = world(caso[1])
		luce(W.player, "Oro")
		for i = 1, 14 do W.otro(4 + i * 3, "Cobre") end
		H.run(0.7)
		H.truthy(W.cuantas() <= 4, "poco a poco: " .. W.cuantas())
		H.run(5)
		H.eq(W.cuantas(), caso[2])
		H.truthy(urna(W.player) ~= nil, "la tuya")
		for i = 1, 14 do H.eq(urna(W.otros[i]) ~= nil, i < caso[2], "vecino " .. i) end
	end
end)

H.case("lejos no se monta, y en el borde no va y viene", function()
	local W = world()
	local p = W.otro(75, "Oro")
	H.run(2)
	H.eq(urna(p), nil, "a 75 studs")
	mueve(p, 65)
	H.run(1.2)
	local model = urna(p)
	H.truthy(model, "a 65 studs")
	for _ = 1, 4 do
		mueve(p, 75) H.run(1.2) mueve(p, 66) H.run(1.2)
	end
	H.eq(urna(p), model, "entrando y saliendo un poco sigue la misma")
	mueve(p, 95)
	H.run(1.2)
	H.eq(urna(p), nil, "a 95 studs")
end)

H.case("en vehículo, meca, asiento o caído se quita, y luego vuelve", function()
	local W = world()
	local p = W.otro(10, "Oro")
	H.run(1.2)
	H.truthy(urna(p), "antes")
	local c = p.Character
	for nombre, par in {
		vagoneta = { function() c:SetAttribute("Riding", true) end, function() c:SetAttribute("Riding", nil) end },
		tren = { function() c:SetAttribute("OnRails", true) end, function() c:SetAttribute("OnRails", nil) end },
		meca = { function() p:SetAttribute("MecaMontado", 2) end, function() p:SetAttribute("MecaMontado", nil) end },
		cabina = { function() c.Humanoid.PlatformStand = true end, function() c.Humanoid.PlatformStand = false end },
		asiento = { function() c.Humanoid.Sit = true end, function() c.Humanoid.Sit = false end },
		caido = { function() c.Humanoid.Health = 0 end, function() c.Humanoid.Health = 100 end },
	} do
		par[1]() H.run(1.2)
		H.eq(urna(p), nil, nombre .. ": fuera")
		par[2]() H.run(1.2)
		H.truthy(urna(p), nombre .. ": vuelve")
	end
	luce(W.player, "Cobre")
	W.player:SetAttribute("ConMecha", true)
	H.run(1.2)
	H.eq(urna(W.player), nil, "tu meca de combate")
end)

H.case("al reaparecer se pone en el cuerpo nuevo; quien se va no deja nada", function()
	local W = world()
	local p = W.otro(10, "Oro")
	H.run(1.2)
	local vieja = urna(p)
	p.Character:Destroy()
	torso(W.giveCharacter(p, V(12, 3, 0)))
	H.run(1.2)
	local model, n = urna(p)
	H.truthy(model and n == 1 and model ~= vieja, "en el nuevo")
	local c = p.Character
	W.removePlayer(p)
	H.run(1.2)
	for _, d in c:GetChildren() do H.truthy(d.Name ~= "Vitrina", "sin restos") end
end)

H.case("una pieza que no existe no rompe a las demás", function()
	local W = world()
	W.otro(8, "Esto no existe")
	local p = W.otro(10, "Oro")
	H.run(2)
	H.truthy(urna(p), "la buena sale")
	H.eq(urna(W.otros[1]), nil, "la mala no")
end)

H.finish("Vitrina")
