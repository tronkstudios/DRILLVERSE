// const ed=require('./ed.js')(carpeta) ; ed('archivo',[[antes,después],...]) : sustituciones exactas (una vez cada una), respetando los finales de línea
const fs=require('fs'),path=require('path');
module.exports=(f,pairs)=>{const p=path.resolve(__dirname,'../src',f);let t=fs.readFileSync(p,'utf8');const crlf=t.includes('\r\n');t=t.replace(/\r\n/g,'\n');
 for(const [a,b] of pairs){const n=t.split(a).length-1;if(n!==1)throw new Error(f+': '+n+' veces: '+a.slice(0,90));t=t.replace(a,()=>b)}
 fs.writeFileSync(p,crlf?t.replace(/\n/g,'\r\n'):t);console.log('ok',f,pairs.length)};
