-- 5. EL ARCO DE PARCELAS, a la medida de un meca: el paso sube de 9 a 13 studs (los mecas miden 11).
-- Se puede repetir: apunta la subida en el propio letrero y no la suma dos veces.
local SUBE = 4
local map = workspace.Map
local arco = map.Plaza.LetreroParcelas
local ya = arco:GetAttribute("Subido") or 0
local dy = SUBE - ya
if dy == 0 then
	return "arco: ya estaba a su altura"
end
local function cerca(p: BasePart): boolean
	return math.abs(p.Position.X - 4) < 18 and math.abs(p.Position.Z + 84) < 3.5 and p.Position.Y > 9 and p.Position.Y < 30
end
local movidas = 0
for _, grupo in { arco, map.MapaOpus.Plaza, map.NavidadOpus.Plaza } do
	for _, p in grupo:GetDescendants() do
		if p:IsA("BasePart") and cerca(p) then
			if p.Size.Y > 12 then -- los dos postes crecen; el pie se queda donde está
				p.Size += Vector3.new(0, dy, 0)
				p.CFrame += Vector3.new(0, dy / 2, 0)
			else
				p.CFrame += Vector3.new(0, dy, 0)
			end
			movidas += 1
		end
	end
end
arco:SetAttribute("Subido", SUBE)
return string.format("arco: %d piezas, %d studs más de paso", movidas, dy)
