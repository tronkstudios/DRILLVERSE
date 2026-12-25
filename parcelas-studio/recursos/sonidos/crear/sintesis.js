// Síntesis en Node, sin dependencias: osciladores limitados en banda, filtros, envolventes, percusión, eco,
// reverberación, limitador y escritura en WAV. Todo original: nada sale de bibliotecas de sonido.
const fs=require('fs');
const SR=44100,TAU=Math.PI*2;
let semilla=1;const azar=()=>{semilla=(semilla*1664525+1013904223)>>>0;return semilla/4294967296};
const sembrar=n=>{semilla=n>>>0};
const hz=n=>440*Math.pow(2,(n-69)/12); // nota MIDI
const NOTAS={C:0,D:2,E:4,F:5,G:7,A:9,B:11};
const midi=s=>{const m=/^([A-G])([#b]?)(-?\d)$/.exec(s);if(!m)throw new Error('nota '+s);return NOTAS[m[1]]+(m[2]==='#'?1:m[2]==='b'?-1:0)+12*(+m[3]+1)};
const pista=s=>({l:new Float32Array(Math.ceil(s*SR)),r:new Float32Array(Math.ceil(s*SR))});
// PolyBLEP: sierra y cuadrada sin aliasing audible
const blep=(t,dt)=>{if(t<dt){t/=dt;return t+t-t*t-1}if(t>1-dt){t=(t-1)/dt;return t*t+t+t+1}return 0};
function onda(tipo){let p=azar();return(f)=>{const dt=f/SR;p+=dt;if(p>=1)p-=1;
 if(tipo==='seno')return Math.sin(TAU*p);
 if(tipo==='tri')return 1-4*Math.abs(p-.5);
 if(tipo==='sierra')return 2*p-1-blep(p,dt);
 const q=(p+.5)%1;return(p<.5?1:-1)+blep(p,dt)-blep(q,dt)}}
// Biquad (RBJ)
function filtro(tipo,f,q=.707,db=0){let a0,a1,a2,b0,b1,b2,x1=0,x2=0,y1=0,y2=0;
 const pon=(f,q2=q)=>{const w=TAU*Math.min(f,SR*.45)/SR,c=Math.cos(w),s=Math.sin(w),al=s/(2*q2),A=Math.pow(10,db/40);
  if(tipo==='bajo'){b0=(1-c)/2;b1=1-c;b2=b0;a0=1+al;a1=-2*c;a2=1-al}
  else if(tipo==='alto'){b0=(1+c)/2;b1=-(1+c);b2=b0;a0=1+al;a1=-2*c;a2=1-al}
  else if(tipo==='banda'){b0=al;b1=0;b2=-al;a0=1+al;a1=-2*c;a2=1-al}
  else{b0=1+al*A;b1=-2*c;b2=1-al*A;a0=1+al/A;a1=-2*c;a2=1-al/A}
  b0/=a0;b1/=a0;b2/=a0;a1/=a0;a2/=a0};pon(f);
 const fn=x=>{const y=b0*x+b1*x1+b2*x2-a1*y1-a2*y2;x2=x1;x1=x;y2=y1;y1=y;return y};fn.pon=pon;return fn}
const env=(t,a,d,s,r,dur)=>{ // ADSR; dur = tiempo hasta soltar
 const v=t<a?t/a:t<a+d?1-(1-s)*(t-a)/d:s;
 if(t<dur)return v;const base=dur<a?dur/a:dur<a+d?1-(1-s)*(dur-a)/d:s;return Math.max(0,base*(1-(t-dur)/r))};
function suma(p,t0,mono,gan=1,pan=0){const i0=Math.round(t0*SR),gl=gan*Math.cos((pan+1)*Math.PI/4)*1.4142,gr=gan*Math.sin((pan+1)*Math.PI/4)*1.4142;
 for(let i=0;i<mono.length;i++){const j=i0+i;if(j<0||j>=p.l.length)continue;p.l[j]+=mono[i]*gl;p.r[j]+=mono[i]*gr}}
const haz=(s,fn)=>{const n=Math.ceil(s*SR),b=new Float32Array(n);for(let i=0;i<n;i++)b[i]=fn(i/SR,i);return b};
function pico(p){let m=0;for(const c of [p.l,p.r])for(let i=0;i<c.length;i++)m=Math.max(m,Math.abs(c[i]));return m}
const rms=p=>{let s=0;for(let i=0;i<p.l.length;i++)s+=(p.l[i]**2+p.r[i]**2)/2;return Math.sqrt(s/p.l.length)};
const gana=(p,g)=>{for(const c of [p.l,p.r])for(let i=0;i<c.length;i++)c[i]*=g;return p};
function limita(p,techo=.89){ // limitador suave con anticipación de 4 ms
 const n=p.l.length,mira=Math.round(.004*SR);let g=1;const objetivo=new Float32Array(n);
 for(let i=0;i<n;i++){const a=Math.max(Math.abs(p.l[i]),Math.abs(p.r[i]));objetivo[i]=a>techo?techo/a:1}
 const cola=[];const minimo=new Float32Array(n);
 for(let i=n-1;i>=0;i--){while(cola.length&&objetivo[cola[cola.length-1]]>=objetivo[i])cola.pop();cola.push(i);while(cola[0]>i+mira)cola.shift();minimo[i]=objetivo[cola[0]]}
 for(let i=0;i<n;i++){g=minimo[i]<g?g+(minimo[i]-g)*.05:g+(minimo[i]-g)*.0004;const k=Math.min(g,1);p.l[i]=Math.max(-techo,Math.min(techo,p.l[i]*k));p.r[i]=Math.max(-techo,Math.min(techo,p.r[i]*k))}return p}
function wav(ruta,p,mono=false){const n=p.l.length,ch=mono?1:2,b=Buffer.alloc(44+n*2*ch);
 b.write('RIFF',0);b.writeUInt32LE(36+n*2*ch,4);b.write('WAVEfmt ',8);b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(ch,22);b.writeUInt32LE(SR,24);b.writeUInt32LE(SR*2*ch,28);b.writeUInt16LE(2*ch,32);b.writeUInt16LE(16,34);b.write('data',36);b.writeUInt32LE(n*2*ch,40);
 const s=x=>Math.max(-32768,Math.min(32767,Math.round((x+(azar()-azar())/65536)*32767)));
 for(let i=0;i<n;i++){if(mono)b.writeInt16LE(s((p.l[i]+p.r[i])/2),44+i*2);else{b.writeInt16LE(s(p.l[i]),44+i*4);b.writeInt16LE(s(p.r[i]),46+i*4)}}fs.writeFileSync(ruta,b)}
module.exports={SR,TAU,azar,sembrar,hz,midi,pista,onda,filtro,env,suma,haz,pico,rms,gana,limita,wav};
