// Lector mínimo de .rbxl binario (solo lectura). require('./rbxl.js')(archivo) -> { list, roots }
const fs = require('fs'), zlib = require('zlib');
function lz4(src, outLen) {
  const out = Buffer.allocUnsafe(outLen); let i = 0, o = 0;
  while (i < src.length) {
    const t = src[i++]; let l = t >> 4;
    if (l === 15) { let b; do { b = src[i++]; l += b } while (b === 255) }
    src.copy(out, o, i, i + l); i += l; o += l;
    if (i >= src.length) break;
    const off = src[i] | (src[i + 1] << 8); i += 2;
    let m = t & 15; if (m === 15) { let b; do { b = src[i++]; m += b } while (b === 255) }
    m += 4; let p = o - off; for (let k = 0; k < m; k++) out[o++] = out[p++];
  }
  return out;
}
const ROT = { 2: [0, 0, 0], 3: [90, 0, 0], 5: [0, 180, 180], 6: [-90, 0, 0], 7: [0, 180, 90], 9: [0, 90, 90], 10: [0, 0, 90], 12: [0, -90, 90], 13: [-90, -90, 0], 14: [0, -90, 0], 16: [90, -90, 0], 17: [0, 90, 180], 20: [0, 180, 0], 21: [-90, -180, 0], 23: [0, 0, 180], 24: [90, 180, 0], 25: [0, 0, -90], 27: [0, -90, -90], 28: [0, -180, -90], 30: [0, 90, -90], 31: [90, 90, 0], 32: [0, 90, 0], 34: [-90, 90, 0], 35: [0, -90, 180] };
function rotMat(id) { // columnas por normalId, como hace el formato
  const N = [[1, 0, 0], [0, 1, 0], [0, 0, 1], [-1, 0, 0], [0, -1, 0], [0, 0, -1]];
  const k = id - 1, r = N[Math.floor(k / 6)], u = N[k % 6];
  const b = [r[1] * u[2] - r[2] * u[1], r[2] * u[0] - r[0] * u[2], r[0] * u[1] - r[1] * u[0]];
  return [r[0], u[0], b[0], r[1], u[1], b[1], r[2], u[2], b[2]];
}
module.exports = function (file, opt = {}) {
  const buf = fs.readFileSync(file); let p = 14 + 2; const nInst = buf.readInt32LE(p + 4); p += 16;
  const cls = {}, by = new Map(), roots = []; const sstr = [];
  while (p < buf.length) {
    const name = buf.toString('latin1', p, p + 4).replace(/\0/g, ''); const cl = buf.readUInt32LE(p + 4), ul = buf.readUInt32LE(p + 8); p += 16;
    let d; if (cl === 0) { d = buf.subarray(p, p + ul); p += ul } else { const s = buf.subarray(p, p + cl); p += cl; d = s.readUInt32LE(0) === 0xFD2FB528 ? zlib.zstdDecompressSync(s) : lz4(s, ul) }
    let q = 0; const u8 = () => d[q++], u32 = () => { const v = d.readUInt32LE(q); q += 4; return v }, f32 = () => { const v = d.readFloatLE(q); q += 4; return v }, str = () => { const n = u32(); const v = d.subarray(q, q + n); q += n; return v };
    const inter = n => { const a = new Uint32Array(n); for (let i = 0; i < n; i++)a[i] = ((d[q + i] << 24) | (d[q + n + i] << 16) | (d[q + 2 * n + i] << 8) | d[q + 3 * n + i]) >>> 0; q += 4 * n; return a };
    const i32s = n => { const a = inter(n), r = new Int32Array(n); for (let i = 0; i < n; i++)r[i] = (a[i] >>> 1) ^ -(a[i] & 1); return r };
    const refs = n => { const r = i32s(n); for (let i = 1; i < n; i++)r[i] += r[i - 1]; return r };
    const FB = Buffer.alloc(4); const flts = n => { const a = inter(n), r = new Float32Array(n); for (let i = 0; i < n; i++) { const v = a[i]; FB.writeUInt32LE((((v >>> 1) | (v << 31)) >>> 0)); r[i] = FB.readFloatLE(0) } return r };
    if (name === 'SSTR') { u32(); const n = u32(); for (let i = 0; i < n; i++) { q += 16; sstr.push(str()) } }
    else if (name === 'INST') {
      const id = u32(), cn = str().toString(), svc = u8(), n = u32(), rf = refs(n); cls[id] = { cn, rf };
      for (const r of rf) by.set(r, { ref: r, ClassName: cn, props: {}, children: [], parent: null });
    } else if (name === 'PROP') {
      const id = u32(), pn = str().toString(), t = u8(); const { rf } = cls[id], n = rf.length; let v = null;
      if (t === 1 || t === 0x1D) { v = []; for (let i = 0; i < n; i++)v.push(str()) }
      else if (t === 2) { v = []; for (let i = 0; i < n; i++)v.push(u8() === 1) }
      else if (t === 3) v = i32s(n);
      else if (t === 4) v = flts(n);
      else if (t === 5) { v = []; for (let i = 0; i < n; i++) { v.push(d.readDoubleLE(q)); q += 8 } }
      else if (t === 0x0B || t === 0x12) v = inter(n);
      else if (t === 0x0C || t === 0x0E) { const a = flts(n), b = flts(n), c = flts(n); v = []; for (let i = 0; i < n; i++)v.push([a[i], b[i], c[i]]) }
      else if (t === 0x0D) { const a = flts(n), b = flts(n); v = []; for (let i = 0; i < n; i++)v.push([a[i], b[i]]) }
      else if (t === 0x10) { const R = []; for (let i = 0; i < n; i++) { const k = u8(); if (k === 0) { const m = []; for (let j = 0; j < 9; j++)m.push(f32()); R.push(m) } else R.push(rotMat(k)) } const a = flts(n), b = flts(n), c = flts(n); v = []; for (let i = 0; i < n; i++)v.push({ p: [a[i], b[i], c[i]], r: R[i] }) }
      else if (t === 0x13) v = refs(n);
      else if (t === 0x1A) { v = []; for (let i = 0; i < n; i++)v.push([d[q + i], d[q + n + i], d[q + 2 * n + i]]) }
      else if (t === 0x1C) { const a = inter(n); v = Array.from(a, k => ({ sstr: k, len: sstr[k] ? sstr[k].length : 0 })) }
      if (v) for (let i = 0; i < n; i++) { let x = v[i]; if (Buffer.isBuffer(x)) { if (pn === 'AttributesSerialize') x = attrs(x); else if (pn === 'Tags') { x = x.length ? x.toString().split('\0').filter(Boolean) : [] } else if (x.length > (opt.maxStr || 400)) x = '<' + x.length + ' bytes>'; else x = x.toString() } by.get(rf[i]).props[pn] = x }
    } else if (name === 'PRNT') {
      u8(); const n = u32(), c = refs(n), pr = refs(n);
      for (let i = 0; i < n; i++) { const a = by.get(c[i]), b = by.get(pr[i]); if (b) { a.parent = b; b.children.push(a) } else roots.push(a) }
    } else if (name === 'END') break;
  }
  const list = [...by.values()]; for (const x of list) x.Name = x.props.Name; return { sstr, list, roots };
};
function attrs(b) {
  const o = {}; if (b.length < 4) return o; let q = 0; const u32 = () => { const v = b.readUInt32LE(q); q += 4; return v }, f = () => { const v = b.readFloatLE(q); q += 4; return v }, s = () => { const n = u32(); const v = b.toString('utf8', q, q + n); q += n; return v };
  const n = u32(); for (let i = 0; i < n; i++) {
    const k = s(), t = b[q++]; let v;
    if (t === 2) v = s(); else if (t === 3) v = b[q++] === 1; else if (t === 5) v = f(); else if (t === 6) { v = b.readDoubleLE(q); q += 8 }
    else if (t === 0x0E) v = u32(); else if (t === 0x0F) v = [f(), f(), f()]; else if (t === 0x10) v = [f(), f()]; else if (t === 0x11) v = [f(), f(), f()];
    else if (t === 0x14) { const p = [f(), f(), f()], id = b[q++]; let r = null; if (id === 0) { r = []; for (let j = 0; j < 9; j++)r.push(f()) } else r = rotMat(id); v = { p, r } }
    else if (t === 0x1B) v = [f(), f()]; else if (t === 9) v = [f(), b.readInt32LE((q += 4) - 4)]; else { o.__tipo = t; break }
    o[k] = v;
  } return o;
}
