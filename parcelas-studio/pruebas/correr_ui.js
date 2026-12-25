// node correr_ui.js <mio|base> <tiendas|solapes|archivo.luau|hud:archivo> : monta los dobles de interfaz y ejecuta el código real
const fs=require('fs'),path=require('path'),cp=require('child_process');
const R=((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/');
const C=R+'Copias locales/';
const [,,which,what]=process.argv;
// «mio» = la copia donde está este archivo; «base» = el punto 1 congelado del que salen todos los lotes.
const src=which==='base'?C+'entregas/claude-tanda-2512/fuentes-punto1/src/':path.resolve(__dirname,'../src').replace(/\\/g,'/')+'/';
const T=__dirname.replace(/\\/g,'/')+'/ui/';
const rd=p=>fs.readFileSync(p,'utf8').replace(/\r\n/g,'\n');
const ls=t=>{let n=0;while(t.includes(']'+'='.repeat(n)+']'))n++;const e='='.repeat(n);return `[${e}[\n${t}]${e}]`};
const walk=d=>fs.readdirSync(d,{withFileTypes:true}).flatMap(x=>x.isDirectory()?walk(d+'/'+x.name):[d+'/'+x.name]);
const rows=[];
for(const f of walk(src+'shared').filter(f=>f.endsWith('.luau'))){const rel='shared/'+path.posix.relative(src+'shared',f).replace(/\.luau$/,'');rows.push(`["${rel}"] = ${ls(rd(f))},`)}
for(const f of fs.readdirSync(src+'client/Client/Controllers').filter(f=>f.endsWith('.luau')))rows.push(`["client/Controllers/${f.slice(0,-5)}"] = ${ls(rd(src+'client/Client/Controllers/'+f))},`);
for(const s of ['TravelService','BosqueService','GuiaService'])rows.push(`["server/Services/${s}"] = ${ls(rd(src+'server/Server/Services/'+s+'.luau'))},`);
const hud=what.startsWith('hud:');
if(what.startsWith('solapes')||what.startsWith('lucha')||hud){for(const f of fs.readdirSync(src+'client/Client/Combat').filter(f=>f.endsWith('.luau')))rows.push(`["client/Combat/${f.slice(0,-5)}"] = ${ls(rd(src+'client/Client/Combat/'+f))},`);const i=rows.findIndex(r=>r.startsWith('["client/Controllers/CombatController"]'));rows[i]=rows[i].replace(/\nreturn CombatController(?![\s\S]*\nreturn CombatController)/,()=>'\nCombatController.__buildUi = buildUi\nreturn CombatController')}
const ic=rd(src+'shared/Icons.luau'),names=new Set();
for(const m of ic.match(/for i, key in \{([\s\S]*?)\} do/)[1].matchAll(/"([a-zA-Z]+)"/g))names.add(m[1]);
for(const t of ['ALIAS','IMAGES']){const m=ic.match(new RegExp(t+'\\s*=\\s*\\{([\\s\\S]*?)\\}'));if(m)for(const x of m[1].matchAll(/(\w+)\s*=/g))names.add(x[1])}
for(const m of rd(src+'shared/IconSprites.luau').matchAll(/^\t\[?"?(\w+)"?\]?\s*=\s*\{/gm))names.add(m[1]);
const head='SOURCES = {\n'+rows.join('\n')+'\n}\nICON_NAMES = {'+[...names].map(n=>`["${n}"] = true`).join(', ')+'}\n';
const dbl=rd(T+'tiendas_ui.luau');let body;
if(what==='tiendas')body=dbl;
else if(what==='solapes')body='HUD_TODO = '+(process.env.TODO?'true':'false')+'\n'+dbl.slice(0,dbl.indexOf('------------------------------------------------------------------ DRILLSHOP'))+rd(T+'hud_solapes.luau');
else if(hud){const s=rd(T+'hud_solapes.luau');body='HUD_TODO = false\nESCENARIO = '+JSON.stringify(process.env.ESCENARIO||'')+'\n'+dbl.slice(0,dbl.indexOf('------------------------------------------------------------------ DRILLSHOP'))+s.slice(0,s.indexOf('\nboot(false'))+'\n'+rd(T+what.slice(4)+'.luau')+'\n-- Un error suelto (por ejemplo, al llegar un State) también cuenta.\nif #ERRORS > 0 then print("MAL, " .. #ERRORS .. " errores en marcha: " .. string.sub(table.concat(ERRORS, " | "), 1, 1500)) end\n'}
else{const c=dbl.indexOf('local Drills = load("shared/Config/Drills")');if(c<0)throw 'doble';body=dbl.slice(0,c)+rd(fs.existsSync(what)?what:T+what+(what.endsWith('.luau')?'':'.luau'))}
const out=__dirname+'/run_'+which+'.luau';fs.writeFileSync(out,head+body);
const r=cp.spawnSync((process.env.LUAU || 'luau'),[out],{encoding:'utf8',maxBuffer:1e8});
if(!process.env.GUARDA)fs.unlinkSync(out); // GUARDA=1 deja el archivo montado, para ver a qué línea se refiere un error
console.log(r.stdout.slice(-(+process.env.N||6000)));if(r.stderr)console.log('STDERR',r.stderr.slice(0,2500));console.log('exit',r.status);
