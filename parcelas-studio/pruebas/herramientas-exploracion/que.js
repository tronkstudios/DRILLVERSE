// node que.js x z [x z ...] : capas de suelo en ese punto (altura, nombre, ruta)
const andar=require('./andar.js');const v=process.argv.slice(2).map(Number);
for(let i=0;i<v.length;i+=2){const x=v[i],z=v[i+1];const A=andar({x0:x-2,x1:x+2,z0:z-2,z1:z+2,c:1});const id=A.ix(x+.1,z+.1);const lista=[];
 const P=andar.partes().filter(q=>q.cc);
 console.log('('+x+','+z+')',A.pisos[id].map(p=>p[0].toFixed(2)+' '+p[1].path+'/'+p[1].n+' ['+p[1].c+' '+p[1].s.map(t=>t.toFixed(0)).join('x')+' t'+p[1].t+']').join(' | '))}
