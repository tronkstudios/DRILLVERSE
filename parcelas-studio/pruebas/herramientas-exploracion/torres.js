// node torres.js [biomas] : sitio para la torre de cada mirador. Libre de verdad: nada la toca, ni raíles, ni estaciones, ni puestos,
// ni caminos debajo de la torre, de la rampa ni de su pie; y al pie se llega andando desde la avenida.
const M=require('./mundo.js'),andar=require('./andar.js');const {parts}=M(process.env.LUGAR);
const C=[[-160,8,-180,1],[160,10,-180,-1],[-160,2,-610,1],[160,2,-610,-1],[-160,-38,-1030,1],[160,-38,-1030,-1],[-160,-38,-1270,1],[160,-38,-1270,-1],[-160,42,-1690,1],[160,42,-1690,-1],[-160,42,-1930,1],[160,42,-1930,-1]];
const HITO=[[-84,-351],[76,-350],[-207,-478],[92,-470],[-152,-880],[86,-846],[-124,-1404],[54,-1412],[-104,-1810],[46,-1772],[-172,-1810],[50,-1850]];
const REG=[{ids:[1,2,3,4],b:[-280,280,-720,70],s:[0,-300,4]},{ids:[5,6,7,8],b:[-256,256,-1490,-716],s:[0,-1000,-39.5]},{ids:[9,10,11,12],b:[-300,300,-2090,-1480],s:[0,-1810,40.5]}];
const caja=q=>{const r=q.r,[a,b,c]=q.s;const ex=(Math.abs(r[0])*a+Math.abs(r[1])*b+Math.abs(r[2])*c)/2,ey=(Math.abs(r[3])*a+Math.abs(r[4])*b+Math.abs(r[5])*c)/2,ez=(Math.abs(r[6])*a+Math.abs(r[7])*b+Math.abs(r[8])*c)/2;return[q.p[0]-ex,q.p[0]+ex,q.p[1]-ey,q.p[1]+ey,q.p[2]-ez,q.p[2]+ez]};
const T=parts.filter(q=>!(q.t>=1&&!q.cc)).map(q=>({q,b:caja(q),via:/Vagoneta|Estacion|PuestoMina|VENDER/.test(q.path||''),vedado:/Vagoneta|Estacion|PuestoMina|CaminosTanda|Plaza|VENDER|ParcelaMechas/.test(q.path||'')||(q.n==='Ground'&&q.mat===820)}));
const solo=(process.argv[2]||'').split(',').filter(Boolean).map(Number);
const toca=(b,a0,a1,c0,c1)=>b[1]>a0&&b[0]<a1&&b[5]>c0&&b[4]<c1;
for(const g of REG){const ids=g.ids.filter(i=>!solo.length||solo.includes(i));if(!ids.length)continue;const A=andar({x0:g.b[0],x1:g.b[1],z0:g.b[2],z1:g.b[3]});const R=A.relleno(...g.s);
 for(const id of ids){const [x,y,z,f]=C[id-1];const near=T.filter(({b})=>toca(b,x-150,x+150,z-90,z+90)&&b[3]>y-14&&b[2]<y+40);
  const suelos=near.filter(({q})=>/Ground|Suelo|Camino|Senda/i.test(q.n)&&q.cc);
  const alto=(px,pz)=>{let h=-1e9;for(const {b} of suelos)if(px>=b[0]&&px<=b[1]&&pz>=b[4]&&pz<=b[5]&&b[3]>h&&b[3]<y+9)h=b[3];return h};
  const L=[];for(let u=86;u<=136;u+=2)for(let a=22;a<=74;a+=2)for(const sv of[-1,1])for(const lado of[-1,1]){const v=a*sv,px=x+u*f,pz=z+v,pie=pz+lado*24;
   if(Math.abs(px)<22||Math.abs(pie-z)<15)continue;const gt=alto(px,pz),gf=alto(px,pie);if(gt<-1e8||gf<-1e8)continue;
   if([[0,3],[-3,0],[3,0],[0,6]].some(([i,j])=>Math.abs(gf-alto(px+i,pie+lado*j))>.35))continue;
   const top=gf+9;if(top<y+4||gt>top-3||gt<top-15)continue;
   const c0=Math.min(pz+lado*5,pz+lado*24),c1=Math.max(pz+lado*5,pz+lado*24),e0=Math.min(pz+lado*24,pz+lado*32),e1=Math.max(pz+lado*24,pz+lado*32);let ok=true;
   for(const {b,vedado,via} of near){if(via&&toca(b,px-5,px+5,e0,e1)){ok=false;break}if(vedado&&(toca(b,px-6.2,px+6.2,pz-6.2,pz+6.2)||(via&&toca(b,px-7.5,px+7.5,pz-7.5,pz+7.5))||toca(b,px-3.4,px+3.4,Math.min(pz+lado*5,pz+lado*22.5),Math.max(pz+lado*5,pz+lado*22.5)))){ok=false;break}
    if(toca(b,px-6,px+6,pz-6,pz+6)&&b[3]>top-3&&b[2]<top+11){ok=false;break}
    if(toca(b,px-4,px+4,Math.min(pie,pie+lado*8),Math.max(pie,pie+lado*8))&&b[3]>gf+.6&&b[2]<gf+8){ok=false;break}}
   for(let k=0;k<9&&ok;k++){const k0=pz+lado*(5+k*2.1),k1=pz+lado*(5+(k+1)*2.1),h=top-9*(k+1)/9;for(const {b} of near)if(toca(b,px-3,px+3,Math.min(k0,k1),Math.max(k0,k1))&&b[3]>h+.35&&b[2]<h+10){ok=false;break}}
   if(!ok)continue;const r=R.alcanza(px,pie+lado*2);if(!r||Math.abs(r.y-gf)>1)continue;
   const [hx,hz]=HITO[id-1];if(Math.hypot(px-hx,pz-hz)<26||Math.hypot(px-hx,pie-hz)<20)continue;
   L.push({n:Math.abs(u-98)+Math.abs(a-44)*.6+(Math.abs(px)<50?20:0)+Math.abs(gt-gf),u,v,lado,px,pz,gf,top})}
  L.sort((p,q)=>p.n-q.n);console.log(id,L.length,L.slice(0,+process.env.N||4).map(t=>`(${t.px},${t.pz}) lado ${t.lado} suelo ${t.gf.toFixed(1)} u${t.u} v${t.v}`).join(' | '))}}
