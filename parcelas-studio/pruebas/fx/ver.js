// node pruebas/fx/ver.js <escena> <salida.png>  -> SIMULACIÓN dibujada de los efectos con el código real de src/.
// No es Roblox: el motor de partículas está imitado (velocidad, freno, gravedad, tallas, colores y mezcla). Sirve
// para juzgar composición, tamaños y tiempos antes de Studio; el resultado final se mira en Play.
const fs = require('fs'), path = require('path'), { ejecuta, rd, H } = require('./correr_fx.js'), D = require('./dibujar.js'), { dds } = require('./dds.js');
const base = process.env.LOCALAPPDATA.replace(/\\/g, '/') + '/Roblox/Versions';
const DIR = (function busca(d, n) { for (const x of fs.readdirSync(d, { withFileTypes: true })) if (x.isDirectory()) { const p = d + '/' + x.name; if (x.name === 'particles') return p; if (n < 6) { const r = busca(p, n + 1); if (r) return r; } } return null; })(base, 0);
const TEX = {}; const tex = ruta => { const n = String(ruta || '').split('/').pop(); if (!n) return null; if (!(n in TEX)) { const f = DIR + '/' + n; TEX[n] = fs.existsSync(f) ? dds(f) : null; } return TEX[n]; };
let semilla = 7; const rnd = () => (semilla = semilla * 48271 % 2147483647) / 2147483647;
const curva = (pares, u) => { for (let i = 2; i < pares.length; i += 2) if (u <= pares[i]) { const a = pares[i - 2], b = pares[i], t = b > a ? (u - a) / (b - a) : 1; return pares[i - 1] + (pares[i + 1] - pares[i - 1]) * t; } return pares[pares.length - 1]; };
const add = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k], mul = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
const cruz = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], norma = a => { const l = Math.hypot(...a) || 1; return mul(a, 1 / l); };
const PREVIO = `
FX.pone("client/Combat/VFX", { shake = function() end })
FX.pide("client/Controllers/Effects").start() FX.pide("client/Controllers/Fx").start() FX.avanza(8)
local Paleta = FX.pide("client/Controllers/FxPaleta")
local function lista(t) local o = {} for _, v in t do table.insert(o, tostring(v)) end return "[" .. table.concat(o, ",") .. "]" end
for n, c in Paleta.CAPAS do print("@C " .. n .. "\\t" .. table.concat({ '{"tex":"' .. c.Texture .. '","tam":' .. lista(c.tamano) .. ',"alfa":' .. lista(c.alfa) .. ',"vida":' .. lista(c.vida) .. ',"ritmo":' .. lista(c.ritmo), '"abre":' .. c.abre, '"nace":' .. (c.nace or 0), '"e":' .. (c.LightEmission or 0), '"li":' .. (c.LightInfluence or 0), '"k":' .. (c.Brightness or 1), '"drag":' .. (c.Drag or 0), '"z":' .. (c.ZOffset or 0), '"g":' .. lista(c.Acceleration and { c.Acceleration.X, c.Acceleration.Y, c.Acceleration.Z } or { 0, 0, 0 }), '"traza":' .. tostring(c.traza == true), '"plana":' .. tostring(c.plana == true), '"vueltas":' .. tostring(c.vueltas == true), '"giro":' .. (c.giro or 0), '"aplasta":' .. lista(c.aplasta or {}) }, ",") .. "}") end
local vista, FOTO = 0, 0
-- foto(nombre): guarda lo que hay en pantalla ahora mismo.
local function foto(nombre)
	FOTO += 1
	print(string.format("@F %d\\t%s\\t%.5f\\t%d", FOTO, nombre, FX.ahora(), #FX.emitidas))
	for _, p in VISOR.volcar(workspace, function(p) return p.Position.Y < 500 and not p:IsDescendantOf(FX.jugador.Character) end) do print("@P " .. FOTO .. "\\t" .. p) end
	for _, h in workspace.Terrain:GetDescendants() do
		if h.ClassName == "Beam" and h.Enabled and (h.Width0 or 0) + (h.Width1 or 0) > 0.001 then
			local a, b = h.Attachment0.WorldPosition, h.Attachment1.WorldPosition
			local c, c2 = h.Color[1], h.Color[2] or h.Color[1]
			local t = h.Transparency[1] if type(t) ~= "number" then t = 0 end
			print(string.format("@B %d\\t%.4f\\t%.4f\\t%.4f\\t%.4f\\t%.4f\\t%.4f\\t%.4f\\t%.4f\\t%s\\t%s\\t%.3f\\t%.3f\\t%.3f\\t%.3f\\t%s", FOTO, a.X, a.Y, a.Z, b.X, b.Y, b.Z, h.Width0, h.Width1, c:ToHex(), c2:ToHex(), t, h.LightEmission or 0, h.Brightness or 1, h.ZOffset or 0, h.Texture or ""))
		end
	end
end
local function suelta()
	for i, e in FX.emitidas do
		local c1, c2 = e.color[1], e.color[2] or e.color[1]
		local x, y, z, a, b, c, d, ee, f, g, h, k = e.cf:GetComponents()
		print(string.format("@E %d\\t%s\\t%.5f\\t%d\\t%.4f\\t%.4f\\t%.4f\\t%.4f\\t%.4f\\t%.4f\\t%s\\t%s\\t%.3f\\t%.3f\\t%.1f\\t%.4f", i, e.capa, e.t, e.n, x, y, z, -c, -f, -k, c1:ToHex(), c2:ToHex(), e.ritmo[1], e.ritmo[2], e.abre.X, e.talla[1][2] and e.talla[1][2][2] or 1))
	end
end
`;
module.exports = function (escena, opt = {}) {
	const r = ejecuta(PREVIO + escena + '\nsuelta()\n'); if (r.stderr.trim()) console.log(r.stderr.trim().split('\n').slice(0, 12).join('\n'));
	const capas = {}, fotos = [], emi = []; const hex = c => [0, 2, 4].map(i => parseInt(c.slice(i, i + 2), 16) / 255);
	for (const l0 of r.stdout.split('\n')) { const l = l0.replace(/\r$/, '');
		if (l.startsWith('@M ')) { const i = l.indexOf('\t'); D.malla(l.slice(3, i), l.slice(i + 1).trim().split(' ').map(Number)); }
		else if (l.startsWith('@C ')) { const [n, j] = l.slice(3).split('\t'); capas[n] = JSON.parse(j); }
		else if (l.startsWith('@F ')) { const [n, nombre, t, m] = l.slice(3).split('\t'); fotos[+n] = { nombre, t: +t, m: +m, partes: [], haces: [] }; }
		else if (l.startsWith('@P ')) { const i = l.indexOf('\t'); fotos[+l.slice(3, i)].partes.push(l.slice(i + 1)); }
		else if (l.startsWith('@B ')) { const a = l.slice(3).split('\t'); fotos[+a[0]].haces.push(a); }
		else if (l.startsWith('@E ')) { const a = l.slice(3).split('\t'); emi.push({ i: +a[0], capa: a[1], t: +a[2], n: +a[3], p: a.slice(4, 7).map(Number), d: a.slice(7, 10).map(Number), c1: hex(a[10]), c2: hex(a[11]), v: [+a[12], +a[13]], abre: +a[14], s1: +a[15] }); }
		else if (l.trim() && !l.startsWith('@FIN')) console.log(l); }
	// Partículas con su azar fijado al nacer.
	const puntos = []; for (const e of emi) { const c = capas[e.capa]; const talla = c.tam[3] ? e.s1 / c.tam[3] : 1; const d = norma(e.d), u = norma(Math.abs(d[1]) > 0.95 ? cruz([1, 0, 0], d) : cruz([0, 1, 0], d)), w = cruz(d, u);
		for (let k = 0; k < e.n; k++) { const ax = (rnd() * 2 - 1) * e.abre * Math.PI / 180, ay = (rnd() * 2 - 1) * e.abre * Math.PI / 180; let v = add(add(mul(d, Math.cos(ax) * Math.cos(ay)), u, Math.sin(ax)), w, Math.sin(ay) * Math.cos(ax)); v = mul(norma(v), e.v[0] + (e.v[1] - e.v[0]) * rnd()); puntos.push({ e, c, talla, v, vida: c.vida[0] + (c.vida[1] - c.vida[0]) * rnd(), rot: c.vueltas ? rnd() * 6.28 : c.traza || c.plana ? 0 : c.giro ? (rnd() - 0.5) * 0.76 : 0, gir: c.giro * (rnd() * 2 - 1) * Math.PI / 180 }); } }
	const salida = [];
	for (const f of fotos) { if (!f) continue; const cam = (opt.camara && opt.camara(f)) || opt.cam; const eye = cam.eye, mira = norma(add(cam.at, eye, -1)), R = norma(cruz(mira, [0, 1, 0])), U = cruz(R, mira); const S = [];
		for (const q of puntos) { const s = f.t - q.e.t + 0.012; if (s < 0 || s > q.vida || q.e.i > f.m) continue; const c = q.c, u = s / q.vida, L = Math.LN2 * c.drag; const fr = L > 0 ? (1 - Math.exp(-L * s)) / L : s, vr = L > 0 ? Math.exp(-L * s) : 1;
			const p = [0, 1, 2].map(i => q.e.p[i] + q.v[i] * fr + c.g[i] * s * s / 2), vel = [0, 1, 2].map(i => q.v[i] * vr + c.g[i] * s); const tam = curva(c.tam, u) * q.talla / 2; if (tam <= 0.001) continue;
			let x, y; if (c.plana) { const n = norma(q.e.d); x = norma(Math.abs(n[1]) > 0.95 ? [1, 0, 0] : cruz([0, 1, 0], n)); y = cruz(n, x); const g = q.gir * s; const x2 = add(mul(x, Math.cos(g)), y, Math.sin(g)), y2 = add(mul(y, Math.cos(g)), x, -Math.sin(g)); x = mul(x2, tam); y = mul(y2, tam); }
			else if (c.traza) { const v = norma(vel), hacia = norma(add(p, eye, -1)); const l = norma(cruz(v, hacia)), sq = c.aplasta.length ? curva(c.aplasta, u) : 0; x = mul(v, tam * 2 ** -sq); y = mul(l, tam * 2 ** sq); }
			else { const g = q.rot + q.gir * s; x = add(mul(R, Math.cos(g) * tam), U, Math.sin(g) * tam); y = add(mul(U, Math.cos(g) * tam), R, -Math.sin(g) * tam); }
			const col = [0, 1, 2].map(i => q.e.c1[i] + (q.e.c2[i] - q.e.c1[i]) * u); const luz = 0.72; const k = c.k * (1 - c.li) + luz * c.li;
			S.push({ p, x, y, c: col, a: 1 - curva(c.alfa, u), e: c.e, k, tex: tex(c.tex), z: c.z }); }
		for (const b of f.haces) { const A = b.slice(1, 4).map(Number), B = b.slice(4, 7).map(Number), w0 = +b[7], w1 = +b[8]; const N = b[15] ? 1 : 3; const eje = add(B, A, -1); if (Math.hypot(...eje) < 0.005) continue; const T = tex(b[15]);
			for (let i = 0; i < N; i++) { const a = add(A, eje, i / N), c = add(A, eje, (i + 1) / N), m = mul(add(a, c), 0.5), l = norma(cruz(eje, add(m, eye, -1))), w = (w0 + (w1 - w0) * (i + 0.5) / N) / 2; if (w < 0.001) continue; const h1 = hex(b[9]), h2 = hex(b[10]), q = (i + 0.5) / N; S.push({ p: m, x: mul(l, w), y: mul(add(c, a, -1), 0.5), c: h1.map((v, j) => v + (h2[j] - v) * q), a: 1 - +b[11], e: +b[12], k: +b[13], tex: T, z: +b[14] }); } }
		salida.push({ parts: D.parse(f.partes), opt: Object.assign({ w: opt.w || 480, h: opt.h || 340, ss: 1, fov: 62, sky: opt.sky || [0.3, 0.3, 0.38], amb: opt.amb ?? 0.5, sunK: opt.sunK ?? 0.5, bloom: 0.35, sprites: S }, cam), nombre: f.nombre }); }
	return { hojas: salida, D, puntos: puntos.length };
};
if (require.main === module) { const [, , escena, salida] = process.argv; const m = require('./escenas/' + escena + '.js'); const { hojas } = module.exports(m.luau, m); fs.writeFileSync(salida, D.sheet(hojas, m.columnas || 5)); console.log(hojas.length + ' fotos en ' + salida); }
