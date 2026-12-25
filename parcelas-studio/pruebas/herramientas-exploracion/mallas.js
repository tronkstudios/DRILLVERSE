// Geometría real de las tallas (posiciones y triángulos) sacada del lugar. Exporta {nombre:{size,v:[[x,y,z]],t:[[a,b,c]]}}
const T=require('./tallas.js'),fs=require('fs');const out={};
for(const [n,m] of Object.entries(T)){const b=m.b;let q=m.q+4;const v=[];for(let i=0;i<m.n;i++){v.push([b.readFloatLE(q),b.readFloatLE(q+4),b.readFloatLE(q+8)]);q+=12}
 const u=()=>{const x=Number(b.readBigUInt64LE(q));q+=8;return x};
 const a=u();q+=a*12;const z=u();q+=z*12;const c=u();q+=c*12;const k=u();const idx=[];let at=0;
 for(let i=0;i<k;i++){let x=b[q++];if(x&0x80){x=((x&0x7f)<<16)|(b[q]<<8)|b[q+1];q+=2;if(x&0x400000)x-=0x800000}else if(x&0x40)x-=0x80;at+=x;idx.push(at)}
 const t=[];for(let i=0;i<k;i+=3)t.push([idx[i],idx[i+1],idx[i+2]]);
 const mal=idx.filter(i=>i<0||i>=m.n).length;
 // volumen con signo para saber el sentido
 let vol=0;for(const [i,j,l] of t){if(i<0||j<0||l<0||i>=m.n||j>=m.n||l>=m.n)continue;const A=v[i],B=v[j],C=v[l];vol+=(A[0]*(B[1]*C[2]-B[2]*C[1])-A[1]*(B[0]*C[2]-B[2]*C[0])+A[2]*(B[0]*C[1]-B[1]*C[0]))/6}
 out[n]={size:m.size,v,t};console.log(n,'verts',m.n,'indices',k,'tri',m.tri,'fuera',mal,'volumen',vol.toFixed(2))}
fs.writeFileSync('mallas.json',JSON.stringify(out));
