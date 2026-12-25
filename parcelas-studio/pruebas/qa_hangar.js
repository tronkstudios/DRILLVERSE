// node pruebas/qa_hangar.js [lugar.rbxl]: pruebas del edificio del hangar (qa_hangar.luau) con geometría de verdad.
// Con un .rbxl, mira además que en el sitio elegido no haya nada en medio (solo lee el archivo).
const fs = require('fs'), path = require('path'), escena = require('./visor/escena');
const lee = f => fs.readFileSync(f, 'utf8').replace(/^\uFEFF/, '').replace(/\r\n/g, '\n');
const generador = lee(path.join(__dirname, '../../entregas/mecas-2512/generador/hangar.luau'));
const modulo = lee(path.join(__dirname, '../src/server/Server/Services/HangarMecas.luau'));
const copia = generador.slice(generador.indexOf('--<<MODULO\n') + 11, generador.indexOf('--MODULO>>'));
const r = escena(`local COPIA_IGUAL = ${copia === modulo}\nlocal function GENERAR()\n${generador}\nend\nlocal function REPETIR_GENERADOR()\n${generador.replace('local REPETIR = false', 'local REPETIR = true')}\nend\n`
	+ lee(path.join(__dirname, 'qa_hangar.luau')).replace("print(string.format(\"\\n%d bien", `print("@S " .. table.concat({ SITIO:GetComponents() }, " "))\n$&`));
let S = null;
for (const l of r.log) if (l.startsWith('@S ')) S = l.slice(3).trim().split(' ').map(Number); else console.log(l);
if (r.err) console.log(r.err.slice(0, 2000));
let mal = r.status ? 1 : 0;
if (process.argv[2] && S) {
	console.log('\nSITIO EN EL LUGAR');
	const R = [S[3], S[6], S[9]], U = [S[4], S[7], S[10]], K = [S[5], S[8], S[11]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
	const estorban = {};
	for (const p of require('./visor/lugar')(path.resolve(process.argv[2])).parts) {
		if (/HangarMecas/.test(p.ruta)) continue;
		const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9], m = p.m; // la pieza, en los ejes del edificio
		for (const a of [-1, 1]) for (const b of [-1, 1]) for (const c of [-1, 1]) {
			const v = [0, 1, 2].map(i => m[i] - S[i] + m[3 + i * 3] * a * p.z[0] / 2 + m[4 + i * 3] * b * p.z[1] / 2 + m[5 + i * 3] * c * p.z[2] / 2);
			[R, U, K].forEach((e, i) => { const d = dot(v, e); lo[i] = Math.min(lo[i], d); hi[i] = Math.max(hi[i], d); });
		}
		const pisa = (x0, x1, y0, y1, z0, z1) => lo[0] < x1 && hi[0] > x0 && lo[1] < y1 && hi[1] > y0 && lo[2] < z1 && hi[2] > z0;
		if (pisa(-22, 22, 0.35, 42, -18, 18) || pisa(-16.5, 16.5, 0.35, 14, -34, -18)) { const k = p.ruta.split('/').slice(1, -1).join('/') + (p.choca ? ' (choca)' : ''); estorban[k] = (estorban[k] || 0) + 1; }
	}
	const lista = Object.entries(estorban);
	console.log(lista.length ? '  MAL   hay cosas en la planta, la explanada o la salida: ' + lista.map(([k, n]) => k + ' ' + n).join(', ') : '  bien  planta, explanada y salida libres');
	if (lista.length) mal = 1;
}
process.exit(mal);
