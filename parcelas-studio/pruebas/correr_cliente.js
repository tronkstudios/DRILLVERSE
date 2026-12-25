// node correr_cliente.js [--base <src>] [--capa <src>] [filtro]   Pruebas de controladores del cliente sin Studio.
// Código real de ../src (o de --base, con los archivos de --capa por encima) sobre qa_roblox.luau + cli_roblox.luau.
const fs=require('fs'),path=require('path'),cp=require('child_process'),os=require('os');
const H=__dirname.replace(/\\/g,'/');let a=process.argv.slice(2);
const opt=n=>{const i=a.indexOf(n);if(i<0)return null;return a.splice(i,2)[1]};
const base=opt('--base')||H+'/../src',capa=opt('--capa');
const LUAU=(process.env.LUAU || 'luau');
const rd=p=>fs.readFileSync(p,'utf8').replace(/^\uFEFF/,'').replace(/\r\n/g,'\n');
const ls=t=>{let n=0;while(t.includes(']'+'='.repeat(n)+']'))n++;const e='='.repeat(n);return `[${e}[\n${t}]${e}]`};
const walk=d=>!fs.existsSync(d)?[]:fs.readdirSync(d,{withFileTypes:true}).flatMap(x=>x.isDirectory()?walk(d+'/'+x.name):[d+'/'+x.name]);
const src={};
for(const root of [base,capa].filter(Boolean))for(const [f,t] of [['shared','shared'],['server/Server','server'],['client/Client','client']])for(const p of walk(root+'/'+f)){
 if(!/\.luau$/.test(p))continue;const rel=t+p.slice((root+'/'+f).length).replace(/\.luau$/,'');
 if(/(\/init|\.server|\.client)$/.test(rel))continue;src[rel]=rd(p)}
let qa=rd(H+'/qa_roblox.luau');const i=qa.indexOf('local CF = {}'),j=qa.indexOf('local Color3 = {}');
if(i<0||j<0)throw new Error('qa_roblox.luau ha cambiado: no encuentro su CFrame');
qa=qa.slice(0,i)+rd(H+'/cf_real.luau')+qa.slice(j);
const pre='local SOURCES = {\n'+Object.keys(src).sort().map(k=>`["${k}"] = ${ls(src[k])},`).join('\n')+'\n}\n'+qa+'\n'+rd(H+'/cli_roblox.luau');
const T=fs.readdirSync(H).filter(f=>/^cli_.*\.luau$/.test(f)&&f!=='cli_roblox.luau'&&(!a.length||a.some(x=>f.includes(x)))).sort();
const tmp=fs.mkdtempSync(os.tmpdir()+'/cli-');const mal=[];
console.log('Código probado:',base+(capa?' + '+capa:''));
for(const t of T){const out=tmp+'/'+t;fs.writeFileSync(out,pre+'\n'+rd(H+'/'+t));
 const r=cp.spawnSync(LUAU,[out],{encoding:'utf8',maxBuffer:1e8,timeout:600000});
 console.log('\n=== '+t);console.log((r.stdout||'').trimEnd());if(r.status){console.log((r.stderr||'').slice(0,1500));mal.push(t)}}
fs.rmSync(tmp,{recursive:true,force:true});
console.log('\nResumen:',T.length-mal.length,'de',T.length,'suites bien'+(mal.length?'. Fallan '+mal.join(', '):''));process.exit(mal.length?1:0);
