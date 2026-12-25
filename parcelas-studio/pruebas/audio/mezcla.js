// node pruebas/audio/mezcla.js <registro> <carpeta de WAV> <salida>   Mezcla lo que ha sonado en escenas.luau.
// Aplica volumen, tono, distancia (InverseTapered), niveles de fábrica (Efectos 0,9²) y el freno del grupo Contacto.
// No aplica el eco de las capas ni el ecualizador de descanso: eso solo existe en Roblox.
const fs=require('fs'),path=require('path');const T=path.join(__dirname,'../../recursos/sonidos/crear/taller');
const {leeWav,wav}=require(T+'/dsp.js');const {mide}=require(T+'/medir.js');
const [reg,dir,sal,filtro]=process.argv.slice(2);const SR=44100;fs.mkdirSync(sal,{recursive:true});
const seg={};for(const m of fs.readFileSync(path.join(__dirname,'../../src/shared/Config/SonidosArchivos.luau'),'utf8').matchAll(/^\s*\["?([^"\]]+)"?\]\s*=\s*\{\s*([\d.]+)|^\s*(\w+)\s*=\s*\{\s*([\d.]+)/gm))seg[m[1]||m[3]]=[+(m[2]||m[4])];
for(const f of fs.readdirSync(dir)){const n=f.replace(/\.wav$/,'');if(f.endsWith('.wav')&&!seg[n]){const w=leeWav(dir+'/'+f);seg[n]=[w.c[0].length/w.sr]}} // carpeta de otras grabaciones
const cache={};const lee=n=>cache[n]||(cache[n]=(()=>{const w=leeWav(dir+'/'+n+'.wav');const m=Math.round(seg[n][0]*w.sr);return {sr:w.sr,c:w.c.map(x=>x.slice(0,m))}})());
const min=16,max=140;const dist=d=>d<=min?1:d>=max?0:Math.min(min/d,((max-d)/(max-min))**2);
const E={};for(const l of fs.readFileSync(reg,'utf8').split('\n')){if(!l.startsWith('@'))continue;const f=l.slice(1).split('\t');
 if(f[0][0]==='~'){(E[f[0].slice(1)]||={s:[],k:[]}).k.push({t:+f[1],id:f[2],v:+f[3],p:+f[4],n:+f[5]})}
 else if(f[0][0]==='#'){(E[f[0].slice(1)]||={s:[],k:[]}).fin=+f[2]}
 else (E[f[0]]||={s:[],k:[]}).s.push({t:+f[1],id:f[2],v:+f[3],p:+f[4],g:f[5],d:+f[6],b:f[7]==='bucle',fin:+f[8],n:+f[9]})}
for(const [nombre,e] of Object.entries(E)){if(filtro&&!nombre.includes(filtro))continue;
 const t0=1000,n=Math.ceil((e.fin-t0+1.5)*SR),con=[new Float32Array(n),new Float32Array(n)],res=[new Float32Array(n),new Float32Array(n)];
 for(const s of e.s){if(!seg[s.id])continue;const w=lee(s.id),G=.81*dist(s.d),out=s.g==='Contacto'?con:res;let i=Math.round((s.t-t0)*SR);
  const c0=w.c[0],c1=w.c[1]||c0,L=c0.length;
  if(!s.b){const paso=s.p*w.sr/SR;for(let x=0;x<L-1&&i<n;x+=paso,i++){const k=x|0,f=x-k;out[0][i]+=(c0[k]*(1-f)+c0[k+1]*f)*s.v*G;out[1][i]+=(c1[k]*(1-f)+c1[k+1]*f)*s.v*G}}
  else{const ks=e.k.filter(k=>k.n===s.n);const fin=Math.round(((s.fin||e.fin)-t0)*SR);let j=0,v=s.v,p=s.p,x=0;for(;i<fin&&i<n;i++){const t=t0+i/SR;while(j<ks.length&&ks[j].t<=t){p=ks[j].p;j++}const va=ks[Math.max(j-1,0)]?.v??s.v;v+=(va-v)*.002;const k=(x|0)%L,f=x-(x|0),k2=(k+1)%L;out[0][i]+=(c0[k]*(1-f)+c0[k2]*f)*v*G;out[1][i]+=(c1[k]*(1-f)+c1[k2]*f)*v*G;x+=p*w.sr/SR;if(x>=L)x-=L}}}
 let env=0,red=0;for(let i=0;i<n;i++){const a=Math.max(Math.abs(con[0][i]),Math.abs(con[1][i]));env+=(a-env)*(a>env?1-Math.exp(-1/(SR*.005)):1-Math.exp(-1/(SR*.12)));const db=20*Math.log10(env+1e-9),g=db>-14?10**(-(db+14)*(1-1/3)/20):1;red=Math.min(red,20*Math.log10(g));con[0][i]=con[0][i]*g+res[0][i];con[1][i]=con[1][i]*g+res[1][i]}
 const m=mide({c:con});let pico=0;for(const c of con)for(const x of c)pico=Math.max(pico,Math.abs(x));
 wav(sal+'/'+nombre+'.wav',{l:con[0],r:con[1]},SR);
 console.log(nombre.padEnd(26),'s',(n/SR).toFixed(1).padStart(5),'pico',(20*Math.log10(pico)).toFixed(1).padStart(6),'dB  s50',(+m.s50).toFixed(1).padStart(6),' LUFS',(+m.lufs).toFixed(1).padStart(6),' freno',red.toFixed(1),' voces',e.s.length)}
