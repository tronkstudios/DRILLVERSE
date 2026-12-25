// node alcance.js salida.png x0 x1 z0 z1 sx sz sy  : pinta en color lo que se alcanza andando desde (sx,sz,sy)
const andar=require('./andar.js'),png=require('./png.js');const[,,out,...v]=process.argv;const[x0,x1,z0,z1,sx,sz,sy]=v.map(Number);
const A=andar({x0,x1,z0,z1});const R=A.relleno(sx,sz,sy);const E=3;const W=A.w*E,H=A.h*E,O=new Uint8Array(W*H*3);
let tot=0,al=0;for(let j=0;j<A.h;j++)for(let i=0;i<A.w;i++){const id=j*A.w+i;const[x,z]=A.centro(id);const a=R.alcanza(x,z);let col=[20,22,30];const P=A.pisos[id];if(P.length){tot++;const g=Math.max(30,Math.min(200,90+P[0][0]*2));col=[g*.5,g*.5,g*.5]}if(a){al++;const q=a.q.col;const y=a.y;col=[q[0]*.55+60,q[1]*.55+80,q[2]*.55+40];const f=1+((Math.round(y)%4)-2)*.05;col=col.map(t=>Math.max(0,Math.min(255,t*f)))}
 for(let a1=0;a1<E;a1++)for(let b=0;b<E;b++){const k=((j*E+a1)*W+i*E+b)*3;O[k]=col[0];O[k+1]=col[1];O[k+2]=col[2]}}
for(let gx=Math.ceil(x0/50)*50;gx<=x1;gx+=50){const i=Math.round((gx-x0)/A.c*E);if(i<W)for(let j=0;j<H;j+=gx%100?6:3){const k=(j*W+i)*3;O[k]=255;O[k+1]=gx===0?0:255;O[k+2]=gx===0?0:255}}
for(let gz=Math.ceil(z0/50)*50;gz<=z1;gz+=50){const j=Math.round((gz-z0)/A.c*E);if(j<H)for(let i=0;i<W;i+=gz%100?6:3){const k=(j*W+i)*3;O[k]=255;O[k+1]=255;O[k+2]=0}}
png(out,W,H,O);console.log(out,W,H,'celdas con suelo',tot,'alcanzadas',al);
