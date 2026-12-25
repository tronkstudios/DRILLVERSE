// node pruebas/finales.js [arreglar] : que cada archivo cambiado conserve los finales de línea que tenía en el punto 1 (los lotes se juntan con una mezcla a tres bandas)
const fs=require('fs'),path=require('path');
const base=path.resolve(__dirname,'../../entregas/claude-tanda-2512/fuentes-punto1/src'),mine=path.resolve(__dirname,'../src');
const walk=d=>fs.readdirSync(d,{withFileTypes:true}).flatMap(x=>x.isDirectory()?walk(d+'/'+x.name):[d+'/'+x.name]);
let bad=0;
for(const f of walk(mine)){
	const b=base+f.slice(mine.length);if(!fs.existsSync(b))continue;
	const A=fs.readFileSync(b,'utf8'),B=fs.readFileSync(f,'utf8');if(A===B)continue;
	const count=t=>({crlf:(t.match(/\r\n/g)||[]).length,lf:(t.match(/(?<!\r)\n/g)||[]).length});
	const a=count(A),c=count(B),want=a.crlf>a.lf;
	const mixed=want?c.lf>a.lf:c.crlf>a.crlf;
	if(mixed){bad++;console.log('distinto',f.slice(mine.length+1),JSON.stringify({punto1:a,ahora:c}));
		if(process.argv[2]==='arreglar'&&(a.lf===0||a.crlf===0)){fs.writeFileSync(f,want?B.replace(/\r?\n/g,'\r\n'):B.replace(/\r\n/g,'\n'));console.log('  arreglado')}}
}
console.log(bad?bad+' archivos con finales distintos':'finales de línea iguales que en el punto 1');
