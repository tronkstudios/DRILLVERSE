// node plano.js salida.png x0 x1 z0 z1 px [ymax] [soloChoque]
const M=require('./mundo.js'),png=require('./png.js');
const F=process.env.LUGAR||((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/')+"Copias locales/entregas/claude-tanda-2512/DRILLVERSE-Tanda-2512-punto1.rbxl";
const [,,out,X0,X1,Z0,Z1,PX,YM,SC]=process.argv;const x0=+X0,x1=+X1,z0=+Z0,z1=+Z1,k=+PX||1,ym=YM?+YM:1e9;
const {parts}=M(F);const w=Math.round((x1-x0)*k),h=Math.round((z1-z0)*k);const H=new Float32Array(w*h).fill(-1e9),RGB=new Uint8Array(w*h*3);RGB.fill(40);
for(const q of parts){if(q.t>0.7)continue;if(SC&&!q.cc)continue;const [sx,sy,sz]=q.s,r=q.r,p=q.p;
 const ex=(Math.abs(r[0])*sx+Math.abs(r[1])*sy+Math.abs(r[2])*sz)/2,ez=(Math.abs(r[6])*sx+Math.abs(r[7])*sy+Math.abs(r[8])*sz)/2;
 if(p[0]+ex<x0||p[0]-ex>x1||p[2]+ez<z0||p[2]-ez>z1)continue;
 const i0=Math.max(0,Math.floor((p[0]-ex-x0)*k)),i1=Math.min(w-1,Math.ceil((p[0]+ex-x0)*k)),j0=Math.max(0,Math.floor((p[2]-ez-z0)*k)),j1=Math.min(h-1,Math.ceil((p[2]+ez-z0)*k));
 for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++){const wx=x0+(i+.5)/k-p[0],wz=z0+(j+.5)/k-p[2];
  // rayo vertical contra la caja orientada: o=(wx,?,wz) d=(0,-1,0)
  let t0=-1e9,t1=1e9,ok=true;const oy=0;
  for(let a=0;a<3;a++){const ax=[r[a],r[3+a],r[6+a]];const o=ax[0]*wx+ax[2]*wz,d=ax[1];const half=q.s[a]/2;if(Math.abs(d)<1e-5){if(Math.abs(o)>half){ok=false;break}}else{let u=(-half-o)/d,v=(half-o)/d;if(u>v)[u,v]=[v,u];if(u>t0)t0=u;if(v<t1)t1=v;if(t0>t1){ok=false;break}}}
  if(!ok)continue;const y=p[1]+t1;if(y>ym)continue;const id=j*w+i;if(y>H[id]){H[id]=y;RGB[id*3]=q.col[0];RGB[id*3+1]=q.col[1];RGB[id*3+2]=q.col[2]}}}
// sombreado por pendiente
const O=new Uint8Array(w*h*3);for(let j=0;j<h;j++)for(let i=0;i<w;i++){const id=j*w+i;const a=H[id],b=i?H[id-1]:a,c=j?H[id-w]:a;let s=1+Math.max(-.45,Math.min(.35,((a-b)+(a-c))*.06));if(a<-1e8)s=1;for(let m=0;m<3;m++)O[id*3+m]=Math.max(0,Math.min(255,RGB[id*3+m]*s))}
// cuadrícula cada 100
for(let gx=Math.ceil(x0/100)*100;gx<=x1;gx+=100){const i=Math.round((gx-x0)*k);if(i>=0&&i<w)for(let j=0;j<h;j+=3){const id=(j*w+i)*3;O[id]=255;O[id+1]=gx===0?0:255;O[id+2]=gx===0?0:255}}
for(let gz=Math.ceil(z0/100)*100;gz<=z1;gz+=100){const j=Math.round((gz-z0)*k);if(j>=0&&j<h)for(let i=0;i<w;i+=3){const id=(j*w+i)*3;O[id]=255;O[id+1]=255;O[id+2]=0}}
png(out,w,h,O);console.log(out,w,h);
