// Sitio libre y llano para el mojón de cada hito: junto al primer tramo de la ruta, en el borde de la avenida.
const andar=require('./andar.js');const rutas=JSON.parse(require('fs').readFileSync('rutas.json'));
const REG=[{ids:[1,2,3,4],b:[-280,280,-720,70],s:[0,-300,4]},{ids:[5,6,7,8],b:[-256,256,-1490,-716],s:[0,-1000,-39.5]},{ids:[9,10,11,12],b:[-300,300,-2090,-1480],s:[0,-1810,40.5]}];
const P=andar.partes().filter(q=>q.t<1&&q.n!=='Ground');
for(const g of REG){const A=andar({x0:g.b[0],x1:g.b[1],z0:g.b[2],z1:g.b[3]});const Q=A.relleno(...g.s);
 for(const id of g.ids){const r=rutas[id],a=r[0],b=r[1],d=Math.hypot(b[0]-a[0],b[2]-a[2]),ux=(b[0]-a[0])/d,uz=(b[2]-a[2])/d;let best=null;
  for(let t=8;t<=Math.min(d,30);t+=1)for(const o of[-6,-5,-4,4,5,6]){const x=a[0]+ux*t-uz*o,z=a[2]+uz*t+ux*o;let ok=true,lo=1e9,hi=-1e9;
   for(let i=-2;i<=2&&ok;i+=1)for(let j=-2;j<=2;j+=1){const e=Q.alcanza(x+i,z+j);if(!e){ok=false;break}lo=Math.min(lo,e.y);hi=Math.max(hi,e.y)}
   if(!ok||hi-lo>.7||Math.abs(x)<14)continue;const y=Q.alcanza(x,z).y;
   let est=0;for(const q of P){const ex=(Math.abs(q.r[0])*q.s[0]+Math.abs(q.r[1])*q.s[1]+Math.abs(q.r[2])*q.s[2])/2,ey=(Math.abs(q.r[3])*q.s[0]+Math.abs(q.r[4])*q.s[1]+Math.abs(q.r[5])*q.s[2])/2,ez=(Math.abs(q.r[6])*q.s[0]+Math.abs(q.r[7])*q.s[1]+Math.abs(q.r[8])*q.s[2])/2;if(q.p[1]+ey<y+.5||q.p[1]-ey>y+5)continue;const dx=Math.max(0,Math.abs(q.p[0]-x)-ex),dz=Math.max(0,Math.abs(q.p[2]-z)-ez);if(dx*dx+dz*dz<5)est++}
   const c=est*20+Math.abs(Math.abs(x)-18)+(hi-lo)*4+Math.abs(Math.abs(o)-5);if(!best||c<best.c)best={c,x:Math.round(x),y:+y.toFixed(1),z:Math.round(z),est,des:+(hi-lo).toFixed(1),q:Q.alcanza(x,z).q.path+'/'+Q.alcanza(x,z).q.n}}
  console.log(id,JSON.stringify(best))}}
