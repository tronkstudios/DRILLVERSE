-- 7. EL PASO A LAS MINAS PRIVADAS (CONTRATO de Robots, puntos 1 a 3): la valla de la plaza cerraba el camino al valle.
-- Quita los tramos del centro (quedan 18 studs libres) y pone un arco con «MINAS PRIVADAS», del mismo estilo que el de
-- PARCELAS. El arco va lejos de la valla, ya en el camino: la partida empieza en z 85 mirando a la plaza, con la cámara
-- por detrás, y un arco en la valla (z 99) quedaba entre la cámara y el jugador y tapaba media pantalla (josemi, punto 13).
-- Se puede repetir: lo quitado se guarda en ServerStorage.ValladoRetirado.
local V, C = Vector3.new, CFrame.new
local map = workspace.Map
local store = game.ServerStorage:FindFirstChild("ValladoRetirado") or Instance.new("Folder")
store.Name = "ValladoRetirado"
store.Parent = game.ServerStorage
local gone = 0
for _, p in store:GetChildren() do -- los postes de 9,6 vuelven a su sitio: cierran la valla por los dos lados
	if p:IsA("BasePart") and math.abs(p.Position.X) > 9 then p.Parent = map.Plaza.Valla end
end
local function middle(p: BasePart): boolean -- los tramos y postes de |x| < 9
	return math.abs(p.Position.X) < 9 and math.abs(p.Position.Z - 99) < 1.5 and p.Position.Y < 8
end
for _, group in { map.Plaza:FindFirstChild("Valla"), map:FindFirstChild("NavidadOpus") and map.NavidadOpus:FindFirstChild("Plaza") } do
	for _, p in group:GetDescendants() do
		if p:IsA("BasePart") and middle(p) and (group.Name == "Valla" or p.Name == "guirnalda" or p.Name == "luces") then
			p.Parent = store
			gone += 1
		end
	end
end

local old = map.Plaza:FindFirstChild("LetreroMinasPrivadas")
if old then old:Destroy() end
local model = map.Plaza.LetreroParcelas
local arch = Instance.new("Model")
arch.Name = "LetreroMinasPrivadas"
local posts, feet, beam, sign = {}, {}, nil, nil
for _, p in model:GetChildren() do
	if p:IsA("BasePart") then
		if p.Name == "Letrero" then sign = p elseif p.Size.X > 20 then beam = p elseif p.Size.Y > 10 then table.insert(posts, p) else table.insert(feet, p) end
	end
end
local X, Z = 11, 134 -- a 50 studs de donde se aparece
local down = RaycastParams.new()
down.RespectCanCollide = true
local GROUND = 100
for _, x in { -X, 0, X } do
	local hit = workspace:Raycast(V(x, 40, Z), V(0, -80, 0), down)
	GROUND = math.min(GROUND, if hit then hit.Position.Y else 1)
end
local function copy(p: BasePart, size: Vector3, at: Vector3): BasePart
	local q = p:Clone()
	q.Size, q.CFrame = size, C(at)
	q.Anchored = true
	q.Parent = arch
	return q
end
for i, s in { -1, 1 } do
	copy(posts[i], V(2, 18, 2), V(s * X, GROUND + 9, Z))
	copy(feet[i], V(3, 1.3, 3), V(s * X, GROUND + 0.65, Z))
end
copy(beam, V(2 * X + 4.4, 1.1, 2.4), V(0, GROUND + 18.4, Z))
local board = copy(sign, V(19, 4.2, 0.9), V(0, GROUND + 15.3, Z))
for _, t in board:GetDescendants() do
	if t:IsA("TextLabel") then
		t.Text = "MINAS PRIVADAS"
		t.TextScaled = true
	end
end
arch.Parent = map.Plaza

-- ¿Se pasa andando? El cuerpo de un avatar por tres líneas, de la plaza al valle.
local ray = RaycastParams.new()
ray.RespectCanCollide = true
local report = {}
for _, x in { -6, 0, 6 } do
	local y, z, stop = 3, 86, nil
	while z < 170 do
		local from = V(x, y + 2.2 + 2, z)
		if workspace:Blockcast(C(from), V(2, 3.6, 1), V(0, 0, 1), ray) then stop = z break end
		z += 1
		local floor = workspace:Raycast(V(x, y + 5, z), V(0, -20, 0), ray)
		if not floor then stop = z break end
		y = floor.Position.Y
	end
	table.insert(report, string.format("x %d: %s", x, if stop then "se para en z " .. stop else "libre"))
end
return string.format("retiradas %d (guardadas %d); %s", gone, #store:GetChildren(), table.concat(report, ", "))
