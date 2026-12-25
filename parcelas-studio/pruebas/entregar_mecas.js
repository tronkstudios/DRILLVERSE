// node pruebas/entregar_mecas.js [no=trozo,trozo] : copia a entregas\mecas-2512 lo que cambia respecto al punto 3 (src y
// pruebas) y ensaya la mezcla a tres bandas con la copia viva del integrador, sin escribir en ella.
const fs=require('fs'),path=require('path'),os=require('os'),{execFileSync}=require('child_process');
const W=path.resolve(__dirname,'..'),E=path.resolve(W,'../entregas/mecas-2512'),T=path.resolve(W,'../entregas/claude-tanda-2512'),V=path.resolve(W,'../claude-tanda-2512');
const B=path.join(T,(process.argv.find(a=>a.startsWith('base='))||'base=fuentes-punto5').slice(5));
const no=((process.argv.find(a=>a.startsWith('no='))||'no=').slice(3)).split(',').filter(Boolean);
const walk=(d,b='')=>fs.existsSync(path.join(d,b))?fs.readdirSync(path.join(d,b),{withFileTypes:true}).flatMap(x=>x.isDirectory()?walk(d,b+x.name+'/'):[b+x.name]):[];
const rd=p=>fs.readFileSync(p),lf=p=>fs.readFileSync(p,'utf8').replace(/\r\n/g,'\n');
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'mezcla-'));let mal=0;
for(const d of ['src','pruebas'])fs.rmSync(path.join(E,d),{recursive:true,force:true});
for(const raiz of ['src/','pruebas/'])for(const f of walk(W,raiz)){
 if(/economia\/salida|\.png$/.test(f)||no.some(n=>f.includes(n)))continue;
 const b=path.join(B,f),m=path.join(W,f);if(fs.existsSync(b)&&Buffer.compare(rd(b),rd(m))===0)continue;
 if(raiz==='pruebas/'&&fs.existsSync(b)===false&&!/meca|hangar|visor|entregar_mecas/i.test(f))continue;
 fs.mkdirSync(path.dirname(path.join(E,f)),{recursive:true});fs.copyFileSync(m,path.join(E,f));
 let nota=fs.existsSync(b)?'cambiado':'nuevo';
 if(raiz==='src/'){const v=path.join(V,f);
  if(fs.existsSync(v)&&fs.existsSync(b)){const p=['mio','base','viva'].map(n=>path.join(tmp,n));fs.writeFileSync(p[0],lf(m));fs.writeFileSync(p[1],lf(b));fs.writeFileSync(p[2],lf(v));
   let c=0;try{execFileSync('git',['merge-file','-p','--quiet',...p],{stdio:['ignore','ignore','ignore']})}catch(e){c=e.status}
   nota+=lf(b)===lf(v)?', igual en la copia viva':c?`, ${c} CONFLICTOS con la copia viva`:', se mezcla sin conflictos';if(c)mal++}
  else if(fs.existsSync(v))nota+=', OJO: ya está en la copia viva';
  const crlf=t=>(t.match(/\r\n/g)||[]).length;if(fs.existsSync(b)){const x=rd(b).toString(),y=rd(m).toString();if((crlf(x)>0)!==(crlf(y)>0))nota+=', OJO: finales de línea distintos'}}
 console.log(nota.padEnd(44),f)}
fs.rmSync(tmp,{recursive:true,force:true});console.log(mal?mal+' archivos con conflicto':'sin conflictos con la copia viva');
// El generador lleva dentro el módulo del hangar: se pone al día aquí para que los dos levanten siempre lo mismo.
execFileSync(process.execPath,[path.join(W,'pruebas/visor/hangar.js'),'--generador'],{stdio:'ignore'});
{const g=lf(path.join(E,'generador/hangar.luau')),m=lf(path.join(W,'src/server/Server/Services/HangarMecas.luau')).trim();
console.log(g.includes(m)?'generador: mismo hangar que el servidor':'OJO: el generador no lleva el mismo hangar que el servidor')}
