// node mecas_resumen.mjs salida.txt : horas a cada taladro y a cada meca, por perfil y política
import fs from "node:fs";
const rows=fs.readFileSync(process.argv[2],"utf8").trim().split("\n").map(l=>Object.fromEntries(l.split(" ").map(x=>x.split("="))));
const med=a=>{a=a.filter(x=>x!==undefined&&!isNaN(x)).map(Number).sort((x,y)=>x-y);return a.length?a[Math.floor((a.length-1)/2)]:NaN};
const h=x=>isNaN(x)?"  -  ":(x/3600).toFixed(2).padStart(5);
const groups={};for(const r of rows)(groups[r.perfil+" "+r.ayudante]??=[]).push(r);
console.log("perfil/política".padEnd(18),"taladro:",[5,6,7,8,9,10,11,12,13,14].map(n=>("T"+n).padStart(5)).join(" "));
for(const [k,rs] of Object.entries(groups))console.log(k.padEnd(18),"        ",[5,6,7,8,9,10,11,12,13,14].map(n=>h(med(rs.map(r=>r["drills"+n])))).join(" "),"  final",h(med(rs.map(r=>r.t))));
console.log("\n"+"".padEnd(18),"meca:   ",[1,2,3,4,5,6,7,8].map(n=>("M"+n).padStart(5)).join(" "));
for(const [k,rs] of Object.entries(groups))if(!k.endsWith(" no"))console.log(k.padEnd(18),"        ",[1,2,3,4,5,6,7,8].map(n=>h(med(rs.map(r=>r["meca"+n+"_"])))).join(" "));
console.log("\nmonedas/min por taladro");
for(const [k,rs] of Object.entries(groups))console.log(k.padEnd(18),[5,6,7,8,9,10,11,12,13].map(n=>{const v=med(rs.map(r=>r["d"+n]&&(+r["d"+n].split("/")[1]/+r["d"+n].split("/")[0]*60)));return "T"+n+" "+(isNaN(v)?"-":v>1e6?(v/1e6).toFixed(2)+"M":(v/1e3).toFixed(1)+"K")}).join("  "));
