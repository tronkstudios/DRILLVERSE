const ver=require('./ver.js'),L=require('./hitos_t.js')();const I=[];const id=[1,0,0,0,1,0,0,0,1];
const persona=(x,y,z)=>[{f:'Bisel',s:[2,2,1],cf:[x,y+3,z,...id],c:[60,120,220]},{f:'Bisel',s:[2,2,1],cf:[x,y+1,z,...id],c:[40,60,110]},{f:'Suave',s:[1.2,1.2,1.2],cf:[x,y+4.7,z,...id],c:[250,210,170]}];
const piso={f:'x',s:[70,.2,60],cf:[0,-9.1,0,...id],c:[150,200,120]};
const cat=L.filter(q=>q.t==='catalejo').map(q=>({...q,cf:[q.cf[0]+2.6,q.cf[1],q.cf[2]-2.9,...q.cf.slice(3)]}));
const T=L.filter(q=>q.t==='torre');console.log('torre',T.length);
I.push(ver([...T,...cat,piso,...persona(-1,0,-1),...persona(20,-7.2,0)],{de:[16,8,-34],a:[5,-3,0],fov:46,fondo:[170,215,240],luz:[.5,.8,-.55]},560,420));
I.push(ver([...T,...cat,piso,...persona(-1,0,-1)],{de:[30,6,16],a:[4,-3,0],fov:46,fondo:[170,215,240],luz:[.5,.8,.55]},560,420));
const B=L.filter(q=>q.t==='bicho');I.push(ver(B,{de:[1.8,1.3,-4],a:[0,.1,0],fov:40,fondo:[40,60,90],luz:[.5,.8,-.55]},560,420));
ver.hoja(I,3,560,420,process.argv[2]);
