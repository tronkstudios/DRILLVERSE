// node corte.js x0 z0 x1 z1 paso : perfil de altura del piso más alto (sin copas: solo CanCollide) a lo largo de una línea
const andar=require('./andar.js');const[x0,z0,x1,z1,st]=process.argv.slice(2).map(Number);const n=Math.round(Math.hypot(x1-x0,z1-z0)/st);
const A=andar({x0:Math.min(x0,x1)-4,x1:Math.max(x0,x1)+4,z0:Math.min(z0,z1)-4,z1:Math.max(z0,z1)+4,c:1});let o=[];
for(let i=0;i<=n;i++){const x=x0+(x1-x0)*i/n,z=z0+(z1-z0)*i/n;const P=A.pisos[A.ix(x,z)];o.push(`${x.toFixed(0)},${z.toFixed(0)}: ${P.map(p=>p[0].toFixed(1)+'('+p[1].n+')').join(' / ')}`)}
console.log(o.join('\n'))
