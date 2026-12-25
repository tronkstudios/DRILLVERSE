const ver=require('./ver.js'),fs=require('fs');const L=JSON.parse(fs.readFileSync('gestos.json','utf8'));const id=[1,0,0,0,1,0,0,0,1];
const persona=(x,z)=>[{f:'Bisel',s:[2,2,1],cf:[x,3,z,...id],c:[60,120,220]},{f:'Bisel',s:[2,2,1],cf:[x,1,z,...id],c:[40,60,110]},{f:'Suave',s:[1.2,1.2,1.2],cf:[x,4.7,z,...id],c:[250,210,170]}];
const g=[...new Set(L.map(p=>p.t))];const I=g.map(n=>{const sec=n.startsWith('secreto');const P=L.filter(p=>p.t===n);return ver([...P,{f:'x',s:[40,.2,40],cf:[0,-.1,0,...id],c:[130,150,140]},...persona(sec?4.6:9.5,sec?-3:-9)],{de:sec?[5,6,-12]:[12,12,-28],a:[0,sec?2.2:6,0],fov:sec?42:46,fondo:[120,160,200],luz:[.5,.8,-.55]},420,360)});
console.log(g.join(' | '));ver.hoja(I,5,420,360,process.argv[2]);
