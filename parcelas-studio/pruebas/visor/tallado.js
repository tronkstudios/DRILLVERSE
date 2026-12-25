// node tallado.js salida.png : prueba de los sólidos del doble (un cubo con un agujero redondo y otro cortado)
const D = require('./dibujar'), escena = require('./escena');
const r = escena(`
local function parte(x, y, z, sx, sy, sz, forma, c)
	local p = Instance.new("Part") p.Size = Vector3.new(sx, sy, sz) p.CFrame = CFrame.new(x, y, z) p.Color = c or Color3.fromRGB(230, 170, 60) if forma then p.Shape = Enum.PartType[forma] end return p
end
local m = Instance.new("Model")
local a = parte(0, 2, 0, 4, 4, 4):SubtractAsync({ parte(0, 2, 0, 6, 2.4, 2.4, "Cylinder") }) a.Parent = m
local b = parte(6, 2, 0, 4, 4, 4):IntersectAsync({ parte(6, 2, 0, 5, 5, 5, "Ball") }) b.Parent = m
local c = b:Clone() c.Size = Vector3.new(2, 6, 2) c.CFrame = CFrame.new(11, 3, 0) * CFrame.Angles(0, 0.6, 0.3) c.Parent = m
print(a.Size, a.Position, b.Size)
for _, l in VISOR.volcar(m) do print("@P x\\t" .. l) end
`); console.log(r.log.join('\n'), r.err.slice(0, 2000)); const parts = D.parse(r.groups.x); D.save(process.argv[2], D.render(parts, { w: 700, h: 400, eye: [-2, 8, -16], at: [5, 2, 0], fov: 45 }));
