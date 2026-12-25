// Denegado: «meec-meec» grave en dos golpes que bajan. Corto y blando: se oye mucho y no debe cansar.
const S=require('./sintesis.js');S.sembrar(33);
const p=S.pista(.46);
const nota=(t0,f0,dur,g)=>{const a=S.onda('cuadrada'),b=S.onda('sierra'),c=S.onda('seno'),lp=S.filtro('bajo',1500,.9),hp=S.filtro('alto',120);
 S.suma(p,t0,S.haz(dur+.05,t=>{const f=f0*(1-.05*Math.min(1,t/dur));const e=S.env(t,.004,.03,.82,.045,dur);
  return hp(lp(.42*a(f)+.34*b(f*1.007)+.5*c(f*.5)))*e}),g)};
const toque=(t0,g)=>{const c=S.onda('seno');S.suma(p,t0,S.haz(.05,t=>c(150*Math.exp(-t*30)+70)*Math.exp(-t*70)),g)};
toque(0,.55);nota(0,233,.095,.85);toque(.15,.6);nota(.15,174.6,.2,1);
S.gana(p,.86/S.pico(p));S.wav(process.argv[2]||__dirname+'/denegado.wav',p,true);
console.log('denegado',(p.l.length/S.SR).toFixed(2)+' s','rms',S.rms(p).toFixed(3));
