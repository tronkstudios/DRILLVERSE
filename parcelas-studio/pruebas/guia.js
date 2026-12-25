// node pruebas/guia.js [mio|base] : la guía del primer ayudante, seguida y al reabrir de cada forma (un cliente nuevo cada vez)
const cp=require('child_process'),fs=require('fs');
const which=process.argv[2]||'mio';
const src=fs.readFileSync(__dirname+'/ui/guia_ayudante.luau','utf8');
const list=['',...[...src.matchAll(/function REABRIR\.(\w+)/g)].map(m=>m[1])];
let ok=0,bad=0;
for(const e of list){
	const r=cp.spawnSync(process.execPath,[__dirname+'/correr_ui.js',which,'hud:guia_ayudante'],{encoding:'utf8',env:{...process.env,ESCENARIO:e,N:'20000'}});
	const m=r.stdout.match(/(\d+) bien, (\d+) mal/);
	if(m){ok+=+m[1];bad+=+m[2]}else bad++;
	console.log(r.stdout.split('\n').filter(l=>/^\S|MAL|·/.test(l)&&!/HUD entero|^exit 0/.test(l)).join('\n'));
	if(!m)console.log(r.stdout.slice(-1500),r.stderr);
}
console.log('\nTOTAL '+which+': '+ok+' bien, '+bad+' mal en '+list.length+' partidas');
process.exit(bad?1:0);
