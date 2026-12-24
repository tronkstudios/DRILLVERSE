-- Vista de proximidad. La raíz de juego y sus colisiones siguen en el servidor.
-- Tanto los cortes como las inclusiones giran con la mena durante un impacto.
local Talla=require(script.Parent.Talla)
local Rocas=require(script.Parent.GeodaModelo)
local Facetario=require(script.Parent.Facetario)
local Perfiles=require(script.Parent.PerfilesMena)
local Wear=require(script.Parent.RockWear)
local kit=script.Parent:FindFirstChild("GemKit")
local V,C,A=Vector3.new,CFrame.new,CFrame.Angles
local M=Enum.Material
local pi,sin,cos=math.pi,math.sin,math.cos
local white=Color3.new(1,1,1)
local gold=Color3.fromRGB(255,172,40)
local black=Color3.fromRGB(9,12,39)
local function rgb(hex)
 return Color3.fromRGB(math.floor(hex/65536)%256,math.floor(hex/256)%256,hex%256)
end
local profiles={}
for id,f in Perfiles do profiles[id]={f[1],rgb(f[2]),rgb(f[3]),rgb(f[4])} end
local Mineral={}
function Mineral.tiene(id)
 return profiles[id]~=nil
end

function Mineral.crear(id,base,width,height,stage,ligero)
 local f=profiles[id]
 if not f then return end
 local kind,dark,face,light=table.unpack(f)
 local model=Instance.new("Model")
 local tallado=type(Facetario.estado(id))=="table"
 if tallado then
  Facetario.track(id,model)
  model:SetAttribute("Tallada",true)
 end
 model.Name="MenaHD"
 model:SetAttribute("Mineral",id)
 model:SetAttribute("Desgaste",stage)
 local wear=Wear.CUT[stage] or 1
 local w=width*(.79+.21*wear)
 local h=math.min(height,width*1.14)*wear
 local s=math.min(w,h)
 local tiny=ligero or stage>=2
 local spin=math.sin(base.X*2.7+base.Z*.87)
 local function make(name,style,size,cf,color,mat)
  local tipo=Facetario.tipo(id)
  local veta=if style=="Roca" and tipo=="Laja" then "Laja" elseif style=="Roca" and tipo=="Pepita" then "Pepita" elseif style=="Bisel" and tipo=="Cubo" then "Cubo" else style
  local molde=Facetario.plantilla(id,veta)
  if molde and (size.X>w*.482 or (veta=="Cristal" and size.Y>h*.25) or veta=="Cubo" or veta=="Pepita" or veta=="Laja") then
   local p=molde:Clone()
   p.Size=size
   p.CFrame=cf
   p.CastShadow=size.X*size.Y*size.Z>.95
   p.Parent=model
   return p
  end
  local source=kit and kit:FindFirstChild(style)
  local p
  if source then
   p=source:Clone()
   p.Name=name
   p.Anchored=true
   p.CanCollide,p.CanQuery,p.CanTouch=false,false,false
   if p:IsA("PartOperation") then p.UsePartColor=true end
   p.Color,p.Material=color,mat
   Talla.fit(p,size,cf)
   p.Parent=model
  else
   p=Talla.shape(model,name,style,size,cf,color,mat)
  end
  p.CastShadow=size.X*size.Y*size.Z>.95 and mat~=M.Neon
  if mat==M.Metal then p.Reflectance=.065 elseif mat==M.Glass then p.Reflectance=.125 end
  return p
 end
 local function put(style,x,y,z,dx,dy,dz,color,mat,roll,yaw,pitch)
  return make("Faceta",style,V(w*dx,h*dy,w*dz),base*C(x*w,y*h,z*w)*A(pitch or 0,yaw or 0,roll or 0),color,mat)
 end
 local function wire(a,b,r,color,mat)
  local len=(a-b).Magnitude
  if len<.005 then return end
  local p=make("Veta","Filete",V(r,r,len+r*.39),CFrame.lookAt((a+b)*.5,b),color,mat or M.Neon)
  p.CastShadow=false
 end
 local function trace(stone,points,tint,weight)
  if tallado then return end
  local last
  for i,node in points do
   local p=Rocas.facetPoint(stone,V(node[1],node[2],node[3] or 1))
   if last then wire(last,p,(if i==2 or i==#points then .67 else 1)*weight*s,tint) end
   last=p
  end
 end
 local vein={{-.84,-.58},{-.5,-.09},{-.23,-.14},{.17,.23},{.35,.17},{.63,.66},{.69,1,.77},{.84,1,.2}}
 local function ore(stone,n)
  trace(stone,vein,light,n)
  if not tiny then
   trace(stone,{{.17,.23},{-.08,.49},{-.42,.4},{-.6,.71}},light:Lerp(white,.38),n*.48)
  end
 end
 local function gem(x,y,z,dx,dy,dz,tint,tilt,mat)
  local p=put("Cristal",x,y,z,dx,dy,dz,tint,mat or M.Glass,tilt,-.34+spin*.14,.12)
  if not tallado and dy>=.57 and not tiny then
   -- El reflejo coincide con el borde de la punta, incluido el bisel superior.
   local function point(j,k,l) return p.CFrame*(p.Size*V(j,k,l)) end
   local a,b=point(0,-.17,.501),point(0,.29,.501)
   wire(a,b,s*.0085,tint:Lerp(white,.63))
   wire(b,point(0,.50,.006),s*.012,light:Lerp(white,.48))
  end
  return p
 end
 local function disc(x,y,z,sz,depth,col,mat,tilt)
  return put("Rueda",x,y,z,depth,sz,sz*.95,col,mat,0,pi/2,tilt or 0)
 end
 -- Lajas de la base. El corte deja ver la parte clara del mineral.
 local igneous=if kind=="lava" or kind=="canto" then M.Basalt else M.Slate
 local function foot()
  local p=put("Roca",0,.181,0,.91,.36,.68,dark,igneous,0,.13*spin)
  put("Roca",-.29,.127,.146,.36,.256,.43,dark:Lerp(face,.18),igneous,-.07,-.24)
  put("Roca",.291,.145,.16,.37,.31,.39,dark:Lerp(face,.29),igneous,.11,-.19)
  return p
 end
 if kind=="canto" or kind=="lava" or kind=="bosque" or kind=="motas" then
  local plain=id=="Piedra"
  local coal=id=="Carbón" or id=="Obsidiana"
  local stone=put("Roca",-.057,.508,-.063,.68,.91,.66,face:Lerp(dark,if plain then .42 else .28),
   if plain then M.Slate elseif coal then M.Metal else igneous,-.145,.24+spin*.19,-.12)
  put("Roca",.07,.23,-.01,.81,.45,.69,dark,igneous,.05,-.12)
  put("Roca",.30,.254,.045,.36,.49,.5,face:Lerp(dark,.45),igneous,-.20,.12)
  put("Roca",-.32,.219,.147,.34,.408,.34,face:Lerp(dark,.66),M.Slate,.15,-.26)
  local front=put("Roca",.017,.175,.273,.43,.325,.31,face:Lerp(dark,.18),if coal then M.Metal else M.Slate,.11,.62)
  ore(stone,if plain then .018 else .028)
  if kind=="lava" then
   trace(front,vein,light,.026)
   trace(stone,{{-.36,-1},{-.21,-.5},{-.5,-.09},{-.62,.68},{-.94,.86}},Color3.fromRGB(255,62,7),.031)
  elseif kind=="bosque" then
   for i=-1,1 do
    put("Suave",i*.139-.07,.878-i*i*.033,.024,.293,.177,.34,face:Lerp(light,(i+1)*.24),M.LeafyGrass,i*.217)
   end
   for i=-1,1 do put("Ala",-.15+i*.073,1.016-.064*i*i,0,.129,.229,.086,light:Lerp(face,.29),M.Grass,-i*.79) end
  elseif kind=="motas" then
   for i=1,if tiny then 4 else 9 do
    local v=V(sin(2.4*i)*.81,cos(i*3.1)*.47+.22,.89)
    make("Inclusión","Roca",V(.142,.134,.107)*s,C(Rocas.facetPoint(stone,v))*A(i,.8,i*.58),if i%3==2 then gold else face,M.Metal)
   end
  elseif not tiny then
   local p=put("Roca",-.23,.48,-.105,.32,.72,.44,dark:Lerp(face,.56),M.Slate,.57,.46,.12)
   if coal then trace(front,{{-.89,.4},{-.5,.2},{-.3,.5},{.38,.55}},light,.012) end
  end
 elseif kind=="capas" or kind=="corteza" or kind=="bandas" then
  local mat=if kind=="corteza" then M.Wood elseif id=="Arcilla" or id=="Arenisca" then M.Sandstone elseif id=="Pizarra" then M.Slate elseif kind=="bandas" then M.Marble else M.Metal
  for i=0,3 do
   local d=1-.09*math.abs(i-1)
   local x=(if i%2==1 then .034 else -.034)+spin*.019
   local y=.142+i*.225
   local pigment=dark:Lerp(face,.35+i*.192)
   local phi=(i-2)*.14+spin*.085
   local p=put("Roca",x,y,-.009,d*.93,.296,d*.81,pigment,mat,.066,phi,.03)
   if not tiny or i%2==0 then
    put("Roca",x,y+.105,-.002,d*.897,.126,d*.787,pigment:Lerp(light,.36),mat,.066,phi,.03)
   end
   if i==3 and kind=="bandas" then trace(p,vein,light,.018) end
  end
  if kind=="corteza" then
   for i=0,2 do disc(-.03,.453,.334+i*.015,.568-.147*i,.07,if i%2==0 then face else dark,M.Wood,.144) end
  else
   for i=1,3 do
    put("Roca",.18+i*.068,.06+i*.052,.284,.28-.026*i,.115,.23,face:Lerp(dark,.11*i),mat,i*.198,-.173)
   end
  end
 elseif kind=="drusa" or kind=="metal" then
  foot()
  local metal=kind=="metal"
  local mat=if metal and not tallado then M.Metal else M.Glass
  gem(.241,.43,-.087,.273,.648,.29,dark:Lerp(face,.64),-.51,mat)
  gem(-.234,.398,-.103,.313,.597,.3,face:Lerp(light,.31),.572,mat)
  gem(-.032,.57,-.082,.418,.865,.456,face,-.165+spin*.07,mat)
  gem(-.194,.367,.145,.227,.427,.24,dark:Lerp(face,.74),.332,mat)
  gem(.161,.39,.165,.271,.49,.262,face:Lerp(light,.33),-.42,mat)
  local mid=put("Roca",-.073,.252,.232,.391,.338,.263,face:Lerp(dark,.22),mat,-.19,.25,.11)
  trace(mid,vein,light,.015)
  if not tiny then
   for i=1,3 do
    gem(-.247+i*.121,.198+.062*(i%2),.325,.127,.232,.121,if id=="Cobre" and i>=2 then Color3.fromRGB(32,206,190) else light,.651-i*.42,mat)
   end
  end
 elseif kind=="pepitas" or kind=="cubos" or kind=="nube" then
  foot()
  local cub=kind=="cubos"
  local shape=if cub then "Bisel" elseif kind=="nube" then "Suave" else "Roca"
  local mat=if kind=="nube" then M.Ice elseif id=="Fluorita" or id=="Granate" or id=="Azufre" then M.Glass else M.Metal
  local main=put(shape,0,.622,-.092,.575,.655,.531,face,mat,-.178,.36+spin*.16,-.121)
  if not cub and kind~="nube" then ore(main,.017) end
  for i=0,5 do
   local a=pi*i/3+.21
   local d=.32+.038*cos(i*3.2)
   put(shape,.297*cos(a),.323+.062*cos(i*2.72),.234*sin(a),d,d*1.33,d,dark:Lerp(face,.64+.273*sin(i*2.69)),mat,.37*cos(a),a*.98,-.25)
  end
  if not tiny then
   for i=-1,1 do put(shape,i*.16-.045,.138,.376,.174,.198,.155,face:Lerp(light,.27),mat,.302,i*.91,.15) end
  end
 elseif kind=="gema" or kind=="opalo" or kind=="brillante" then
  foot()
  local ideal=kind=="brillante"
  local style=if ideal then "Brillante" else "Gema"
  if not Facetario.plantilla(id,style) then style=if ideal then "brillante" else "esmeralda" end
  local jewel=put(style,0,.607,-.008,.82,.778,.659,face,M.Glass,-.176,-.165,.12)
  for i=-1,1,2 do
   gem(i*.264,.292,.169,.224,.387,.18,face:Lerp(light,.56),-i*.683,M.Glass)
   if not tiny then gem(i*.191,.242,.286,.147,.239,.131,face,-i*.34,M.Glass) end
  end
 elseif kind=="hongo" or kind=="esporas" then
  foot()
  if kind=="esporas" then put("Roca",0,.494,-.057,.81,.767,.686,face,M.Sandstone,.045) end
  local function mushroom(x,y,z,d,tint)
   put("Cono",x,y+.16*d,z,.158*d,.39*d,.158*d,light,M.Marble,0,0,.095)
   put("Domo",x,y+.334*d,z,.48*d,.094*d,.43*d,light,M.Neon)
   put("Domo",x,y+.442*d,z,.544*d,.267*d,.501*d,tint,M.Glass,.083)
   for i=-1,1 do
    put("Suave",x+d*i*.119,y+(.498-.043*i*i)*d,z+(.196-.011*i*i)*d,.083*d,.075*d,.046*d,light:Lerp(white,.72),M.Neon,.1)
   end
  end
  local glow=kind=="hongo"
  mushroom(-.06,if glow then .235 else .688,-.04,if glow then 1.28 else .62,face)
  mushroom(.259,.248,.197,.747,face:Lerp(light,.32))
  if not tiny then mushroom(-.288,.199,.208,.505,face) end
 elseif kind=="concha" or kind=="perla" or kind=="coral" then
  foot()
  if kind=="coral" then
   for i=-1,1 do
    put("coral",.26*i,.493-i*i*.11,-.023+.12*i*i,.429,.924-.184*i*i,.202,if i==0 then face else face:Lerp(light,.33),M.Glass,-i*.435,i*.552,.147)
   end
  else
   put("concha",0,.618,-.02,.918,.786,.234,face,M.Marble,0,0,-.303)
   put("concha",0,.594,.011,.855,.737,.215,face:Lerp(light,.36),M.Glass,0,0,-.303)
   for i=-2,2 do
    put("Ala",i*.113,.61-.035*math.abs(i),.123,.131,.572-.089*math.abs(i),.075,if i%2==0 then light else face,M.Glass,-i*.397,0,-.22)
   end
   if kind=="perla" then
    put("concha",0,.243,.208,.857,.469,.165,face,M.Glass,0,0,1.321)
    local pearl=put("Bola",0,.507,.249,.412,.41,.42,light,M.Glass)
    pearl.Reflectance=.32
    put("Bola",-.075,.609,.403,.076,.068,.071,white,M.Neon)
   end
  end
  for i=1,3 do
   put("Roca",-.41+.20*i,.142,.328,.179,.159,.138,if i%2==1 then light else face,M.Sandstone,.27*i)
  end
 elseif kind=="monedas" or kind=="tubos" then
  foot()
  put("Roca",-.035,.445,-.022,.76,.665,.582,dark,M.Basalt,.119)
  if kind=="monedas" then
   for i=0,3 do
    local x,y,z=sin(i*2.7)*.247,.26+i*.157,.294-i*.057
    local turn=if i%2==0 then .321 else -.36
    disc(x,y,z,.389,.096,face,M.Metal,turn)
    disc(x,y+.008,z+.042,.267,.068,light,M.Metal,turn)
    put("Diamante",x,y+.014,z+.083,.126,.159,.049,face,M.Metal,.024,.15,turn)
   end
  else
   for i=-1,1 do
    local dx,dy=i*.227,.574+cos(i*3.1)*.142
    put("Bisel",dx,dy-.143,-.06,.273,.585,.343,face:Lerp(dark,(i+1)*.34),M.CorrodedMetal,i*.312,.197)
    put("engranaje",dx,dy,.124,.446,.423,.157,if i==1 then face else dark:Lerp(white,.375),M.Metal,.391*i)
    disc(dx,dy,.189,.197,.048,dark,M.Metal,.259)
   end
  end
 elseif kind=="copo" then
  foot()
  local center=base*C(0,h*.53,0)*A(-.23,-.063,.168)
  for i=1,6 do
   local arm=center*A(0,0,pi*i/3)
   make("Rama","Cristal",V(.102*w,.484*h,.126*w),arm*C(0,.239*h,0),face,M.Glass)
   make("Filamento","Bisel",V(.02*s,.401*h,.026*w),arm*C(0,.203*h,.056*w),light,M.Neon)
   for _,side in {-1,1} do
    make("Hoja","Ala",V(.069*w,.171*h,.089*w),arm*C(side*.054*w,.303*h,0)*A(0,0,-side*.82),light,M.Glass)
   end
  end
  make("Centro","Diamante",V(w*.263,h*.274,w*.216),center,light,M.Glass)
 elseif kind=="corazon" then
  foot()
  put("corazon",0,.62,0,.879,.812,.46,dark,M.Glass,.13,.159,-.128)
  put("corazon",0,.626,.071,.844,.77,.407,face,M.Glass,.13,.159,-.128)
  put("corazon",.013,.61,.161,.592,.565,.302,light,M.Neon,.13,.159,-.128)
  put("corazon",.028,.60,.19,.524,.493,.276,face,M.Glass,.13,.159,-.128)
  for i=-1,1,2 do gem(.28*i,.246,.151,.183,.342,.223,face:Lerp(light,.55),-i*.54) end
 elseif kind=="pluma" then
  foot()
  put("pluma",.01,.611,.021,.452,.94,.175,face,M.Metal,-.599,.142,-.18)
  local shaft=base*C(0,h*.563,w*.105)*A(0,0,-.593)
  make("Raquis","Cristal",V(.045*w,.868*h,.046*w),shaft,light,M.Neon)
  for i=1,4 do
   for _,side in {-1,1} do
    make("Barba","Ala",V(.135*w,.326*h,.094*w),shaft*C(side*.109*w,(i*.116-.295)*h,0)*A(0,0,-side*.821),
     if (side+i)%2==0 then light else face,M.Glass)
   end
  end
 elseif kind=="chip" then
  foot()
  local frame=base*C(0,h*.528,-.027)*A(-.317,.198,.249)
  local function board(r,d,z,tint,material)
   return make("Placa","Bisel",V(w*r,h*r,w*d),frame*C(0,0,w*z),tint,material)
  end
  board(.773,.337,0,dark,M.Metal)
  board(.685,.09,.157,face,M.Glass)
  board(.429,.091,.205,dark,M.Metal)
  board(.355,.068,.238,light,M.Neon)
  board(.30,.067,.245,face,M.Glass)
  for i=-1,1 do
   for _,k in {-1,1} do
    make("Pin","Bisel",V(.136,.068,.138)*w,frame*C(.374*k*w,i*.207*h,.044*w),gold,M.Metal)
    make("Pin","Bisel",V(.068,.135,.138)*w,frame*C(i*.207*w,.37*k*h,.044*w),gold,M.Metal)
    if not tiny then
     make("Pista","Bisel",V(.155*w,.016*h,.02*w),frame*C(.265*k*w,i*.148*h,.203*w),light,M.Neon)
    end
   end
  end
  make("Chip","Diamante",V(.165*w,.196*h,.04*w),frame*C(0,0,w*.294),light,M.Glass)
 elseif kind=="ojo" or kind=="remolino" then
  foot()
  put("Roca",.01,.471,0,.823,.859,.664,dark,M.Basalt,.235,.08)
  if kind=="ojo" then
   put("ojo",0,.612,.21,.905,.492,.231,face,M.Metal,.114)
   put("ojo",0,.618,.244,.768,.364,.191,dark,M.Glass,.114)
   disc(0,.626,.327,.278,.119,light,M.Glass)
   disc(0,.626,.379,.152,.055,black,M.Glass)
   put("Bola",-.047,.68,.414,.051,.056,.031,white,M.Neon)
  else
   for i=0,8 do
    local a=i*2*pi/9
    put("Ala",.214*sin(a),.535+.254*cos(a),.283,.163,.415,.13,if i%2==0 then face else face:Lerp(light,.55),M.Glass,.75-a,.3)
   end
   disc(0,.54,.326,.208,.11,light,M.Neon)
   disc(0,.536,.397,.129,.054,white,M.Glass)
  end
 else
  foot()
  gem(0,.49,0,.526,.95,.536,face,.126,M.Glass)
 end
 if stage>0 then
  for i=1,stage do
   local x=(i-(stage+1)*.5)*.19
   put("Roca",x,.075,.36-.08*math.abs(i-2),.148,.163,.174,face:Lerp(light,i*.15),M.Slate,.241*i,.94*i)
  end
 end
 model.WorldPivot=base
 return model
end
return Mineral
