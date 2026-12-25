// node exploracion_cliente.js : prueba el cliente de la exploración con los módulos reales, geometría real (giros
// incluidos) y un reloj de mentira. Con FOTO=archivo.json vuelca las piezas de los momentos que pide la prueba.
const fs=require('fs'),cp=require('child_process'),path=require('path');
const W=path.resolve(__dirname,'..').replace(/\\/g,'/')+'/';
const rd=f=>fs.readFileSync(f,'utf8').replace(/\r\n/g,'\n');
const mod=(n,f)=>`SRC["${n}"]=function(...) local script=GUION("${n}")\n${rd(W+f)}\nend\n`;
const C='src/client/Client/Controllers/',S='src/shared/';
const luau=`FOTOS=${!!process.env.FOTO}
local GEO=(function() ${rd(W+'pruebas/geometria.luau')}\nend)()\nSRC={}\n${rd(W+'pruebas/exploracion_dobles.luau')}\n`
+['ExploracionController','ExploracionGestos','ExploracionLuciernaga'].map(n=>mod(n,C+n+'.luau')).join('')
+mod('ExploracionPiezas',S+'ExploracionPiezas.luau')+mod('Exploracion',S+'Config/Exploracion.luau')+mod('Fields',S+'Config/Fields.luau')
+rd(W+'pruebas/qa_exploracion_cliente.lua');
const out=W+'pruebas/run_exploracion.luau';fs.writeFileSync(out,luau);
const r=cp.spawnSync((process.env.LUAU || 'luau'),[out],{encoding:'utf8',maxBuffer:3e8});fs.unlinkSync(out);
const lineas=r.stdout.split('\n'),fotos=lineas.filter(l=>l.startsWith('{')),resto=lineas.filter(l=>!l.startsWith('{')).join('\n');
if(process.env.FOTO)fs.writeFileSync(process.env.FOTO,'['+fotos.join('\n').trim().replace(/,$/,'')+']');
console.log(resto.trim());if(r.stderr)console.log(r.stderr.slice(0,3000));process.exit(r.status);
