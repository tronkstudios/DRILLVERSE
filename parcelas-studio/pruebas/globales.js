// node globales.js : compila todo y lista los nombres globales que ni Luau ni Roblox conocen (como el «cos» de EscenaRobot)
const fs=require('fs'),cp=require('child_process'),path=require('path');
const S=path.resolve(__dirname,'../src'),BIN=path.resolve(__dirname,'../../../Entorno/bin/luau-compile.exe');
const OK=new Set('_G _VERSION assert error getfenv getmetatable ipairs loadstring newproxy next pairs pcall print rawequal rawget rawlen rawset require select setfenv setmetatable tonumber tostring type typeof unpack xpcall bit32 buffer coroutine debug math os string table task utf8 vector game workspace script shared plugin warn wait delay spawn tick time elapsedTime settings UserSettings version Enum Instance Vector3 Vector2 Vector3int16 Vector2int16 CFrame Color3 ColorSequence ColorSequenceKeypoint NumberSequence NumberSequenceKeypoint NumberRange UDim UDim2 Rect Region3 Region3int16 Ray Random TweenInfo RaycastParams OverlapParams BrickColor Font DateTime PhysicalProperties PathWaypoint Axes Faces DockWidgetPluginGuiInfo CatalogSearchParams Content SharedTable Path2DControlPoint RotationCurveKey FloatCurveKey SecurityCapabilities AdPortal gcinfo collectgarbage stats'.split(' '));
const walk=d=>fs.readdirSync(d,{withFileTypes:true}).flatMap(x=>x.isDirectory()?walk(d+'/'+x.name):[d+'/'+x.name]);
let bad=0,n=0;const files=walk(S).filter(f=>/\.luau$/.test(f));
for(const f of files){if(fs.statSync(f).size>300000)continue;n++;
 const r=cp.spawnSync(BIN,['--text','-O0','-g1',f],{encoding:'utf8',maxBuffer:4e8});
 if(r.status){console.log('NO COMPILA',path.relative(S,f),(r.stderr||r.stdout).slice(0,300));bad++;continue}
 const g={};let line='';for(const l of r.stdout.split('\n')){let m=l.match(/^\s*(\d+):/);if(m)line=m[1];
  m=l.match(/(GETGLOBAL|SETGLOBAL) R\d+ K\d+ \['([^']+)'\]/)||l.match(/(GETIMPORT) R\d+ \d+ \[([A-Za-z_]\w*)/);if(m&&!OK.has(m[2]))(g[m[2]]??=new Set()).add(m[1][0]+line)}
 for(const k in g){console.log(path.relative(S,f).padEnd(52),k,[...g[k]].slice(0,6).join(','));bad++}}
console.log(n,'archivos,',bad,'avisos');
