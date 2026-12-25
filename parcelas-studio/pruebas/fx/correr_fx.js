// node pruebas/fx/correr_fx.js [filtro]  -> pruebas de los efectos con el código real de src/, sin Studio.
// Cada archivo de suites/*.luau es una suite: usa FX (doble.luau) y las funciones ok(...) y seccion(...).
const fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os');
const H = __dirname.replace(/\\/g, '/'), SRC = H + '/../../src', LUAU = (process.env.LUAU || 'luau');
const rd = p => fs.readFileSync(p, 'utf8').replace(/^\uFEFF/, '').replace(/\r\n/g, '\n');
const ls = t => { let n = 0; while (t.includes(']' + '='.repeat(n) + ']')) n++; const e = '='.repeat(n); return `[${e}[\n${t}]${e}]`; };
const walk = d => fs.readdirSync(d, { withFileTypes: true }).flatMap(x => x.isDirectory() ? walk(d + '/' + x.name) : [d + '/' + x.name]);
// Una suite que empieza por «-- usa: servidor cuevas» recibe además los módulos del servidor y el mapa real (cuevas.json).
function sources(servidor) {
	const rows = {};
	for (const [f, t] of [['shared', 'shared'], ['client/Client', 'client'], ...(servidor ? [['server/Server', 'server']] : [])]) for (const p of walk(SRC + '/' + f)) { if (!/\.luau$/.test(p)) continue; const rel = t + p.slice((SRC + '/' + f).length).replace(/\.luau$/, ''); if (/(\/init|\.server|\.client)$/.test(rel)) continue; rows[rel] = rd(p); }
	// Módulos de otros lotes que escucho: copia de la última versión que publicaron, solo si aún no están en src.
	for (const f of fs.readdirSync(H + '/ajenos')) { const k = 'shared/' + f.replace(/\.luau$/, '').replace(/\./g, '/'); if (!rows[k]) rows[k] = rd(H + '/ajenos/' + f); }
	return 'local SOURCES = {\n' + Object.keys(rows).sort().map(k => `["${k}"] = ${ls(rows[k])},`).join('\n') + '\n}\n';
}
// Los moldes tallados de verdad (sacados del lugar por el lote de exploración): triángulos de -1 a 1.
function moldes() {
	const j = JSON.parse(fs.readFileSync(H + '/mallas.json', 'utf8')), filas = [];
	for (const [n, m] of Object.entries(j)) filas.push(`{ "${n}", { ${m.size.map(x => x.toFixed(4)).join(', ')} }, "${m.t.flat().map(i => m.v[i].map((x, k) => (x / (m.size[k] / 2)).toFixed(4)).join(' ')).join(' ')}" }`);
	return 'local MOLDES = {\n' + filas.join(',\n') + '\n}\n';
}
const lua = v => Array.isArray(v) ? "{" + v.map(lua).join(",") + "}" : v && typeof v === "object" ? "{" + Object.entries(v).map(([k, x]) => `[${/^\d+$/.test(k) ? k : JSON.stringify(k)}]=${lua(x)}`).join(",") + "}" : JSON.stringify(v);
const COMUN = `
local ok_n, mal_n = 0, 0
local function ok(que, bien, dato) if bien then ok_n += 1 else mal_n += 1 print("  MAL  " .. que .. (if dato ~= nil then "  -> " .. tostring(dato) else "")) end end
local function seccion(t) print("· " .. t) end
`;
function ejecuta(cuerpo, extra) {
	const usa = (/^-- usa: (.*)/.exec(cuerpo) || ['', ''])[1], tmp = fs.mkdtempSync(os.tmpdir() + '/fx-'), f = tmp + '/e.luau';
	if (usa.includes('cuevas')) extra = (extra || '') + 'local CUEVAS = ' + lua(JSON.parse(rd(H + '/cuevas.json'))) + '\n';
	fs.writeFileSync(f, sources(usa.includes('servidor')) + moldes() + rd(H + '/roblox3d.luau') + '\n' + rd(H + '/doble.luau') + '\nsetfenv(1, env)\n' + COMUN + (extra || '') + cuerpo + '\nfor _, a in FX.avisos do mal_n += 1 print("  AVISO " .. a) end\nprint(string.format("@FIN %d %d", ok_n, mal_n))\n');
	const r = cp.spawnSync(LUAU, [f], { encoding: 'utf8', maxBuffer: 1e9 }); fs.rmSync(tmp, { recursive: true, force: true });
	return r;
}
module.exports = { ejecuta, sources, rd, H };
if (require.main === module) {
	const filtro = process.argv[2] || ''; let bien = 0, mal = 0, n = 0;
	for (const f of fs.readdirSync(H + '/suites').filter(x => x.endsWith('.luau') && x.includes(filtro)).sort()) {
		const cuerpo = rd(H + '/suites/' + f); console.log('\n== ' + f);
		if (/^-- usa: .*servidor/.test(cuerpo) && !fs.existsSync(SRC + '/client/Client/Controllers/MinaNivel.luau')) { console.log('  (se salta: esta copia no trae la bajada de capas del integrador)'); continue; }
		const r = ejecuta(cuerpo); const fin = /@FIN (\d+) (\d+)/.exec(r.stdout);
		console.log(r.stdout.replace(/@FIN.*\n?/, '').trimEnd()); if (r.stderr.trim()) console.log(r.stderr.trim().split('\n').slice(0, 14).join('\n'));
		n++; if (!fin) { mal++; console.log('  MAL  no ha terminado'); } else { bien += +fin[1]; mal += +fin[2]; console.log(`  ${fin[1]} bien, ${fin[2]} mal`); }
	}
	console.log(`\nResumen: ${n} suites, ${bien} comprobaciones bien, ${mal} mal`); process.exit(mal ? 1 : 0);
}
