// node buscar.js bioma x0 x1 z0 z1 semillaX semillaZ semillaY [radio] : sitios llanos, libres y alcanzables a pie, con su distancia a la avenida
const andar=require('./andar.js');const[b,x0,x1,z0,z1,sx,sz,sy,R=8]=process.argv.slice(2).map(Number);
const F={1:[-160,8,-180,1],2:[160,10,-180,-1],3:[-160,2,-610,1],4:[160,2,-610,-1],5:[-160,-38,-1030,1],6:[160,-38,-1030,-1],7:[-160,-38,-1270,1],8:[160,-38,-1270,-1],9:[-160,42,-1690,1],10:[160,42,-1690,-1],11:[-160,42,-1930,1],12:[160,42,-1930,-1]};
const reg=b<=4?[-280,280,-720,70]:b<=8?[-256,256,-1490,-716]:[-300,300,-2090,-1480];
const A=andar({x0:reg[0],x1:reg[1],z0:reg[2],z1:reg[3]});const Q=A.relleno(sx,sz,sy);
const P=andar.partes().filter(q=>q.t<1&&q.n!=='Ground');
const cand=[];for(let x=x0;x<=x1;x+=4)for(let z=z0;z<=z1;z+=4){const a=Q.alcanza(x,z);if(!a||Math.abs(x)<(+process.env.MINX||60))continue;let lo=a.y,hi=a.y,ok=true,n=0;
 for(let u=-R;u<=R&&ok;u+=2)for(let v=-R;v<=R;v+=2){if(u*u+v*v>R*R)continue;const e=Q.alcanza(x+u,z+v);n++;if(!e){ok=false;break}lo=Math.min(lo,e.y);hi=Math.max(hi,e.y)}
 if(!ok||hi-lo>2.2)continue;
 // distancia a parcelas
 let dp=1e9;for(const k in F){const c=F[k];if(Math.abs(c[1]-a.y)>25)continue;const dx=Math.max(0,Math.abs(x-c[0])-72),dz=Math.max(0,Math.abs(z-c[2])-72);dp=Math.min(dp,Math.hypot(dx,dz))}
 let est=0;for(const q of P){const ex=(Math.abs(q.r[0])*q.s[0]+Math.abs(q.r[1])*q.s[1]+Math.abs(q.r[2])*q.s[2])/2,ey=(Math.abs(q.r[3])*q.s[0]+Math.abs(q.r[4])*q.s[1]+Math.abs(q.r[5])*q.s[2])/2,ez=(Math.abs(q.r[6])*q.s[0]+Math.abs(q.r[7])*q.s[1]+Math.abs(q.r[8])*q.s[2])/2;
  if(q.p[1]+ey<a.y+.8||q.p[1]-ey>a.y+16)continue;const dx=Math.max(0,Math.abs(q.p[0]-x)-ex),dz=Math.max(0,Math.abs(q.p[2]-z)-ez);if(dx*dx+dz*dz<R*R)est++}
 cand.push({x,z,y:+a.y.toFixed(2),desnivel:+(hi-lo).toFixed(1),est,dp:Math.round(dp),camino:Math.round(a.d)})}
cand.sort((p,q)=>(p.est-q.est)||(p.desnivel-q.desnivel)||(p.camino-q.camino));
const el=[];for(const c of cand){if(el.every(e=>Math.hypot(e.x-c.x,e.z-c.z)>14))el.push(c);if(el.length>=14)break}
console.log('bioma',b,'candidatos',cand.length);console.table(el);
