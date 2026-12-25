// node modelos.js salida.png [ids] [frente|lado|espalda|cara] [piloto|casco] [postura] [t]
// Los mecas de mina de MecaModelos. "piloto" pone una figura de medida (R15 sentado, 5 studs): solo para comprobar proporciones.
const D = require('./dibujar'), escena = require('./escena');
const [, , out, ids = '1,2,3,4,5,6,7,8', vista = 'frente', quien = 'casco', postura = '', t = '1'] = process.argv;
const r = escena(`
local Forja = VISOR.require(VISOR.nodo("shared/Mecha/MecaForja"))
local Broca = VISOR.require(VISOR.nodo("shared/BrocaHelicoidal"))
Forja.publicar() Broca.publicar()
local Modelos = VISOR.require(VISOR.nodo("shared/Mecha/MecaModelos"))
local Models = VISOR.require(VISOR.nodo("shared/Mecha/MechaModels"))
for _, i in { ${ids} } do
	local model = Modelos.construir(i, { casco = ${quien !== 'piloto'} })
	local lo, hi = VISOR.limites(VISOR.partes(model))
	local n, vis = 0, 0
	for _, p in VISOR.partes(model) do n += 1 if p.Transparency < 1 then vis += 1 end end
	print(string.format("%s %s ancho %.1f (%.1f a %.1f) alto %.1f fondo %.1f (delante %.1f) piezas %d visibles %d", tostring(i), model.Name, hi.X - lo.X, lo.X, hi.X, hi.Y - lo.Y, hi.Z - lo.Z, -lo.Z, n, vis))
	if "${postura}" ~= "" then Modelos.postura(model, "${postura}", ${t}, true) end
	if ${quien === 'piloto'} then
		local skin, shirt, pants = Color3.fromRGB(255, 205, 150), Color3.fromRGB(60, 140, 230), Color3.fromRGB(60, 60, 80)
		local H = model:GetAttribute("PilotoY")
		local fig = Instance.new("Model") fig.Parent = model
		local function q(x, y, z, w, h, d, c) Models.box(fig, w, h, d, CFrame.new(x, y, z), c) end
		q(0, H + 0.1, 0, 2, 1.8, 1, shirt) q(0, H + 1.65, 0, 1.2, 1.2, 1.2, skin) q(0, H + 2.15, 0, 1.4, 0.5, 1.4, Color3.fromRGB(90, 50, 30))
		for _, k in { -1, 1 } do q(k * 0.5, H - 0.9, -0.9, 0.9, 0.9, 1.9, pants) q(k * 1.4, H + 0.3, -0.5, 0.8, 0.9, 1.6, shirt) q(k * 1.45, H - 0.1, -1.3, 0.7, 0.7, 0.6, skin) end
	end
	for _, l in VISOR.volcar(model) do print("@P " .. tostring(i) .. "\\t" .. l) end
end
`);
console.log(r.log.join('\n')); if (r.status || r.err) { console.log(r.err.slice(0, 3000)); if (r.status) process.exit(1); }
const V = { frente: [-0.55, 8.5, 24], lado: [-1.35, 8, 24], espalda: [Math.PI - 0.5, 13, 24], cara: [-0.12, 8, 24], otro: [0.6, 8.5, 24] }[vista];
const items = Object.keys(r.groups).map(g => { const parts = D.parse(r.groups[g]); const [a, y, dist] = V; const at = [0, 5.6, -1]; return { parts, opt: { w: 480, h: 480, eye: [Math.sin(a) * dist, y, -Math.cos(a) * dist], at, fov: 38, ao: true } }; });
D.save(out, D.sheet(items, Math.min(4, items.length)));
