// node correr.js [--base] [filtro]   Pruebas del servidor sin Studio: código real de ../src sobre qa_roblox.luau
const fs=require('fs'),path=require('path'),cp=require('child_process'),os=require('os');
const H=__dirname.replace(/\\/g,'/'),L=path.resolve(H,'../..').replace(/\\/g,'/');
let a=process.argv.slice(2);const base=a.includes('--base');a=a.filter(x=>x!=='--base');
const SRC=base?L+'/Codex-Arte-Economia-20261224/parcelas-studio/src':H+'/../src';
const LUAU=(process.env.LUAU || 'luau');
const rd=p=>fs.readFileSync(p,'utf8').replace(/^\uFEFF/,'').replace(/\r\n/g,'\n');
const ls=t=>{let n=0;while(t.includes(']'+'='.repeat(n)+']'))n++;const e='='.repeat(n);return `[${e}[\n${t}]${e}]`};
const walk=d=>fs.readdirSync(d,{withFileTypes:true}).flatMap(x=>x.isDirectory()?walk(d+'/'+x.name):[d+'/'+x.name]);
const rows=[];
for(const [f,t] of [['shared','shared'],['server/Server','server']])for(const p of walk(SRC+'/'+f).sort()){
 if(!/\.luau$/.test(p))continue;const rel=t+p.slice((SRC+'/'+f).length).replace(/\.luau$/,'');
 if(/(\/init|\.server|\.client)$/.test(rel))continue;rows.push(`["${rel}"] = ${ls(rd(p))},`)}
const QA=rd(H+'/qa_roblox.luau'),i=QA.indexOf('local CF = {}'),j=QA.indexOf('local Color3 = {}');
if(i<0||j<0)throw new Error('qa_roblox.luau ha cambiado: no encuentro su CFrame');
const src='local SOURCES = {\n'+rows.join('\n')+'\n}\n',pre=src+QA;
const preReal=src+QA.slice(0,i)+rd(H+'/cf_real.luau')+QA.slice(j); // suites con «CFRAME REAL»: con giros de verdad
const T=fs.readdirSync(H).filter(f=>/^qa_.*\.luau$/.test(f)&&f!=='qa_roblox.luau'&&(!a.length||a.some(x=>f.includes(x)))).sort();
const tmp=fs.mkdtempSync(os.tmpdir()+'/qa-');let mal=[];
console.log('Código probado:',base?'BASE (Codex 24-12)':'mi copia');
for(const t of T){const out=tmp+'/'+t;const s=rd(H+'/'+t);fs.writeFileSync(out,(s.includes('CFRAME REAL')?preReal:pre)+'\n'+s);
 const r=cp.spawnSync(LUAU,[out],{encoding:'utf8',maxBuffer:1e8,timeout:600000});
 console.log('\n=== '+t);console.log(r.stdout.trimEnd());if(r.status){console.log((r.stderr||'').slice(0,1500));mal.push(t)}}
fs.rmSync(tmp,{recursive:true,force:true});
console.log('\nResumen:',T.length-mal.length,'de',T.length,'suites bien'+(mal.length?'. Fallan '+mal.join(', '):''));process.exit(mal.length?1:0);
