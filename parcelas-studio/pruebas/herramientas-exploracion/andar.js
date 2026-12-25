// Mapa de suelos pisables por capas y relleno desde la senda. Uso como módulo: andar({x0,x1,z0,z1,c}) -> {pisos, alcanza(x,z,y), ruta(...)}
const M=require('./mundo.js');
const F=process.env.LUGAR||((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/')+"Copias locales/entregas/claude-tanda-2512/DRILLVERSE-Tanda-2512-punto1.rbxl";
let cache;const partes=()=>cache||(cache=M(F).parts);
module.exports=function andar({x0,x1,z0,z1,c=2,subir=2.1,bajar=8,alto=5.2,filtro=null,extra=[]}){
 const w=Math.round((x1-x0)/c),h=Math.round((z1-z0)/c),cel=Array.from({length:w*h},()=>[]);
 for(const q of partes().concat(extra)){if(!q.cc)continue;if(filtro&&!filtro(q))continue;const [sx,sy,sz]=q.s,r=q.r,p=q.p;
  const ex=(Math.abs(r[0])*sx+Math.abs(r[1])*sy+Math.abs(r[2])*sz)/2,ez=(Math.abs(r[6])*sx+Math.abs(r[7])*sy+Math.abs(r[8])*sz)/2;
  if(p[0]+ex<x0||p[0]-ex>x1||p[2]+ez<z0||p[2]-ez>z1)continue;
  const i0=Math.max(0,Math.floor((p[0]-ex-x0)/c)),i1=Math.min(w-1,Math.floor((p[0]+ex-x0)/c)),j0=Math.max(0,Math.floor((p[2]-ez-z0)/c)),j1=Math.min(h-1,Math.floor((p[2]+ez-z0)/c));
  const cuña=q.c==='WedgePart';
  for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++){const wx=x0+(i+.5)*c-p[0],wz=z0+(j+.5)*c-p[2];
   let t0=-1e9,t1=1e9,ok=true;
   for(let a=0;a<3;a++){const ax=[r[a],r[3+a],r[6+a]];const o=ax[0]*wx+ax[2]*wz,d=ax[1],half=q.s[a]/2;
    if(Math.abs(d)<1e-5){if(Math.abs(o)>half){ok=false;break}}else{let u=(-half-o)/d,v=(half-o)/d;if(u>v)[u,v]=[v,u];if(u>t0)t0=u;if(v<t1)t1=v;if(t0>t1){ok=false;break}}}
   if(!ok)continue;
   if(cuña){ // cara inclinada: y_local <= (z_local/sz)*sy  (alta en +Z local)
    // semiespacio  y/sy - z/sz <= 0  en local
    const oy=r[1]*wx+r[7]*wz,oz=r[2]*wx+r[8]*wz,dy=r[4],dz=r[5];const A=dy/sy-dz/sz,B=oy/sy-oz/sz;
    if(Math.abs(A)<1e-6){if(B>0)continue}else{const t=-B/A;if(A>0)t1=Math.min(t1,t);else t0=Math.max(t0,t);if(t0>t1)continue}}
   cel[j*w+i].push([q.n==='Ground'&&!/Montanas/.test(q.path)?-1000:p[1]+t0,p[1]+t1,q])}}
 // pisos: techos de intervalos con hueco libre encima
 const pisos=cel.map(L=>{if(!L.length)return[];L.sort((a,b)=>a[0]-b[0]);const out=[];let lo=L[0][0],hi=L[0][1],q=L[0][2];for(let k=1;k<L.length;k++){const[a,b,qq]=L[k];if(a-hi>=alto){out.push([hi,q]);lo=a;hi=b;q=qq}else if(b>hi){hi=b;q=qq}}out.push([hi,q]);return out});
 const ix=(x,z)=>{const i=Math.floor((x-x0)/c),j=Math.floor((z-z0)/c);return i<0||j<0||i>=w||j>=h?-1:j*w+i};
 const centro=id=>[x0+(id%w+.5)*c,z0+(Math.floor(id/w)+.5)*c];
 function relleno(x,z,y){const prev=new Map();const s=ix(x,z);let k=-1,best=1e9;(pisos[s]||[]).forEach((p,n)=>{const d=Math.abs(p[0]-y);if(d<best){best=d;k=n}});if(k<0)return null;
  const key=(id,n)=>id*16+n;const cola=[[s,k,0]];prev.set(key(s,k),[-1,0]);let head=0;
  // Dijkstra sencillo por cubos: BFS de 8 vecinos con coste
  const dist=new Map([[key(s,k),0]]);const heap=[[0,s,k]];const push=e=>{heap.push(e);let i=heap.length-1;while(i>0){const p=(i-1)>>1;if(heap[p][0]<=heap[i][0])break;[heap[p],heap[i]]=[heap[i],heap[p]];i=p}};const pop=()=>{const t=heap[0],l=heap.pop();if(heap.length){heap[0]=l;let i=0;for(;;){let a=2*i+1,b=a+1,m=i;if(a<heap.length&&heap[a][0]<heap[m][0])m=a;if(b<heap.length&&heap[b][0]<heap[m][0])m=b;if(m===i)break;[heap[m],heap[i]]=[heap[i],heap[m]];i=m}}return t};
  while(heap.length){const[d,id,n]=pop();const kk=key(id,n);if(d>dist.get(kk))continue;const y0=pisos[id][n][0],ci=id%w,cj=Math.floor(id/w);
   for(let dj=-1;dj<=1;dj++)for(let di=-1;di<=1;di++){if(!di&&!dj)continue;const i=ci+di,j=cj+dj;if(i<0||j<0||i>=w||j>=h)continue;const nid=j*w+i;
    const salto=(p)=>{const y=p[0];return y-y0<=subir*(di&&dj?1.3:1)&&y0-y<=bajar};
    if(di&&dj){ // no cortar esquinas
     const a=pisos[cj*w+i],b=pisos[j*w+ci];if(!a.some(salto)||!b.some(salto))continue}
    pisos[nid].forEach((p,m)=>{if(m>15||!salto(p))return;const nd=d+Math.hypot(di,dj)*c+Math.abs(p[0]-y0)*.8,nk=key(nid,m);if(nd<(dist.get(nk)??1e18)){dist.set(nk,nd);prev.set(nk,[kk,0]);push([nd,nid,m])}})}}
  return{dist,prev,alcanza(x,z,y=null,tol=3){const id=ix(x,z);if(id<0)return null;let r=null;pisos[id].forEach((p,n)=>{const d=dist.get(key(id,n));if(d!==undefined&&(y===null||Math.abs(p[0]-y)<=tol)&&(!r||d<r.d))r={d,y:p[0],n,q:p[1],id}});return r},
   ruta(x,z,y=null,tol=3){const a=this.alcanza(x,z,y,tol);if(!a)return null;const out=[];let k=key(a.id,a.n);while(k>=0&&k!==undefined){const id=Math.floor(k/16),n=k%16;const[cx,cz]=centro(id);out.push([cx,pisos[id][n][0],cz]);k=prev.get(k)[0]}return out}}}
 return{w,h,c,x0,z0,pisos,ix,centro,relleno}};
module.exports.partes=partes;
