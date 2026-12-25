// Dibuja una lista de piezas de Roblox en un PNG, sin Studio: triángulos con z-buffer, sol con sombra, neón y cristal.
// pieza = {s:'p|c|b|w|k', m:[x,y,z,r00..r22], z:[x,y,z], c:[r,g,b] 0-1, t:transparencia, mat:'Neon', n:'nombre', txt:[{face,color,text}]}
const zlib = require('zlib'), fs = require('fs');
const FONT = (() => { // 5x7, filas de 5 bits
	const g = {
		A: '01110 10001 10001 11111 10001 10001 10001', B: '11110 10001 10001 11110 10001 10001 11110', C: '01111 10000 10000 10000 10000 10000 01111', D: '11110 10001 10001 10001 10001 10001 11110',
		E: '11111 10000 10000 11110 10000 10000 11111', F: '11111 10000 10000 11110 10000 10000 10000', G: '01111 10000 10000 10011 10001 10001 01111', H: '10001 10001 10001 11111 10001 10001 10001',
		I: '11111 00100 00100 00100 00100 00100 11111', J: '00111 00010 00010 00010 00010 10010 01100', K: '10001 10010 10100 11000 10100 10010 10001', L: '10000 10000 10000 10000 10000 10000 11111',
		M: '10001 11011 10101 10101 10001 10001 10001', N: '10001 11001 10101 10011 10001 10001 10001', O: '01110 10001 10001 10001 10001 10001 01110', P: '11110 10001 10001 11110 10000 10000 10000',
		Q: '01110 10001 10001 10001 10101 10010 01101', R: '11110 10001 10001 11110 10100 10010 10001', S: '01111 10000 10000 01110 00001 00001 11110', T: '11111 00100 00100 00100 00100 00100 00100',
		U: '10001 10001 10001 10001 10001 10001 01110', V: '10001 10001 10001 10001 10001 01010 00100', W: '10001 10001 10001 10101 10101 11011 10001', X: '10001 01010 00100 00100 00100 01010 10001',
		Y: '10001 01010 00100 00100 00100 00100 00100', Z: '11111 00001 00010 00100 01000 10000 11111', 0: '01110 10011 10101 10101 10101 11001 01110', 1: '00100 01100 00100 00100 00100 00100 01110',
		2: '01110 10001 00001 00110 01000 10000 11111', 3: '11110 00001 00001 01110 00001 00001 11110', 4: '10010 10010 10010 11111 00010 00010 00010', 5: '11111 10000 11110 00001 00001 10001 01110',
		6: '01110 10000 11110 10001 10001 10001 01110', 7: '11111 00001 00010 00100 01000 01000 01000', 8: '01110 10001 10001 01110 10001 10001 01110', 9: '01110 10001 10001 01111 00001 00001 01110',
		'-': '00000 00000 00000 01110 00000 00000 00000', '.': '00000 00000 00000 00000 00000 01100 01100', ',': '00000 00000 00000 00000 01100 00100 01000', ':': '00000 01100 01100 00000 01100 01100 00000',
		'%': '11001 11010 00010 00100 01000 01011 10011', '!': '00100 00100 00100 00100 00100 00000 00100', '?': '01110 10001 00001 00110 00100 00000 00100', '/': '00001 00010 00010 00100 01000 01000 10000',
		'+': '00000 00100 00100 11111 00100 00100 00000', '¿': '00100 00000 00100 01100 10000 10001 01110', '·': '00000 00000 00000 00100 00000 00000 00000',
	}; const o = {}; for (const k in g) o[k] = g[k].split(' '); return o;
})();
const glyph = ch => FONT[ch] || FONT[ch.normalize('NFD')[0].toUpperCase()] || null;

function mesh(kind) { // vértices unidad (-.5...5) y caras
	const tri = []; const q = (a, b, c, d) => { tri.push([a, b, c], [a, c, d]); };
	const v = (x, y, z) => [x / 2, y / 2, z / 2];
	if (kind === 'c') { const N = 20; for (let i = 0; i < N; i++) { const a = i / N * 2 * Math.PI, b = (i + 1) / N * 2 * Math.PI; const p = [1, Math.cos(a), Math.sin(a)], r = [1, Math.cos(b), Math.sin(b)]; tri.push([v(1, 0, 0), v(...p), v(...r)]); tri.push([v(-1, 0, 0), v(-1, r[1], r[2]), v(-1, p[1], p[2])]); q(v(-1, p[1], p[2]), v(-1, r[1], r[2]), v(...r), v(...p)); } return tri; }
	if (kind === 'b') { const N = 16, M = 10, P = (i, j) => { const a = i / N * 2 * Math.PI, b = j / M * Math.PI; return v(Math.sin(b) * Math.cos(a), Math.cos(b), Math.sin(b) * Math.sin(a)); }; for (let i = 0; i < N; i++)for (let j = 0; j < M; j++) { q(P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)); } return tri; }
	if (kind === 'w') { const a = v(-1, -1, -1), b = v(1, -1, -1), c = v(1, -1, 1), d = v(-1, -1, 1), e = v(-1, 1, 1), f = v(1, 1, 1); q(a, b, c, d); q(d, c, f, e); q(a, e, f, b); tri.push([a, d, e], [b, f, c]); return tri; }
	if (kind === 'k') { const a = v(-1, -1, -1), b = v(1, -1, -1), c = v(1, -1, 1), d = v(-1, -1, 1), e = v(1, 1, -1); q(a, b, c, d); tri.push([a, e, b], [b, e, c], [c, e, d], [d, e, a]); return tri; }
	const c = []; for (const x of [-1, 1]) for (const y of [-1, 1]) for (const z of [-1, 1]) c.push(v(x, y, z)); // idx = x*4+y*2+z
	q(c[4], c[6], c[7], c[5]); q(c[0], c[1], c[3], c[2]); q(c[2], c[3], c[7], c[6]); q(c[0], c[4], c[5], c[1]); q(c[1], c[5], c[7], c[3]); q(c[0], c[2], c[6], c[4]); return tri;
}
const MESH = {}; for (const k of ['p', 'c', 'b', 'w', 'k']) MESH[k] = mesh(k);
function malla(id, n) { const t = []; for (let i = 0; i + 8 < n.length; i += 9) t.push([[n[i], n[i + 1], n[i + 2]], [n[i + 3], n[i + 4], n[i + 5]], [n[i + 6], n[i + 7], n[i + 8]]]); MESH[id] = t; } // pieza tallada: sus triángulos ya miran hacia fuera
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const norm = a => { const l = Math.hypot(...a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };

function triangles(parts) {
	const out = [];
	for (let p of parts) {
		let s = p.s, m = p.m; if (s === 'b') { const d = Math.min(...p.z); p = Object.assign({}, p, { z: [d, d, d] }); }
		if (s === 'c') { const d = Math.min(p.z[1], p.z[2]); p.z = [p.z[0], d, d]; }
		const W = v => { const x = v[0] * p.z[0], y = v[1] * p.z[1], z = v[2] * p.z[2]; return [m[0] + m[3] * x + m[4] * y + m[5] * z, m[1] + m[6] * x + m[7] * y + m[8] * z, m[2] + m[9] * x + m[10] * y + m[11] * z]; };
		const center = [m[0], m[1], m[2]];
		for (const t of MESH[s] || MESH.p) { const a = W(t[0]), b = W(t[1]), c = W(t[2]); let n = norm(cross(sub(b, a), sub(c, a))); const mid = [(a[0] + b[0] + c[0]) / 3, (a[1] + b[1] + c[1]) / 3, (a[2] + b[2] + c[2]) / 3]; if (s[0] !== 'm' && dot(n, sub(mid, center)) < 0) n = [-n[0], -n[1], -n[2]]; out.push({ a, b, c, n, col: p.c, t: p.t, neon: p.mat === 'Neon' || p.mat === 'ForceField', glass: p.mat === 'Glass', p }); }
		if (p.txt) for (const tx of p.txt) { // letras pegadas a la cara
			const F = { Front: [[0, 0, -1], [-1, 0, 0], [0, 1, 0], p.z[0], p.z[1], p.z[2]], Back: [[0, 0, 1], [1, 0, 0], [0, 1, 0], p.z[0], p.z[1], p.z[2]], Right: [[1, 0, 0], [0, 0, -1], [0, 1, 0], p.z[2], p.z[1], p.z[0]], Left: [[-1, 0, 0], [0, 0, 1], [0, 1, 0], p.z[2], p.z[1], p.z[0]], Top: [[0, 1, 0], [1, 0, 0], [0, 0, -1], p.z[0], p.z[2], p.z[1]], Bottom: [[0, -1, 0], [1, 0, 0], [0, 0, 1], p.z[0], p.z[2], p.z[1]] }[tx.face]; if (!F) continue;
			const R = v => [m[3] * v[0] + m[4] * v[1] + m[5] * v[2], m[6] * v[0] + m[7] * v[1] + m[8] * v[2], m[9] * v[0] + m[10] * v[1] + m[11] * v[2]]; const n = R(F[0]), rx = R(F[1]), up = R(F[2]);
			const box = tx.box || [0.04, 0.12, 0.92, 0.76]; const bw = F[3] * box[2], bh = F[4] * box[3]; const T = tx.text, cols = T.length * 6 - 1; const px = Math.min(bw / cols, bh / 7); const x0 = -F[3] / 2 + F[3] * box[0] + (tx.left ? 0 : (bw - cols * px) / 2), y0 = F[4] / 2 - F[4] * box[1] - (bh - 7 * px) / 2, d = F[5] / 2 + 0.03;
			const P = (x, y) => [center[0] + n[0] * d + rx[0] * x + up[0] * y, center[1] + n[1] * d + rx[1] * x + up[1] * y, center[2] + n[2] * d + rx[2] * x + up[2] * y];
			for (let i = 0; i < T.length; i++) { const g = glyph(T[i]); if (!g) continue; for (let r = 0; r < 7; r++)for (let c = 0; c < 5; c++)if (g[r][c] === '1') { const xa = x0 + (i * 6 + c) * px, ya = y0 - r * px; const a = P(xa, ya), b = P(xa + px, ya), cc = P(xa + px, ya - px), dd = P(xa, ya - px); const o = { n, col: tx.color, t: 0, neon: true, txt: true, p }; out.push(Object.assign({ a, b, c: cc }, o), Object.assign({ a, b: cc, c: dd }, o)); } }
		}
	}
	return out;
}

function render(parts, opt) {
	const SS = opt.ss || 2, W = (opt.w || 960) * SS, H = (opt.h || 640) * SS; const tris = triangles(parts);
	const sun = norm(opt.sun || [0.45, 0.8, 0.4]), sky = opt.sky || [0.55, 0.72, 0.92], amb = opt.amb ?? 0.55, sunK = opt.sunK ?? 0.62;
	const eye = opt.eye, f = norm(sub(opt.at, eye)); let r = cross(f, [0, 1, 0]); if (Math.hypot(...r) < 1e-4) r = [1, 0, 0]; r = norm(r); const u = cross(r, f); const ortho = opt.ortho; const k = ortho ? H / ortho : H / 2 / Math.tan((opt.fov || 50) * Math.PI / 360);
	const cam = p => { const d = sub(p, eye); return [dot(d, r), dot(d, u), dot(d, f)]; };
	// sombras
	const SM = opt.shadow === false ? 0 : 2048; let smap, sc, sr, su, sK; if (SM) { const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; const focus = opt.focus; for (const t of tris) for (const v of [t.a, t.b, t.c]) { if (focus && Math.hypot(...sub(v, focus)) > (opt.focusR || 80)) continue; for (let i = 0; i < 3; i++) { lo[i] = Math.min(lo[i], v[i]); hi[i] = Math.max(hi[i], v[i]); } } sc = [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2]; const R = Math.hypot(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]) / 2 || 1; sr = norm(cross(sun, [0, 1, 0.001])); su = cross(sr, sun); sK = SM / 2 / R; smap = new Float32Array(SM * SM).fill(-1e9); for (const t of tris) { if (t.t > 0.4 || t.txt) continue; const P = [t.a, t.b, t.c].map(v => { const d = sub(v, sc); return [SM / 2 + dot(d, sr) * sK, SM / 2 + dot(d, su) * sK, dot(d, sun)]; }); raster(P, SM, SM, (i, w0, w1, w2) => { const z = w0 * P[0][2] + w1 * P[1][2] + w2 * P[2][2]; if (z > smap[i]) smap[i] = z; }); } }
	const lit = (p, n) => { if (!SM) return 1; const d = sub([p[0] + n[0] * 0.15, p[1] + n[1] * 0.15, p[2] + n[2] * 0.15], sc); const x = SM / 2 + dot(d, sr) * sK, y = SM / 2 + dot(d, su) * sK, z = dot(d, sun) + 0.12 + 0.6 / sK; let s = 0; for (let a = -1; a <= 1; a++)for (let b = -1; b <= 1; b++) { const X = (x + a) | 0, Y = (y + b) | 0; if (X < 0 || Y < 0 || X >= SM || Y >= SM || smap[Y * SM + X] <= z) s++; } return s / 9; };
	const zb = new Float32Array(W * H).fill(1e9), px = new Float32Array(W * H * 3), glow = new Float32Array(W * H * 3); for (let y = 0; y < H; y++) { const g = y / H; for (let x = 0; x < W; x++) { const i = (y * W + x) * 3; px[i] = sky[0] * (1 - g * 0.35) + g * 0.35; px[i + 1] = sky[1] * (1 - g * 0.35) + g * 0.35; px[i + 2] = sky[2] * (1 - g * 0.35) + g * 0.35; } }
	function shade(t, wp) { if (t.neon) return t.col; const nl = Math.max(0, dot(t.n, sun)), s = nl > 0 ? lit(wp, t.n) : 0; let e = amb * (0.72 + 0.28 * t.n[1]) + sunK * nl * s + 0.06 * Math.max(0, -dot(t.n, f)); const L = [e * 1.02, e, e * 0.97 + 0.02]; if (opt.lights) for (const l of opt.lights) { const d = sub(l.p, wp), D = Math.hypot(...d); if (D < l.r) { const a = Math.max(0, dot(t.n, d) / D) * (1 - D / l.r) * l.k; L[0] += a * l.c[0]; L[1] += a * l.c[1]; L[2] += a * l.c[2]; } } return [t.col[0] * L[0], t.col[1] * L[1], t.col[2] * L[2]]; }
	function draw(t, blend) {
		let C = [t.a, t.b, t.c].map(cam); const near = 0.3; let poly = C; if (!ortho) { if (C.every(c => c[2] < near)) return; if (C.some(c => c[2] < near)) { poly = []; for (let i = 0; i < 3; i++) { const A = C[i], B = C[(i + 1) % 3]; if (A[2] >= near) poly.push(A); if ((A[2] < near) !== (B[2] < near)) { const s = (near - A[2]) / (B[2] - A[2]); poly.push([A[0] + (B[0] - A[0]) * s, A[1] + (B[1] - A[1]) * s, near]); } } } }
		for (let j = 1; j + 1 < poly.length; j++) {
			const T = [poly[0], poly[j], poly[j + 1]]; const P = T.map(c => ortho ? [W / 2 + c[0] * k, H / 2 - c[1] * k, 1] : [W / 2 + c[0] / c[2] * k, H / 2 - c[1] / c[2] * k, 1 / c[2]]);
			raster(P, W, H, (i, w0, w1, w2) => {
				let z, cx, cy; if (ortho) { z = w0 * T[0][2] + w1 * T[1][2] + w2 * T[2][2]; cx = w0 * T[0][0] + w1 * T[1][0] + w2 * T[2][0]; cy = w0 * T[0][1] + w1 * T[1][1] + w2 * T[2][1]; } else { z = 1 / (w0 * P[0][2] + w1 * P[1][2] + w2 * P[2][2]); cx = (w0 * T[0][0] * P[0][2] + w1 * T[1][0] * P[1][2] + w2 * T[2][0] * P[2][2]) * z; cy = (w0 * T[0][1] * P[0][2] + w1 * T[1][1] * P[1][2] + w2 * T[2][1] * P[2][2]) * z; }
				if (z >= zb[i] - (t.txt ? 0.02 : 0)) return; const wp = [eye[0] + r[0] * cx + u[0] * cy + f[0] * z, eye[1] + r[1] * cx + u[1] * cy + f[1] * z, eye[2] + r[2] * cx + u[2] * cy + f[2] * z]; const c = shade(t, wp); const q = i * 3;
				if (blend) { const a = 1 - t.t; px[q] += (c[0] - px[q]) * a; px[q + 1] += (c[1] - px[q + 1]) * a; px[q + 2] += (c[2] - px[q + 2]) * a; if (t.neon) for (let e = 0; e < 3; e++)glow[q + e] = Math.max(glow[q + e], t.col[e] * a); } else { zb[i] = z; px[q] = c[0]; px[q + 1] = c[1]; px[q + 2] = c[2]; for (let e = 0; e < 3; e++)glow[q + e] = t.neon && !t.txt ? t.col[e] : 0; }
			});
		}
	}
	// Partículas y haces: { p, x, y (semiejes en el mundo), c, a (0-1), e (LightEmission), k (brillo), tex, z (ZOffset) }, de lejos a cerca.
	function sprites(lista) {
		const orden = lista.map(q => [dot(sub(q.p, eye), f) - (q.z || 0), q]).sort((a, b) => b[0] - a[0]);
		for (const [prof, q] of orden) {
			if (prof < 0.5) continue;
			const pt = (a, b) => cam([q.p[0] + q.x[0] * a + q.y[0] * b, q.p[1] + q.x[1] * a + q.y[1] * b, q.p[2] + q.x[2] * a + q.y[2] * b]);
			const C = [pt(-1, 1), pt(1, 1), pt(1, -1), pt(-1, -1)], UV = [[0, 0], [1, 0], [1, 1], [0, 1]];
			if (C.some(c => c[2] < 0.3)) continue;
			const P = C.map(c => [W / 2 + c[0] / c[2] * k, H / 2 - c[1] / c[2] * k, 1 / c[2]]);
			for (const [i0, i1, i2] of [[0, 1, 2], [0, 2, 3]]) raster([P[i0], P[i1], P[i2]], W, H, (i, w0, w1, w2) => {
				const z = 1 / (w0 * P[i0][2] + w1 * P[i1][2] + w2 * P[i2][2]);
				if (z - (q.z || 0) >= zb[i]) return;
				const u = (w0 * UV[i0][0] * P[i0][2] + w1 * UV[i1][0] * P[i1][2] + w2 * UV[i2][0] * P[i2][2]) * z, v = (w0 * UV[i0][1] * P[i0][2] + w1 * UV[i1][1] * P[i1][2] + w2 * UV[i2][1] * P[i2][2]) * z;
				let tr = 1, tg = 1, tb = 1, ta = 1;
				if (q.tex) { const T = q.tex, X = Math.max(0, Math.min(T.w - 1, u * T.w | 0)), Y = Math.max(0, Math.min(T.h - 1, v * T.h | 0)), o = (Y * T.w + X) * 4; tr = T.out[o] / 255; tg = T.out[o + 1] / 255; tb = T.out[o + 2] / 255; ta = T.out[o + 3] / 255; }
				const a = Math.min(1, ta * q.a); if (a < 0.004) return; const B = q.k ?? 1, m = i * 3, keep = 1 - a * (1 - q.e);
				const s = [tr * q.c[0] * B * a, tg * q.c[1] * B * a, tb * q.c[2] * B * a];
				for (let e = 0; e < 3; e++) { px[m + e] = Math.min(px[m + e] * keep + s[e], 3); glow[m + e] = Math.max(glow[m + e], Math.min(1, s[e] * q.e * 0.8)); }
			});
		}
	}
	const solid = tris.filter(t => t.t < 0.03), trans = tris.filter(t => t.t >= 0.03).map(t => [dot(sub([(t.a[0] + t.b[0] + t.c[0]) / 3, (t.a[1] + t.b[1] + t.c[1]) / 3, (t.a[2] + t.b[2] + t.c[2]) / 3], eye), f), t]).sort((a, b) => b[0] - a[0]).map(x => x[1]);
	for (const t of solid) draw(t, false);
	// oclusión barata por profundidad
	if (opt.ao !== false) { const R = 5 * SS; const out = new Float32Array(W * H).fill(1); for (let y = R; y < H - R; y++)for (let x = R; x < W - R; x++) { const i = y * W + x, z = zb[i]; if (z > 1e8) continue; let o = 0; for (const [a, b] of [[-R, 0], [R, 0], [0, -R], [0, R], [-R * .7 | 0, -R * .7 | 0], [R * .7 | 0, R * .7 | 0], [R * .7 | 0, -R * .7 | 0], [-R * .7 | 0, R * .7 | 0]]) { const d = z - zb[i + b * W + a]; if (d > 0.12 && d < 3) o++; } out[i] = 1 - Math.max(0, o - 1) * 0.045; } for (let i = 0; i < W * H; i++) { px[i * 3] *= out[i]; px[i * 3 + 1] *= out[i]; px[i * 3 + 2] *= out[i]; } }
	for (const t of trans) draw(t, true);
	if (opt.sprites) sprites(opt.sprites);
	const w = W / SS, h = H / SS, img = Buffer.alloc((w * 3 + 1) * h), gl = new Float32Array(w * h * 3), base = new Float32Array(w * h * 3); for (let y = 0; y < h; y++)for (let x = 0; x < w; x++)for (let e = 0; e < 3; e++) { let s = 0, g = 0; for (let a = 0; a < SS; a++)for (let b = 0; b < SS; b++) { const q = ((y * SS + a) * W + x * SS + b) * 3 + e; s += Math.min(1.15, px[q]); g += glow[q]; } base[(y * w + x) * 3 + e] = s / SS / SS; gl[(y * w + x) * 3 + e] = g / SS / SS; }
	if (opt.bloom !== 0) { const B = opt.bloomR || 7; let src = gl; for (let pass = 0; pass < 2; pass++)for (const dir of [0, 1]) { const o = new Float32Array(src.length); for (let y = 0; y < h; y++)for (let x = 0; x < w; x++)for (let e = 0; e < 3; e++) { let s = 0, n = 0; for (let d = -B; d <= B; d++) { const X = dir ? x : x + d, Y = dir ? y + d : y; if (X < 0 || Y < 0 || X >= w || Y >= h) continue; s += src[(Y * w + X) * 3 + e]; n++; } o[(y * w + x) * 3 + e] = s / n; } src = o; } for (let i = 0; i < base.length; i++)base[i] += src[i] * (opt.bloom ?? 0.45); }
	for (let y = 0; y < h; y++) { img[y * (w * 3 + 1)] = 0; for (let x = 0; x < w; x++)for (let e = 0; e < 3; e++)img[y * (w * 3 + 1) + 1 + x * 3 + e] = Math.max(0, Math.min(255, Math.round(base[(y * w + x) * 3 + e] * 255))); }
	if (opt.raw) return { w, h, img };
	return png(w, h, img);
}
function raster(P, W, H, cb) { const [a, b, c] = P; const area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]); if (Math.abs(area) < 1e-9) return; const x0 = Math.max(0, Math.floor(Math.min(a[0], b[0], c[0]))), x1 = Math.min(W - 1, Math.ceil(Math.max(a[0], b[0], c[0]))), y0 = Math.max(0, Math.floor(Math.min(a[1], b[1], c[1]))), y1 = Math.min(H - 1, Math.ceil(Math.max(a[1], b[1], c[1]))); for (let y = y0; y <= y1; y++)for (let x = x0; x <= x1; x++) { const X = x + 0.5, Y = y + 0.5; const w0 = ((b[0] - X) * (c[1] - Y) - (b[1] - Y) * (c[0] - X)) / area; if (w0 < 0) continue; const w1 = ((c[0] - X) * (a[1] - Y) - (c[1] - Y) * (a[0] - X)) / area; if (w1 < 0) continue; const w2 = 1 - w0 - w1; if (w2 < 0) continue; cb(y * W + x, w0, w1, w2); } }
const CRC = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++)c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
function png(w, h, raw) { const chunk = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(t, 4, 'latin1'); d.copy(b, 8); let c = 0xFFFFFFFF; for (let i = 4; i < 8 + d.length; i++)c = CRC[(c ^ b[i]) & 255] ^ (c >>> 8); b.writeUInt32BE((c ^ 0xFFFFFFFF) >>> 0, 8 + d.length); return b; }; const ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = 2; return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw, { level: 6 })), chunk('IEND', Buffer.alloc(0))]); }
// une varias vistas en una hoja: items = [{parts, opt}], cols = columnas (todas del mismo tamaño)
function sheet(items, cols) { const R = items.map(({ parts, opt }) => render(parts, Object.assign({}, opt, { raw: true }))); const w = R[0].w, h = R[0].h, rows = Math.ceil(R.length / cols), W = w * cols, H = h * rows, out = Buffer.alloc((W * 3 + 1) * H); R.forEach((r, i) => { const cx = (i % cols) * w, cy = Math.floor(i / cols) * h; for (let y = 0; y < h; y++) r.img.copy(out, (cy + y) * (W * 3 + 1) + 1 + cx * 3, y * (w * 3 + 1) + 1, y * (w * 3 + 1) + 1 + w * 3); }); return png(W, H, out); }
const limits = parts => { const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (const p of parts) { const m = p.m, z = p.z; for (let i = 0; i < 3; i++) { const e = (Math.abs(m[3 + i * 3]) * z[0] + Math.abs(m[4 + i * 3]) * z[1] + Math.abs(m[5 + i * 3]) * z[2]) / 2; lo[i] = Math.min(lo[i], m[i] - e); hi[i] = Math.max(hi[i], m[i] + e); } } return { lo, hi, size: [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]], mid: [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2] }; };
function parse(lines) { return lines.map(l => { const a = l.split('\t'), c = a[16]; const p = { s: a[0], m: a.slice(1, 13).map(Number), z: a.slice(13, 16).map(Number), c: [0, 2, 4].map(i => parseInt(c.slice(i, i + 2), 16) / 255), t: +a[17], mat: a[18], n: a[19] }; if (a[20]) p.txt = a[20].split('\x02').map(t => { const [face, k, text] = t.split('\x01'); return { face, color: [0, 2, 4].map(i => parseInt(k.slice(i, i + 2), 16) / 255), text }; }); return p; }); }
module.exports = { malla, render, sheet, png, limits, parse, save: (f, b) => fs.writeFileSync(f, b) };
