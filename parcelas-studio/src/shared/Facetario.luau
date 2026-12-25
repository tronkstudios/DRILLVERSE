-- Mallas de proximidad. Los triángulos comparten posiciones pero conservan
-- normales independientes y color en cada esquina. Una plantilla por mineral.
-- El juego usa los sólidos del lugar si el dispositivo no admite mallas editables.
local Assets=game:GetService("AssetService")
local P=require(script.Parent.PerfilesMena)
local Fijo=require(script.Parent.Fijo)
local V=Vector3.new
local sin,cos,pi=math.sin,math.cos,math.pi
local white=Color3.new(1,1,1)
local shades={.77,.92,.38,.64,.27,.68,.44,.84,.42,.71,.88,.53}
local types={
 metal="Cristal",drusa="Cristal",canto="Roca",motas="Roca",bosque="Roca",lava="Roca",esporas="Roca",
 capas="Laja",bandas="Laja",corteza="Laja",pepitas="Pepita",cubos="Cubo",opalo="Gema",gema="Gema",
 brillante="Brillante",ojo="Gema",remolino="Gema",
}
local function color(hex)
 return Color3.fromRGB(math.floor(hex/65536)%256,math.floor(hex/256)%256,hex%256)
end
local profiles={
 -- y, radio, giro en fracciones del lado, altura irregular, luminosidad
 Cristal={{-.5,.09,0,0,.24},{-.29,.85,0,.026,.55},{-.105,1,0,.02,.38},{.218,1,0,.047,.92},{.259,.966,0,.044,1},{.47,.128,.03,.008,1},{.5,.015,.05,0,1}},
 Roca={{-.50,.57,.18,0,.17},{-.303,.94,.045,.089,.42},{-.046,1,.29,.12,.58},{.179,.90,.02,.144,.73},{.357,.659,.32,.077,.9},{.50,.255,.03,0,.95}},
 Laja={{-.50,.684,.08,0,.29},{-.23,.915,.066,.148,.41},{.022,1,.14,.118,.63},{.15,.975,.14,.11,.73},{.416,.848,.04,.05,.97},{.5,.39,.11,0,1}},
 Pepita={{-.5,.324,.14,0,.24},{-.34,.793,.57,.08,.54},{-.064,1,.066,.094,.5},{.247,.904,.42,.095,.87},{.421,.613,.062,.047,.95},{.5,.22,.46,0,.99}},
 Cubo={{-.5,.81,0,0,.29},{-.408,1,0,0,.58},{.38,1,0,0,.91},{.5,.855,0,0,1}},
 Gema={{-.5,.27,.13,0,.35},{-.248,.834,.48,.06,.71},{.002,1,.06,.04,.44},{.296,.804,.47,.03,1},{.5,.39,.01,0,1}},
 Brillante={{-.5,.018,0,0,.42},{-.182,.61,.41,0,.72},{.16,1,0,0,.81},{.202,1,0,0,.99},{.5,.59,.22,0,1}},
}
local counts={Cristal=6,Roca=8,Laja=10,Pepita=7,Cubo=4,Gema=8,Brillante=10}
local function build(m,id,shape)
 local profile=P[id]
 local shadow,lit,flash=color(profile[2]),color(profile[3]),color(profile[4])
 local hard=(shape=="Cristal" or shape=="Cubo" or shape=="Brillante")
 local gem=hard or shape=="Gema" or shape=="Pepita"
 local n=counts[shape]
 local rings=profiles[shape]
 local seed=#id+string.byte(id,1)+string.byte(id,#id)
 local verts,normals,colors,uvs={},{},{},{}
 local facettes={}
 local function vid(p)
  if not verts[p] then verts[p]=m:AddVertex(p) end
  return verts[p]
 end
 local function cid(c)
  local k=c:ToHex()
  if not colors[k] then colors[k]=m:AddColor(c,1) end
  return colors[k]
 end
 local function uv(p)
  if not uvs[p] then uvs[p]=m:AddUV(Vector2.new(p.X+.5+p.Z*.43,.5-p.Y+p.Z*.38)) end
  return uvs[p]
 end
 local function tri(a,b,c,ca,cb,cc,normal,ornament)
  local vec=(b-a):Cross(c-a)
  if vec.Magnitude<.00000005 then return end
  local nor=normal or vec.Unit
  local f=m:AddTriangle(vid(a),vid(b),vid(c))
  if not normals[nor] then normals[nor]=m:AddNormal(nor) end
  local k=normals[nor]
  m:SetFaceNormals(f,{k,k,k})
  m:SetFaceColors(f,{cid(ca),cid(cb or ca),cid(cc or ca)})
  m:SetFaceUVs(f,{uv(a),uv(b),uv(c)})
  if not ornament and nor.Z>.12 then table.insert(facettes,{a,b,c,nor}) end
 end
 local function tint(h,level)
  if level>1 then return lit:Lerp(flash,math.clamp(level-1,0,1)) end
  return shadow:Lerp(lit,math.clamp(level,0,1)):Lerp(white,math.max(0,h-.75)*.25)
 end
 local points={}
 for j,r in rings do
  local row={}
  for i=1,n do
   local twist=(if shape=="Cubo" then .5 elseif shape=="Cristal" then .11 else 0)+r[3]
   local a=(i-1+twist)*2*pi/n
   local radius=.5*r[2]*(if hard then 1 else .955+.099*sin(i*7.51+j*.94+seed))
   local y=r[1]+r[4]*cos(i*9.721+seed)
   local shift=if hard then 0 else .058*y
   row[i]=V(radius*sin(a)+shift,y,radius*cos(a))
  end
  points[j]=row
 end
 for j=1,#rings-1 do
  local l,u=points[j],points[j+1]
  local rise,peak=rings[j][5],rings[j+1][5]
  for i=1,n do
   local other=i%n+1
   local a,b,c,d=l[i],l[other],u[other],u[i]
   local side=shades[(i+2*j-1)%#shades+1]
   if hard then side=shades[(i-1)%#shades+1] end
   local k=side*(if gem then 1.41 else 1.07)
   local shine=(if hard and j==#rings-3 then .65 elseif shape=="Laja" and j==3 then .33 else 0)
   local ca,cb=tint(rise,rise*k+shine),tint(rise,rise*(k+.086)+shine)
   local cc,cd=tint(peak,peak*(k+.08)+shine),tint(peak,peak*k+shine)
   if profile[1]=="opalo" then
    local iridescent=if i%3==0 then Color3.fromRGB(105,174,255) elseif (i+j)%3==1 then Color3.fromRGB(255,157,200) else Color3.fromRGB(103,255,242)
    cc=cc:Lerp(iridescent,.87)
    ca=ca:Lerp(flash,.39)
    if i%2==0 then cb=cb:Lerp(Color3.fromRGB(255,210,120),.62) end
   end
   if gem then
    if j==#rings-2 and i%3==1 then cc=flash:Lerp(white,.65) cd=flash:Lerp(white,.31) end
    if j==2 and i%3==0 then ca=flash:Lerp(lit,.42) end
    if shape=="Cristal" and j==3 then
     if i%2==1 then ca=lit:Lerp(flash,.39) cb=shadow:Lerp(lit,.43) cc=lit:Lerp(flash,.83) else cd=shadow:Lerp(lit,.57) end
    end
    if j==#rings-1 and side>.62 then cc=white cd=flash end
   end
   local shift=if hard and j==3 then .018 else (if gem then .19 else .09)
   local contrast=if (j+i)%2==1 then shadow else (if side>.74 then white else lit)
   tri(a,b,c,ca,cb,cc)
   tri(a,c,d,ca:Lerp(contrast,shift),cc:Lerp(contrast,shift),cd:Lerp(contrast,shift))
   -- Bisel de color que se estrecha en los extremos. La luz sigue la cara.
   if (hard and j>=2 and j<#rings) or (gem and j>=3 and (i+j)%3==0) then
    local rn=(c-a):Cross(d-a).Unit
    local off=rn*.0016
    local hot=flash:Lerp(white,if side>.68 then .69 else .19)
    local f=if shape=="Cubo" then .029 else .055
    tri(a+off,d:Lerp(c,f)+off,d+off,ca,hot,hot,rn,true)
    if hard and j==#rings-2 then
     tri(a+off,a:Lerp(b,f)+off,c:Lerp(d,.02)+off,hot,lit,hot,rn,true)
    end
   end
  end
 end
 for i=1,n do
  local first,last=points[1],points[#points]
  local b=i%n+1
  tri(first[b],first[i],V(0,-.5,0),shadow)
  tri(last[i],last[b],V(0,.5,0),lit:Lerp(white,.39),lit:Lerp(flash,.68),flash)
 end
 -- Filones tallados en la superficie. Se recorta cada cinta contra los
 -- triángulos del mineral para que jamás cruce el aire entre dos facetas.
 if shape=="Roca" or shape=="Gema" or shape=="Cristal" or shape=="Pepita" then
  local function clip(poly,a,b)
   local out={}
   local function d(p) return (b.X-a.X)*(p.Y-a.Y)-(b.Y-a.Y)*(p.X-a.X) end
   local q=poly[#poly]
   for _,p in poly do
    local x,y=d(q),d(p)
    if (x>=0)~=(y>=0) then table.insert(out,q:Lerp(p,x/(x-y))) end
    if y>=0 then table.insert(out,p) end
    q=p
   end
   return out
  end
  local function draw(ribbon,baseColor,tintColor,z)
   for _,face in facettes do
    local a,b,c,nor=table.unpack(face)
    local box=clip(clip(clip(ribbon,a,b),b,c),c,a)
    local function on(p)
     return V(p.X,p.Y,a.Z+((a.X-p.X)*nor.X+(a.Y-p.Y)*nor.Y)/nor.Z+z)
    end
    for i=3,#box do
     tri(on(box[1]),on(box[i-1]),on(box[i]),baseColor,tintColor,baseColor,nor,true)
    end
   end
  end
  local function vein(path,size)
   for i=2,#path do
    local a,b=path[i-1],path[i]
    local u=(b-a).Unit
    local v=V(-u.Y,u.X,0)*size
    local left,right=if i==2 then .08 else 1,if i==#path then .085 else 1
    local p,q=a-u*size*left*.42,b+u*size*right*.31
    local low=if id=="Magmita" then Color3.fromRGB(228,37,8) else shadow:Lerp(flash,.35)
    draw({p-v*left,q-v*right,q+v*right,p+v*left},low,flash,.0027)
    draw({p-v*left*.26,q-v*right*.26,q+v*right*.48,p+v*left*.48},flash,flash:Lerp(white,.88),.0042)
   end
  end
  local weight=if id=="Piedra" then .012 elseif id=="Magmita" then .04 else .023
  if shape=="Cristal" then
   vein({V(-.28,-.228,0),V(-.04,-.126,0),V(-.091,-.054,0),V(.124,.077,0),V(.106,.133,0),V(.24,.26,0)},.024)
  else
  vein({V(-.426,-.195,0),V(-.221,-.08,0),V(-.104,-.107,0),V(.086,.042,0),V(.206,.053,0),V(.328,.232,0),V(.318,.387,0)},weight)
  vein({V(.084,.04,0),V(-.053,.163,0),V(-.135,.11,0),V(-.213,.154,0)},weight*.43)
  end
  if id=="Magmita" then
   vein({V(-.221,-.08,0),V(-.238,.143,0),V(-.104,.242,0),V(-.149,.429,0)},.03)
   vein({V(.09,-.46,0),V(.114,-.216,0),V(.261,-.12,0),V(.206,.053,0)},.033)
  end
 end
end
local Gemas={}
local lib={}
function Gemas.tipo(id)
 return P[id] and types[P[id][1]]
end
function Gemas.estado(id) return lib[id] end
function Gemas.plantilla(id,style)
 local record=lib[id]
 if type(record)=="table" and record.style==style then
  record.used=os.clock()
  return record.part
 end
 return nil
end
local function reap()
 local n,first,stamp=0,nil,math.huge
 for id,r in lib do
  if type(r)=="table" and r.mesh then
   n+=1
   if r.used<stamp and not next(r.refs) then first,stamp=id,r.used end
  end
 end
 -- Solo cuentan las que siguen editables (rec.mesh): las fijas no gastan de la reserva de Roblox.
 if n>=6 and first then
  local rec=lib[first]
  lib[first]=nil
  rec.part:Destroy()
  rec.mesh:Destroy()
 end
end
function Gemas.track(id,model)
 local r=lib[id]
 if type(r)=="table" then
  r.refs[model]=true
  model.Destroying:Once(function() r.refs[model]=nil end)
 end
end
-- Llamar fuera del recorrido de RenderStepped. Se reutiliza la malla en
-- todas las rocas y en los cuatro estados de rotura de un mineral.
function Gemas.preparar(id)
 local style=Gemas.tipo(id)
 if not style or lib[id]~=nil then return end
 lib[id]=false
 reap()
 local editable,part
 local ok,err=pcall(function()
  editable=Assets:CreateEditableMesh()
  assert(editable,"Presupuesto de geometría agotado")
  build(editable,id,style)
  local fijo=Fijo.contenido(editable)
  part=Assets:CreateMeshPartAsync(fijo or Content.fromObject(editable),{
   CollisionFidelity=Enum.CollisionFidelity.Box,RenderFidelity=Enum.RenderFidelity.Precise})
  if fijo then
   editable:Destroy()
   editable=nil
  end
  part.Anchored=true
  part.CanCollide,part.CanQuery,part.CanTouch=false,false,false
  part.Color=white
  part.Material=Enum.Material.SmoothPlastic
  part.Name="MineralTallado"
  lib[id]={mesh=editable,part=part,style=style,used=os.clock(),refs=setmetatable({},{__mode="k"})}
 end)
 if not ok then
  if part then part:Destroy() end
  if editable then editable:Destroy() end
  lib[id]="sólido"
  return tostring(err)
 end
end
return Gemas
