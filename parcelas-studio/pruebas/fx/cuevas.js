// node pruebas/fx/cuevas.js <lugar.rbxl> : saca del lugar guardado lo que miran los efectos en las cuevas (suelos de cada
// capa, zonas y caídas, con sus atributos) y lo deja en cuevas.json para la suite 11. Solo lee el lugar.
const fs = require('fs'), path = require('path'), leer = require('../herramientas-exploracion/rbxl.js');
const { roots, list } = leer(process.argv[2]);
const mapa = roots.find(r => r.ClassName === 'Workspace').children.find(c => c.Name === 'Map');
const r3 = x => Math.round(x * 1000) / 1000, esPieza = n => n.props.CFrame && (n.props.size || n.props.Size);
const recta = r => r.every((x, i) => Math.abs(x - (i % 4 ? 0 : 1)) < 1e-3);
const pieza = n => { const o = { n: n.Name, s: (n.props.size || n.props.Size).map(r3), p: n.props.CFrame.p.map(r3), c: n.props.Color3uint8 }; if (!recta(n.props.CFrame.r)) o.r = n.props.CFrame.r.map(r3); if (n.props.Transparency) o.t = r3(n.props.Transparency); return o };
const todos = (n, f, o = []) => { for (const c of n.children) { if (f(c)) o.push(c); todos(c, f, o) } return o };
// Las etiquetas vienen como texto compartido (el lector solo da su largo): se comprueban por el largo y por los atributos.
const at = n => n.props.AttributesSerialize || {}, zona = n => at(n).Galeria && (n.props.Tags || {}).len === 9, caida = n => at(n).Tipo && at(n).Alto && (n.props.Tags || {}).len === 7;
const salida = {};
for (const cueva of mapa.children.find(c => c.Name === 'Cuevas').children) {
	const id = +cueva.Name.split('_')[1]; if (!id) continue;
	const capas = {};
	for (const capa of cueva.children.filter(c => /^Capa_/.test(c.Name))) capas[capa.Name.slice(5)] = capa.children.find(c => c.Name === 'Suelo').children.filter(esPieza).map(pieza);
	salida[id] = {
		atributos: cueva.props.AttributesSerialize, capas,
		zonas: todos(cueva, zona).map(n => ({ ...pieza(n), a: n.props.AttributesSerialize })),
		caidas: todos(cueva, caida).map(n => ({ ...pieza(n), a: n.props.AttributesSerialize, puntas: n.children.filter(c => c.ClassName === 'Attachment').map(c => (c.props.CFrame || { p: [0, 0, 0] }).p.map(r3)) })),
	};
}
for (const parcela of mapa.children) { const f = parcela.children.find(c => c.Name === 'Rocks'), a = parcela.props.AttributesSerialize || {}; if (f && a.FieldId && salida[a.FieldId]) { salida[a.FieldId].parcela = parcela.Name; salida[a.FieldId].sitios = (f.props.AttributesSerialize || {}).Sitios } }
fs.writeFileSync(path.join(__dirname, 'cuevas.json'), JSON.stringify(salida));
for (const [id, c] of Object.entries(salida)) console.log(id, c.parcela, `Suelo1 ${r3(c.atributos.Suelo1)} Paso ${c.atributos.Paso}`, 'capas', Object.values(c.capas).map(x => x.length).join('/'), 'zonas', c.zonas.map(z => z.a.Galeria).join(','), 'caídas', c.caidas.map(z => `${z.a.Tipo}${z.a.Pozo ? '*' : ''} alto ${r3(z.a.Alto)} suelo ${r3(z.a.Suelo)}`).join(' | '), 'sitios', (c.sitios || '').split(';').length);
console.log('etiquetas Cascada en todo el lugar:', list.filter(caida).length, ' CuevaZona:', list.filter(zona).length);
