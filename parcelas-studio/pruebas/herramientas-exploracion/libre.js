// node libre.js : qué hay alrededor del sitio del mirador (u 92, v -44) de cada parcela
const M=require('./mundo.js');const F=process.env.LUGAR;const {parts}=M(F);
const C=[[-160,8,-180,1],[160,10,-180,-1],[-160,2,-610,1],[160,2,-610,-1],[-160,-38,-1030,1],[160,-38,-1030,-1],[-160,-38,-1270,1],[160,-38,-1270,-1],[-160,42,-1690,1],[160,42,-1690,-1],[-160,42,-1930,1],[160,42,-1930,-1]];
const [U0,U1,V0,V1]=(process.env.CAJA||'78,112,-60,-26').split(',').map(Number);
C.forEach(([x,y,z,f],i)=>{const x0=Math.min(x+U0*f,x+U1*f),x1=Math.max(x+U0*f,x+U1*f),z0=z+V0,z1=z+V1;const L={};
 for(const q of parts){const r=q.r,[a,b,c]=q.s;const ex=(Math.abs(r[0])*a+Math.abs(r[1])*b+Math.abs(r[2])*c)/2,ey=(Math.abs(r[3])*a+Math.abs(r[4])*b+Math.abs(r[5])*c)/2,ez=(Math.abs(r[6])*a+Math.abs(r[7])*b+Math.abs(r[8])*c)/2;
  if(q.p[0]+ex<x0||q.p[0]-ex>x1||q.p[2]+ez<z0||q.p[2]-ez>z1)continue;if(q.p[1]-ey>y+18||q.p[1]+ey<y-6)continue;if(q.t>=1&&!q.cc)continue;
  const k=q.path+'/'+q.n;const top=(q.p[1]+ey-y).toFixed(1);const u=((q.p[0]-x)*f).toFixed(0),v=(q.p[2]-z).toFixed(0);(L[k]=L[k]||[]).push(`${u},${v} alto ${top}${q.cc?' sol':''}`)}
 console.log('== '+(i+1));for(const k in L)console.log('  '+k.slice(0,70)+' x'+L[k].length+': '+L[k].slice(0,5).join(' · '))});
