// node pies.js : ¿se llega andando desde la avenida al pie de cada rampa? y alturas reales
const andar=require('./andar.js'),M=require('./mundo.js');
const m=M(process.env.LUGAR);console.log('Map:',m.map.children.map(c=>c.Name+'('+c.children.length+')').join(' '));
const P={1:[-64,-244,-1],2:[56,-132,-1],3:[-60,-654,-1],4:[62,-566,1],5:[-62,-996,1],6:[60,-986,1],7:[-28,-1314,1],8:[62,-1314,1],9:[-64,-1734,1],10:[56,-1646,-1],11:[-42,-1974,1],12:[62,-1974,-1]};
const REG=[{ids:[1,2,3,4],b:[-280,280,-720,70],s:[0,-300,4]},{ids:[5,6,7,8],b:[-256,256,-1490,-716],s:[0,-1000,-39.5]},{ids:[9,10,11,12],b:[-300,300,-2090,-1480],s:[0,-1810,40.5]}];
for(const g of REG){const A=andar({x0:g.b[0],x1:g.b[1],z0:g.b[2],z1:g.b[3]});const R=A.relleno(...g.s);
 for(const id of g.ids){const [x,z,l]=P[id];const r=[];for(const k of [23,25,27,30]){const a=R.alcanza(x,z+l*k);r.push(k+':'+(a?a.y.toFixed(1)+' a '+a.d.toFixed(0):'NO'))}
  // camino desde la avenida
  let best=null;const Q=A.relleno(x,z+l*27,(R.alcanza(x,z+l*27)||{y:g.s[2]}).y);for(let zz=z-90;zz<=z+90;zz+=4){const a=Q.alcanza(0,zz);if(a&&R.alcanza(0,zz)&&(!best||a.d<best.d))best={d:a.d,z:zz,y:a.y}}
  console.log(id,r.join(' | '),best?'desde la avenida (0,'+best.z+') '+best.d.toFixed(0)+' studs':'SIN CAMINO')}}
