// ¿alguna torre o rampa pisa una ruta de la luciérnaga o un mojón?
const E=JSON.parse(require('fs').readFileSync(process.argv[2]||((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/')+'Copias locales/entregas/exploracion-2512/hitos.json','utf8'));
const lados=(process.argv[3]||'-1,-1,-1,1,1,1,1,1,1,-1,1,-1').split(',').map(Number);const RU=JSON.parse(require('fs').readFileSync('rutas.json','utf8'));
let mal=0;for(const t of E.filter(e=>e.tipo==='mirador')){const l=lados[t.bioma-1];const en=(x,z)=>(Math.abs(x-t.x)<7&&Math.abs(z-t.z)<7)?'torre':(Math.abs(x-t.x)<4&&(z-t.z)*l>5&&(z-t.z)*l<21)?'rampa':null;
 for(const id in RU)for(let i=1;i<RU[id].length;i++){const a=RU[id][i-1],b=RU[id][i],L=Math.hypot(b[0]-a[0],b[2]-a[2]);for(let s=0;s<=L;s++){const x=a[0]+(b[0]-a[0])*s/L,z=a[2]+(b[2]-a[2])*s/L,q=en(x,z);if(q){console.log('torre',t.bioma,'pisa la ruta del hito',id,'con la',q,'en',x.toFixed(0),z.toFixed(0));mal++;s=1e9;i=1e9}}}
 for(const m of E.filter(e=>e.tipo==='mojon'))if(Math.hypot(m.x-t.x,m.z-t.z)<9||en(m.x,m.z)){console.log('torre',t.bioma,'encima del mojón',m.bioma);mal++}
 for(const h of E.filter(e=>e.tipo==='hito'))if(Math.hypot(h.x-t.x,h.z-t.z)<24||Math.hypot(h.x-t.x,h.z-t.z-l*24)<16){console.log('torre',t.bioma,'junto al hito',h.bioma);mal++}}
console.log(mal?mal+' choques':'ninguna torre pisa una ruta, un mojón ni un hito');
