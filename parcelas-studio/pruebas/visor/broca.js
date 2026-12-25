// node broca.js salida.png : la broca helicoidal tallada, de lado, de frente, girada, zurda y la de reserva
const D = require('./dibujar'), escena = require('./escena');
const r = escena(`
local Broca = VISOR.require(VISOR.nodo("shared/BrocaHelicoidal"))
local rgb = Color3.fromRGB
local C = { cuerpo = rgb(255, 190, 60), helice = rgb(96, 52, 24), punta = rgb(255, 232, 170), aro = rgb(255, 205, 90) }
local function saca(nombre, giro, opciones, colores)
	local m = Instance.new("Model")
	local p = Broca.poner(m, CFrame.new(0, 0, 2.5) * CFrame.Angles(0, 0, giro), 5, 2.7, colores or C, opciones)
	for _, l in VISOR.volcar(m) do print("@P " .. nombre .. "\\t" .. l) end
	return p
end
saca("reserva", 0)
local t = os.clock()
print("publicar", Broca.publicar(), string.format("%.2f s", os.clock() - t))
for _, p in game:GetService("ReplicatedStorage").BrocasTalladas:GetChildren() do print(p.Name, p.Size, p.CFrame.Position, #rawget(p, "_malla"), "triángulos") end
local piezas = saca("a", 0)
print(#piezas, "piezas")
saca("b", math.pi / 2) saca("c", math.pi) saca("zurda", 0, { zurda = true })
saca("neon", 0.6, { neon = true }, { cuerpo = rgb(200, 210, 225), helice = rgb(80, 230, 255), punta = rgb(255, 255, 255), aro = rgb(40, 60, 140) })
`); console.log(r.log.join('\n'), r.err.slice(0, 3000)); if (r.status) process.exit(1);
const items = ['a', 'b', 'c', 'zurda', 'neon', 'reserva'].map(g => ({ parts: D.parse(r.groups[g]), opt: { w: 460, h: 330, eye: [9, 3.4, -4.6], at: [0, -0.1, -0.1], fov: 34, sky: [0.25, 0.3, 0.45] } }));
items.push({ parts: items[0].parts, opt: Object.assign({}, items[0].opt, { eye: [2.2, 1.8, -10], fov: 28 }) }, { parts: items[0].parts, opt: Object.assign({}, items[0].opt, { eye: [10, 0, 0] }) });
D.save(process.argv[2], D.sheet(items, 4));
