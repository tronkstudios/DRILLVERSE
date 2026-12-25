// node pruebas/ver_formas.js salida.png [--col 5] [--lado 300] [--silueta] "Cobre:1:0" "Oro:3:2" ...
// Dibuja sin Studio los minerales de Shared/FormasMineral (mineral:nivel:etapa). Cada casilla es una figura, vista
// de frente y un poco desde arriba, como la ve la cámara del juego. También: --giro <grados>.
const fs=require('fs'),path=require('path'),cp=require('child_process'),os=require('os'),zlib=require('zlib');
const H=__dirname.replace(/\\/g,'/'),S=H+'/../src/shared';
const LUAU=(process.env.LUAU || 'luau');
const rd=p=>fs.readFileSync(p,'utf8').replace(/^\uFEFF/,'').replace(/\r\n/g,'\n');
const ls=t=>{let n=0;while(t.includes(']'+'='.repeat(n)+']'))n++;const e='='.repeat(n);return `[${e}[\n${t}]${e}]`};
function luau(body,mods){
 const qa=rd(H+'/qa_roblox.luau'),i=qa.indexOf('local Vector3 = {}'),j=qa.indexOf('local CF = {}'),k=qa.indexOf('local Color3 = {}'),l=qa.indexOf('local function enumType');
 const src='local SOURCES = {\n'+mods.map(m=>`["${m}"] = ${ls(rd(S+'/'+m+'.luau'))},`).join('\n')+'\n}\n'+qa.slice(i,j)+rd(H+'/cf_real.luau')+qa.slice(k,l)+`
local loaded = {}
local env = setmetatable({ Vector3 = Vector3, CFrame = CFrame, Color3 = Color3 }, { __index = getfenv() })
local function mod(name)
	if loaded[name] == nil then
		local fn = assert(loadstring(SOURCES[name], name))
		setfenv(fn, setmetatable({ script = { Parent = setmetatable({}, { __index = function(_, k) return k end }) }, require = mod }, { __index = env }))
		loaded[name] = fn()
	end
	return loaded[name]
end
`+body;
 const f=os.tmpdir()+'/formas-'+process.pid+'.luau';fs.writeFileSync(f,src);
 const r=cp.spawnSync(LUAU,[f],{encoding:'utf8',maxBuffer:1e9});fs.unlinkSync(f);
 if(r.status)throw new Error((r.stdout||'').slice(-600)+(r.stderr||'').slice(0,1500));return r.stdout}
// Triángulos de varias figuras: [{id,nivel,etapa,luz,cuerpo:[x,y,z,r,g,b]*3,brillo:[x,y,z]*3}]
function formas(list){
 const out=luau(`
local F = mod("FormasMineral")
for _, it in { ${list.map(([a,b,c])=>`{ ${JSON.stringify(a)}, ${b||1}, ${c||0} }`).join(', ')} } do
	local t0 = os.clock()
	local m = F.hacer(it[1], it[2], it[3])
	local g = m.luz
	print(string.format("F\\t%s\\t%d\\t%d\\t%.3f\\t%.3f\\t%.3f\\t%.1f", it[1], it[2], it[3], g.R, g.G, g.B, (os.clock() - t0) * 1000))
	local row = {}
	for i, p in m.cuerpo do
		local c = m.color[i]
		row[#row + 1] = string.format("%.4f %.4f %.4f %.3f %.3f %.3f", p.X, p.Y, p.Z, c.R, c.G, c.B)
		if #row == 300 then print("C\\t" .. table.concat(row, " ")) row = {} end
	end
	print("C\\t" .. table.concat(row, " "))
	row = {}
	for _, p in m.brillo do row[#row + 1] = string.format("%.4f %.4f %.4f", p.X, p.Y, p.Z) end
	print("B\\t" .. table.concat(row, " "))
end`,['Esculpido','PerfilesMena','FormasMineral']);
 const res=[];for(const line of out.split('\n')){const p=line.trim().split('\t');
  if(p[0]==='F')res.push({id:p[1],nivel:+p[2],etapa:+p[3],luz:[+p[4],+p[5],+p[6]],ms:+p[7],cuerpo:[],brillo:[]});
  else if(p[1]){const v=p[1].split(' ').map(Number),t=res[res.length-1];const d=p[0]==='C'?t.cuerpo:t.brillo;for(const x of v)d.push(x)}}
 return res}
// Una figura en una casilla de n x n (con 2x2 muestras). Devuelve {rgb,mask}
function dibujar(f,n,o={}){
 const N=n*2,z=new Float32Array(N*N).fill(-1e9),col=new Float32Array(N*N*3),mask=new Uint8Array(N*N),glow=new Float32Array(N*N*3);
 const pit=(o.alto??18)*Math.PI/180,yaw=(o.giro||0)*Math.PI/180,D=3.4,cy=.5,F=N*(o.zoom||2.45);
 const sun=[-.45,.75,.5].map((v,i,a)=>v/Math.hypot(...a));
 const tr=(x,y,zz)=>{const X=x*Math.cos(yaw)+zz*Math.sin(yaw),Z=-x*Math.sin(yaw)+zz*Math.cos(yaw),Y=y-cy;
  const Y2=Y*Math.cos(pit)-Z*Math.sin(pit),Z2=Y*Math.sin(pit)+Z*Math.cos(pit);const w=D-Z2;return[N/2+X*F/w,N/2-Y2*F/w+N*.02,-w,X,Y,Z]};
 const tri=(a,b,c,ca,cb,cc,neon)=>{
  const ar=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);if(ar>=0)return; // cara de espaldas (y hacia abajo)
  const u=[b[3]-a[3],b[4]-a[4],b[5]-a[5]],v=[c[3]-a[3],c[4]-a[4],c[5]-a[5]];
  let m=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]];const L=Math.hypot(...m)||1;m=m.map(t=>t/L);
  const li=neon?1.15:.50+.18*m[1]+.62*Math.max(0,m[0]*sun[0]+m[1]*sun[1]+m[2]*sun[2]);
  const x0=Math.max(0,Math.floor(Math.min(a[0],b[0],c[0]))),x1=Math.min(N-1,Math.ceil(Math.max(a[0],b[0],c[0])));
  const y0=Math.max(0,Math.floor(Math.min(a[1],b[1],c[1]))),y1=Math.min(N-1,Math.ceil(Math.max(a[1],b[1],c[1])));
  for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){const px=x+.5,py=y+.5;
   const w0=((b[0]-px)*(c[1]-py)-(b[1]-py)*(c[0]-px))/ar,w1=((c[0]-px)*(a[1]-py)-(c[1]-py)*(a[0]-px))/ar,w2=1-w0-w1;
   if(w0<0||w1<0||w2<0)continue;const d=w0*a[2]+w1*b[2]+w2*c[2],i=y*N+x;if(d<=z[i])continue;z[i]=d;mask[i]=1;
   for(let k=0;k<3;k++){const c0=(w0*ca[k]+w1*cb[k]+w2*cc[k])*li;col[i*3+k]=c0;glow[i*3+k]=neon?c0:0}}};
 const c=f.cuerpo;for(let i=0;i<c.length;i+=18){const p=k=>tr(c[i+k*6],c[i+k*6+1],c[i+k*6+2]),q=k=>[c[i+k*6+3],c[i+k*6+4],c[i+k*6+5]];tri(p(0),p(1),p(2),q(0),q(1),q(2),false)}
 const b=f.brillo;for(let i=0;i<b.length;i+=9){const p=k=>tr(b[i+k*3],b[i+k*3+1],b[i+k*3+2]);tri(p(0),p(1),p(2),f.luz,f.luz,f.luz,true)}
 // halo del neón
 const R=Math.round(N*.022);let g=glow;for(const [dx,dy] of [[1,0],[0,1]]){const h=new Float32Array(g.length);for(let y=0;y<N;y++)for(let x=0;x<N;x++){let s=[0,0,0],w=0;for(let t=-R;t<=R;t+=2){const X=x+t*dx,Y=y+t*dy;if(X<0||Y<0||X>=N||Y>=N)continue;const e=Math.exp(-3*t*t/R/R);w+=e;const i=(Y*N+X)*3;s[0]+=g[i]*e;s[1]+=g[i+1]*e;s[2]+=g[i+2]*e}const i=(y*N+x)*3;h[i]=s[0]/w;h[i+1]=s[1]/w;h[i+2]=s[2]/w}g=h}
 const rgb=new Float32Array(n*n*3),ms=new Uint8Array(n*n);
 for(let y=0;y<n;y++)for(let x=0;x<n;x++){let m=0;for(let k=0;k<3;k++){let s=0;for(const [a2,b2] of [[0,0],[1,0],[0,1],[1,1]]){const i=(y*2+b2)*N+x*2+a2;const bg=[.13,.22,.36][k]*(1.05-.35*y/n);s+=(mask[i]?col[i*3+k]:bg)+g[i*3+k]*.55;if(!k)m+=mask[i]}rgb[(y*n+x)*3+k]=s/4}ms[y*n+x]=m>=2?1:0}
 return{rgb,mask:ms}}
function png(file,w,h,rgb){const raw=Buffer.alloc((w*3+1)*h);for(let y=0;y<h;y++)for(let x=0;x<w*3;x++)raw[y*(w*3+1)+1+x]=Math.max(0,Math.min(255,Math.round(rgb[y*w*3+x]*255)));
 const crc=b=>{let c=~0;for(const x of b){c^=x;for(let k=0;k<8;k++)c=c&1?c>>>1^0xEDB88320:c>>>1}return~c>>>0};
 const ch=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]),l=Buffer.alloc(4),c=Buffer.alloc(4);l.writeUInt32BE(d.length);c.writeUInt32BE(crc(b));return Buffer.concat([l,b,c])};
 const ih=Buffer.alloc(13);ih.writeUInt32BE(w,0);ih.writeUInt32BE(h,4);ih[8]=8;ih[9]=2;
 fs.writeFileSync(file,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ch('IHDR',ih),ch('IDAT',zlib.deflateSync(raw)),ch('IEND',Buffer.alloc(0))]))}
module.exports={luau,formas,dibujar,png};
if(require.main===module){
 let a=process.argv.slice(2);const op=(n,d)=>{const i=a.indexOf(n);if(i<0)return d;return a.splice(i,2)[1]};
 const cols=+op('--col',5),n=+op('--lado',300),giro=+op('--giro',0),alto=+op('--alto',18);const si=a.indexOf('--silueta');if(si>=0)a.splice(si,1);
 const out=a.shift(),list=a.map(s=>s.split(':'));const fs_=formas(list),rows=Math.ceil(fs_.length/cols),W=cols*n,Hh=rows*n,img=new Float32Array(W*Hh*3);
 fs_.forEach((f,i)=>{const d=dibujar(f,n,{giro,alto}),ox=(i%cols)*n,oy=Math.floor(i/cols)*n;
  for(let y=0;y<n;y++)for(let x=0;x<n;x++)for(let k=0;k<3;k++)img[((oy+y)*W+ox+x)*3+k]=si>=0?(d.mask[y*n+x]?.05:.92):d.rgb[(y*n+x)*3+k];
  let hi=-9,lo=9,wx=0;for(let t=0;t<f.cuerpo.length;t+=6){hi=Math.max(hi,f.cuerpo[t+1]);lo=Math.min(lo,f.cuerpo[t+1]);wx=Math.max(wx,Math.hypot(f.cuerpo[t],f.cuerpo[t+2]))}
  console.log(`${f.id}:${f.nivel}:${f.etapa}  ${f.cuerpo.length/18}+${f.brillo.length/9} triángulos  alto ${hi.toFixed(2)} pie ${lo.toFixed(2)} radio ${wx.toFixed(2)}  ${f.ms} ms`)});
 png(out,W,Hh,img)}
