// Saca los vértices de las tallas (SolidMesh) del lugar y su envolvente triangular.
const rb=require('./rbxl2.js');
const F=((process.env.DRILLVERSE_ENTORNO || process.cwd()).replace(/[\\/]+$/, '') + '/')+"Copias locales/entregas/claude-tanda-2512/DRILLVERSE-Tanda-2512-punto1.rbxl";
const o=rb(F),rs=o.roots.find(r=>r.ClassName==='ReplicatedStorage'),t=rs.children.find(c=>c.Name==='TallasDrillverse');
const out={};
for(const c of t.children){const b=o.sstr[c.props.SolidMeshHolder.sstr];const k=b.indexOf('SolidMesh');let q=k+9+4;const n=b.readUInt32LE(q);q+=4;
 out[c.Name]={b,k,q,n,size:c.props.size||c.props.Size,tri:c.props.TriangleCount}}
module.exports=out;
if(require.main===module){for(const [n,m] of Object.entries(out)){const v=[];let q=m.q+4;for(let i=0;i<m.n-1;i++){v.push([m.b.readFloatLE(q),m.b.readFloatLE(q+4),m.b.readFloatLE(q+8)]);q+=12}
 console.log(n,'n',m.n,'tri',m.tri,'size',m.size.map(x=>x.toFixed(2)).join(' '),'min',[0,1,2].map(a=>Math.min(...v.map(p=>p[a])).toFixed(2)).join(' '),'max',[0,1,2].map(a=>Math.max(...v.map(p=>p[a])).toFixed(2)).join(' '),'resto',m.b.length-q,'sig',m.b.subarray(q,q+40).toString('hex'))}}
