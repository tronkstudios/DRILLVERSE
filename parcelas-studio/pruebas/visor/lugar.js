// lugar(archivo.rbxl) : lee las piezas de un lugar guardado (solo lectura) y las devuelve listas para dibujar o medir.
// node lugar.js archivo.rbxl resumen            -> grupos de Workspace con su caja
// node lugar.js archivo.rbxl foto salida.png x y z  dx dy dz [fov]
const fs = require('fs'), zlib = require('zlib');
function lz4(src, n) { const out = Buffer.allocUnsafe(n); let i = 0, o = 0; while (i < src.length) { const t = src[i++]; let l = t >> 4; if (l === 15) { let b; do { b = src[i++]; l += b; } while (b === 255); } src.copy(out, o, i, i + l); i += l; o += l; if (i >= src.length) break; const off = src[i] | src[i + 1] << 8; i += 2; let m = t & 15; if (m === 15) { let b; do { b = src[i++]; m += b; } while (b === 255); } m += 4; let p = o - off; for (let k = 0; k < m; k++)out[o++] = out[p++]; } return out.subarray(0, o); }
const u32 = (b, o, n, i) => ((b[o + i] << 24) | (b[o + n + i] << 16) | (b[o + 2 * n + i] << 8) | b[o + 3 * n + i]) >>> 0;
function refs(b, o, n) { const r = new Array(n); let acc = 0; for (let i = 0; i < n; i++) { const v = u32(b, o, n, i); acc = (acc + ((v >>> 1) ^ -(v & 1))) | 0; r[i] = acc; } return r; }
const fb = Buffer.alloc(4); const rf = v => { fb.writeUInt32BE(((v >>> 1) | (v << 31)) >>> 0, 0); return fb.readFloatBE(0); };
const floats = (b, o, n) => { const r = new Array(n); for (let i = 0; i < n; i++)r[i] = rf(u32(b, o, n, i)); return r; };
const AX = [[1, 0, 0], [0, 1, 0], [0, 0, 1], [-1, 0, 0], [0, -1, 0], [0, 0, -1]];
const rot = id => { const x = AX[Math.floor((id - 1) / 6)], y = AX[(id - 1) % 6]; const z = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]; return [x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]]; };
const MAT = { 256: 'Plastic', 272: 'SmoothPlastic', 288: 'Neon', 512: 'Wood', 528: 'WoodPlanks', 784: 'Marble', 800: 'Slate', 816: 'Concrete', 832: 'Granite', 848: 'Brick', 864: 'Pebble', 880: 'Cobblestone', 896: 'Rock', 1040: 'CorrodedMetal', 1056: 'DiamondPlate', 1072: 'Foil', 1088: 'Metal', 1280: 'Grass', 1296: 'LeafyGrass', 1312: 'Fabric', 1376: 'Ground', 1536: 'Ice', 1568: 'Glass', 1584: 'ForceField' };
const WANT = new Set(['Name', 'CFrame', 'size', 'Size', 'Color3uint8', 'Transparency', 'Material', 'shape', 'Shape', 'CanCollide', 'Text', 'Scale', 'SmoothGrid', 'PhysicsGrid', 'Tags', 'AttributesSerialize', 'MeshId', 'MeshType', 'Face', 'TextColor3', 'Value']);
module.exports = function (file) {
	const f = fs.readFileSync(file); let p = 32; const cls = {}, inst = {}, prop = {}; let parents = {}; const sstr = [];
	while (p < f.length) {
		const nm = f.toString('latin1', p, p + 4), c = f.readUInt32LE(p + 4), u = f.readUInt32LE(p + 8); p += 16; const raw = f.subarray(p, p + (c || u)); p += c || u; if (nm === 'END\0') break; if (!['INST', 'PROP', 'PRNT', 'SSTR'].includes(nm)) continue; const d = c ? (raw.readUInt32LE(0) === 0xFD2FB528 ? zlib.zstdDecompressSync(raw) : lz4(raw, u)) : raw;
		if (nm === 'INST') { const id = d.readUInt32LE(0), l = d.readUInt32LE(4), cn = d.toString('latin1', 8, 8 + l); let o = 8 + l + 1; const n = d.readUInt32LE(o); o += 4; const r = refs(d, o, n); cls[id] = { cn, r }; for (const x of r) inst[x] = cn; }
		else if (nm === 'PROP') {
			const id = d.readUInt32LE(0), l = d.readUInt32LE(4), pn = d.toString('latin1', 8, 8 + l); let o = 8 + l; const ty = d[o++]; if (!WANT.has(pn)) continue; const r = cls[id].r, n = r.length, T = prop[pn] ||= {};
			if (ty === 1) for (const x of r) { const k = d.readUInt32LE(o); o += 4; T[x] = pn === 'SmoothGrid' || pn === 'AttributesSerialize' ? d.subarray(o, o + k) : d.toString('utf8', o, o + k); o += k; }
			else if (ty === 2) r.forEach((x, i) => T[x] = d[o + i] === 1);
			else if (ty === 4) floats(d, o, n).forEach((v, i) => T[r[i]] = v);
			else if (ty === 0x0C) { const R = floats(d, o, n), G = floats(d, o + 4 * n, n), B = floats(d, o + 8 * n, n); r.forEach((x, i) => T[x] = [R[i], G[i], B[i]]); }
			else if (ty === 0x0E) { const X = floats(d, o, n), Y = floats(d, o + 4 * n, n), Z = floats(d, o + 8 * n, n); r.forEach((x, i) => T[x] = [X[i], Y[i], Z[i]]); }
			else if (ty === 0x10) { const m = []; for (let i = 0; i < n; i++) { const k = d[o++]; if (k) m.push(rot(k)); else { const a = []; for (let j = 0; j < 9; j++) { a.push(d.readFloatLE(o)); o += 4; } m.push(a); } } const X = floats(d, o, n), Y = floats(d, o + 4 * n, n), Z = floats(d, o + 8 * n, n); r.forEach((x, i) => T[x] = [X[i], Y[i], Z[i], ...m[i]]); }
			else if (ty === 0x12) for (let i = 0; i < n; i++)T[r[i]] = u32(d, o, n, i);
			else if (ty === 0x1A) r.forEach((x, i) => T[x] = [d[o + i] / 255, d[o + n + i] / 255, d[o + 2 * n + i] / 255]);
		}
		else if (nm === 'PRNT') { const n = d.readUInt32LE(1); const a = refs(d, 5, n), b = refs(d, 5 + 4 * n, n); a.forEach((x, i) => parents[x] = b[i]); }
	}
	const G = (k, x) => prop[k] && prop[k][x]; const path = x => { const s = []; while (x !== -1 && inst[x]) { s.unshift(G('Name', x) ?? inst[x]); x = parents[x]; } return s.join('/'); };
	const PART = { Part: 'p', WedgePart: 'w', CornerWedgePart: 'k', MeshPart: 'p', UnionOperation: 'p', TrussPart: 'p', Seat: 'p', SpawnLocation: 'p' }; const parts = [];
	for (const x in inst) { const s = PART[inst[x]]; if (!s) continue; const cf = G('CFrame', x), z = G('size', x) || G('Size', x); if (!cf || !z) continue; const route = path(+x); if (!route.startsWith('Workspace/')) continue; const sh = G('shape', x) ?? G('Shape', x); parts.push({ id: +x, s: s === 'p' && inst[x] === 'Part' ? (sh === 0 ? 'b' : sh === 2 ? 'c' : sh === 3 ? 'w' : sh === 4 ? 'k' : 'p') : s, m: cf, z, c: G('Color3uint8', x) || [0.6, 0.6, 0.6], t: G('Transparency', x) || 0, mat: MAT[G('Material', x)] || '?', n: G('Name', x), choca: G('CanCollide', x) !== false, clase: inst[x], ruta: route, tags: G('Tags', x) }); }
	return { parts, inst, prop, parents, path };
};
if (require.main === module) {
	const [, , file, cmd, ...a] = process.argv; const L = module.exports(file), D = require('./dibujar');
	if (cmd === 'resumen') { const g = {}; for (const p of L.parts) { const k = p.ruta.split('/').slice(1, 3).join('/'); (g[k] ||= []).push(p); } for (const k of Object.keys(g).sort()) { const b = D.limits(g[k]); console.log(k.padEnd(38), String(g[k].length).padStart(5), 'x', b.lo[0].toFixed(0), b.hi[0].toFixed(0), ' y', b.lo[1].toFixed(0), b.hi[1].toFixed(0), ' z', b.lo[2].toFixed(0), b.hi[2].toFixed(0)); } const t = Object.keys(L.inst).filter(x => L.inst[x] === 'Terrain'); for (const x of t) console.log('Terrain SmoothGrid', (L.prop.SmoothGrid?.[x] || '').length); }
	if (cmd === 'foto') { const n = a.slice(1).map(Number); const eye = n.slice(0, 3), at = n.slice(3, 6); const P = L.parts.filter(p => p.t < 0.98); D.save(a[0], D.render(P, { w: 1100, h: 700, eye, at, fov: n[6] || 60, focus: at, focusR: 160 })); }
	if (cmd === 'planta') { const [x0, x1, z0, z1, ymax, salida] = [...a.slice(0, 5).map(Number), a[5]]; const P = L.parts.filter(p => p.t < 0.98 && p.m[1] - p.z[1] / 2 < ymax); const w = 1200, h = Math.round(w * (z1 - z0) / (x1 - x0)); D.save(salida, D.render(P, { w, h, ortho: z1 - z0, eye: [(x0 + x1) / 2, 400, (z0 + z1) / 2 + 0.01], at: [(x0 + x1) / 2, 0, (z0 + z1) / 2], sun: [0.35, 0.85, 0.35], focus: [(x0 + x1) / 2, 0, (z0 + z1) / 2], focusR: 260 })); }
}
