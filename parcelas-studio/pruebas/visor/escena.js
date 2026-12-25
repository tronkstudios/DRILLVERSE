// escena(luau, extra) : ejecuta código real de src/ en luau.exe con el doble de geometría y devuelve lo que imprime.
// Las líneas "@P <grupo>\t..." son piezas para dibujar; el resto sale tal cual.
const fs = require('fs'), path = require('path'), cp = require('child_process'), os = require('os');
const H = __dirname.replace(/\\/g, '/'), SRC = H + '/../../src', LUAU = (process.env.LUAU || 'luau');
const rd = p => fs.readFileSync(p, 'utf8').replace(/^\uFEFF/, '').replace(/\r\n/g, '\n');
const ls = t => { let n = 0; while (t.includes(']' + '='.repeat(n) + ']')) n++; const e = '='.repeat(n); return `[${e}[\n${t}]${e}]`; };
const walk = d => fs.readdirSync(d, { withFileTypes: true }).flatMap(x => x.isDirectory() ? walk(d + '/' + x.name) : [d + '/' + x.name]);
function sources() { const rows = []; for (const [f, t] of [['shared', 'shared'], ['server/Server', 'server'], ['client/Client', 'client']]) for (const p of walk(SRC + '/' + f).sort()) { if (!/\.luau$/.test(p)) continue; const rel = t + p.slice((SRC + '/' + f).length).replace(/\.luau$/, ''); if (/(\/init|\.server|\.client)$/.test(rel)) continue; rows.push(`["${rel}"] = ${ls(rd(p))},`); } return 'local SOURCES = {\n' + rows.join('\n') + '\n}\n'; }
module.exports = function (body) {
	const tmp = fs.mkdtempSync(os.tmpdir() + '/visor-'), f = tmp + '/e.luau'; fs.writeFileSync(f, sources() + rd(H + '/roblox3d.luau').replace('--@TALLAR', () => rd(H + '/tallar.luau')) + '\nsetfenv(1, VISOR.env)\n' + body);
	const r = cp.spawnSync(LUAU, [f], { encoding: 'utf8', maxBuffer: 1e9 }); fs.rmSync(tmp, { recursive: true, force: true });
	const groups = {}, log = []; for (const l of r.stdout.split('\n')) { if (l.startsWith('@M ')) { const i = l.indexOf('\t'); require('./dibujar').malla(l.slice(3, i), l.slice(i + 1).trim().split(' ').map(Number)); } else if (l.startsWith('@P ')) { const i = l.indexOf('\t'); (groups[l.slice(3, i)] ||= []).push(l.slice(i + 1).replace(/\r$/, '')); } else if (l.trim()) log.push(l.replace(/\r$/, '')); }
	return { groups, log, err: r.stderr, status: r.status };
};
