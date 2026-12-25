// node pruebas/audio/cuevas_reales.js lugar.rbxl > pruebas/audio/cuevas_reales.luau
// Saca del lugar guardado, sin abrir Studio, las cajas «CuevaZona» de cada mina: con eso qa_6_musica.luau
// baja por las cuevas de verdad y no por unas inventadas. Solo lee.
const path=require('path'),fs=require('fs'),zlib=require('zlib');
const file=process.argv[2],f=fs.readFileSync(file);
function lz4(src,n){const out=Buffer.allocUnsafe(n);let i=0,o=0;while(i<src.length){const t=src[i++];let l=t>>4;if(l===15){let b;do{b=src[i++];l+=b}while(b===255)}src.copy(out,o,i,i+l);i+=l;o+=l;if(i>=src.length)break;const d=src[i]|src[i+1]<<8;i+=2;let m=t&15;if(m===15){let b;do{b=src[i++];m+=b}while(b===255)}m+=4;for(let k=0;k<m;k++,o++)out[o]=out[o-d]}return out}
const u32i=(b,o,n,i)=>((b[o+i]<<24)|(b[o+n+i]<<16)|(b[o+2*n+i]<<8)|b[o+3*n+i])>>>0;
function refs(b,o,n){const r=[];let a=0;for(let i=0;i<n;i++){const v=u32i(b,o,n,i);a=(a+((v>>>1)^-(v&1)))|0;r.push(a)}return r}
const F=new DataView(new ArrayBuffer(4));const flo=v=>{F.setUint32(0,((v>>>1)|((v&1)<<31))>>>0);return F.getFloat32(0)};
const vec=(b,o,n)=>{const r=[];for(let i=0;i<n;i++)r.push([0,1,2].map(k=>flo(u32i(b,o+4*n*k,n,i))));return r};
function attrs(b){const o={};if(!b||b.length<4)return o;let p=4;const n=b.readUInt32LE(0);const st=()=>{const l=b.readUInt32LE(p);p+=4;const s=b.toString('utf8',p,p+l);p+=l;return s};
 for(let i=0;i<n;i++){const k=st(),t=b[p++];if(t===2)o[k]=st();else if(t===3)o[k]=!!b[p++];else if(t===5){o[k]=b.readFloatLE(p);p+=4}else if(t===6){o[k]=b.readDoubleLE(p);p+=8}else if(t===9)p+=8;else if(t===10)p+=16;else if(t===14)p+=4;else if(t===15||t===17)p+=12;else if(t===16)p+=8;else break}return o}
let p=32,parents={};const sstr=[];const cls={},inst={},P={Name:{},CFrame:{},size:{},AttributesSerialize:{},Tags:{}};
while(p<f.length){const nm=f.toString('latin1',p,p+4),c=f.readUInt32LE(p+4),u=f.readUInt32LE(p+8);p+=16;const raw=f.subarray(p,p+(c||u));p+=c||u;if(!['INST','PROP','PRNT','SSTR'].includes(nm)){if(nm==='END\0')break;continue}
 const d=c?(raw.readUInt32LE(0)===0xFD2FB528?zlib.zstdDecompressSync(raw):lz4(raw,u)):raw;
 if(nm==='SSTR'){let o=8;for(let i=d.readUInt32LE(4);i>0;i--){const l=d.readUInt32LE(o+16);sstr.push(d.toString('utf8',o+20,o+20+l));o+=20+l}}
 else if(nm==='INST'){const id=d.readUInt32LE(0),l=d.readUInt32LE(4),cn=d.toString('latin1',8,8+l);let o=9+l;const n=d.readUInt32LE(o);const r=refs(d,o+4,n);cls[id]=r;for(const x of r)inst[x]=cn}
 else if(nm==='PROP'){const r=cls[d.readUInt32LE(0)],l=d.readUInt32LE(4),pn=d.toString('latin1',8,8+l);const T=P[pn];if(!T)continue;let o=8+l;const ty=d[o++],n=r.length;
  if(ty===1)for(const x of r){const k=d.readUInt32LE(o);o+=4;T[x]=pn==='AttributesSerialize'?d.subarray(o,o+k):d.toString('utf8',o,o+k);o+=k}
  else if(ty===28)for(let i=0;i<n;i++)T[r[i]]=sstr[u32i(d,o,n,i)];
  else if(ty===14)vec(d,o,n).forEach((v,i)=>T[r[i]]=v);
  else if(ty===16){for(let i=0;i<n;i++)o+=d[o]===0?37:1;vec(d,o,n).forEach((v,i)=>T[r[i]]=v)}}
 else{const n=d.readUInt32LE(1),a=refs(d,5,n),b=refs(d,5+4*n,n);a.forEach((x,i)=>parents[x]=b[i])}}
const num=v=>+v.toFixed(2),zonas=[];
for(const x of Object.keys(inst)){const tags=(P.Tags[x]||'').split('\0');
 if(tags.includes('CuevaZona')){const a=attrs(P.AttributesSerialize[x]);zonas.push({id:a.Parcela,g:a.Galeria,s:!!a.SinMeca,c:P.CFrame[x].map(num),t:P.size[x].map(num)})}}
zonas.sort((a,b)=>a.id-b.id||a.g-b.g||a.s-b.s);
console.error(zonas.length+' cajas en '+new Set(zonas.map(z=>z.id)).size+' cuevas');
console.log('-- Sacado de '+path.basename(file)+' con cuevas_reales.js. No editar a mano.\nreturn {\n\tcajas = { -- { parcela, galería, centro x y z, tamaño x y z, sin meca }');
for(const z of zonas)console.log(`\t\t{ ${z.id}, ${z.g}, ${[...z.c,...z.t].join(', ')}, ${z.s} },`);
console.log('\t},\n}');
