// node pruebas/practica/correr.js [filtro]   El combate de práctica sin Studio: el código real de ../../src sobre dobles3d.luau
const fs=require('fs'),path=require('path'),cp=require('child_process'),os=require('os');
const H=__dirname.replace(/\\/g,'/'),SRC=path.resolve(H,'../../src').replace(/\\/g,'/');
const LUAU=(process.env.LUAU || 'luau');
const rd=p=>fs.readFileSync(p,'utf8').replace(/^\uFEFF/,'').replace(/\r\n/g,'\n');
const ls=t=>{let n=0;while(t.includes(']'+'='.repeat(n)+']'))n++;const e='='.repeat(n);return `[${e}[\n${t}]${e}]`};
const walk=d=>fs.readdirSync(d,{withFileTypes:true}).flatMap(x=>x.isDirectory()?walk(d+'/'+x.name):[d+'/'+x.name]);
// Una suite puede empezar con «-- @con otro.luau»: ese archivo va delante.
const suite=f=>rd(H+'/'+f).replace(/^-- @con (\S+)$/m,(m,x)=>rd(H+'/'+x));
const rows=[];
for(const [f,t] of [['shared','shared'],['client/Client','client'],['server/Server','server']])for(const p of walk(SRC+'/'+f).sort()){
 if(!/\.luau$/.test(p))continue;const rel=t+p.slice((SRC+'/'+f).length).replace(/\.luau$/,'');
 if(/(\/init|\.server|\.client)$/.test(rel))continue;rows.push(`["${rel}"] = ${ls(rd(p))},`)}
// arranque_*.luau: las líneas tal cual van en init.client e init.server; la suite las ejecuta con ARRANQUES[nombre].
const arr=fs.readdirSync(H).filter(f=>/^arranque_.*\.luau$/.test(f)).map(f=>`["${f.slice(9,-5)}"] = ${ls(rd(H+'/'+f))},`);
const pre='local SOURCES = {\n'+rows.join('\n')+'\n}\nARRANQUES = {\n'+arr.join('\n')+'\n}\nPERMISOS = (function()\n'+rd(H+'/permisos.luau')+'\nend)()\n'+rd(H+'/dobles3d.luau');
const only=process.argv.slice(2);
const T=fs.readdirSync(H).filter(f=>/^p_.*\.luau$/.test(f)&&(!only.length||only.some(x=>f.includes(x)))).sort();
const tmp=fs.mkdtempSync(os.tmpdir()+'/practica-');const mal=[];
for(const t of T){const out=tmp+'/'+t;fs.writeFileSync(out,pre+'\n'+suite(t));
 const at=pre.split('\n').length;
 const r=cp.spawnSync(LUAU,[out],{encoding:'utf8',maxBuffer:1e8,timeout:600000});
 console.log('\n=== '+t);console.log(r.stdout.trimEnd());
 if(r.status){console.log((r.stderr||'').slice(0,2600).replace(new RegExp(t.replace('.','\\.')+':(\\d+)','g'),(m,n)=>+n>at?t+':'+(n-at):m));mal.push(t)}}
fs.rmSync(tmp,{recursive:true,force:true});
console.log('\nResumen:',T.length-mal.length,'de',T.length,'suites bien'+(mal.length?'. Fallan '+mal.join(', '):''));process.exit(mal.length?1:0);
