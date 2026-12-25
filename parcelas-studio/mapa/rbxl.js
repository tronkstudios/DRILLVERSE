// lee un .rbxl binario (solo lectura) y devuelve los scripts con su ruta y las instancias por ruta
const fs=require('fs'),zlib=require('zlib');
function lz4(src,n){const out=Buffer.allocUnsafe(n);let i=0,o=0;while(i<src.length){const t=src[i++];let l=t>>4;if(l===15){let b;do{b=src[i++];l+=b}while(b===255)}src.copy(out,o,i,i+l);i+=l;o+=l;if(i>=src.length)break;const off=src[i]|src[i+1]<<8;i+=2;let m=(t&15);if(m===15){let b;do{b=src[i++];m+=b}while(b===255)}m+=4;let p=o-off;for(let k=0;k<m;k++)out[o++]=out[p++]}return out.subarray(0,o)}
function refs(b,o,n){const r=new Array(n);let acc=0;for(let i=0;i<n;i++){const v=((b[o+i]<<24)|(b[o+n+i]<<16)|(b[o+2*n+i]<<8)|b[o+3*n+i])>>>0;acc=(acc+((v>>>1)^-(v&1)))|0;r[i]=acc}return r}
module.exports=function(file){const f=fs.readFileSync(file);if(f.toString('latin1',0,8)!=='<roblox!')throw new Error('no es binario');let p=32;const cls={},inst={},names={},src={},sstr=[];let parents;
 while(p<f.length){const nm=f.toString('latin1',p,p+4),c=f.readUInt32LE(p+4),u=f.readUInt32LE(p+8);p+=16;const raw=f.subarray(p,p+(c||u));p+=c||u;if(!['INST','PROP','PRNT','SSTR'].includes(nm)){if(nm==='END\0')break;continue}
  const d=c?(raw.readUInt32LE(0)===0xFD2FB528?zlib.zstdDecompressSync(raw):lz4(raw,u)):raw;
  if(nm==='SSTR'){let o=4;const n=d.readUInt32LE(o);o+=4;for(let i=0;i<n;i++){o+=16;const l=d.readUInt32LE(o);o+=4;sstr.push(d.subarray(o,o+l));o+=l}}
  else if(nm==='INST'){const id=d.readUInt32LE(0),l=d.readUInt32LE(4),cn=d.toString('latin1',8,8+l);let o=8+l+1;const n=d.readUInt32LE(o);o+=4;const r=refs(d,o,n);cls[id]={cn,r};for(const x of r)inst[x]=cn}
  else if(nm==='PROP'){const id=d.readUInt32LE(0),l=d.readUInt32LE(4),pn=d.toString('latin1',8,8+l);let o=8+l;const ty=d[o++];if(pn!=='Name'&&pn!=='Source')continue;const r=cls[id].r;const T=pn==='Name'?names:src;
   if(ty===1){for(const x of r){const n=d.readUInt32LE(o);o+=4;T[x]=pn==='Name'?d.toString('utf8',o,o+n):d.subarray(o,o+n);o+=n}}
   else if(ty===0x1c){const n=r.length;for(let i=0;i<n;i++)T[r[i]]=sstr[((d[o+i]<<24)|(d[o+n+i]<<16)|(d[o+2*n+i]<<8)|d[o+3*n+i])>>>0]}else console.log('tipo raro',pn,ty,cls[id].cn)}
  else{const n=d.readUInt32LE(1);const a=refs(d,5,n),b=refs(d,5+4*n,n);parents={};a.forEach((x,i)=>parents[x]=b[i])}}
 const path=x=>{const s=[];while(x!==-1&&x!==undefined&&inst[x]){s.unshift(names[x]??inst[x]);x=parents[x]}return s.join('/')};
 return {inst,names,src,parents,path}};
