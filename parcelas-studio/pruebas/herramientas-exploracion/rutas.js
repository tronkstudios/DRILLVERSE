// node rutas.js : camino a pie desde la avenida (cualquier punto de ella) hasta cada hito, con pocos puntos
const andar=require('./andar.js');
const H={1:[-84,8,-351],2:[76,0,-350],3:[-207,1,-478],4:[92,1,-470],5:[-152,-28,-880],6:[86,-40,-846],7:[-124,-40,-1404],8:[54,-40,-1412],9:[-104,40,-1810],10:[46,40,-1772],11:[-172,40,-1810],12:[50,40,-1850]};
// la avenida de cada región: de z0 a z1 en x = 0
const REG=[{ids:[1,2,3,4],b:[-280,280,-720,70],s:[0,-300,4],av:[-100,-690]},{ids:[5,6,7,8],b:[-256,256,-1490,-716],s:[0,-1000,-39.5],av:[-900,-1420]},{ids:[9,10,11,12],b:[-300,300,-2090,-1480],s:[0,-1810,40.5],av:[-1560,-2000]}];
const out={};
for(const g of REG){const A=andar({x0:g.b[0],x1:g.b[1],z0:g.b[2],z1:g.b[3]});
 for(const id of g.ids){const h=H[id];
  // Desde el hito hacia fuera: la primera celda de la avenida que se alcanza por el camino más corto
  const Q=A.relleno(h[0],h[2],h[1]);let best=null;const base=A.relleno(...[g.s[0],g.s[1],g.s[2]]);
  for(let z=g.av[0];z>=g.av[1];z-=4){const a=Q.alcanza(0,z);const b=base.alcanza(0,z);if(a&&b&&(!best||a.d<best.d))best={d:a.d,z,y:a.y}}
  if(!best){console.log(id,'SIN RUTA');continue}
  let r=Q.ruta(0,best.z,best.y,4); // va de la avenida (0,z) al hito
  const k=r.findIndex(p=>Math.abs(p[0])>=8);r=r.slice(Math.max(0,k-1));r[r.length-1]=[h[0],h[1],h[2]];
  // Ramer-Douglas-Peucker en planta, y se comprueba que cada tramo recto se puede andar
  const pisable=(p,q)=>{const d=Math.hypot(q[0]-p[0],q[2]-p[2]),n=Math.max(2,Math.ceil(d));let y=p[1];for(let i=1;i<=n;i++){const t=i/n;const e=Q.alcanza(p[0]+(q[0]-p[0])*t,p[2]+(q[2]-p[2])*t,y,3.4);if(!e)return false;y=e.y}return true};
  const rdp=(a,b,tol)=>{let m=0,k=-1;const[ax,,az]=r[a],[bx,,bz]=r[b];const L=Math.hypot(bx-ax,bz-az)||1;for(let i=a+1;i<b;i++){const d=Math.abs((bx-ax)*(az-r[i][2])-(ax-r[i][0])*(bz-az))/L;if(d>m){m=d;k=i}}return m>tol||(k>0&&b-a>2&&!pisable(r[a],r[b]))?[...rdp(a,k,tol),...rdp(k,b,tol).slice(1)]:[r[a],r[b]]};
  let s=rdp(0,r.length-1,3);
  // quita puntos intermedios sobrantes
  for(let c=true;c;){c=false;for(let i=1;i<s.length-1;i++)if(pisable(s[i-1],s[i+1])){s.splice(i,1);c=true;break}}
  let L=0,mal=0;for(let i=1;i<s.length;i++){L+=Math.hypot(s[i][0]-s[i-1][0],s[i][2]-s[i-1][2]);if(!pisable(s[i-1],s[i]))mal++}
  out[id]=s.map(p=>p.map(v=>Math.round(v)));console.log(id,'largo',L.toFixed(0),'tramos',s.length-1,'sin andar',mal,JSON.stringify(out[id]))}}
require('fs').writeFileSync('rutas.json',JSON.stringify(out));
