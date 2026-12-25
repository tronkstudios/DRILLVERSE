// node comprobar.js archivo.rbxl : compara los scripts del lugar guardado con src/ y busca los grupos nuevos del mapa.
const fs=require('fs'),path=require('path');const leer=require('./rbxl.js');const W=path.join(__dirname,'..');
const r=leer(process.argv[2]);const lista=[];(function walk(d){for(const e of fs.readdirSync(d,{withFileTypes:true})){const p=path.join(d,e.name);e.isDirectory()?walk(p):p.endsWith('.luau')&&lista.push(p)}})(W+'/src');
const norm=s=>s.replace(/\r\n/g,'\n');const porRuta=new Map();for(const x in r.src)porRuta.set(r.path(+x),norm(r.src[x].toString('utf8')));
const grupos={};for(const x in r.names){const p=r.path(+x);if(/^Workspace\/Map\/[^/]+$/.test(p))grupos[p.slice(14)]=1}
console.log('scripts en el lugar',porRuta.size,'archivos',lista.length,'instancias',Object.keys(r.inst).length);console.log('grupos del mapa:',Object.keys(grupos).join(', '));
console.log('restos de mis bancos:',Object.keys(r.names).filter(x=>/^Banco/.test(r.names[x])).length);
let igual=0,dif=[],falta=[];for(const f of lista){let p=path.relative(W+'/src',f).replace(/\\/g,'/');const [top,...rest]=p.split('/');const base={server:'ServerScriptService',shared:'ReplicatedStorage/Shared',client:'StarterPlayer/StarterPlayerScripts'}[top];let n=rest.pop();let ruta=/^init\./.test(n)?[base,...rest].join('/'):[base,...rest,n.replace(/(\.client|\.server)?\.luau$/,'')].join('/');
 const s=porRuta.get(ruta);if(s===undefined)falta.push(ruta);else if(s===norm(fs.readFileSync(f,'utf8')))igual++;else dif.push(ruta)}
console.log('iguales',igual,'distintos',dif.length,dif.slice(0,5),'faltan',falta.length,falta.slice(0,5));
