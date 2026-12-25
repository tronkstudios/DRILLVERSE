// node pruebas/subir_punto.js 4 : trae el punto N del integrador (entregas\claude-tanda-2512\fuentes-puntoN) a la rama «punto» y lo mezcla con lo mío
const fs=require('fs'),path=require('path'),{execFileSync}=require('child_process');
const n=process.argv[2],W=path.resolve(__dirname,'..'),P=path.resolve(W,'../entregas/claude-tanda-2512/fuentes-punto'+n);
if(!n||!fs.existsSync(P))throw new Error('no existe '+P);
const git=(...a)=>execFileSync('git',a,{cwd:W,encoding:'utf8',stdio:['ignore','pipe','pipe']});
if(git('status','--porcelain').trim())throw new Error('hay cambios sin guardar en git');
const firma='\n\nCo-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>';
git('checkout','-q','punto');
for(const d of ['src','pruebas','mapa'])if(fs.existsSync(path.join(P,d)))fs.cpSync(path.join(P,d),path.join(W,d),{recursive:true,force:true});
git('add','-A');
if(git('status','--porcelain').trim())git('commit','-qm','Punto '+n+' del integrador'+firma);
git('tag','-f','base-p'+n);git('checkout','-q','master');
try{console.log(git('merge','punto','-m','Mezcla del punto '+n+' del integrador'+firma).split('\n').slice(-3).join('\n'))}catch(e){console.log(e.stdout,e.stderr);process.exit(1)}
