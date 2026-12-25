// carga el lugar y deja una lista plana de piezas del mapa en caché (JSON) para consultas rápidas
const rb=require('./rbxl.js'),fs=require('fs');
module.exports=(f)=>{const {roots}=rb(f);const ws=roots.find(r=>r.ClassName==='Workspace');const map=ws.children.find(c=>c.Name==='Map');
const parts=[];const isP=new Set(['Part','WedgePart','CornerWedgePart','MeshPart','UnionOperation','TrussPart','SpawnLocation','Seat','NegateOperation']);
const walk=(n,path)=>{for(const c of n.children){const pp=path+'/'+c.Name;if(isP.has(c.ClassName)){const s=c.props.size||c.props.Size;const cf=c.props.CFrame;if(s&&cf)parts.push({n:c.Name,c:c.ClassName,path,s,p:cf.p,r:cf.r,col:c.props.Color3uint8||[128,128,128],t:c.props.Transparency||0,cc:c.props.CanCollide!==false,cq:c.props.CanQuery!==false,shape:c.props.shape??c.props.Shape,mat:c.props.Material,a:c.props.AttributesSerialize,tags:c.props.Tags,ref:c})}walk(c,pp)}};
walk(map,'');return{roots,ws,map,parts}};
