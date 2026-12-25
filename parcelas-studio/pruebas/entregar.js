// node pruebas/entregar.js p=4 [no=ruta,ruta] [solo=ruta,ruta] : copia a entregas\tutorial-ui-2512 lo que cambia respecto al punto 4 (src y pruebas)
// y ensaya la mezcla a tres bandas con la copia viva del integrador, sin escribir en ella.
const fs=require('fs'),path=require('path'),{execFileSync}=require('child_process'),crypto=require('crypto');
const arg=k=>((process.argv.find(a=>a.startsWith(k+'='))||k+'=').slice(k.length+1));const P=arg('p');if(!P)throw new Error('falta p=<punto del integrador>');
const W=path.resolve(__dirname,'..'),E=path.resolve(W,'../entregas/tutorial-ui-2512'),B=path.resolve(W,'../entregas/claude-tanda-2512/fuentes-punto'+P),V=path.resolve(W,'../claude-tanda-2512');
const no=arg('no').split(',').filter(Boolean),solo=arg('solo').split(',').filter(Boolean);
const git=(...a)=>execFileSync('git',a,{cwd:W,encoding:'utf8'});
if(git('status','--porcelain').trim())throw new Error('hay cambios sin guardar en git');
const base='base-p'+P;
const files=git('-c','core.quotepath=off','diff','--name-status','--no-renames',base,'HEAD','--','src','pruebas').trim().split('\n').map(l=>l.split('\t'));
for(const d of ['src','pruebas'])fs.rmSync(path.join(E,d),{recursive:true,force:true});
const tmp=fs.mkdtempSync(path.join(require('os').tmpdir(),'mezcla-'));let bad=0;const rows=[];
for(const [st,f] of files){
	if(no.some(n=>f.endsWith(n))||solo.length&&!solo.some(n=>f.endsWith(n)))continue;
	if(st==='D'){rows.push([f,'borrado','']);continue}
	const from=path.join(W,f),to=path.join(E,f);fs.mkdirSync(path.dirname(to),{recursive:true});fs.copyFileSync(from,to);
	let mezcla='';
	if(f.startsWith('src/')){
		const b=path.join(B,f),v=path.join(V,f);
		if(!fs.existsSync(v))mezcla='nuevo';
		else if(!fs.existsSync(b))mezcla='OJO: ya existe en la copia viva y no en el punto '+P+'';
		else{
			const lf=p=>fs.readFileSync(p,'utf8').replace(/\r\n/g,'\n');
			const p=['mio','base','viva'].map(n=>path.join(tmp,n));fs.writeFileSync(p[0],lf(from));fs.writeFileSync(p[1],lf(b));fs.writeFileSync(p[2],lf(v));
			let conf=0;try{execFileSync('git',['merge-file','-p','--quiet',...p],{stdio:['ignore','ignore','ignore']})}catch(e){conf=e.status}
			mezcla=lf(b)===lf(v)?'sin cambios del integrador: se copia tal cual':conf?`${conf} CONFLICTOS con la copia viva`:'se mezcla con la copia viva sin conflictos';
			if(conf)bad++;
		}
	}
	rows.push([f,st==='A'?'nuevo':'cambiado',mezcla,crypto.createHash('md5').update(fs.readFileSync(to)).digest('hex').slice(0,8)]);
}
fs.rmSync(tmp,{recursive:true,force:true});
for(const r of rows)console.log(r.join(' | '));
console.log(bad?bad+' archivos con conflictos':'0 conflictos');
