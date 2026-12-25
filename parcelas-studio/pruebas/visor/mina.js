// node mina.js salida.png [ids] [vista: frente|espalda] : mecas en modo mina con una figura de medida (5 studs, sentada) en vez del avatar
const D = require('./dibujar'), escena = require('./escena'); const [, , out, ids = '1,2,3,4,5,6,7,8', vista = 'frente'] = process.argv;
const r = escena(`
local Config = VISOR.require(VISOR.nodo("shared/Mecha/MechaConfig"))
local Models = VISOR.require(VISOR.nodo("shared/Mecha/MechaModels"))
local SC = { 0.38, 0.39, 0.41, 0.42, 0.43, 0.44, 0.45, 0.46 }
for _, i in { ${ids} } do
	local def = table.clone(Config.Mechas[i])
	def.abierta = true
	local s = Config.escalaMina and Config.escalaMina(i) or SC[i]
	local model = Models.mecha(def, s)
	local F = model:GetAttribute("CockpitFloor")
	local lo, hi = VISOR.limites(VISOR.partes(model))
	print(string.format("%d %s esc %.2f  ancho %.1f alto %.1f fondo %.1f (delante %.1f)  piezas %d  tarima %.1f  brazo %.1f", i, def.name, s, hi.X - lo.X, hi.Y - lo.Y, hi.Z - lo.Z, -lo.Z, #VISOR.partes(model), F, model:GetAttribute("DrillReach")))
	-- figura de medida: solo para comprobar proporciones, no sale en el juego
	local skin, shirt, pants = Color3.fromRGB(255, 205, 150), Color3.fromRGB(60, 140, 230), Color3.fromRGB(60, 60, 80)
	local H = F + 2.5
	local fig = Instance.new("Model") fig.Parent = model
	local function q(x, y, z, w, h, d, c) Models.box(fig, w, h, d, CFrame.new(x, y, z), c) end
	q(0, H + 0.1, 0, 2, 1.8, 1, shirt) q(0, H + 1.65, 0, 1.2, 1.2, 1.2, skin) q(0, H + 2.15, 0, 1.4, 0.5, 1.4, Color3.fromRGB(90, 50, 30))
	for _, k in { -1, 1 } do q(k * 0.5, H - 0.9, -0.9, 0.9, 0.9, 1.9, pants) q(k * 0.5, H - 1.7, -1.6, 0.9, 1.4, 0.8, pants) q(k * 1.4, H + 0.3, -0.5, 0.8, 0.9, 1.6, shirt) q(k * 1.45, H - 0.1, -1.3, 0.7, 0.7, 0.6, skin) end
	for _, l in VISOR.volcar(model) do print("@P " .. i .. "\\t" .. l) end
end
`);
console.log(r.log.join('\n')); if (r.status) { console.log(r.err.slice(0, 3000)); process.exit(1); }
const items = Object.keys(r.groups).map(g => { const parts = D.parse(r.groups[g]); const a = vista === 'espalda' ? Math.PI - 0.5 : -0.6, dist = 23; const at = [0, 6.2, -1]; return { parts, opt: { w: 420, h: 420, eye: [Math.sin(a) * dist, vista === 'espalda' ? 14 : 9.5, -Math.cos(a) * dist], at, fov: 40, ao: true } }; });
D.save(out, D.sheet(items, Math.min(4, items.length)));
