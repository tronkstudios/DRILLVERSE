// node -r ./rocas.js <herramienta> : las rocas de MontanasMinas cuentan como sólidas (hoy el mapa las trae sin choque)
const M0=require('./mundo.js');let c=null;const K=+process.env.K||1;
require.cache[require.resolve('./mundo.js')].exports=f=>{if(!c){c=M0(f);for(const q of c.parts)if(/MontanasMinas/.test(q.path||'')&&!q.cc){q.cc=true;q.s=q.s.map(v=>v*K)}}return c};
