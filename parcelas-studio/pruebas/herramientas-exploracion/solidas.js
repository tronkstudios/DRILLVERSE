// node solidas.js : ¿se sigue llegando a pie a cada sitio si las rocas de MontanasMinas pasan a tener choque? K encoge su caja (la roca real es más pequeña)
const M0=require('./mundo.js');let cache=null;const K=+process.env.K||1;
require.cache[require.resolve('./mundo.js')].exports=f=>{if(!cache){cache=M0(f);let n=0;for(const q of cache.parts)if(/MontanasMinas/.test(q.path||'')&&!q.cc&&process.env.K!=='0'){q.cc=true;q.s=q.s.map(v=>v*K);n++}console.log('rocas con choque:',n,'K',K)}return cache};
const andar=require('./andar.js');
const E=JSON.parse(require('fs').readFileSync(((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/')+'Copias locales/entregas/exploracion-2512/hitos.json','utf8'));
const lados=[-1,-1,-1,1,1,1,1,1,1,-1,1,-1];
const REG=[{ids:[1,2,3,4],b:[-280,280,-720,70],s:[0,-300,4]},{ids:[5,6,7,8],b:[-256,256,-1490,-716],s:[0,-1000,-39.5]},{ids:[9,10,11,12],b:[-300,300,-2090,-1480],s:[0,-1810,40.5]}];
for(const g of REG){const A=andar({x0:g.b[0],x1:g.b[1],z0:g.b[2],z1:g.b[3]});const R=A.relleno(...g.s);for(const id of g.ids){const h=E.find(e=>e.bioma===id&&e.tipo==='hito'),t=E.find(e=>e.bioma===id&&e.tipo==='mirador');
 const cerca=(x,z,y)=>{for(const r of [0,3,6,9])for(let a=0;a<8;a++){const q=R.alcanza(x+Math.cos(a*.785)*r,z+Math.sin(a*.785)*r);if(q&&Math.abs(q.y-y)<4)return Math.round(q.d)}return 'NO'};
 console.log(id,'hito',cerca(h.x,h.z,h.y),'| torre',cerca(t.x,t.z+lados[id-1]*27,t.y-9))}}
