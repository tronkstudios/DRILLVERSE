// node hitos.js <hito|secreto|otros> salida.png [ids] : dibuja las recetas reales de ExploracionPiezas
const fs=require('fs'),cp=require('child_process'),path=require('path');const ver=require('./ver.js');
const R=((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/'),W=R+'Copias locales/claude-exploracion-2512/';
const rd=f=>fs.readFileSync(f,'utf8').replace(/\r\n/g,'\n');
module.exports=function(){
const luau=`local GEO=(function() ${rd(W+'pruebas/geometria.luau')}\nend)()
Vector3,CFrame,Color3=GEO.V3,GEO.CF,GEO.C3
Enum=setmetatable({},{__index=function(t,k) return setmetatable({},{__index=function(_,n) return k.."."..n end}) end})
game={GetService=function() return setmetatable({},{__index=function() return function() end end}) end}
local mods={} local function modulo(f) return setmetatable({},{__index=function(t,k) return k end}) end
script={Parent={Talla="Talla",Fields="Fields",Parcelas="Parcelas",Drills="Drills",Minerals="Minerals",Config={Fields="Fields",Parcelas="Parcelas",Drills="Drills",Minerals="Minerals"}}}
local SRC={Parcelas=function() return {ON=true} end,Drills=function() return {} end,Minerals=function() return {} end,Talla=function() ${'return {} '} end,Fields=function() ${rd(W+'src/shared/Config/Fields.luau')}\nend}
function require(n) if not mods[n] then mods[n]=SRC[n]() end return mods[n] end
local P=(function() ${rd(W+'src/shared/ExploracionPiezas.luau')}\nend)()
local function vuelca(tipo,id,l) for _,d in l do local c=d.cf local r=c.r
 print(string.format('{"t":"%s","id":%d,"f":"%s","n":"%s","s":[%g,%g,%g],"cf":[%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g,%g],"c":[%d,%d,%d],"neon":%s,"tr":%g,"sol":%s},',tipo,id,d.forma,d.nombre,d.size.X,d.size.Y,d.size.Z,c.X,c.Y,c.Z,r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9],d.color.R*255,d.color.G*255,d.color.B*255,tostring(d.neon==true),d.tr or 0,tostring(d.solido==true))) end end
for i=1,12 do vuelca("hito",i,P.hito(i)) vuelca("secreto",i,P.secreto(i)) end vuelca("mojon",1,P.mojon(3)) vuelca("catalejo",1,P.catalejo()) vuelca("torre",1,P.mirador(3,1)) vuelca("bicho",1,P.luciernaga(Color3.fromRGB(255,206,92)))`;
fs.writeFileSync(__dirname+'/_h.luau',luau);const r=cp.spawnSync((process.env.LUAU || 'luau'),[__dirname+'/_h.luau'],{encoding:'utf8',maxBuffer:1e8});if(r.status){console.log(r.stdout.slice(0,500),r.stderr);process.exit(1)}
const L=JSON.parse('['+r.stdout.trim().replace(/,$/,'')+']');
// las tallas con EjeZ (Aro, Sonrisa) miran a Z: Talla.fit las gira 90 grados
return L};
const G={};module.exports.G=G;
if(require.main===module){const L=module.exports();const [,,tipo,out,ids]=process.argv;const W0=+process.env.W||420,H0=+process.env.H||360;
 const fondo=[[150,205,235],[120,170,150],[170,220,240],[190,205,215],[70,56,110],[64,56,84],[96,120,190],[90,50,60],[230,210,170],[160,200,245],[150,160,170],[90,96,140]];
 const suelo=[[98,204,66],[64,168,108],[255,222,150],[190,180,160],[96,76,140],[90,78,100],[150,180,220],[90,60,70],[236,200,130],[130,210,120],[150,140,130],[110,120,160]];
 const lista=(ids?ids.split(',').map(Number):[1,2,3,4,5,6,7,8,9,10,11,12]);const I=[];
 const persona=(x,z)=>[{f:'Bisel',s:[2,2,1],cf:[x,3,z,1,0,0,0,1,0,0,0,1],c:[60,120,220]},{f:'Bisel',s:[2,2,1],cf:[x,1,z,1,0,0,0,1,0,0,0,1],c:[40,60,110]},{f:'Suave',s:[1.2,1.2,1.2],cf:[x,4.7,z,1,0,0,0,1,0,0,0,1],c:[250,210,170]}];
 for(const id of lista){const P=L.filter(q=>q.t===tipo&&q.id===id);const sec=tipo!=='hito';const piso={f:'x',s:[sec?14:40,.2,sec?14:40],cf:[0,-.1,0,1,0,0,0,1,0,0,0,1],c:suelo[id-1]};
  const esc=[...P,piso,...(process.env.SINP?[]:persona(sec?4.6:9.5,sec?-3:-9))];
  const ang=(process.env.ANG?+process.env.ANG:24)*Math.PI/180,d=+process.env.D||(sec?13:30),alt=+process.env.ALT||(sec?6:12);
  I.push(ver(esc,{de:[Math.sin(ang)*d,alt,-Math.cos(ang)*d],a:[0,sec?2.2:(+process.env.AY||6),0],fov:+process.env.FOV||(sec?42:46),fondo:fondo[id-1],luz:[.5,.8,-.55]},W0,H0));
  console.log(tipo,id,'piezas',P.length)}
 ver.hoja(I,Math.min(+process.env.COL||4,I.length),W0,H0,out)}
