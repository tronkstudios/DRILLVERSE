// node hangar.js salida.png [vistas] [meca] [lugar.rbxl] : el hangar de mecas (HangarMecas.luau) dibujado sin Studio.
// vistas (separadas por comas; se juntan en una hoja): ver VISTAS. "noche:" delante de una vista la dibuja de noche.
// meca = 1 a 8 (el que se enseña en la plataforma; 0 = vacía). Con un .rbxl al final, se ve dentro del mapa de verdad.
// node hangar.js --generador : copia el módulo dentro de entregas/mecas-2512/generador/hangar.luau.
// La figura gris de 5 studs es solo para comparar tamaños: no está en el juego.
const D = require('./dibujar'), escena = require('./escena'), path = require('path');
if (process.argv[2] === '--generador') {
	// Pone al día el generador que se pega en Studio: dentro lleva una copia exacta del módulo.
	const fs = require('fs'), G = path.join(__dirname, '../../../entregas/mecas-2512/generador/hangar.luau');
	const modulo = fs.readFileSync(path.join(__dirname, '../../src/server/Server/Services/HangarMecas.luau'), 'utf8').replace(/\r\n/g, '\n');
	const antes = fs.readFileSync(G, 'utf8').replace(/\r\n/g, '\n');
	const a = antes.indexOf('--<<MODULO\n'), b = antes.indexOf('--MODULO>>');
	if (a < 0 || b < a) throw new Error('faltan las marcas en ' + G);
	fs.writeFileSync(G, antes.slice(0, a) + '--<<MODULO\n' + modulo + antes.slice(b));
	console.log('generador al día:', G);
	process.exit(0);
}
const [, , out, vistas = 'plaza', meca = '3', lugar = ''] = process.argv;
const r = escena(`
local RS = game:GetService("ReplicatedStorage")
local Hangar = VISOR.require(VISOR.nodo("server/Services/HangarMecas"))
local m = Hangar.construir(workspace, Hangar.SITIO)
local s = Hangar.SITIO
print("@S " .. table.concat({ s:GetComponents() }, " "))
local lo, hi = VISOR.limites(VISOR.partes(m))
print("piezas", m:GetAttribute("Piezas"))
local por = {}
for _, g in m:GetChildren() do
	local n = if g:IsA("BasePart") then 1 else 0
	for _, d in g:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
	por[g.Name] = (por[g.Name] or 0) + n
end
local lista = {}
for k, n in por do table.insert(lista, k .. " " .. n) end
table.sort(lista) print(table.concat(lista, ", "))
local luces = 0
for _, d in m:GetDescendants() do if d:IsA("Light") then
	luces += 1
	local p = d.Parent.Position
	print(string.format("@L %.2f %.2f %.2f %.2f %.2f %.3f %.3f %.3f", p.X, p.Y, p.Z, d.Range, d.Brightness, d.Color.R, d.Color.G, d.Color.B))
end end
print("luces", luces)
for _, l in VISOR.volcar(m) do print("@P hangar\\t" .. l) end
if ${meca} > 0 then
	local Modelos = VISOR.require(VISOR.nodo("shared/Mecha/MecaModelos"))
	local meca = Modelos.construir(${meca})
	meca:PivotTo(s * CFrame.new(0, 1, 0.5))
	for _, l in VISOR.volcar(meca) do print("@P meca\\t" .. l) end
end
local fig = Instance.new("Model")
local function q(x, y, z, w, h, d) local p = Instance.new("Part") p.Size = Vector3.new(w, h, d) p.CFrame = s * CFrame.new(x, y, z) p.Color = Color3.fromRGB(150, 150, 160) p.Parent = fig end
for _, f in { { -8.6, 0.4, -13.4 }, { 3, 0.2, -25 } } do
	q(f[1], f[2] + 3, f[3], 2, 2, 1) q(f[1], f[2] + 4.55, f[3], 1.1, 1.1, 1.1) q(f[1] - 0.5, f[2] + 1, f[3], 0.9, 2, 1) q(f[1] + 0.5, f[2] + 1, f[3], 0.9, 2, 1) q(f[1] - 1.5, f[2] + 3, f[3], 0.9, 2, 1) q(f[1] + 1.5, f[2] + 3, f[3], 0.9, 2, 1)
end
for _, l in VISOR.volcar(fig) do print("@P figura\\t" .. l) end
`);
let S = null; const luces = [];
for (const l of r.log) { if (l.startsWith('@S ')) S = l.slice(3).trim().split(' ').map(Number); else if (l.startsWith('@L ')) { const v = l.slice(3).split(' ').map(Number); luces.push({ p: v.slice(0, 3), r: v[3] * 0.8, k: v[4] * 0.9, c: v.slice(5) }); } else console.log(l); }
if (r.err) console.log(r.err.slice(0, 3000)); if (r.status || !S) process.exit(1);
const W = ([x, y, z]) => [0, 1, 2].map(i => S[i] + S[3 + i * 3] * x + S[4 + i * 3] * y + S[5 + i * 3] * z);
// [ojo, mira, fov], en coordenadas del edificio (-Z = delante)
const VISTAS = {
	plaza: [[-6, 5, -62], [0, 15, -8], 52], lejos: [[10, 6, -100], [0, 14, 0], 40], cerca: [[-9, 5, -38], [0, 15, -10], 72], puerta: [[3, 5.4, -30], [-1, 9, 4], 66],
	dentro: [[4, 6, -15.5], [-2, 8.4, 9], 78], consola: [[-3.4, 6.2, -20], [-10.4, 5, -6], 60], tablon: [[-8, 6, -13.5], [-13, 8, 16], 60], pintura: [[3, 6.4, -13], [16, 5, -1], 66],
	fondo: [[-3, 9, 14.5], [1, 9, -16], 82], arriba: [[-44, 58, -52], [0, 8, 0], 46], detras: [[-34, 16, 50], [0, 12, 4], 52], lado: [[62, 9, -34], [0, 13, -2], 48],
	cara: [[0, 20, -48], [0, 25, -14], 46], cenital: [[0, 90, -0.1], [0, 0, 0], 36], brazos: [[9, 7, -10], [2, 7, 8], 66], esquina: [[-4, 6.4, 3.5], [18, 5, 8], 70], estante: [[-7, 6, -4], [-19, 5, -2], 74],
};
let base = [...D.parse(r.groups.hangar), ...(r.groups.meca ? D.parse(r.groups.meca) : []), ...D.parse(r.groups.figura)];
if (lugar) { const c = W([0, 0, 0]); base = base.concat(require('./lugar')(path.resolve(lugar)).parts.filter(p => Math.hypot(p.m[0] - c[0], p.m[2] - c[2]) < 260 && p.m[1] > -30)); }
else base.push(...D.parse(r.groups.suelo || []));
const lista = vistas.split(','), ancho = lista.length > 1 ? 800 : 1200, alto = lista.length > 1 ? 560 : 800;
const items = lista.map(v => {
	const noche = v.startsWith('noche:'), [ojo, mira, fov] = VISTAS[v.replace('noche:', '')];
	const opt = { w: ancho, h: alto, eye: W(ojo), at: W(mira), fov, ao: true };
	if (noche) Object.assign(opt, { sky: [0.05, 0.06, 0.14], amb: 0.3, sunK: 0.12, lights: luces, bloom: true });
	return { parts: base, opt };
});
D.save(out, lista.length > 1 ? D.sheet(items, 2) : D.render(items[0].parts, items[0].opt));
