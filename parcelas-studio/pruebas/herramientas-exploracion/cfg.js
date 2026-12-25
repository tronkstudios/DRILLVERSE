const fs=require('fs'),cp=require('child_process');const R=((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/'),W=R+'Copias locales/claude-exploracion-2512/';const rd=f=>fs.readFileSync(f,'utf8').replace(/\r\n/g,'\n');
fs.writeFileSync(__dirname+'/_c.luau',`local GEO=(function() ${rd(W+'pruebas/geometria.luau')}\nend)()
Vector3,CFrame,Color3=GEO.V3,GEO.CF,GEO.C3 script={Parent={Fields="Fields",Parcelas="Parcelas",Drills="Drills",Minerals="Minerals"}}
local mods,SRC={}, {Parcelas=function() return {ON=true} end,Fields=function() ${rd(W+'src/shared/Config/Fields.luau')}\nend}
function require(n) if not mods[n] then mods[n]=SRC[n]() end return mods[n] end
local F=require("Fields") local E=(function() ${rd(W+'src/shared/Config/Exploracion.luau')}\nend)()
local MAL={"te faltan","cerrada","ve a un puesto","no caben","necesitas","no puedes","espera a","aterriza","baja al suelo","no es la tuya","de otro jugador","destrozado","te ha roto","aún no","solo funciona","solo puede","acércate","no se pudo","ha fallado","falta poner","compr","premio","hecho","nivel","hueco","vale","mena","veta","jefe","encargo","trofeo","racha"}
local L=E.sitios() assert(#L==36,"sitios "..#L) local vistos={}
for _,s in L do assert(not vistos[s.nombre]) vistos[s.nombre]=true assert(utf8.len(s.nombre)<=22,s.nombre) assert(utf8.len(s.frase)<=34,s.frase) assert(utf8.len(s.pista)<=80,s.pista)
 for _,m in MAL do assert(not s.pista:lower():find(m,1,true),s.pista.." / "..m) end
 if s.tipo=="hito" then assert(#s.ruta>0) for _,f in F do assert(not(math.abs(s.pos.X-f.center.X)<72 and math.abs(s.pos.Z-f.center.Z)<72),s.nombre.." en una parcela") end end end
local uno=function(b) return b==1 end
assert(E.siguiente("000000000000",uno,1).clave=="mirador_1") assert(E.siguiente("300000000000",uno,1).clave=="secreto_1") assert(E.siguiente("700000000000",uno,1)==nil)
assert(E.siguiente("700000000000",function(b) return b<=2 end,1).clave=="mirador_2") assert(E.cuenta("700200000000")==4 and E.cuenta("700200000000",4)==1 and E.cuenta(nil)==0 and E.cuenta("9x")==0)
print("config bien: 36 sitios, ningún hito en una parcela")`);
const r=cp.spawnSync((process.env.LUAU || 'luau'),[__dirname+'/_c.luau'],{encoding:'utf8'});console.log(r.stdout,r.stderr);
