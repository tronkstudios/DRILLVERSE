// node pruebas/audio/correr.js [--sin] [--registro archivo] [filtro]   Pruebas del audio del cliente sin Studio.
// Código real de ../../src sobre pruebas/qa_roblox.luau y doble_sonido.luau: reloj falso, Sound con duración y fundidos.
//   --sin        hace como si los sonidos propios no estuvieran instalados
//   --codex      sin los propios, pero con las 32 grabaciones de la tanda del 24 (lo que se oye hoy en Studio)
//   --ambientes prueba con los 31 archivos opcionales (recursos/sonidos/ambientes_opcionales)
//   --registro   guarda todo lo que ha sonado (instante, archivo, volumen, tono y distancia) para mezclarlo con mezcla.js
const fs=require('fs'),path=require('path'),cp=require('child_process'),os=require('os');
const H=__dirname.replace(/\\/g,'/'),SRC=H+'/../../src',LUAU=(process.env.LUAU || 'luau');
let a=process.argv.slice(2);const codex=a.includes('--codex'),sin=codex||a.includes('--sin');let reg=null;const r=a.indexOf('--registro');if(r>=0){reg=a[r+1];a.splice(r,2)}const amb=a.includes('--ambientes'),EXTRA=H+'/../../recursos/sonidos/ambientes_opcionales';a=a.filter(x=>x!=='--sin'&&x!=='--codex'&&x!=='--ambientes');
const rd=p=>fs.readFileSync(p,'utf8').replace(/^\uFEFF/,'').replace(/\r\n/g,'\n');
const ls=t=>{let n=0;while(t.includes(']'+'='.repeat(n)+']'))n++;const e='='.repeat(n);return `[${e}[\n${t}]${e}]`};
const walk=d=>fs.readdirSync(d,{withFileTypes:true}).flatMap(x=>x.isDirectory()?walk(d+'/'+x.name):[d+'/'+x.name]);
const rows=[];
for(const [f,t] of [['shared','shared'],['client/Client','client/Client']])for(const p of walk(SRC+'/'+f).sort()){if(!/\.luau$/.test(p))continue;rows.push(`["${t+p.slice((SRC+'/'+f).length).replace(/\.luau$/,'')}"] = ${ls(rd(p))},`)}
if(amb){const i=rows.findIndex(x=>x.startsWith('["shared/Config/SonidosArchivos"]'));rows[i]=`["shared/Config/SonidosArchivos"] = ${ls(rd(EXTRA+'/SonidosArchivos.luau'))},`}
rows.push(`["pruebas/cuevas_reales"] = ${ls(rd(H+'/cuevas_reales.luau'))},`);
rows.push(`["client/Audio"] = ${ls(rd(SRC+'/client/Audio.client.luau'))},`);
// Módulos de otros lotes que ya existen en sus carpetas: se prueban con el de verdad
const L=path.resolve(H,'../../..').replace(/\\/g,'/');
for(const [n,p] of [['shared/CapaEventos',L+'/claude-tanda-2512/src/shared/CapaEventos.luau'],['shared/PicarEventos',L+'/entregas/minerales-2512/entrega-3-tacto/src/shared/PicarEventos.luau'],['shared/PicarEventos',L+'/claude-minerales-2512/src/shared/PicarEventos.luau'],['shared/MecaEventos',L+'/claude-mecas-2512/src/shared/Mecha/MecaEventos.luau']])
 if(!rows.some(x=>x.startsWith(`["${n}"]`))&&fs.existsSync(p))rows.push(`["${n}"] = ${ls(rd(p))},`);
const pre='local SOURCES = {\n'+rows.join('\n')+'\n}\n'+rd(H+'/../qa_roblox.luau').replace(/\nreturn H\s*$/,'\n')+'\nlocal INSTALADOS, CODEX = '+(!sin)+', '+codex+'\n'+rd(H+'/doble_sonido.luau');
const T=fs.readdirSync(H).filter(f=>(a.length?a.some(x=>f.includes(x))&&/^(qa|escenas).*\.luau$/.test(f):/^qa_.*\.luau$/.test(f))).sort();
// La carpeta de sonidos y su lista tienen que decir lo mismo
{const hay=[H+'/../../recursos/sonidos/drillverse_2512',...(amb?[EXTRA+'/drillverse_2512']:[])].flatMap(d=>fs.readdirSync(d)).filter(f=>f.endsWith('.ogg')).map(f=>f.slice(0,-4)).sort(),lista=[...rd(amb?EXTRA+'/SonidosArchivos.luau':SRC+'/shared/Config/SonidosArchivos.luau').matchAll(/^\t\t(?:\["([^"]+)"\]|(\w+)) = \{/gm)].map(m=>m[1]||m[2]).sort();
 const falta=lista.filter(x=>!hay.includes(x)),sobra=hay.filter(x=>!lista.includes(x));console.log('Archivos:',hay.length,'en la carpeta,',lista.length,'en la lista'+(falta.length?'. FALTAN '+falta:'')+(sobra.length?'. SOBRAN '+sobra:''));if(falta.length||sobra.length)process.exitCode=1;var descuadre=falta.length+sobra.length>0}
const tmp=fs.mkdtempSync(os.tmpdir()+'/qa-audio-');let mal=[],registro='';
for(const t of T){const out=tmp+'/'+t;fs.writeFileSync(out,pre+'\n'+rd(H+'/'+t)+'\nFIN()\n');
 const r=cp.spawnSync(LUAU,[out],{encoding:'utf8',maxBuffer:4e8,timeout:90000});const l=(r.stdout||'').split('\n');
 registro+=l.filter(x=>x.startsWith('@')).join('\n')+'\n';console.log('\n=== '+t+(codex?' (con las grabaciones del 24)':sin?' (sin los sonidos propios)':''));console.log(l.filter(x=>!x.startsWith('@')).join('\n').trimEnd());
 if(r.status!==0){if(r.status===null)console.log("  FALLA: colgada, cortada a los 90 s");console.log((r.stderr||'').slice(0,2500));mal.push(t)}}
if(reg)fs.writeFileSync(reg,registro);fs.rmSync(tmp,{recursive:true,force:true});
console.log('\nResumen:',T.length-mal.length,'de',T.length,'suites bien'+(mal.length?'. Fallan '+mal.join(', '):''));process.exit(mal.length||descuadre?1:0);
