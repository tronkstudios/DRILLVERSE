// node enmapa.js <torre|hito> salida.png [biomas] : mis piezas puestas en el mapa real, vistas desde la avenida (o DESDE=arriba, desde el tablero)
const fs=require('fs');const F=process.env.LUGAR;const [,,tipo,out,ids]=process.argv;
let src=fs.readFileSync('hitos_t.js','utf8');src=src.replace("for i=1,12 do vuelca(","for i=1,12 do vuelca(\"mira\",i,P.mirador(i,LADO[i])) vuelca(").replace("local P=(function()","local LADO={${LADO}}\nlocal P=(function()");
const E=JSON.parse(fs.readFileSync(((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/')+'Copias locales/entregas/exploracion-2512/hitos.json','utf8'));
const lados=[-1,-1,-1,1,1,1,1,1,1,-1,1,-1],fuera=[1,-1,1,-1,1,-1,1,-1,1,-1,1,-1];
fs.writeFileSync('_ht.js','const LADO="'+lados.map((l,i)=>l*fuera[i]).join(',')+'";\n'+src);
const L=require('./_ht.js')(),ver=require('./ver.js'),M=require('./mundo.js');const {parts}=M(F);
const mul=(R,v)=>[R[0]*v[0]+R[1]*v[1]+R[2]*v[2],R[3]*v[0]+R[4]*v[1]+R[5]*v[2],R[6]*v[0]+R[7]*v[1]+R[8]*v[2]];
const pon=(P,pos,lx,lz)=>{const m=Math.hypot(lx,lz);lx/=m;lz/=m;const R=[-lz,0,-lx,0,1,0,lx,0,-lz];return P.map(q=>{const p=mul(R,q.cf.slice(0,3)),r=q.cf.slice(3);const c=[0,1,2].map(j=>mul(R,[r[j],r[3+j],r[6+j]]));return{...q,cf:[pos[0]+p[0],pos[1]+p[1],pos[2]+p[2],c[0][0],c[1][0],c[2][0],c[0][1],c[1][1],c[2][1],c[0][2],c[1][2],c[2][2]]}})};
const RUTA={1:[-7,-355],2:[7,-349],3:[-137,-443],4:[7,-481],5:[-65,-831],6:[69,-861],7:[-75,-1373],8:[15,-1389],9:[-51,-1819],10:[7,-1771],11:[-51,-1819],12:[7,-1849]};
const cielo=[[150,205,235],[150,205,235],[170,220,240],[190,205,215],[60,60,96],[60,60,96],[70,80,120],[70,60,90],[190,220,245],[170,205,245],[170,190,220],[130,140,180]];
const I=[];const W=+process.env.W||560,H=+process.env.H||340;
for(const id of (ids?ids.split(',').map(Number):[1,2,3,4,5,6,7,8,9,10,11,12])){const s=E.find(e=>e.bioma===id&&e.tipo===(tipo==='torre'?'mirador':'hito'));let P,de,a;
 if(tipo==='torre'){const f=fuera[id-1];P=pon(L.filter(q=>q.t==='mira'&&q.id===id),[s.x,s.y,s.z],f,0);const cat=L.filter(q=>q.t==='catalejo').map(q=>({...q,cf:[q.cf[0]+2.6,q.cf[1],q.cf[2]-2.9,...q.cf.slice(3)]}));P=P.concat(pon(cat,[s.x,s.y,s.z],f,0));
  if(process.env.DESDE==='arriba'){const m=process.env.MIRA==='mina'?-1:1;de=[s.x-f*m*2,s.y+5.4,s.z];a=[s.x+f*m*60,s.y-6,s.z+(+process.env.GIRA||0)]}
  else{const pz=s.z+lados[id-1]*46;de=[s.x+f*30,s.y+3,pz];a=[s.x,s.y-1,s.z+lados[id-1]*6]}}
 else{const [rx,rz]=RUTA[id];P=pon(L.filter(q=>q.t==='hito'&&q.id===id),[s.x,s.y,s.z],rx-s.x,rz-s.z);const d=Math.hypot(rx-s.x,rz-s.z),k=Math.min(42,d)/d;de=[s.x+(rx-s.x)*k,s.y+8,s.z+(rz-s.z)*k];a=[s.x,s.y+5,s.z]}
 const cerca=parts.filter(q=>q.t<.98&&Math.hypot(q.p[0]-s.x,q.p[2]-s.z)<(150+Math.max(q.s[0],q.s[2])/2)&&Math.abs(q.p[1]-s.y)<70).map(q=>({f:q.shape===0?'Bola':q.shape===2?'Cilindro':q.n,s:q.s,cf:[...q.p,...q.r],c:q.col,tr:q.t,neon:q.mat===288}));
 I.push(ver([...cerca,...P],{de,a,fov:60,fondo:cielo[id-1],luz:[.5,.8,-.35]},W,H,1));process.stdout.write(id+':'+cerca.length+' ')}
ver.hoja(I,Math.min(+process.env.COL||3,I.length),W,H,out);
