// node volcar.js salida.json : las posiciones de Config/Exploracion (hitos, mojones y torres) en el formato de hitos.json
const fs=require('fs'),cp=require('child_process');const R=((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/'),W=R+'Copias locales/claude-exploracion-2512/';const rd=f=>fs.readFileSync(f,'utf8').replace(/\r\n/g,'\n');
const T=__dirname+'/_v.luau';
fs.writeFileSync(T,`local GEO=(function() ${rd(W+'pruebas/geometria.luau')}\nend)()
Vector3,CFrame,Color3=GEO.V3,GEO.CF,GEO.C3 script={Parent={Fields="Fields",Parcelas="Parcelas",Drills="Drills",Minerals="Minerals"}}
local mods,SRC={}, {Parcelas=function() return {ON=true} end,Fields=function() ${rd(W+'src/shared/Config/Fields.luau')}\nend}
function require(n) if not mods[n] then mods[n]=SRC[n]() end return mods[n] end
local E=(function() ${rd(W+'src/shared/Config/Exploracion.luau')}\nend)()
for _,s in E.sitios() do if s.tipo~="secreto" then print(s.bioma,s.tipo,s.pos.X,s.pos.Y,s.pos.Z,s.nombre) end
 if s.mojon then print(s.bioma,"mojon",s.mojon.X,s.mojon.Y,s.mojon.Z,"Mojón del desvío a "..s.nombre) end end`);
const r=cp.spawnSync((process.env.LUAU || 'luau'),[T],{encoding:'utf8'});if(r.stderr)console.log(r.stderr);
const L=r.stdout.trim().split(/\r?\n/).map(l=>l.split('\t')).map(([b,tipo,x,y,z,descripcion])=>({bioma:+b,tipo,x:+x,y:+y,z:+z,descripcion}));
fs.writeFileSync(process.argv[2],'[\n'+L.map(x=>'  '+JSON.stringify(x)).join(',\n')+'\n]\n');console.log(L.length,'posiciones');
