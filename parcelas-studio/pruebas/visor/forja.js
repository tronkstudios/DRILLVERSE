// node forja.js salida.png : todas las piezas de la forja, una al lado de otra (y su reserva)
const D = require('./dibujar'), escena = require('./escena');
const r = escena(`
local Forja = VISOR.require(VISOR.nodo("shared/Mecha/MecaForja"))
local t = os.clock()
Forja.publicar()
print(string.format("tallar todo: %.2f s", os.clock() - t))
local nombres = {}
for n in Forja.FORMAS do table.insert(nombres, n) end
table.sort(nombres)
for i, n in nombres do
	local molde = game:GetService("ReplicatedStorage").PiezasMeca:FindFirstChild(n)
	print(n, molde and tostring(molde.Size) or "SIN TALLAR", molde and #rawget(molde, "_malla") or 0)
	local m = Instance.new("Model")
	local p = Forja.pieza(n, Vector3.new(4, 4, n == "ojo" and 1 or n == "hoja" and 1.2 or n == "estrella" and 1.4 or 4), CFrame.new(0, 0, 0))
	p.Color = Color3.fromRGB(205, 32, 42) p.Parent = m
	for _, l in VISOR.volcar(m) do print("@P " .. n .. "\\t" .. l) end
end
`); console.log(r.log.join('\n'), r.err.slice(0, 3000)); if (r.status) process.exit(1);
const items = Object.keys(r.groups).map(g => ({ parts: D.parse(r.groups[g]), opt: { w: 300, h: 260, eye: [5.5, 4.4, -9], at: [0, 0, 0], fov: 36, sky: [0.3, 0.34, 0.5] } }));
D.save(process.argv[2], D.sheet(items, 5));
