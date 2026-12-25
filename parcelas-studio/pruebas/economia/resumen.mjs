// node resumen.mjs <salida de recorrido.mjs> [Drills.luau de esos precios]
import fs from "node:fs";
const rows=fs.readFileSync(process.argv[2],"utf8").split("\n").filter(Boolean).map(l=>Object.fromEntries(l.trim().split(" ").map(x=>{const i=x.indexOf("=");return [x.slice(0,i),x.slice(i+1)]})));
const drills=process.argv[3]?[...fs.readFileSync(process.argv[3],"utf8").matchAll(/id = (\d+), name = "([^"]+)", power = ([\d.]+), speed = ([\d.]+), price = (\d+)/g)].map(m=>({name:m[2],power:+m[3],speed:+m[4],price:+m[5]})):[];
const q=(a,p)=>{a=a.filter(x=>x!=null&&x!==""&&!Number.isNaN(+x)).map(Number).sort((x,y)=>x-y);return a.length?a[Math.min(a.length,Math.max(1,Math.ceil(a.length*p)))-1]:NaN};
const g={};for(const r of rows)(g[`${r.perfil} ${r.modo}${r.fan==="1"?" fan-de-robots":""} ren${r.renacer}`]??=[]).push(r);
const f=(x,d=1)=>x==null||Number.isNaN(x)?"—":x.toLocaleString("es-ES",{maximumFractionDigits:d,minimumFractionDigits:0});
for(const [k,v] of Object.entries(g)){
 console.log(`\n## ${k} (n=${v.length})`);
 const has=n=>v.filter(r=>r[n]!=null).length;
 const two=(n,d=60)=>`${f(q(v.map(r=>r[n]),.5)/d)} [${f(q(v.map(r=>r[n]),.9)/d)}] (${has(n)})`;
 console.log("min: 1ª mejora",two("firstUpgrade"),"· 1er robot comprado",two("first_robots"),"· renacer1",two("renacer1"),"· renacer2",two("renacer2"),"· renacer3",two("renacer3"));
 const tot=r=>["venta","misiones","vetas","cofres","robots","personajes","suerte","tablones"].reduce((s,n)=>s+(+r["src_"+n]||0),0);
 console.log("origen %:",["venta","robots","tablones","personajes","vetas","suerte","cofres"].map(n=>n+" "+f(q(v.map(r=>100*r["src_"+n]/tot(r)),.5))).join(" · "),"· compras de robot",f(q(v.map(r=>r.compras_robot),.5),0),"robots al final",f(q(v.map(r=>r.robots_fin),.5),0),"· amortiza en min por taladro",[...Array(13)].map((_,i)=>f(q(v.map(r=>r["pb"+(i+1)]),.5),0)).join("/"),"· viajes",f(q(v.map(r=>r.viajes),.5),0));
 if(k.includes("ren1"))continue;
 console.log("| T | precio | golpes/roca | min hasta el siguiente med [p90] | h acumuladas med [p90] | monedas/min | % robots | % viaje |");
 for(let i=1;i<=14;i++){const D=v.map(r=>r["d"+i]?.split("/").map(Number));const at=(n)=>v.map(r=>r["drills"+n]);
  const mins=v.map(r=>r["drills"+(i+1)]!=null?(r["drills"+(i+1)]-r["drills"+i])/60:null);
  console.log(`| ${i} | ${f(drills[i-1]?.price,0)} | ${f(q(D.map(d=>d?.[2]),.5))} | ${f(q(mins,.5))} [${f(q(mins,.9))}] | ${f(q(at(i),.5)/3600,2)} [${f(q(at(i),.9)/3600,2)}] (${v.filter(r=>r["drills"+i]!=null).length}) | ${f(q(D.map(d=>d&&d[0]>0?d[1]/d[0]*60:null),.5),0)} | ${f(q(D.map(d=>d&&d[1]>0?100*d[3]:null),.5))} | ${f(q(D.map(d=>d&&d[0]>0?100*d[4]/d[0]:null),.5))} |`)}
}
