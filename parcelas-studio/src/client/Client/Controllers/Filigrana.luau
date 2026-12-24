-- Las ventanas, insignias de título y botones comparten los originales del taller.
-- Son imágenes sin entradas. El control original conserva área táctil y selección.
local Atlas=require(game:GetService("ReplicatedStorage").Shared.AtlasTaller)
local Filigrana={}
local U=UDim2.fromOffset
local S=UDim2.fromScale
local V=Vector2.new
local function new(parent,asset,name,z)
 local pic=Atlas.new(asset)
 if not pic then return nil end
 pic.Name=name
 pic.Active=false
 pic.Selectable=false
 pic.ZIndex=z or 0
 pic.Size=S(1,1)
 pic.Parent=parent
 return pic
end
function Filigrana.boton(parent,kind,z,scale)
 local art=new(parent,kind or "azul","Esmalte",z)
 if art then
  art.ScaleType=Enum.ScaleType.Slice
  art.SliceCenter=Rect.new(48,33,194,53)
  art.SliceScale=scale or .54
 end
 return art
end
function Filigrana.ventana(parent,z,scale)
 local art=new(parent,"ventana","Cerco",z)
 if art then
  art.ScaleType=Enum.ScaleType.Slice
  art.SliceCenter=Rect.new(61,62,291,290)
  art.SliceScale=scale or .74
 end
 return art
end
function Filigrana.insignia(parent,asset,z)
 local art=new(parent,asset or "r3","Orla",z)
 if art then
  art.ScaleType=Enum.ScaleType.Slice
  art.SliceCenter=Rect.new(193,76,437,104)
 end
 return art
end
function Filigrana.retrato(parent,index,z)
 local art=new(parent,"bujia"..index,"Expresion",z)
 if art then
  art.AnchorPoint=V(.5,.5)
  art.Position=S(.5,.5)
 end
 return art
end
function Filigrana.sombra(parent,weight)
 local old=parent:FindFirstChildOfClass("UIStroke")
 if old then return old end
 local stroke=Instance.new("UIStroke")
 stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Contextual
 stroke.Color=Color3.fromRGB(9,8,35)
 stroke.Thickness=weight or 1.65
 stroke.LineJoinMode=Enum.LineJoinMode.Round
 stroke.Parent=parent
 return stroke
end
-- El esmalte va siempre detrás de lo que lleva encima. En las pantallas con orden Sibling basta el
-- cero: antes se restaba uno al ZIndex del botón y, en los de ZIndex 5, tapaba su propio texto (la X
-- de las ventanas y las pestañas de la mochila en móvil). Con orden Global, justo debajo de su dueño.
local function detras(owner,art)
 local function place()
  local layer=owner:FindFirstAncestorWhichIsA("LayerCollector")
  art.ZIndex=if layer and layer.ZIndexBehavior==Enum.ZIndexBehavior.Global then math.max(0,owner.ZIndex-1) else 0
  return layer~=nil
 end
 if place() then return end
 local wait
 wait=owner.AncestryChanged:Connect(function()
  if place() then wait:Disconnect() end
 end)
end
-- Conserva el significado del color aunque el botón cambie de estado.
local function tone(color)
 local h,s,b=color:ToHSV()
 -- Apagado, gris o de fondo: índigo. Un color vivo conserva su tono aunque sea oscuro (la X roja).
 if s<.20 or b<.35 or (b<.55 and s<.6) then return "indigo" end
 if h<.032 or h>.923 then return "rojo" end
 if h<.19 then return "ambar" end
 if h<.452 then return "verde" end
 if h<.679 then return "azul" end
 return "violeta"
end
local function clean(parent)
 parent.BackgroundTransparency=1
 local s=parent:FindFirstChildOfClass("UIStroke")
 if s then s.Transparency=1 end
 local shine=parent:FindFirstChild("Brillo")
 if shine then shine.Visible=false end
end
function Filigrana.panel(frame,over,scale)
 if frame:FindFirstChild("Cerco") then return end
 if frame:FindFirstChildOfClass("UIListLayout") or frame:FindFirstChildOfClass("UIGridLayout") then return end
 local bg=Filigrana.ventana(frame,0,scale or .58)
 if bg then
  detras(frame,bg)
  clean(frame)
  local n=over or 7
  local pad=frame:FindFirstChildOfClass("UIPadding")
  local l,r,u,d=n,n,n,n
  if pad then
   l+=pad.PaddingLeft.Offset r+=pad.PaddingRight.Offset u+=pad.PaddingTop.Offset d+=pad.PaddingBottom.Offset
  end
  bg.Position=U(-l,-u)
  bg.Size=UDim2.new(1,l+r,1,u+d)
 end
 return bg
end
-- Lo que ocupan los remates dorados por cada lado: el icono y el texto empiezan después.
function Filigrana.margen(scale)
 return math.round(36*scale)-3
end
-- Cabecera común de ventanas y tiendas: la placa azul y dorada de la cabina, con el dibujo centrado
-- en su medalla y el título dentro de la placa. En la lámina r3 el hueco de la medalla está en
-- (99, 89.5) y mide 98; el ala de la medalla acaba en 190 y el remate final ocupa 68. Devuelve dónde
-- empieza el texto.
function Filigrana.cabecera(header,icon,title,scale,kind)
 local s=scale or .4
 header.BackgroundColor3=Color3.fromRGB(28,84,176)
 local art=Filigrana.insignia(header,kind or "r3",0)
 local start=math.round(190*s)-4
 if not art then return 60 end
 clean(header)
 art.Name="Esmalte"
 art.SliceScale=s
 art.AnchorPoint=V(0,.5)
 art.Position=UDim2.new(0,-4,.5,0)
 art.Size=UDim2.new(1,14,0,math.round(183*s))
 if icon then
  local d=math.round(94*s)
  icon.AnchorPoint=V(.5,.5)
  icon.Size=U(d,d)
  icon.Position=UDim2.new(0,math.round(99*s)-4,.5,-math.round(2*s))
  icon.ZIndex=3
 end
 if title then
  title.AnchorPoint=V(0,.5)
  title.Position=UDim2.new(0,start,.5,0)
  title.TextXAlignment=Enum.TextXAlignment.Left
  title.ZIndex=3
 end
 return start
end
-- Cifra con su dibujo en la misma placa, como los diales de arriba. La cifra queda centrada.
function Filigrana.dial(box,icon,label,kind,scale)
 local s=scale or .27
 local art=Filigrana.insignia(box,kind or "r5",0)
 if not art then return end
 clean(box)
 art.Name="Esmalte"
 art.SliceScale=s
 art.AnchorPoint=V(0,.5)
 -- El hueco de la medalla no cae a la misma altura en todas las láminas.
 local drop=({r3=2,r5=-5,r4=-7})[kind or "r5"] or 0
 art.Position=UDim2.new(0,-math.round(18*s),.5,0)
 art.Size=UDim2.new(1,math.round(36*s),0,math.round(182*s))
 local d=math.round(90*s)
 icon.AnchorPoint=V(.5,.5)
 icon.Size=U(d,d)
 icon.Position=UDim2.new(0,math.round(81*s),.5,-math.round(drop*s))
 icon.ZIndex=3
 label.AnchorPoint=V(0,.5)
 label.TextXAlignment=Enum.TextXAlignment.Center
 label.Position=UDim2.new(0,math.round(156*s),.5,math.round((if kind=="r3" then 0 else 9)*s))
 label.Size=UDim2.new(1,-math.round(206*s),0,math.round(78*s))
 label.ZIndex=3
 return art
end
-- Marco de selección con mando, igual en toda la interfaz (PanelNav lo pone en PlayerGui).
function Filigrana.seleccion()
 local ring=Instance.new("Frame")
 ring.Name="SeleccionMando"
 ring.BackgroundTransparency=1
 ring.Position=U(-5,-5)
 ring.Size=UDim2.new(1,10,1,10)
 local curve=Instance.new("UICorner")
 curve.CornerRadius=UDim.new(0,12)
 curve.Parent=ring
 local gold=Instance.new("UIStroke")
 gold.Color=Color3.fromRGB(255,214,96)
 gold.Thickness=3
 gold.LineJoinMode=Enum.LineJoinMode.Round
 gold.Parent=ring
 local inner=Instance.new("Frame")
 inner.Name="Filo"
 inner.BackgroundTransparency=1
 inner.Position=U(3,3)
 inner.Size=UDim2.new(1,-6,1,-6)
 inner.Parent=ring
 local round=Instance.new("UICorner")
 round.CornerRadius=UDim.new(0,10)
 round.Parent=inner
 local blue=Instance.new("UIStroke")
 blue.Color=Color3.fromRGB(22,58,140)
 blue.Thickness=2
 blue.LineJoinMode=Enum.LineJoinMode.Round
 blue.Parent=inner
 return ring
end
-- Centra el dibujo y el texto como un solo conjunto entre los dos remates. Se recoloca al cambiar el
-- texto o al ocultar el dibujo. El texto largo se reduce antes de pisar nada. Con el atributo Suelto
-- en el botón manda la colocación propia (la lista de parcelas).
local Text=game:GetService("TextService")
function Filigrana.conjunto(button,icon,label,side,gap)
 side=side or button:GetAttribute("Remate") or 8
 gap=gap or 6
 local top,high=label.Position.Y,label.Size.Y
 if not icon then
  if button.Size.X.Scale==0 and button.Size.X.Offset>=90 then side+=4 end -- con sitio, un respiro más
  label.TextXAlignment=Enum.TextXAlignment.Center
  label.Position=UDim2.new(UDim.new(0,side),top)
  label.Size=UDim2.new(UDim.new(1,-side*2),high)
  return
 end
 label.TextXAlignment=Enum.TextXAlignment.Left
 label.AnchorPoint=V(0,0)
 icon.AnchorPoint=V(0,.5)
 local lift=icon.Position.Y.Offset
 local limit=label:FindFirstChildOfClass("UITextSizeConstraint")
 local largest=if limit then limit.MaxTextSize else 20
 local function measure(size)
  return Text:GetTextSize(label.Text,size,label.Font,V(4000,400)).X
 end
 -- Medidas de diseño del botón, sin las escalas de la ventana ni las de los propios botones.
 local function room()
  local size=button.Size
  if size.X.Scale==0 and size.Y.Scale==0 then return size.X.Offset,size.Y.Offset end
  local zoom=1
  local at=button
  while at and at:IsA("GuiObject") do
   local s=at:FindFirstChildOfClass("UIScale")
   if s then zoom*=s.Scale end
   at=at.Parent
  end
  if zoom<.01 then return 0,0 end
  return button.AbsoluteSize.X/zoom,button.AbsoluteSize.Y/zoom
 end
 local last=0
 local function layout()
  if button:GetAttribute("Suelto") then return end
  local w,h=room()
  if w<2 or h<2 then return end
  last=w
  local d=if icon.Visible then icon.Size.X.Offset+gap else 0
  local free=math.max(8,w-(if w>=90 then side+4 else side)*2-d)
  local size=math.clamp(math.floor(h*high.Scale+high.Offset),8,largest)
  local wide=measure(size)
  while wide>free and size>8 do
   size=math.max(8,math.min(size-1,math.floor(size*free/wide)))
   wide=measure(size)
  end
  label.TextScaled=false
  label.TextWrapped=false
  label.TextSize=size
  local x=-math.round((wide+d)/2)
  icon.Position=UDim2.new(.5,x,.5,lift)
  label.Position=UDim2.new(UDim.new(.5,x+d),top)
  label.Size=UDim2.new(UDim.new(0,math.ceil(wide)+2),high)
 end
 label:GetPropertyChangedSignal("Text"):Connect(layout)
 icon:GetPropertyChangedSignal("Visible"):Connect(layout)
 button:GetPropertyChangedSignal("Size"):Connect(layout)
 button:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
  local w=room()
  if math.abs(w-last)>2 then layout() end
 end)
 layout()
end
function Filigrana.accion(button,scale,always)
 if not button or button:FindFirstChild("Esmalte") or button:FindFirstChildOfClass("UIListLayout") then return end
 if not always and button:IsA("TextButton") and button.Text~="" then return end
 local function pick() return always or tone(button.BackgroundColor3) end
 local current=pick()
 scale=scale or .47
 local bg=Filigrana.boton(button,current,0,scale)
 if not bg then return end
 detras(button,bg)
 clean(button)
 button:SetAttribute("Remate",Filigrana.margen(scale))
 local y=if (button.Size.Y.Scale==0 and button.Size.Y.Offset<36) then 1 else 2
 bg.Position=U(-3,-y)
 bg.Size=UDim2.new(1,6,1,y*2)
 if not always then
  local function recolor()
   local key=pick()
   if key~=current then
    local pic=Atlas.texture(key)
    if pic then bg.ImageContent=pic bg:SetAttribute("Dibujo",key) current=key end
   end
   bg.ImageColor3=if current=="indigo" and math.max(button.BackgroundColor3.R,button.BackgroundColor3.G,button.BackgroundColor3.B)<.55 then Color3.fromRGB(177,196,231) else Color3.new(1,1,1)
  end
  button:GetPropertyChangedSignal("BackgroundColor3"):Connect(recolor)
  recolor()
 end
 if button:IsA("GuiButton") then
  button.SelectionGained:Connect(function() bg.ImageTransparency=.1 bg.Size=UDim2.new(1,10,1,8) bg.Position=U(-5,-4) end)
  button.SelectionLost:Connect(function() bg.ImageTransparency=0 bg.Size=UDim2.new(1,6,1,y*2) bg.Position=U(-3,-y) end)
 end
 return bg
end
return Filigrana
