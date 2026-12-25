-- 8. LOS LADOS DE LAS PUERTAS (josemi, punto 12: con la zona cerrada se entraba a Setas andando por el lado de la puerta).
-- La boca de cada cueva mide 42 studs y la barrera 22. Aquí se cierran los dos lados, por detrás de los pilares para no
-- taparlos: un fondo de roca en el plano de la barrera y su vuelta hasta la pared. El paso del centro queda igual.
-- La 10 no tiene cueva: solo le falta la vuelta entre su barrera y el límite. La 1 está siempre abierta y no se toca.
-- Se puede repetir. Se prueba con mapa/probar-puertas.luau.
local V, C = Vector3.new, CFrame.new
local TALLA = game.ReplicatedStorage:WaitForChild("TallasDrillverse")
local fresh = game.ReplicatedStorage.Shared.Config.Fields:Clone()
fresh.Parent = game.ReplicatedStorage.Shared.Config
local Fields = require(fresh)
fresh:Destroy()
local map = workspace.Map
local old = map:FindFirstChild("LadosPuertas")
if old then old:Destroy() end
local group = Instance.new("Model")
group.Name = "LadosPuertas"
local n = 0
for id = 2, 12 do
	local field = Fields[id]
	local parcel = map[field.name]
	local barrier = parcel:FindFirstChild("Barrier", true) :: BasePart
	local c, f = field.center, if field.entry == "W" then -1 else 1
	local cave = map.Cuevas:FindFirstChild("Cueva_" .. id)
	local plane = (barrier.Position.X - c.X) * f - 1.2 -- un pelo por dentro de la barrera
	local wall = cave and cave.Orilla:FindFirstChild("Pared")
	local color = if wall then wall.Color else Color3.fromRGB(70, 74, 96)
	local model = Instance.new("Model")
	model.Name = "Puerta_" .. id
	local function put(class: string, size: Vector3, u: number, y: number, v: number, o): BasePart
		local p: BasePart
		if class == "Box" then
			p = Instance.new("Part")
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		else
			p = TALLA[class]:Clone();
			(p :: any).UsePartColor = true
		end
		p.Name = o.name or "Lado"
		p.Anchored, p.CanTouch, p.CastShadow = true, false, false
		p.CanCollide, p.CanQuery = o.solid ~= false, o.solid ~= false
		p.Material, p.Color, p.Transparency = Enum.Material.SmoothPlastic, o.color or color, o.tr or 0
		p.Size = size
		p.CFrame = C(c.X + u * f, c.Y + y, c.Z + v) * CFrame.Angles(0, math.rad((o.yaw or 0) * f), 0)
		p.Parent = model
		n += 1
		return p
	end
	for _, s in { -1, 1 } do
		if cave then
			put("Box", V(1.6, 26.4, 12.4), plane, 10.8, s * 17.2, {}) -- de la barrera (11) a pasada la boca (21)
			put("Box", V(75 - plane, 26.4, 1.6), (75 + plane) / 2, 10.8, s * 22.6, {}) -- la vuelta hasta la pared
			-- Roca por las dos caras, para que se lea como montaña y no como un tabique.
			put("Roca", V(5, 27, 7.5), plane + 1.2, 6.4, s * 20.4, { color = color:Lerp(Color3.new(1, 1, 1), 0.06), yaw = s * 6, name = "Relieve" })
			put("Roca", V(6, 28, 13), plane - 1, 6, s * 18.4, { color = color:Lerp(Color3.new(1, 1, 1), 0.1), yaw = -s * 5, name = "Relieve" })
		else
			put("Box", V(3.4, 34, 0.8), plane + 2.4, 15, s * 11.5, { tr = 1 })
		end
	end
	model.Parent = group
end
group.Parent = map
return "lados de puertas: " .. n .. " piezas"
